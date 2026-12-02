--!strict
-- Builds each creature type's attack action (an ordinary combat ActionDef) from WaveConfig, so
-- creatures attack through the same server pipeline as players (AttackService.tryStartAction).
-- No numbers here; they come from WaveConfig (or the few marked constants below).

local Config = script.Parent.Config
local CombatConfig = require(Config.CombatConfig)
local WaveConfig = require(Config.WaveConfig)

type ActionDef = CombatConfig.ActionDef

local MELEE_HEIGHT = 5 -- hit box height for every creature melee (greybox)
-- Recovery after EVERY creature attack (melee, shots, dives, grab release): the punish window.
-- tuning-v1.1: ceiling 0.55 - AttackInterval must stay >= windup + 0.1 + this (W1 / W5 halves are tightest).
local CREATURE_RECOVERY = 0.4
local CHARGE_KNOCKDOWN = 1 -- tuning-v1.1 (players then get CombatConfig.KnockdownImmunitySeconds)
local GRAB_BREAK_DAMAGE = 15 -- tuning-v1.1: a hit this big on the grabber frees its victim

local Creatures = {}

-- The action id a creature type attacks with.
function Creatures.attackId(typeId: string): string
	return `{typeId}_Attack`
end

local actions: { [string]: ActionDef } = {}

for typeId, def in WaveConfig.CreatureTypes do
	local base: ActionDef = {
		DisplayName = `{typeId} attack`,
		Windup = def.AttackWindup,
		Active = 0.1,
		Recovery = CREATURE_RECOVERY,
		Cooldown = def.AttackInterval,
		Damage = def.Damage,
		Range = def.AttackRange,
		MaxTargets = 1,
		Shape = { Kind = "Box", Width = math.max(def.BodySize.X, 3), Height = MELEE_HEIGHT },
		Guardable = true,
		LockOn = false,
	}
	if def.Role == "Spitter" then
		base.Shape = { Kind = "Ray" }
		base.LockOn = true
	elseif def.Role == "Charger" then
		-- Telegraph (stand still), then run ChargeDistance in a straight line; the hit lands at the end.
		local speed = 16 * (def.ChargeSpeedScale or 1)
		local distance = def.ChargeDistance or 0
		local runSeconds = distance / speed
		local telegraph = def.ChargeTelegraphSeconds or 0
		base.Windup = telegraph + runSeconds
		base.Movement =
			{ Kind = "Dash", Distance = distance, Duration = runSeconds, Height = 0, StartDelay = telegraph }
		base.Knockdown = CHARGE_KNOCKDOWN
		base.MaxTargets = 3
	elseif def.Role == "Flyer" then
		-- The dive itself is flown by the creature brain during the windup; the hit is around it.
		base.Shape = { Kind = "Sphere", Radius = def.AttackRange }
		base.Range = 0
		base.Cooldown = def.DiveCooldown or def.AttackInterval
	elseif def.Role == "Grabber" then
		base.Damage = 0 -- damage comes per second while holding
		base.Grab = {
			HoldSeconds = def.HoldSeconds or 0,
			HoldDistance = 3,
			BreakOnHolderDamage = GRAB_BREAK_DAMAGE,
			ReleaseRecovery = CREATURE_RECOVERY,
			MaxCarryDistance = 2,
			LiftHeight = 0,
		}
	elseif def.Role == "Boss" or def.Role == "Elite" then
		base.MaxTargets = 3
	end
	local origin = def.AttackOrigin
	if origin then
		-- Rule 2: measured from the attacking part (head, arms, mouth, horns). Roblox forward is -Z.
		base.OriginOffset = Vector3.new(origin.X, origin.Y, -origin.Z)
	end
	actions[Creatures.attackId(typeId)] = base
end

-- Second attack for creatures with a Leap (W9): a telegraphed leap-in with a wide landing impact.
function Creatures.leapId(typeId: string): string
	return `{typeId}_Leap`
end

for typeId, def in WaveConfig.CreatureTypes do
	local leap = def.Leap
	if leap then
		actions[Creatures.leapId(typeId)] = {
			DisplayName = `{typeId} leap`,
			Windup = leap.TellSeconds + leap.FlightSeconds, -- tell, then flight; the hit lands on arrival
			TellSeconds = leap.TellSeconds,
			Active = 0.1,
			Recovery = CREATURE_RECOVERY,
			Cooldown = leap.Cooldown,
			Damage = leap.Damage,
			Range = leap.MaxRange,
			MaxTargets = 10,
			Shape = { Kind = "AreaBox", Size = leap.ImpactSize },
			Guardable = true,
			LockOn = true, -- the target must exist, be in range and be visible
			Movement = {
				Kind = "Leap",
				Distance = leap.MaxDistance,
				Duration = leap.FlightSeconds,
				Height = leap.Height,
				StartDelay = leap.TellSeconds,
				ToTarget = true,
			},
			Knockdown = leap.KnockdownSeconds,
		}
	end
end

-- Second attack for non-Charger types with a Charge table (W10 phase 3): Charger-style, own cooldown.
function Creatures.chargeId(typeId: string): string
	return `{typeId}_Charge`
end

-- A ranged poke (W10): the spitter's lock-on ray as a second attack, on its own cooldown.
function Creatures.rangedId(typeId: string): string
	return `{typeId}_Ranged`
end

for typeId, def in WaveConfig.CreatureTypes do
	local ranged = def.Ranged
	if ranged then
		local base = actions[Creatures.attackId(typeId)]
		actions[Creatures.rangedId(typeId)] = {
			DisplayName = `{typeId} ranged`,
			-- Windup IS the tell: nothing moves, the tell is lit, then the ray lands.
			Windup = ranged.TellSeconds,
			TellSeconds = ranged.TellSeconds,
			Active = 0.1,
			Recovery = CREATURE_RECOVERY,
			Cooldown = ranged.Cooldown,
			Damage = ranged.Damage,
			Range = ranged.MaxRange,
			MaxTargets = 1,
			Shape = { Kind = "Ray" }, -- the spitter's shape: it hits where the target is now
			Guardable = true,
			LockOn = true, -- re-checked on release: the target must still be in range and visible
			OriginOffset = base.OriginOffset,
		}
	end
end

-- The swing a phase with its own AttackInterval uses (same attack, another cooldown). `index` is the
-- position in def.Phases; the id carries the GAME phase number (Phases[1] = phase 2, as in the logs).
function Creatures.phaseAttackId(typeId: string, index: number): string
	return `{typeId}_Attack_Phase{index + 1}`
end

for typeId, def in WaveConfig.CreatureTypes do
	local charge = def.Charge
	if charge then
		local speed = 16 * def.MoveSpeedScale * charge.SpeedScale
		local runSeconds = charge.Distance / speed
		local base = actions[Creatures.attackId(typeId)]
		actions[Creatures.chargeId(typeId)] = {
			DisplayName = `{typeId} charge`,
			Windup = charge.TelegraphSeconds + runSeconds,
			Active = 0.1,
			Recovery = CREATURE_RECOVERY,
			Cooldown = charge.Cooldown,
			Damage = charge.Damage,
			Range = def.AttackRange,
			MaxTargets = 3,
			Shape = { Kind = "Box", Width = math.max(def.BodySize.X, 3), Height = MELEE_HEIGHT },
			Guardable = true,
			LockOn = false,
			OriginOffset = base.OriginOffset,
			Movement = {
				Kind = "Dash",
				Distance = charge.Distance,
				Duration = runSeconds,
				Height = 0,
				StartDelay = charge.TelegraphSeconds,
			},
			Knockdown = CHARGE_KNOCKDOWN,
		}
	end
	local phases = def.Phases
	if phases then
		for i, phase in phases do
			if phase.AttackInterval then
				local copy = table.clone(actions[Creatures.attackId(typeId)])
				copy.Cooldown = phase.AttackInterval
				actions[Creatures.phaseAttackId(typeId, i)] = copy
			end
		end
	end
end

-- Stage 3 Enrage: the same swing, harder (DamageScale) and with its own cooldown (AttackInterval).
function Creatures.enrageAttackId(typeId: string): string
	return `{typeId}_Attack_Enraged`
end

for typeId, def in WaveConfig.CreatureTypes do
	local enrage = def.Enrage
	if enrage then
		local copy = table.clone(actions[Creatures.attackId(typeId)])
		copy.Cooldown = enrage.AttackInterval
		copy.Damage = math.round(copy.Damage * enrage.DamageScale)
		actions[Creatures.enrageAttackId(typeId)] = copy
	end
end

Creatures.Actions = actions

return Creatures
