--!strict
-- Builds each creature type's attack action (an ordinary combat ActionDef) from WaveConfig, so
-- creatures attack through the same server pipeline as players (AttackService.tryStartAction).
-- No numbers here; they come from WaveConfig (or the few marked constants below).

local Config = script.Parent.Config
local CombatConfig = require(Config.CombatConfig)
local WaveConfig = require(Config.WaveConfig)

type ActionDef = CombatConfig.ActionDef

local MELEE_HEIGHT = 5 -- hit box height for every creature melee (greybox)
local MELEE_RECOVERY = 0.4 -- BOB PLACEHOLDER: recovery after any creature attack
local CHARGE_KNOCKDOWN = 1 -- BOB PLACEHOLDER: the charger's hit knocks down this long
local GRAB_BREAK_DAMAGE = 15 -- BOB PLACEHOLDER: a hit this big on the grabber frees its victim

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
		Recovery = MELEE_RECOVERY,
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
			ReleaseRecovery = MELEE_RECOVERY,
			MaxCarryDistance = 2,
			LiftHeight = 0,
		}
	elseif def.Role == "Boss" or def.Role == "Elite" then
		base.MaxTargets = 3
	end
	actions[Creatures.attackId(typeId)] = base
end

Creatures.Actions = actions

return Creatures
