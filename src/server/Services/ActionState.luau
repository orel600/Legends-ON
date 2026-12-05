--!strict
-- Per-combatant action state, shared by every combat primitive (attacks, charge, guard, grab,
-- revive, movement). One record per combatant model:
--   state     : what it is doing (mirrored to the ActionState attribute)
--   busyUntil : server time before which no new action may start
--   token     : bumps on every new action or interrupt; timers scheduled under an old token do nothing
--   cooldowns : action id -> server time when ready (mirrored to Cooldown_<id> attributes)
-- Interrupts (stun, Downed, death, grabbed) cancel whatever runs; owners clean up in onInterrupt.
-- Stun and death override every other state. Only server time is used.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bench = require(ReplicatedStorage.Shared.Config.BenchmarkLookConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local CombatLog = require(script.Parent.CombatLog)
local HealthService = require(script.Parent.HealthService)

export type State =
	"Idle"
	| "Windup"
	| "Active"
	| "Recovery"
	| "Charging"
	| "Guarding"
	| "Grabbing"
	| "Grabbed"
	| "Reviving"
	| "Stunned"
	| "KnockedDown"
	| "Frozen"
	| "Downed"
	| "Dead"

type Record = {
	state: State,
	busyUntil: number,
	token: number,
	cooldowns: { [string]: number },
}

type InterruptCallback = (model: Model, cause: string, previous: string) -> ()

local ActionState = {}

local records: { [Model]: Record } = {}
local interruptCallbacks: { InterruptCallback } = {}
local KNOCKDOWN_IMMUNE_ATTRIBUTE = "KnockdownImmuneUntil" -- server time; players only

-- States that end on their own timer or stay until released; an interrupt replaces them.
local FOREVER = math.huge

function ActionState.now(): number
	return workspace:GetServerTimeNow()
end

local function getRecord(model: Model): Record
	local record = records[model]
	if not record then
		record = { state = "Idle", busyUntil = 0, token = 0, cooldowns = {} }
		records[model] = record
	end
	return record
end

function ActionState.get(model: Model): State
	local record = records[model]
	return if record then record.state else "Idle"
end

-- Sets the state now (no token change). cause is only for the log.
function ActionState.set(model: Model, state: State, cause: string?)
	local record = getRecord(model)
	if record.state ~= state then
		CombatLog.state(model, record.state, state, cause)
	end
	record.state = state
	model:SetAttribute(CombatConfig.ActionStateAttribute, state)
end

-- Starts something new: bumps the token (cancelling older timers) and returns it.
function ActionState.begin(model: Model, state: State, busySeconds: number, cause: string?): number
	local record = getRecord(model)
	record.token += 1
	record.busyUntil = if busySeconds == FOREVER then FOREVER else ActionState.now() + busySeconds
	ActionState.set(model, state, cause)
	return record.token
end

-- The current token (0 if the model has no record yet).
function ActionState.token(model: Model): number
	local record = records[model]
	return if record then record.token else 0
end

function ActionState.isCurrent(model: Model, token: number): boolean
	local record = records[model]
	return record ~= nil and record.token == token
end

-- Changes state after `delay` seconds, only if nothing else started meanwhile.
-- Going to "Idle" also clears busyUntil.
function ActionState.after(model: Model, token: number, delay: number, state: State)
	task.delay(delay, function()
		local record = records[model]
		if record and record.token == token then
			if state == "Idle" then
				record.busyUntil = 0
			end
			ActionState.set(model, state)
		end
	end)
end

-- Ends what runs under `token` and returns to Idle right away (e.g. guard released, revive stopped).
function ActionState.finish(model: Model, token: number, cause: string?)
	local record = records[model]
	if record and record.token == token then
		record.token += 1
		record.busyUntil = 0
		ActionState.set(model, "Idle", cause)
	end
end

-- Can a new action start right now? Returns a reason if not.
function ActionState.canAct(model: Model): (boolean, string?)
	local combatant = HealthService.get(model)
	if not combatant or not combatant.alive then
		return false, "not alive"
	end
	local record = getRecord(model)
	if record.state ~= "Idle" then
		return false, string.lower(record.state)
	end
	if ActionState.now() < record.busyUntil then
		return false, "busy"
	end
	return true, nil
end

function ActionState.cooldownReady(model: Model, actionId: string): boolean
	local record = getRecord(model)
	return ActionState.now() >= (record.cooldowns[actionId] or 0)
end

-- Clears every cooldown (e.g. at the start of a wave).
function ActionState.resetCooldowns(model: Model)
	local record = records[model]
	if not record then
		return
	end
	for actionId in record.cooldowns do
		model:SetAttribute(CombatConfig.CooldownAttributePrefix .. actionId, nil)
	end
	table.clear(record.cooldowns)
end

function ActionState.startCooldown(model: Model, actionId: string, seconds: number)
	if RunService:IsStudio() and workspace:GetAttribute(Bench.QANoCooldownAttribute) == true then
		seconds = 0 -- (Studio QA only: film a skill several times in a row; live servers ignore it)
	end
	local readyAt = ActionState.now() + seconds
	getRecord(model).cooldowns[actionId] = readyAt
	model:SetAttribute(CombatConfig.CooldownAttributePrefix .. actionId, readyAt)
end

-- Cancels whatever runs and moves to `state`. Owners of the cancelled thing clean up in onInterrupt.
function ActionState.interrupt(model: Model, cause: string, state: State, busySeconds: number): number
	local previous = ActionState.get(model)
	local token = ActionState.begin(model, state, busySeconds, cause)
	for _, callback in interruptCallbacks do
		local ok, err = pcall(function()
			callback(model, cause, previous)
		end)
		if not ok then
			warn(`ActionState: interrupt callback failed: {err}`)
		end
	end
	return token
end

-- Stun: interrupts anything except Downed/Dead. A longer running stun is kept.
-- busyUntil and the Stunned -> Idle switch always end together.
function ActionState.stun(model: Model, seconds: number)
	local combatant = HealthService.get(model)
	if not combatant or not combatant.alive or combatant.downed or seconds <= 0 then
		return
	end
	local record = getRecord(model)
	local t = ActionState.now()
	local stunEnd = t + seconds
	if record.state == "Stunned" then
		stunEnd = math.max(stunEnd, record.busyUntil)
	end
	local token = ActionState.interrupt(model, "stun", "Stunned", stunEnd - t)
	ActionState.after(model, token, stunEnd - t, "Idle")
end

-- Knockdown: like a stun, but its own state (a co-op opener and a different animation later).
-- A stun or knockdown already running for longer is kept.
-- Players: after being knocked down they are immune for KnockdownImmunitySeconds from the moment
-- they get up (tuning-v1.1: no chain-knockdowns from a pack of chargers), and a second knockdown
-- never extends one that is running.
function ActionState.knockdown(model: Model, seconds: number)
	local combatant = HealthService.get(model)
	if not combatant or not combatant.alive or combatant.downed or seconds <= 0 then
		return
	end
	local record = getRecord(model)
	local t = ActionState.now()
	if combatant.player then
		local immuneUntil = model:GetAttribute(KNOCKDOWN_IMMUNE_ATTRIBUTE)
		if type(immuneUntil) == "number" and t < immuneUntil then
			CombatLog.state(model, record.state, record.state, "knockdown ignored (immune)")
			return
		end
	end
	local knockEnd = t + seconds
	if record.state == "Stunned" or record.state == "KnockedDown" then
		knockEnd = math.max(knockEnd, record.busyUntil)
	end
	if combatant.player then
		model:SetAttribute(KNOCKDOWN_IMMUNE_ATTRIBUTE, knockEnd + CombatConfig.KnockdownImmunitySeconds)
	end
	local token = ActionState.interrupt(model, "knockdown", "KnockedDown", knockEnd - t)
	ActionState.after(model, token, knockEnd - t, "Idle")
end

-- Frozen (mage): cannot act for `seconds`; a direct hit shatters it early (CoopService).
function ActionState.freeze(model: Model, seconds: number): number?
	local combatant = HealthService.get(model)
	if not combatant or not combatant.alive or combatant.downed or seconds <= 0 then
		return nil
	end
	local token = ActionState.interrupt(model, "frozen", "Frozen", seconds)
	ActionState.after(model, token, seconds, "Idle")
	return token
end

function ActionState.onInterrupt(callback: InterruptCallback)
	table.insert(interruptCallbacks, callback)
end

ActionState.FOREVER = FOREVER

function ActionState.start()
	HealthService.onSpawned(function(combatant: HealthService.Combatant)
		local record = getRecord(combatant.model)
		record.token += 1
		record.busyUntil = 0
		ActionState.set(combatant.model, "Idle", "spawned")
	end)
	HealthService.onDied(function(combatant: HealthService.Combatant)
		ActionState.interrupt(combatant.model, "died", "Dead", FOREVER)
	end)
	HealthService.onDowned(function(combatant: HealthService.Combatant)
		ActionState.interrupt(combatant.model, "downed", "Downed", FOREVER)
	end)
	HealthService.onRemoved(function(combatant: HealthService.Combatant)
		records[combatant.model] = nil
	end)
end

return ActionState
