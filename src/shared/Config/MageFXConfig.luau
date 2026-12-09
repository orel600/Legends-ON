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
	AheadStuds: number?, -- where the target goes before the server reports it (default FallbackTargetStuds)
}

local MageFXConfig = {
	Enabled = true, -- the rune rebuild (MageRune, 12-09): every picked move in real Roblox systems

	-- action id -> move. A move plays only when every sheet of its layers has an uploaded image id
	-- (MageFXData); until then the old look stays (no move is ever left without an effect).
	-- MageWall / MageCollapse are charged: their clip (and the cast) starts at the release's Windup
	-- marker (ARI's clip seconds / 1.2), so From skips the sample's charge part.
	Moves = {
		MageCombo1 = { Key = "MG1", From = 0, To = 1.15, Sync = 0.75 } :: Move,
		MageCombo2 = { Key = "MG1", From = 1.15, Sync = 1.3 } :: Move,
		MageWall = { Key = "MG2", From = 0.8, Sync = 1.1, Target = "Wall", Hold = { 1.4, 2.15 } } :: Move,
		MageCold = { Key = "MG3", Sync = 0.7, Target = "Cold", AfterRate = 0.7, AheadStuds = 20 } :: Move, -- MageKitConfig Cold.Range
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

	-- Billboards. Size and offsets come from the render (MageFXData StudsPerPx at the anchor's depth).
	-- StudsScale: game studs per sample unit (the sample Mage is 5.5 units tall, the R15 hero ~5.2 studs).
	StudsScale = 0.95,
	-- Pull each billboard this many studs toward the camera (resized to look the same), so the floor in
	-- front of the caster does not hide the circles at her feet.
	Nearer = 4,
	MaxDistance = 160,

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
	-- strike; ids from its anim-ids.json). When one of them plays the move, it carries the body (turns,
	-- lift, crouch) and MageFX only adds its root path (MageFXData Root, from root/<clip>.json, at the
	-- clip's own time: the local player's HumanoidRootPart is moved along it) and its hide frames (MG5).
	-- Until a clip is wired to the action, the sample motion above runs on the visual instead.
	Clip = {
		MoveRoot = true,
		RootScale = 1,
		Ids = {
			MG1 = 88846120898515,
			MG2 = 90986888393966, -- rig-animator polish 12-09
			MG3 = 98548010326557,
			MG4 = 83717105504939,
			MG5 = 134286837933670, -- rig-animator polish 12-09
			MG6 = 87473682461246, -- rig-animator polish 12-09
			MG7 = 71981738261251, -- rig-animator polish 12-09
			MG8 = 95184129221988, -- rig-animator polish 12-09
		} :: { [string]: number },
	},
	-- Afterimages: white ghosts of the real character (motion.js ghosts, pl.core) every Spacing seconds.
	Ghosts = { Enabled = true, Spacing = 0.04, Gain = 1.4, Fade = 0.2, Color = Color3.new(1, 1, 1) },

	-- Screen: the sample's grade per frame (contrast / brightness / saturation), its two invert frames on
	-- big hits (ColorCorrection Contrast below -1 inverts the picture), camera punch and shake. Only for the
	-- local player when involved or within Range.
	Post = { Enabled = true, Range = 45, Gain = 1 },
	-- the Tank's TN4 filter (QUINN 12-04: Contrast -2 showed as a 1-frame jump to a purple scene)
	Invert = { Contrast = 1, Brightness = 0.35, Saturation = -1 },
	Camera = { Range = 35, KickBig = 0.55, KickSmall = 0.25, ZoomBig = 0.11, ZoomSmall = 0.05, Decay = 9 },
	Light = { Enabled = true, Color = Color3.fromHex("BFEAFF"), Brightness = 4, Range = 16, Seconds = 0.35 },

	-- Sounds (rebuild 12-09, sfx-designer, art/audio/mage-rune): recorded stone, ice, glass, robe and staff
	-- layers lead, the picked take (art/audio/picked-attacks) sits under them as the magic bed. The wind-up at
	-- each cast (each combo step), a hit at every HitAt (sample seconds; MG1: one per combo step). Ids:
	-- LegendsOn group audio (art/audio/mage-rune/audio_ids.json).
	Sounds = {
		MG1 = { Windup = 131198781643014, Hit = 100702514774981, HitAt = { 0.75, 1.3 } }, -- mg1-windup, mg1-hit (realistic 12-09)
		MG2 = { Windup = 107414953620023, Hit = 115798164964199, HitAt = { 1.1 } }, -- mg2-windup, mg2-hit (realistic 12-09)
		MG3 = { Windup = 100678264245668, Hit = 83750760710203, HitAt = { 0.7 } }, -- mg3-windup, mg3-hit (realistic 12-09)
		MG4 = { Windup = 97204681221342, Hit = 111514899976720, HitAt = { 1.4 } }, -- mg4-windup, mg4-hit (realistic 12-09)
		MG5 = { Windup = 138271467933116, Hit = 96365095822656, HitAt = { 0.87 } }, -- mg5-windup, mg5-hit (realistic 12-09)
		MG6 = { Windup = 93835395421966, Hit = 118179591528997, HitAt = { 1.77 } }, -- mg6-windup, mg6-hit (realistic 12-09)
		MG7 = { Windup = 135847451632583, Hit = 122123503316137, HitAt = { 3.0 } }, -- mg7-windup, mg7-hit (realistic 12-09)
		MG8 = { Windup = 125957398118947, Hit = 93068248620988, HitAt = { 1.7 } }, -- mg8-windup, mg8-hit (realistic 12-09)
		MG9 = { Windup = 129726040210094, Hit = 73673295893442, HitAt = { 3.77 } }, -- mg9-windup, mg9-hit (realistic 12-09)
	} :: { [string]: { Windup: number, Hit: number, HitAt: { number } } },
	SoundVolume = 0.9,
	-- per move, on top of SoundVolume (the rebuilt set is mastered to one loudness: none needed)
	SoundGains = {} :: { [string]: number },
	SoundRange = 80,

	-- The rebuild in real Roblox systems (MageRune, 12-09): the sample's style A drawn every frame from pools of
	-- letters, circles, beams, stone and particles, instead of the rendered sheets. Ids: LegendsOn group
	-- uploads (creative-work/mage-vfx: tex_m.py, meshes/make.py; the Tank's toon meshes and particle sprites).
	Rune = {
		Ice = Color3.fromHex("BFEFFF"), -- the frost main through the look-2 band (hue x 1.25)
		Hot = Color3.fromHex("F2FBFF"),
		Dark = Color3.fromHex("04060A"),
		Stone = Color3.fromHex("1A1B22"),
		Smoke = Color3.fromHex("06080E"),
		Tex = {
			Glyphs = 129738677867275, -- Frank Ruhl Libre Black atlas, 8 x 8 cells of 128 px, white mask
			Seal = 77936092068142, -- the 3 circle images, look-2 bands baked in
			Sigil = 100979585657154,
			Radiant = 137442684675364,
			RingHot = 105310747998820, -- 2 x 2 band levels
			RingMain = 101552491025384,
			BeamMain = 132023537944717,
			BeamHot = 120594090777949,
			Trail = 118091735298392,
			Glow = 139923328975046,
			Flash1 = 139923328975046, -- a single soft flash (the write-in edge, the bar pulses)
			CoreRim = 87787334386203,
			Flash = 137627579745205, -- Tank flash, 4 x 4 flipbook
			Smoke = 98880486495032, -- Tank smoke, 4 x 4
			Ember = 95424856817827, -- Tank ember dot
			Shard = 128040218534476, -- Warrior shard, 4 x 4 random
			Star = 124014783224539, -- Warrior star, 4 x 4
		} :: { [string]: number },
		CirclePx = 1024,
		RingPx = 1024,
		-- Size = the mesh's size at unit scale (sample units): Slab = CylinderGeometry(.55, .85, 1, 5), Rock = icosahedron r 1
		Meshes = {
			Slab = { Id = "rbxassetid://135998377361882", Size = Vector3.new(1.538, 1, 1.617), Lift = 0 },
			Rock = { Id = "rbxassetid://88601803613595", Size = Vector3.new(1.789, 2, 1.701), Lift = 0 },
		} :: { [string]: { Id: string, Size: Vector3, Lift: number } },
		Toon = {
			Crown = { Id = "rbxassetid://109245243567376", Size = Vector3.new(2.453, 1.274, 2.492), Lift = 0.5 },
			Cup = { Id = "rbxassetid://82243583501585", Size = Vector3.new(3.619, 0.466, 3.861), Lift = 0.5 },
			Ring = { Id = "rbxassetid://111244641531344", Size = Vector3.new(2.256, 0.06, 2.256), Lift = 0 },
			Spikes = { Id = "rbxassetid://86517536393153", Size = Vector3.new(1.766, 1.031, 1.943), Lift = 0.5 },
		} :: { [string]: { Id: string, Size: Vector3, Lift: number } },
		-- the sample's anchors per move (tools/mage-render/jobs.json): caster / target floor points, forward, split
		Anchors = {
			MG1 = { caster = Vector3.new(-4, 0, 0), fwd = Vector3.new(1, 0, 0) },
			MG2 = {
				caster = Vector3.new(-4, 0, 0),
				target = Vector3.new(2.4, 0, 0),
				fwd = Vector3.new(1, 0, 0),
				split = 3.4,
			},
			MG3 = {
				caster = Vector3.new(-4, 0, 0),
				target = Vector3.new(4.4, 0, 0),
				fwd = Vector3.new(1, 0, 0),
				split = 3.4,
			},
			MG4 = { caster = Vector3.new(-4, 0, 0), fwd = Vector3.new(1, 0, 0) },
			MG5 = {
				caster = Vector3.new(3.4, 0, 0),
				target = Vector3.new(-6.6, 0, 0),
				fwd = Vector3.new(-1, 0, 0),
				split = 4,
			},
			MG6 = {
				caster = Vector3.new(-4, 0, 0),
				target = Vector3.new(4.6, 0, 0),
				fwd = Vector3.new(1, 0, 0),
				split = 3.4,
			},
			MG7 = {
				caster = Vector3.new(-4, 0, 0),
				target = Vector3.new(4.4, 0, 0),
				fwd = Vector3.new(1, 0, 0),
				split = 3.4,
			},
			MG8 = {
				caster = Vector3.new(-4, 0, 0),
				target = Vector3.new(4.6, 0, 0),
				fwd = Vector3.new(1, 0, 0),
				split = 3.4,
			},
			MG9 = {
				caster = Vector3.new(-4, 0, 0),
				target = Vector3.new(4.6, 0, 0),
				fwd = Vector3.new(1, 0, 0),
				split = 3.4,
			},
		} :: { [string]: { caster: Vector3, target: Vector3?, fwd: Vector3, split: number? } },
		BeamLight = 0.35,
		BeamBrightness = 1.5,
		SphereAlpha = 0.8,
		RimBrightness = 2,
		CoreScale = 1,
		GlowBrightness = 1.5,
		FlareBrightness = 1.5, -- extra SurfaceGui brightness per unit of a letter's alpha past 1 (a flare)
		CircleBrightness = 1.3,
		CircleGlow = 1,
		RingBrightness = 1.4,
		SparkLight = 0.6,
		SparkBrightness = 2,
		Gravity = 9.3, -- studs/s2 on the stone chips (the sample's 9.8 units)
		LowParticleScale = 0.5,
		MaxHighlights = 6,
		ToonCoreFill = 0.35,
	},

	-- graphics tiers (SavedQualityLevel; Automatic: phones count as AutomaticPhone). Low: no ghosts, no
	-- light, no grade (the sheets always play: they are the effect).
	AutomaticQuality = 6,
	AutomaticQualityPhone = 3,
	LowQualityMax = 3,
}

return MageFXConfig
