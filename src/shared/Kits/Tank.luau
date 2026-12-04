--!strict
-- Builds the TANK kit (actions, guard, loadout, bindings) from a set of choices (normally
-- TankKitConfig.Choices). No numbers here: they all come from TankKitConfig.

local Config = script.Parent.Parent.Config
local CombatConfig = require(Config.CombatConfig)
local TankKitConfig = require(Config.TankKitConfig)

type ActionDef = CombatConfig.ActionDef
type KitDef = CombatConfig.KitDef

-- The five picks (TankKitConfig.Options lists the allowed values).
export type Choices = {
	ChainLength: string,
	Combo: string,
	EarthBreaker: string,
	HookMode: string,
	Guard: string,
}

local Tank = {}

-- Builds the kit for one set of choices. Called at load and again when Studio debug changes a pick.
function Tank.build(Choices: Choices): KitDef
	local actions: { [string]: ActionDef } = {}

	-- Q2: basic combo, 2 heavy hits or 3 alternating hits. Pressing the basic button again within the
	-- window continues the chain; the last hit knocks down.
	local combo = if Choices.Combo == "TwoHeavy"
		then TankKitConfig.Combo.TwoHeavy
		else TankKitConfig.Combo.ThreeAlternating
	local steps = #combo.Damage
	for step = 1, steps do
		local width = combo.Width
		local isLast = step == steps
		actions[`TankCombo{step}`] = {
			DisplayName = `Rod Strike {step}`,
			Windup = combo.Windup[step],
			Active = combo.Active,
			Recovery = combo.Recovery[step],
			Cooldown = 0,
			Damage = combo.Damage[step],
			Range = combo.Range,
			MaxTargets = 5,
			Shape = {
				Kind = "Box",
				Width = if type(width) == "table" then width[step] else width,
				Height = combo.Height,
			},
			Guardable = true,
			LockOn = false,
			ComboNext = if isLast then nil else `TankCombo{step + 1}`,
			ComboWindow = if isLast then nil else TankKitConfig.Combo.WindowSeconds,
			Knockdown = if isLast then TankKitConfig.Combo.KnockdownSeconds else nil,
		}
	end

	-- Q1 + Q4: which hook. Short = close grab that lifts; Long = 12-stud hook that pulls the enemy in
	-- and lifts (4A) or pulls the tank to the enemy with no lift (4B).
	local Hook = TankKitConfig.Hook
	local long = Choices.ChainLength == "Long"
	local hookMode: "Lift" | "PullEnemy" | "PullSelf" = if not long
		then "Lift"
		elseif Choices.HookMode == "PullSelf" then "PullSelf"
		else "PullEnemy"
	local lifts = hookMode ~= "PullSelf"

	-- Q3: Earth Breaker in place or with a leap. In the 4B version (no lift) it opens the co-op window.
	local Breaker = TankKitConfig.EarthBreaker
	local leap = Choices.EarthBreaker == "Leap"
	actions.TankEarthBreaker = {
		DisplayName = "Earth Breaker",
		Windup = if leap then Breaker.LeapSeconds else Breaker.Windup,
		Active = Breaker.Active,
		Recovery = Breaker.Recovery,
		Cooldown = Breaker.Cooldown,
		Damage = Breaker.Damage,
		Range = 0,
		MaxTargets = 10,
		Shape = { Kind = "Sphere", Radius = Breaker.Radius },
		Guardable = true,
		LockOn = false,
		Charge = {
			MinSeconds = Breaker.ChargeSeconds,
			MaxSeconds = Breaker.ChargeSeconds,
			DamageCurve = { { Fraction = 0, Multiplier = 1 }, { Fraction = 1, Multiplier = 1 } },
		},
		Movement = if leap
			then {
				Kind = "Leap",
				Distance = Breaker.LeapDistance,
				Duration = Breaker.LeapSeconds,
				Height = Breaker.LeapHeight,
			}
			else nil,
		Knockdown = Breaker.KnockdownSeconds,
		OpensCoop = not lifts,
	}

	actions.TankHook = {
		DisplayName = "Chain Hook",
		Windup = Hook.Windup,
		Active = Hook.Active,
		Recovery = Hook.Recovery,
		Cooldown = Hook.Cooldown,
		Damage = 0,
		Range = if long then Hook.LongRange else Hook.ShortRange,
		MaxTargets = 1,
		Guardable = false,
		LockOn = true,
		Hook = {
			Mode = hookMode,
			PullSeconds = Hook.PullSeconds,
			SelfPullStopDistance = Hook.SelfPullStopDistance,
			Grab = if lifts
				then {
					HoldSeconds = Hook.HoldSeconds,
					HoldDistance = Hook.HoldDistance,
					BreakOnHolderDamage = Hook.BreakOnHolderDamage,
					ReleaseRecovery = Hook.Recovery,
					MaxCarryDistance = Hook.MaxCarryDistance,
					LiftHeight = Hook.LiftHeight,
					PullDelay = Hook.PullDelay,
					PullArc = Hook.PullArc,
					LiftSeconds = Hook.LiftSeconds,
				}
				else nil,
		},
		OpensCoop = lifts,
	}

	local Throw = TankKitConfig.Throw
	if lifts then
		actions.TankThrow = {
			DisplayName = "Throw",
			Windup = Throw.Windup,
			Active = Throw.Seconds,
			Recovery = Throw.Recovery,
			Cooldown = 0,
			Damage = 0,
			Range = Throw.Distance,
			MaxTargets = 0,
			Guardable = false,
			LockOn = false,
			Throw = {
				TargetDamage = Throw.TargetDamage,
				ImpactDamage = Throw.ImpactDamage,
				Distance = Throw.Distance,
				Height = Throw.Height,
				Seconds = Throw.Seconds,
				ImpactRadius = Throw.ImpactRadius,
			},
		}
	end

	-- Q5: guard shape.
	local GuardConfig = TankKitConfig.Guard
	local shape = if Choices.Guard == "Wall" then GuardConfig.Wall else GuardConfig.X
	local guard: CombatConfig.GuardDef = {
		DamageMultiplier = GuardConfig.DamageMultiplier,
		FrontArcDegrees = shape.ArcDegrees,
		RaiseSeconds = shape.RaiseSeconds,
		MoveSpeedMultiplier = shape.MoveSpeedMultiplier,
		ParryWindowSeconds = GuardConfig.ParryWindowSeconds,
		ParryStunSeconds = GuardConfig.ParryStunSeconds,
		ParryKnockbackStuds = GuardConfig.ParryKnockbackStuds,
		ParryKnockbackSeconds = GuardConfig.ParryKnockbackSeconds,
		MaxRewindSeconds = CombatConfig.Guard.MaxRewindSeconds,
		ReGuardCooldownSeconds = CombatConfig.Guard.ReGuardCooldownSeconds,
	}

	local loadout = {}
	for id in actions do
		table.insert(loadout, id)
	end
	table.sort(loadout)

	local kit: KitDef = {
		Name = "Tank",
		MaxHealth = TankKitConfig.MaxHealth,
		WalkSpeedMultiplier = TankKitConfig.WalkSpeedMultiplier,
		Guard = guard,
		Actions = actions,
		Loadout = loadout,
		Bindings = {
			Basic = "TankCombo1",
			Charge = "TankEarthBreaker",
			Special = "TankHook",
			Throw = if lifts then "TankThrow" else nil,
		},
	}
	return kit
end

return Tank
