--!strict
-- Builds the ASSASSIN kit from a set of choices (normally AssassinKitConfig.Choices).
-- No numbers here: they all come from AssassinKitConfig.

local Config = script.Parent.Parent.Config
local AssassinKitConfig = require(Config.AssassinKitConfig)
local CombatConfig = require(Config.CombatConfig)

type ActionDef = CombatConfig.ActionDef
type KitDef = CombatConfig.KitDef

export type Choices = {
	Combo: string,
	Smoke: string,
	Escape: string,
	Fragility: string,
}

local Assassin = {}

function Assassin.build(Choices: Choices): KitDef
	local actions: { [string]: ActionDef } = {}
	local ComboConfig = AssassinKitConfig.Combo

	-- Q1: four stabs, or the 4th latches on and lands you behind the target.
	local latch = Choices.Combo == "LatchFourth"
	local damage = if latch then ComboConfig.LatchFourth.Damage else ComboConfig.FourStabs.Damage
	for step = 1, #damage do
		local isLast = step == #damage
		actions[`AssassinStab{step}`] = {
			DisplayName = `Stab {step}`,
			Windup = ComboConfig.Windup,
			Active = 0.1,
			Recovery = ComboConfig.Recovery,
			Cooldown = 0,
			Damage = damage[step],
			Range = ComboConfig.Range,
			MaxTargets = 1,
			Shape = { Kind = "Box", Width = ComboConfig.Width, Height = ComboConfig.Height },
			Guardable = true,
			LockOn = false,
			ComboNext = if isLast then nil else `AssassinStab{step + 1}`,
			ComboWindow = if isLast then nil else ComboConfig.WindowSeconds,
			RepositionBehind = if latch and isLast then ComboConfig.BehindDistance else nil,
		}
	end

	-- Charged backstab: 15 from the front, 60 from behind (100 deg arc, decided at the hit, from the
	-- target's facing). Charged, so it breaks W6 armor from any angle. Leaves WeakPoint (4 s).
	local Backstab = AssassinKitConfig.Backstab
	actions.AssassinBackstab = {
		DisplayName = "Backstab",
		Windup = Backstab.Windup,
		Active = 0.1,
		Recovery = Backstab.Recovery,
		Cooldown = Backstab.Cooldown,
		Damage = Backstab.FrontDamage,
		Range = Backstab.Range,
		MaxTargets = 1,
		Shape = { Kind = "Box", Width = Backstab.Width, Height = ComboConfig.Height },
		Guardable = true,
		LockOn = false,
		Charge = {
			MinSeconds = Backstab.ChargeSeconds,
			MaxSeconds = Backstab.ChargeSeconds,
			DamageCurve = { { Fraction = 0, Multiplier = 1 }, { Fraction = 1, Multiplier = 1 } },
		},
		Backstab = {
			ArcDegrees = Backstab.ArcDegrees,
			DamageMultiplier = Backstab.BehindDamage / Backstab.FrontDamage,
		},
		StatusOnHit = { Status = "WeakPoint", Seconds = Backstab.WeakPointSeconds },
	}

	-- Q2: smoke (Vanish: creatures lose you / Blind: creatures inside lose their target).
	local Smoke = AssassinKitConfig.Smoke
	actions.AssassinSmoke = {
		DisplayName = "Smoke",
		Windup = Smoke.Windup,
		Active = 0.1,
		Recovery = Smoke.Recovery,
		Cooldown = Smoke.Cooldown,
		Damage = 0,
		Range = 0,
		MaxTargets = 0,
		Guardable = false,
		LockOn = false,
		Smoke = Choices.Smoke == "Blind" and "Blind" or "Vanish",
	}

	-- Q3: a short dash; Latch also grabs a ledge at its end and climbs (server-checked).
	local Escape = AssassinKitConfig.Escape
	actions.AssassinDash = {
		DisplayName = if Choices.Escape == "Latch" then "Latch Dash" else "Dash",
		Windup = Escape.Seconds,
		Active = 0,
		Recovery = Escape.Recovery,
		Cooldown = Escape.Cooldown,
		Damage = 0,
		Range = 0,
		MaxTargets = 0,
		Guardable = false,
		LockOn = false,
		Movement = {
			Kind = "Dash",
			Distance = Escape.Distance,
			Duration = Escape.Seconds,
			Height = 0,
			Direction = "Aim",
		},
		LedgeLatch = if Choices.Escape == "Latch" then Escape.LatchMaxRise else nil,
	}

	local loadout = {}
	for id in actions do
		table.insert(loadout, id)
	end
	table.sort(loadout)

	local fragility = if Choices.Fragility == "Softened"
		then AssassinKitConfig.Fragility.Softened
		else AssassinKitConfig.Fragility.Sharp
	local kit: KitDef = {
		Name = "Assassin",
		MaxHealth = fragility.MaxHealth,
		WalkSpeedMultiplier = AssassinKitConfig.WalkSpeedMultiplier,
		Guard = CombatConfig.Guard,
		Actions = actions,
		Loadout = loadout,
		Bindings = {
			Basic = "AssassinStab1",
			Charge = "AssassinBackstab",
			Special = "AssassinSmoke",
			Throw = nil,
			Escape = "AssassinDash",
		},
		CanGuard = false, -- the escape is the only defence (doc)
		GrabDamageMultiplier = fragility.GrabDamageMultiplier,
	}
	return kit
end

return Assassin
