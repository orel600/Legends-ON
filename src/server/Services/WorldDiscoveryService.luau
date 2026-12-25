--!strict
-- World discovery (WorldDiscoveryConfig): landmarks, waystones (fast travel), secret chests, supply
-- caches and lore stones across the open world. Server only, authoritative for every reward.
--   * Walk near a landmark once: "Discovered" + its waystone is attuned (saved).
--   * Waystone "Travel" prompt: the client shows the list; it sends WaystoneTravel(id). The server checks
--     the target is attuned, you stand at a waystone, you are alive and in the open world, then moves you.
--   * Secret chests: once per player (saved), riskier regions pay more, some give that region's trophy.
--     Hidden treasures (Rill 4) are secrets with a dressed spot (TreasureProps) and a gear drop.
--   * Supply caches: per player, again after a cooldown (saved as a ready time).
--   * Lore stones: first read pays a little; all of them pay a Warden Heart.
--   * Coming back (Nir 4.12): leave the game outside the walls and your next join wakes you at the
--     nearest safe rest point (waystone or supply cache) of the region you were in. See "coming back".
-- Saved as data.Discovery = { Places, Secrets, Lore, Caches, Return? } (made on load, no schema bump).
-- Mirrored to player attributes for the client: DiscPlaces / DiscSecrets / DiscLore (comma lists)
-- and Cache_<id> (unix time it is ready again).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cfg = require(ReplicatedStorage.Shared.Config.WorldDiscoveryConfig)
local WorldZonesConfig = require(ReplicatedStorage.Shared.Config.WorldZonesConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(script.Parent.Remotes)
local Validate = require(script.Parent.Validate)
local RewardService = require(script.Parent.RewardService)
local LevelService = require(script.Parent.LevelService)
local GatherService = require(script.Parent.GatherService)
local WildEliteService = require(script.Parent.WildEliteService)
local HealthService = require(script.Parent.HealthService)
local Props = require(script.Parent.WorldDiscoveryProps)
local TreasureProps = require(script.Parent.TreasureProps)
local GearLootService = require(script.Parent.GearLootService)
local ActionState = require(script.Parent.ActionState)
local MovementService = require(script.Parent.MovementService)
local ReturnPoints = require(ReplicatedStorage.Shared.ReturnPoints)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)

type Place = Cfg.Place
type Secret = Cfg.Secret
type Reward = Cfg.Reward

local TOP = Cfg.GroundTop

local WorldDiscoveryService = {}

local placeById: { [string]: Place } = {}
local waystoneAt: { [string]: Vector3 } = {} -- place id -> stone ground point
local secretSpot: { [string]: Vector3 } = {} -- where each secret chest really stands (after the builds)
local secretYaw: { [string]: number } = {} -- which way it faces (a treasure build may turn it)
local cacheById: { [string]: Cfg.Cache } = {}
local lastTravel: { [Player]: number } = {}
local lastBurnWarn: { [Player]: number } = {}

-- ── saved data ─────────────────────────────────────────────────────────

type Disc = {
	Places: { [string]: boolean },
	Secrets: { [string]: boolean },
	Lore: { [string]: boolean },
	Caches: { [string]: number },
	-- the rest point to wake at on the next join (shared/ReturnPoints); nil = the town spawn
	Return: { Id: string, At: number }?,
}

local function disc(player: Player): Disc?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	local d = data.Discovery
	if type(d) ~= "table" then
		d = {}
		data.Discovery = d
	end
	for _, key in { "Places", "Secrets", "Lore", "Caches" } do
		if type(d[key]) ~= "table" then
			d[key] = {}
		end
	end
	return d :: Disc
end

local function list(set: { [string]: any }): string
	local ids = {}
	for id in set do
		table.insert(ids, id)
	end
	table.sort(ids)
	return table.concat(ids, ",")
end

local function mirror(player: Player, d: Disc)
	player:SetAttribute("DiscPlaces", list(d.Places))
	player:SetAttribute("DiscSecrets", list(d.Secrets))
	player:SetAttribute("DiscLore", list(d.Lore))
	for id, readyAt in d.Caches do
		if cacheById[id] then
			player:SetAttribute(`Cache_{id}`, readyAt)
		end
	end
end

-- ── rewards ────────────────────────────────────────────────────────────

local function fill(text: string, values: { [string]: any }): string
	return (
		string.gsub(text, "{(%w+)}", function(key: string)
			local v = values[key]
			return if v ~= nil then tostring(v) else ""
		end)
	)
end

local function grant(player: Player, reward: Reward, source: string)
	if reward.Coins > 0 then
		RewardService.addCoins(player, reward.Coins, source)
	end
	if reward.Xp > 0 then
		LevelService.addXp(player, reward.Xp, source)
	end
	if reward.Wood and reward.Wood > 0 then
		GatherService.add(player, "Wood", reward.Wood)
	end
	if reward.Stone and reward.Stone > 0 then
		GatherService.add(player, "Stone", reward.Stone)
	end
	if reward.Trophy then
		WildEliteService.grant(player, reward.Trophy, reward.TrophyCount or 1)
	end
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function alive(player: Player): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- In the open world (not in an arena run)?
local function inWorld(player: Player): boolean
	return WorldZones.isOverworld(player:GetAttribute("Zone"))
end

local function near(player: Player, at: Vector3, range: number): boolean
	local root = rootOf(player)
	return root ~= nil and (root.Position - at).Magnitude <= range
end

local function isNight(): boolean
	return TownClock.isNight(TownClock.clockTime(workspace:GetServerTimeNow()))
end

-- ── discovery ──────────────────────────────────────────────────────────

local function discover(player: Player, place: Place)
	local d = disc(player)
	if not d or d.Places[place.Id] then
		return
	end
	d.Places[place.Id] = true
	mirror(player, d)
	grant(player, Cfg.DiscoverReward, "Discovery")
	-- no notice line: the client's DISCOVERED banner shows the name and the coins (Zora 2, Asta's run
	-- 2.12: the banner and the notice sat on top of each other)
end

-- ── prompts ────────────────────────────────────────────────────────────

local function prompt(parent: BasePart, name: string, action: string, object: string, hold: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = Cfg.PromptDistance
	p.RequiresLineOfSight = false
	p.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	p.Parent = parent
	return p
end

-- Also checks height: a chest up a climb (tower top, Titan's palm) can't be opened from the ground.
local function canReach(player: Player, at: Vector3): boolean
	local root = rootOf(player)
	if not root or not alive(player) then
		return false
	end
	local d = root.Position - at
	return Vector3.new(d.X, 0, d.Z).Magnitude <= Cfg.PromptDistance + Cfg.ServerReachSlack
		and math.abs(d.Y - 3) <= Cfg.ServerReachHeight
end

local function openSecret(player: Player, secret: Secret)
	local at = secretSpot[secret.Id]
	if not at or not canReach(player, at) then
		return
	end
	if secret.NightOnly and not isNight() then
		RewardService.notify(player, Cfg.Text.NightOnly)
		return
	end
	local d = disc(player)
	if not d or d.Secrets[secret.Id] then
		return
	end
	d.Secrets[secret.Id] = true
	mirror(player, d)
	RewardService.report(player, "Treasure", 1) -- daily quests
	grant(player, secret.Reward, "Secret")
	if secret.Gear then
		-- the piece lands in front of the chest (its lock side), for this player only
		local yaw = math.rad(secretYaw[secret.Id] or secret.Yaw)
		-- (past the ice columns at the Frozen Falls)
		local ahead = if secret.Build == "IceFalls" then 7 else 3.5
		local front = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw)) * ahead
		GearLootService.dropFor(player, secret.Gear, at + front + Vector3.new(0, 1.5, 0), 1)
	end
	local extra = if secret.Reward.Trophy then "  +trophy" else ""
	RewardService.notify(
		player,
		`{fill(Cfg.Text.SecretFound, { name = secret.Name })}  +{secret.Reward.Coins} coins{extra}`
	)
end

local rng = Random.new()

local function openCache(player: Player, cache: Cfg.Cache)
	if not canReach(player, cache.Position) then
		return
	end
	local d = disc(player)
	if not d then
		return
	end
	local now = os.time()
	if (d.Caches[cache.Id] or 0) > now then
		RewardService.notify(player, Cfg.Text.CacheEmpty)
		return
	end
	local readyAt = now + Cfg.Cache.CooldownSeconds
	d.Caches[cache.Id] = readyAt
	RewardService.report(player, "Treasure", 1) -- daily quests
	player:SetAttribute(`Cache_{cache.Id}`, readyAt)
	local range = Cfg.Cache.Coins[cache.Region]
	local coins = rng:NextInteger(range.Min, range.Max)
	local res = rng:NextInteger(Cfg.Cache.Resources.Min, Cfg.Cache.Resources.Max)
	grant(player, {
		Coins = coins,
		Xp = Cfg.Cache.Xp,
		Wood = if rng:NextNumber() < 0.5 then res else nil,
		Stone = if rng:NextNumber() >= 0.5 then res else nil,
	}, "Cache")
	RewardService.notify(player, fill(Cfg.Text.CacheOpened, { coins = coins }))
end

local function readLore(player: Player, lore: Cfg.Lore)
	if not canReach(player, lore.Position) then
		return
	end
	local d = disc(player)
	if not d or d.Lore[lore.Id] then
		return -- the client shows the text again; only the first read pays
	end
	d.Lore[lore.Id] = true
	mirror(player, d)
	grant(player, Cfg.LoreReward, "Lore")
	local all = true
	for _, l in Cfg.Lore do
		if not d.Lore[l.Id] then
			all = false
			break
		end
	end
	if all then
		grant(player, Cfg.LoreCompleteReward, "LoreComplete")
		RewardService.notify(player, Cfg.Text.LoreAll)
	end
end

-- ── travel ─────────────────────────────────────────────────────────────

local function arrivePoint(placeId: string): CFrame
	local stone = waystoneAt[placeId]
	local place = placeById[placeId]
	local yaw = math.rad(place.Yaw)
	local base = CFrame.new(stone + Vector3.new(0, TOP, 0)) * CFrame.Angles(0, yaw, 0)
	return base * CFrame.new(Cfg.Waystone.ArriveOffset)
end

local function travel(player: Player, id: any)
	local place = placeById[id]
	if not place then
		return
	end
	local d = disc(player)
	if not d or not d.Places[place.Id] then
		RewardService.notify(player, Cfg.Text.TravelLocked)
		return
	end
	local now = os.clock()
	local character = player.Character
	local downed = character ~= nil and ActionState.get(character) == "Downed"
	if
		downed
		or not alive(player)
		or not inWorld(player)
		or now - (lastTravel[player] or -math.huge) < Cfg.Waystone.TravelCooldown
	then
		RewardService.notify(player, Cfg.Text.TravelBusy)
		return
	end
	local atStone = false
	for placeId, stone in waystoneAt do
		if d.Places[placeId] and near(player, stone, Cfg.Waystone.UseRange) then
			atStone = true
			break
		end
	end
	if not atStone then
		RewardService.notify(player, Cfg.Text.TravelFar)
		return
	end
	lastTravel[player] = now
	if character then
		character:PivotTo(arrivePoint(place.Id))
	end
end

-- ── respawn at the nearest attuned waystone ────────────────────────────

local fellAt: { [Player]: Vector3 } = {}
-- players in their join window and the rest point they wake at (see "coming back" below)
local joining: { [Player]: { point: ReturnPoints.Point, untilClock: number, told: boolean } } = {}

local function hookDeath(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.Died:Connect(function()
			joining[player] = nil -- a death while joining: the death respawn below decides where they wake
			local root = character:FindFirstChild("HumanoidRootPart")
			local zone = player:GetAttribute("Zone")
			-- open world only, never in town or an arena run (those keep their own spawns)
			if root and root:IsA("BasePart") and zone ~= "Town" and inWorld(player) then
				fellAt[player] = root.Position
			end
		end)
	end
end

local function watchDeaths(player: Player)
	if player.Character then
		task.spawn(hookDeath, player, player.Character)
	end
	player.CharacterAdded:Connect(function(character: Model)
		local spot = fellAt[player]
		fellAt[player] = nil
		task.spawn(hookDeath, player, character)
		local d = disc(player)
		if not spot or not d then
			return
		end
		-- the region you fell in: a world zone (Frostfang, Ember) or the meadow round the town
		local zone = WorldZones.zoneAt(spot)
		local region = if zone then zone.Id else "Meadow"
		local best, bestDistance = nil, math.huge
		for placeId, stone in waystoneAt do
			local distance = (Vector3.new(stone.X, 0, stone.Z) - Vector3.new(spot.X, 0, spot.Z)).Magnitude
			-- Asta's fresh run 3.12: a death in Frostfang or at Charger Ridge before finding their stones
			-- meant a 47-67 s walk back from the town. Any waystone counts now, found or not.
			local place = placeById[placeId]
			local sameRegion = place ~= nil and place.Region == region
			if sameRegion and (d.Places[placeId] or Cfg.Waystone.RespawnAtUnfound) and distance < bestDistance then
				best, bestDistance = placeId, distance
			end
		end
		-- Asta's fresh run 3.12: a death at Charger Ridge woke you on the plaza (nearer as the crow flies),
		-- then a 47-67 s walk out through the gate and round the walls. You fell outside the walls
		-- (fellAt is never set in town), so the nearest stone, at worst the one outside the gate, is
		-- always the shorter walk.
		if not best then
			return
		end
		-- after the spawn location placed the character (and its own scripts ran)
		task.defer(function()
			local root = character:WaitForChild("HumanoidRootPart", 5)
			if root and character.Parent and alive(player) then
				character:PivotTo(arrivePoint(best))
				RewardService.notify(player, fill(Cfg.Text.RespawnAt, { name = placeById[best].Name }))
			end
		end)
	end)
end

-- ── coming back after leaving (Nir 4.12) ───────────────────────────────
-- The save keeps the nearest rest point while you are alive outside the walls (trackReturn, every
-- tick), and clears it in town. On join the point is read once (onJoinLoaded) and every spawn in the
-- join window lands there: the first auto-spawn and the saved-class respawn right after it.

local RETURN_SAVE_EVERY = 60 -- seconds: refresh the saved time this often while the point stays the same

local function returnCFrame(point: ReturnPoints.Point): CFrame
	if point.Kind == "Waystone" and waystoneAt[point.Id] then
		return arrivePoint(point.Id)
	end
	local base = CFrame.new(point.At.X, TOP, point.At.Z) * CFrame.Angles(0, math.rad(point.Yaw), 0)
	return base * CFrame.new(Cfg.Return.CacheArriveOffset)
end

local function tutorialDone(data: { [string]: any }): boolean
	local step = data.TutorialStep
	return type(step) == "number" and step >= UiConfig.Tutorial.DoneStep
end

-- Puts a joining character at its rest point, once its own spawn has placed it.
local function placeOnJoin(player: Player, character: Model)
	local entry = joining[player]
	if not entry or os.clock() > entry.untilClock then
		return
	end
	task.defer(function()
		local root = character:WaitForChild("HumanoidRootPart", 5)
		if not root or not character.Parent or player.Character ~= character or not alive(player) then
			return
		end
		MovementService.exempt(character, 2) -- a server move, so the movement check is told
		character:PivotTo(returnCFrame(entry.point))
		if not entry.told then
			entry.told = true
			-- Said when they first walk, not now: the title screen and the class select hide the HUD
			-- on join, so a notice sent at spawn would be gone before they ever see it.
			local from = (root :: BasePart).Position
			task.spawn(function()
				local deadline = os.clock() + 600
				while player.Parent and os.clock() < deadline do
					task.wait(0.5)
					local now = rootOf(player)
					if now and Vector3.new(now.Position.X - from.X, 0, now.Position.Z - from.Z).Magnitude > 4 then
						-- calm: the client holds it until the Daily Reward card and story lines are gone
						local text = fill(Cfg.Text.WelcomeBack, { name = entry.point.Name })
						Remotes.fireClient("StageEvent", player, "Notice", { text = text, calm = true })
						return
					end
				end
			end)
		end
	end)
end

local function onJoinLoaded(player: Player, data: { [string]: any })
	local d = disc(player)
	if not d or not Cfg.Return.Enabled then
		return
	end
	local point = ReturnPoints.resolve(d.Return, os.time())
	-- mid-tutorial: the tutorial starts in town and walks you out (its flow stays as it is)
	if not point or not tutorialDone(data) then
		d.Return = nil
		return
	end
	joining[player] = { point = point, untilClock = os.clock() + Cfg.Return.JoinWindowSeconds, told = false }
	print(`[WorldDiscovery] {player.Name} returns near {point.Id}`)
	if player.Character then
		placeOnJoin(player, player.Character)
	end
	task.delay(Cfg.Return.JoinWindowSeconds + 1, function()
		joining[player] = nil
	end)
end

-- Every tick: keep the save's rest point up to date (no change while joining, dead or downed).
local function trackReturn(player: Player, d: Disc, at: Vector3)
	if joining[player] then
		return
	end
	if player:GetAttribute("Zone") == "Town" then
		d.Return = nil
		return
	end
	local character = player.Character
	if not alive(player) or (character and ActionState.get(character) == "Downed") then
		return
	end
	local point = ReturnPoints.nearest(at)
	if not point then
		return
	end
	local now = os.time()
	local saved = d.Return
	if not saved or saved.Id ~= point.Id or now - saved.At >= RETURN_SAVE_EVERY then
		d.Return = { Id = point.Id, At = now }
	end
end

-- ── building ───────────────────────────────────────────────────────────

-- WorldZones scatters trees, rocks and crystals at random; clear the ones standing in our builds.
local CLEARABLE = {
	Pine = true,
	BurntTree = true,
	Rock = true,
	RockCap = true,
	Crystal = true,
	Basalt = true,
	Vent = true,
}

local function clearZoneProps(spots: { { at: Vector3, r: number } }, treeSpots: { { at: Vector3, r: number } })
	local removed = 0
	-- forest trees (TownService) only where a hidden treasure is built
	local town = workspace:FindFirstChild("Town")
	local trees = town and town:FindFirstChild("Trees")
	if trees then
		for _, tree in trees:GetChildren() do
			local pos = if tree:IsA("Model") then tree:GetPivot().Position else nil
			if tree.Name == "Tree" and pos then
				for _, s in treeSpots do
					if Vector3.new(pos.X - s.at.X, 0, pos.Z - s.at.Z).Magnitude < s.r then
						tree:Destroy()
						removed += 1
						break
					end
				end
			end
		end
	end
	local zones = workspace:FindFirstChild(WorldZonesConfig.FolderName)
	if not zones then
		return
	end
	for _, zoneFolder in zones:GetChildren() do
		for _, child in zoneFolder:GetChildren() do
			local isPatch = string.sub(child.Name, 1, 5) == "Patch"
			if CLEARABLE[child.Name] or isPatch then
				local pos = if child:IsA("Model")
					then child:GetPivot().Position
					elseif child:IsA("BasePart") then child.Position
					else nil
				if pos then
					for _, s in spots do
						local flat = Vector3.new(pos.X - s.at.X, 0, pos.Z - s.at.Z)
						if flat.Magnitude < s.r then
							child:Destroy()
							removed += 1
							break
						end
					end
				end
			end
		end
	end
	if removed > 0 then
		print(`[WorldDiscovery] cleared {removed} zone props from landmark spots`)
	end
end

local function tagLandmark(inst: Instance, label: string, kind: string)
	inst:SetAttribute("Label", label)
	inst:SetAttribute("Kind", kind)
	CollectionService:AddTag(inst, "Landmark")
end

local function build(folder: Folder)
	local rng = Random.new(2026)
	local ground = function(p: Vector3): Vector3
		return Vector3.new(p.X, TOP, p.Z)
	end

	-- clear WorldZones props first (landmarks, waystones, lore stones, caches in the zones)
	local spots: { { at: Vector3, r: number } } = {}
	for _, place in Cfg.Places do
		if place.Clear > 0 then
			table.insert(spots, { at = place.Center, r = place.Clear })
		end
		table.insert(spots, { at = place.Waystone, r = 9 })
	end
	for _, lore in Cfg.Lore do
		table.insert(spots, { at = lore.Position, r = 6 })
	end
	for _, cache in Cfg.Caches do
		table.insert(spots, { at = cache.Position, r = 6 })
	end
	local treeSpots: { { at: Vector3, r: number } } = {}
	-- New-player audit 5.12 (Asta): a hero woke at the Grove waystone wedged between the stone and a
	-- forest tree and could not move for ~50 s. Forest trees never stand round a waystone or the spot
	-- you arrive (and wake) at in front of it.
	for _, place in Cfg.Places do
		local yaw = CFrame.Angles(0, math.rad(place.Yaw), 0)
		local arrive = place.Waystone + yaw:VectorToWorldSpace(Vector3.new(0, 0, Cfg.Waystone.ArriveOffset.Z))
		table.insert(treeSpots, { at = place.Waystone, r = 9 })
		table.insert(treeSpots, { at = arrive, r = 8 })
		table.insert(spots, { at = arrive, r = 6 })
	end
	for _, secret in Cfg.Secrets do
		if secret.Position.Magnitude > 0 then
			local spot = { at = secret.Position, r = secret.Clear or 8 }
			table.insert(spots, spot)
			if secret.Build then
				table.insert(treeSpots, spot)
			end
		end
	end
	local isle = Cfg.MoltenIsle
	table.insert(spots, { at = isle.Center, r = isle.LavaOuterRadius + 6 })
	clearZoneProps(spots, treeSpots)

	-- landmarks
	for _, place in Cfg.Places do
		local m: Model? = nil
		if place.Build == "Tower" then
			m = Props.tower(folder, ground(place.Center), rng)
		elseif place.Build == "Titan" then
			local titan, palm = Props.titan(folder, ground(place.Center), place.Yaw)
			m = titan
			secretSpot.TitanPalm = palm
		elseif place.Build == "Forge" then
			local forge, hoard = Props.forge(folder, ground(place.Center), place.Yaw, rng)
			m = forge
			secretSpot.ForgeVault = hoard
		end
		if m then
			m:SetAttribute("PlaceId", place.Id)
		end
		-- the waystone faces the landmark's way; the compass shows it with the place's name
		local stoneModel, stone = Props.waystone(folder, ground(place.Waystone), place.Yaw)
		stoneModel:SetAttribute("PlaceId", place.Id)
		tagLandmark(stoneModel, place.Name, "Waystone")
		waystoneAt[place.Id] = place.Waystone
		local p = prompt(stone, "WaystonePrompt", "Travel", "Waystone", 0)
		p:SetAttribute("PlaceId", place.Id)
		p.Triggered:Connect(function(player: Player)
			-- discovery happens by walking close; touching the stone also counts (e.g. after a respawn)
			if near(player, place.Waystone, Cfg.Waystone.UseRange) then
				discover(player, place)
			end
		end)
	end

	-- secret sets
	for _, secret in Cfg.Secrets do
		local builder = if secret.Build then (TreasureProps :: any)[secret.Build] else nil
		if builder then
			local at, yaw = (builder :: TreasureProps.Builder)(folder, ground(secret.Position), secret.Yaw, rng)
			secretSpot[secret.Id] = at
			secretYaw[secret.Id] = yaw
		elseif secret.Id == "FairyRing" then
			Props.fairyRing(folder, ground(secret.Position), rng)
			secretSpot[secret.Id] = secret.Position
		elseif secret.Id == "HollowLog" then
			secretSpot[secret.Id] = Props.hollowLog(folder, ground(secret.Position), secret.Yaw)
		elseif secret.Id == "MoltenIsle" then
			Props.moltenIsle(
				folder,
				ground(isle.Center),
				isle.IslandRadius,
				isle.LavaOuterRadius,
				isle.BridgeYaw,
				isle.BridgeWidth
			)
			secretSpot[secret.Id] = secret.Position
		elseif secret.Position.Magnitude > 0 then
			secretSpot[secret.Id] = secret.Position
		end
	end
	for _, secret in Cfg.Secrets do
		local at = secretSpot[secret.Id]
		if at then
			local chest = Props.chest(folder, at, secretYaw[secret.Id] or secret.Yaw, "Secret")
			chest:SetAttribute("SecretId", secret.Id)
			if secret.NightOnly then
				chest:SetAttribute("NightOnly", true)
			end
			local hold = 0.5
			if secret.Frozen then
				local ice = Props.iceBlock(chest, at)
				ice:SetAttribute("SecretIce", true)
				hold = 1.6
			end
			local p = prompt(
				chest.PrimaryPart :: BasePart,
				"SecretPrompt",
				if secret.Frozen then "Break ice" else "Open",
				secret.Name,
				hold
			)
			p:SetAttribute("SecretId", secret.Id)
			p.Triggered:Connect(function(player: Player)
				openSecret(player, secret)
			end)
		end
	end

	-- supply caches
	for _, cache in Cfg.Caches do
		local chest = Props.chest(folder, ground(cache.Position), cache.Yaw, "Cache")
		chest:SetAttribute("CacheId", cache.Id)
		local p = prompt(chest.PrimaryPart :: BasePart, "CachePrompt", "Open", "Supply cache", 0.3)
		p:SetAttribute("CacheId", cache.Id)
		p.Triggered:Connect(function(player: Player)
			openCache(player, cache)
		end)
	end

	-- lore stones
	for _, lore in Cfg.Lore do
		local _, slab = Props.loreStone(folder, ground(lore.Position), lore.Yaw)
		local p = prompt(slab, "LorePrompt", "Read", lore.Title, 0)
		p:SetAttribute("LoreId", lore.Id)
		p.Triggered:Connect(function(player: Player)
			readLore(player, lore)
		end)
	end
end

-- ── per-player checks ──────────────────────────────────────────────────

local function onIsleLava(p: Vector3): boolean
	local isle = Cfg.MoltenIsle
	local flat = Vector3.new(p.X - isle.Center.X, 0, p.Z - isle.Center.Z).Magnitude
	if flat <= isle.IslandRadius or flat >= isle.LavaOuterRadius then
		return false
	end
	-- on the causeway (in its local space: x across, -z out from the island)?
	local along = CFrame.new(isle.Center) * CFrame.Angles(0, math.rad(isle.BridgeYaw), 0)
	local o = along:PointToObjectSpace(Vector3.new(p.X, isle.Center.Y, p.Z))
	if math.abs(o.X) <= isle.BridgeWidth / 2 + 0.4 and o.Z < 0 then
		return false
	end
	return true
end

local function tick()
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local d = if root then disc(player) else nil
		if root and d and inWorld(player) then
			local p = root.Position
			if Cfg.Return.Enabled then
				trackReturn(player, d, p)
			end
			for _, place in Cfg.Places do
				if not d.Places[place.Id] and place.DiscoverRadius > 0 then
					local flat = Vector3.new(p.X - place.Center.X, 0, p.Z - place.Center.Z)
					if flat.Magnitude <= place.DiscoverRadius then
						discover(player, place)
					end
				end
			end
			-- the Molten Isle's lava burns like the Wastes' rivers (the causeway is safe)
			local lava = WorldZonesConfig.Lava
			if p.Y < lava.RootHeight and onIsleLava(p) then
				local character = player.Character
				if character then
					HealthService.applyDamage(character, lava.Damage, { lingering = true, guardable = false })
					local now = os.clock()
					if now - (lastBurnWarn[player] or 0) > 3 then
						lastBurnWarn[player] = now
						RewardService.notify(player, WorldZonesConfig.Text.Burning)
					end
				end
			end
		end
	end
end

local function validateTravel(id: any, ...: any): boolean
	return select("#", ...) == 0 and Validate.isString(id, 32) and placeById[id] ~= nil
end

function WorldDiscoveryService.start()
	for _, place in Cfg.Places do
		placeById[place.Id] = place
	end
	for _, cache in Cfg.Caches do
		cacheById[cache.Id] = cache
	end

	local folder = Instance.new("Folder")
	folder.Name = Cfg.FolderName
	folder:SetAttribute("PerfSweep", true) -- WorldPerf: small static parts lose shadows, no touch events
	folder.Parent = workspace
	build(folder)

	PlayerData.onLoaded(function(player: Player, data: any)
		local d = disc(player)
		if not d then
			return
		end
		for _, place in Cfg.Places do
			if place.DiscoverRadius <= 0 then
				d.Places[place.Id] = true -- the town's waystone is attuned from the start
			end
		end
		mirror(player, d)
		onJoinLoaded(player, data)
	end)
	Players.PlayerAdded:Connect(function(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			placeOnJoin(player, character)
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function(character: Model)
			placeOnJoin(player, character)
		end)
	end
	if Cfg.Waystone.RespawnAtNearest then
		Players.PlayerAdded:Connect(watchDeaths)
		for _, player in Players:GetPlayers() do
			watchDeaths(player)
		end
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		lastTravel[player] = nil
		fellAt[player] = nil
		lastBurnWarn[player] = nil
		joining[player] = nil
	end)

	Remotes.onEvent("WaystoneTravel", validateTravel, travel)

	task.spawn(function()
		while true do
			local ok, err = pcall(function()
				tick()
			end)
			if not ok then
				warn(`[WorldDiscovery] tick failed: {err}`)
			end
			task.wait(Cfg.CheckSeconds)
		end
	end)
	print(`World discovery built ({#folder:GetDescendants()} instances)`)
end

return WorldDiscoveryService
