--!strict
-- Class skills unlocked by hero level (Gauche 4). Two jobs, server only:
--   1. The 2 skill buttons: which skills sit on them (saved per class), written as the player
--      attributes SkillSlot1 / SkillSlot2 from the hero's level, class and Armory weapon. The
--      client asks for a change with "SkillLoadout" (slot, id); it is checked here (unlocked, this
--      class) and KitService only lets a class skill run while it sits on a button (SkillSlots).
--   2. The LOGIC behind each skill (ClassSkillConfig Effects): exposed / marked / poisoned
--      monsters, shields, battle fury, ambush, pulls, burns, executes, resets. Each skill's swing
--      is a normal action (AttackService times it and finds its hits).
-- Clients get "SkillFx" CombatEvents (kind "Class...") for the looks; cosmetic only.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bench = require(ReplicatedStorage.Shared.Config.BenchmarkLookConfig)
local ClassSkillConfig = require(ReplicatedStorage.Shared.Config.ClassSkillConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local TankKitConfig = require(ReplicatedStorage.Shared.Config.TankKitConfig)
local SkillSlots = require(ReplicatedStorage.Shared.Combat.SkillSlots)
local ActionState = require(script.Parent.ActionState)
local AttackService = require(script.Parent.AttackService)
local CombatLog = require(script.Parent.CombatLog)
local HealthService = require(script.Parent.HealthService)
local HitQuery = require(script.Parent.HitQuery)
local KitService = require(script.Parent.KitService)
local LevelService = require(script.Parent.LevelService)
local MovementService = require(script.Parent.MovementService)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(script.Parent.Remotes)
local StatusService = require(script.Parent.StatusService)
local Validate = require(script.Parent.Validate)

type Combatant = HealthService.Combatant
type SkillDef = ClassSkillConfig.SkillDef

local ClassSkillService = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

-- ===================================================================== loadout (buttons)

-- Brings PlayerData.SkillLoadout up to ClassSkillConfig.SaveVersion and makes it valid.
-- Future shape changes: add `if record.V == n then ... record.V = n + 1 end` steps here.
function ClassSkillService.migrate(record: any): { V: number, ByClass: { [string]: { string } } }
	if type(record) ~= "table" then
		record = {}
	end
	if type(record.V) ~= "number" then
		record.V = 1
	end
	if type(record.ByClass) ~= "table" then
		record.ByClass = {}
	end
	-- (no steps yet: version 1 is the first shape)
	record.V = ClassSkillConfig.SaveVersion
	for class, slots in record.ByClass do
		if type(class) ~= "string" or type(slots) ~= "table" then
			record.ByClass[class] = nil
		else
			local clean = {}
			for i = 1, ClassSkillConfig.Slots do
				clean[i] = if type(slots[i]) == "string" and #slots[i] <= 40 then slots[i] else ""
			end
			record.ByClass[class] = clean
		end
	end
	return record
end

local function savedRecord(player: Player): { V: number, ByClass: { [string]: { string } } }?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	data.SkillLoadout = ClassSkillService.migrate(data.SkillLoadout)
	return data.SkillLoadout
end

-- Studio QA only ("/dbg skill level <n>" / "force"): a session level for the skill unlocks, never
-- saved and never the hero's real level (no edit to Orel's save).
local DEBUG_LEVEL = "DebugSkillLevel"

-- noTester: the level for anything that is SAVED (the loadout), without the benchmark tester grant
local function heroLevel(player: Player, noTester: boolean?): number
	local level = LevelService.getLevel(player)
	local override = player:GetAttribute(DEBUG_LEVEL)
	if RunService:IsStudio() and type(override) == "number" then
		level = math.max(level, override)
	end
	if not noTester and Bench.isTester(player.UserId) then
		level = math.max(level, Bench.Tester.Level) -- (session only, never saved: BenchmarkLookConfig)
	end
	return level
end

-- Recomputes the buttons and writes SkillSlot1..N (server attributes the client reads).
local function refresh(player: Player)
	local class = KitService.getKitName(player)
	local record = savedRecord(player)
	local saved = if record then record.ByClass[class] else nil
	local slots = SkillSlots.resolve(class, heroLevel(player), player:GetAttribute("Gear_Weapon"), saved)
	local testerSkill = if Bench.isTester(player.UserId) then Bench.Tester.Skills[class] else nil
	if testerSkill and not table.find(slots, testerSkill) then
		slots[1] = testerSkill -- the benchmark skill on button 1 (attributes only; the saved loadout stays)
	end
	for i = 1, ClassSkillConfig.Slots do
		local value = slots[i]
		if player:GetAttribute(SkillSlots.ATTRIBUTE_PREFIX .. i) ~= value then
			player:SetAttribute(SkillSlots.ATTRIBUTE_PREFIX .. i, value)
		end
	end
end

local function validateLoadout(slot: unknown, id: unknown): boolean
	return Validate.isInteger(slot, 1, ClassSkillConfig.Slots) and Validate.isString(id, 40)
end

-- The player puts `id` on button `slot`. A skill already on the other button swaps places.
local function setSlot(player: Player, slot: number, id: string)
	local record = savedRecord(player)
	if not record then
		return
	end
	local class = KitService.getKitName(player)
	-- (the real level: the tester grant never reaches the saved loadout)
	local available = SkillSlots.available(class, heroLevel(player, true), player:GetAttribute("Gear_Weapon"))
	if not table.find(available, id) then
		return -- locked, another class's, or no weapon skill: ignored
	end
	local current: { string } = {}
	for i = 1, ClassSkillConfig.Slots do
		local value = player:GetAttribute(SkillSlots.ATTRIBUTE_PREFIX .. i)
		current[i] = if type(value) == "string" then value else ""
	end
	for i = 1, ClassSkillConfig.Slots do
		if i ~= slot and current[i] == id then
			current[i] = current[slot] -- swap
		end
	end
	current[slot] = id
	record.ByClass[class] = current
	refresh(player)
end

-- ===================================================================== helpers

-- Studio-only debug line for the Hunter's Mark path (QA)
local function markDebug(msg: string)
	if RunService:IsStudio() then
		print(`[ClassSkill] AR7 {msg}`)
	end
end

local function rootPos(model: Model): Vector3?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function isMonster(combatant: Combatant): boolean
	return combatant.player == nil and combatant.team ~= "Players"
end

-- Living monsters within `radius` of `at`, nearest first, except `skip` (`flat`: height ignored).
local function monstersNear(at: Vector3, radius: number, skip: { [Model]: boolean }?, flat: boolean?): { Model }
	local found: { { model: Model, d: number } } = {}
	for _, tagged in CollectionService:GetTagged(CombatConfig.Tag) do
		local combatant = if tagged:IsA("Model") then HealthService.get(tagged) else nil
		if combatant and combatant.alive and not combatant.downed and isMonster(combatant) then
			local model = combatant.model
			local p = rootPos(model)
			if p and not (skip and skip[model]) then
				local offset = p - at
				local d = if flat then Vector3.new(offset.X, 0, offset.Z).Magnitude else offset.Magnitude
				if d <= radius then
					table.insert(found, { model = model, d = d })
				end
			end
		end
	end
	table.sort(found, function(a, b)
		return a.d < b.d
	end)
	local out = {}
	for i, entry in found do
		out[i] = entry.model
	end
	return out
end

-- Extra damage from a skill's rule (burn ticks, poison, thorns, pulses).
local function extraHit(target: Model, amount: number, player: Player, actionId: string, direct: boolean?)
	local character = player.Character
	local combatant = HealthService.get(target)
	if amount <= 0 or not character or not combatant or not combatant.alive then
		return
	end
	HealthService.applyDamage(target, amount, {
		attacker = character,
		attackerPlayer = player,
		actionId = actionId,
		guardable = direct == true,
		direct = direct,
		lingering = not direct,
	})
end

-- Bosses and other "can't be moved / stunned" monsters ignore pulls (no stun-lock on bosses).
local function immovable(model: Model): boolean
	return model:GetAttribute("CannotBeRooted") == true
		or model:GetAttribute("CannotBeLifted") == true
		or model:GetAttribute("CannotBeStaggered") == true
end

local function fx(kind: string, payload: { [string]: any })
	payload.kind = kind
	Remotes.fireAll("CombatEvent", "SkillFx", payload)
end

-- ===================================================================== monster states

-- Exposed (Quake Stomp, Hunter's Mark): x DamageTaken from every player. Each source keeps its
-- own end time; the strongest one still running counts (never stacks, never outlives its source).
-- The ExposedUntil attribute (clients draw it) is the latest end of any source.
type ExposeSource = { taken: number, expires: number }
local exposedBy: { [Model]: { [string]: ExposeSource } } = {}
local function showExposed(model: Model)
	local sources = exposedBy[model]
	local latest = 0
	if sources then
		local clock = os.clock()
		for key, source in sources do
			if source.expires <= clock then
				sources[key] = nil
			else
				latest = math.max(latest, source.expires)
			end
		end
		if next(sources) == nil then
			exposedBy[model] = nil
		end
	end
	if not model.Parent then
		return
	end
	if latest > 0 then
		model:SetAttribute(
			`{ClassSkillConfig.ExposedStatus}Until`,
			workspace:GetServerTimeNow() + (latest - os.clock())
		)
	else
		StatusService.clear(model, ClassSkillConfig.ExposedStatus)
	end
end
local function expose(model: Model, key: string, seconds: number, taken: number)
	if model:GetAttribute(`CannotBe{ClassSkillConfig.ExposedStatus}`) == true then
		return
	end
	local sources = exposedBy[model] or {}
	exposedBy[model] = sources
	sources[key] = { taken = taken, expires = os.clock() + seconds }
	showExposed(model)
end
local function unexpose(model: Model, key: string)
	local sources = exposedBy[model]
	if sources and sources[key] then
		sources[key] = nil
		showExposed(model)
	end
end
local function exposedMultiplier(model: Model): number
	local sources = exposedBy[model]
	if not sources then
		return 1
	end
	local clock = os.clock()
	local best = 1
	for _, source in sources do
		if source.expires > clock then
			best = math.max(best, source.taken)
		end
	end
	return best
end

-- Hunter's Mark: one marked monster per archer; jumps on when it dies.
type MarkRecord = { player: Player, def: any, jumpsLeft: number, token: number }
local marks: { [Model]: MarkRecord } = {}
local markOf: { [Player]: Model } = {}
local markToken = 0
local function clearMark(model: Model)
	local record = marks[model]
	marks[model] = nil
	if record and markOf[record.player] == model then
		markOf[record.player] = nil
	end
	if record then
		unexpose(model, "mark")
	end
	if model.Parent then
		model:SetAttribute(ClassSkillConfig.MarkedAttribute, nil)
	end
end
local function mark(model: Model, player: Player, def: any, jumpsLeft: number)
	local old = markOf[player]
	if old and old ~= model then
		clearMark(old)
	end
	markToken += 1
	local token = markToken
	marks[model] = { player = player, def = def, jumpsLeft = jumpsLeft, token = token }
	markOf[player] = model
	model:SetAttribute(ClassSkillConfig.MarkedAttribute, true)
	markDebug(`marked {model.Name} ({jumpsLeft} jumps left)`)
	expose(model, "mark", def.Seconds, def.DamageTaken)
	task.delay(def.Seconds, function()
		local record = marks[model]
		if record and record.token == token then
			clearMark(model)
		end
	end)
end

-- Poison (Venom Fan): stacks tick damage; the assassin's hits add more; spreads on death.
type PoisonRecord = { stacks: number, expires: number, player: Player }
local poison: { [Model]: PoisonRecord } = {}
-- The (first) skill that carries Poison: its numbers drive every poison tick.
local VENOM: SkillDef? = nil
for _, skill in ClassSkillConfig.Skills do
	if skill.Effects.Poison and not VENOM then
		VENOM = skill
	end
end
local function setPoison(model: Model, stacks: number, player: Player?)
	local def = VENOM and VENOM.Effects.Poison
	if not def then
		return
	end
	stacks = math.min(stacks, def.MaxStacks)
	if stacks <= 0 then
		poison[model] = nil
		if model.Parent then
			model:SetAttribute(ClassSkillConfig.PoisonAttribute, nil)
		end
		return
	end
	if not player then
		return
	end
	poison[model] = { stacks = stacks, expires = os.clock() + def.Seconds, player = player }
	model:SetAttribute(ClassSkillConfig.PoisonAttribute, stacks)
end
local function poisonStacks(model: Model): number
	local record = poison[model]
	return if record then record.stacks else 0
end

-- Burns (Meteor): one burn per monster; a new one restarts it.
local burning: { [Model]: number } = {}
local function burn(model: Model, player: Player, def: { Ticks: number, Interval: number, Damage: number })
	local token = (burning[model] or 0) + 1
	burning[model] = token
	task.spawn(function()
		for _ = 1, def.Ticks do
			task.wait(def.Interval)
			if burning[model] ~= token then
				return
			end
			extraHit(model, def.Damage, player, "ClassSkillBurn")
		end
		if burning[model] == token then
			burning[model] = nil
		end
	end)
end

-- A burning ground area (Meteor's crater): from the landing on, every Interval each enemy inside Radius
-- takes Damage (lingering, not guardable). Walking in starts it, walking out stops it.
local function burnGround(
	model: Model,
	player: Player,
	point: Vector3,
	delay: number,
	def: { Ticks: number, Interval: number, Damage: number, Radius: number }
)
	task.delay(delay, function()
		for _ = 1, def.Ticks do
			task.wait(def.Interval)
			local attacker = HealthService.get(model)
			if not attacker or not player.Parent then
				return
			end
			local overlap = OverlapParams.new()
			overlap.FilterType = Enum.RaycastFilterType.Include
			overlap.FilterDescendantsInstances = CollectionService:GetTagged(CombatConfig.Tag)
			local seen: { [Model]: boolean } = {}
			for _, part in workspace:GetPartBoundsInRadius(point, def.Radius, overlap) do
				local target = HealthService.findFromPart(part)
				if
					target
					and not seen[target.model]
					and target.model ~= model
					and target.alive
					and not target.downed
					and HealthService.canHurt(attacker, target)
				then
					seen[target.model] = true
					extraHit(target.model, def.Damage, player, "ClassSkillBurn")
				end
			end
		end
	end)
end

-- ===================================================================== player states

-- Shield (Iron Bulwark): soaks damage; attackers take thorns.
type ShieldRecord = { points: number, max: number, expires: number, thorns: number, player: Player }
local shields: { [Model]: ShieldRecord } = {}
local thornsReadyAt: { [Model]: number } = {}
local function setShield(character: Model, record: ShieldRecord?)
	shields[character] = record
	character:SetAttribute(ClassSkillConfig.ShieldAttribute, if record then math.ceil(record.points) else nil)
	character:SetAttribute(ClassSkillConfig.ShieldAttribute .. "Max", if record then record.max else nil)
end

-- Battle Cry fury.
type BuffRecord = { expires: number, hardEnd: number, def: any }
local buffs: { [Player]: BuffRecord } = {}
local function showBuff(player: Player)
	local character = player.Character
	local record = buffs[player]
	if character then
		local serverEnd = if record then now() + (record.expires - os.clock()) else nil
		character:SetAttribute(ClassSkillConfig.BuffAttribute, serverEnd)
	end
end

-- Shadow Step ambush: the next direct hit with anything else.
type AmbushRecord = { expires: number, multiplier: number, from: string }
local ambush: { [Player]: AmbushRecord } = {}
local function setAmbush(player: Player, record: AmbushRecord?)
	ambush[player] = record
	local character = player.Character
	if character then
		character:SetAttribute(
			ClassSkillConfig.AmbushAttribute,
			if record then now() + (record.expires - os.clock()) else nil
		)
	end
end

-- Per cast: where a ground area landed (Pull, CoreBonus) and heal left (HealPerHit).
local areaCentre: { [Player]: { [string]: Vector3 } } = {}
local healLeft: { [Player]: { [string]: number } } = {}

-- ===================================================================== the rules

-- One damage modifier for all of it: shields on players; exposed / buffs / skill bonuses on monsters.
local function inArenaNow(model: Model?): boolean
	return model ~= nil and model.Parent ~= nil and not SkillSlots.classSkillsHere(model:GetPivot().Position)
end

local function modify(target: Combatant, amount: number, info: HealthService.DamageInfo): number
	if amount <= 0 then
		return amount -- already soaked (dodge, guard): no thorns, no ambush used up
	end
	-- A player's shield soaks the hit first; the attacker gets thorns.
	if target.player then
		local record = shields[target.model]
		if not record or inArenaNow(target.model) then
			return amount
		end
		if os.clock() >= record.expires or record.points <= 0 then
			setShield(target.model, nil)
			return amount
		end
		local soaked = math.min(record.points, amount)
		record.points -= soaked
		setShield(target.model, if record.points > 0 then record else nil)
		local attacker = info.attacker
		local attackerCombatant = if attacker then HealthService.get(attacker) else nil
		if
			attacker
			and attackerCombatant
			and isMonster(attackerCombatant)
			and record.thorns > 0
			and not info.lingering
		then
			if (thornsReadyAt[attacker] or 0) <= os.clock() then
				thornsReadyAt[attacker] = os.clock() + 0.3
				task.defer(extraHit, attacker, record.thorns, record.player, "ClassTankBulwarkThorns")
			end
		end
		return amount - soaked
	end

	local player = info.attackerPlayer
	if not player or not isMonster(target) or inArenaNow(player.Character) then
		return amount -- class-skill bonuses stay out of Orel's arena (ClassSkillConfig.ArenaToo)
	end
	local model = target.model
	local multiplier = exposedMultiplier(model)

	local skill = if info.actionId then SkillSlots.get(info.actionId) else nil
	if skill and info.direct then
		local e = skill.Effects
		if e.VsExposed and multiplier > 1 then
			multiplier *= e.VsExposed.Multiplier
		end
		if e.VsStatus then
			for _, status in e.VsStatus.Statuses do
				if StatusService.has(model, status) or ActionState.get(model) == status then
					multiplier *= e.VsStatus.Multiplier
					break
				end
			end
		end
		if e.Execute and target.health < target.maxHealth * e.Execute.Below then
			multiplier *= e.Execute.Multiplier
		end
		local character = player.Character
		local from = if character then rootPos(character) else nil
		local at = rootPos(model)
		if e.PointBlank and from and at and (at - from).Magnitude <= e.PointBlank.Within then
			multiplier *= e.PointBlank.Multiplier
		end
		local centre = areaCentre[player] and areaCentre[player][skill.Id]
		if e.CoreBonus and centre and at then
			local flat = Vector3.new(at.X - centre.X, 0, at.Z - centre.Z)
			if flat.Magnitude <= e.CoreBonus.Radius then
				multiplier *= e.CoreBonus.Multiplier
			end
		end
		if e.VsPoison then
			multiplier *= 1 + e.VsPoison.PerStack * poisonStacks(model)
		end
	end

	local buff = buffs[player]
	if buff and os.clock() < buff.expires then
		multiplier *= buff.def.DamageMultiplier
	end

	local sneak = ambush[player]
	if sneak and info.direct and info.actionId ~= sneak.from then
		if os.clock() < sneak.expires then
			multiplier *= sneak.multiplier
			fx("ClassAmbush", { at = rootPos(model) })
		end
		setAmbush(player, nil) -- one hit only (or it ran out)
	end

	return if multiplier == 1 then amount else math.round(amount * multiplier)
end

-- After a hit landed: the states a skill leaves behind.
local function onDamaged(target: Combatant, _amount: number, info: HealthService.DamageInfo)
	local player = info.attackerPlayer
	if not player or not info.direct or not isMonster(target) then
		return
	end
	local model = target.model
	local skill = if info.actionId then SkillSlots.get(info.actionId) else nil

	-- Any direct hit by a player: battle fury goes on; the venom assassin's hits add poison.
	local buff = buffs[player]
	if buff and os.clock() < buff.expires then
		buff.expires = math.min(buff.expires + buff.def.ExtendPerHit, buff.hardEnd)
		showBuff(player)
	end
	local venom = VENOM and VENOM.Effects.Poison
	if venom and not skill and poisonStacks(model) > 0 and target.alive then
		for i = 1, ClassSkillConfig.Slots do
			if VENOM and player:GetAttribute(SkillSlots.ATTRIBUTE_PREFIX .. i) == VENOM.Id then
				setPoison(model, poisonStacks(model) + venom.BasicHitsAdd, player)
				break
			end
		end
	end

	if not skill then
		return
	end
	local e = skill.Effects
	if e.HealPerHit then
		local casts = healLeft[player]
		local left = if casts then casts[skill.Id] or 0 else 0
		local amount = math.min(e.HealPerHit.Amount, left)
		local character = player.Character
		if casts and amount > 0 and character then
			casts[skill.Id] = left - amount
			HealthService.heal(character, amount)
		end
	end
	if not target.alive then
		if e.Mark then
			-- a Hunter's Mark shot that kills: no mark on a corpse, but the mark still bursts on clients
			local at = rootPos(model)
			markDebug(`killing-blow mark on {model.Name} at {tostring(at)}`)
			if at then
				fx("ClassMarkDeath", { at = at, target = model })
			end
		end
		return -- the killing blow: no states on a corpse
	end
	if e.Expose then
		expose(model, skill.Id, e.Expose.Seconds, e.Expose.DamageTaken)
	end
	if e.Mark then
		mark(model, player, e.Mark, e.Mark.MaxJumps)
		fx("ClassMark", { target = model })
	end
	if e.Status then
		if e.Status.Status == "Staggered" then
			StatusService.stagger(model, e.Status.Seconds)
		else
			StatusService.apply(model, e.Status.Status, e.Status.Seconds)
		end
	end
	if e.Burn then
		burn(model, player, e.Burn)
	end
	if e.Poison then
		setPoison(model, poisonStacks(model) + e.Poison.AddStacks, player)
	end
	if e.Ambush then
		setAmbush(
			player,
			{ expires = os.clock() + e.Ambush.Seconds, multiplier = e.Ambush.Multiplier, from = skill.Id }
		)
	end
	-- Pull: Idle only, or with NotActive every state but the target's own Active (DANA 12-04: a leaper's
	-- or charger's scripted move runs in Active; a pull would cut it short or move it off its telegraph)
	local state = ActionState.get(model)
	local pullable = if e.Pull and e.Pull.NotActive then state ~= "Active" else state == "Idle"
	if e.Pull and not immovable(model) and pullable then
		local centre = areaCentre[player] and areaCentre[player][skill.Id]
		local at = rootPos(model)
		if centre and at then
			local flat = Vector3.new(centre.X - at.X, 0, centre.Z - at.Z)
			local distance = flat.Magnitude
			if distance > 1.5 then
				local step = math.min(e.Pull.Studs, distance - 1.5)
				MovementService.moveTo(model, at + flat.Unit * step, 0.2, 0, ActionState.token(model))
			end
		end
	end
end

local function onDied(target: Combatant, info: HealthService.DamageInfo?)
	local model = target.model
	local player = if info then info.attackerPlayer else nil
	local skill = if info and info.actionId then SkillSlots.get(info.actionId) else nil

	-- Death Mark: a kill makes it ready again.
	if skill and skill.Effects.ResetOnKill and player and player.Character then
		ActionState.startCooldown(player.Character, skill.Id, 0)
		fx("ClassReset", { player = player, at = rootPos(model) })
	end

	-- Hunter's Mark jumps to the nearest monster.
	local record = marks[model]
	markDebug(`onDied {model.Name}: marked={record ~= nil}`)
	if record then
		local at = rootPos(model)
		clearMark(model)
		if at then
			-- every marked death bursts on clients (the jump below is only sent when a next prey exists)
			fx("ClassMarkDeath", { at = at, target = model })
		end
		if at and record.jumpsLeft > 0 and record.player.Parent then
			local nextModel = monstersNear(at, record.def.JumpRadius, { [model] = true })[1]
			if nextModel then
				mark(nextModel, record.player, record.def, record.jumpsLeft - 1)
				fx("ClassMarkJump", { from = at, target = nextModel })
			end
		end
	end

	-- Poison spreads half its stacks to the nearest monsters.
	local venom = VENOM and VENOM.Effects.Poison
	local stacks = poisonStacks(model)
	local poisoned = poison[model]
	if venom and poisoned and stacks > 0 then
		local at = rootPos(model)
		if at then
			local share = math.ceil(stacks / 2)
			local spread = {}
			for _, other in monstersNear(at, venom.SpreadRadius, { [model] = true }) do
				if #spread >= 3 then
					break
				end
				setPoison(other, poisonStacks(other) + share, poisoned.player)
				table.insert(spread, other)
			end
			if #spread > 0 then
				fx("ClassPoisonSpread", { from = at, targets = spread })
			end
		end
	end

	setPoison(model, 0, nil)
	burning[model] = nil
	exposedBy[model] = nil
	thornsReadyAt[model] = nil
end

-- A class skill just started (the server accepted it): self effects and area bookkeeping.
local function onStarted(model: Model, actionId: string, _aim: Vector3, _lockTarget: Model?, activeAt: number)
	local skill = SkillSlots.get(actionId)
	local player = Players:GetPlayerFromCharacter(model)
	if not skill or not player then
		return
	end
	local e = skill.Effects
	local token = ActionState.token(model)
	healLeft[player] = healLeft[player] or {}
	areaCentre[player] = areaCentre[player] or {}
	if e.HealPerHit then
		healLeft[player][skill.Id] = e.HealPerHit.CapPerCast
	end

	if e.Shield then
		local def = e.Shield
		task.delay(activeAt, function()
			if not ActionState.isCurrent(model, token) then
				return
			end
			local at = rootPos(model)
			local enemies = if at then math.min(#monstersNear(at, def.Radius), def.MaxEnemies) else 0
			local points = def.Base + def.PerEnemy * enemies
			setShield(model, {
				points = points,
				max = points,
				expires = os.clock() + def.Seconds,
				thorns = def.Thorns,
				player = player,
			})
			CombatLog.line(model, nil, skill.Id, 0, `shield {points} ({enemies} enemies)`)
			task.delay(def.Seconds, function()
				local record = shields[model]
				if record and os.clock() >= record.expires and model.Parent then
					setShield(model, nil)
				end
			end)
		end)
	end

	if e.Buff then
		local def = e.Buff
		task.delay(activeAt, function()
			if not ActionState.isCurrent(model, token) then
				return
			end
			local start = os.clock()
			buffs[player] = { expires = start + def.Seconds, hardEnd = start + def.MaxSeconds, def = def }
			showBuff(player)
			local at = rootPos(model)
			if at then
				for _, other in monstersNear(at, def.Radius) do
					StatusService.stagger(other, def.StaggerSeconds)
				end
				fx("ClassRoar", { attacker = model, at = at })
			end
			-- Ends when the (possibly extended) time runs out.
			task.spawn(function()
				while true do
					local record = buffs[player]
					if not record or record.hardEnd ~= start + def.MaxSeconds then
						return -- replaced by a newer cry
					end
					local left = record.expires - os.clock()
					if left <= 0 then
						buffs[player] = nil
						showBuff(player)
						return
					end
					task.wait(math.min(left, 0.5))
				end
			end)
		end)
	end

	if e.Lashes then
		-- hits around you during the windup (Titan Slam's lashes in the leap), before the main hit
		local def = e.Lashes
		for _, at in def.Times do
			task.delay(at, function()
				if not ActionState.isCurrent(model, token) then
					return -- stunned or cancelled out of the leap
				end
				local root = model:FindFirstChild("HumanoidRootPart")
				local from = rootPos(model)
				if not from or not root or not root:IsA("BasePart") then
					return
				end
				local hit = 0
				-- flat distance: from mid-leap (7 studs up) a 3D radius reached only ~7 studs
				for _, other in monstersNear(from, def.Radius, nil, true) do
					if hit >= skill.Action.MaxTargets then
						break
					end
					if HitQuery.hasLineOfSight(root :: BasePart, HealthService.get(other) :: Combatant) then
						hit += 1
						extraHit(other, def.Damage, player, skill.Id, true)
					end
				end
			end)
		end
	end

	if e.Pulses then
		local def = e.Pulses
		for i = 1, def.Count do
			task.delay(activeAt + i * def.Interval, function()
				if not ActionState.isCurrent(model, token) then
					return -- stunned or knocked out of the spin
				end
				local root = model:FindFirstChild("HumanoidRootPart")
				local at = rootPos(model)
				if not at or not root or not root:IsA("BasePart") then
					return
				end
				local hit = 0
				for _, other in monstersNear(at, def.Radius) do
					if hit >= skill.Action.MaxTargets then
						break
					end
					if HitQuery.hasLineOfSight(root :: BasePart, HealthService.get(other) :: Combatant) then
						hit += 1
						extraHit(other, def.Damage, player, skill.Id, true)
					end
				end
			end)
		end
	end
end

-- ===================================================================== start

function ClassSkillService.start()
	HealthService.addDamageModifier("classSkills", modify)
	HealthService.onDamaged(onDamaged)
	HealthService.onDied(onDied)
	AttackService.onActionStarted(onStarted)
	-- Where a class skill's ground area landed (Pull / CoreBonus centre, and the client looks).
	AttackService.onAreaLanded(function(model: Model, actionId: string, point: Vector3)
		local skill = SkillSlots.get(actionId)
		local player = Players:GetPlayerFromCharacter(model)
		local area = if skill then skill.Action.AreaPulses else nil
		if not skill or not player or not area then
			return
		end
		areaCentre[player] = areaCentre[player] or {}
		areaCentre[player][skill.Id] = point
		-- attacker: so a class FX module can tell whose area it is (MageFX draws the Mage's)
		fx("ClassArea", { id = skill.Id, at = point, radius = area.Radius, delay = area.Delay, attacker = model })
		local ground = skill.Effects.BurnGround
		if ground then
			burnGround(model, player, point, area.Delay, ground)
		end
	end)

	for _, level in ClassSkillConfig.UnlockLevels do
		LevelService.addUnlock(level, "New class skill! (Menu > Skills)")
	end

	Remotes.onEvent("SkillLoadout", validateLoadout, function(player: Player, slot: any, id: any)
		setSlot(player, slot, id)
	end)

	-- Level-up that unlocks a skill for the current class: the client shows a "new skill" card.
	LevelService.onLevelUp(function(player: Player, newLevel: number, oldLevel: number)
		refresh(player)
		for _, skill in SkillSlots.forClass(KitService.getKitName(player)) do
			if skill.Level > oldLevel and skill.Level <= newLevel then
				Remotes.fireClient("StageEvent", player, "SkillUnlocked", { id = skill.Id })
			end
		end
	end)

	PlayerData.onLoaded(function(player: Player)
		refresh(player)
	end)

	local function watch(player: Player)
		for _, name in { "Level", "Gear_Weapon", "Class" } do
			player:GetAttributeChangedSignal(name):Connect(function()
				refresh(player)
			end)
		end
		player.CharacterAdded:Connect(function(character: Model)
			setAmbush(player, nil)
			buffs[player] = nil
			refresh(player)
			character:SetAttribute(ClassSkillConfig.BuffAttribute, nil)
		end)
		refresh(player)
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player: Player)
		local markedModel = markOf[player]
		if markedModel then
			clearMark(markedModel)
		end
		buffs[player] = nil
		ambush[player] = nil
		areaCentre[player] = nil
		healLeft[player] = nil
		for model, record in poison do
			if record.player == player then
				setPoison(model, 0, player)
			end
		end
	end)

	-- Poison ticks + expiry, shield expiry, clean-up of removed models. Each entry in its own pcall:
	-- one bad entry never skips the clean-up of all the others (audit 2.12).
	local function safe(f: (...any) -> ...any, ...: any)
		local ok, err = pcall(f, ...)
		if not ok then
			warn(`[ClassSkillTicks] entry failed: {err}`)
		end
	end
	task.spawn(function()
		local def = VENOM and VENOM.Effects.Poison
		local tickEvery = if def then def.TickSeconds else 1
		while true do
			task.wait(tickEvery)
			local ok, err = pcall(function()
				local clock = os.clock()
				for model, record in table.clone(poison) do -- a kill spreads poison mid-loop
					if poison[model] ~= record then
						continue
					end
					if not model.Parent or clock >= record.expires then
						safe(setPoison, model, 0, record.player)
					elseif def and record.player.Parent then
						safe(extraHit, model, record.stacks * def.DamagePerStack, record.player, "ClassSkillPoison")
					end
				end
				for character, record in shields do
					if not character.Parent or clock >= record.expires then
						if character.Parent then
							safe(setShield, character, nil)
						else
							shields[character] = nil
						end
					end
				end
				for model in exposedBy do
					if model.Parent then
						safe(showExposed, model) -- drops sources that ran out
					else
						exposedBy[model] = nil
					end
				end
				for model in thornsReadyAt do
					if not model.Parent then
						thornsReadyAt[model] = nil
					end
				end
				for model in marks do
					if not model.Parent then
						safe(clearMark, model)
					end
				end
			end)
			if not ok then
				warn(`[ClassSkillTicks] tick failed: {err}`)
			end
		end
	end)
end

-- ===================================================================== Studio test hooks
-- "/dbg skill ..." (CombatDebug, Studio only). Lets a tester check the skill system without taps.
local debugReturn: { [Player]: CFrame } = {}

local function debugSlots(player: Player): string
	local parts = {}
	for i = 1, ClassSkillConfig.Slots do
		table.insert(parts, `{i}={player:GetAttribute(SkillSlots.ATTRIBUTE_PREFIX .. i) or "-"}`)
	end
	return table.concat(parts, " ")
end

local DEBUG_FLAGS = { "Exposed", "Staggered", "Slowed", "Rooted", "Frozen", "Lifted", "Knockdown" }

function ClassSkillService.debug(player: Player, args: { string })
	local sub = string.lower(args[1] or "")
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not character or not root or not root:IsA("BasePart") then
		warn("[Skill] no character")
		return
	end
	local class = KitService.getKitName(player)
	if sub == "tankset" then
		-- the Tank look set (TankKitConfig.Visuals.Sets); KitVisuals recolours the rods live
		local id = args[2] or ""
		local Visuals = TankKitConfig.Visuals
		if not Visuals.Sets[id] then
			warn(`[Skill] usage: /dbg skill tankset <Molten|Void|Blood>`)
			return
		end
		player:SetAttribute(Visuals.SetAttribute, id)
		print(`[Skill] {player.Name}: Tank set {id}`)
		return
	end
	if sub == "list" then
		local available = SkillSlots.available(class, heroLevel(player), player:GetAttribute("Gear_Weapon"))
		print(
			`[Skill] {class} Lv {heroLevel(player)} can use: {table.concat(available, ", ")} | buttons {debugSlots(
				player
			)}`
		)
	elseif sub == "level" then
		local value = tonumber(args[2])
		player:SetAttribute(DEBUG_LEVEL, value)
		refresh(player)
		print(
			`[Skill] skill unlock level {if value then value else "back to the real one"} | buttons {debugSlots(player)}`
		)
	elseif sub == "force" then
		-- casts skill `id` now (any level, any button, cooldowns apply); the saved loadout is untouched
		local id = args[2] or ""
		local info = SkillSlots.info(id, player:GetAttribute("Gear_Weapon"))
		if not info then
			warn(`[Skill] force: no skill "{id}" (ids: /dbg skill list after /dbg skill level 99)`)
			return
		end
		local here = root.Position
		local target = monstersNear(here, 40)[1]
		local aim = if target then (target:GetPivot().Position - here) else root.CFrame.LookVector
		aim = Vector3.new(aim.X, 0, aim.Z)
		aim = if aim.Magnitude > 0.01 then aim.Unit else root.CFrame.LookVector
		local reason = AttackService.tryStartAction(character, info.ActionId, aim, target)
		print(`[Skill] force {id} ({info.ActionId}) -> {reason or "STARTED"}`)
	elseif sub == "set" then
		-- the same path as a tap on the Skills screen
		local slot = tonumber(args[2])
		local id = args[3] or ""
		if not validateLoadout(slot, id) then
			warn("[Skill] usage: /dbg skill set <1|2> <id|Weapon>")
			return
		end
		setSlot(player, slot :: number, id)
		print(`[Skill] buttons now {debugSlots(player)}`)
	elseif sub == "use" then
		-- the same server check + start as the button (AttackRequest)
		local slot = tonumber(args[2]) or 1
		local value = player:GetAttribute(SkillSlots.ATTRIBUTE_PREFIX .. slot)
		local id = if type(value) == "string" then value else ""
		local info = SkillSlots.info(id, player:GetAttribute("Gear_Weapon"))
		if not info then
			warn(`[Skill] button {slot} is empty`)
			return
		end
		local here = root.Position
		local target = monstersNear(here, 40)[1]
		local aim = if target then (target:GetPivot().Position - here) else root.CFrame.LookVector
		aim = Vector3.new(aim.X, 0, aim.Z)
		aim = if aim.Magnitude > 0.01 then aim.Unit else root.CFrame.LookVector
		local reason: string?
		if not KitService.inLoadout(player, info.ActionId) then
			reason = "not in loadout"
		else
			reason = AttackService.tryStartAction(character, info.ActionId, aim, target)
		end
		print(`[Skill] use {slot} ({info.ActionId}) -> {reason or "STARTED"}`)
	elseif sub == "state" then
		-- every monster within 40 studs: health, status flags, skill marks, immovable
		local found = monstersNear(root.Position, 40)
		if #found == 0 then
			print("[Skill] no monster within 40 studs")
		end
		local t = now()
		for _, model in found do
			local combatant = HealthService.get(model)
			local flags = {}
			for _, flag in DEBUG_FLAGS do
				local untilTime = model:GetAttribute(flag .. "Until")
				if type(untilTime) == "number" and untilTime > t then
					table.insert(flags, `{flag}({string.format("%.1f", untilTime - t)}s)`)
				end
			end
			for _, attr in
				{
					ClassSkillConfig.MarkedAttribute,
					ClassSkillConfig.PoisonAttribute,
					"CannotBeRooted",
					"CannotBeLifted",
					"CannotBeStaggered",
				}
			do
				local v = model:GetAttribute(attr)
				if v ~= nil and v ~= false and v ~= 0 then
					table.insert(flags, `{attr}={v}`)
				end
			end
			local p = model:GetPivot().Position
			print(
				`[Skill] {model.Name} hp {combatant and math.floor(combatant.health) or "?"} at`
					.. ` ({math.floor(p.X)},{math.floor(p.Z)}) d={math.floor((p - root.Position).Magnitude)}`
					.. ` immovable={immovable(model)} {table.concat(flags, " ")}`
			)
		end
	elseif sub == "arena" then
		-- teleport into the arena (or "arena back") and report whether the buttons still work
		if string.lower(args[2] or "") == "back" then
			local back = debugReturn[player]
			if back then
				MovementService.exempt(character, CombatConfig.Movement.ExemptGraceSeconds)
				character:PivotTo(back)
				debugReturn[player] = nil
			end
		else
			debugReturn[player] = debugReturn[player] or character:GetPivot()
			local origin = require(ReplicatedStorage.Shared.Config.ArenaConfig).Origin :: Vector3
			MovementService.exempt(character, CombatConfig.Movement.ExemptGraceSeconds)
			character:PivotTo(CFrame.new(origin + Vector3.new(0, 5, 0)))
		end
		task.wait(0.2)
		for i = 1, ClassSkillConfig.Slots do
			local value = player:GetAttribute(SkillSlots.ATTRIBUTE_PREFIX .. i)
			local info = if type(value) == "string"
				then SkillSlots.info(value, player:GetAttribute("Gear_Weapon"))
				else nil
			if info then
				print(
					`[Skill] button {i} {info.ActionId}: allowed here = {KitService.inLoadout(player, info.ActionId)}`
				)
			end
		end
		print(`[Skill] class skills here = {SkillSlots.classSkillsHere(character:GetPivot().Position)}`)
	elseif sub == "weapon" then
		-- test only: pretend this Armory weapon is equipped ("none" clears it)
		local id = args[2] or ""
		player:SetAttribute("Gear_Weapon", if string.lower(id) == "none" then "" else id)
		task.wait(0.1)
		print(`[Skill] Gear_Weapon={player:GetAttribute("Gear_Weapon")} buttons {debugSlots(player)}`)
	else
		warn(
			"[Skill] usage: /dbg skill list | set <1|2> <id|Weapon> | use <1|2> | state | arena [back] | weapon <id|none>"
		)
	end
end

Players.PlayerRemoving:Connect(function(leaving: Player)
	debugReturn[leaving] = nil
end)

return ClassSkillService
