--!strict
-- ASSASSIN kit (docs/concept/assassin-kit-v1.md). Everything is a proposal until Orel decides.
--
-- OREL'S 4 PICKS = the 4 lines in Choices. Each answer is a one-line change:
--   Q1 Combo     : "FourStabs" (4 quick stabs)  | "LatchFourth" (the 4th latches on and lands you behind)
--   Q2 Smoke     : "Vanish" (creatures lose YOU)  | "Blind" (creatures inside the cloud lose their target)
--   Q3 Escape    : "Dash"  | "Latch" (a dash that grabs a ledge at its end and climbs up to 8)
--   Q4 Fragility : "Sharp" (70 HP, grabs hurt x2)  | "Softened" (85 HP, grabs hurt x1.5)
-- Defaults (BOB, per "make decisions if needed", documented): FourStabs, Vanish, Latch, Sharp.
-- DANA warns that LatchFourth + Latch together put the 60-damage backstab on tap; one is enough,
-- so the default takes the ledge latch (it is what the curved blades and the vertical rooms are for)
-- and keeps the plain combo. Vanish = the personal escape this fragile role needs.
-- "doc" = DANA's table; "BOB PLACEHOLDER" = not in the doc. No guard: the escape is the defence.

export type Combo = "FourStabs" | "LatchFourth"
export type Smoke = "Vanish" | "Blind"
export type Escape = "Dash" | "Latch"
export type Fragility = "Sharp" | "Softened"

local AssassinKitConfig = {
	Choices = {
		Combo = "FourStabs" :: Combo, -- Q1
		Smoke = "Vanish" :: Smoke, -- Q2
		Escape = "Latch" :: Escape, -- Q3
		Fragility = "Sharp" :: Fragility, -- Q4
	},

	Options = {
		Combo = { "FourStabs", "LatchFourth" },
		Smoke = { "Vanish", "Blind" },
		Escape = { "Dash", "Latch" },
		Fragility = { "Sharp", "Softened" },
	},

	Fragility = {
		Sharp = { MaxHealth = 70, GrabDamageMultiplier = 2 }, -- doc
		Softened = { MaxHealth = 85, GrabDamageMultiplier = 1.5 }, -- doc
	},
	WalkSpeedMultiplier = 1.15, -- doc

	Combo = {
		WindowSeconds = 0.6, -- tuning-v1 (same as every kit)
		Width = 3, -- doc
		Height = 4, -- doc
		Range = 5, -- doc
		FourStabs = { Damage = { 6, 6, 6, 6 } }, -- doc
		LatchFourth = { Damage = { 5, 5, 5, 6 } }, -- doc
		-- doc: 0.25 s between stabs = windup + 0.1 + recovery
		-- 0.05 is 1.5 frames, far under her 0.12 s phone floor ON PURPOSE: the four stabs are one
		-- continuous motion, so the recovery is a hand-off and not a settle. The clips are cut from a
		-- single take and the loader hands a chained step over with no fade (CharacterAnimator).
		Windup = 0.1, -- doc (DANA kit-timings-final, signed 2.12)
		Recovery = 0.05, -- doc (DANA kit-timings-final, signed 2.12)
		BehindDistance = 2.5, -- BOB PLACEHOLDER: where the latching 4th hit puts you behind the target
		RepositionSeconds = 0.2, -- doc (DANA kit-timings-final, signed 2.12): the latch version's move-behind, inside the 4th stab
	},

	Backstab = {
		FrontDamage = 15, -- doc
		BehindDamage = 60, -- doc
		ArcDegrees = 100, -- doc: behind = this arc behind the target, measured at the hit
		ChargeSeconds = 0.6, -- doc
		Range = 5, -- doc
		Recovery = 0.5, -- doc
		Cooldown = 4, -- doc
		Width = 3, -- BOB PLACEHOLDER (same as the stabs)
		-- coordinator 12-05 (+0.15, the option-a cap): the stab lands nearer the sample's (1.05 s after
		-- the charge starts); was 0.1 (DANA kit-timings-final, signed 2.12)
		Windup = 0.25,
		WeakPointSeconds = 4, -- doc
		WeakPointMultiplier = 1.5, -- doc: another player's charged hit consumes it for x1.5
	},

	Smoke = {
		Radius = 10, -- doc
		Seconds = 2, -- doc
		Cooldown = 12, -- doc
		-- Under the phone floor on purpose: a panic button that takes a quarter-second to start gets
		-- the player killed, so the VFX carries the read, not the pose.
		Windup = 0.1, -- doc (DANA kit-timings-final, signed 2.12)
		Recovery = 0.2, -- doc (DANA kit-timings-final, signed 2.12)
	},

	Escape = {
		Distance = 10, -- doc
		Cooldown = 3, -- doc
		LatchMaxRise = 8, -- doc
		-- AS4 latch, checked at the cast (BOB 12-05, QUINN: the clip climbed with no ledge): a wall within
		-- the dash + LatchReach whose top is LatchMinRise..LatchMaxRise above the floor, with
		-- LatchHeadroom clear on top. LedgeInset: how far past the wall face the hero lands on the top
		-- (the face found by a ray LatchFaceHeight above the floor, so walls from LatchMinRise count).
		-- No ledge = a plain ground dash of Distance.
		LatchReach = 3,
		LatchMinRise = 1.5,
		LatchHeadroom = 5,
		LedgeInset = 1.2,
		LatchFaceHeight = 1,
		-- the face search (QUINN 20b33a7, diagonal aim at a 6-wide wall): parallel rays this far either
		-- side of the root (studs, across the aim), plus rays turned by these degrees; a hit counts when
		-- its normal is within LatchFaceMaxSlope (|normal.Y|) of level and faces the aim by at least
		-- LatchFaceMinFacing (-dot); the nearest wins and the landing goes square into that face
		LatchFanOffsets = { 0, -0.75, 0.75, -1.5, 1.5 },
		LatchFanAngles = { -25, 25, -45, 45 },
		LatchFaceMaxSlope = 0.5,
		LatchFaceMinFacing = 0.25,
		-- Latch only (MAX 12-05: ARI's hand-plant clip, Rref 6, missed the top from the 2.5-stud stop):
		-- the dash's wall padding when a ledge was found. The swept box's front is CastSize.Z / 2 = 0.5
		-- ahead of the root, so 0.5 here stops the root 1 stud from the face (Ground keeps WallPadding 2).
		LatchWallPadding = 0.5,
		-- after the climb the server keeps the body and holds the root at the standing height this long
		-- (QUINN 12-05: a 0.69 pop over the top that then settled)
		LatchSettleSeconds = 0.3,
		RiseEpsilon = 0.05, -- studs of float slack on LatchMinRise / LatchMaxRise (a wall at exactly 8 latches)
		Seconds = 0.2, -- doc (DANA kit-timings-final, signed 2.12): the middle of blink 0.15 -> dash 0.20 -> roll 0.25
		-- DANA signed 0.25 (kit-timings-final 2.12); 0.18 in all = the pull-up of ARI's Assassin_AS4_Latch v4
		-- right after the 0.2 s dash: straight up at the wall stop over clip 0.20-0.32 s (hands on the
		-- ledge), then flat onto the top over 0.32-0.38 s (ARI 12-05: no feet through the wall)
		ClimbRiseSeconds = 0.12,
		ClimbForwardSeconds = 0.06,
		-- Client hand pin (LedgeHandPin, MAX 12-05: QUINN saw the hands not resting): both hands IK'd to
		-- the ledge edge while ARI's Latch clip plants them, on the CLIP's clock (In..Out, clip seconds;
		-- weight ramps over Ramp either side), so the server's climb seen late through replication, or a
		-- wall other than the clip's Rref 6, never slides them. The edge = the top point pulled back to
		-- the face, EdgeIn onto the top and Up above it; the hands Spread either side of the centre.
		HandPin = {
			Enabled = true,
			In = 0.16, -- (DANA: the hands reach the edge as the root starts up, clip ~0.15 = the server's 0.20 s)
			Out = 0.34,
			Ramp = 0.04,
			EdgeIn = 0.15,
			Up = 0.05,
			Spread = 0.6,
		},
		Recovery = 0.1, -- doc (DANA kit-timings-final, signed 2.12): the shortest recovery of any escape - it is his only defence
	},

	-- Placeholder look: two curved blades on the back (NOVA/ARI replace them).
	Visuals = {
		BladeLength = 2.2,
		Color = Color3.fromRGB(70, 70, 75), -- graphite
		AccentColor = Color3.fromRGB(110, 25, 35), -- bordeaux
		Offset = Vector3.new(0, -0.2, 0.7),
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

deepFreeze(AssassinKitConfig)

return AssassinKitConfig
