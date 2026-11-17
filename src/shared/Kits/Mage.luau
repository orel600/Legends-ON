--!strict
-- Builds the MAGE kit from a set of choices (normally MageKitConfig.Choices).
-- No numbers here: they all come from MageKitConfig. The wall / cold / trail are run by the
-- server's MageService; Element and ArmorAnswer are read there (they change behaviour, not actions).

local Config = script.Parent.Parent.Config
local CombatConfig = require(Config.CombatConfig)
local MageKitConfig = require(Config.MageKitConfig)

type ActionDef = CombatConfig.ActionDef
type KitDef = CombatConfig.KitDef

export type Choices = {
	Combo: string,
	Element: string,
	Blink: string,
	ArmorAnswer: string,
}

local Mage = {}

function Mage.build(Choices: Choices): KitDef
	local actions: { [string]: ActionDef } = {}

	-- Q1: two flying bolts (aimed, archer-style projectile) or an instant short cone from the staff.
	local ComboConfig = MageKitConfig.Combo
	local bolts = Choices.Combo == "Bolts"
	for step = 1, ComboConfig.Steps do
		local isLast = step == ComboConfig.Steps
		local action: ActionDef = {
			DisplayName = if bolts then `Arcane Bolt {step}` else `Staff Shock {step}`,
			Windup = ComboConfig.Windup,
			Active = 0.1,
			Recovery = ComboConfig.Recovery,
			Cooldown = 0,
			Damage = ComboConfig.Damage,
			Range = if bolts then ComboConfig.BoltRange else ComboConfig.ShockRange,
			MaxTargets = if bolts then 1 else 6,
			Guardable = true,
			LockOn = false,
			ComboNext = if isLast then nil else `MageCombo{step + 1}`,
			ComboWindow = if isLast then nil else ComboConfig.WindowSeconds,
		}
		if bolts then
			action.Projectile = {
				Speed = ComboConfig.BoltSpeed,
				Range = ComboConfig.BoltRange,
				Pierce = 0,
				SpawnOffset = Vector3.new(0, 1.5, -2),
				MaxInFlight = 8,
			}
		else
			action.Shape = { Kind = "Cone", AngleDegrees = ComboConfig.ShockAngleDegrees }
		end
		actions[`MageCombo{step}`] = action
	end

	-- Charged: the wall (placed by MageService at Active start).
	local Wall = MageKitConfig.Wall
	actions.MageWall = {
		DisplayName = "Staff Wall",
		Windup = Wall.Windup,
		Active = 0.1,
		Recovery = Wall.Recovery,
		Cooldown = Wall.Cooldown,
		Damage = 0,
		Range = Wall.PlaceRange,
		MaxTargets = 0,
		Guardable = false,
		LockOn = false,
		Charge = {
			MinSeconds = Wall.ChargeSeconds,
			MaxSeconds = Wall.ChargeSeconds,
			DamageCurve = { { Fraction = 0, Multiplier = 1 }, { Fraction = 1, Multiplier = 1 } },
		},
		Wall = true,
	}

	-- Special: cold (slows; Staggered -> Frozen).
	local Cold = MageKitConfig.Cold
	actions.MageCold = {
		DisplayName = "Cold Burst",
		Windup = Cold.Windup,
		Active = 0.1,
		Recovery = Cold.Recovery,
		Cooldown = Cold.Cooldown,
		Damage = 0,
		Range = Cold.Range,
		MaxTargets = 0,
		Guardable = false,
		LockOn = false,
		ColdArea = true,
	}

	-- Signature: Collapse (hold the special; a tap is the cold above).
	local Collapse = MageKitConfig.Collapse
	actions.MageCollapse = {
		DisplayName = "Collapse",
		Windup = Collapse.Windup,
		Active = Collapse.Active,
		Recovery = Collapse.Recovery,
		Cooldown = Collapse.Cooldown,
		Damage = Collapse.Damage,
		Range = Collapse.Radius,
		MaxTargets = 0,
		Guardable = false,
		LockOn = false,
		Charge = {
			MinSeconds = Collapse.ChargeSeconds,
			MaxSeconds = Collapse.ChargeSeconds,
			DamageCurve = { { Fraction = 0, Multiplier = 1 }, { Fraction = 1, Multiplier = 1 } },
			MoveMultiplier = Collapse.ChargeMoveMultiplier,
			TapAction = "MageCold",
		},
		Collapse = true,
	}

	-- Q3: blink (server-applied, where you move); B leaves a slowing burst where you left.
	local Blink = MageKitConfig.Blink
	local trail = Choices.Blink == "ColdTrail"
	actions.MageBlink = {
		DisplayName = "Blink",
		Windup = Blink.Seconds,
		Active = 0,
		Recovery = Blink.Recovery,
		Cooldown = if trail then Blink.TrailCooldown else Blink.SimpleCooldown,
		Damage = 0,
		Range = 0,
		MaxTargets = 0,
		Guardable = false,
		LockOn = false,
		Movement = { Kind = "Dash", Distance = Blink.Distance, Duration = Blink.Seconds, Height = 0, Direction = "Aim" },
		TrailSlow = trail,
		CancelsOwnStates = { "Charging" }, -- a blink cancels a held charge (Collapse, wall): free
	}

	local loadout = {}
	for id in actions do
		table.insert(loadout, id)
	end
	table.sort(loadout)

	local kit: KitDef = {
		Name = "Mage",
		MaxHealth = MageKitConfig.MaxHealth,
		WalkSpeedMultiplier = MageKitConfig.WalkSpeedMultiplier,
		Guard = CombatConfig.Guard,
		Actions = actions,
		Loadout = loadout,
		Bindings = {
			Basic = "MageCombo1",
			Charge = "MageWall",
			Special = "MageCold",
			SpecialHold = "MageCollapse", -- option A (MAX 17.11)
			Throw = nil,
			Escape = "MageBlink",
		},
		CanGuard = false, -- like the archer: the blink is the defence (BOB decision, documented)
	}
	return kit
end

return Mage
