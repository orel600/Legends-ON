--!strict
-- The Tank's attack effects: Orel's picks 3.12.2026, all eight moves in style C ("blood runes"), ported
-- from the approved preview (art/vfx/tank-preview-3d/fx3d.js, https://claude.ai/artifact/Sc2HcvDYjSyY4jdb1sv53L)
-- with its round-4 look: every ring, trail, beam and hit has a BLACK core wrapped in the set colour
-- (Orel: "paint it black wrapped in purple/red, that will be the depth"). The wrap colour follows the
-- equipped armour colourway (Orel: "I picked purple-black, so the attacks are the same, but purple").
-- Numbers only; the logic is src/client/VFX/TankFX.luau. Client only, cosmetic.

export type Wrap = { Main: Color3, Hot: Color3, Core: Color3 }

local TankFXConfig = {
	Enabled = true,

	-- Colourway -> wrap colours. The character's (or its player's) ColorwayAttribute picks one; Default
	-- otherwise. "void" = the Claude set as built (purple / cyan trims), Orel's pick.
	ColorwayAttribute = "ArmorColorway",
	SetAttribute = "TankSet", -- fallback: the rods' look set (TankKitConfig.Visuals.SetAttribute)
	DefaultColorway = "void",
	Wraps = {
		void = { Main = Color3.fromHex("8A2BFF"), Hot = Color3.fromHex("C06BFF"), Core = Color3.fromHex("CFA8FF") }, -- Core was EFE0FF (near-white blowout on additive trails)
		molten = { Main = Color3.fromHex("FF3A10"), Hot = Color3.fromHex("FF7A30"), Core = Color3.fromHex("FFD0A0") },
		blood = { Main = Color3.fromHex("FF1A2E"), Hot = Color3.fromHex("FF6B7A"), Core = Color3.fromHex("FFFFFF") },
	} :: { [string]: Wrap },
	Black = Color3.fromHex("030104"), -- the cores (LightEmission 0)
	-- TN5: a taut chain from the rod head to the hooked target for the whole yank + lift (Orel 12-04:
	-- the pull must read clearly). The target is the model the server marks GrabbedBy the Tank.
	Chain = { Width = 0.55, FindSeconds = 0.35, Radius = 18, FadeSeconds = 0.2 },

	-- Textures (LegendsOn group image ids, art/vfx/tank-c/textures; 0 = not uploaded yet: the fallback
	-- engine texture or shape is used instead, so the effect still plays).
	Textures = {
		RuneCircle = 91129943220483, -- 256x256 rune circle (SurfaceGui image); fallback: a black disc in a coloured rim
		Runes = 122320953705708, -- 4x4 rune flipbook (ParticleEmitter Grid4x4); fallback: sparkles
		Smoke = 104450026336384, -- 4x4 smoke flipbook; fallback: the engine smoke
		Glow = 123265053392596, -- soft round glow; fallback: the engine sparkle
	},
	-- TN2 held (Orel 12-03: the Tank's shield shows for the whole guard, no bubble; QUINN 12-05 T3.5: it
	-- only flashed on a blocked hit). While a Tank's ActionState is "Guarding": the sample's TN2 C look,
	-- two rune circles in front of the crossed rods (tank-preview-3d fx3d.js TN2: outer = Main, spin
	-- 0.8 rad/s; inner = Core at 0.9, spin -1.4), in the set colour (wrapFor), fading in over the
	-- sample's raise (0.05-0.2 s). Sizes and place = the blocked-hit fallback's (TankFX onGuarded).
	GuardShield = {
		Enabled = true,
		Ahead = 1.6, -- studs in front of the root
		Up = 1.2, -- studs above the root
		Outer = { Radius = 1.6, Spin = 0.8, Alpha = 1 },
		Inner = { Radius = 1, Spin = -1.4, Alpha = 0.9, Gap = 0.1 }, -- Gap: studs in front of the outer
		FadeIn = 0.15,
		FadeOut = 0.15,
	},
	FallbackTextures = {
		Sparkle = "rbxasset://textures/particles/sparkles_main.dds",
		Smoke = "rbxasset://textures/particles/smoke_main.dds",
	},

	-- Sounds (LegendsOn group audio ids, art/audio/tank/v3/TankC_TN<n>.ogg; 0 = silent until uploaded).
	-- Each clip's hit sits 0.12 s in, so it starts 0.12 s before the strike when the strike is known.
	Sounds = {
		TN1 = 114471507532916,
		TN2 = 97016917788505,
		TN3 = 121007621245060,
		TN4 = 104695258957034,
		TN5 = 117437190120014,
		TN6 = 102291920429109,
		TN7 = 137829822832378,
		TN8 = 122508674358048,
	} :: { [string]: number },
	-- Windup cues from the TN sample's own schedule (fx.js snd): TN4 charge_rumble at the charge start,
	-- TN8 titan_spin at the windup start. Files art/audio/tank/charge_rumble.mp3, titan_spin.mp3;
	-- uploaded to the LegendsOn group 12-04 (QUINN 12-04: TN4 had no windup cue).
	WindupSounds = {
		TN4 = 129001030432189, -- charge_rumble.mp3 (LegendsOn)
		TN8 = 89479851935039, -- titan_spin.mp3 (LegendsOn)
	} :: { [string]: number },
	WindupVolume = 0.9,
	-- Cues that land just before a strike, from the sample's own audio (QUINN 12-04: TN4 had no cue
	-- ~0.3 s before the slam): played Lead seconds before the hit. TN4_preslam = TN4-C sample
	-- 1.08-1.34 s (art/audio/tank/cues/TN4_preslam.ogg); 0 = silent until uploaded.
	PreHitSounds = {
		TN4 = { Id = 133912733760172, Lead = 0.34 },
	} :: { [string]: { Id: number, Lead: number } },
	-- TN1 cuts 1-2 sound on every strike at the sample's level (QUINN 12-04: -34 / -28 dB against -26).
	-- Per cut: the sample's strike 1 is 3 dB louder than strike 2 (QUINN 12-04: cut 1 was barely
	-- audible over the town bed).
	ComboCutVolumes = { 1.27, 0.9 } :: { number },
	-- Tank overhaul SFX (Orel 12-09, ElevenLabs via Creative Claw, 1 take each; files and sources:
	-- art/audio/tank/overhaul/, AUDIO_SOURCES.md). Played ON TOP of the picked TN clips above, never
	-- instead of them: the TN sound stays the identity, these add weight, metal and ground. Key = where
	-- it plays: a Sounds key (the move's strike; "<key>_Small" for its quiet hits), "Combo" (cuts 1-2),
	-- a Heavy moment's name, "Windup_<key>", "GuardRaise". Hit = seconds into the file where its main hit
	-- sits (measured pre-roll): a layer starts there, or SoundLead earlier when the strike is still ahead.
	-- Files are normalised to -17 LUFS (the TN clips sit at -14..-19), so Volume ~0.9 = 3 dB under TN.
	Layers = {
		TN1 = { { Id = 78449581420990, Volume = 0.85, Hit = 0.035 } }, -- finisher: rods smash the ground
		Combo = { { Id = 108557199038838, Volume = 0.55, Hit = 0.036 } }, -- cuts 1-2: blunt iron on armour
		TN2_Small = { { Id = 97069876468338, Volume = 0.6, Hit = 0 } }, -- a guard takes the hit
		TN3 = { { Id = 116154457586172, Volume = 0.75, Hit = 0.397 } }, -- parry clang
		TN4 = { { Id = 85541051312003, Volume = 0.9, Hit = 0 } }, -- Earth Breaker: boom + crack + rubble
		Windup_TN4 = { { Id = 115701076044362, Volume = 0.6, Hit = 0 } }, -- its charge hum (from the start)
		TN5_Small = { { Id = 137965160647458, Volume = 0.75, Hit = 0.306 } }, -- the hook flies (throw + yank)
		HookConnect = { { Id = 86012736450303, Volume = 0.7, Hit = 0.934 } }, -- the chain snaps taut
		TN6 = { { Id = 106868822207551, Volume = 1, Hit = 0.052 } }, -- Quake Stomp (TN6 is the quiet one)
		TN7 = { { Id = 135877688418378, Volume = 0.9, Hit = 0 } }, -- Iron Bulwark: plates lock, void surge
		Windup_TN8 = { { Id = 98037384360030, Volume = 0.5, Hit = 0 } }, -- the spin's heavy rod whoosh
		TitanLand = { { Id = 138759092246358, Volume = 1, Hit = 0.741 } }, -- Titan Slam's landing
		GuardRaise = { { Id = 106408536829766, Volume = 0.45, Hit = 0 } }, -- plates lock as the guard rises
	} :: { [string]: { { Id: number, Volume: number, Hit: number } } },
	SoundLead = 0.12,
	SoundVolume = 0.9,
	SmallHitVolume = 0.45, -- combo hits 1-2, blocks, counters: the move's clip, quieter and higher
	SmallHitPitch = 1.15,
	SoundRange = 80,

	-- THE REBUILD (Orel 12-09): every Tank effect is drawn by src/client/VFX/TankVoid.luau with these
	-- numbers; the old layers (TN flipbooks, rune circles, pillars, orbs, invert frames) are off.
	-- Textures: LegendsOn group images (tank-overhaul/vfx_v2; painted pieces from the vfx-designer
	-- library, rings drawn in code; sources assets/vfx/tank_void/README.md).
	Void = {
		Main = Color3.fromHex("8A2BFF"), -- violet: what the energy is
		Rim = Color3.fromHex("5FE6FF"), -- cyan: only the hottest thin edges and sparks
		Black = Color3.fromHex("05030A"), -- the ink twins
		Dust = Color3.fromHex("5A5266"),
		Rock = Color3.fromHex("2A2533"),
		RockLight = Color3.fromHex("4A4256"),
		CrackColor = Color3.fromHex("0A070F"),
		PostTint = Color3.fromHex("E6DCFF"),
		PostContrast = 0.22,
		PostDarken = 0.06,
		PostSeconds = 0.3,
		GlowBrightness = 1.6, -- self-lit floor and ring layers (SurfaceGui Brightness)
		SparkBrightness = 3,
		LightBrightness = 1.2, -- small PointLights only (a big one washed the sand pink)
		FlashBrightness = 12, -- contact flashes live 2-4 frames (skill ink recipe: 12-20)
		SeamCool = 0.55, -- how long a crack's lit seam takes to cool to nothing
		Gravity = 70, -- debris
		TrailLife = 0.16,
		Tex = {
			Cracks = { 113013385389939, 112857622687272, 112615111451734, 77035135419370 },
			CrackGlow = { 85085221028691, 107275663722461, 90611691056659, 79384650771827 },
			Rings = { 102936085588360, 70489371567429 },
			Slashes = { 140103001556220, 88725514103556, 139630559128377, 71936607644369 },
			Sparks = 81263533908084, -- 4x4 spark streaks (random frame)
			HitSpark = 125405481922471, -- 4x4 hit spark over its life
			DustSheet = 102484834894444, -- 4x4 dust burst
			-- v3 (full vfx-designer pass, art/char/tank/vfx/move-sheets.md): library pieces, LegendsOn group
			ShockSheet = 114132763943767, -- explosions/shockwave_sheet 4x4: a broken ring growing and thinning
			Stars = 98911812133037, -- hits/impact_stars 2x2 random
			InkSmoke = 140410704998410, -- dark/dark_smoke_sheet 4x4
			Tendrils = 88818140561463, -- dark/tendrils 2x2 random
			Rift = 105545610202423, -- dark/rift (parry tear)
			VoidOrb = 131721061884909, -- dark/void_orb (shield swirl)
			VoidCore = 76216147424885, -- dark/void_core (darkness as alpha, under a slam)
			Crater = 131819716909518, -- hits/crater (darkness as alpha, Titan)
			Embers = 108218327949242, -- particles/embers 4x4 random
			Glints = 115926441913383, -- particles/glints 2x2 random
			Motes = 106814693401479, -- particles/motes 2x2 random
			Rubble = 135829535802393, -- earth/rubble 4x4 random (shaded chips)
			Trail = 134592400476877, -- hits/trail_a strip (rod trails)
			Runes = 132460265297214, -- arcane/circle_runes (guard, Bulwark)
			Burst = 135119097991964, -- explosions/explosion_magic_sheet 4x4 (Titan)
			DustBlast = 117104505129268, -- explosions/explosion_dust_sheet 4x4 (Titan)
			GroundDust = 139402665326150, -- smoke/ground_dust_sheet 4x4 (Quake)
		},
		-- the two A/B layers (vfx-designer: where two systems make one layer, Orel picks):
		-- Ring "Flipbook" = shockwave_sheet lying flat (particles), "Decal" = drawn ring decal + Tween
		-- Flash "Spark" = hitspark flipbook, "Stars" = impact stars, "Both" = the ink-fire recipe (both, stars first)
		Choice = { Ring = "Flipbook", Flash = "Both" },
		-- per move: Radius (studs), Power (grade + light), counts. Sizes only: no timing or damage here.
		Moves = {
			Finisher = { Radius = 3.2, Power = 0.7, Rocks = 6, RockHeight = 0.8, Debris = 6, Dust = 7, Sparks = 8 },
			EarthBreaker = {
				Radius = 4.4,
				Power = 1,
				Rocks = 9,
				OuterRocks = 7,
				RockHeight = 1.1,
				Debris = 12,
				Dust = 11,
				Sparks = 14,
			},
			Throw = { Radius = 3.4, Power = 0.8, Rocks = 6, RockHeight = 0.9, Debris = 8, Dust = 8, Sparks = 10 },
			Titan = {
				Radius = 5.2,
				Power = 1.2,
				Rocks = 11,
				OuterRocks = 13,
				RockHeight = 1.4,
				RockHold = 1.2,
				CrackHold = 2.2,
				Debris = 18,
				Dust = 14,
				Sparks = 18,
				Flash = 6,
				Crater = true,
				Burst = true,
			},
			Quake = { -- waves: fast, fast, pause, the big one
				Power = 1,
				CrackHold = 2,
				RockHold = 1.1,
				Waves = {
					{ At = 0, Radius = 2.6, Rocks = 6, Height = 0.7, Debris = 4, Dust = 5 },
					{ At = 0.09, Radius = 4.6, Rocks = 9, Height = 0.95, Debris = 6, Dust = 7 },
					{ At = 0.36, Radius = 7.2, Rocks = 13, Height = 1.25, Debris = 10, Dust = 10 },
				},
			},
			Slash = { Size = 7, Ahead = 2.4, Up = 0.4, Seconds = 0.3, Tilts = { 20, -18, 75 } },
		},
		Hold = {
			Guard = {
				Fill = Color3.fromHex("8A2BFF"),
				Outline = Color3.fromHex("B27BFF"),
				FillAlpha = 0.85,
				OutlineAlpha = 0.12,
				Ring = 1.7,
				RingAlpha = 0.9,
				Ahead = 1.7,
				Up = 1.1,
				Spin = 0.9,
				Pulse = 7,
				MoteEvery = 0.22,
			},
			Shield = {
				Fill = Color3.fromHex("5FE6FF"),
				Outline = Color3.fromHex("5FE6FF"),
				FillAlpha = 0.8,
				OutlineAlpha = 0.08,
				Ring = 3.4,
				RingAlpha = 0.75,
				Ahead = 0,
				Up = 0,
				Spin = 0.5,
				Pulse = 4,
				MoteEvery = 0.12,
			},
		},
	},

	-- v4 (12-09): the picked design 1:1 (TN1-TN8 style C, Neon Toon look 2, void colours), built by
	-- src/client/VFX/TankRune.luau from the approved sample (class-preview-3d tank.js). Sizes and timings are
	-- the sample's own numbers in sample units; Unit = studs per sample unit. Art: tank-overhaul/vfx_v4 tex4.py
	-- (the sample's generators at 4x with the look's bands baked in) and toon_meshes.py (toon.js geometry).
	Rune = {
		Unit = 2,
		-- the void way (tank.js ways.void)
		Main = Color3.fromHex("8A2BFF"),
		Hot = Color3.fromHex("C06BFF"),
		Core = Color3.fromHex("EFE0FF"),
		Acc = Color3.fromHex("4DE8FF"),
		Smoke = Color3.fromHex("07050E"),
		Black = Color3.fromHex("040206"),
		Rock = Color3.fromHex("2A2733"),
		ToonMid = Color3.fromHex("A040FF"),
		ToonEdge = Color3.fromHex("E0B0FF"),
		ToonCoreFill = 0.35,
		MaxHighlights = 6,
		Tex = {
			CircleMain = 115585850653058, -- 2x2 sheet of band levels (Levels.Circle)
			CircleAcc = 124934370455174,
			RingMain = 122655134376266,
			RingAcc = 119869002091188,
			BeamMain = 79776869515452,
			BeamAcc = 125439213613015,
			PillarMain = 127968418463021,
			PillarAcc = 109752578224223,
			TrailMain = 99440232638351,
			TrailAcc = 95804261051504,
			Glyphs = 129548068789722, -- 4x4, white mask
			GlyphsBand = 76283542358512, -- 4x4, banded
			Flash = 137627579745205, -- 4x4 flipbook
			Smoke = 98880486495032, -- 4x4 flipbook
			Ember = 95424856817827,
			CoreRim = 132993166650634,
		},
		Levels = { Circle = { 1.6, 1.1, 0.75, 0.5 }, Ring = { 1.75, 1.2, 0.8, 0.45 } },
		-- toon.js volumes (Size = the uploaded mesh's own size in sample units; Lift = how far its centre sits
		-- above its base, in sizes)
		Meshes = {
			Crown = { Id = "rbxassetid://109245243567376", Size = Vector3.new(2.453, 1.274, 2.492), Lift = 0.5 },
			Cup = { Id = "rbxassetid://82243583501585", Size = Vector3.new(3.619, 0.466, 3.861), Lift = 0.5 },
			Ring = { Id = "rbxassetid://111244641531344", Size = Vector3.new(2.256, 0.06, 2.256), Lift = 0 },
			Spikes = { Id = "rbxassetid://86517536393153", Size = Vector3.new(1.766, 1.031, 1.943), Lift = 0.5 },
		},
		DecalBrightness = 1.6,
		FloorLift = 0.08,
		BeamLight = 0.35,
		BeamBrightness = 1.8,
		GlyphLight = 0.6,
		GlyphBrightness = 2.4,
		RimBrightness = 2.5,
		FlashBrightness = 3,
		LightBrightness = 4,
		ShellAlpha = 0.38, -- the impact dome (the recording's swelling shell: wide, tall, cools to cyan)
		ShellRadius = 1.0,
		ShellSquash = 0.7,
		ShellLife = 1.7,
		CoreScale = 0.6, -- the black orb with its rim (the sample's size reads as a radius in game: 1.0 filled the screen)
		CoreHold = 1.2,
		Streaks = { Count = 10, Min = 4, Max = 8, Width = 0.06, Life = 1.2 },
		Gravity = 70,
		MarkUp = 4.6,
		PostContrast = 0.4,
		PostTint = 0.3,
		Invert = { Brightness = 0.35, Contrast = 1, Saturation = -1, Frames = 2 },
		-- The rune layers' own sounds (sfx-designer full pass 12-09; recipes, brief, concept and reports in
		-- art/audio/tank/rune/). Each one plays from TankRune at the moment its layer spawns, at the layer,
		-- UNDER the picked TN clip (which stays the identity): Volume is the layer's level, scaled by the
		-- hit's power. Ids = several takes, one picked at random per play, with Pitch +-PitchJitter.
		-- From = seconds into the file to start (the whoosh's lead into the lash). Loop = held circles.
		Sfx = {
			Stamp = { Ids = { 89666260781181, 123337505452062 }, Volume = 0.55 }, -- rune circle bites in
			Core = { Ids = { 83256747728963 }, Volume = 0.6 }, -- the black core drinks the light
			Dome = { Ids = { 109120288978507 }, Volume = 0.5 }, -- the shell swells and cools
			Pillar = { Ids = { 92206649732039 }, Volume = 0.45 }, -- light pillars and streaks rise
			Glyphs = { Ids = { 121391515805411 }, Volume = 0.35 }, -- glyphs scatter (the orbit and late glyphs)
			Invert = { Ids = { 82001285160584 }, Volume = 0.5 }, -- the 2 inverted frames (own screen only)
			Lash = { Ids = { 71792738723318, 105827419602300 }, Volume = 0.6, From = 0.08 }, -- Titan lashes
			GuardHum = { Ids = { 138109384176887 }, Volume = 0.35, Loop = true }, -- TN2 circles held
			ShieldHum = { Ids = { 84637251683408 }, Volume = 0.3, Loop = true }, -- TN7 pillars held
			-- pass 2 (Orel 12-09: every layer and every beat has a sound)
			Ring = { Ids = { 95859115097676 }, Volume = 0.45 }, -- shock rings thrown out
			Beam = { Ids = { 102327587583269 }, Volume = 0.4 }, -- cross / X beams, counter blade, chain beam, quake bars
			Sparks = { Ids = { 134007293860560 }, Volume = 0.35 }, -- sparks off the hit
			Rocks = { Ids = { 89638653095095 }, Volume = 0.5 }, -- rocks thrown and landing
			Smoke = { Ids = { 118378896774159 }, Volume = 0.35 }, -- the drifting smoke / dark cores fading
			Crown = { Ids = { 138246148861884 }, Volume = 0.5 }, -- the toon crown and spikes breaking the floor
			Swing = { Ids = { 86083757919721, 134180188110777, 71313230262130 }, Volume = 0.55, Lead = 0.12 }, -- rods + chains
			Charge = { Ids = { 132564012336879 }, Volume = 0.4, Length = 1.3 }, -- glow gathering, ends on the strike
			GlyphTick = { Ids = { 137564610209941 }, Volume = 0.3 }, -- one glyph / mark appearing
			GuardDrop = { Ids = { 116886169261655 }, Volume = 0.45 }, -- guard released / shield down
			ChainPull = { Ids = { 130319029144786 }, Volume = 0.6 }, -- the hook's chain dragged back
			TitanJump = { Ids = { 131826618528182 }, Volume = 0.7 }, -- Titan leaves the floor
			JumpOff = { Ids = { 117195754343660, 135324750573389 }, Volume = 0.45 }, -- a jump: armour clank
		},
		PitchJitter = 0.04,
		SfxDedupe = 0.06, -- seconds: the same layer sound again inside this is skipped (several targets at once)
		SfxRange = 80,
		-- rodTrails: the core trail and a longer outer one per rod head (Out = offset along the rod, studs)
		Trails = {
			{ Col = "Main", Width = 0.9, Out = 0, Life = 0.22, Alpha = 0.95 },
			{ Col = "Acc", Width = 1.6, Out = 0.4, Life = 0.32, Alpha = 0.7 },
		},
		Moves = {
			Finisher = { Power = 1, Radius = 4.5 }, -- TN1 cut 3
			EarthBreaker = { -- TN4
				Power = 1.6,
				Radius = 5.2,
				Pillars = { Count = 6, Radius = 5, Width = 0.45, Height = 7, Alpha = 1.2, Life = 1.2, Delay = 0.03 },
			},
			Throw = { Power = 1.1, Radius = 4 }, -- TN5 landing
			Quake = { Power = 1.25, Radius = 6.5, Half = 9 }, -- TN6
			Bulwark = { Power = 0.6, Radius = 3 }, -- TN7 cast
			Titan = { -- TN8 landing
				Power = 1.8,
				Radius = 5.5,
				Pillars = { Count = 6, Radius = 6, Width = 0.5, Height = 8, Alpha = 1.1, Life = 1.1, Delay = 0.04 },
				Lashes = { 0.51, 0.63, 0.75, 0.88 }, -- R, L, R, L as fractions of the windup (sample .7/.87/1.04/1.21 of 1.38)
			},
		},
	},

	-- Action -> move. Strike = when ActionState becomes Active (the slam plays even on a whiff).
	Moves = {
		TankCombo1 = "TN1_Small",
		TankCombo2 = "TN1_Small",
		TankCombo3 = "TN1_Big",
		TankEarthBreaker = "TN4",
		TankHook = "TN5_Hook",
		TankThrow = "TN5_Throw",
		ClassTankQuake = "TN6",
		ClassTankBulwark = "TN7",
		ClassTankTitan = "TN8",
	} :: { [string]: string },
	CounterAction = "ClassTankBulwarkThorns", -- TN7's counter hits (a beam to the attacker)

	-- Shared impact (fx3d.js impact(), style C). Radius in studs; Power scales sizes and counts.
	Impact = {
		Big = { Radius = 4, Power = 1 },
		TN4 = { Radius = 5.2, Power = 1.4 },
		TN5 = { Radius = 4, Power = 1.1 },
		TN6 = { Radius = 6.5, Power = 1.25 },
		TN7 = { Radius = 3, Power = 0.7 },
		TN8 = { Radius = 5.5, Power = 1.5 },
	},
	-- one impact per attacker per strike (a hit on 5 targets is one slam)
	DedupeSeconds = 0.2,

	-- HEAVY moments (Orel 12-04: "the Tank's pull is disappointing, the jump too"; the samples read
	-- stronger: void backdrop, close camera, full-screen post). Per moment: hit-stop (Stop seconds on
	-- the clips), camera shake + FOV punch (Shake / Zoom), a local-only post (darken, desaturate,
	-- contrast, bloom: only on the screen of the attacker or the target, never a bystander's), a flat
	-- floor shockwave (Ring), debris (Shards) and layered sounds from the uploaded clips (Key = a
	-- Sounds entry; no new audio).
	Heavy = {
		HookConnect = { -- the hook bites
			Stop = 0.12,
			Shake = 0.7,
			Zoom = 0.12,
			Sounds = { { Key = "TN5", Volume = 1.3, Pitch = 0.8 }, { Key = "TN3", Volume = 0.6, Pitch = 0.7 } },
		},
		HookArrive = { -- the yanked target slams in at the Tank (pull end)
			Stop = 0.1,
			Shake = 0.9,
			Zoom = 0.16,
			Post = { Brightness = -0.12, Saturation = -0.35, Contrast = 0.35, Bloom = 0.35, Seconds = 0.3 }, -- Bloom was 0.9
			Shards = 8,
			Sounds = { { Key = "TN2", Volume = 1.2, Pitch = 0.7 }, { Key = "TN5", Volume = 0.7, Pitch = 0.6 } },
		},
		TitanLand = { -- TN8's landing
			Stop = 0.14,
			Shake = 1.4,
			Zoom = 0.24,
			Post = { Brightness = -0.18, Saturation = -0.45, Contrast = 0.45, Bloom = 0.5, Seconds = 0.5 }, -- Bloom was 1.3
			Ring = { From = 2, To = 16, Seconds = 0.45 },
			Shards = 16,
			Sounds = { { Key = "TN4", Volume = 1.1, Pitch = 0.75 }, { Key = "TN6", Volume = 0.9, Pitch = 0.6 } },
		},
	} :: { [string]: any },

	-- wind-up: a black orb wrapped in colour grows on each rod head before the strike. Overhaul 12-09
	-- (Orel: no oversized blobs): was OrbMax 1.4 / halo 0.4 (a 1.4-stud ball hid the rod head on film).
	Windup = { OrbMax = 0.6, HaloTransparency = 0.55, Light = true },
	-- Overhaul 12-09 clean pass (Orel: no excessive Bloom, no white additive blowout, readable on a
	-- phone): ground rune circles glow less (was 2.5; the guard shield keeps 2.5 so it stays visible),
	-- the heavy-moment bloom only catches the brightest pixels (was Size 40, Threshold 0.8).
	Clean = { RuneBrightness = 1.4, BloomSize = 24, BloomThreshold = 0.95 },
	Trails = { Seconds = 0.35, Width = 1.2, CoreWidth = 0.55, Lifetime = 0.22 },

	-- hit-stop (visual only): the attacker's and target's clips slow to Speed for Seconds on contact
	HitStop = { Enabled = true, Big = 0.1, Small = 0.05, Speed = 0.05 },
	-- camera, for the local player when they are the attacker or the target, or within Range
	Camera = { Range = 35, Shake = 0.55, ShakeSmall = 0.15, ShakeDecay = 8, Zoom = 0.11, ZoomSmall = 0.05 },
	-- post pulse (local screen): contrast punch and a touch darker, tinted to the wrap
	Post = { Contrast = 0.35, Brightness = -0.04, TintAmount = 0.25, Seconds = 0.35, Range = 45 },

	-- graphics tiers (SavedQualityLevel; Automatic: phones count as AutomaticPhone)
	AutomaticQuality = 6,
	AutomaticQualityPhone = 3,
	Quality = {
		{ Max = 3, Scale = 0.5, Lights = false, Extras = false }, -- low: half the particles, no lights
		{ Max = 6, Scale = 0.75, Lights = true, Extras = true },
		{ Max = 10, Scale = 1, Lights = true, Extras = true },
	},
	Budget = { PerEffect = 40, Live = 160, Lights = 2 },

	-- The armour set's ambient look (TankArmorFX): sparkles on the glow trims, rune motes rising round
	-- the body, black wisps at the feet. Per Tank, rates per second (x the quality scale).
	Armor = {
		-- off in the rebuild (Orel 12-09, no old VFX): the old sparkle / rune-mote / wisp ambient read as
		-- noise; the armour's energy now shows in TankVoid.hold (guard, Bulwark) and the emissive trims
		Enabled = false,
		Container = "KitArmor",
		SparklePieces = { "Pauldron_L", "Pauldron_R", "Chest" }, -- Voidwarden (12-09; Claude: Shoulder_L/R)
		-- no worn set (plain R15 hero): the same trims' places on the body
		FallbackPieces = { "LeftUpperArm", "RightUpperArm", "UpperTorso" },
		Sparkle = { Rate = 3, Lifetime = 0.7, Size = 0.18, Speed = 0.6 },
		Motes = { Rate = 1.5, Lifetime = 2.2, Size = 0.45, Speed = 1.2 },
		Wisps = { Rate = 2, Lifetime = 1.6, Size = 1.6, Transparency = 0.55 },
		-- combat: the trims flare for a moment on every strike
		StrikeBurst = 6,
	},
}

return TankFXConfig
