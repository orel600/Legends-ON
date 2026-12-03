--!strict
-- Monster packs and rarity tiers in the wild (Nir 1.12; numbers in WildPackConfig + RarityConfig).
-- Server only. When a camp wakes (WildService.onCampWoke, i.e. only while a player is near):
--   * each creature it spawned rolls a tier (Common / Uncommon / Rare) -> health, damage, reward
--   * a LEADER spawns at the campfire: the camp's headline creature, at least one tier above the
--     pack's best, bigger, with a crown tag ("♛ Rare Biter Leader")
--   * while nobody fights the pack, the leader wanders the camp area and the pack follows in a loose
--     ring behind it (CreatureService.setHome: the normal AI walks them there)
--   * leader down: the pack falters (slower, weaker) and everyone near is told
-- Clients read the attributes Tier / TierName / TierColor / TierTagDistance (HealthBars draws the tag).
-- Loot hook: onTieredKill(listener) -> (player, tierId, model, position) for every tiered wild kill.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local WildEliteConfig = require(ReplicatedStorage.Shared.Config.WildEliteConfig)
local WildLooksConfig = require(ReplicatedStorage.Shared.Config.WildLooksConfig)
local WildPackConfig = require(ReplicatedStorage.Shared.Config.WildPackConfig)
local ZoneMonsterConfig = require(ReplicatedStorage.Shared.Config.ZoneMonsterConfig)
local CreatureService = require(script.Parent.CreatureService)
local HealthService = require(script.Parent.HealthService)
local LevelService = require(script.Parent.LevelService)
local RewardService = require(script.Parent.RewardService)
local WildService = require(script.Parent.WildService)

type TierId = RarityConfig.TierId

type Pack = {
	campId: string,
	room: number,
	center: Vector3, -- the campfire (ground)
	night: boolean,
	leader: Model?,
	leaderName: string,
	members: { Model },
	heading: number, -- radians: the way the leader last walked (members trail behind it)
	nextMoveAt: number,
	faltered: boolean,
}

local Cfg = WildPackConfig
local Tiers = RarityConfig.Tiers

local WildPackService = {}

type KillListener = (player: Player, tier: TierId, model: Model, position: Vector3) -> ()
local killListeners: { KillListener } = {}

-- Gear / loot systems: called for every tiered wild kill, with the player who landed the last hit.
function WildPackService.onTieredKill(listener: KillListener)
	table.insert(killListeners, listener)
end

local packs: { [number]: Pack } = {} -- by camp room
local rng = Random.new()

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

local function alive(model: Model?): boolean
	if not model or model.Parent == nil then
		return false
	end
	local combatant = HealthService.get(model)
	return combatant ~= nil and combatant.alive
end

local function roll(odds: { [string]: number }): TierId
	local total = 0
	for _, weight in odds do
		total += weight
	end
	local pick = rng:NextNumber(0, total)
	for _, id in RarityConfig.Order do
		local weight = odds[id]
		if weight then
			pick -= weight
			if pick <= 0 then
				return id
			end
		end
	end
	return "Common"
end

local function baseName(model: Model, typeId: string): string
	local shown = model:GetAttribute("DisplayName")
	if type(shown) == "string" and shown ~= "" then
		return shown
	end
	local look = WildLooksConfig.Creatures[typeId]
	return if look then look.Name else WildEliteConfig.TypeNames[typeId] or "Beast"
end

-- Tier stats + the tag attributes. The name is read a moment later: the forest skin / zone monster
-- look set DisplayName right after parenting (deferred).
local function applyTier(model: Model, tier: TierId, leader: boolean)
	local def = Tiers[tier]
	local combatant = HealthService.get(model)
	if combatant and def.Health ~= 1 then
		HealthService.setMaxHealth(model, math.max(1, math.round(combatant.maxHealth * def.Health)))
	end
	model:SetAttribute("Tier", tier)
	model:SetAttribute("TierReward", true) -- WildPackService pays its extra kill reward
	model:SetAttribute("TierDamageScale", def.Damage)
	model:SetAttribute("TierColor", def.Color)
	model:SetAttribute("TierTagDistance", if leader then Cfg.Tag.LeaderDistance else Cfg.Tag.MemberDistance)
	if def.Sparkle > 0 then
		local root = rootOf(model)
		if root then
			local e = Instance.new("ParticleEmitter")
			e.Name = "TierSparkle"
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Color = ColorSequence.new(def.Color)
			e.LightEmission = 0.8
			e.LightInfluence = 0
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
			e.Transparency =
				NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(0.8, 1.2)
			e.Speed = NumberRange.new(0.5, 1.5)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Rate = def.Sparkle
			e.Parent = root
		end
	end
	local typeId = model:GetAttribute("Creature")
	task.delay(0.2, function()
		if model.Parent == nil then
			return
		end
		local name = `{def.Name} {baseName(model, if type(typeId) == "string" then typeId else "")}`
		if leader then
			name = if Cfg.Leader.Crown ~= ""
				then `{Cfg.Leader.Crown} {name} {Cfg.Leader.Suffix}`
				else `{name} {Cfg.Leader.Suffix}`
		elseif tier == "Common" and not Cfg.TagCommon then
			return -- a plain member: just its bar (TagCommon)
		end
		model:SetAttribute("TierName", name)
	end)
end

-- Bigger leader. After the look is on (deferred), so a rigged zone monster scales with its model;
-- its own bar height attributes grow with it.
local function grow(model: Model, scale: number)
	task.delay(0.2, function()
		if model.Parent == nil then
			return
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local hip = if humanoid then humanoid.HipHeight else 0
		pcall(function()
			model:ScaleTo(model:GetScale() * scale)
		end)
		-- keep the feet on the ground whether or not ScaleTo scaled the hip height itself
		if humanoid and hip > 0 and math.abs(humanoid.HipHeight - hip * scale) > 0.01 then
			humanoid.HipHeight = hip * scale
		end
		for _, name in { ZoneMonsterConfig.BarOffsetAttribute, ZoneMonsterConfig.HeightAttribute } do
			local value = model:GetAttribute(name)
			if type(value) == "number" then
				model:SetAttribute(name, value * scale)
			end
		end
	end)
end

local function onCampWoke(info: WildService.WokeInfo)
	if not Cfg.Enabled then
		return
	end
	local members: { Model } = {}
	local best: TierId = "Common"
	local folder = workspace:FindFirstChild("Creatures")
	for _, model in (if folder then folder:GetChildren() else {}) do
		if
			model:IsA("Model")
			and model:GetAttribute("Room") == info.room
			and alive(model)
			and not model:GetAttribute("Tier")
		then
			local tier: TierId = if info.gentle
				then "Common"
				else roll(if info.night then Cfg.MemberOddsNight else Cfg.MemberOdds)
			applyTier(model, tier, false)
			if Tiers[tier].Rank > Tiers[best].Rank then
				best = tier
			end
			table.insert(members, model)
		end
	end

	if info.gentle then
		return -- a gentle wake (WildConfig GentleUntilStep): no pack leader, just the members
	end
	local leaderTier = RarityConfig.above(best, Cfg.Leader.TierStep, Cfg.Leader.MaxTier)
	if rng:NextNumber() < (if info.night then Cfg.Leader.LegendaryChanceNight else Cfg.Leader.LegendaryChance) then
		leaderTier = "Legendary"
	end
	local a = rng:NextNumber(0, math.pi * 2) -- beside the campfire, inside the members' ring
	local spot = info.position + Vector3.new(math.cos(a), 0, math.sin(a)) * Cfg.Leader.SpawnOffset
	-- the camp's leader dais (CampLairs, Yuno 2), when the camp has one: the leader starts on it
	local wild = workspace:FindFirstChild(WildConfig.FolderName)
	local campModel = if wild then wild:FindFirstChild(info.campId) else nil
	local dais = if campModel then campModel:GetAttribute("LeaderSpot") else nil
	if typeof(dais) == "Vector3" then
		spot = dais
	end
	local leader =
		CreatureService.spawn(info.creatureType, spot, WildConfig.Wave, WildConfig.RunId, info.healthScale, info.room)
	local leaderName = ""
	if leader then
		applyTier(leader, leaderTier, true)
		leader:SetAttribute("PackLeader", true)
		-- playtest 3.12: the leader skipped the camp's softening (Rotting Grove leader hit at full strength)
		if info.damageScale ~= 1 then
			leader:SetAttribute("CampDamageScale", info.damageScale)
		end
		if campModel then -- CampLairs tints the dais glow ring in the leader's tier colour
			for _, d in campModel:GetDescendants() do
				if d:IsA("BasePart") and d:HasTag("CampLeaderSpot") then
					d:SetAttribute("LeaderRarity", leaderTier)
				end
			end
		end
		grow(leader, Cfg.Leader.Scale)
		leaderName = `{Tiers[leaderTier].Name} {baseName(leader, info.creatureType)} {Cfg.Leader.Suffix}`
	end
	packs[info.room] = {
		campId = info.campId,
		room = info.room,
		center = info.position,
		night = info.night,
		leader = leader,
		leaderName = leaderName,
		members = members,
		heading = rng:NextNumber(0, math.pi * 2),
		nextMoveAt = os.clock() + rng:NextNumber(Cfg.Roam.PauseSeconds.Min, Cfg.Roam.PauseSeconds.Max),
		faltered = false,
	}
end

-- ── roaming ────────────────────────────────────────────────────────────

local function groundParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true -- walk-through camp clutter (CampLairs decor) is not ground
	local exclude: { Instance } = {}
	local creatures = workspace:FindFirstChild("Creatures")
	if creatures then
		table.insert(exclude, creatures)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	return params
end

-- Flat open ground near the camp's height at (x, z), else nil (a tent, a rock, a drop).
local function groundAt(center: Vector3, x: number, z: number, params: RaycastParams): Vector3?
	local hit = workspace:Raycast(Vector3.new(x, center.Y + 30, z), Vector3.new(0, -60, 0), params)
	if not hit or hit.Normal.Y < 0.9 or math.abs(hit.Position.Y - center.Y) > Cfg.Roam.GroundTolerance then
		return nil
	end
	return Vector3.new(x, center.Y, z)
end

local function anyFighting(pack: Pack): boolean
	if pack.leader and CreatureService.hasTarget(pack.leader) then
		return true
	end
	for _, model in pack.members do
		if CreatureService.hasTarget(model) then
			return true
		end
	end
	return false
end

local function roam(pack: Pack, now: number, params: RaycastParams)
	local leader = pack.leader
	if now < pack.nextMoveAt or not leader or not alive(leader) or anyFighting(pack) then
		return
	end
	pack.nextMoveAt = now + rng:NextNumber(Cfg.Roam.PauseSeconds.Min, Cfg.Roam.PauseSeconds.Max)
	local R = Cfg.Roam
	local goal: Vector3? = nil
	for _ = 1, R.Tries do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(R.MinFromCenter, R.Radius)
		goal = groundAt(pack.center, pack.center.X + math.cos(a) * d, pack.center.Z + math.sin(a) * d, params)
		if goal then
			break
		end
	end
	if not goal then
		return
	end
	local root = rootOf(leader)
	if root then
		local flat = (goal - root.Position) * Vector3.new(1, 0, 1)
		if flat.Magnitude > 0.5 then
			pack.heading = math.atan2(flat.Z, flat.X)
		end
	end
	CreatureService.setHome(leader, goal)
	-- members: a loose arc behind the leader, two rows if the pack is big
	local living = {}
	for _, model in pack.members do
		if alive(model) then
			table.insert(living, model)
		end
	end
	local behind = pack.heading + math.pi
	for i, model in living do
		local row = math.ceil(i / 4)
		local spread = (((i - 1) % 4) - 1.5) * 0.55
		local a = behind + spread
		local dist = R.Spacing * row
		local x = goal.X + math.cos(a) * dist
		local z = goal.Z + math.sin(a) * dist
		local spot = groundAt(pack.center, x, z, params) or goal
		CreatureService.setHome(model, spot)
	end
end

local function tick()
	local now = os.clock()
	local params: RaycastParams? = nil
	for room, pack in packs do
		local anyAlive = alive(pack.leader)
		for _, model in pack.members do
			anyAlive = anyAlive or alive(model)
		end
		if not anyAlive then
			packs[room] = nil -- cleared or put to sleep
			continue
		end
		params = params or groundParams()
		roam(pack, now, params :: RaycastParams)
	end
end

-- ── leader down, rewards, loot hook ───────────────────────────────────

local function falter(pack: Pack)
	if pack.faltered then
		return
	end
	pack.faltered = true
	for _, model in pack.members do
		if alive(model) then
			local speed = model:GetAttribute("SpeedScale")
			local base = if type(speed) == "number" then speed else nil
			if base == nil then
				local typeId = model:GetAttribute("Creature")
				local def = if type(typeId) == "string" then WaveConfig.CreatureTypes[typeId] else nil
				base = if def then def.MoveSpeedScale else 1
			end
			model:SetAttribute("SpeedScale", (base :: number) * Cfg.Falter.SpeedScale)
			model:SetAttribute("PackDamageScale", Cfg.Falter.DamageScale)
		end
	end
	local text = string.gsub(Cfg.Falter.Text, "{name}", pack.leaderName)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - pack.center).Magnitude <= WildConfig.ActivateRange then
			RewardService.notify(player, text)
		end
	end
end

local function onDied(target: HealthService.Combatant, info: HealthService.DamageInfo?)
	local model = target.model
	local tier = model:GetAttribute("Tier")
	if target.team ~= "Creatures" or type(tier) ~= "string" or not Tiers[tier :: TierId] then
		return
	end
	local room = model:GetAttribute("Room")
	local pack = if type(room) == "number" then packs[room] else nil
	if pack and pack.leader == model then
		falter(pack)
	end
	local player = if info then info.attackerPlayer else nil
	if not player then
		return
	end
	local def = Tiers[tier :: TierId]
	if model:GetAttribute("TierReward") == true then
		local night = pack ~= nil and pack.night
		local extra = def.Reward - 1
		local coins = math.round(WildConfig.KillCoins * extra * (if night then WildConfig.NightCoinScale else 1))
		if model:GetAttribute("PackLeader") == true then
			coins += Cfg.Leader.BonusCoins
		end
		if coins > 0 then
			RewardService.addCoins(player, coins, "wild tier kill")
		end
		if extra > 0 then
			LevelService.reward(player, "CreatureKill", extra) -- on top of LevelService's own kill XP
		end
	end
	local root = rootOf(model)
	local position = if root then root.Position else Vector3.zero
	for _, listener in killListeners do
		local ok, err = pcall(listener, player, tier :: TierId, model, position)
		if not ok then
			warn(`WildPackService: tiered-kill listener failed: {err}`)
		end
	end
end

function WildPackService.start()
	WildService.onCampWoke(onCampWoke)
	HealthService.onDied(onDied)
	-- tiered and faltering pack creatures: their damage scales (elites keep their own EliteDamageScale)
	HealthService.addDamageModifier("wildPack", function(_target, amount, info)
		local attacker = info.attacker
		if not attacker then
			return amount
		end
		local tierScale = attacker:GetAttribute("TierDamageScale")
		local packScale = attacker:GetAttribute("PackDamageScale")
		return amount
			* (if type(tierScale) == "number" then tierScale else 1)
			* (if type(packScale) == "number" then packScale else 1)
	end)
	task.spawn(function()
		while true do
			task.wait(Cfg.Roam.TickSeconds)
			local ok, err = pcall(tick)
			if not ok then
				warn(`WildPackService: tick failed: {err}`)
			end
		end
	end)
end

return WildPackService
