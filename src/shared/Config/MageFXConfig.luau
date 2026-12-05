--!strict
-- The Mage's attack effects: Orel + Nir's picks 4.12.2026, MG1-MG8 style A, MG9 A, set frost, attack look
-- "anime" = neon toon (picks section 13). Played 1:1 from the samples: every layer is the sample's own
-- drawing code (art/vfx/class-preview-3d, mage.js + engine.js + motion.js) rendered frame by frame from a
-- game-style chase camera into transparent flipbook sheets (tools/mage-render). The sheets, anchors and the
-- sample's body motion are generated into MageFXData; the numbers you tune are here. Logic:
-- src/client/VFX/MageFX.luau. Client only, cosmetic.
--
-- TIMING (Orel 4.12: "motions longer and more natural"; the clips may be slower than the sample): each
-- move has a sync hit (a time in the sample). The sample runs from the cast up to that hit stretched or
-- squeezed to land on the game's strike: the clip's "Hit" marker (or its strike phase), else the server's
-- ActionState "Active" (+ SyncDelay for the delayed areas). After the strike it plays at the sample's own
-- pace, and so do the sounds and the body motion.

export type Move = {
	Key: string, -- MageFXData key (MG1...)
	From: number?, -- sample seconds: play only this part (the combo steps share MG1)
	To: number?,
	Sync: number, -- the sample time that lands on the strike
	SyncDelay: number?, -- seconds after the strike (an area that lands later: the meteor, the well)
	Target: string?, -- where the target layer goes: "Hit" | "Area" | "Wall" | "Cold" | "Arrival" | "Aim"
	CasterFixed: boolean?, -- the caster layer stays where the cast began (the blink's departure)
	Hold: { number }?, -- {from, to} sample seconds looped while the wall stands, then the rest plays
	AfterRate: number?, -- the pace after the strike (default AfterStrikeRate)
}

local MageFXConfig = {
	Enabled = true, -- on for the 1:1 gate run (MAX 12-05: QUINN tests what would merge)

	-- action id -> move. A move plays only when every sheet of its layers has an uploaded image id
	-- (MageFXData); until then the old look stays (no move is ever left without an effect).
	-- MageWall / MageCollapse are charged: their clip (and the cast) starts at the release's Windup
	-- marker (ARI's clip seconds / 1.2), so From skips the sample's charge part.
	Moves = {
		MageCombo1 = { Key = "MG1", From = 0, To = 1.15, Sync = 0.75 } :: Move,
		MageCombo2 = { Key = "MG1", From = 1.15, Sync = 1.3 } :: Move,
		MageWall = { Key = "MG2", From = 0.8, Sync = 1.1, Target = "Wall", Hold = { 1.4, 2.15 } } :: Move,
		MageCold = { Key = "MG3", Sync = 0.7, Target = "Cold", AfterRate = 0.7 } :: Move,
		MageCollapse = { Key = "MG4", From = 1.14, Sync = 1.4 } :: Move,
		MageBlink = { Key = "MG5", Sync = 0.62, Target = "Arrival", CasterFixed = true } :: Move,
		ClassMageMissiles = { Key = "MG6", Sync = 0.95, Target = "Hit" } :: Move,
		ClassMageWell = { Key = "MG7", Sync = 0.75, SyncDelay = 0.3, Target = "Area", AfterRate = 0.7 } :: Move,
		ClassMageMeteor = { Key = "MG8", Sync = 1.7, SyncDelay = 1.0, Target = "Area" } :: Move,
		-- MG9 Rune Prison: a pickable L15 skill (ClassSkillConfig, coordinator 12-05; kit A keeps 5 buttons)
		ClassMagePrison = { Key = "MG9", Sync = 1.0, Target = "Area" } :: Move,
	} :: { [string]: Move },

	-- After the strike the effect plays at this pace (sample seconds per second). ARI's clips are 20%
	-- slower than the sample (Orel 4.12: longer, more natural), so the effects follow them: 1 / 1.2. The
	-- hero effects (MG3 cold burst, MG7 well) get more screen time (AfterRate on the move).
	AfterStrikeRate = 1 / 1.2,

	-- The sample's target sits this far ahead of the caster (studs) when the game has no point yet.
	FallbackTargetStuds = 8.6,
	-- No strike seen this long after the expected one (a lost marker, an odd state): the cast strikes anyway.
	StrikeTimeoutSeconds = 1.0,

	-- Set colour -> tint on the sheets (they are rendered in frost, cold white: white = no change).
	ColorwayAttribute = "ArmorColorway",
	DefaultColorway = "frost",
	Tints = {
		frost = Color3.new(1, 1, 1),
		amethyst = Color3.fromHex("C77DFF"),
		astral = Color3.fromHex("6B9BFF"),
		eclipse = Color3.fromHex("FF5A6E"),
	} :: { [string]: Color3 },

	-- Panels (world-locked, MageFX newLayer). Size and offsets come from the render (MageFXData StudsPerPx,
	-- sample units per sheet pixel). StudsScale: game studs per sample unit (the sample Mage is 5.5 units
	-- tall, the R15 hero ~5.2 studs).
	StudsScale = 0.95,
	Panel = {
		Brightness = 1.5, -- SurfaceGui brightness (QUINN 4baf340: 2.5 x Stack 2 washed the pale frost to a white blob)
		Stack = 1, -- copies of each picture layered per face (alpha builds up: 1 - (1 - a)^Stack)
		BlendPower = 1, -- side / back panels fade by cos^2 of the view angle to the power of this
		GroundLift = 0.12, -- studs above the floor
		GroundFlipX = false, -- QA: if the floor rings show mirrored, flip here (no re-render)
		GroundFlipY = false,
	},
	MaxDistance = 160,
	-- the local Mage's sheets are fetched in the background in batches of PreloadBatch, this order first
	PreloadOrder = { "MG1", "MG2", "MG3", "MG4", "MG5", "MG6", "MG7", "MG8", "MG9" },
	PreloadBatch = 4,

	-- Body motion from the sample (levitation, glides, spins, lean): on the Mage visual's root weld, local to
	-- every client. MotionScale scales the offsets (1 = the sample). PlainR15: also move a plain R15 hero
	-- (Root / Waist joints) when the Mage visual is off.
	Motion = {
		Enabled = true,
		MotionScale = 1,
		LeanGain = 1,
		SampleHeight = 5.5,
		CrouchDrop = 0.13,
		PlainR15 = false,
	},
	-- ARI's natural-pass clips (art/char/sample_moves, 20% slower than the sample, Hit markers on every
	-- strike; ids in AnimationConfig.AssetIds). When one of them plays the move, it carries the body (turns,
	-- lift, crouch) and MageFX only adds its root path (MageFXData Root, from root/<clip>.json, at the
	-- clip's own time: the local player's HumanoidRootPart is moved along it) and its hide frames (MG5).
	-- Until a clip is wired to the action, the sample motion above runs on the visual instead.
	Clip = {
		MoveRoot = true,
		RootScale = 1,
		-- the clip is AnimationConfig.AssetIds[Prefix .. "MGn"] (matched by the Animation's name or id; the
		-- ids live only there, so a re-export never leaves a stale copy here)
		Prefix = "Mage_",
	},
	-- Afterimages: white ghosts of the real character (motion.js ghosts, pl.core) every Spacing seconds.
	Ghosts = { Enabled = true, Spacing = 0.04, Gain = 1.4, Fade = 0.2, Color = Color3.new(1, 1, 1) },

	-- Screen: the sample's grade per frame (contrast / brightness / saturation), its two invert frames on
	-- big hits (ColorCorrection Contrast below -1 inverts the picture), camera punch and shake. Only for the
	-- local player when involved or within Range.
	Post = { Enabled = true, Range = 45, Gain = 1 },
	-- the Tank's TN4 filter (QUINN 12-04: Contrast -2 showed as a 1-frame jump to a purple scene)
	Invert = { Contrast = 1, Brightness = 0.35, Saturation = -1 },
	-- moves whose recorded sample video has no invert frame (QUINN 12-05: MG9's picked clip shows none)
	InvertOff = { MG9 = true } :: { [string]: boolean },
	Camera = { Range = 35, KickBig = 0.55, KickSmall = 0.25, ZoomBig = 0.11, ZoomSmall = 0.05, Decay = 9 },
	Light = { Enabled = true, Color = Color3.fromHex("BFEAFF"), Brightness = 4, Range = 16, Seconds = 0.35 },

	-- Picked sounds (art/audio/picked-attacks, decisions in /mnt/project-files/sfx-picked/final): the
	-- wind-up at each cast (each combo step), a hit at every HitAt (sample seconds; MG1: one per combo
	-- step, same sound and volume). Ids: LegendsOn group audio (art/import/mage-fx-ids.json).
	Sounds = {
		MG1 = { Windup = 99490359013266, Hit = 114269470231156, HitAt = { 0.75, 1.3 } }, -- MG1_windup_v3, MG1_hit_v3
		MG2 = { Windup = 135808766132025, Hit = 113433633628407, HitAt = { 1.1 } }, -- MG2_windup_v1, MG2_hit_v3
		MG3 = { Windup = 106269236835758, Hit = 99275828221215, HitAt = { 0.7 } }, -- MG3_windup_v2, MG3_hit_v1
		MG4 = { Windup = 100757868148964, Hit = 127477280725959, HitAt = { 1.4 } }, -- MG4_windup_v3, MG4_hit_v1
		MG5 = { Windup = 117179457627915, Hit = 106366219746143, HitAt = { 0.87 } }, -- MG5_windup_v1, MG5_hit_v2
		MG6 = { Windup = 109170592770769, Hit = 139527204117557, HitAt = { 1.77 } }, -- MG6_windup_v3, MG6_hit_v1
		MG7 = { Windup = 87735886763787, Hit = 137334356393316, HitAt = { 3.0 } }, -- MG7_windup_v2, MG7_hit_v1
		MG8 = { Windup = 100462309520448, Hit = 117756360200742, HitAt = { 1.7 } }, -- MG8_windup_v3, MG8_hit_v1
		MG9 = { Windup = 103899033984889, Hit = 99629341739383, HitAt = { 3.77 } }, -- MG9_windup_v2, MG9_hit_v1
	} :: { [string]: { Windup: number, Hit: number, HitAt: { number } } },
	SoundVolume = 0.9,
	-- per move, on top of SoundVolume (none: every Mage sound now plays at her, unfaded within
	-- SoundFullRange, so the files' own balance is the samples'; MG6's old +8 dB made up for the fade)
	SoundGains = {} :: { [string]: number },
	SoundFullRange = 40, -- studs: no distance fade inside this (Sound.RollOffMinDistance)
	SoundRange = 80,

	-- graphics tiers (SavedQualityLevel; Automatic: phones count as AutomaticPhone). Low: no ghosts, no
	-- light, no grade (the sheets always play: they are the effect).
	AutomaticQuality = 6,
	AutomaticQualityPhone = 3,
	LowQualityMax = 3,
}

return MageFXConfig
