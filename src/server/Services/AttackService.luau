--!strict
-- Attack request pipeline + per-combatant action state.
-- The client only says "use action X, aiming this way" (a unit vector). The server checks
-- rate (Remotes), arguments (Validate), loadout, alive, busy and cooldown; after the windup it
-- finds hits itself from the SERVER character (HitQuery), checks range + line of sight, and
-- applies damage through HealthService. Server time only; client timestamps are never used.
--
-- ActionState and cooldowns are mirrored to model attributes for clients and QA.
-- A stun (or death) interrupts the current action: its pending hit is cancelled.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local CombatLog = require(script.Parent.CombatLog)
local HealthService = require(script.Parent.HealthService)
local HitQuery = require(script.Parent.HitQuery)
local Remotes = require(script.Parent.Remotes)
local Validate = require(script.Parent.Validate)

type Combatant = HealthService.Combatant

export type ActionState = "Idle" | "Windup" | "Active" | "Recovery" | "Stunned" | "Dead"

type StateRecord = {
	state: ActionState,
	busyUntil: number, -- server time
	cooldowns: { [string]: number }, -- action id -> server time when ready
	token: number, -- bumps on every new action or interrupt; stale timers check it
}

local AttackService = {}

local records: { [Model]: StateRecord } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function getRecord(model: Model): StateRecord
	local record = records[model]
	if not record then
		record = { state = "Idle", busyUntil = 0, cooldowns = {}, token = 0 }
		records[model] = record
	end
	return record
end

local function setState(model: Model, record: StateRecord, state: ActionState)
	record.state = state
	model:SetAttribute(CombatConfig.ActionStateAttribute, state)
end

-- Moves to `state` after `delay` seconds, unless something else happened meanwhile.
local function stateAfter(model: Model, record: StateRecord, token: number, delay: number, state: ActionState)
	task.delay(delay, function()
		if record.token == token and records[model] == record then
			setState(model, record, state)
		end
	end)
end

local function getRoot(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

local function canDamage(attacker: Combatant, target: Combatant): boolean
	if attacker.player and target.player and not CombatConfig.FriendlyFire then
		return false
	end
	return true
end

-- Runs when the action's Active window starts.
local function resolveHits(attackerModel: Model, record: StateRecord, token: number, actionId: string, aim: Vector3)
	if record.token ~= token then
		CombatLog.line(attackerModel, nil, actionId, 0, "rejected:interrupted")
		return
	end
	local attacker = HealthService.get(attackerModel)
	local root = getRoot(attackerModel)
	if not attacker or not attacker.alive or not root then
		return
	end
	local action = CombatConfig.Actions[actionId]
	local targets = HitQuery.query(attackerModel, root, action, aim)
	if #targets == 0 then
		CombatLog.line(attackerModel, nil, actionId, 0, "rejected:no target in shape")
	end
	for _, target in targets do
		local reason: string? = nil
		if not canDamage(attacker, target) then
			reason = "friendly fire off"
		elseif not HitQuery.inRange(root, target, action) then
			reason = "out of range"
		elseif not HitQuery.hasLineOfSight(root, target) then
			reason = "no line of sight"
		elseif target.invulnerable then
			reason = "target invulnerable"
		end
		if reason then
			CombatLog.line(attackerModel, target.model, actionId, 0, `rejected:{reason}`)
		else
			local applied = HealthService.applyDamage(target.model, action.Damage, {
				attacker = attackerModel,
				attackerPlayer = attacker.player,
				actionId = actionId,
			})
			CombatLog.line(attackerModel, target.model, actionId, applied, "hit")
		end
	end
end

-- Starts an action for any combatant (players now, NPC AI later). Returns a rejection reason or nil.
function AttackService.tryStartAction(model: Model, actionId: string, aim: Vector3): string?
	local action = CombatConfig.Actions[actionId]
	local combatant = HealthService.get(model)
	if not action then
		return "unknown action"
	end
	if not combatant or not combatant.alive or not getRoot(model) then
		return "not alive"
	end
	local record = getRecord(model)
	local t = now()
	if t < record.busyUntil then
		return if record.state == "Stunned" then "stunned" else "busy"
	end
	if t < (record.cooldowns[actionId] or 0) then
		return "on cooldown"
	end

	record.token += 1
	local token = record.token
	local activeAt = action.Windup
	local recoveryAt = activeAt + action.Active
	local idleAt = recoveryAt + action.Recovery
	record.busyUntil = t + idleAt
	record.cooldowns[actionId] = t + action.Cooldown
	model:SetAttribute(CombatConfig.CooldownAttributePrefix .. actionId, t + action.Cooldown)

	setState(model, record, "Windup")
	stateAfter(model, record, token, activeAt, "Active")
	stateAfter(model, record, token, recoveryAt, "Recovery")
	stateAfter(model, record, token, idleAt, "Idle")

	Remotes.fireAll("CombatEvent", "AttackStarted", { attacker = model, actionId = actionId, aim = aim })
	task.delay(activeAt, resolveHits, model, record, token, actionId, aim)
	return nil
end

-- Interrupts whatever the combatant is doing and blocks actions for `seconds`.
function AttackService.stun(model: Model, seconds: number)
	local combatant = HealthService.get(model)
	if not combatant or not combatant.alive or seconds <= 0 then
		return
	end
	local record = getRecord(model)
	local t = now()
	-- The stun cancels the current action, so its remaining time no longer counts.
	-- Only a longer stun already running is kept. State and busyUntil always end together.
	local stunEnd = t + seconds
	if record.state == "Stunned" then
		stunEnd = math.max(stunEnd, record.busyUntil)
	end
	record.token += 1
	record.busyUntil = stunEnd
	setState(model, record, "Stunned")
	stateAfter(model, record, record.token, stunEnd - t, "Idle")
end

function AttackService.getState(model: Model): ActionState?
	local record = records[model]
	return if record then record.state else nil
end

local function validateRequest(actionId: any, aim: any, ...: any): boolean
	return select("#", ...) == 0
		and Validate.isOneOf(actionId, CombatConfig.Actions)
		and Validate.isVector3(aim, 1 + CombatConfig.AimUnitTolerance)
		and math.abs((aim :: Vector3).Magnitude - 1) <= CombatConfig.AimUnitTolerance
end

local function onAttackRequest(player: Player, actionId: string, aim: Vector3)
	local character = player.Character
	if not table.find(CombatConfig.StarterLoadout, actionId) then
		CombatLog.line(character, nil, actionId, 0, "rejected:not in loadout")
		return
	end
	if not character then
		return
	end
	local reason = AttackService.tryStartAction(character, actionId, aim.Unit)
	if reason then
		CombatLog.line(character, nil, actionId, 0, `rejected:{reason}`)
	end
end

-- Call after Remotes.init(), before Remotes.publish().
function AttackService.start()
	HealthService.onSpawned(function(combatant: Combatant)
		local record = getRecord(combatant.model)
		record.token += 1
		record.busyUntil = 0
		setState(combatant.model, record, "Idle")
	end)
	HealthService.onDied(function(combatant: Combatant)
		local record = getRecord(combatant.model)
		record.token += 1 -- cancels a pending hit
		record.busyUntil = math.huge
		setState(combatant.model, record, "Dead")
	end)
	HealthService.onRemoved(function(combatant: Combatant)
		records[combatant.model] = nil
	end)
	Remotes.onEvent("AttackRequest", validateRequest, function(player: Player, actionId: any, aim: any)
		onAttackRequest(player, actionId :: string, aim :: Vector3)
	end)
end

return AttackService
