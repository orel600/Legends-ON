--!strict
-- The only place health changes. Players and NPCs use the same API: anything with health is a
-- "combatant" (a Model). Health replicates to clients through attributes; clients never write it.
-- Hooks: onDamaged, onDied, onSpawned (register and revive), onRemoved.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)

export type Combatant = {
	model: Model,
	player: Player?, -- set for player characters, nil for NPCs
	maxHealth: number,
	health: number,
	alive: boolean,
	invulnerable: boolean, -- debug god mode; later also i-frames
}

export type DamageInfo = {
	attacker: Model?,
	attackerPlayer: Player?,
	actionId: string?,
}

type DamagedCallback = (target: Combatant, amount: number, info: DamageInfo) -> ()
type DiedCallback = (target: Combatant, info: DamageInfo?) -> ()
type CombatantCallback = (target: Combatant) -> ()

local HealthService = {}

local combatants: { [Model]: Combatant } = {}
local damagedCallbacks: { DamagedCallback } = {}
local diedCallbacks: { DiedCallback } = {}
local spawnedCallbacks: { CombatantCallback } = {}
local removedCallbacks: { CombatantCallback } = {}

local function fire(label: string, list: { any }, ...: any)
	for _, callback in list do
		local ok, err = pcall(callback, ...)
		if not ok then
			warn(`HealthService: {label} callback failed: {err}`)
		end
	end
end

-- Pushes the server's numbers to the model (attributes) and, for characters, the Humanoid.
local function sync(combatant: Combatant)
	local model = combatant.model
	model:SetAttribute(CombatConfig.MaxHealthAttribute, combatant.maxHealth)
	model:SetAttribute(CombatConfig.HealthAttribute, combatant.health)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid.MaxHealth = combatant.maxHealth
		humanoid.Health = combatant.health
	end
end

local function die(combatant: Combatant, info: DamageInfo?)
	combatant.alive = false
	combatant.health = 0
	sync(combatant)
	fire("died", diedCallbacks, combatant, info)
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
function HealthService.register(model: Model, maxHealth: number, player: Player?): Combatant
	assert(not combatants[model], `HealthService: {model:GetFullName()} already registered`)
	assert(maxHealth > 0, "HealthService: maxHealth must be positive")
	local combatant: Combatant = {
		model = model,
		player = player,
		maxHealth = maxHealth,
		health = maxHealth,
		alive = true,
		invulnerable = false,
	}
	combatants[model] = combatant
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

-- The only way to deal damage. Returns the damage actually applied (0 if the target is dead or unknown).
function HealthService.applyDamage(model: Model, amount: number, info: DamageInfo): number
	local combatant = combatants[model]
	if not combatant or not combatant.alive or combatant.invulnerable or amount ~= amount or amount <= 0 then
		return 0
	end
	local applied = math.min(amount, combatant.health)
	combatant.health -= applied
	sync(combatant)
	fire("damaged", damagedCallbacks, combatant, applied, info)
	if combatant.health <= 0 then
		die(combatant, info)
	end
	return applied
end

-- Kills without damage (fell off the map, Humanoid died some other way). No-op if already dead.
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
	combatant.health = combatant.maxHealth
	sync(combatant)
	fire("spawned", spawnedCallbacks, combatant)
end

-- Sets health directly (debug / future heals). 0 kills. Clamped to [0, maxHealth].
function HealthService.setHealth(model: Model, health: number)
	local combatant = combatants[model]
	if not combatant or not combatant.alive or health ~= health then
		return
	end
	combatant.health = math.clamp(health, 0, combatant.maxHealth)
	sync(combatant)
	if combatant.health <= 0 then
		die(combatant, nil)
	end
end

function HealthService.setInvulnerable(model: Model, on: boolean)
	local combatant = combatants[model]
	if combatant then
		combatant.invulnerable = on
	end
end

function HealthService.onDamaged(callback: DamagedCallback)
	table.insert(damagedCallbacks, callback)
end

function HealthService.onDied(callback: DiedCallback)
	table.insert(diedCallbacks, callback)
end

function HealthService.onSpawned(callback: CombatantCallback)
	table.insert(spawnedCallbacks, callback)
end

function HealthService.onRemoved(callback: CombatantCallback)
	table.insert(removedCallbacks, callback)
end

return HealthService
