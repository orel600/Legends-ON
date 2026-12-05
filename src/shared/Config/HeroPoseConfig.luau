--!strict
-- How a hero on the PLAIN R15 avatar (no rigged visual, e.g. Nir's test place) holds its weapon and
-- swings it. Client only, purely visual (HeroPose writes the joints' Transform after the stock
-- animations each frame). Rigged visuals use AnimationConfig clips and are skipped.
--
-- A pose = joint -> degrees (CFrame.Angles X, Y, Z in the joint's frame, all R15 joints are axis
-- aligned with the torso at rest):
--   Shoulder / Elbow X+ = the arm / forearm swings FORWARD and up (90 = straight ahead).
--   RightShoulder Z+ / LeftShoulder Z- = the arm lifts OUT to the side.
--   Shoulder Y = turns the arm around its own length.
--   Wrist X- = the blade tips forward / down (a chop), X+ = back.
--   Waist Y+ = the chest turns LEFT, Y- = RIGHT (seen from behind). Waist X+ = leans back, X- = bows.
--   Root = the hips (LowerTorso): Y+ turns them LEFT, X- tips the whole body forward.
--   Hip X+ = the thigh swings FORWARD (a step), Knee X- = the knee bends; RightHip Z+ / LeftHip Z- = out.
-- A joint the pose leaves out goes to the kit's Hold value (or the stock animation if Hold has none).
--
-- An attack plays Windup (over the action's windup), Strike (over its active time, at least
-- StrikeMinSeconds: the fast slash), Follow (the follow-through, FollowSeconds) and then eases back to
-- Hold over the recovery. Mirror = true: every EVEN combo step is played by the other arm (Right <->
-- Left joints swapped, Y and Z negated), for the two-handed kits (twin blades, fists).

export type Pose = { [string]: Vector3 }
export type Swing = { Windup: Pose, Strike: Pose, Follow: Pose, Mirror: boolean? }
export type KitPoses = {
	Hold: Pose, -- the arms' carry pose at rest / walking (the weapon held in front, readable)
	HoldStates: { [string]: Pose }?, -- ActionState -> pose while it lasts (Charging, Guarding)
	Swings: { [string]: Swing }, -- by name
	Actions: { { Pattern: string, Swing: string } }, -- first actionId match wins (Lua patterns)
	Default: string, -- the swing for any other action of this kit (skills, weapon skills)
	Finisher: string?, -- the swing for a combo's LAST step (an action with a step number and no ComboNext)
}

local V = Vector3.new

local HeroPoseConfig = {
	Enabled = true,
	StrikeMinSeconds = 0.09, -- a strike never plays faster than this (the eye must catch the arc)
	-- Impact moment (combat feel 2.12, Asta 3): the server's Hit lands at the END of the windup, while
	-- the blade is still raised, so the freeze / flash / sound read as a longer windup. Clients hold
	-- them until the blade is this far through its strike, capped at ImpactMaxDelay seconds.
	ImpactAt = 0.5, -- mid-cut: the blade bites (0.7 read as a stop at the END of the cut, Asta 3 on v121)
	ImpactMaxDelay = 0.15,
	FollowSeconds = 0.12, -- strike pose -> follow-through pose
	RecoverMinSeconds = 0.18, -- follow-through -> hold, at least this long
	ReturnSeconds = 0.2, -- into / out of a held state (charge, guard)
	SpawnBlendSeconds = 0.25, -- the hold eases in on spawn
	-- Leg and hip poses (Root / Hip / Knee) only while standing: moving faster than LegsStillSpeed
	-- (studs/s, flat) hands the legs back to the walk over LegsBlendSeconds (Asta 3 on #209: a held
	-- lunge while running slid the feet).
	LegsStillSpeed = 3,
	LegsBlendSeconds = 0.12,

	-- Dashes / blinks move the body, not the arms (the kit's Escape binding is skipped too).
	SkipPatterns = { "Dash$", "Blink$", "Escape$" },

	-- Gathering (GatherFx): the kit weapon hides, the axe / pickaxe sits in the right hand and both
	-- hands swing it. Windup plays over the swing's windup minus GatherStrikeSeconds, the strike lands
	-- as the server's hit arrives, the pose holds GatherImpactHold, then Follow and an ease back to Hold.
	-- From Kat's research (3.12, USFS hand-tool manual, timber fallers, GDQuest attack juice): the axe
	-- winds up straight over the head with both hands and cuts in at about 45 degrees, alternating
	-- left and right like a felling notch (GatherAlternate flips every second swing's twist); the pick
	-- is a bigger overhead arc than real life (readable on a phone) with a deep bow at the waist; a
	-- short hit pause and eased motion, never linear.
	-- How the tool points: it runs out of the fist along the thumb, so its angle above "straight ahead"
	-- is roughly Shoulder X + Elbow X + Wrist X (body bow aside). Wind-ups sum to ~130 (the head up and
	-- behind the head), strikes to ~45 (the blade still moving forward into the trunk, edge on).
	-- Both shoulders lean in (Z toward the middle) so the left hand sits by the handle.
	-- Twists stay small: a big one sent the alternate swing past the trunk (Asta 3 on #174).
	-- Real clips (Moon Animator 2 by Orel's team, 4.12, R15, built for GatherFx's hold-in-hand weld):
	-- one clip = one swing of ClipSeconds with the tool's hit at ClipHitAt, sped so the hit lands when the
	-- server's does. Tree alternates its two clips (a felling notch). The OWN client plays them on its
	-- Humanoid's Animator (they replicate; CharacterAnimator mirrors them onto rigged visuals); every
	-- client's HeroPose stands aside meanwhile. No id = the code swing below, as before.
	GatherClips = {
		Tree = { 79582764596740, 74605520879733 }, -- GatherChopL, GatherChopR
		Rock = { 100630269421750 }, -- GatherMine
	} :: { [string]: { number } },
	GatherClipSeconds = 0.45,
	GatherClipHitAt = 0.28,
	GatherStrikeSeconds = 0.12,
	GatherImpactHold = 0.05,
	GatherAlternate = { Tree = true, Rock = false },
	Gather = {
		Tree = {
			Windup = { -- both hands high over the head, the axe head up behind it
				RightShoulder = V(165, 0, -10),
				RightElbow = V(30, 0, 0),
				RightWrist = V(-65, 0, 0),
				LeftShoulder = V(160, 0, 18),
				LeftElbow = V(40, 0, 0),
				Waist = V(10, -10, 0),
			},
			Strike = { -- dropped into the trunk at shoulder height, cutting in from a little to the side
				RightShoulder = V(95, 8, -18),
				RightElbow = V(10, 0, 0),
				RightWrist = V(-60, 0, 0),
				LeftShoulder = V(90, 0, 24),
				LeftElbow = V(22, 0, 0),
				Waist = V(-10, 12, 0),
			},
			Follow = {
				RightShoulder = V(82, 10, -18),
				RightElbow = V(12, 0, 0),
				RightWrist = V(-68, 0, 0),
				LeftShoulder = V(78, 0, 24),
				LeftElbow = V(25, 0, 0),
				Waist = V(-14, 14, 0),
			},
		},
		Rock = {
			Windup = { -- a big overhead arc, the pick head up behind the head
				RightShoulder = V(170, 0, -10),
				RightElbow = V(30, 0, 0),
				RightWrist = V(-70, 0, 0),
				LeftShoulder = V(165, 0, 18),
				LeftElbow = V(40, 0, 0),
				Waist = V(15, 0, 0),
			},
			Strike = { -- driven onto the rock's face at chest height, the head stopping at the surface
				RightShoulder = V(80, 0, -18),
				RightElbow = V(5, 0, 0),
				RightWrist = V(-28, 0, 0),
				LeftShoulder = V(76, 0, 24),
				LeftElbow = V(15, 0, 0),
				Waist = V(-16, 0, 0),
			},
			Follow = {
				RightShoulder = V(74, 0, -18),
				RightElbow = V(8, 0, 0),
				RightWrist = V(-32, 0, 0),
				LeftShoulder = V(70, 0, 24),
				LeftElbow = V(18, 0, 0),
				Waist = V(-18, 0, 0),
			},
		},
	} :: { [string]: Swing },

	Kits = {
		-- ── WARRIOR: Stormrend, one hand. Blade up and a little forward at the right hip.
		-- Flat slashes hold the arm out level (Shoulder Z ~85) and swing it with Shoulder Y (- = back,
		-- + = across the front); Wrist X then yaws the blade (measured on the preview tool).
		Warrior = {
			Hold = {
				RightShoulder = V(18, 0, 10),
				RightElbow = V(52, 0, 0),
				RightWrist = V(-12, 0, 0),
			},
			HoldStates = {
				Charging = { -- blade cocked far back to the right, chest turned away
					RightShoulder = V(0, -60, 90),
					RightElbow = V(15, 0, 0),
					RightWrist = V(-60, 0, 0),
					Waist = V(0, -40, 0),
				},
				Guarding = { -- blade upright in front of the face, free arm braced
					RightShoulder = V(80, 0, -10),
					RightElbow = V(70, 0, 0),
					RightWrist = V(-60, 0, 0),
					LeftShoulder = V(70, 0, 10),
					LeftElbow = V(80, 0, 0),
				},
			},
			Swings = {
				-- forehand: high right -> low left across the front
				Slash = {
					Windup = {
						RightShoulder = V(0, -50, 110),
						RightElbow = V(20, 0, 0),
						RightWrist = V(-60, 0, 0),
						Waist = V(0, -30, 0),
					},
					Strike = {
						RightShoulder = V(0, 60, 75),
						RightElbow = V(5, 0, 0),
						RightWrist = V(0, 0, 0),
						Waist = V(0, 30, 0),
					},
					Follow = {
						RightShoulder = V(0, 85, 60),
						RightElbow = V(10, 0, 0),
						RightWrist = V(-45, 0, 0),
						Waist = V(0, 38, 0),
					},
				},
				-- backhand: low left -> high right, the return cut
				Backhand = {
					Windup = {
						RightShoulder = V(0, 90, 70),
						RightElbow = V(10, 0, 0),
						RightWrist = V(-30, 0, 0),
						Waist = V(0, 35, 0),
					},
					Strike = { -- ends below the chin: higher, the crescent crossed the mouth from the front (Asta 2.12, twice)
						RightShoulder = V(0, 30, 68),
						RightElbow = V(5, 0, 0),
						RightWrist = V(-20, 0, 0),
						Waist = V(0, -25, 0),
					},
					Follow = {
						RightShoulder = V(0, 0, 75),
						RightElbow = V(10, 0, 0),
						RightWrist = V(-40, 0, 0),
						Waist = V(0, -32, 0),
					},
				},
				-- the finisher: overhead chop
				Overhead = {
					Windup = {
						RightShoulder = V(175, 0, 15),
						RightElbow = V(50, 0, 0),
						RightWrist = V(25, 0, 0),
						LeftShoulder = V(40, 0, -20),
						Waist = V(15, -10, 0),
					},
					Strike = {
						RightShoulder = V(70, 0, 0),
						RightElbow = V(5, 0, 0),
						RightWrist = V(-70, 0, 0),
						LeftShoulder = V(-20, 0, -15),
						Waist = V(-15, 10, 0),
					},
					Follow = {
						RightShoulder = V(45, 0, 0),
						RightElbow = V(10, 0, 0),
						RightWrist = V(-80, 0, 0),
						Waist = V(-20, 10, 0),
					},
				},
				-- lunge: blade drawn back low at the hip, then driven straight at the target
				Thrust = {
					Windup = {
						RightShoulder = V(-25, 0, 15),
						RightElbow = V(35, 0, 0),
						RightWrist = V(-10, 0, 0),
						LeftShoulder = V(50, 0, -15),
						Waist = V(0, -35, 0),
					},
					Strike = {
						RightShoulder = V(90, 0, 0),
						RightElbow = V(0, 0, 0),
						RightWrist = V(-90, 0, 0),
						LeftShoulder = V(-30, 0, -20),
						Waist = V(-10, 25, 0),
					},
					Follow = {
						RightShoulder = V(85, 0, 0),
						RightElbow = V(5, 0, 0),
						RightWrist = V(-90, 0, 0),
						Waist = V(-10, 20, 0),
					},
				},
				-- the charged release: a full flat sweep from far back right all the way round
				Sweep = {
					Windup = {
						RightShoulder = V(0, -70, 90),
						RightElbow = V(10, 0, 0),
						RightWrist = V(-50, 0, 0),
						Waist = V(0, -45, 0),
					},
					Strike = {
						RightShoulder = V(0, 60, 88),
						RightElbow = V(5, 0, 0),
						RightWrist = V(-30, 0, 0),
						Waist = V(0, 50, 0),
					},
					Follow = {
						RightShoulder = V(0, 80, 85),
						RightElbow = V(10, 0, 0),
						RightWrist = V(-50, 0, 0),
						Waist = V(0, 55, 0),
					},
				},
			},
			Actions = {
				{ Pattern = "^WarriorCombo1$", Swing = "Slash" },
				{ Pattern = "^WarriorCombo2$", Swing = "Backhand" },
				{ Pattern = "^WarriorCombo3$", Swing = "Slash" }, -- (a 4-hit combo; in 3 hits the finisher)
				{ Pattern = "^WarriorSpecial", Swing = "Thrust" },
				{ Pattern = "^WarriorCharge", Swing = "Sweep" },
			},
			Finisher = "Overhead", -- the combo's LAST step (no ComboNext), whatever the combo length
			Default = "Slash",
		},

		-- ── MAGE: Crystal Staff upright in the right hand, crystal above the head.
		Mage = {
			Hold = {
				RightShoulder = V(12, 0, 12),
				RightElbow = V(78, 0, 0),
				RightWrist = V(0, 0, 0),
			},
			HoldStates = {
				Charging = { -- staff raised high, crystal over the head, other hand reaching out
					RightShoulder = V(150, 0, 20),
					RightElbow = V(10, 0, 0),
					RightWrist = V(-70, 0, 0),
					LeftShoulder = V(90, 0, -30),
					LeftElbow = V(20, 0, 0),
					Waist = V(10, 0, 0),
				},
			},
			Swings = {
				-- Nir 3.12: the WHOLE body casts, and the two combo steps differ (no repetition).
				-- Step 1: the staff cast: crystal pulled back with the hips coiled right, then thrust at
				-- the target on a lunge (left foot forward), free hand pushing too.
				Cast = {
					Windup = {
						RightShoulder = V(100, 0, 25),
						RightElbow = V(30, 0, 0),
						RightWrist = V(0, 0, 0),
						LeftShoulder = V(30, 0, -15),
						Waist = V(5, -25, 0),
						Root = V(0, -12, 0),
						LeftHip = V(15, 0, 0),
						LeftKnee = V(-15, 0, 0),
						RightHip = V(-8, 0, 0),
						RightKnee = V(-5, 0, 0),
					},
					Strike = {
						RightShoulder = V(95, 0, 0),
						RightElbow = V(0, 0, 0),
						RightWrist = V(-45, 0, 0),
						LeftShoulder = V(85, 0, -15),
						LeftElbow = V(10, 0, 0),
						Waist = V(-8, 20, 0),
						Root = V(-8, 10, 0),
						LeftHip = V(35, 0, 0),
						LeftKnee = V(-30, 0, 0),
						RightHip = V(-25, 0, 0),
						RightKnee = V(-10, 0, 0),
					},
					Follow = {
						RightShoulder = V(88, 0, 0),
						RightElbow = V(5, 0, 0),
						RightWrist = V(-40, 0, 0),
						LeftShoulder = V(70, 0, -15),
						LeftElbow = V(20, 0, 0),
						Waist = V(-8, 18, 0),
						Root = V(-6, 8, 0),
						LeftHip = V(30, 0, 0),
						LeftKnee = V(-28, 0, 0),
						RightHip = V(-20, 0, 0),
						RightKnee = V(-8, 0, 0),
					},
				},
				-- Step 2: a backhand sweep: staff across the chest to the left with the hips turned left,
				-- then swept out to the right on a step with the RIGHT foot.
				Cast2 = {
					Windup = {
						RightShoulder = V(85, 0, -40),
						RightElbow = V(40, 0, 0),
						RightWrist = V(0, 0, 0),
						LeftShoulder = V(40, 0, -10),
						LeftElbow = V(20, 0, 0),
						Waist = V(0, 35, 0),
						Root = V(0, 15, 0),
						RightHip = V(12, 0, 0),
						RightKnee = V(-15, 0, 0),
						LeftHip = V(-8, 0, 0),
						LeftKnee = V(-5, 0, 0),
					},
					Strike = {
						RightShoulder = V(90, 0, 40),
						RightElbow = V(5, 0, 0),
						RightWrist = V(-30, 0, 0),
						LeftShoulder = V(70, 0, -25),
						LeftElbow = V(15, 0, 0),
						Waist = V(-6, -30, 0),
						Root = V(-6, -12, 0),
						RightHip = V(35, 0, 0),
						RightKnee = V(-30, 0, 0),
						LeftHip = V(-25, 0, 0),
						LeftKnee = V(-10, 0, 0),
					},
					Follow = {
						RightShoulder = V(85, 0, 45),
						RightElbow = V(10, 0, 0),
						RightWrist = V(-35, 0, 0),
						LeftShoulder = V(55, 0, -20),
						LeftElbow = V(20, 0, 0),
						Waist = V(-6, -28, 0),
						Root = V(-5, -10, 0),
						RightHip = V(30, 0, 0),
						RightKnee = V(-28, 0, 0),
						LeftHip = V(-20, 0, 0),
						LeftKnee = V(-8, 0, 0),
					},
				},
				-- big spell (the special, skills): staff high, then slammed forward and down into a wide
				-- stance (front knee bent, back leg out)
				Spell = {
					Windup = {
						RightShoulder = V(165, 0, 15),
						RightElbow = V(10, 0, 0),
						RightWrist = V(-90, 0, 0),
						LeftShoulder = V(120, 0, -35),
						LeftElbow = V(10, 0, 0),
						Waist = V(15, -10, 0),
						Root = V(6, 0, 0),
						LeftHip = V(8, 0, 0),
						LeftKnee = V(-5, 0, 0),
						RightHip = V(-6, 0, 0),
						RightKnee = V(-5, 0, 0),
					},
					Strike = {
						RightShoulder = V(80, 0, 5),
						RightElbow = V(0, 0, 0),
						RightWrist = V(-50, 0, 0),
						LeftShoulder = V(80, 0, -20),
						LeftElbow = V(5, 0, 0),
						Waist = V(-15, 10, 0),
						Root = V(-10, 0, 0),
						LeftHip = V(32, 0, -8),
						LeftKnee = V(-35, 0, 0),
						RightHip = V(-22, 0, 8),
						RightKnee = V(-15, 0, 0),
					},
					Follow = {
						RightShoulder = V(70, 0, 5),
						RightElbow = V(10, 0, 0),
						RightWrist = V(-55, 0, 0),
						LeftShoulder = V(60, 0, -20),
						LeftElbow = V(15, 0, 0),
						Waist = V(-15, 10, 0),
						Root = V(-9, 0, 0),
						LeftHip = V(30, 0, -8),
						LeftKnee = V(-33, 0, 0),
						RightHip = V(-20, 0, 8),
						RightKnee = V(-14, 0, 0),
					},
				},
			},
			Actions = {
				{ Pattern = "^MageCombo2$", Swing = "Cast2" },
				{ Pattern = "^MageCombo", Swing = "Cast" },
			},
			Default = "Spell",
		},

		-- ── ARCHER: bow upright in the LEFT hand. Shooting = side-on stance (chest turned right), bow arm
		-- straight at the target, string hand drawn to the cheek, then flying back on the loose.
		Archer = {
			Hold = {
				LeftShoulder = V(15, 0, -10),
				LeftElbow = V(70, 0, 0),
				LeftWrist = V(0, 0, 0),
			},
			HoldStates = {
				Charging = { -- full draw, held (the Pierce charge)
					LeftShoulder = V(0, -60, -90),
					LeftElbow = V(0, 0, 0),
					LeftWrist = V(0, 90, 0),
					RightShoulder = V(0, 30, 90),
					RightElbow = V(140, 0, 0),
					Waist = V(0, -30, 0),
				},
			},
			Swings = {
				Shot = {
					Windup = { -- drawn to the cheek
						LeftShoulder = V(0, -60, -90),
						LeftElbow = V(0, 0, 0),
						LeftWrist = V(0, 90, 0),
						RightShoulder = V(0, 30, 90),
						RightElbow = V(140, 0, 0),
						Waist = V(0, -30, 0),
					},
					Strike = { -- the loose: the string hand snaps back past the ear
						LeftShoulder = V(0, -62, -90),
						LeftElbow = V(0, 0, 0),
						LeftWrist = V(0, 90, 0),
						RightShoulder = V(0, -25, 95),
						RightElbow = V(40, 0, 0),
						Waist = V(0, -30, 0),
					},
					Follow = {
						LeftShoulder = V(0, -58, -85),
						LeftElbow = V(5, 0, 0),
						LeftWrist = V(0, 90, 0),
						RightShoulder = V(0, -35, 80),
						RightElbow = V(20, 0, 0),
						Waist = V(0, -30, 0),
					},
				},
			},
			Actions = {},
			Default = "Shot",
		},

		-- ── ASSASSIN: two hooked blades, reverse grip, low and ready.
		Assassin = {
			Hold = {
				RightShoulder = V(25, 0, 12),
				RightElbow = V(65, 0, 0),
				LeftShoulder = V(25, 0, -12),
				LeftElbow = V(65, 0, 0),
			},
			HoldStates = {
				Charging = { -- crouched, both blades pulled back to strike
					RightShoulder = V(-10, 0, 25),
					RightElbow = V(100, 0, 0),
					LeftShoulder = V(-10, 0, -25),
					LeftElbow = V(100, 0, 0),
					Waist = V(-20, 0, 0),
				},
			},
			Swings = {
				-- one blade stabs across, the other stays guarding; alternates every step
				Stab = {
					Windup = {
						RightShoulder = V(40, 0, 45),
						RightElbow = V(110, 0, 0),
						LeftShoulder = V(45, 0, -10),
						LeftElbow = V(80, 0, 0),
						Waist = V(0, -25, 0),
					},
					Strike = {
						RightShoulder = V(85, 0, -35),
						RightElbow = V(15, 0, 0),
						LeftShoulder = V(30, 0, -15),
						LeftElbow = V(75, 0, 0),
						Waist = V(0, 30, 0),
					},
					Follow = {
						RightShoulder = V(70, 0, -45),
						RightElbow = V(25, 0, 0),
						LeftShoulder = V(30, 0, -15),
						LeftElbow = V(70, 0, 0),
						Waist = V(0, 35, 0),
					},
					Mirror = true,
				},
				-- both blades driven down in front (backstab, skills)
				Plunge = {
					Windup = {
						RightShoulder = V(160, 0, 20),
						RightElbow = V(40, 0, 0),
						LeftShoulder = V(160, 0, -20),
						LeftElbow = V(40, 0, 0),
						Waist = V(15, 0, 0),
					},
					Strike = {
						RightShoulder = V(55, 0, -5),
						RightElbow = V(10, 0, 0),
						LeftShoulder = V(55, 0, 5),
						LeftElbow = V(10, 0, 0),
						Waist = V(-25, 0, 0),
					},
					Follow = {
						RightShoulder = V(40, 0, -5),
						RightElbow = V(15, 0, 0),
						LeftShoulder = V(40, 0, 5),
						LeftElbow = V(15, 0, 0),
						Waist = V(-25, 0, 0),
					},
				},
			},
			Actions = {
				{ Pattern = "^AssassinStab", Swing = "Stab" },
			},
			Default = "Plunge",
		},

		-- ── TANK: maces stay crossed on the back (Orel's order), so the tank fights with its fists.
		Tank = {
			Hold = {
				RightShoulder = V(35, 0, 10),
				RightElbow = V(80, 0, 0),
				LeftShoulder = V(35, 0, -10),
				LeftElbow = V(80, 0, 0),
			},
			HoldStates = {
				Charging = { -- both fists raised over the head
					RightShoulder = V(170, 0, 15),
					RightElbow = V(40, 0, 0),
					LeftShoulder = V(170, 0, -15),
					LeftElbow = V(40, 0, 0),
					Waist = V(15, 0, 0),
				},
				Guarding = { -- forearms crossed in front of the face
					RightShoulder = V(85, 0, -15),
					RightElbow = V(95, 0, 0),
					LeftShoulder = V(85, 0, 15),
					LeftElbow = V(95, 0, 0),
				},
			},
			Swings = {
				-- heavy hook punch, alternating fists
				Punch = {
					Windup = {
						RightShoulder = V(40, 0, 50),
						RightElbow = V(110, 0, 0),
						Waist = V(0, -35, 0),
					},
					Strike = {
						RightShoulder = V(90, 0, -15),
						RightElbow = V(10, 0, 0),
						LeftShoulder = V(30, 0, -15),
						Waist = V(0, 35, 0),
					},
					Follow = {
						RightShoulder = V(85, 0, -25),
						RightElbow = V(20, 0, 0),
						Waist = V(0, 40, 0),
					},
					Mirror = true,
				},
				-- both fists hammer the ground
				Slam = {
					Windup = {
						RightShoulder = V(175, 0, 20),
						RightElbow = V(30, 0, 0),
						LeftShoulder = V(175, 0, -20),
						LeftElbow = V(30, 0, 0),
						Waist = V(15, 0, 0),
					},
					Strike = {
						RightShoulder = V(45, 0, -5),
						RightElbow = V(0, 0, 0),
						LeftShoulder = V(45, 0, 5),
						LeftElbow = V(0, 0, 0),
						Waist = V(-30, 0, 0),
					},
					Follow = {
						RightShoulder = V(35, 0, -5),
						RightElbow = V(5, 0, 0),
						LeftShoulder = V(35, 0, 5),
						LeftElbow = V(5, 0, 0),
						Waist = V(-30, 0, 0),
					},
				},
			},
			Actions = {
				{ Pattern = "^TankCombo", Swing = "Punch" },
			},
			Default = "Slam",
		},
	} :: { [string]: KitPoses },
}

return HeroPoseConfig
