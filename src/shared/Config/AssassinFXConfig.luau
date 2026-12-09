--!strict
-- The Assassin's attack effects: Orel's and Nir's picks 4.12.2026, AS1-AS7 in style C ("razor glint"),
-- set crimson, in the picked "Neon Toon" look (picks page section 13), rebuilt 12-09 1:1 from the sample's own
-- drawing code (art/vfx/class-preview-3d, assassin.js + engine.js setLook(2)) in real Roblox systems
-- (AssassinRune), with the sample's per-frame grading / camera (AssassinFXGrade) and real-recording sound
-- (art/audio/assassin-rune). Numbers only; the logic is src/client/VFX/AssassinFX.luau. Client only, cosmetic.

export type Wrap = { Main: Color3, Hot: Color3, Core: Color3 }

local AssassinFXConfig = {
	Enabled = true, -- the rebuild in real systems (AssassinRune), 12-09

	-- Colourway -> live colours (blade trails, tip glints). The rune layers are drawn in crimson, the picked set.
	ColorwayAttribute = "ArmorColorway",
	DefaultColorway = "crimson",
	Wraps = {
		crimson = { Main = Color3.fromHex("FF1A2E"), Hot = Color3.fromHex("FF5060"), Core = Color3.fromHex("FFFFFF") },
	} :: { [string]: Wrap },
	Black = Color3.fromHex("030104"),

	-- 1 sample unit = UnitStuds studs (the sample assassin is 5.2 units tall, the rigged one ~6 studs).
	UnitStuds = 1.15,
	MaxDistance = 150,
	-- A move pinned "on the target" with no target in the payload looks for an enemy this far ahead.
	TargetStuds = 14,
	TargetCone = 0.3, -- min dot of (to target) with the forward

	-- Action -> sample move. Each move's clock is synced so the sample's hit lands on the action's
	-- Active state (Windup from the kit / skill). Times below are sample seconds (assassin.js HITS).
	Moves = {
		AssassinStab1 = "AS1",
		AssassinStab2 = "AS1",
		AssassinStab3 = "AS1",
		AssassinStab4 = "AS1",
		AssassinBackstab = "AS2",
		AssassinSmoke = "AS3",
		AssassinDash = "AS4",
		ClassAssassinStep = "AS5",
		ClassAssassinVenom = "AS6",
		ClassAssassinReaper = "AS7",
	} :: { [string]: string },
	-- The clip's clock follows the body clips (ARI's natural pass, Orel 4.12: every clip 20% longer):
	-- the build-up before a hit is stretched or squeezed so the hit lands on the action's Active state
	-- (never faster than MaxCatchUp: beyond that the clip starts part-way), and after the hit it plays
	-- at Pace, the clips' own pace, so the hero effects stay on screen as long as the motion.
	Pace = 1 / 1.2,
	MaxCatchUp = 4,
	Sync = {
		-- four stabs: stab N lands on Steps[N]; with no next stab before the next cut, the cuts stop
		AS1 = { Steps = { 0.3, 0.55, 0.8, 1.05 }, FadeSeconds = 0.12 },
		-- charged: the sample's 0 -> 1.05 is fitted into charge (AssassinKitConfig.Backstab.ChargeSeconds)
		-- + release grace (CombatConfig.ChargeReleaseGraceSeconds) + windup
		AS2 = { Hit = 1.05 },
		AS3 = { Hit = 0.32 },
		AS4 = { Hit = 0.62 },
		-- Shadow Step: through the target at 0.42, then the afterimage waits (HoldAt) for the ambush hit
		-- (the next direct hit within HoldSeconds), which plays from AmbushFrom (its strike lands at 1.3)
		AS5 = { Hit = 0.42, HoldAt = 1.12, HoldSeconds = 3, AmbushFrom = 1.27 },
		AS6 = { Hit = 0.62 },
		AS7 = { Hit = 0.75 },
	},
	BigHits = { AS1 = false, AS2 = true, AS3 = true, AS4 = false, AS5 = true, AS6 = true, AS7 = true },

	-- AssassinRune: the picked look drawn live in Roblox systems (assassin.js style C, look 2), textures from
	-- art/vfx/assassin-rune/tex_a.py (crimson band baked in) + the Tank / Warrior particle sheets, all group assets
	Rune = {
		Main = Color3.fromHex("FF2039"), -- the crimson main through the look-2 band (hue x 1.25)
		Dark = Color3.fromHex("060205"),
		Smoke = Color3.fromHex("050204"),
		Steel = Color3.fromHex("1C1A20"), -- the thrown knives
		Tex = {
			RingHot = 130508900606628, -- 2 x 2 band levels
			RingMain = 106437177132493,
			BeamMain = 75764882593437,
			BeamHot = 118663950392687,
			Trail = 81471807763253,
			TrailHot = 135797397867388,
			Crescent = 110051931475440, -- the style-C air slash (white, crimson edge)
			Hexsigil = 81389549356645,
			Starsigil = 116096645087814,
			Glow = 115948930159646,
			CoreRim = 100487609543707,
			Flash = 137627579745205, -- Tank flash, 4 x 4 flipbook
			Smoke = 98880486495032, -- Tank smoke, 4 x 4
			Ember = 95424856817827, -- Tank ember dot
			Shard = 128040218534476, -- Warrior shard (glass), 4 x 4 random
			Star = 124014783224539, -- Warrior star, 4 x 4
		} :: { [string]: number },
		RingPx = 1024,
		CellPx = 256, -- a cell of the 1024 star flipbook
		-- Size = the mesh's size at unit scale (sample units): Rock = the sample's icosahedron r 1 (MageRock upload)
		Meshes = {
			Rock = { Id = "rbxassetid://88601803613595", Size = Vector3.new(1.789, 2, 1.701), Lift = 0 },
		} :: { [string]: { Id: string, Size: Vector3, Lift: number } },
		Toon = {
			Crown = { Id = "rbxassetid://109245243567376", Size = Vector3.new(2.453, 1.274, 2.492), Lift = 0.5 },
			Cup = { Id = "rbxassetid://82243583501585", Size = Vector3.new(3.619, 0.466, 3.861), Lift = 0.5 },
			Ring = { Id = "rbxassetid://111244641531344", Size = Vector3.new(2.256, 0.06, 2.256), Lift = 0 },
			Spikes = { Id = "rbxassetid://86517536393153", Size = Vector3.new(1.766, 1.031, 1.943), Lift = 0.5 },
		} :: { [string]: { Id: string, Size: Vector3, Lift: number } },
		-- sample units past the caster where a move's points switch to the target's frame (about half the gap)
		Split = { AS1 = 2.3, AS2 = 2.5, AS3 = 99, AS4 = 99, AS5 = 2.6, AS6 = 3.6, AS7 = 4 } :: { [string]: number },
		BeamLight = 0.35,
		BeamBrightness = 1.6,
		SphereAlpha = 0.85,
		RimBrightness = 2,
		CoreScale = 1,
		GlowBrightness = 1.6,
		RingBrightness = 1.4,
		DecalBrightness = 1.5,
		CrescentBrightness = 1.6,
		SparkLight = 0.6,
		SparkBrightness = 2,
		Gravity = 9.3,
		LowParticleScale = 0.5,
		MaxHighlights = 6,
		ToonCoreFill = 0.35,
		GhostParts = 24,
		GhostAlpha = 2.5, -- the sample's .16 white afterimage reads on a phone at x2.5 (Nir: too dark)
		StunRadius = 18, -- studs: the enemies the flashbang's stars sit over
		StarsUp = 3.2, -- studs over the struck's root
	},

	-- live layers on the in-game daggers (they follow the real blades, so they are not recorded):
	-- the sample's blade trails (white core -> crimson, black twin inside) and its wind-up glints
	Trails = { Width = 0.7, CoreWidth = 0.28, Lifetime = 0.12, Before = 0.14, After = 0.12 },
	Glints = { Count = 6, Size = 0.35, Lifetime = 0.25, Speed = 3 },
	BladeModels = { "BladeL", "BladeR" },

	-- Sound: the sample's chosen cues (AUDIO_SOURCES.md "Chosen versions"), split so they follow the game's
	-- clip timing (Orel 4.12: slower, longer motions): the windup cue starts Windup.Lead seconds before the
	-- move's first hit (Sync), the hit cue starts Hit.Lead before the move's main hit (negative = after it;
	-- AS1: EVERY stab at the same gain (Orel's Warrior notes 4.12: each hit of a chain equally loud),
	-- AS2: the stab, AS5: the ambush), as in the final mix. Leads and gains measured from the final mixes
	-- (/mnt/project-files/sfx-picked/final/AS<n>.mp4) by cross-correlation.
	Sound = { Volume = 0.9, Range = 80 },
	-- the cue ids per move (group uploads)
	Sounds = {
		-- sfx-designer, real recordings only (12-09): creative-work/assassin-vfx/sfx/make_a.py, LegendsOn group
		AS1 = { Windup = 121143964330171, Hit = 123930876633255 },
		AS2 = { Windup = 88244338260004, Hit = 122387544456710 },
		AS3 = { Windup = 132030118303362, Hit = 138752223849118 },
		AS4 = { Windup = 126280231447230, Hit = 93381892962564 },
		AS5 = { Windup = 83583945346858, Hit = 93962573258603 },
		AS6 = { Windup = 104459395659262, Hit = 135458535913342 },
		AS7 = { Windup = 93352604446893, Hit = 132997912903127 },
	} :: { [string]: { Windup: number, Hit: number } },
	Cues = {
		-- Lead = seconds from the file start to its hit (the recipe's beat); files are loudness-matched
		AS1 = { Windup = { Lead = 0.3, Gain = 0.8 }, Hit = { Lead = 0.0, Gain = 1 } },
		AS2 = { Windup = { Lead = 1.05, Gain = 0.8 }, Hit = { Lead = 0.0, Gain = 1 } },
		AS3 = { Windup = { Lead = 0.32, Gain = 0.8 }, Hit = { Lead = 0.0, Gain = 1 } },
		AS4 = { Windup = { Lead = 0.62, Gain = 0.8 }, Hit = { Lead = 0.0, Gain = 1 } },
		AS5 = { Windup = { Lead = 0.3, Gain = 0.8 }, Hit = { Lead = 0.034, Gain = 1 } },
		AS6 = { Windup = { Lead = 0.62, Gain = 0.8 }, Hit = { Lead = 0.033, Gain = 1 } },
		AS7 = { Windup = { Lead = 0.75, Gain = 0.8 }, Hit = { Lead = 0.034, Gain = 1 } },
	} :: { [string]: { Windup: { Lead: number, Gain: number }, Hit: { Lead: number, Gain: number } } },

	-- the look's inverted impact frames (AssassinFXGrade Grade.Inv: AS1 f32-33, AS2 f32-33, AS3 f10-11,
	-- AS5 f39-41, AS6 f19-20, AS7 f23-24), with the Tank's TN4 filter (TankFlipbookConfig.Invert)
	Invert = { Name = "AssassinInvertFrame", Brightness = 0.35, Contrast = 1, Saturation = -1 },

	-- hit-stop as in the sample (its time warp freezes 0.1 s on a big hit, 0.05 s on a small one)
	HitStop = { Enabled = true, Big = 0.1, Small = 0.05, Speed = 0.05 },
	-- the sample's own grading, punch zoom, kick and shake per frame (AssassinFXGrade.Grade), for the
	-- local player when they are the attacker or the target, or within Range of the effect
	Post = { Range = 45, KickStuds = 1.2, ShakeScale = 1, LightScale = 0.3, LightRange = 16 },

	-- Venom's poison on a monster (it ticks while PoisonStacks > 0) and its spread on a kill, rebuilt in the
	-- set's colours (no old green bubbles): embers that rise and cool from hot crimson into the black core
	-- (Rate per stack), and a black-cored crimson streak to each monster it spreads to.
	Poison = {
		RatePerStack = 5,
		Size = 0.32,
		Lifetime = 0.9,
		Rise = 2.5,
		SpreadSeconds = 0.25,
		SpreadWidth = 0.35,
		SpreadCore = 0.14,
		SpreadBurst = 14,
	},

	-- graphics tiers (SavedQualityLevel; Automatic: phones count as AutomaticPhone). Low (HalfRate): half the
	-- burst particles, every other afterimage, half the venom cuts, no light.
	AutomaticQuality = 6,
	AutomaticQualityPhone = 3,
	Quality = {
		{ Max = 3, HalfRate = true, Lights = false, Glints = false },
		{ Max = 10, HalfRate = false, Lights = true, Glints = true },
	},
}

return AssassinFXConfig
