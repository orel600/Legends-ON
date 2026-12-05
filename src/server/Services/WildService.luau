--!strict
-- Wild lands: creature camps in the forest outside the town walls (WildConfig). Server only.
-- Each camp is a small low-poly campsite (fire, tents, a banner) that is always there; its creatures
-- only exist while a player is near (ActivateRange), so an empty world costs nothing.
--   Idle    -> a player comes near: spawn the camp's groups (+ NightExtra at night)
--   Awake   -> every creature of the camp's leash room is dead: Cleared (coins for everyone near)
--           -> nobody near for SleepSeconds, or the creatures vanished (e.g. a debug clear): Idle again
--   Cleared -> after RespawnSeconds: Idle (it wakes again when someone comes near)
-- Creatures are ordinary CreatureService creatures with runId WildConfig.RunId and their own leash
-- room (ArenaService.setRegion), so they use the same AI, telegraphs, hit feedback and kill credit.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TownClock = require(ReplicatedStorage.Shared.TownClock)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local ZoneMonsterConfig = require(ReplicatedStorage.Shared.Config.ZoneMonsterConfig)
local WildLooksConfig = require(ReplicatedStorage.Shared.Config.WildLooksConfig)
local WildMotionConfig = require(ReplicatedStorage.Shared.Config.WildMotionConfig)
local ArenaService = require(script.Parent.ArenaService)
local CreatureService = require(script.Parent.CreatureService)
local HealthService = require(script.Parent.HealthService)
local KillCredit = require(script.Parent.KillCredit)
local ModelSwap = require(script.Parent.ModelSwap)
local RewardService = require(script.Parent.RewardService)
local TownProps = require(script.Parent.TownProps)
local WildLooks = require(script.Parent.WildLooks)

local Pal = TownConfig.Palette
local part = TownProps.part
local DECOR: TownProps.PartOpts = { decor = true }
local DECOR_NOCOLLIDE: TownProps.PartOpts = { decor = true, collide = false }

type State = "Idle" | "Awake" | "Cleared"
type CampState = {
	def: WildConfig.Camp,
	room: number,
	state: State,
	readyAt: number, -- os.clock(): Cleared -> Idle
	lastNearAt: number,
	kills: number, -- creatures of this camp finished since it woke
	lastKiller: Player?, -- credited for the clear even if they went down / died right after
	fighters: { [Player]: boolean }, -- hit one of its creatures since it woke: only they get the clear
	night: boolean, -- woke at night (pays NightCoinScale)
}

local WildService = {}

-- Camp-clear listeners (WildBountyService): every player near the camp when it is cleared.
type ClearedListener = (player: Player, campId: string, night: boolean) -> ()
local clearedListeners: { ClearedListener } = {}

function WildService.onCampCleared(listener: ClearedListener)
	table.insert(clearedListeners, listener)
end

-- Camp-wake listeners (WildEliteService): a camp just spawned its creatures.
export type WokeInfo = {
	campId: string,
	room: number,
	position: Vector3,
	night: boolean,
	healthScale: number,
	damageScale: number, -- the camp's DamageScale (1 = none); the pack leader must carry it too
	creatureType: string, -- the camp's first group type
	-- Asta 3.12: a camp with GentleUntilStep, woken by someone whose story hasn't passed that step:
	-- no night extra, no pack leader, no elite, every member Common (its first real try is a fair fight)
	gentle: boolean,
}
type WokeListener = (info: WokeInfo) -> ()
local wokeListeners: { WokeListener } = {}

-- StoryService answers "has this player finished story step X?" (it requires us, so it registers).
local storyStepDone: ((player: Player, stepId: string) -> boolean)? = nil
function WildService.setStoryCheck(check: (player: Player, stepId: string) -> boolean)
	storyStepDone = check
end

function WildService.onCampWoke(listener: WokeListener)
	table.insert(wokeListeners, listener)
end

local camps: { CampState } = {}
local campByRoom: { [number]: CampState } = {}

local function isNight(): boolean
	return TownClock.isNight(Lighting.ClockTime)
end

local function fill(template: string, name: string, coins: number): string
	return (string.gsub(string.gsub(template, "{name}", name), "{coins}", tostring(coins)))
end

-- ── the campsite (always visible) ──────────────────────────────────────

local function buildCamp(parent: Instance, def: WildConfig.Camp)
	local m = Instance.new("Model")
	m.Name = def.Id
	m.Parent = parent
	local g = def.Position
	local rng = Random.new(#def.Id * 97)

	-- trampled dirt clearing
	part(
		m,
		"Clearing",
		Vector3.new(0.2, 30, 30),
		CFrame.new(g + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Pal.Dirt,
		Enum.Material.Ground,
		{ decor = true, shape = Enum.PartType.Cylinder }
	)

	-- fire pit: a ring of stones, crossed logs, a fire and a warm light
	for i = 1, 8 do
		local a = (i / 8) * math.pi * 2
		local s = rng:NextNumber(0.9, 1.3)
		part(
			m,
			"Stone",
			Vector3.new(s, s * 0.7, s),
			CFrame.new(g + Vector3.new(math.cos(a) * 2.2, 0.35, math.sin(a) * 2.2))
				* CFrame.Angles(0, rng:NextNumber(0, math.pi), rng:NextNumber(-0.2, 0.2)),
			Pal.StoneDark,
			Enum.Material.Slate,
			DECOR
		)
	end
	for i = 0, 1 do
		part(
			m,
			"Log",
			Vector3.new(0.6, 0.6, 3),
			CFrame.new(g + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, math.rad(45 + i * 90), 0),
			Pal.WoodDark,
			Enum.Material.Wood,
			DECOR
		)
	end
	local embers = part(
		m,
		"Embers",
		Vector3.new(1.6, 0.3, 1.6),
		CFrame.new(g + Vector3.new(0, 0.75, 0)),
		Color3.fromRGB(255, 120, 40),
		Enum.Material.Neon,
		DECOR_NOCOLLIDE
	)
	local fire = Instance.new("Fire")
	fire.Size = 5
	fire.Heat = 7
	fire.Color = Color3.fromRGB(255, 150, 60)
	fire.SecondaryColor = Color3.fromRGB(255, 60, 20)
	fire.Parent = embers
	local light = Instance.new("PointLight")
	light.Range = 24
	light.Brightness = 2
	light.Color = Color3.fromRGB(255, 150, 70)
	light.Shadows = false
	light.Parent = embers

	-- two lean-to tents (wedges) facing the fire
	for i, yaw in { 35, 160 } do
		local a = math.rad(yaw)
		local at = g + Vector3.new(math.cos(a) * 9, 0, math.sin(a) * 9)
		local face = CFrame.lookAt(at, Vector3.new(g.X, at.Y, g.Z))
		part(
			m,
			"Tent",
			Vector3.new(5, 4, 5),
			face * CFrame.new(0, 2, 0) * CFrame.Angles(0, math.rad(180), 0),
			if i == 1 then Color3.fromRGB(120, 100, 76) else Color3.fromRGB(98, 84, 66),
			Enum.Material.Fabric,
			{ wedge = true }
		)
	end

	-- banner pole in the camp's colour, topped with a skull
	local poleAt = g + Vector3.new(-7, 0, -6)
	part(
		m,
		"Pole",
		Vector3.new(0.5, 9, 0.5),
		CFrame.new(poleAt + Vector3.new(0, 4.5, 0)),
		Pal.WoodDark,
		Enum.Material.Wood
	)
	part(
		m,
		"Banner",
		Vector3.new(0.15, 3.6, 2.2),
		CFrame.new(poleAt + Vector3.new(0, 6.6, 1.2)),
		def.Color,
		Enum.Material.Fabric,
		DECOR_NOCOLLIDE
	)
	local skull = part(
		m,
		"Skull",
		Vector3.new(1, 1, 1),
		CFrame.new(poleAt + Vector3.new(0, 9.5, 0)),
		Color3.fromRGB(226, 218, 196),
		Enum.Material.SmoothPlastic,
		{ decor = true, shape = Enum.PartType.Ball }
	)

	-- a few scattered bones
	for _ = 1, 4 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(4, 12)
		part(
			m,
			"Bone",
			Vector3.new(0.3, 0.3, 1.6),
			CFrame.new(g + Vector3.new(math.cos(a) * r, 0.2, math.sin(a) * r))
				* CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
			Color3.fromRGB(226, 218, 196),
			Enum.Material.SmoothPlastic,
			DECOR
		)
	end

	-- compass / minimap landmark (Gauche's tag contract)
	skull:SetAttribute("Label", def.Name)
	skull:SetAttribute("Kind", "Camp")
	CollectionService:AddTag(skull, "Landmark")
	m.PrimaryPart = embers
end

-- ── camp life ──────────────────────────────────────────────────────────

local function playersNear(position: Vector3, range: number): { Player }
	local near = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local combatant = character and HealthService.get(character)
		if
			root
			and root:IsA("BasePart")
			and combatant
			and combatant.alive
			and (root.Position - position).Magnitude <= range
		then
			table.insert(near, player)
		end
	end
	return near
end

local function livingIn(room: number): { Model }
	local list = {}
	local folder = workspace:FindFirstChild("Creatures")
	if not folder then
		return list
	end
	for _, model in folder:GetChildren() do
		if model:IsA("Model") and model:GetAttribute("Room") == room then
			local combatant = HealthService.get(model)
			if combatant and combatant.alive then
				table.insert(list, model)
			end
		end
	end
	return list
end

local function wake(camp: CampState, near: { Player })
	local def = camp.def
	camp.night = isNight()
	camp.kills = 0
	camp.lastKiller = nil
	camp.fighters = {}
	local gentle = false
	local check = storyStepDone
	if def.GentleUntilStep and check then
		for _, player in near do
			if not check(player, def.GentleUntilStep) then
				gentle = true
				break
			end
		end
	end
	-- Asta's fresh run 3.12: a gentle wake may also bring a smaller pack (GentleGroups)
	local groups = table.clone(if gentle and def.GentleGroups then def.GentleGroups else def.Groups)
	if camp.night and def.NightExtra and not gentle then
		table.insert(groups, def.NightExtra)
	end
	local damageScale = if gentle and def.GentleDamageScale then def.GentleDamageScale else def.DamageScale
	local total = 0
	for _, group in groups do
		total += group.Count
	end
	local index = 0
	for _, group in groups do
		if WaveConfig.CreatureTypes[group.Type] then
			for _ = 1, group.Count do
				index += 1
				local a = (index / total) * math.pi * 2
				local spot = def.Position
					+ Vector3.new(math.cos(a) * WildConfig.SpawnRadius, 0, math.sin(a) * WildConfig.SpawnRadius)
				local model = CreatureService.spawn(
					group.Type,
					spot,
					WildConfig.Wave,
					WildConfig.RunId,
					def.HealthScale,
					camp.room
				)
				if model and damageScale and damageScale ~= 1 then
					model:SetAttribute("CampDamageScale", damageScale)
				end
				if model and gentle then
					-- CreatureService: no full heal and no hit immunity on the way home (go-live run 5.12)
					model:SetAttribute("GentleCamp", true)
				end
			end
		else
			warn(`WildService: camp {def.Id} names unknown creature type "{group.Type}"`)
		end
	end
	camp.state = "Awake"
	local info: WokeInfo = {
		campId = def.Id,
		room = camp.room,
		position = def.Position,
		night = camp.night,
		healthScale = def.HealthScale,
		damageScale = damageScale or 1,
		creatureType = def.Groups[1].Type,
		gentle = gentle,
	}
	for _, listener in wokeListeners do
		local ok, err = pcall(listener, info)
		if not ok then
			warn(`WildService: camp-woke listener failed: {err}`)
		end
	end
	for _, player in near do
		RewardService.notify(
			player,
			if camp.night then `{def.Name} (night: more creatures, double coins)` else def.Name
		)
	end
end

local function sleep(camp: CampState)
	for _, model in livingIn(camp.room) do
		model:Destroy()
	end
	camp.state = "Idle"
end

local function tick()
	local now = os.clock()
	for _, camp in camps do
		local near = playersNear(camp.def.Position, WildConfig.ActivateRange)
		if #near > 0 then
			camp.lastNearAt = now
		end
		if camp.state == "Cleared" then
			if now >= camp.readyAt then
				camp.state = "Idle"
			end
		elseif camp.state == "Idle" then
			if #near > 0 then
				wake(camp, near)
			end
		elseif camp.state == "Awake" then
			local living = livingIn(camp.room)
			if #living == 0 then
				local killer = camp.lastKiller
				if #near == 0 and killer and killer.Parent then
					near = { killer } -- the last blow landed, then they fell: still their clear
				end
				if camp.kills > 0 and #near > 0 then
					local coins = camp.def.ClearCoins * (if camp.night then WildConfig.NightCoinScale else 1)
					local text = if camp.night then WildConfig.Text.ClearedNight else WildConfig.Text.Cleared
					-- only players who fought here get the clear (Vera 2.12: standing near paid out before)
					local fought: { Player } = {}
					for _, player in near do
						if camp.fighters[player] then
							table.insert(fought, player)
						end
					end
					for _, player in fought do
						RewardService.addCoins(player, coins, "wild camp")
						RewardService.notify(player, fill(text, camp.def.Name, coins))
						RewardService.report(player, "CampCleared", 1) -- daily quests
						for _, listener in clearedListeners do
							local ok, err = pcall(listener, player, camp.def.Id, camp.night)
							if not ok then
								warn(`WildService: camp-cleared listener failed: {err}`)
							end
						end
					end
					camp.state = "Cleared"
					camp.readyAt = now + WildConfig.RespawnSeconds
				else
					camp.state = "Idle" -- removed by something else (e.g. a debug clear): wake again later
				end
			elseif now - camp.lastNearAt >= WildConfig.SleepSeconds then
				sleep(camp)
			end
		end
	end
end

-- Forest skin on a wild camp creature's greybox body (WildLooksConfig.Creatures). A place with a
-- real creature model (ModelSwap's Visual, added right after parenting) keeps that model as it is.
-- A look with its own Model (and the place has it) wears that model instead of the pieces.
local function dress(model: Model)
	local room = model:GetAttribute("Room")
	local typeId = model:GetAttribute("Creature")
	if type(room) ~= "number" or not campByRoom[room] or type(typeId) ~= "string" then
		return
	end
	local look = WildLooksConfig.Creatures[typeId]
	local root = model:FindFirstChild("HumanoidRootPart")
	if not look or not root or not root:IsA("BasePart") then
		return
	end
	-- A real model for this look (wild only): replaces the greybox and the pieces.
	-- Asta 3.12: not where this camp wears a zone monster (Bog W2 = Bogspitter): ZoneMonsterService
	-- swapped the toad out a frame later but the creature kept the WildCreatureAnimator tag, so both
	-- animators gave up and the spitters never moved.
	local zoneTypes = ZoneMonsterConfig.Camps[campByRoom[room].def.Id]
	local zoneMonster = zoneTypes ~= nil and zoneTypes[typeId] ~= nil
	local def = WaveConfig.CreatureTypes[typeId]
	local ownModel = look.Model ~= nil and def ~= nil and not zoneMonster and ModelSwap.hasCreatureTemplate(look.Model)
	if model:FindFirstChild(ModelSwapConfig.VisualName) then
		if not ownModel then
			return -- the place's own model for this type stays as it is
		end
		-- Asta 4.12: since #222 the place also has Orel's arena creatures (Orel_Creatures W1..W10), and
		-- CreatureService puts that static W1/W2/W5 body on first. The wild look's rigged model wins.
		ModelSwap.removeCreature(model)
	end
	if ownModel and look.Model and def then
		if ModelSwap.applyCreature(model, typeId, def.Role, root, look.Model, look.ModelSize) then
			model:SetAttribute("WindupFillTransparency", 0.8) -- keeps the model readable in the windup flash
			model:SetAttribute("DisplayName", look.Name)
			-- Secre 5: its bones are posed by each client (WildCreatureAnimator); the corpse fades
			-- only after the fall (a leader's slower fall keeps its own, longer delay)
			if model:GetAttribute("CorpseFadeDelay") == nil then
				model:SetAttribute("CorpseFadeDelay", WildMotionConfig.DeathSeconds)
			end
			CollectionService:AddTag(model, WildMotionConfig.Tag)
			return
		end
	end
	root.Color = look.Body
	if look.BodyMaterial then
		root.Material = look.BodyMaterial
	end
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		head.Color = look.Head
	end
	if look.HideBody then
		-- a piece-built creature: a light windup fill (like the real models) keeps its look readable
		model:SetAttribute("WindupFillTransparency", 0.8)
		root.Transparency = 1
		if head and head:IsA("BasePart") then
			head.Transparency = 1
		end
	end
	model:SetAttribute("DisplayName", look.Name)
	local skin = Instance.new("Folder")
	skin.Name = "ForestSkin"
	skin.Parent = model
	WildLooks.attach(root, look.Pieces, skin, "Skin")
end

-- The camp Id whose leash room this is (nil = not a camp room).
function WildService.campIdForRoom(room: number): string?
	local camp = campByRoom[room]
	return if camp then camp.def.Id else nil
end

-- A camp that is up now (not in its cleared cooldown): its position, or nil (StoryService's level-gate goal).
function WildService.readyCampAt(campId: string): Vector3?
	for _, camp in camps do
		if camp.def.Id == campId then
			return if camp.state ~= "Cleared" then camp.def.Position else nil
		end
	end
	return nil
end

-- Did the camp of this room wake at night?
function WildService.isNightRoom(room: number): boolean
	local camp = campByRoom[room]
	return camp ~= nil and camp.night
end

function WildService.start()
	-- A folder with this name ALREADY in the place is leftover saved geometry from an older build
	-- (CLAUDE.md rule 13: an instance no file recreates). We build a second one beside it, and from
	-- then on workspace:FindFirstChild picks whichever comes first - while the stale props still
	-- answer raycasts, so arrows and line-of-sight checks hit them. Nothing is removed here: what
	-- is saved in someone's place is not ours to delete. One loud line instead (QUINN 2.12: a
	-- client raycast into Biter Den hit WildLands.WolfDen.Lair.LogStave, a part this code builds
	-- with CanQuery = false, so the part it hit cannot be the one this code built).
	local leftover = workspace:FindFirstChild(WildConfig.FolderName)
	if leftover then
		warn(
			`WildService: the place already has a "{WildConfig.FolderName}" folder `
				.. `({#leftover:GetDescendants()} descendants). It is not built by this code: remove it `
				.. "in Studio and save the place. Until then its props block shots and line of sight, and "
				.. "the camp dressing may be applied to it instead of to ours."
		)
	end
	local folder = Instance.new("Folder")
	folder.Name = WildConfig.FolderName
	folder.Parent = workspace

	for i, def in WildConfig.Camps do
		local room = WildConfig.FirstRoomId + i
		ArenaService.setRegion(room, def.Position, WildConfig.CampHalfSize, WildConfig.CampHeight)
		buildCamp(folder, def)
		local camp: CampState = {
			def = def,
			room = room,
			state = "Idle",
			readyAt = 0,
			lastNearAt = 0,
			kills = 0,
			fighters = {},
			night = false,
		}
		table.insert(camps, camp)
		campByRoom[room] = camp
	end

	local creatures = workspace:FindFirstChild("Creatures") or workspace:WaitForChild("Creatures", 30)
	if creatures then
		creatures.ChildAdded:Connect(function(child: Instance)
			if child:IsA("Model") then
				task.defer(function() -- after ModelSwap.applyCreature (same frame as parenting)
					if child.Parent then
						dress(child)
					end
				end)
			end
		end)
	else
		warn("WildService: workspace.Creatures missing, creature dressing off")
	end

	-- Anyone who hits a camp creature fights there (the clear is theirs too, even support players).
	HealthService.onDamaged(function(target: HealthService.Combatant, amount: number, info: HealthService.DamageInfo)
		local room = target.model:GetAttribute("Room")
		local camp = if type(room) == "number" then campByRoom[room] else nil
		if camp and info.attackerPlayer and amount > 0 and target.team == "Creatures" then
			camp.fighters[info.attackerPlayer] = true
		end
	end)

	-- Zora 2: a camp's DamageScale (Rotting Grove for chapter 2 heroes); split halves keep it
	HealthService.addDamageModifier("wildCamp", function(_target, amount, info)
		local scale = if info.attacker then info.attacker:GetAttribute("CampDamageScale") else nil
		return if type(scale) == "number" then amount * scale else amount
	end)

	-- Kill coins go to the player whose hit finished a camp creature and to its helpers (KillCredit).
	HealthService.onDied(function(target: HealthService.Combatant, info: HealthService.DamageInfo?)
		local room = target.model:GetAttribute("Room")
		local camp = if type(room) == "number" then campByRoom[room] else nil
		if not camp or target.team ~= "Creatures" then
			return
		end
		camp.kills += 1
		local player = if info then info.attackerPlayer else nil
		if player then
			camp.lastKiller = player
		end
		-- the killer and everyone who helped (KillCredit) get the kill coins
		for _, credited in KillCredit.credited(target, info) do
			RewardService.addCoins(
				credited,
				WildConfig.KillCoins * (if camp.night then WildConfig.NightCoinScale else 1),
				"wild kill"
			)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(WildConfig.TickSeconds)
			local ok, err = pcall(tick)
			if not ok then
				warn(`WildService: tick failed: {err}`)
			end
		end
	end)
end

return WildService
