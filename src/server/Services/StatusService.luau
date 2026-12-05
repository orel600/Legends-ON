--!strict
-- Timed statuses on combatants (Staggered, GuardBroken, ... ; Frozen/Marked later), on server time.
-- Stored as the model attribute "<Status>Until" (server time it ends), so clients and QA can see it.
-- A model with the attribute "CannotBe<Status>" = true never gets that status.

local ActionState = require(script.Parent.ActionState)
local CombatLog = require(script.Parent.CombatLog)

local StatusService = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

function StatusService.has(model: Model, status: string): boolean
	local untilTime = model:GetAttribute(`{status}Until`)
	return type(untilTime) == "number" and untilTime > now()
end

-- Gives `status` for `seconds` (refreshing a shorter one). Returns false if the model is immune.
function StatusService.apply(model: Model, status: string, seconds: number): boolean
	if model:GetAttribute(`CannotBe{status}`) == true then
		return false
	end
	local untilTime = now() + seconds
	local existing = model:GetAttribute(`{status}Until`)
	if type(existing) == "number" and existing > untilTime then
		untilTime = existing
	end
	model:SetAttribute(`{status}Until`, untilTime)
	CombatLog.state(model, "-", status, `{seconds}s`)
	return true
end

function StatusService.clear(model: Model, status: string)
	model:SetAttribute(`{status}Until`, nil)
end

-- The convert tail after a Staggered (DANA tuning-v1-2-mage): not a state, only a timer the mage's
-- cold reads. Set from the hit, `convertSeconds` long (only if Staggered itself was applied).
StatusService.CONVERT = "StaggerConvert"

function StatusService.stagger(model: Model, seconds: number, convertSeconds: number?): boolean
	if not StatusService.apply(model, "Staggered", seconds) then
		return false -- immune (CannotBeStaggered)
	end
	-- a stagger breaks a charge (MAX / QUINN fb0d573, AS2): no release, no hit, no cooldown (the
	-- charge's cooldown starts only when it fires); stun and knockdown already interrupt it
	if ActionState.get(model) == "Charging" then
		ActionState.interrupt(model, "staggered (charge broken)", "Idle", 0)
	end
	if convertSeconds and convertSeconds > 0 then
		StatusService.apply(model, StatusService.CONVERT, convertSeconds)
	end
	return true
end

-- Can the mage's cold still turn this model into Frozen? (Staggered, or inside its convert tail.)
function StatusService.convertible(model: Model): boolean
	return model:GetAttribute("CannotBeStaggered") ~= true
		and (StatusService.has(model, "Staggered") or StatusService.has(model, StatusService.CONVERT))
end

-- A StatusOnHit from an action (melee, lunge, projectile); Staggered gets its convert tail.
function StatusService.applyOnHit(
	model: Model,
	status: { Status: string, Seconds: number, ConvertSeconds: number? }
): boolean
	if status.Status == "Staggered" then
		return StatusService.stagger(model, status.Seconds, status.ConvertSeconds)
	end
	return StatusService.apply(model, status.Status, status.Seconds)
end

-- Like apply, but does nothing while the status is already running (no stacking, no extending).
function StatusService.applyOnce(model: Model, status: string, seconds: number): boolean
	if StatusService.has(model, status) then
		return false
	end
	return StatusService.apply(model, status, seconds)
end

return StatusService
