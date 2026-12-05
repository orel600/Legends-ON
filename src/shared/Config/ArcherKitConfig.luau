--!strict
-- ARCHER kit (docs/concept/archer-kit-v1.md). Everything is a proposal until Orel decides.
--
-- OREL'S 4 PICKS = the 4 lines in Choices. Each answer is a one-line change:
--   Q1 Combo  : "Three" (3 shots, stand still)  | "TwoMoving" (2 shots while walking at 0.8 speed)
--   Q2 Special: "Net" (roots one enemy; a netted flyer is pulled to the floor)  | "Rain" (arrow rain on an area)
--   Q3 Escape : "Back" (jump backwards, 4 s)  | "AnyDirection" (roll where you move, 6 s)
--   Q4 Ammo   : "Unlimited"  | "Limited" (a quiver that refills between waves)
-- Defaults (BOB, per "make decisions if needed"): Three, Net, Back, Unlimited - the doc's own wording
-- for 1.1/1.3/1.4 and no ammo bookkeeping until Orel asks for it.
-- "doc" = DANA's table; "BOB PLACEHOLDER" = not in the doc (DANA to set).
-- The archer has NO guard: her defence is the escape (doc).

export type Combo = "Three" | "TwoMoving"
export type Special = "Net" | "Rain"
export type Escape = "Back" | "AnyDirection"
export type Ammo = "Unlimited" | "Limited"

local ArcherKitConfig = {
	Choices = {
		Combo = "Three" :: Combo, -- Q1
		-- Q2. Picks-final is AR4 arrow rain (Orel + Nir 4.12), but back to "Net" until Rain lands its
		-- hits in game (QUINN 12-05: 0 ArcherSpecial hits); the Rain numbers stay for the class thread.
		Special = "Net" :: Special,
		Escape = "Back" :: Escape, -- Q3
		Ammo = "Unlimited" :: Ammo, -- Q4
	},

	Options = {
		Combo = { "Three", "TwoMoving" },
		Special = { "Net", "Rain" },
		Escape = { "Back", "AnyDirection" },
		Ammo = { "Unlimited", "Limited" },
	},

	MaxHealth = 90, -- doc
	WalkSpeedMultiplier = 1.05, -- doc

	Arrow = {
		Speed = 120, -- doc: studs per second (straight flight, no drop in v1)
		Range = 60, -- doc: basic shot range (lifetime = range / speed)
		SpawnOffset = Vector3.new(0, 1.5, -2), -- BOB: from the root (up, forward) so it never starts inside her
		MaxInFlight = 8, -- doc: per player; over the cap the oldest is removed
	},

	Combo = {
		WindowSeconds = 0.6, -- tuning-v1 (same as the other kits)
		Three = {
			Damage = { 8, 8, 8 }, -- doc
			-- doc: 0.45 s, 0.45 s, then 0.3 s between shots = windup + 0.1 active + recovery
			Windup = { 0.15, 0.15, 0.1 }, -- doc (DANA kit-timings-final, signed 2.12): the burst accelerates (shot 3 is faster, not bigger)
			Recovery = { 0.2, 0.2, 0.1 }, -- doc (DANA kit-timings-final, signed 2.12)
			MoveSpeedMultiplier = 0, -- doc: stands still while shooting
		},
		TwoMoving = {
			Damage = { 7, 7 }, -- doc
			Windup = { 0.15, 0.15 }, -- doc (DANA kit-timings-final, signed 2.12)
			Recovery = { 0.25, 0.25 }, -- doc (DANA kit-timings-final, signed 2.12): the longer settle is the price of shooting while moving
			MoveSpeedMultiplier = 0.8, -- doc
		},
	},

	Piercing = {
		Damage = 35, -- doc
		ChargeSeconds = 1, -- doc
		Pierce = 3, -- doc: passes through up to 3 enemies, each hit once
		Range = 90, -- doc
		Recovery = 0.5, -- doc
		MarkSeconds = 5, -- doc: leaves "Marked" (the assassin's opener)
		Windup = 0.1, -- doc (DANA kit-timings-final, signed 2.12)
		Cooldown = 1, -- BOB PLACEHOLDER (cooldowns are not in her table)
	},

	Net = {
		RootSeconds = 1.5, -- doc: the target can't move but still attacks
		Range = 40, -- doc
		Cooldown = 10, -- doc
		Windup = 0.2, -- doc (DANA kit-timings-final, signed 2.12): the wind-up reads as a commitment (10 s cooldown)
		Recovery = 0.3, -- doc (DANA kit-timings-final, signed 2.12)
	},

	Rain = {
		DamagePerPulse = 10, -- doc
		Pulses = 3, -- doc: 3 hits over 1 s
		-- 3 pulses over 1 s = at 0, 0.5, 1 s (DANA 4.12): the picked AR4 sample lands its 3 waves 0.5 s
		-- apart, and each pulse lands with its wave.
		IntervalSeconds = 0.5,
		Radius = 8, -- doc
		Range = 50, -- doc: the nearest enemy in front within this lands the rain on it
		MissRange = 12, -- no enemy in front: the rain lands this far ahead (BOB PLACEHOLDER)
		Cooldown = 10, -- doc
		LandDelaySeconds = 0.6, -- doc (DANA kit-timings-final, signed 2.12): arrows land this long after the hit frame
		-- 0.20 -> 0.25, the ONE value her sign-off changed: it is aimed upward at the ground, the
		-- aim-up pose needs frames, and 0.25 matches the mage's Cold Burst so the two share a rhythm.
		Windup = 0.25, -- doc (DANA kit-timings-final, signed 2.12)
		Recovery = 0.3, -- doc (DANA kit-timings-final, signed 2.12)
	},

	Escape = {
		Distance = 12, -- doc
		BackCooldown = 4, -- doc
		AnyDirectionCooldown = 6, -- doc
		-- The escape order across the kits is deliberate and must be kept if any of them changes:
		-- blink 0.15 -> dash 0.20 -> roll 0.25. The more physical the escape, the longer its windup.
		Seconds = 0.25, -- doc (DANA kit-timings-final, signed 2.12)
		Recovery = 0.15, -- doc (DANA kit-timings-final, signed 2.12)
		-- The picked AR5 leaves a star trap at the take-off spot that erupts (Orel 4.12: "the trap really
		-- triggers"). Delay = escape windup + the sample's 0.47 s from the leap to the eruption.
		-- DANA 4.12: radius 5 and a 0.5 s root (a 1 s area root every 4 s escape out-did the Net and made
		-- the archer too safe); the boss's root immunity still holds.
		-- off with ArcherFX (MAX 12-05): only ArcherFX draws the trap, so on its own it hurt and rooted unseen
		Trap = { Enabled = false, Delay = 0.72, Radius = 5, Damage = 8, RootSeconds = 0.5 },
	},

	Ammo = {
		MaxArrows = 40, -- BOB PLACEHOLDER (only with Ammo = "Limited")
	},

	-- ARI's bow (ModelSwapConfig.WeaponAttach.Archer TemplatePath): its SurfaceAppearance "BowLook" takes
	-- the equipped set colour as EmissiveTint, like the Tank's rods (TankKitConfig.Visuals.Sets: the
	-- character's or player's ArmorColorway wins). A Beam string runs NockTop -> NockBot in that colour.
	BowLook = {
		LookName = "BowLook",
		ColorwayAttribute = "ArmorColorway",
		DefaultSet = "Sapphire", -- picks-final 4.12: the Archer set is sapphire
		Sets = {
			Sapphire = Color3.fromHex("1F4BFF"),
			Molten = Color3.fromHex("FF2A10"),
			Void = Color3.fromHex("8A2BFF"),
			Blood = Color3.fromHex("FF1A2E"),
		} :: { [string]: Color3 },
		StringName = "BowString",
		StringTop = "NockTop",
		StringBottom = "NockBot",
		StringWidth = 0.07, -- BOB PLACEHOLDER: sized for the 5.2-stud Wyvern; tune on the phone
		StringBrightness = 2,
	},

	-- Placeholder look: a bow on the back (ARI/NOVA replace it).
	Visuals = {
		BowLength = 4,
		Color = Color3.fromRGB(110, 95, 55), -- olive / leather
		Offset = Vector3.new(0, 0.2, 0.7), -- torso space (+Z = backwards)
		RollDegrees = 75,
	},
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end

deepFreeze(ArcherKitConfig)

return ArcherKitConfig
