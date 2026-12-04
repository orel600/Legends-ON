--!strict
-- Numbers for the wild creatures' code motion (shared WildMotion, client WildCreatureAnimator).
-- Distances are in rig UNITS (1 = the creature's skeleton height), speeds in units / second, so a
-- pack leader (x1.2) or a bigger look moves the same way. All numbers: tune after a phone look.

local WildMotionConfig = {
	Tag = "WildRig", -- CollectionService tag on a wild creature wearing a CC0 rig (WildService)

	-- Client limits (same budget idea as ZoneMonsterConfig): only the nearest are posed.
	AnimateMaxDistance = 100, -- studs from the camera; farther ones hold their last pose
	AnimateMaxDistanceTouch = 70,
	MaxAnimated = 6, -- nearest creatures posed per frame (wolves come in packs)
	MaxAnimatedTouch = 4,
	FullRateDistance = 22, -- studs: posed every frame inside this (the fight you are in)
	HalfRateDistance = 50, -- every 2nd frame inside this, every 3rd frame beyond (Asta 2.12: ~0.27 ms)
	BoneWaitTries = 40,
	BoneWaitSeconds = 0.25,

	MovingSpeed = 0.5, -- units / s: slower than this is standing
	MovingBlendPerSecond = 7,
	TurnFollowPerSecond = 9, -- how fast the body catches up with the root's turn (bigger = snappier)
	TurnLagMax = 55, -- degrees the body may trail the root
	AttackMinSeconds = 0.4, -- the whole attack never plays faster than this
	DefaultWindupSeconds = 0.4,
	DeathSeconds = 0.75, -- the fall; the corpse fades after it (CorpseFadeDelay)
	HitAt = { Wolf = 0.55, Toad = 0.6, Blob = 0.6, Bird = 0.6 }, -- when the blow lands, as a part of the attack

	Wolf = {
		BreathHz = 0.45,
		TrotSpeed = 2.5, -- below: trot (diagonal pairs)
		GallopSpeed = 7, -- above: gallop
		StrideBase = 0.55, -- ground covered per full cycle = base + perSpeed * speed (clamped)
		StridePerSpeed = 0.22,
		StrideMin = 0.55,
		StrideMax = 2.8,
		TrotDuty = 0.58, -- part of the cycle each foot is on the ground
		GallopDuty = 0.26,
		TrotLift = 0.07,
		GallopLift = 0.11,
		TrotBob = 0.012,
		GallopBob = 0.035,
		GallopRock = 7, -- degrees the body rocks nose up / down
		GallopFlex = 9, -- degrees the spine bunches and stretches
		TurnLean = 0.04, -- degrees of lean per degree / s of turning
		TurnLeanMax = 12,
	},

	Toad = {
		BreathHz = 0.7,
		StrideBase = 0.9, -- ground covered per hop
		StridePerSpeed = 0.28,
		StrideMin = 0.9,
		StrideMax = 2.4,
		GroundPart = 0.38, -- part of each hop with the feet down
		HopHeight = 0.22,
		HopPitch = 9,
		KneeUp = 0, -- > 0 pushes folded knees up (changes the rest pose: keep 0)
		BackFootTravel = 0.35, -- the folded back legs reach less far than the front ones
	},

	Blob = {
		BreathHz = 0.55,
		StrideBase = 0.8,
		StridePerSpeed = 0.2,
		StrideMin = 0.8,
		StrideMax = 3.6,
		GroundPart = 0.3,
		HopHeight = 0.3,
		FullHopSpeed = 6, -- hops reach full height at this speed
		Squash = 0.14,
		Stretch = 0.08,
	},

	-- Swooper (4.12): always in the air. Wing angles in degrees, bob in rig units.
	Bird = {
		StrideBase = 1, -- (cycle bookkeeping only: the beat runs on time, not on ground covered)
		StridePerSpeed = 0,
		StrideMin = 1,
		StrideMax = 1,
		FlapHz = 1.6, -- hovering
		FlapHzMoving = 2.4,
		FlapDegrees = 28,
		FlapDegreesMoving = 38,
		Bob = 0.04,
		BodyPitch = 5, -- nose-up degrees in flight (the rig rests tilted ~40 up: corrected from the skeleton)
		DivePitch = 35, -- extra nose-down at the bottom of the dive
		FoldUp = 25, -- the dive sweeps the wings up and back...
		FoldDown = 40, -- ...and folds the outer wing
		DiveSweep = 40, -- ...and swings the whole wing back towards the tail (Asta 4.12: the fold alone was hard to see)
		LegsBack = 20, -- legs trail on the move
		BankPerTurn = 0.08, -- degrees of roll per degree / s of turning
		BankMax = 25,
		DeathDrop = 1.5, -- units it falls when it dies, used only when no ground is found below it
		DeathGroundGap = 1.1, -- studs above the ground for the fallen pose's lowest bone (Asta 4.12: the mesh hangs ~0.55 below
		-- the jaw bone, and the bone lands ~0.25 under the solved spot; 1.1 keeps the head just on the ground)
	},
}

return WildMotionConfig
