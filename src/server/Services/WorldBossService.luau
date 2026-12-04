--!strict
-- The hourly world boss (WorldBossConfig). Server only.
-- Schedule: at every full hour (real clock) the next boss of the rotation wakes at its spot. Everyone
-- is told WarnSeconds before (workspace attributes for the client WorldBossHud + a compass marker),
-- and again when it wakes. It leaves if nobody comes near for LeaveSeconds, or after MaxAwakeSeconds.
-- The boss is an ordinary CreatureService creature (W10 body, its AI, telegraphs and hit feel),
-- dressed as a giant zone monster (ZoneMonsterService.wear), with powers from WildEliteService.adopt.
-- Rewards are shared: every player who hit it hard enough, or tanked it within RewardRange when it fell, gets coins,
-- XP, trophies and their own gear drops (GearLootService.dropFor). Decided here on the server only.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local WildEliteConfig = require(ReplicatedStorage.Shared.Config.WildEliteConfig)
local WorldBossConfig = require(ReplicatedStorage.Shared.Config.WorldBossConfig)
local WorldZonesConfig = require(ReplicatedStorage.Shared.Config.WorldZonesConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local ArenaService = require(script.Parent.ArenaService)
local CreatureService = require(script.Parent.CreatureService)
local GearLootService = require(script.Parent.GearLootService)
local HealthService = require(script.Parent.HealthService)
local MovementService = require(script.Parent.MovementService)
local PlayerService = require(script.Parent.PlayerService)
local RewardService = require(script.Parent.RewardService)
local WildEliteService = require(script.Parent.WildEliteService)
local ZoneMonsterService = require(script.Parent.ZoneMonsterService)

local Cfg = WorldBossConfig
local Attr = Cfg.Attributes

local WorldBossService = {}

type State = {
	state: "Idle" | "Coming" | "Awake",
	wakeAt: number, -- os.time() it wakes
	boss: WorldBossConfig.Boss?,
	model: Model?,
	awakeAt: number, -- os.clock()
	lastNearAt: number, -- os.clock()
	phase: number,
	reminded: boolean,
	marker: BasePart?,
	damage: { [Player]: number },
	hurt: { [Player]: boolean }, -- hit BY the boss (tanking counts as fighting)
	minionCount: number,
	postponed: number, -- seconds the next wake was pushed back for a Gnarlhorn fight
}

local s: State = {
	state = "Idle",
	wakeAt = 0,
	boss = nil,
	model = nil,
	awakeAt = 0,
	lastNearAt = 0,
	phase = 0,
	reminded = false,
	marker = nil,
	damage = {},
	hurt = {},
	minionCount = 0,
	postponed = 0,
}
local MAX_POSTPONE_SECONDS = 600 -- a Gnarlhorn fight delays the world boss at most this long

local forced: number? = nil -- Studio test hook: this rotation index wakes next

-- ── helpers ────────────────────────────────────────────────────────────

local function rootOf(model: Model?): BasePart?
	local root = model and model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function playersNear(position: Vector3, range: number): { Player }
	local near = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = rootOf(character)
		local combatant = character and HealthService.get(character)
		if root and combatant and combatant.alive and (root.Position - position).Magnitude <= range then
			table.insert(near, player)
		end
	end
	return near
end

local function ground(position: Vector3): Vector3
	local y = MovementService.groundY(position)
	return Vector3.new(position.X, if y then y else position.Y, position.Z)
end

local function fill(template: string, values: { [string]: string | number }): string
	return (
		string.gsub(template, "{(%w+)}", function(key: string)
			local v = values[key]
			return if v ~= nil then tostring(v) else `{key}`
		end)
	)
end

local function notifyAll(text: string)
	for _, player in Players:GetPlayers() do
		RewardService.notify(player, text)
	end
end

local function isAlive(model: Model?): boolean
	if not model or model.Parent == nil then
		return false
	end
	local combatant = HealthService.get(model)
	return combatant ~= nil and combatant.alive
end

-- The next wake time (os.time) after `now`.
local function nextWake(now: number): number
	local period = Cfg.PeriodSeconds
	return (math.floor((now - Cfg.OffsetSeconds) / period) + 1) * period + Cfg.OffsetSeconds
end

-- The rotation boss for a wake time: the same on every server.
local function bossFor(wakeAt: number): WorldBossConfig.Boss
	local index = forced or (math.floor(wakeAt / Cfg.PeriodSeconds) % #Cfg.Bosses + 1)
	return Cfg.Bosses[index]
end

local function setClientState(state: string?, boss: WorldBossConfig.Boss?, at: number?)
	workspace:SetAttribute(Attr.State, state)
	workspace:SetAttribute(Attr.At, at)
	workspace:SetAttribute(Attr.Name, if boss then boss.Name else nil)
	workspace:SetAttribute(Attr.Place, if boss then boss.Place else nil)
	workspace:SetAttribute(Attr.Color, if boss then boss.Color else nil)
end

local function clearRoom()
	local folder = workspace:FindFirstChild("Creatures")
	if not folder then
		return
	end
	for _, model in folder:GetChildren() do
		if model:IsA("Model") and model:GetAttribute("Room") == Cfg.Room then
			model:Destroy()
		end
	end
end

-- Compass / map marker (TownMap reads "Landmark" parts; WildSounds plays the horn when a Boss one
-- appears). Placed when the warning goes out, so players can walk there before it wakes.
local function placeMarker(boss: WorldBossConfig.Boss)
	if s.marker then
		s.marker:Destroy()
	end
	local marker = Instance.new("Part")
	marker.Name = "WorldBossSpot"
	marker.Size = Vector3.one
	marker.Transparency = 1
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker.Position = boss.Position + Vector3.new(0, 2, 0)
	marker:SetAttribute("Label", boss.Name)
	marker:SetAttribute("Kind", "Boss")
	marker.Parent = workspace
	CollectionService:AddTag(marker, "Landmark")
	s.marker = marker
end

local function finish()
	if s.marker then
		s.marker:Destroy()
		s.marker = nil
	end
	s.state = "Idle"
	s.model = nil
	s.boss = nil
	s.reminded = false
	table.clear(s.damage)
	table.clear(s.hurt)
	forced = nil
	setClientState(nil, nil, nil)
	s.wakeAt = nextWake(os.time())
	s.postponed = 0
end

-- ── phases ─────────────────────────────────────────────────────────────

local function phaseFractions(): { number }
	local def = WaveConfig.CreatureTypes[Cfg.Type]
	local list = {}
	for _, phase in (def and def.Phases or {}) :: { WaveConfig.CreaturePhase } do
		table.insert(list, phase.AtFraction)
	end
	return list
end
local PHASES = phaseFractions()

local function spawnMinions(boss: WorldBossConfig.Boss, around: Vector3)
	local m = boss.Minions
	for i = 1, m.Count do
		local a = (i / m.Count) * math.pi * 2
		-- kept inside its area (Asta 4.12, PR 237: helpers outside it looped "left room")
		local spot = ground(
			ArenaService.clampInsideRegion(Cfg.Room, around + Vector3.new(math.cos(a) * 9, 0, math.sin(a) * 9), 4)
		)
		local minion = CreatureService.spawn(m.Type, spot, WildConfig.Wave, WildConfig.RunId, 1, Cfg.Room)
		if minion and m.Monster then
			local monster, height = m.Monster, m.Height or 6
			task.defer(function() -- after ModelSwap.applyCreature
				if minion.Parent then
					ZoneMonsterService.wear(minion, monster, height)
				end
			end)
		end
	end
end

-- ── rewards ────────────────────────────────────────────────────────────

-- Gear still waiting for the loot fountain (LootDelaySeconds): leaving (or a shutdown) in that
-- window puts it straight into the bag instead of losing it (audit 2.12).
local pendingGear: { [Player]: number } = {}
local function keepPendingGear(only: Player?)
	for player, count in pendingGear do
		if only == nil or player == only then
			pendingGear[player] = nil
			local ok, err = pcall(GearLootService.giveNow, player, Cfg.GearTier, count)
			if not ok then
				warn(`WorldBossService: keeping pending gear failed: {err}`)
			end
		end
	end
end

local function onBossDied(boss: WorldBossConfig.Boss, model: Model, info: HealthService.DamageInfo?)
	local root = rootOf(model)
	local at = if root then root.Position else model:GetPivot().Position
	-- Shared by everyone who fought it: dealt at least BossMinShare of its health (Vera 2.12), or was near
	-- it when it fell AND got hit by it (a tank counts; audit 2.12). Standing by is not enough.
	local owners: { Player } = {}
	local combatant = HealthService.get(model)
	local need = if combatant then WildConfig.KillCredit.BossMinShare * combatant.maxHealth else 1
	for _, player in playersNear(at, Cfg.RewardRange) do
		if s.hurt[player] then
			table.insert(owners, player)
		end
	end
	for player, amount in s.damage do
		if player.Parent and amount >= need and not table.find(owners, player) then
			table.insert(owners, player)
		end
	end
	local killer = if info then info.attackerPlayer else nil
	if killer and killer.Parent and not table.find(owners, killer) then
		table.insert(owners, killer)
	end
	local top: Player?, topDamage = nil, 0
	for player, amount in s.damage do
		if player.Parent and amount > topDamage then
			top, topDamage = player, amount
		end
	end
	local floor = ground(at)
	for _, player in owners do
		RewardService.addCoins(player, Cfg.Coins, "world boss")
		WildEliteService.addXp(player, Cfg.Xp)
		RewardService.notify(player, fill(Cfg.Text.Slain, { name = boss.Short, coins = Cfg.Coins }))
		local count = Cfg.GearCount + (if player == top then Cfg.TopDamageGear else 0)
		-- Magna 8: the gear lands after the slow-motion fall and the loot fountain (BossFightFx)
		pendingGear[player] = (pendingGear[player] or 0) + count
		task.delay(Cfg.LootDelaySeconds, function()
			local left = pendingGear[player]
			pendingGear[player] = nil
			if left and player.Parent then
				GearLootService.dropFor(player, Cfg.GearTier, floor, left)
			end
		end)
		if player == top and Cfg.TopDamageGear > 0 and #owners > 1 then
			RewardService.notify(player, Cfg.Text.TopDamage)
		end
		WildEliteService.reportKill(player, "WorldBoss")
		RewardService.report(player, "WorldBoss", 1) -- daily quests
	end
	task.delay(Cfg.LootDelaySeconds, function()
		for _, trophy in Cfg.Trophies do
			WildEliteService.dropTrophy(at, trophy, owners)
		end
		for _ = 1, Cfg.BonusTrophies do
			WildEliteService.dropTrophy(at, WildEliteService.randomCommonTrophy(), owners)
		end
	end)
	print(`[WorldBoss] {boss.Id} beaten by {#owners} player(s)`)
	finish()
	-- its helpers go a minute later (time to finish them and pick up the loot)
	task.delay(60, function()
		if s.state ~= "Awake" then
			clearRoom()
		end
	end)
end

-- ── wake / leave ───────────────────────────────────────────────────────

local function wake()
	local boss = s.boss or bossFor(s.wakeAt)
	-- health counts only players in the open world (not those in an arena run)
	local playerCount = 0
	for _, player in Players:GetPlayers() do
		if WorldZones.isOverworld(player:GetAttribute("Zone")) then
			playerCount += 1
		end
	end
	if #Players:GetPlayers() == 0 then
		finish()
		return
	end
	clearRoom()
	ArenaService.setRegion(Cfg.Room, boss.Position, Cfg.LeashHalfSize, Cfg.LeashHeight)
	local counted = math.clamp(playerCount, 1, Cfg.MaxPlayersCounted)
	local scale = Cfg.HealthScale + Cfg.HealthScalePerPlayer * (counted - 1)
	local spot = ground(boss.Position)
	local model = CreatureService.spawn(Cfg.Type, spot, WildConfig.Wave, WildConfig.RunId, scale, Cfg.Room)
	if not model then
		warn("[WorldBoss] spawn failed")
		finish()
		return
	end
	model:SetAttribute("WildBoss", true) -- the open-world boss look and feel (bar, juice, sounds, telegraphs)
	model:SetAttribute(Cfg.Tag, true)
	model:SetAttribute("Tier", "Boss")
	model:SetAttribute("BossName", boss.Name)
	model:SetAttribute("BarRange", Cfg.BarRange)
	model:SetAttribute("DisplayName", boss.Name)
	model:SetAttribute("EliteAffix", "WorldBoss")
	task.defer(function() -- after ModelSwap.applyCreature
		if model.Parent then
			ZoneMonsterService.wear(model, boss.Monster, boss.Height)
			model:SetAttribute("DisplayName", boss.Name) -- wear() sets the monster's own name
			-- the name tag was put on the small body's head: lift it over the giant
			local root = rootOf(model)
			local tag = model:FindFirstChild("EliteTag", true)
			if root and tag and tag:IsA("BillboardGui") then
				tag.Parent = root
				tag.StudsOffset = Vector3.new(0, boss.Height - root.Size.Y / 2 + 3, 0)
			end
		end
	end)
	WildEliteService.adopt(model, boss.Name, boss.Affixes, boss.Color, Cfg.DamageScale, function(info)
		onBossDied(boss, model, info)
	end)
	s.state = "Awake"
	s.boss = boss
	s.model = model
	s.phase = 0
	s.awakeAt = os.clock()
	s.lastNearAt = os.clock()
	table.clear(s.damage)
	table.clear(s.hurt)
	if not s.marker then -- placed at the warning already (one horn, not two)
		placeMarker(boss)
	end
	setClientState("Awake", boss, os.time())
	notifyAll(fill(Cfg.Text.Awake, { name = boss.Short, place = boss.Place }))
	print(`[WorldBoss] {boss.Id} woke for {playerCount} player(s), health x{scale}`)
end

local function leave()
	local boss = s.boss
	clearRoom()
	if boss then
		notifyAll(fill(Cfg.Text.Left, { name = boss.Short }))
	end
	finish()
end

-- ── tick ───────────────────────────────────────────────────────────────

local function tick()
	local now = os.time()
	if s.state == "Idle" then
		if
			now >= s.wakeAt - Cfg.WarnSeconds
			and WildEliteService.isBossFighting()
			and s.postponed < MAX_POSTPONE_SECONDS
		then
			-- a Gnarlhorn fight is on: don't cut it short, come a minute later (at most 10 minutes)
			s.wakeAt += 60
			s.postponed += 60
		elseif now >= s.wakeAt - Cfg.WarnSeconds then
			local boss = bossFor(s.wakeAt)
			s.state = "Coming"
			s.boss = boss
			s.reminded = s.wakeAt - now <= Cfg.ReminderSeconds
			WildEliteService.sleepBoss() -- one boss at a time
			placeMarker(boss)
			setClientState("Coming", boss, s.wakeAt)
			local minutes = math.max(1, math.ceil((s.wakeAt - now) / 60))
			notifyAll(fill(Cfg.Text.Coming, { name = boss.Short, minutes = minutes, place = boss.Place }))
		end
		return
	end
	if s.state == "Coming" then
		local boss = s.boss :: WorldBossConfig.Boss
		if not s.reminded and now >= s.wakeAt - Cfg.ReminderSeconds then
			s.reminded = true
			notifyAll(fill(Cfg.Text.Reminder, { name = boss.Short, place = boss.Place }))
		end
		if now >= s.wakeAt then
			wake()
		end
		return
	end
	-- Awake
	local model = s.model
	if not isAlive(model) then
		if not model or model.Parent == nil then
			finish() -- removed by something else (a death runs onBossDied)
		end
		return
	end
	local root = rootOf(model)
	if not root then
		return
	end
	local clock = os.clock()
	if #playersNear(root.Position, Cfg.ActiveRange) > 0 then
		s.lastNearAt = clock
	end
	if clock - s.lastNearAt >= Cfg.LeaveSeconds or clock - s.awakeAt >= Cfg.MaxAwakeSeconds then
		leave()
		return
	end
	local bossModel = model :: Model
	local combatant = HealthService.get(bossModel)
	local nextPhase = PHASES[s.phase + 1]
	if combatant and nextPhase and combatant.health <= combatant.maxHealth * nextPhase then
		s.phase += 1
		-- WildSounds roars on this attribute (same as Gnarlhorn)
		-- a counter, not the phase: after a leash reset the phases start over, and a bump must still change it
		local roars = bossModel:GetAttribute(WildEliteConfig.Boss.Visual.RoarAttribute)
		bossModel:SetAttribute(
			WildEliteConfig.Boss.Visual.RoarAttribute,
			(if type(roars) == "number" then roars else 0) + 1
		)
		local boss = s.boss :: WorldBossConfig.Boss
		spawnMinions(boss, root.Position)
		for _, player in playersNear(root.Position, Cfg.ActiveRange) do
			RewardService.notify(player, fill(Cfg.Text.Phase, { name = boss.Short }))
		end
	end
end

-- ── start ──────────────────────────────────────────────────────────────

-- Random trees and zone props (TownService forest, WorldZones) are cleared from each boss spot,
-- so the giant and its fight have room. Fixed builds were avoided when the spots were picked.
local CLEAR_PROPS = {
	Tree = true,
	Pine = true,
	BurntTree = true,
	Rock = true,
	RockCap = true,
	Crystal = true,
	Basalt = true,
	Vent = true,
}

local function clearSpots()
	local candidates: { Instance } = {}
	local town = workspace:FindFirstChild("Town")
	local trees = town and town:FindFirstChild("Trees")
	if trees then
		for _, t in trees:GetChildren() do
			table.insert(candidates, t)
		end
	end
	local zones = workspace:FindFirstChild(WorldZonesConfig.FolderName)
	if zones then
		for _, zoneFolder in zones:GetChildren() do
			for _, child in zoneFolder:GetChildren() do
				table.insert(candidates, child)
			end
		end
	end
	local removed = 0
	for _, inst in candidates do
		if CLEAR_PROPS[inst.Name] then
			-- a script-made Model's pivot can sit at the world origin (Studio 1.12: the Frostfang pines
			-- were missed): use its bounding box, and count its reach (a wide pine crown)
			local pos: Vector3?, reach = nil, 0
			if inst:IsA("Model") then
				local box, size = inst:GetBoundingBox()
				pos, reach = box.Position, math.max(size.X, size.Z) / 2
			elseif inst:IsA("BasePart") then
				pos, reach = inst.Position, math.max(inst.Size.X, inst.Size.Z) / 2
			end
			if pos then
				for _, boss in Cfg.Bosses do
					local d = Vector3.new(pos.X - boss.Position.X, 0, pos.Z - boss.Position.Z)
					if d.Magnitude - reach < Cfg.ClearRadius then
						inst:Destroy()
						removed += 1
						break
					end
				end
			end
		end
	end
	print(`[WorldBoss] cleared {removed} trees / props from the boss spots`)
end

-- Studio only: workspace attribute Test_WorldBoss = "Mossback" | "Hoarfang" | "Cindervault" wakes
-- that boss now; "warn" starts the warning with 20 seconds to go; "leave" sends it away.
local function testHooks()
	if not RunService:IsStudio() then
		return
	end
	workspace:GetAttributeChangedSignal("Test_WorldBoss"):Connect(function()
		local value = workspace:GetAttribute("Test_WorldBoss")
		if type(value) ~= "string" then
			return
		end
		workspace:SetAttribute("Test_WorldBoss", nil)
		if value == "leave" then
			if s.state == "Awake" then
				leave()
			end
			return
		end
		if s.state == "Awake" then
			return
		end
		if value == "warn" then
			s.state = "Idle"
			s.wakeAt = os.time() + 20
			return
		end
		for i, boss in Cfg.Bosses do
			if boss.Id == value then
				forced = i
				s.boss = boss
				s.wakeAt = os.time()
				s.state = "Coming"
				s.reminded = true
				setClientState("Coming", boss, s.wakeAt)
				return
			end
		end
	end)
end

-- Where the world boss is right now (nil while it sleeps).
function WorldBossService.bossPosition(): Vector3?
	local model = s.model
	if s.state ~= "Awake" or not model or not isAlive(model) then
		return nil
	end
	return model:GetPivot().Position
end

-- Call after the world builders (Town, WorldZones, Roads, Discovery), WildEliteService and
-- GearLootService.
function WorldBossService.start()
	clearSpots()
	s.wakeAt = nextWake(os.time())
	s.postponed = 0
	WildEliteService.setBossBlocked(function()
		return s.state ~= "Idle"
	end)
	-- Asta 4.12 (PR 237): home again at full health after its leash = its helper phases start over
	CreatureService.onReturnedHome(function(model: Model)
		if s.model == model then
			s.phase = 0
		end
	end)
	HealthService.onDamaged(function(target, amount, info)
		local player = info.attackerPlayer
		if player and s.model and target.model == s.model then
			s.damage[player] = (s.damage[player] or 0) + amount
		end
		local victim = target.player
		if victim and s.model and info.attacker == s.model then
			s.hurt[victim] = true
		end
	end)
	-- registered before PlayerData.start(): runs before its leave / shutdown save
	PlayerService.onLeave(function(player: Player)
		keepPendingGear(player)
	end)
	game:BindToClose(function()
		keepPendingGear(nil)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		s.damage[player] = nil
		s.hurt[player] = nil
	end)
	testHooks()
	task.spawn(function()
		while true do
			task.wait(Cfg.TickSeconds)
			local ok, err = pcall(tick)
			if not ok then
				warn(`WorldBossService: tick failed: {err}`)
			end
		end
	end)
end

return WorldBossService
