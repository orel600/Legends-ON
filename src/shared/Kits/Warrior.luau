--!strict
-- Builds the SWORD FIGHTER kit (actions, guard, loadout, bindings) from a set of choices (normally
-- WarriorKitConfig.Choices). No numbers here: they all come from WarriorKitConfig.

local Config = script.Parent.Parent.Config
local CombatConfig = require(Config.CombatConfig)
local WarriorKitConfig = require(Config.WarriorKitConfig)

type ActionDef = CombatConfig.ActionDef
type KitDef = CombatConfig.KitDef

export type Choices = {
	Combo: string,
	Charge: string,
	Special: string,
	Guard: string,
}

local Warrior = {}

function Warrior.build(Choices: Choices): KitDef
	local actions: { [string]: ActionDef } = {}
	local stagger = {
		Status = "Staggered",
		Seconds = WarriorKitConfig.StaggerSeconds,
		ConvertSeconds = WarriorKitConfig.StaggerConvertSeconds,
	}

	-- Q1: 3 or 4 hits; the last hit leaves the target Staggered (the co-op opener state).
	local ComboConfig = WarriorKitConfig.Combo
	local four = Choices.Combo == "Four"
	local combo = if four then ComboConfig.Four else ComboConfig.Three
	local steps = #combo.Damage
	for step = 1, steps do
		local isLast = step == steps
		local action: ActionDef = {
			DisplayName = `Blade Cut {step}`,
			Windup = combo.Windup[step],
			Active = ComboConfig.Active,
			Recovery = combo.Recovery[step],
			Cooldown = 0,
			Damage = combo.Damage[step],
			Range = ComboConfig.Range,
			MaxTargets = 5,
			Shape = { Kind = "Box", Width = combo.Width[step], Height = ComboConfig.Height },
			Guardable = true,
			LockOn = false,
			ComboNext = if isLast then nil else `WarriorCombo{step + 1}`,
			ComboWindow = if isLast then nil else ComboConfig.WindowSeconds,
			StatusOnHit = if isLast then stagger else nil,
		}
		if four and isLast then
			-- The 4th hit is a stab with a step forward (server-applied movement).
			action.Movement = {
				Kind = "Dash",
				Distance = ComboConfig.Four.StabStepStuds,
				Duration = combo.Windup[step],
				Height = 0,
			}
		end
		actions[`WarriorCombo{step}`] = action
	end

	-- Q2: charged spin (everyone around) or overhead (one target, breaks armor and guard).
	-- Both are charged actions, so both break W6 armor (the armor rule is "any charged hit").
	if Choices.Charge == "Overhead" then
		local Overhead = WarriorKitConfig.Overhead
		actions.WarriorCharge = {
			DisplayName = "Overhead Break",
			Windup = Overhead.Windup,
			Active = 0.1,
			Recovery = Overhead.Recovery,
			Cooldown = Overhead.Cooldown,
			Damage = Overhead.Damage,
			Range = Overhead.Range,
			MaxTargets = 1,
			Shape = { Kind = "Box", Width = Overhead.Width, Height = 5 },
			Guardable = true,
			LockOn = false,
			Charge = {
				MinSeconds = Overhead.ChargeSeconds,
				MaxSeconds = Overhead.ChargeSeconds,
				DamageCurve = { { Fraction = 0, Multiplier = 1 }, { Fraction = 1, Multiplier = 1 } },
			},
			BreaksGuardSeconds = Overhead.GuardBreakSeconds,
		}
	else
		local Spin = WarriorKitConfig.Spin
		actions.WarriorCharge = {
			DisplayName = "Whirlwind",
			Windup = Spin.Windup,
			Active = 0.1,
			Recovery = Spin.Recovery,
			Cooldown = Spin.Cooldown,
			Damage = Spin.Damage,
			Range = 0,
			MaxTargets = 10,
			Shape = { Kind = "Sphere", Radius = Spin.Radius },
			Guardable = true,
			LockOn = false,
			Charge = {
				MinSeconds = Spin.ChargeSeconds,
				MaxSeconds = Spin.ChargeSeconds,
				DamageCurve = { { Fraction = 0, Multiplier = 1 }, { Fraction = 1, Multiplier = 1 } },
			},
			StatusOnHit = stagger, -- immune creatures (CannotBeStaggered) just take the damage
		}
	end

	-- Q3: lunge through one enemy, or a launcher that lifts one enemy (co-op "Lifted").
	if Choices.Special == "Launcher" then
		local Launcher = WarriorKitConfig.Launcher
		actions.WarriorSpecial = {
			DisplayName = "Rising Cut",
			Windup = Launcher.Windup,
			Active = 0.1,
			Recovery = Launcher.Recovery,
			Cooldown = Launcher.Cooldown,
			Damage = Launcher.Damage,
			Range = Launcher.Range,
			MaxTargets = 1,
			Shape = { Kind = "Box", Width = Launcher.Width, Height = 5 },
			Guardable = true,
			LockOn = false,
			Launch = { Seconds = Launcher.LiftSeconds, Height = Launcher.LiftHeight },
			OpensCoop = true,
		}
	else
		local Lunge = WarriorKitConfig.Lunge
		actions.WarriorSpecial = {
			DisplayName = "Piercing Lunge",
			Windup = Lunge.Seconds,
			Active = 0.1,
			Recovery = Lunge.Recovery,
			Cooldown = Lunge.Cooldown,
			Damage = Lunge.Damage,
			Range = Lunge.Distance,
			MaxTargets = 1,
			Guardable = true,
			LockOn = false,
			Lunge = { Distance = Lunge.Distance, Seconds = Lunge.Seconds, PathWidth = Lunge.PathWidth },
			StatusOnHit = stagger,
		}
	end

	-- Q4: partial guard (you can still move) or heavy guard (blocks more, barely moves).
	local GuardConfig = WarriorKitConfig.Guard
	local style = if Choices.Guard == "Heavy" then GuardConfig.Heavy else GuardConfig.Partial
	local guard: CombatConfig.GuardDef = {
		DamageMultiplier = style.DamageMultiplier,
		FrontArcDegrees = GuardConfig.ArcDegrees,
		RaiseSeconds = GuardConfig.RaiseSeconds,
		MoveSpeedMultiplier = style.MoveSpeedMultiplier,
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
		Name = "Warrior",
		MaxHealth = WarriorKitConfig.MaxHealth,
		WalkSpeedMultiplier = WarriorKitConfig.WalkSpeedMultiplier,
		Guard = guard,
		Actions = actions,
		Loadout = loadout,
		Bindings = {
			Basic = "WarriorCombo1",
			Charge = "WarriorCharge",
			Special = "WarriorSpecial",
			Throw = nil,
		},
	}
	return kit
end

return Warrior
