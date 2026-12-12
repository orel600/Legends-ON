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
	Kit: string?,
	Combo: string,
	Element: string,
	Blink: string,
	ArmorAnswer: string,
}

local Mage = {}

-- The Fire Mage (Orel 12-11, docs/concept/fire-mage-kit.md; numbers in MageKitConfig.Fire). Every Windup equals the
-- matching FM_* clip's Hit marker, so the clip lands where the server hits.
local function buildFire(): KitDef
	local F = MageKitConfig.Fire
	local actions: { [string]: ActionDef } = {}

	-- F: three bolts from the staff (light, light, heavy with a splash and a burn)
	local Bolt = F.Bolt
	for step = 1, 3 do
		local heavy = step == 3
		local t = if heavy then Bolt.Heavy else Bolt.Light
		local action: ActionDef = {
			DisplayName = if heavy then "Heavy Firebolt" else "Firebolt",
			Windup = t.Windup,
			Active = t.Active,
			Recovery = t.Recovery,
			Cooldown = 0,
			Damage = t.Damage,
			Range = Bolt.Range,
			MaxTargets = 1,
			Guardable = true,
			LockOn = false,
			ComboNext = if heavy then nil else `MageFireBolt{step + 1}`,
			ComboWindow = if heavy then nil else Bolt.WindowSeconds,
			Projectile = {
				Speed = t.Speed,
				Range = Bolt.Range,
				Pierce = 0,
				SpawnOffset = Bolt.SpawnOffset,
				MaxInFlight = Bolt.MaxInFlight,
			},
		}
		if heavy then
			action.SplashOnHit = Bolt.Splash
			action.BurnOnHit = Bolt.Burn
		end
		actions[`MageFireBolt{step}`] = action
	end

	-- C hold: Volcanic Eruption, a line of basalt spikes; charged = x1.67, launches the first target, breaks armour
	local E = F.Eruption
	actions.MageEruption = {
		DisplayName = "Volcanic Eruption",
		Windup = E.Windup,
		Active = E.Active,
		Recovery = E.Recovery,
		Cooldown = E.Cooldown,
		Damage = E.Damage,
		Range = E.Length,
		MaxTargets = E.MaxTargets,
		Shape = { Kind = "Box", Width = E.Width, Height = E.Height },
		Guardable = true,
		LockOn = false,
		Charge = {
			MinSeconds = E.MinChargeSeconds,
			MaxSeconds = E.MaxChargeSeconds,
			DamageCurve = { { Fraction = 0, Multiplier = 1 }, { Fraction = 1, Multiplier = E.FullMultiplier } },
			MoveMultiplier = E.ChargeMoveMultiplier,
		},
		Launch = { Seconds = E.LaunchSeconds, Height = E.LaunchHeight },
	}

	-- G tap: Inferno Tsunami, a wall of fire that rolls 26 studs and strikes as its front arrives
	local T = F.Tsunami
	actions.MageTsunami = {
		DisplayName = "Inferno Tsunami",
		Windup = T.Windup,
		Active = T.Active,
		Recovery = T.Recovery,
		Cooldown = T.Cooldown,
		Damage = T.Damage,
		Range = T.Length,
		MaxTargets = T.MaxTargets,
		Shape = { Kind = "Box", Width = T.Width, Height = T.Height },
		Guardable = true,
		LockOn = false,
		Knockdown = T.KnockdownSeconds,
		Wave = { Speed = T.WaveSpeed, Lead = T.WaveLead, MaxDelay = (T.Length - (T.WaveLead or 0)) / T.WaveSpeed },
		BurnOnHit = T.Burn,
	}

	-- G hold: Solar Cataclysm (a short release is the Tsunami)
	local S = F.Solar
	actions.MageSolar = {
		DisplayName = "Solar Cataclysm",
		Windup = S.Windup,
		Active = S.Active,
		Recovery = S.Recovery,
		Cooldown = S.Cooldown,
		Damage = S.Damage,
		Range = S.Reach,
		MaxTargets = 0,
		Guardable = false,
		LockOn = false,
		Charge = {
			MinSeconds = S.HoldSeconds,
			MaxSeconds = S.HoldSeconds,
			DamageCurve = { { Fraction = 0, Multiplier = 1 }, { Fraction = 1, Multiplier = 1 } },
			MoveMultiplier = S.HoldMoveMultiplier,
			TapAction = "MageTsunami",
		},
		AreaPulses = {
			Range = S.Reach,
			Radius = S.Radius,
			Delay = S.LandDelay,
			Pulses = 1,
			Interval = 0,
			ToNearest = true,
			MissRange = S.MissRange,
		},
		CoreBonus = { Radius = S.CoreRadius, Multiplier = S.CoreMultiplier },
		Knockdown = S.KnockdownSeconds,
	}

	-- Space: Flame Step, a dash along the aim; the path burns behind her
	local P = F.Step
	actions.MageStep = {
		DisplayName = "Flame Step",
		Windup = P.Seconds,
		Active = 0,
		Recovery = P.Recovery,
		Cooldown = P.Cooldown,
		Damage = 0,
		Range = 0,
		MaxTargets = 0,
		Guardable = false,
		LockOn = false,
		Movement = { Kind = "Dash", Distance = P.Distance, Duration = P.Seconds, Height = 0, Direction = "Aim" },
		BurnPath = P.Path,
		CancelsOwnStates = { "Charging" }, -- a step cancels a held charge, as the blink did
	}

	local loadout = {}
	for id in actions do
		table.insert(loadout, id)
	end
	table.sort(loadout)
	return {
		Name = "Mage",
		MaxHealth = MageKitConfig.MaxHealth,
		WalkSpeedMultiplier = MageKitConfig.WalkSpeedMultiplier,
		Guard = CombatConfig.Guard,
		Actions = actions,
		Loadout = loadout,
		Bindings = {
			Basic = "MageFireBolt1",
			Charge = "MageEruption",
			Special = "MageTsunami",
			SpecialHold = "MageSolar",
			Throw = nil,
			Escape = "MageStep",
		},
		CanGuard = false, -- the step is the defence
		-- ui-designer: the Fire Mage's painted medallions (IconConfig cells 27-31)
		Icons = { Basic = "🎇", Charge = "⛰️", Special = "🌊", SpecialHold = "🌞", Escape = "👣" },
	}
end

function Mage.build(Choices: Choices): KitDef
	if Choices.Kit ~= "Classic" then
		return buildFire()
	end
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
