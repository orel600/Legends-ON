--!strict
-- The only place health changes. Players and NPCs use the same API: anything with health is a
-- "combatant" (a Model). Health replicates to clients through attributes; clients never write it.
-- Hooks: onDamaged, onDied, onDowned, onSpawned (register and revive), onRemoved.
-- Damage modifiers (e.g. guard) can change incoming damage before it lands.
-- A downed interceptor (DownedService) can turn "reached 0 HP" into Downed instead of dead.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local CombatLog = require(script.Parent.CombatLog)

export type Combatant = {
	model: Model,
	player: Player?, -- set for player characters, nil for NPCs
	team: string, -- "Players" | "Creatures" | "Training" ... (see canHurt)
	maxHealth: number,
	health: number,
	alive: boolean, -- false once dead; a Downed combatant is still alive
	downed: boolean,
	invulnerable: boolean, -- debug god mode; later also i-frames
}

-- Mutable on purpose: modifiers write guardResult so later steps (grab) can see a parry/guard.
export type DamageInfo = {
	attacker: Model?,
	attackerPlayer: Player?,
	actionId: string?,
	guardable: boolean?,
	guardResult: string?, -- "guard" | "parry" | nil
	charged: boolean?, -- came from a charged action (co-op finishers)
	breaksGuard: boolean?, -- a guard-breaking action: its own hit ignores a creature's front guard
	direct: boolean?, -- an attack a player AIMED and executed (only these consume states: shatter etc.);
	-- walls, burns and other lingering damage leave it nil, so they never consume anything
	coop: boolean?, -- set when the co-op bonus applied
	lingering: boolean?, -- burns and wall ticks (MageService): no per-tick hit VFX on clients
	-- ignores a creature's FRONT guard reduction (GuardPercent) without breaking the guard (Collapse)
	ignoresGuard: boolean?,
	crit: boolean?, -- set by CritService: a critical hit (clients show the big gold number)
	critDamage: number?, -- CritService: the full crit damage (a killing hit only applies the HP left)
	-- A boosted hit (a backstab, or a charge released above x1): clients show it as hitType "crit"
	-- (WarriorFX's heavy impact). Visual only: the damage was multiplied before it got here.
	boosted: boolean?,
	armored: boolean?, -- CreatureService: an unbroken armor cut this hit (clients say ARMOR to the hitter)
}

type DamagedCallback = (target: Combatant, amount: number, info: DamageInfo) -> ()
type DiedCallback = (target: Combatant, info: DamageInfo?) -> ()
type CombatantCallback = (target: Combatant) -> ()
export type DamageModifier = (target: Combatant, amount: number, info: DamageInfo) -> number
export type DownedInterceptor = (target: Combatant, info: DamageInfo?) -> boolean

local HealthService = {}

local combatants: { [Model]: Combatant } = {}
local damagedCallbacks: { DamagedCallback } = {}
local diedCallbacks: { DiedCallback } = {}
local downedCallbacks: { DiedCallback } = {}
local spawnedCallbacks: { CombatantCallback } = {}
local removedCallbacks: { CombatantCallback } = {}
local modifiers: { { name: string, fn: DamageModifier } } = {}
local downedInterceptor: DownedInterceptor? = nil

local function fire(label: string, list: { any }, ...: any)
	for _, callback in list do
		local ok, err = pcall(callback, ...)
		if not ok then
			warn(`HealthService: {label} callback failed: {err}`)
		end
	end
end

-- Pushes the server's numbers to the model (attributes) and, for characters, the Humanoid.
-- A Downed character keeps Humanoid.Health at 1 so Roblox does not kill it.
local function sync(combatant: Combatant)
	local model = combatant.model
	model:SetAttribute(CombatConfig.MaxHealthAttribute, combatant.maxHealth)
	model:SetAttribute(CombatConfig.HealthAttribute, combatant.health)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid.MaxHealth = combatant.maxHealth
		humanoid.Health = if combatant.downed then 1 else combatant.health
	end
end

local function die(combatant: Combatant, info: DamageInfo?)
	combatant.alive = false
	combatant.downed = false
	combatant.health = 0
	sync(combatant)
	fire("died", diedCallbacks, combatant, info)
end

-- Health just reached 0: Downed if the interceptor says so, else dead.
-- The outcome is decided BEFORE the only sync at 0 HP, so a Downed character's Humanoid goes
-- straight to 1 and never to 0 (Humanoid.Health = 0 would make Roblox kill it).
-- `applied` > 0 also fires onDamaged, after the sync and before onDowned / onDied.
local function reachZero(combatant: Combatant, info: DamageInfo?, applied: number)
	combatant.health = 0
	local interceptor = downedInterceptor
	local downed = interceptor ~= nil and not combatant.downed and interceptor(combatant, info)
	if downed then
		combatant.downed = true
	else
		combatant.alive = false
		combatant.downed = false
	end
	sync(combatant)
	if applied > 0 and info then
		fire("damaged", damagedCallbacks, combatant, applied, info)
	end
	if downed then
		fire("downed", downedCallbacks, combatant, info)
	else
		fire("died", diedCallbacks, combatant, info)
	end
end

local function unregister(model: Model)
	local combatant = combatants[model]
	if not combatant then
		return
	end
	combatants[model] = nil
	CollectionService:RemoveTag(model, CombatConfig.Tag)
	fire("removed", removedCallbacks, combatant)
end

-- Gives a model health. It is unregistered automatically when it leaves the game tree.
-- `team` defaults to "Players" for player characters and "Training" for anything else.
function HealthService.register(model: Model, maxHealth: number, player: Player?, team: string?): Combatant
	assert(not combatants[model], `HealthService: {model:GetFullName()} already registered`)
	assert(maxHealth > 0, "HealthService: maxHealth must be positive")
	local combatant: Combatant = {
		model = model,
		player = player,
		team = team or (if player then "Players" else "Training"),
		maxHealth = maxHealth,
		health = maxHealth,
		alive = true,
		downed = false,
		invulnerable = false,
	}
	combatants[model] = combatant
	model:SetAttribute(CombatConfig.TeamAttribute, combatant.team)
	sync(combatant)
	CollectionService:AddTag(model, CombatConfig.Tag)
	model.AncestryChanged:Connect(function()
		if model.Parent == nil then
			unregister(model)
		end
	end)
	fire("spawned", spawnedCallbacks, combatant)
	return combatant
end

-- May `attacker` hurt `target`? Never the same team, except players when FriendlyFire is on.
-- Every damage path checks this (shape hits, hooks, grabs, throws, creature attacks).
function HealthService.canHurt(attacker: Combatant, target: Combatant): boolean
	if attacker.team ~= target.team then
		return true
	end
	return attacker.team == "Players" and CombatConfig.FriendlyFire
end

function HealthService.get(model: Model): Combatant?
	return combatants[model]
end

-- Finds the combatant a hit part belongs to (any depth inside the model).
function HealthService.findFromPart(part: Instance): Combatant?
	local current: Instance? = part
	while current and current ~= workspace do
		if current:IsA("Model") then
			local combatant = combatants[current]
			if combatant then
				return combatant
			end
		end
		current = current.Parent
	end
	return nil
end

-- The only way to deal damage. Returns the damage actually applied (0 if blocked, dead, Downed or unknown).
function HealthService.applyDamage(model: Model, amount: number, info: DamageInfo): number
	local combatant = combatants[model]
	if not combatant or not combatant.alive or combatant.downed or combatant.invulnerable then
		return 0
	end
	if amount ~= amount or amount <= 0 then
		return 0
	end
	for _, modifier in modifiers do
		local ok, result = pcall(modifier.fn, combatant, amount, info)
		if ok and type(result) == "number" and result == result then
			local changed = math.max(0, result)
			if changed ~= amount then
				-- Studio log: which rule changed the damage (e.g. "modifier guard: 22 -> 11").
				CombatLog.line(
					info.attacker,
					combatant.model,
					info.actionId or "-",
					changed,
					`modifier {modifier.name}: {amount} -> {changed}`
				)
			end
			amount = changed
		elseif not ok then
			warn(`HealthService: damage modifier {modifier.name} failed: {result}`)
		end
	end
	if amount <= 0 then
		return 0
	end
	local applied = math.min(amount, combatant.health)
	if combatant.health - applied <= 0 then
		reachZero(combatant, info, applied)
		return applied
	end
	combatant.health -= applied
	sync(combatant)
	fire("damaged", damagedCallbacks, combatant, applied, info)
	return applied
end

-- Gives health back (never above max). No effect on dead or Downed combatants (use reviveFromDowned).
function HealthService.heal(model: Model, amount: number): number
	local combatant = combatants[model]
	if not combatant or not combatant.alive or combatant.downed or amount ~= amount or amount <= 0 then
		return 0
	end
	local healed = math.min(amount, combatant.maxHealth - combatant.health)
	combatant.health += healed
	sync(combatant)
	return healed
end

-- Kills without damage (fell off the map, Humanoid died, bled out). No-op if already dead.
function HealthService.kill(model: Model, info: DamageInfo?)
	local combatant = combatants[model]
	if combatant and combatant.alive then
		die(combatant, info)
	end
end

-- Brings a dead combatant back at full health (NPCs; players get a new character instead).
function HealthService.revive(model: Model)
	local combatant = combatants[model]
	if not combatant or combatant.alive then
		return
	end
	combatant.alive = true
	combatant.downed = false
	combatant.health = combatant.maxHealth
	sync(combatant)
	fire("spawned", spawnedCallbacks, combatant)
end

-- Ends Downed with some health back. Returns false if the target was not Downed.
function HealthService.reviveFromDowned(model: Model, health: number): boolean
	local combatant = combatants[model]
	if not combatant or not combatant.alive or not combatant.downed then
		return false
	end
	combatant.downed = false
	combatant.health = math.clamp(health, 1, combatant.maxHealth)
	sync(combatant)
	return true
end

-- Sets health directly (debug). 0 goes through the same Downed/death rule as damage.
function HealthService.setHealth(model: Model, health: number)
	local combatant = combatants[model]
	if not combatant or not combatant.alive or combatant.downed or health ~= health then
		return
	end
	local clamped = math.clamp(health, 0, combatant.maxHealth)
	if clamped <= 0 then
		reachZero(combatant, nil, 0)
		return
	end
	combatant.health = clamped
	sync(combatant)
end

-- Changes a combatant's max health and scales its current health with it (same fraction).
function HealthService.setMaxHealth(model: Model, maxHealth: number)
	local combatant = combatants[model]
	if not combatant or maxHealth <= 0 or combatant.maxHealth == maxHealth then
		return
	end
	local fraction = combatant.health / combatant.maxHealth
	combatant.maxHealth = maxHealth
	if combatant.alive and not combatant.downed then
		combatant.health = math.clamp(maxHealth * fraction, 1, maxHealth)
	end
	sync(combatant)
end

function HealthService.setInvulnerable(model: Model, on: boolean)
	local combatant = combatants[model]
	if combatant then
		combatant.invulnerable = on
	end
end

-- `name` shows up in the Studio log whenever this modifier changes a hit's damage.
function HealthService.addDamageModifier(name: string, modifier: DamageModifier)
	table.insert(modifiers, { name = name, fn = modifier })
end

function HealthService.setDownedInterceptor(interceptor: DownedInterceptor)
	assert(downedInterceptor == nil, "HealthService: downed interceptor already set")
	downedInterceptor = interceptor
end

function HealthService.onDamaged(callback: DamagedCallback)
	table.insert(damagedCallbacks, callback)
end

function HealthService.onDied(callback: DiedCallback)
	table.insert(diedCallbacks, callback)
end

function HealthService.onDowned(callback: DiedCallback)
	table.insert(downedCallbacks, callback)
end

function HealthService.onSpawned(callback: CombatantCallback)
	table.insert(spawnedCallbacks, callback)
end

function HealthService.onRemoved(callback: CombatantCallback)
	table.insert(removedCallbacks, callback)
end

return HealthService
