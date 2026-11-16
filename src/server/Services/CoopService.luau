--!strict
-- Co-op combo, generic: when one player's OpensCoop action lifts or knocks down a target, a
-- DIFFERENT player's charged action on that target within Coop.WindowSeconds deals
-- x Coop.DamageMultiplier. One bonus per window. Server time only; the starter can never close it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ActionState = require(script.Parent.ActionState)
local CombatLog = require(script.Parent.CombatLog)
local HealthService = require(script.Parent.HealthService)

local Settings = CombatConfig.Coop

type Mark = { starter: Player, expires: number, kind: string }

local CoopService = {}

local marks: { [Model]: Mark } = {}

-- Opens a co-op window on `target` (kind is "Lifted" or "KnockedDown", for the log).
function CoopService.open(target: Model, starter: Player, kind: string)
	marks[target] = { starter = starter, expires = ActionState.now() + Settings.WindowSeconds, kind = kind }
	target:SetAttribute("CoopOpenUntil", marks[target].expires)
	CombatLog.line(starter.Character, target, "coop", 0, `window open ({kind}, {Settings.WindowSeconds}s)`)
end

local function close(target: Model)
	marks[target] = nil
	target:SetAttribute("CoopOpenUntil", nil)
end

local function modifyDamage(target: HealthService.Combatant, amount: number, info: HealthService.DamageInfo): number
	local mark = marks[target.model]
	if not mark then
		return amount
	end
	if ActionState.now() > mark.expires then
		close(target.model)
		return amount
	end
	local finisher = info.attackerPlayer
	if not info.charged or not finisher or finisher == mark.starter then
		return amount
	end
	close(target.model)
	info.coop = true
	CombatLog.line(
		info.attacker,
		target.model,
		info.actionId or "-",
		amount,
		`coop x{Settings.DamageMultiplier} ({mark.kind})`
	)
	return math.round(amount * Settings.DamageMultiplier)
end

function CoopService.start()
	HealthService.addDamageModifier("coop", modifyDamage)
	HealthService.onRemoved(function(combatant: HealthService.Combatant)
		marks[combatant.model] = nil
	end)
end

return CoopService
