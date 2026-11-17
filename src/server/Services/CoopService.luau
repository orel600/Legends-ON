--!strict
-- Co-op combo, generic: when one player's OpensCoop action lifts or knocks down a target, a
-- DIFFERENT player's charged action on that target within Coop.WindowSeconds deals
-- x Coop.DamageMultiplier. One bonus per window. Server time only; the starter can never close it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local MageKitConfig = require(ReplicatedStorage.Shared.Config.MageKitConfig)
local AssassinKitConfig = require(ReplicatedStorage.Shared.Config.AssassinKitConfig)
local ActionState = require(script.Parent.ActionState)
local CombatLog = require(script.Parent.CombatLog)
local HealthService = require(script.Parent.HealthService)
local StatusService = require(script.Parent.StatusService)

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

-- Shatter (mage-kit-v1 §3 + "effect vs bonus"): a DIRECT hit on a Frozen target consumes it.
-- The EFFECT works for anyone, including whoever froze it: Frozen ends and (ArmorAnswer =
-- WallStaggerAndShatter) the target's armor breaks. The BONUS (+ShatterBonusDamage) only applies
-- when the finisher is a different player. Walls, ticks and burns are never direct: they never shatter.
local shatterCallbacks: { (target: Model) -> () } = {}

function CoopService.onShatter(callback: (target: Model) -> ())
	table.insert(shatterCallbacks, callback)
end

local function shatter(target: HealthService.Combatant, amount: number, info: HealthService.DamageInfo): number
	if not info.direct or not StatusService.has(target.model, "Frozen") then
		return amount
	end
	StatusService.clear(target.model, "Frozen")
	ActionState.begin(target.model, "Idle", 0, "shattered")
	local frozenBy = target.model:GetAttribute("FrozenBy")
	target.model:SetAttribute("FrozenBy", nil)
	if Kits.choicesFor("Mage").ArmorAnswer == "WallStaggerAndShatter" then
		for _, callback in shatterCallbacks do
			local ok, err = pcall(function()
				callback(target.model)
			end)
			if not ok then
				warn(`CoopService: shatter callback failed: {err}`)
			end
		end
	end
	local finisher = info.attackerPlayer
	local bonus = if finisher and frozenBy ~= finisher.UserId then MageKitConfig.Frozen.ShatterBonusDamage else 0
	CombatLog.line(
		info.attacker,
		target.model,
		info.actionId or "-",
		amount + bonus,
		if bonus > 0 then `shatter +{bonus} (coop)` else "shatter (no bonus: same player)"
	)
	return amount + bonus
end

-- WeakPoint (assassin-kit-v1): ONE definition. A consumable state (4 s): while it lives the target
-- cannot guard (CreatureService); ANOTHER player's charged, direct hit consumes it for x1.5 and it
-- ends. The assassin who applied it never consumes it; walls/burns (not direct) never do.
local function weakPoint(target: HealthService.Combatant, amount: number, info: HealthService.DamageInfo): number
	if not info.direct or not info.charged or not StatusService.has(target.model, "WeakPoint") then
		return amount
	end
	local finisher = info.attackerPlayer
	local appliedBy = target.model:GetAttribute("WeakPointBy")
	if not finisher or appliedBy == finisher.UserId then
		return amount
	end
	StatusService.clear(target.model, "WeakPoint")
	target.model:SetAttribute("WeakPointBy", nil)
	local multiplier = AssassinKitConfig.Backstab.WeakPointMultiplier
	CombatLog.line(info.attacker, target.model, info.actionId or "-", amount, `weak point x{multiplier} (coop)`)
	return math.round(amount * multiplier)
end

function CoopService.start()
	HealthService.addDamageModifier("shatter", shatter)
	HealthService.addDamageModifier("weak point", weakPoint)
	HealthService.addDamageModifier("coop", modifyDamage)
	HealthService.onRemoved(function(combatant: HealthService.Combatant)
		marks[combatant.model] = nil
	end)
end

return CoopService
