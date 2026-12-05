--!strict
-- Special monsters of the wild lands (WildEliteConfig). Server only.
--   * Elites: a camp that wakes (WildService.onCampWoke) sometimes sends out one extra creature as a
--     rare elite: aura, name tag, more health and damage, and one telegraphed power (Affix).
--   * The world mini-boss (Gnarlhorn): wakes at a random Lair every few minutes, told to everyone,
--     two powers, calls helpers at each health phase, rewards everyone who fought near it.
--   * Trophies: gems that drop from elites, the boss and (rarely) normal camp creatures. Walk near a
--     gem to collect it (it flies to you anyway after Loot.Seconds). Saved as data.WildTrophies
--     (created on first use) and mirrored to the player attribute "Trophy_<id>"; GearService
--     (Luck 2's Armory) spends them.
-- Creatures are ordinary CreatureService creatures (same AI, telegraphs, hit feel, kill credit).
-- Every power damages through HealthService.applyDamage, decided here on the server.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BossFightConfig = require(ReplicatedStorage.Shared.Config.BossFightConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local WildEliteConfig = require(ReplicatedStorage.Shared.Config.WildEliteConfig)
local WildLooksConfig = require(ReplicatedStorage.Shared.Config.WildLooksConfig)
local ZoneMonsterConfig = require(ReplicatedStorage.Shared.Config.ZoneMonsterConfig)
local ArenaService = require(script.Parent.ArenaService)
local CreatureService = require(script.Parent.CreatureService)
local HealthService = require(script.Parent.HealthService)
local KillCredit = require(script.Parent.KillCredit)
local MovementService = require(script.Parent.MovementService)
local ModelSwap = require(script.Parent.ModelSwap)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(script.Parent.Remotes)
local RewardService = require(script.Parent.RewardService)
local WildLooks = require(script.Parent.WildLooks)
local WildService = require(script.Parent.WildService)

local Cfg = WildEliteConfig
local BossCfg = WildEliteConfig.Boss
local LootCfg = WildEliteConfig.Loot

local TELL_TAG = "WildTell" -- client WildEliteFx animates these discs
local LOOT_TAG = "WildLoot" -- client WildEliteFx spins / bobs these gems

type Power = { affix: WildEliteConfig.Affix, nextAt: number }
type Elite = {
	model: Model,
	name: string,
	powers: { Power },
	isBoss: boolean,
	night: boolean,
	-- set by WildEliteService.adopt (the hourly world boss): its own death rewards replace these
	onDeath: ((info: HealthService.DamageInfo?) -> ())?,
}
type Loot = { part: BasePart, trophy: string, owners: { [Player]: boolean }, expiresAt: number }

local WildEliteService = {}

local elites: { [Model]: Elite } = {}
local loots: { Loot } = {}
local fxFolder: Folder
local rng = Random.new()

type KilledListener = (player: Player, affixId: string, isBoss: boolean) -> ()
local killedListeners: { KilledListener } = {}

-- Called for every player rewarded by an elite (affix id) or the boss ("Boss").
function WildEliteService.onEliteKilled(listener: KilledListener)
	table.insert(killedListeners, listener)
end

-- ── trophies (saved) ───────────────────────────────────────────────────

local function trophyTable(player: Player): { [string]: number }?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	if type(data.WildTrophies) ~= "table" then
		data.WildTrophies = {}
	end
	return data.WildTrophies
end

local function mirror(player: Player, id: string, count: number)
	player:SetAttribute(`Trophy_{id}`, count)
end

function WildEliteService.trophies(player: Player): { [string]: number }
	local t = trophyTable(player)
	return if t then table.clone(t) else {}
end

function WildEliteService.grant(player: Player, id: string, amount: number): boolean
	local t = trophyTable(player)
	if not t or not Cfg.Trophies[id] or amount <= 0 then
		return false
	end
	t[id] = (t[id] or 0) + math.floor(amount)
	mirror(player, id, t[id])
	return true
end

function WildEliteService.spend(player: Player, id: string, amount: number): boolean
	local t = trophyTable(player)
	if not t or (t[id] or 0) < amount or amount <= 0 then
		return false
	end
	t[id] -= math.floor(amount)
	mirror(player, id, t[id])
	return true
end

-- ── helpers ────────────────────────────────────────────────────────────

local function rootOf(model: Model?): BasePart?
	local root = model and model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Living, not-downed players whose root is within `range` of `position`.
local function playersNear(position: Vector3, range: number): { Player }
	local near = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = rootOf(character)
		local combatant = character and HealthService.get(character)
		if
			root
			and combatant
			and combatant.alive
			and not combatant.downed
			and (root.Position - position).Magnitude <= range
		then
			table.insert(near, player)
		end
	end
	return near
end

local function ground(position: Vector3): Vector3
	local y = MovementService.groundY(position)
	return Vector3.new(position.X, if y then y else position.Y - 3, position.Z)
end

local function fill(template: string, values: { [string]: string | number }): string
	return (
		string.gsub(template, "{(%w+)}", function(key: string)
			local v = values[key]
			return if v ~= nil then tostring(v) else `{key}`
		end)
	)
end

-- Open-world news only for players in the open world (attribute Zone: Town, Meadow or a world zone).
-- Playtest 3.12: "Gnarlhorn has woken..." landed on the screen in the middle of an arena wave.
local function notifyAll(text: string)
	for _, player in Players:GetPlayers() do
		-- Asta 3.12: "Gnarlhorn has woken" mid-tutorial meant nothing to a level-3 hero: not until it's done
		local step = player:GetAttribute("TutorialStep")
		local inTutorial = type(step) == "number" and step < UiConfig.Tutorial.DoneStep
		if player:GetAttribute("Zone") ~= nil and not inTutorial then
			RewardService.notify(player, text)
		end
	end
end

local function isAlive(model: Model): boolean
	local combatant = HealthService.get(model)
	return model.Parent ~= nil and combatant ~= nil and combatant.alive
end

-- A flat glowing disc on the ground (the shared "something is coming" tell). The client grows an
-- inner fill over `seconds`; without the client script the disc alone still shows the danger.
local function disc(at: Vector3, radius: number, color: Color3, seconds: number, transparency: number?): Part
	local p = Instance.new("Part")
	p.Name = "Tell"
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.16, radius * 2, radius * 2)
	p.CFrame = CFrame.new(at + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90))
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = transparency or 0.6
	p:SetAttribute("TellSeconds", seconds)
	p.Parent = fxFolder
	CollectionService:AddTag(p, TELL_TAG)
	return p
end

local function flash(at: Vector3, size: Vector3, color: Color3, seconds: number)
	local p = Instance.new("Part")
	p.Name = "Flash"
	p.Size = size
	p.CFrame = CFrame.new(at)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.2
	p.Parent = fxFolder
	task.delay(seconds, function()
		p:Destroy()
	end)
end

-- Damages every player within `radius` (flat distance, 8 studs of height) of `center`.
local function hitArea(attacker: Model, center: Vector3, radius: number, damage: number, actionId: string)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = rootOf(character)
		if character and root then
			local d = root.Position - center
			if Vector3.new(d.X, 0, d.Z).Magnitude <= radius and math.abs(d.Y) <= 8 then
				HealthService.applyDamage(character, damage, {
					attacker = attacker,
					actionId = actionId,
					guardable = false,
					lingering = actionId == "WildFirePool",
				})
			end
		end
	end
end

-- A boss power landing: nearby clients shake (BossFightFx "Impact"). Elites stay quiet.
local function bossImpact(elite: Elite, at: Vector3, radius: number, color: Color3)
	if not elite.isBoss then
		return
	end
	local payload = { kind = "Impact", at = at, radius = radius, color = color, big = false }
	for _, player in Players:GetPlayers() do
		local root = rootOf(player.Character)
		if root and (root.Position - at).Magnitude <= BossFightConfig.Fx.ImpactShakeRange + radius then
			Remotes.fireClient("CombatEvent", player, BossFightConfig.Event, payload)
		end
	end
end

-- ── powers ─────────────────────────────────────────────────────────────

local function nearestTarget(elite: Elite, range: number): BasePart?
	local root = rootOf(elite.model)
	if not root then
		return nil
	end
	local best: BasePart?, bestDistance = nil, range
	for _, player in playersNear(root.Position, range) do
		local target = rootOf(player.Character)
		if target then
			local d = (target.Position - root.Position).Magnitude
			if d <= bestDistance then
				best, bestDistance = target, d
			end
		end
	end
	return best
end

local function usePower(elite: Elite, affix: WildEliteConfig.Affix): boolean
	local model = elite.model
	local root = rootOf(model)
	if not root then
		return false
	end
	if affix.Power == "FirePool" then
		local target = nearestTarget(elite, affix.Range or 30)
		if not target then
			return false
		end
		local at = ground(target.Position)
		local tell = disc(at, affix.Radius, affix.Color, affix.TellSeconds)
		task.delay(affix.TellSeconds, function()
			tell:Destroy()
			if not isAlive(model) then
				return
			end
			local pool = disc(at, affix.Radius, affix.Color, 0, 0.25)
			bossImpact(elite, at, affix.Radius, affix.Color)
			local fire = Instance.new("Fire")
			fire.Size = affix.Radius * 1.2
			fire.Heat = 4
			fire.Color = affix.Color
			fire.Parent = pool
			local tick = affix.BurnTick or 0.5
			for _ = 1, math.floor((affix.BurnSeconds or 4) / tick) do
				if not isAlive(model) then
					break -- the pool goes out with the elite
				end
				hitArea(model, at, affix.Radius, affix.Damage, "WildFirePool")
				task.wait(tick)
			end
			pool:Destroy()
		end)
		return true
	elseif affix.Power == "FrostNova" then
		if not nearestTarget(elite, affix.Range or affix.Radius) then
			return false
		end
		local at = ground(root.Position)
		local tell = disc(at, affix.Radius, affix.Color, affix.TellSeconds)
		task.delay(affix.TellSeconds, function()
			tell:Destroy()
			if not isAlive(model) then
				return
			end
			flash(at + Vector3.new(0, 1, 0), Vector3.new(affix.Radius * 2, 2, affix.Radius * 2), affix.Color, 0.2)
			hitArea(model, at, affix.Radius, affix.Damage, "WildFrostNova")
			bossImpact(elite, at, affix.Radius, affix.Color)
		end)
		return true
	elseif affix.Power == "Lightning" then
		local targets = playersNear(root.Position, affix.Range or 40)
		if #targets == 0 then
			return false
		end
		for i = 1, math.min(#targets, affix.Targets or 1) do
			local target = rootOf(targets[i].Character)
			if target then
				local at = ground(target.Position)
				local tell = disc(at, affix.Radius, affix.Color, affix.TellSeconds)
				task.delay(affix.TellSeconds, function()
					tell:Destroy()
					if not isAlive(model) then
						return
					end
					flash(at + Vector3.new(0, 20, 0), Vector3.new(0.8, 40, 0.8), affix.Color, 0.18)
					flash(
						at + Vector3.new(0, 0.5, 0),
						Vector3.new(affix.Radius * 2, 1, affix.Radius * 2),
						affix.Color,
						0.12
					)
					hitArea(model, at, affix.Radius, affix.Damage, "WildLightning")
					bossImpact(elite, at, affix.Radius, affix.Color)
				end)
			end
		end
		return true
	end
	return false -- Lifesteal is passive (onDamaged)
end

-- ── looks ──────────────────────────────────────────────────────────────

local function aura(model: Model, color: Color3, big: boolean)
	local root = rootOf(model)
	if not root then
		return
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "EliteAura"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(if big then 1.2 else 0.6, 0)
	emitter.Transparency = NumberSequence.new(0.2, 1)
	emitter.Lifetime = NumberRange.new(0.6, 1)
	emitter.Rate = if big then 30 else 14
	emitter.Speed = NumberRange.new(1.5, 3)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = root
	local light = Instance.new("PointLight")
	light.Name = "EliteLight"
	light.Color = color
	light.Range = if big then 22 else 12
	light.Brightness = 2
	light.Shadows = false
	light.Parent = root
end

local function nameTag(model: Model, text: string, color: Color3, big: boolean)
	local head = model:FindFirstChild("Head")
	local host = if head and head:IsA("BasePart") then head else rootOf(model)
	if not host then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "EliteTag"
	gui.Size = UDim2.fromOffset(if big then 320 else 220, if big then 34 else 26)
	gui.StudsOffset = Vector3.new(0, if big then 8 else 4.2, 0)
	gui.MaxDistance = if big then 220 else 90
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = gui
	gui.Parent = host
end

local function powersOf(affixIds: { string }): { Power }
	local list = {}
	local now = os.clock()
	for _, id in affixIds do
		local affix = Cfg.Affixes[id]
		if affix then
			-- first use a little after it appears, staggered so two powers never land together
			table.insert(list, { affix = affix, nextAt = now + 2 + #list * 1.5 + rng:NextNumber(0, 1.5) })
		end
	end
	return list
end

-- ── loot gems ──────────────────────────────────────────────────────────

local function dropGem(at: Vector3, trophy: string, owners: { Player })
	local def = Cfg.Trophies[trophy]
	if not def or #owners == 0 then
		return
	end
	local offset = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * LootCfg.Spread
	local spot = ground(at + offset) + Vector3.new(0, LootCfg.Height, 0)
	local p = Instance.new("Part")
	p.Name = trophy
	p.Size = Vector3.one * LootCfg.Size
	p.CFrame = CFrame.new(spot) * CFrame.Angles(math.rad(45), 0, math.rad(45))
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Neon
	p.Color = def.Color
	local light = Instance.new("PointLight")
	light.Color = def.Color
	light.Range = 10
	light.Brightness = 2
	light.Shadows = false
	light.Parent = p
	p:SetAttribute("Trophy", trophy)
	p.Parent = fxFolder
	CollectionService:AddTag(p, LOOT_TAG)
	local set = {}
	for _, player in owners do
		set[player] = true
	end
	table.insert(loots, { part = p, trophy = trophy, owners = set, expiresAt = os.clock() + LootCfg.Seconds })
end

local function collect(loot: Loot, player: Player)
	loot.owners[player] = nil
	if WildEliteService.grant(player, loot.trophy, 1) then
		RewardService.notify(player, fill(Cfg.Text.Trophy, { trophy = Cfg.Trophies[loot.trophy].Name }))
	end
end

local function updateLoot()
	local now = os.clock()
	for i = #loots, 1, -1 do
		local loot = loots[i]
		local expired = now >= loot.expiresAt
		for player in loot.owners do
			local root = rootOf(player.Character)
			if player.Parent == nil then
				loot.owners[player] = nil
			elseif expired or (root and (root.Position - loot.part.Position).Magnitude <= LootCfg.PickupRange) then
				collect(loot, player)
			end
		end
		if next(loot.owners) == nil then
			loot.part:Destroy()
			table.remove(loots, i)
		end
	end
end

-- ── elites ─────────────────────────────────────────────────────────────

local function rollAffix(campId: string): string?
	local list = Cfg.CampAffixes[campId]
	if not list then
		local all = {}
		for id in Cfg.Affixes do
			table.insert(all, id)
		end
		table.sort(all)
		list = all
	end
	return if list and #list > 0 then list[rng:NextInteger(1, #list)] else nil
end

local function onCampWoke(info: WildService.WokeInfo)
	if info.gentle then
		return -- no elite on a gentle wake (WildConfig GentleUntilStep)
	end
	local chance = if info.night then Cfg.EliteChanceNight else Cfg.EliteChanceDay
	if rng:NextNumber() >= chance then
		return
	end
	local affixId = rollAffix(info.campId)
	if not affixId then
		return
	end
	local affix = Cfg.Affixes[affixId]
	local a = rng:NextNumber(0, math.pi * 2)
	local spot = info.position + Vector3.new(math.cos(a), 0, math.sin(a)) * (WildConfig.SpawnRadius * 0.5)
	local model = CreatureService.spawn(
		info.creatureType,
		spot,
		WildConfig.Wave,
		WildConfig.RunId,
		info.healthScale * Cfg.EliteHealthScale,
		info.room
	)
	if not model then
		return
	end
	-- Asta 4.12: name it after what it wears. A camp's zone monster (Magma Throne W9 = Cindermaw) wins
	-- over the forest look's name ("Moss Brute" on a lava demon).
	local zoneTypes = ZoneMonsterConfig.Camps[info.campId]
	local zoneEntry = if zoneTypes then zoneTypes[info.creatureType] else nil
	local zoneMonster = if zoneEntry then ZoneMonsterConfig.Monsters[zoneEntry.Monster] else nil
	local look = WildLooksConfig.Creatures[info.creatureType]
	local baseName = if zoneMonster
		then zoneMonster.DisplayName
		elseif look then look.Name
		else Cfg.TypeNames[info.creatureType] or "Beast"
	local name = `{affix.Name} {baseName}`
	model:SetAttribute("EliteAffix", affixId)
	model:SetAttribute("EliteDamageScale", Cfg.EliteDamageScale)
	aura(model, affix.Color, false)
	model:SetAttribute("Tier", "Epic") -- rarity tier (RarityConfig): elites are Epic
	nameTag(model, `★ Epic {name}`, affix.Color, false)
	elites[model] = { model = model, name = name, powers = powersOf({ affixId }), isBoss = false, night = info.night }
	for _, player in playersNear(info.position, WildConfig.ActivateRange) do
		RewardService.notify(player, fill(Cfg.Text.EliteAppears, { name = name }))
	end
end

-- ── the world mini-boss ────────────────────────────────────────────────

type BossState = {
	state: "Waiting" | "Awake",
	nextAt: number,
	model: Model?,
	lair: WildEliteConfig.Lair?,
	lastLair: number,
	lastNearAt: number,
	lastHitAt: number, -- os.clock() a player last hit it (a real fight, not someone standing near)
	phase: number, -- WaveConfig W10 phases passed
	marker: BasePart?,
}
local boss: BossState = {
	state = "Waiting",
	nextAt = os.clock() + BossCfg.FirstSeconds,
	model = nil,
	lair = nil,
	lastLair = 0,
	lastNearAt = 0,
	lastHitAt = 0,
	phase = 0,
	marker = nil,
}

local calledLair: number? = nil -- set by WildEliteService.callBoss: the next wake uses this lair
local calledBy: Player? = nil -- who called it (told if the world boss blocks the call)
-- Story-called wake: its own (fairer) numbers. The timed world-boss wake keeps BossCfg's.
export type CallTuning = { HealthScale: number, DamageScale: number, Affixes: { string }, MinionCount: number }
local calledTuning: CallTuning? = nil
local minionCount = BossCfg.Minions.Count -- of the boss that is awake now

local function clearBossRoom()
	local folder = workspace:FindFirstChild("Creatures")
	if not folder then
		return
	end
	for _, model in folder:GetChildren() do
		if model:IsA("Model") and model:GetAttribute("Room") == BossCfg.Room then
			elites[model] = nil
			model:Destroy()
		end
	end
end

local function endBoss(delaySeconds: number)
	if boss.marker then
		boss.marker:Destroy()
		boss.marker = nil
	end
	boss.state = "Waiting"
	boss.model = nil
	boss.nextAt = os.clock() + delaySeconds
end

local function dressBoss(model: Model)
	local root = rootOf(model)
	if not root then
		return
	end
	-- Its own real model (ServerStorage.Models.Creatures.<Visual.Template>) wins over the arena W10
	-- model and over the dressed box. Visual only: the hit box stays the W10 body.
	local visual = BossCfg.Visual
	if ModelSwap.hasCreatureTemplate(visual.Template) then
		ModelSwap.removeCreature(model)
		local def = WaveConfig.CreatureTypes[BossCfg.Type]
		if ModelSwap.applyCreature(model, BossCfg.Type, def.Role, root, visual.Template, visual.Size) then
			model:SetAttribute("BossVisual", visual.Template)
			-- The real model shows its own colours: a softer aura (the full one washed the body green)
			-- and the corpse fades only after the death fall.
			model:SetAttribute("CorpseFadeDelay", visual.Motion.CorpseFadeDelay)
			model:SetAttribute("WindupFillTransparency", visual.WindupFillTransparency)
			local light = root:FindFirstChild("EliteLight")
			if light and light:IsA("PointLight") then
				light.Brightness = visual.ModelAura.LightBrightness
				light.Range = visual.ModelAura.LightRange
			end
			local emitter = root:FindFirstChild("EliteAura")
			if emitter and emitter:IsA("ParticleEmitter") then
				emitter.Rate = visual.ModelAura.ParticleRate
			end
			-- The model is taller than the hit box: lift the health bar above its head. HealthBars
			-- reads this attribute where it supports it, and ignores it where it does not.
			local worn = model:FindFirstChild(ModelSwapConfig.VisualName)
			if worn and worn:IsA("Model") then
				local cframe, size = worn:GetBoundingBox()
				local top = cframe.Position.Y + size.Y / 2
				model:SetAttribute(visual.BarAttribute, top - root.Position.Y + visual.BarGap)
			end
			CollectionService:AddTag(model, visual.Tag) -- client BossAnimator plays its clips
			return
		end
	end
	if model:FindFirstChild(ModelSwapConfig.VisualName) then
		return -- a place with a real W10 model keeps it
	end
	local look = BossCfg.Look
	root.Color = look.Body
	root.Material = look.BodyMaterial
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		head.Color = look.Head
	end
	local skin = Instance.new("Folder")
	skin.Name = "BossSkin"
	skin.Parent = model
	WildLooks.attach(root, look.Pieces, skin, "Skin")
end

local function wakeBoss()
	if #Players:GetPlayers() == 0 then
		boss.nextAt = os.clock() + 30
		return
	end
	clearBossRoom()
	local lairs = BossCfg.Lairs
	local index = rng:NextInteger(1, #lairs)
	if index == boss.lastLair and #lairs > 1 then
		index = index % #lairs + 1
	end
	if calledLair then -- the story called it to this lair (StoryService)
		index = calledLair
		calledLair = nil
	end
	local tuning = calledTuning
	calledTuning = nil
	local lair = lairs[index]
	boss.lastLair = index
	ArenaService.setRegion(BossCfg.Room, lair.Position, BossCfg.LeashHalfSize, BossCfg.LeashHeight)
	local players = math.clamp(#Players:GetPlayers(), 1, 4)
	local scale = (if tuning then tuning.HealthScale else BossCfg.HealthScale)
		+ BossCfg.HealthScalePerPlayer * (players - 1)
	minionCount = if tuning then tuning.MinionCount else BossCfg.Minions.Count
	local model =
		CreatureService.spawn(BossCfg.Type, lair.Position, WildConfig.Wave, WildConfig.RunId, scale, BossCfg.Room)
	if not model then
		boss.nextAt = os.clock() + BossCfg.IntervalSeconds
		return
	end
	model:SetAttribute("WildBoss", true)
	model:SetAttribute("Tier", "Boss") -- rarity tier (RarityConfig)
	model:SetAttribute("BossName", BossCfg.Name)
	model:SetAttribute("DisplayName", BossCfg.Name)
	model:SetAttribute("EliteAffix", "Boss")
	model:SetAttribute("EliteDamageScale", if tuning then tuning.DamageScale else BossCfg.DamageScale)
	task.defer(function() -- after ModelSwap.applyCreature
		if model.Parent then
			dressBoss(model)
		end
	end)
	aura(model, Color3.fromRGB(150, 255, 110), true)
	nameTag(model, `☠ {BossCfg.Name}`, Color3.fromRGB(170, 255, 130), true)
	elites[model] = {
		model = model,
		name = BossCfg.Name,
		powers = powersOf(if tuning then tuning.Affixes else BossCfg.Affixes),
		isBoss = true,
		night = false,
	}

	-- compass / map marker while it is awake
	local marker = Instance.new("Part")
	marker.Name = "BossLair"
	marker.Size = Vector3.one
	marker.Transparency = 1
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker.Position = lair.Position + Vector3.new(0, 2, 0)
	marker:SetAttribute("Label", BossCfg.Name)
	marker:SetAttribute("Kind", "Boss")
	marker.Parent = fxFolder
	CollectionService:AddTag(marker, "Landmark")

	boss.state = "Awake"
	boss.model = model
	boss.lair = lair
	boss.phase = 0
	boss.lastNearAt = os.clock()
	boss.marker = marker
	notifyAll(fill(Cfg.Text.BossAwake, { name = BossCfg.Name, lair = lair.Name }))
end

local function bossPhases(): { number }
	local def = WaveConfig.CreatureTypes[BossCfg.Type]
	local list = {}
	for _, phase in (def and def.Phases or {}) :: { WaveConfig.CreaturePhase } do
		table.insert(list, phase.AtFraction)
	end
	return list
end
local PHASES = bossPhases()

local bossBlocked: (() -> boolean)? = nil -- WorldBossService: Gnarlhorn waits while the world boss is up

local function updateBoss()
	local now = os.clock()
	if boss.state == "Waiting" then
		if now >= boss.nextAt and bossBlocked and bossBlocked() then
			boss.nextAt = now + 60 -- the hourly world boss is coming or awake: one boss at a time
			if calledLair then
				-- the world boss turned up during the call's countdown: the call fades (never a silent wait)
				calledLair, calledTuning = nil, nil
				local caller = calledBy
				calledBy = nil
				if caller and caller.Parent then
					RewardService.notify(caller, Cfg.Text.BossCallFaded)
				end
			end
		elseif now >= boss.nextAt then
			wakeBoss()
		end
		return
	end
	local model = boss.model
	if not model or not isAlive(model) then
		if model and model.Parent == nil then
			endBoss(BossCfg.IntervalSeconds) -- removed by something else
		end
		return -- a death is handled in onDied
	end
	local root = rootOf(model)
	if not root then
		return
	end
	if #playersNear(root.Position, BossCfg.ActiveRange) > 0 then
		boss.lastNearAt = now
	elseif now - boss.lastNearAt >= BossCfg.SleepSeconds then
		clearBossRoom()
		notifyAll(fill(Cfg.Text.BossSleep, { name = BossCfg.Name }))
		endBoss(BossCfg.IntervalSeconds)
		return
	end
	-- each phase it passes: roar + helpers
	local combatant = HealthService.get(model)
	local nextPhase = PHASES[boss.phase + 1]
	if combatant and nextPhase and combatant.health <= combatant.maxHealth * nextPhase then
		boss.phase += 1
		-- a counter, not the phase: after a leash reset the phases start over, and a bump must still change it
		local roars = model:GetAttribute(BossCfg.Visual.RoarAttribute)
		model:SetAttribute(BossCfg.Visual.RoarAttribute, (if type(roars) == "number" then roars else 0) + 1)
		local minions = BossCfg.Minions
		for i = 1, minionCount do
			local a = (i / minionCount) * math.pi * 2
			-- kept inside its area (Asta 4.12, PR 237: helpers outside it looped "left room")
			local spot = ground(
				ArenaService.clampInsideRegion(
					BossCfg.Room,
					root.Position + Vector3.new(math.cos(a) * 7, 0, math.sin(a) * 7),
					4
				)
			)
			CreatureService.spawn(minions.Type, spot, WildConfig.Wave, WildConfig.RunId, 1, BossCfg.Room)
		end
		for _, player in playersNear(root.Position, BossCfg.ActiveRange) do
			RewardService.notify(player, fill(Cfg.Text.BossPhase, { name = BossCfg.Name }))
		end
	end
end

-- ── deaths ─────────────────────────────────────────────────────────────

-- Extra hero XP when the levels system is in the place (Hero levels thread, LevelService.addXp);
-- without it this does nothing, so both branches merge in any order.
local function addXp(player: Player, amount: number)
	local module = script.Parent:FindFirstChild("LevelService")
	if not module or not module:IsA("ModuleScript") or amount <= 0 then
		return
	end
	local ok, service = pcall(require, module)
	if ok and type(service) == "table" and type(service.addXp) == "function" then
		pcall(service.addXp, player, amount, "special")
	end
end

local function reward(elite: Elite, info: HealthService.DamageInfo?)
	local root = rootOf(elite.model)
	local at = if root then root.Position else elite.model:GetPivot().Position
	local killer = if info then info.attackerPlayer else nil
	local target = HealthService.get(elite.model)
	-- Vera 2.12: only players who really fought share it (standing near with 0 damage paid out before)
	local function fighters(near: { Player }): { Player }
		local result: { Player } = {}
		for _, player in near do
			if player == killer or (target and KillCredit.fought(target, player)) then
				table.insert(result, player)
			end
		end
		if killer and not table.find(result, killer) then
			table.insert(result, killer)
		end
		return result
	end
	if elite.isBoss then
		local owners = fighters(playersNear(at, BossCfg.RewardRange))
		for _, player in owners do
			RewardService.addCoins(player, BossCfg.Coins, "wild boss")
			addXp(player, BossCfg.Xp)
			RewardService.notify(player, fill(Cfg.Text.BossSlain, { name = elite.name, coins = BossCfg.Coins }))
		end
		-- Magna 8: the gems land after the slow-motion fall and the loot fountain (BossFightFx)
		task.delay(BossFightConfig.Death.BossLootDelaySeconds, function()
			for _, trophy in BossCfg.Trophies do
				dropGem(at, trophy, owners)
			end
			for _ = 1, BossCfg.BonusTrophies do
				dropGem(at, Cfg.CommonTrophies[rng:NextInteger(1, #Cfg.CommonTrophies)], owners)
			end
		end)
		for _, player in owners do
			for _, listener in killedListeners do
				task.spawn(listener, player, "Boss", true)
			end
		end
		endBoss(BossCfg.IntervalSeconds)
		return
	end
	local affixId = elite.model:GetAttribute("EliteAffix")
	local affix = if type(affixId) == "string" then Cfg.Affixes[affixId] else nil
	-- coins, XP, the trophy gem and the kill listeners all go to the killer and the helpers
	local owners: { Player } = if target then KillCredit.credited(target, info) elseif killer then { killer } else {}
	for _, player in owners do -- the killer and everyone who helped
		local coins = Cfg.EliteCoins * (if elite.night then WildConfig.NightCoinScale else 1)
		RewardService.addCoins(player, coins, "wild elite")
		addXp(player, Cfg.EliteXp)
		RewardService.notify(player, fill(Cfg.Text.EliteSlain, { name = elite.name, coins = coins }))
	end
	if affix then
		dropGem(at, affix.Trophy, owners)
		for _, player in owners do
			for _, listener in killedListeners do
				task.spawn(listener, player, affixId :: string, false)
			end
		end
	end
end

local function onDied(target: HealthService.Combatant, info: HealthService.DamageInfo?)
	if target.team ~= "Creatures" then
		return
	end
	local elite = elites[target.model]
	if elite then
		elites[target.model] = nil
		local root = rootOf(target.model)
		local emitter = root and root:FindFirstChild("EliteAura")
		if emitter and emitter:IsA("ParticleEmitter") then
			emitter:Emit(40)
			emitter.Enabled = false
		end
		local ok, err
		if elite.onDeath then
			ok, err = pcall(elite.onDeath, info)
		else
			ok, err = pcall(reward, elite, info)
		end
		if not ok then
			warn(`WildEliteService: reward failed: {err}`)
		end
		return
	end
	-- common drop from a normal camp creature
	local room = target.model:GetAttribute("Room")
	local campId = if type(room) == "number" then WildService.campIdForRoom(room) else nil
	local credited = KillCredit.credited(target, info) -- the killer and wild helpers share the gem
	if campId and #credited > 0 and rng:NextNumber() < Cfg.CommonDropChance then
		local trophy = Cfg.CampTrophy[campId] or Cfg.CommonTrophies[rng:NextInteger(1, #Cfg.CommonTrophies)]
		dropGem(target.model:GetPivot().Position, trophy, credited)
	end
end

-- ── start ──────────────────────────────────────────────────────────────

local function tick()
	local now = os.clock()
	for model, elite in elites do
		if model.Parent == nil then
			elites[model] = nil
		elseif isAlive(model) and not CreatureService.isFrozen() then
			for _, power in elite.powers do
				if now >= power.nextAt and power.affix.Power ~= "Lifesteal" then
					local used = usePower(elite, power.affix)
					-- not used (nobody in range): try again soon instead of waiting a whole cooldown
					-- an enraged boss (BossFightService) uses its powers more often
					local cooldown = power.affix.Cooldown
						* (
							if model:GetAttribute(BossFightConfig.EnragedAttribute) == true
								then BossFightConfig.Enrage.PowerCooldownScale
								else 1
						)
					power.nextAt = now + (if used then cooldown + rng:NextNumber(0, 1) else 1)
				end
			end
		end
	end
	updateLoot()
	updateBoss()
end

-- Story (StoryService): wake the world boss at the lair named `lairName` (WildEliteConfig.Boss.Lairs
-- Name) in `delaySeconds`. Answers "Called", "Awake" (it is already up somewhere) or "NoLair".
-- `tuning` (optional) replaces its health / damage / powers / helpers for that one wake.
function WildEliteService.callBoss(lairName: string, delaySeconds: number, tuning: CallTuning?, caller: Player?): string
	if boss.state == "Awake" then
		return "Awake"
	end
	if bossBlocked and bossBlocked() then
		return "Blocked" -- the hourly world boss is coming or awake: one boss at a time
	end
	for i, lair in BossCfg.Lairs do
		if lair.Name == lairName then
			calledLair = i
			calledTuning = tuning
			calledBy = caller
			boss.nextAt = math.min(boss.nextAt, os.clock() + delaySeconds)
			return "Called"
		end
	end
	return "NoLair"
end

-- Where the world boss is right now (nil while it sleeps).
function WildEliteService.bossPosition(): Vector3?
	local model = boss.model
	if boss.state ~= "Awake" or not model or not isAlive(model) then
		return nil
	end
	return model:GetPivot().Position
end

-- ── shared with the hourly world boss (WorldBossService) ────────────────

-- Makes `model` a special monster: big aura + name tag in `color`, the powers `affixIds` (telegraphed,
-- same as an elite's), its damage x `damageScale`. On death `onDeath` runs instead of elite rewards.
function WildEliteService.adopt(
	model: Model,
	name: string,
	affixIds: { string },
	color: Color3,
	damageScale: number,
	onDeath: (info: HealthService.DamageInfo?) -> ()
)
	model:SetAttribute("EliteDamageScale", damageScale)
	aura(model, color, true)
	nameTag(model, `☠ {name}`, color, true)
	elites[model] = {
		model = model,
		name = name,
		powers = powersOf(affixIds),
		isBoss = true,
		night = false,
		onDeath = onDeath,
	}
end

-- Drops one trophy gem at `at` for each of `owners` (walk near it, or it flies to them later).
function WildEliteService.dropTrophy(at: Vector3, trophy: string, owners: { Player })
	dropGem(at, trophy, owners)
end

function WildEliteService.randomCommonTrophy(): string
	return Cfg.CommonTrophies[rng:NextInteger(1, #Cfg.CommonTrophies)]
end

function WildEliteService.addXp(player: Player, amount: number)
	addXp(player, amount)
end

-- The elite / boss kill listeners (Book, Feats, Story) for a world boss kill.
function WildEliteService.reportKill(player: Player, affixId: string)
	for _, listener in killedListeners do
		task.spawn(listener, player, affixId, true)
	end
end

-- True while players are really fighting an awake Gnarlhorn (a hit in the last FightSeconds):
-- the world boss waits. Standing near it is not enough.
local FIGHT_SECONDS = 30
function WildEliteService.isBossFighting(): boolean
	return boss.state == "Awake" and os.clock() - boss.lastHitAt < FIGHT_SECONDS
end

-- Puts an awake Gnarlhorn back to sleep (the hourly world boss is coming: one boss at a time).
-- Never during a fight: WorldBossService waits for isBossFighting() to end first.
function WildEliteService.sleepBoss()
	if boss.state ~= "Awake" or WildEliteService.isBossFighting() then
		return
	end
	clearBossRoom()
	notifyAll(fill(Cfg.Text.BossSleep, { name = BossCfg.Name }))
	endBoss(BossCfg.IntervalSeconds)
end

-- Gnarlhorn does not wake while `blocked()` answers true (it tries again a minute later).
function WildEliteService.setBossBlocked(blocked: () -> boolean)
	bossBlocked = blocked
end

-- Call after WildService.start() and before PlayerData.start() (mirrors trophies on load).
-- Studio test hook (StudioTestHooks): wake the world boss on the next tick if it is waiting.
function WildEliteService.debugWakeBoss()
	if boss.state == "Waiting" then
		boss.nextAt = 0
	end
end

function WildEliteService.start()
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "WildFx"
	fxFolder.Parent = workspace

	WildService.onCampWoke(onCampWoke)
	HealthService.onDied(onDied)
	-- Asta 4.12 (PR 237): home again at full health after its leash = its helper phases start over
	CreatureService.onReturnedHome(function(model: Model)
		if boss.model == model then
			boss.phase = 0 -- (the roar attribute is a counter, see below: not reset, so the next bump still roars)
		end
	end)

	-- elites and the boss hit harder (their normal attacks and their powers)
	HealthService.addDamageModifier("wildElite", function(_target, amount, info)
		local scale = if info.attacker then info.attacker:GetAttribute("EliteDamageScale") else nil
		return if type(scale) == "number" then amount * scale else amount
	end)

	-- a player hit on the awake Gnarlhorn: a real fight (isBossFighting)
	HealthService.onDamaged(function(target, _amount, info)
		if info.attackerPlayer and boss.model and target.model == boss.model then
			boss.lastHitAt = os.clock()
		end
	end)

	-- Bloodthirsty elites heal from the damage they deal
	HealthService.onDamaged(function(target, amount, info)
		local attacker = info.attacker
		local elite = if attacker then elites[attacker] else nil
		if not elite or not target.player then
			return
		end
		for _, power in elite.powers do
			if power.affix.Power == "Lifesteal" then
				HealthService.heal(elite.model, amount * (power.affix.StealFraction or 1))
				local root = rootOf(elite.model)
				local emitter = root and root:FindFirstChild("EliteAura")
				if emitter and emitter:IsA("ParticleEmitter") then
					emitter:Emit(12)
				end
			end
		end
	end)

	PlayerData.onLoaded(function(player: Player)
		local t = trophyTable(player)
		if t then
			for id in Cfg.Trophies do
				mirror(player, id, t[id] or 0)
			end
		end
	end)

	task.spawn(function()
		while true do
			task.wait(Cfg.TickSeconds)
			local ok, err = pcall(tick)
			if not ok then
				warn(`WildEliteService: tick failed: {err}`)
			end
		end
	end)
end

return WildEliteService
