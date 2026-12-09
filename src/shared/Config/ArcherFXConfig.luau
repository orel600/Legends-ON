--!strict
-- The Archer's attack effects: Orel and Nir's picks (docs/concept/picks-final.md, 2026-12-04): AR1-AR8 style B
-- ("starfall"), arrow B (Shard), bow C (Wyvern), set sapphire, special = AR4 (arrow rain), attack look = anime
-- NEON TOON (picks page section 13): every layer in hard bands, a black core inside the glowing set colour with a
-- white-hot edge, no outline, cel impact volumes (crown, cup, jagged rings, spikes) on every contact and two
-- inverted frames on each big hit. Ported 1:1 from the approved sample code (art/vfx/class-preview-3d/archer.js,
-- engine.js lookPost/toonHits, toon.js and the motion layer motion.js; branch claude/project-thread-ot3xmq), with
-- the picked sounds (art/audio/picked-attacks, the "Chosen versions" table).
-- Numbers only; the logic is src/client/VFX/ArcherFX.luau. Client only, cosmetic. Sizes are in studs: the sample's
-- rig is 5.5 units tall, so 1 sample unit = 1 stud, and every number below is the sample's own.

export type Wrap = { Main: Color3, Hot: Color3, Core: Color3, Acc: Color3, Edge: Color3 }
export type Segment = { From: number, Release: number, To: number }
export type MeshDef = { Id: number, Center: Vector3 }

local ArcherFXConfig = {
	Enabled = true, -- QUINN 1:1 gate passed (a075c1d, 12-05): the starfall picks are on

	-- Colourway (the archer set "Wildwatch"). ArmorColorway on the character, then on the player; Default
	-- otherwise. The sample's palette in style B: hot = core = white, acc = the light blue.
	ColorwayAttribute = "ArmorColorway",
	DefaultColorway = "sapphire",
	Wraps = {
		sapphire = {
			Main = Color3.fromHex("1F4BFF"),
			Hot = Color3.fromHex("FFFFFF"),
			Core = Color3.fromHex("FFFFFF"),
			Acc = Color3.fromHex("7FA6FF"),
			Edge = Color3.fromHex("8FA5FF"), -- neon toon edge band: mix(main, white, .5)
		},
		moonsilver = {
			Main = Color3.fromHex("CFDCFF"),
			Hot = Color3.fromHex("FFFFFF"),
			Core = Color3.fromHex("FFFFFF"),
			Acc = Color3.fromHex("FFFFFF"),
			Edge = Color3.fromHex("E7EDFF"),
		},
		bloodhunt = {
			Main = Color3.fromHex("FF1A2E"),
			Hot = Color3.fromHex("FFFFFF"),
			Core = Color3.fromHex("FFFFFF"),
			Acc = Color3.fromHex("FF6B7A"),
			Edge = Color3.fromHex("FF8C96"),
		},
	} :: { [string]: Wrap },
	Black = Color3.fromHex("040206"), -- toon.js style C cCore (the neon toon core)
	Smoke = Color3.fromHex("030104"), -- engine crunch() smoke

	-- NEON TOON bands (engine LOOKFN look 2 + toon.js style C): each volume is drawn as a glowing band in the set
	-- colour around a black core. Transparencies are of the band / core shells at full strength.
	Toon = {
		BandTransparency = 0.25,
		EdgeTransparency = 0.55, -- the outer halo shell (bolts, spheres)
		-- the sample's fresnel volumes (cones, pillars) are ForceField parts: bright rim, see-through body.
		-- These scale their opacity (QUINN 12-05: a Neon cone filled a third of the screen on AR6).
		FresnelAlpha = 0.45,
		-- Beam.Brightness: the sample's lines are additive over a dark floor; in a daylit place they need this
		-- to read at all (QUINN 12-05: the constellation lines were missing)
		BeamBrightness = 2,
		HotBeamBrightness = 4,
		PillarAlpha = 0.6,
		CoreScale = 0.55, -- black core shell size vs the band (bolts: the sample's dark twin .55 x .55 x .8)
		ParticleLight = 0.25, -- particles are drawn with normal blending in this look: little additive glow
		-- the cel impact stack on every contact (engine toonHits): big = ground crown + cup + 2 jagged rings +
		-- spikes, size 1.35; small = spikes + 1 ring at chest height toward the attacker, size .55, life .5
		Big = { Size = 1.35, Rings = 2, Life = 1.0 },
		Small = { Size = 0.55, Rings = 1, Life = 0.5, Height = 2.2 },
		-- the sample's inverted frames, 1:1 on its own frames (QUINN 12-04): Frames[move] = { {first, count} }
		-- at 30 fps sample time, with the Tank's TN4 filter (bright, desaturated, full contrast; the old
		-- Contrast -2 showed as a 1-frame jump to a purple scene). OwnOnly: only the local player's own
		-- moves flip the screen. (AR3, f69-71, is not in the game: not picked.)
		Invert = {
			Brightness = 0.35,
			Contrast = 1,
			Saturation = -1,
			OwnOnly = true,
			Fps = 30,
			Frames = {
				AR1 = { { 49, 2 } },
				AR2 = { { 45, 3 } },
				AR4 = { { 77, 2 } },
				AR5 = { { 38, 2 } },
				AR6 = { { 20, 2 } },
				AR7 = { { 26, 2 }, { 63, 3 } },
				AR8 = { { 92, 2 } },
			} :: { [string]: { { number } } },
		},
		-- the look caps the post: bloom <= .45, light x .6
		LightScale = 0.6,
	},

	-- Textures: the sample's own maps (art/vfx/archer-b/textures, white + alpha). LegendsOn group IMAGE ids;
	-- 0 = not uploaded yet (the engine sparkle / smoke stand in, so every effect still plays).
	-- group ids: art/vfx/archer-b/ids.json (LegendsOn 1009357979, 12-04)
	Textures = {
		Star = 137753420517853, -- star.png 4x4 flipbook (star bursts, OneShot)
		StarStill = 75453729761489, -- star_6.png (aura, cage knots, fence tops, bit sprites)
		Flash = 105622433523757, -- flash.png 4x4 flipbook
		Glow = 118684286678665, -- glow.png
		Ember = 108666805963389, -- ember_0.png (white snap sparks, stretched)
		Smoke = 93491754373687, -- smoke.png 4x4 flipbook (black kick smoke)
		StarSigil = 84216128193595, -- starsigil.png (ground sigil under hits, reticles, trap)
		HexSigil = 74970104877548, -- hexsigil.png (Hunter's Mark floor sigil)
	},
	FallbackTextures = {
		Sparkle = "rbxasset://textures/particles/sparkles_main.dds",
		Smoke = "rbxasset://textures/particles/smoke_main.dds",
	},

	-- Meshes: the sample's own geometry (art/vfx/archer-b/meshes, export_meshes.mjs / export_arrow_b.mjs), drawn
	-- with SpecialMesh FileMesh. Id = the LegendsOn group MESH id, 0 = not uploaded (a primitive stands in).
	-- Center = the OBJ's bounding-box centre in its own units (an imported mesh is re-centred on it), so the
	-- code can put the sample's pivot back where it was. Bolt / Cone / Helix / Torus / arrow point along +Z;
	-- the toon volumes are Y-up.
	Meshes = {
		Bolt = { Id = 127365584556575, Center = Vector3.zero },
		Torus = { Id = 71999095563014, Center = Vector3.zero },
		TorusCore = { Id = 139627214269293, Center = Vector3.zero },
		Cone = { Id = 115221667247339, Center = Vector3.new(0, 0, 0.5) },
		Helix = { Id = 104931841613431, Center = Vector3.new(0, 0, 0.5) },
		StarBit = { Id = 123912095798310, Center = Vector3.zero },
		ToonCrown = { Id = 126800432529325, Center = Vector3.new(-0.045, 0.64, -0.075) },
		ToonCup = { Id = 132366233194598, Center = Vector3.new(0.02, 0.22, -0.02) },
		ToonRing = { Id = 81264781369974, Center = Vector3.zero },
		ToonSpikes = { Id = 110572524439079, Center = Vector3.new(-0.09, 0.41, -0.03) },
		ArrowCore = { Id = 137574398645363, Center = Vector3.new(0, 0, 0.88) },
		ArrowTrim = { Id = 90862052380252, Center = Vector3.new(0, 0.025, 1.115) },
		ArrowGlow = { Id = 98449727116242, Center = Vector3.new(0, 0, 0.865) },
	} :: { [string]: MeshDef },
	ArrowScale = 0.9, -- the sample's setArrowModel scale
	ArrowTrimColor = Color3.fromHex("C8D0E0"),
	ArrowCoreColor = Color3.fromHex("14161D"),

	-- Sounds (Orel 12-09 realistic rebuild, sfx-designer): real recordings only (wooden bow creak, leather snap,
	-- stick swishes, owner stab recordings, axe chop, stone crash, rubble, recorded low hit on the sub). One windup
	-- file per move on the sample clock (it holds every earlier beat: draws, releases, earlier hits, the sky, the
	-- rain) and one hit file from the big hit. LegendsOn group AUDIO ids; files: art/audio/archer-rune/realistic/.
	-- WindupAt = sample time of the windup file's first sample (the delivery trims leading silence; AR2's file
	-- starts at the charge, sample 0.2); HitPeak = the hit file's first transient.
	Sounds = {
		AR1 = {
			Windup = 98962592289301,
			Hit = 110565899914653,
			WindupFile = "ar1-windup.ogg",
			HitFile = "ar1-hit.ogg",
			HitPeak = 0.033,
			WindupAt = 0.045,
		},
		AR2 = {
			Windup = 124287759113953,
			Hit = 78771013805751,
			WindupFile = "ar2-windup.ogg",
			HitFile = "ar2-hit.ogg",
			HitPeak = 0.045,
			WindupAt = 0.2,
		},
		AR4 = {
			Windup = 89557958627857,
			Hit = 89677682148624,
			WindupFile = "ar4-windup.ogg",
			HitFile = "ar4-hit.ogg",
			HitPeak = 0.045,
			WindupAt = 0.045,
		},
		AR5 = {
			Windup = 86790718907825,
			Hit = 83658527869467,
			WindupFile = "ar5-windup.ogg",
			HitFile = "ar5-hit.ogg",
			HitPeak = 0.032,
			WindupAt = 0.13,
		},
		AR6 = {
			Windup = 73314525886807,
			Hit = 130041200147587,
			WindupFile = "ar6-windup.ogg",
			HitFile = "ar6-hit.ogg",
			HitPeak = 0.033,
			WindupAt = 0.07,
		},
		AR7 = {
			Windup = 124206053988225,
			Hit = 89282598953948,
			WindupFile = "ar7-windup.ogg",
			HitFile = "ar7-hit.ogg",
			HitPeak = 0.03,
			WindupAt = 0.1,
		},
		AR8 = {
			Windup = 83381493353508,
			Hit = 81928969873944,
			WindupFile = "ar8-windup.ogg",
			HitFile = "ar8-hit.ogg",
			HitPeak = 0.029,
			WindupAt = 0.0,
		},
	} :: {
		[string]: {
			Windup: number,
			Hit: number,
			WindupFile: string,
			HitFile: string,
			HitPeak: number,
			WindupAt: number,
			ChainHit: { At: { number }, Seconds: number }?,
		},
	},
	SoundVolume = 0.9,
	SoundRange = 80,

	-- Action -> sample move, and where in the sample's timeline the game's action sits. The sample time runs
	-- From -> Release over the action's real windup (compressed or stretched), then 1:1 from Release to To.
	-- AR1 is one sample for the 3-shot combo: each shot plays its own slice (the windup sound plays the same slice).
	Moves = {
		ArcherShot1 = { Move = "AR1", Part = 1, Seg = { From = 0, Release = 0.32, To = 0.68 } },
		ArcherShot2 = { Move = "AR1", Part = 2, Seg = { From = 0.45, Release = 0.68, To = 0.9 } },
		ArcherShot3 = { Move = "AR1", Part = 3, Seg = { From = 0.9, Release = 1.38, To = 2.6 } },
		ArcherPierce = { Move = "AR2", Part = 1, Seg = { From = 1.15, Release = 1.25, To = 3.2 } },
		ArcherSpecial = { Move = "AR4", Part = 1, Seg = { From = 0, Release = 0.32, To = 3.4 } },
		ArcherEscape = { Move = "AR5", Part = 1, Seg = { From = 0.22, Release = 0.78, To = 2.5 } },
		ClassArcherFan = { Move = "AR6", Part = 1, Seg = { From = 0.12, Release = 0.45, To = 2.7 } },
		ClassArcherMark = { Move = "AR7", Part = 1, Seg = { From = 0.1, Release = 0.7, To = 3.3 } },
		ClassArcherStorm = { Move = "AR8", Part = 1, Seg = { From = 0, Release = 0.4, To = 4 } },
	} :: { [string]: { Move: string, Part: number, Seg: Segment } },
	-- the Piercing Arrow's hold (ActionState "Charging", ChargeSeconds 1): the sample's charge .2 -> 1.15
	PierceCharge = { From = 0.2, To = 1.15 },
	CombatPrefix = "Archer", -- projectiles / hits of these actions are the archer's

	-- the sample's hit marks (HITS[move]): [time, big]
	Hits = {
		AR1 = { { 0.5, false }, { 0.86, false }, { 1.62, true } },
		AR2 = { { 1.32, false }, { 1.4, false }, { 1.5, true }, { 2.25, false } },
		AR4 = { { 0.95, false }, { 1.45, false }, { 1.95, false }, { 2.55, true } },
		AR5 = { { 0.62, false }, { 1.25, true } },
		AR6 = { { 0.66, true }, { 0.98, false } },
		AR7 = { { 0.86, true }, { 1.5, false }, { 2.1, true } },
		AR8 = { { 1.1, false }, { 1.6, false }, { 2.1, false }, { 3.05, true } },
	} :: { [string]: { { any } } },

	-- one effect per attacker per hit time (a hit on 5 targets is one impact stack)
	-- the clip's "Hit" KeyframeMarker drives the release (Orel 4.12: slower, longer clips); MaxWait = how
	-- long past the expected release the sample clock holds for a late marker
	ClipSync = {
		Enabled = true,
		Marker = "Hit", -- the arrow release (art/char/sample_moves: Hit = release(t) in the sample)
		ImpactMarker = "Impact", -- where the arrow lands
		MaxWait = 0.6,
		StrikeWait = 0.35,
		Slow = 1.2, -- ARI's natural pass: clips play 20% slower than the sample (SLOW in sample_to_r15.py)
		FollowClipPace = false, -- the sample keeps its own pace after the release (the clip may run longer)
		ImpactSnap = 0.4, -- an Impact marker snaps the clock to a sample landing at most this far away
		-- the sample's landing times (art/char/sample_moves/root/Archer_<move>.json `impacts` / Slow)
		Impacts = {
			AR1 = { 0.5, 0.861, 1.625 },
			AR2 = { 1.319, 1.403, 1.5, 2.25 },
			AR4 = { 0.944, 1.444, 1.944, 2.556 },
			AR5 = { 0.625, 1.25 },
			AR6 = { 0.667, 0.986 },
			AR7 = { 0.861, 1.5, 2.097 },
			AR8 = { 1.097, 1.597, 2.097, 3.056 },
		} :: { [string]: { number } },
	},
	-- hit() power multiplier: the game camera sits about 1.3x further from the target than the sample's
	-- close camera, so 1.3 gives the impact the sample's size on screen (QUINN 12-05: impacts read smaller)
	ImpactScale = 1.3,
	DedupeSeconds = 0.08,
	HitDrawSeconds = 2.2, -- a hit's layers are all over by then (the stake pops at +1.25)
	HitHoldSeconds = 1.3, -- a scene lives at least this long past its last hit (far shots land late)
	ArrowMinSeconds = 0.12, -- a point-blank arrow still shows this long
	Flight = { TrailSeconds = 0.14, TrailWidth = 0.24 },
	BowTipForward = 1.7, -- the nocked arrow's tip ahead of the drawing hand (sample bowTip)
	HandHeight = 1.5, -- release point height over the root when no bow hand is found

	-- hit-stop (sample warp(): .1 s on big hits, .05 s on small), visual only
	HitStop = { Enabled = true, Big = 0.1, Small = 0.05, Speed = 0.05 },
	-- camera (local player only): crunch() shake .14 x power
	Camera = { Range = 35, Shake = 0.14, ShakeDecay = 8 },
	-- post pulse (local screen) for crunch(): contrast spike, short
	Post = { Contrast = 0.3, Seconds = 0.05, Range = 45 },

	-- graphics tiers (SavedQualityLevel; Automatic: phones count as AutomaticPhone)
	AutomaticQuality = 6,
	AutomaticQualityPhone = 3,
	-- Live = particles in flight, Parts = every pooled volume shell, beam, sprite and decal. The low tier (phones)
	-- holds the VFX library's phone cap (VFXLibraryConfig.Budget.ParticlesInFlight.Phone = 220). 260 parts on
	-- PC ran out on multi-hit moves and cut the constellation / confetti / AR4 portal (QUINN 12-05).
	Quality = {
		{ Max = 3, Scale = 0.5, Lights = false, Extras = false, Live = 220, Parts = 320 }, -- low / phones: half the particles and storm arrows, no lights
		{ Max = 6, Scale = 0.75, Lights = true, Extras = true, Live = 500, Parts = 600 },
		{ Max = 10, Scale = 1, Lights = true, Extras = true, Live = 800, Parts = 900 },
	},
	-- Reserve: the last share of each budget is kept for the hero layers (the hit constellation, the AR4 sky
	-- portal and detonation dome); everything else stops at (1 - Reserve) of the budget, so on a phone the
	-- low-priority layers drop first.
	Budget = { Lights = 2, Reserve = 0.25 },

	-- MOTION layer (motion.js applyMotion, archer spec "acrobatic": strafe hops, slides, flips, spins, afterimages).
	-- Applied on the root joint (R15 Root Motor6D C0, or the rigged body's LowerTorso bone) in the sample's
	-- frame: dx = forward, dy = up, dz = right; pitch / yaw / roll in radians. Every client draws it.
	Motion = {
		Enabled = true,
		GhostTransparency = 0.8, -- the sample's ghost alpha .2, set colour
		GhostEvery = 0.04, -- sample: 5 ghosts .04 s apart
		GhostCount = 5,
		GhostFade = 0.2,
		MaxGhostParts = 16, -- per ghost: the biggest visible parts only
		SettleSeconds = 0.2, -- after the move's sample ends, the offsets ease back to rest
		-- Channels are sums of terms over the sample time t:
		--   { "kf", { {t, v, ease?}, ... } }   the engine's kf() (ease "eo" | "ei" | default "eio")
		--   { "arc", a, b, h }                 sin(pi (t - a) / (b - a)) * h inside [a, b]
		--   { "leap", a, b, h }                sin(pi * smoothstep(a, b, t)) * h inside [a, b]  (AR5's leap arc)
		-- lean (forward) is added to the pitch; twist / crouch / limb lifts stay with the clips.
		Specs = {
			AR1 = {
				dz = {
					{
						"kf",
						{
							{ 0, 0 },
							{ 0.36, 0 },
							{ 0.5, 0.9, "eo" },
							{ 0.72, 0.9 },
							{ 0.86, -0.5, "eo" },
							{ 0.9, -0.5 },
							{ 1.3, 0 },
						},
					},
				},
				dy = { { "arc", 0.36, 0.5, 0.5 }, { "arc", 0.72, 0.86, 0.5 } },
				dx = {
					{
						"kf",
						{ { 0, 0 }, { 0.9, 0 }, { 1.3, 1.3, "eo" }, { 1.38, 1.3 }, { 1.6, 0.5, "eo" }, { 2.6, 0.5 } },
					},
				},
				lean = { { "kf", { { 0, 0 }, { 0.95, 0 }, { 1.1, -0.25 }, { 1.38, -0.25 }, { 1.6, 0 } } } },
				ghosts = { { 0.36, 0.5 }, { 0.72, 0.86 }, { 0.95, 1.3 }, { 1.38, 1.6 } },
				dust = { 0.5, 0.86 },
				slide = { { 0.95, 1.3 }, { 1.4, 1.6 } },
			},
			AR2 = {
				dx = { { "kf", { { 0, 0 }, { 1.32, 0 }, { 1.7, -2.4, "eo" }, { 3.2, -2.4 } } } },
				dy = { { "arc", 1.32, 1.6, 0.7 } },
				pitch = { { "kf", { { 1.32, 0 }, { 1.45, -0.25, "eo" }, { 1.7, 0 } } } },
				lean = { { "kf", { { 0, 0 }, { 0.5, -0.25 }, { 1.3, -0.35 }, { 1.4, 0.1, "eo" }, { 2, 0 } } } },
				ghosts = { { 1.32, 1.75 } },
				dust = { 1.6 },
				slide = { { 1.6, 1.85 } },
			},
			AR4 = {
				dy = { { "arc", 0.05, 1.0, 2.4 } },
				pitch = { { "kf", { { 0, 0 }, { 0.08, 0 }, { 0.32, -0.35 }, { 0.5, -0.35 }, { 0.95, -2 * math.pi } } } },
				ghosts = { { 0.05, 1.0 } },
				dust = { 0.06, 1.0 },
				slide = {},
			},
			AR5 = {
				-- the pose's own leap: sin(pi k) * 2.8 high, k = smoothstep(.22, .78), pitched back in the air
				dy = { { "leap", 0.22, 0.78, 2.8 } },
				pitch = { { "leap", 0.22, 0.78, -0.6 } },
				ghosts = { { 0.2, 0.8 } },
				dust = { 0.2, 0.8 },
				slide = { { 0.8, 1.0 } },
			},
			AR6 = {
				yaw = { { "kf", { { 0, 0 }, { 0.12, 0 }, { 0.42, 2 * math.pi } } } },
				dy = { { "arc", 0.12, 0.42, 0.7 } },
				dx = { { "kf", { { 0, 0 }, { 0.45, 0 }, { 0.75, -1.2, "eo" } } } },
				ghosts = { { 0.12, 0.45 }, { 0.45, 0.75 } },
				dust = { 0.42 },
				slide = { { 0.45, 0.75 } },
			},
			AR7 = {
				dz = {
					{
						"kf",
						{
							{ 0, 0 },
							{ 0.15, 0 },
							{ 0.42, -1.8, "eo" },
							{ 1.4, -1.8 },
							{ 1.7, -0.6, "eo" },
							{ 3.3, -0.6 },
						},
					},
				},
				dy = { { "arc", 0.15, 0.42, 0.4 }, { "arc", 1.4, 1.7, 0.9 } },
				pitch = { { "kf", { { 1.4, 0 }, { 1.7, -2 * math.pi } } } },
				ghosts = { { 0.15, 0.45 }, { 1.4, 1.7 } },
				dust = { 0.42, 1.7 },
				slide = { { 0.42, 0.6 } },
			},
			AR8 = {
				dy = { { "kf", { { 0, 0 }, { 0.08, 0 }, { 0.38, 3.2, "eo" }, { 1.05, 3.5 }, { 1.35, 0, "ei" } } } },
				pitch = { { "kf", { { 0, 0 }, { 0.38, -0.35 }, { 1.0, -0.35 }, { 1.3, 0 } } } },
				ghosts = { { 0.08, 0.4 }, { 1.05, 1.36 } },
				dust = { 0.08, 1.35 },
				slide = {},
			},
		} :: { [string]: any },
	},

	-- ARMOUR SET look (the sample aura(), style B): a star at each bow tip, pulsing, on every archer
	Aura = { Enabled = true, StarSize = 0.5, Pulse = 0.2, GlowSize = 0.6, Retries = { 1, 3, 6 } },
}

return ArcherFXConfig
