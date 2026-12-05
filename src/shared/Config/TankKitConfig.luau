--!strict
-- TANK kit (docs/concept/tank-kit-v1.md). Everything is a proposal until Orel and Nir decide.
--
-- OREL'S 5 PICKS = the 5 lines in Choices below. Each answer is a one-line change:
--   Q1 ChainLength : "Short" (about 3-stud grab, lift + throw)  | "Long" (12-stud hook)
--   Q2 Combo       : "TwoHeavy" (2 heavy hits)                  | "ThreeAlternating" (right, left, both)
--   Q3 EarthBreaker: "InPlace"                                  | "Leap" (leap forward, land with the hit)
--   Q4 HookMode    : "PullEnemy" (pull, then lift + throw)      | "PullSelf" (tank flies to the enemy, no lift)
--                    (Q4 only matters when ChainLength = "Long"; Short always lifts + throws)
--   Q5 Guard       : "X" (120 deg, 0.15 s raise)                | "Wall" (180 deg, 0.3 s raise)
--
-- Numbers marked "doc" come from the doc's table (first guesses). Numbers marked
-- "tuning-v1" are NOT in the doc; DANA should set them.

export type ChainLength = "Short" | "Long"
export type Combo = "TwoHeavy" | "ThreeAlternating"
export type EarthBreaker = "InPlace" | "Leap"
export type HookMode = "PullEnemy" | "PullSelf"
export type GuardShape = "X" | "Wall"

local TankKitConfig = {
	Choices = {
		ChainLength = "Long" :: ChainLength, -- Q1
		Combo = "ThreeAlternating" :: Combo, -- Q2
		EarthBreaker = "InPlace" :: EarthBreaker, -- Q3 (plan d: the TN4 clips leap in place; Hit = Windup 0.15)
		HookMode = "PullEnemy" :: HookMode, -- Q4 (Long only)
		Guard = "X" :: GuardShape, -- Q5
	},

	-- Allowed values per pick (Studio "/dbg kit <Pick> <value>" checks against these).
	Options = {
		ChainLength = { "Short", "Long" },
		Combo = { "TwoHeavy", "ThreeAlternating" },
		EarthBreaker = { "InPlace", "Leap" },
		HookMode = { "PullEnemy", "PullSelf" },
		Guard = { "X", "Wall" },
	},

	MaxHealth = 200, -- doc
	WalkSpeedMultiplier = 0.85, -- doc

	Combo = {
		WindowSeconds = 0.6, -- tuning-v1: press again within this after a hit to continue the chain
		KnockdownSeconds = 1, -- tuning-v1: the last hit knocks down for this long
		TwoHeavy = {
			Damage = { 18, 24 }, -- doc
			Width = 6, -- doc
			Height = 5, -- doc
			Range = 7, -- doc
			Windup = { 0.35, 0.45 }, -- tuning-v1
			Active = 0.1, -- tuning-v1
			Recovery = { 0.35, 0.45 }, -- finisher 0.6 -> 0.45 (spam flow, 3.12; the tank stays the heavier one)
		},
		ThreeAlternating = {
			Damage = { 12, 12, 22 }, -- doc
			Width = { 5, 5, 7 }, -- doc (third hit wider)
			Height = 5, -- doc
			Range = 6, -- doc
			Windup = { 0.2, 0.2, 0.35 }, -- tuning-v1
			Active = 0.1, -- tuning-v1
			Recovery = { 0.2, 0.2, 0.35 }, -- finisher 0.5 -> 0.35 (spam flow, 3.12)
		},
	},

	EarthBreaker = {
		Damage = 40, -- doc
		ChargeSeconds = 1.2, -- doc: hold this long; released earlier = cancelled, full damage at 1.2 s
		Radius = 8, -- doc
		Recovery = 0.6, -- doc
		Windup = 0.15, -- tuning-v1 (after release, before the slam)
		Active = 0.1, -- tuning-v1
		Cooldown = 2, -- tuning-v1
		KnockdownSeconds = 1.5, -- tuning-v1: "knocks down everyone around"
		LeapDistance = 15, -- doc (Leap only)
		LeapHeight = 5, -- tuning-v1
		LeapSeconds = 0.5, -- tuning-v1 (windup = leap time in the Leap version)
	},

	Guard = {
		X = { ArcDegrees = 120, RaiseSeconds = 0.15, MoveSpeedMultiplier = 0.3 }, -- doc
		Wall = { ArcDegrees = 180, RaiseSeconds = 0.3, MoveSpeedMultiplier = 0.2 }, -- doc
		DamageMultiplier = 0, -- doc: blocks 100% in the arc
		ParryWindowSeconds = 0.3, -- doc
		ParryStunSeconds = 1, -- doc
		ParryKnockbackStuds = 6, -- doc
		ParryKnockbackSeconds = 0.2, -- tuning-v1
	},

	Hook = {
		ShortRange = 3, -- doc ("about 3")
		LongRange = 12, -- doc
		Cooldown = 10, -- doc
		HoldSeconds = 2, -- doc: lifted for up to 2 s
		Windup = 0.3, -- tuning-v1
		Active = 0.1, -- tuning-v1
		Recovery = 0.3, -- tuning-v1
		LiftHeight = 3, -- tuning-v1: studs above its normal standing height while lifted
		HoldDistance = 3, -- tuning-v1: studs in front of the tank while lifted
		-- Orel 12-04 ("the Tank's pull is disappointing"): a fast, violent yank instead of a 0.5 s glide
		PullSeconds = 0.24, -- 4A pull / 4B self-pull travel time (was 0.5)
		PullDelay = 0.06, -- hooked, then the yank (was 0.13: the hang read as a stall)
		PullArc = 0.8, -- the pulled target arcs up this many studs mid-pull (was 1.2)
		PullEasePower = 2.2, -- ease-in: slow off the mark, slams into the Tank
		LiftSeconds = 0.45, -- TN5 sample: lifted overhead after the pull, over this long
		SelfPullStopDistance = 3, -- tuning-v1: 4B stops this far from the enemy
		BreakOnHolderDamage = 20, -- tuning-v1: a hit this big on the tank drops the lifted enemy
		MaxCarryDistance = 6, -- tuning-v1: lifted enemy stays within this of where it was held
	},

	Throw = {
		TargetDamage = 20, -- doc: damage to the thrown enemy
		ImpactDamage = 10, -- doc: damage to each enemy it lands on
		Distance = 10, -- tuning-v1
		Height = 4, -- tuning-v1 (arc)
		Seconds = 0.4, -- tuning-v1
		ImpactRadius = 5, -- tuning-v1
		Windup = 0.1, -- tuning-v1
		Recovery = 0.4, -- tuning-v1
	},

	-- Placeholder look (real meshes come from ARI; see Visuals.TemplatePath).
	Visuals = {
		-- If ReplicatedStorage has a Model at this path, it is used for each rod instead of the parts below.
		TemplatePath = { "Assets", "Tank", "Rod" },
		-- The template turned about its up axis when placed: ARI's Rod.rbxmx has the ball at -X (QUINN
		-- 12.03: balls down by the hips, ring up in the fists). 0 for a template exported ball at +X.
		TemplateTurnDegrees = 180,
		RodLength = 5.3, -- assets/char/tank weapon
		RodThickness = 0.3,
		BallDiameter = 1.7, -- assets/char/tank ball
		RingDiameter = 0.8,
		RingThickness = 0.2,
		ChainThickness = 0.15,
		HandChainThickness = 0.32, -- the chain between the fists, thick enough to read on a phone
		RodColor = Color3.fromRGB(45, 40, 50),
		BallColor = Color3.fromRGB(60, 30, 80), -- black-purple
		-- #3A3A44 (DANA tank-visual-v2; QUINN AFTER 5d083cb: still light grey). SmoothPlastic so the colour
		-- renders as set: Metal reflected the sky and read light grey on a dark colour too.
		ChainColor = Color3.fromRGB(58, 58, 68),
		ChainMaterial = Enum.Material.SmoothPlastic,
		HookChainSeconds = 0.4, -- client: how long the visual chain line shows on a hook

		-- The Tank's look sets (Orel 12.03: players swap sets later; the weapon style stays the same).
		-- A set recolours each rod's head glow (HeadAura) and emissive tint (RodLook). The player's
		-- SetAttribute picks one (Studio: "/dbg skill tankset <id>"); unknown or missing = DefaultSet.
		SetAttribute = "TankSet",
		ColorwayAttribute = "ArmorColorway", -- wins over TankSet when set (same names, any case)
		DefaultSet = "Void",
		Sets = {
			Molten = Color3.fromHex("FF2A10"),
			Void = Color3.fromHex("8A2BFF"),
			Blood = Color3.fromHex("FF1A2E"),
		} :: { [string]: Color3 },
		-- Assets.Tank.BodyLook (ARI's SurfaceAppearance) is cloned into every body MeshPart of the rig
		BodyLookPath = { "Assets", "Tank", "BodyLook" },

		-- Where the weapons sit (Orel: BEHIND THE BACK). Offsets are in the torso's own space
		-- (+X right, +Y up, +Z = backwards), Roll turns the rod in the back plane (0 = horizontal,
		-- ball end pointing +X). ARI's numbers drop in here.
		Mount = {
			Attach = "UpperTorso", -- falls back to "Torso" on R6 characters
			-- Rods crossed in an X on the back, balls up behind the shoulders, rings low.
			-- Balls 0.2 further back and 5 deg further out than before, clear of the head (QUINN 17.11).
			RodRight = { Offset = Vector3.new(0, 0.2, 1.05), RollDegrees = 45 },
			RodLeft = { Offset = Vector3.new(0, 0.2, 1.25), RollDegrees = 135 }, -- a bit further back: no clipping at the cross
			-- Chain across the lower back, between the two grip rings.
			Chain = { Offset = Vector3.new(0, -1.75, 1.15), RollDegrees = 0, Length = 3.8 },
		},

		-- IN COMBAT (ARI's v2 clips, docs/art/tank-anims/attach-spec.md): one rod in each fist, on the
		-- rigged visual's hand Bones (plain R15: the hand parts). Grip = the rod's grip centre on the
		-- hand, +Y toward the ball (the ball end leaves the fist forward and down at rest). Every
		-- clip assumes exactly these numbers.
		Hands = {
			Right = {
				Bone = "RightHand",
				Grip = CFrame.new(
					0,
					0.394,
					0,
					0.9929,
					0.1145,
					-0.0328,
					-0.1019,
					0.6741,
					-0.7315,
					-0.0617,
					0.7297,
					0.681
				),
			},
			Left = {
				Bone = "LeftHand",
				Grip = CFrame.new(0, 0.394, 0, 0.9929, -0.1145, 0.0328, 0.1019, 0.6741, -0.7315, 0.0617, 0.7297, 0.681),
			},
		},
		-- The grip centre sits this far from the rod's middle toward the ring end (the ball centre is
		-- 3.425 from the grip: 5.3 / 2 - 1.7 / 2 + 1.625).
		GripFromCentre = 1.625,
		-- The template rod's grip (ring) point when its mesh part has no "Grip" Attachment: this far from
		-- the part's centre, on the ball axis, opposite the "BallGlow" Attachment
		-- (assets/char/tank/char_tank_rod_bounds.json: grip_centre_x -2.225 - centre -0.1884).
		TemplateGripFromPart = 2.0366,
		-- true only for an old Rod.rbxmx whose BallGlow / Grip were authored with the ball at +X (the
		-- mesh's ball is at -X in Roblox). ARI's d4ebbc5 file has them on the real ends: false.
		TemplateAttachmentsMirrored = false,
		-- In the hands the chain hangs between the two rings (a visible rope of this length: slack,
		-- or taut when the fists are 3.8+ apart). The back's straight chain part hides meanwhile.
		HandChainLength = 3.8,
		-- Rods go back on the back this long after the last attack / guard / skill.
		SheathSeconds = 5,
		ArmedAttribute = "WeaponDrawn", -- on the character while the rods are in the hands (clients pick clips)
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

deepFreeze(TankKitConfig)

return TankKitConfig
