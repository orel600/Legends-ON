--!strict
-- MAGE kit (docs/concept/mage-kit-v1.md). Everything is a proposal until Orel decides.
--
-- OREL'S 4 PICKS = the 4 lines in Choices. Each answer is a one-line change:
--   Q1 Combo      : "Bolts" (2 flying bolts, aimed, range 45)  | "StaffShock" (instant 90 deg cone, range 10)
--   Q2 Element    : "ColdOnly" (ice wall that slows; the archer's arrow becomes "chilled")
--                   | "FireAndCold" (fire wall + cold; the archer's arrow "burns")
--   Q3 Blink      : "Simple"  | "ColdTrail" (leaves a slowing burst where you left; longer cooldown)
--   Q4 ArmorAnswer: "WallStaggerAndShatter" (wall entry Staggers + shattering a Frozen breaks armor:
--                   the mage beats W6 alone in 3 moves)  | "None" (needs the group)
-- Defaults (BOB, per "make decisions if needed"): StaffShock (the doc: makes 5 truly different roles),
-- FireAndCold (keeps the archer's burning arrow as already written), Simple, WallStaggerAndShatter
-- (the doc's own proposal; without it a party without melee is stuck at wave 6).
-- "doc" = DANA's table; "BOB PLACEHOLDER" = not in the doc.
-- The mage has no guard (like the archer): its defence is the blink.

export type Kit = "Fire" | "Classic"
export type Combo = "Bolts" | "StaffShock"
export type Element = "ColdOnly" | "FireAndCold"
export type Blink = "Simple" | "ColdTrail"
export type ArmorAnswer = "WallStaggerAndShatter" | "None"

local MageKitConfig = {
	Choices = {
		-- Fire Mage combat rebuild (Orel 12-11, docs/concept/fire-mage-kit.md): "Fire" = the new kit (Fire below);
		-- "Classic" = the kit before it, built from Q1-Q4 (the rollback switch; Studio: "/dbg kit Kit Classic").
		Kit = "Fire" :: Kit,
		Combo = "StaffShock" :: Combo, -- Q1
		Element = "FireAndCold" :: Element, -- Q2
		Blink = "Simple" :: Blink, -- Q3
		ArmorAnswer = "WallStaggerAndShatter" :: ArmorAnswer, -- Q4
	},

	Options = {
		Kit = { "Fire", "Classic" },
		Combo = { "Bolts", "StaffShock" },
		Element = { "ColdOnly", "FireAndCold" },
		Blink = { "Simple", "ColdTrail" },
		ArmorAnswer = { "WallStaggerAndShatter", "None" },
	},

	MaxHealth = 80, -- doc
	WalkSpeedMultiplier = 1, -- doc

	Combo = {
		WindowSeconds = 0.6, -- tuning-v1 (same as every kit)
		Damage = 12, -- doc (both versions)
		Windup = 0.2, -- doc (DANA kit-timings-final, signed 2.12): equal push and settle, the slowest basic of the three kits
		Recovery = 0.2, -- doc (DANA kit-timings-final, signed 2.12)
		Steps = 2, -- doc: two bolts / two shocks
		BoltSpeed = 100, -- doc
		BoltRange = 45, -- doc
		ShockAngleDegrees = 90, -- doc
		ShockRange = 10, -- doc
	},

	Wall = {
		EntryDamage = 25, -- doc: once per enemy per wall
		DamagePerSecond = 8, -- doc: while inside
		LifetimeSeconds = 6, -- doc
		Length = 12, -- doc
		Thickness = 2, -- BOB PLACEHOLDER
		Height = 6, -- BOB PLACEHOLDER
		ChargeSeconds = 1, -- doc
		PlaceRange = 25, -- doc
		TickSeconds = 0.5, -- BOB PLACEHOLDER: damage tick (8/s -> 4 per tick)
		EntryStaggerSeconds = 1, -- doc §3 (only with ArmorAnswer = WallStaggerAndShatter): the interrupt
		EntryStaggerConvertSeconds = 2, -- DANA tuning-v1-2-mage (tunable): cold can still Freeze it this long
		Windup = 0.2, -- doc (DANA kit-timings-final, signed 2.12)
		Recovery = 0.4, -- doc (DANA kit-timings-final, signed 2.12): her strongest tool, so the longest recovery in her kit
		Cooldown = 2, -- BOB PLACEHOLDER (one wall per mage anyway)
		ArrowMultiplier = 1.5, -- archer-kit-v1: an arrow through another player's wall hits x1.5
		BurnDamagePerSecond = 5, -- BOB PLACEHOLDER: a burning arrow's burn (FireAndCold)
		BurnSeconds = 3, -- BOB PLACEHOLDER
		ChillSeconds = 2, -- BOB PLACEHOLDER: a chilled arrow's slow (ColdOnly)
	},

	Cold = {
		SlowPercent = 0.4, -- doc
		SlowSeconds = 3, -- doc
		Radius = 10, -- doc
		Cooldown = 10, -- doc
		Range = 20, -- BOB PLACEHOLDER: where along the aim the cold lands
		Windup = 0.25, -- doc (DANA kit-timings-final, signed 2.12): same rhythm as the archer's Arrow Rain
		Recovery = 0.3, -- doc (DANA kit-timings-final, signed 2.12)
	},

	-- Signature move "Collapse" (docs/concept/mage-signature-v1.md §6, DANA; MAX 17.11 option A:
	-- HOLD the special: a tap is the cold as before, a ChargeSeconds hold is Collapse). A ring centred
	-- on the MAGE: the nearest target within CentreRange is the DIRECT hit (may shatter a Frozen one),
	-- every other target in Radius takes area damage (consumes nothing); then the push, then Staggered.
	-- Never breaks W6 armour (not a charged direct hit). A cancel (early release, blink, Downed) is
	-- free: no damage, no cooldown.
	Collapse = {
		ChargeSeconds = 2, -- doc: server-timed; a release under it is the cold (a tap), not a weak cast
		ChargeMoveMultiplier = 0.3, -- doc: of her walk speed, while charging only
		Damage = 70, -- doc
		Radius = 14, -- doc: centred on the mage
		CentreRange = 6, -- doc: the nearest target inside this is the direct hit
		PushStuds = 2, -- doc: outward; skipped for CannotBeKnockedDown
		PushSeconds = 0.15, -- doc (DANA kit-timings-final, signed 2.12)
		StaggerSeconds = 1, -- doc: after damage, to the survivors (CanBeStaggered respected)
		MaxTargetHeight = 4, -- doc: a target centre higher than this above her feet is not hit
		Cooldown = 25, -- doc: starts on the release
		Windup = 0, -- BOB: the 2 s charge is the tell
		Active = 0.1, -- doc
		Recovery = 0.5, -- doc
		-- Hook points for the VFX Studio effects (MAX), on her HumanoidRootPart (offsets in studs):
		Hooks = {
			{ Name = "Collapse_Sphere", Offset = Vector3.new(0, 0, 0) },
			{ Name = "Collapse_Glyphs", Offset = Vector3.new(0, 0, 0) },
			{ Name = "Collapse_Ring", Offset = Vector3.new(0, -3, 0) }, -- at her feet (BOB PLACEHOLDER)
		},
	},

	Frozen = {
		Seconds = 2, -- doc
		ShatterBonusDamage = 50, -- doc: the co-op bonus (only when another player shatters)
	},

	Blink = {
		Distance = 14, -- doc
		SimpleCooldown = 6, -- doc
		TrailCooldown = 9, -- doc
		TrailSlowPercent = 0.4, -- doc
		TrailSlowSeconds = 2, -- doc
		TrailRadius = 6, -- BOB PLACEHOLDER
		Seconds = 0.15, -- doc (DANA kit-timings-final, signed 2.12): the fastest escape in the game, and meant to be
		Recovery = 0.15, -- doc (DANA kit-timings-final, signed 2.12)
	},

	-- Placeholder look: a staff with a crystal, on the back (NOVA/ARI replace it).
	-- ===================== FIRE MAGE (Orel 12-11; docs/concept/fire-mage-kit.md, the numbers doc) =====================
	-- Every timing sits on the FM_* clips' Hit markers (creative-work/fire-mage/anim): the clip and the server agree.
	-- Ids start with "Mage" so the client finds the kit by prefix. All numbers: proposals for a playtest.
	Fire = {
		Bolt = {
			WindowSeconds = 0.6, -- combo window, as every kit
			Light = { Windup = 0.16, Active = 0.1, Recovery = 0.16, Damage = 9, Speed = 110 },
			Heavy = { Windup = 0.3, Active = 0.1, Recovery = 0.36, Damage = 16, Speed = 95 },
			Range = 45,
			SpawnOffset = Vector3.new(0.6, 1.5, -2), -- from the root: the staff crystal's side
			MaxInFlight = 8,
			-- the heavy bolt's burst where it strikes: a splash around the target and a burn on it
			Splash = { Radius = 4, Damage = 8 },
			Burn = { Ticks = 2, Interval = 1, Damage = 3 },
		},
		Eruption = { -- C hold: three waves of basalt spikes along a 20-stud line
			Windup = 0.15,
			Active = 0.1,
			Recovery = 0.45,
			Cooldown = 6,
			Damage = 24, -- x1 at the minimum charge, x1.67 (40) at full
			FullMultiplier = 1.67,
			MinChargeSeconds = 0.4,
			MaxChargeSeconds = 1.2,
			ChargeMoveMultiplier = 0.5,
			Width = 6,
			Height = 6,
			Length = 20,
			MaxTargets = 8,
			LaunchSeconds = 0.6,
			LaunchHeight = 4,
		},
		Tsunami = { -- G tap (V5, 12-12): a breaking wave of fire (the C of Flow ref 188) rises in front of her, curls,
			-- breaks and rolls 30 studs. Windup = the FM4_Tsunami clip's Hit (0.62 s). Each target is struck when the
			-- breaking front reaches it: delay = (along - WaveLead) / WaveSpeed (AttackService Wave); the front starts
			-- WaveLead studs ahead (where the wave stands up) and runs at WaveSpeed (Tsunami5 rolls on the same clock).
			Windup = 0.62,
			Active = 0.1,
			Recovery = 0.73,
			Cooldown = 9,
			Damage = 24,
			Width = 20,
			Height = 13,
			Length = 30,
			MaxTargets = 10,
			WaveSpeed = 19, -- studs/s past WaveLead: the far end (30) is struck 1.2 s after the release
			WaveLead = 9,
			KnockdownSeconds = 0.7,
			Burn = { Ticks = 2, Interval = 1, Damage = 3 },
		},
		Solar = { -- G hold 1.6 s: a sun over the staff, hurled; lands 0.55 s after the throw (clip Impact 0.698)
			HoldSeconds = 1.6,
			HoldMoveMultiplier = 0.3,
			Windup = 0.15,
			Active = 0.1,
			Recovery = 0.6,
			Cooldown = 25,
			Damage = 75,
			Reach = 22, -- lands on the nearest enemy in front within this, else at MissRange
			MissRange = 16,
			Radius = 12,
			LandDelay = 0.55,
			CoreRadius = 4,
			CoreMultiplier = 1.4,
			KnockdownSeconds = 1,
		},
		Step = { -- Space: a 14-stud flame dash; the path burns behind her
			Distance = 14,
			Seconds = 0.15,
			Recovery = 0.15,
			Cooldown = 6,
			Path = { Seconds = 2, Interval = 0.5, Damage = 3, Width = 5, SlowSeconds = 0.6 },
		},
	},

	Visuals = {
		StaffLength = 5,
		StaffColor = Color3.fromRGB(110, 80, 50),
		CrystalColor = Color3.fromRGB(120, 200, 255),
		Offset = Vector3.new(0, 0.2, 0.7),
		RollDegrees = 70,
		FireWallColor = Color3.fromRGB(255, 110, 40),
		IceWallColor = Color3.fromRGB(150, 210, 255),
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

deepFreeze(MageKitConfig)

return MageKitConfig
