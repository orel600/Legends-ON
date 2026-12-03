--!strict
-- Nir's combat-effect ideas, rebuilt with the VFX toolkit (Orel 3.12: "keep Nir's idea, new style").
-- The picks from the 3D sample page (claude.ai/artifact/EFEYEHRVGKZzco9MXVv5zj, source
-- art/vfx/nir-ideas-3d/fx_ideas.js), ported 1:1: same timings, sizes, colours and layers.
--   N1-B mage bolts     N2-C Cold Burst      N3-B smoke bomb       N4-C arrow
--   N5-B Ember Slash    N6-B Ignite          N7-A scorch pips      N8-B status marks
--   N9-B heal           N10-A crit           N11-A hit flash
-- Player: src/client/NirFX (NirKit = the toolkit primitives, NirFX = the effects + their events).
-- 1 stud = 1 unit of the sample page.
--
-- Textures: assets/vfx/nir/textures (white RGB, the shape in alpha; tinted in game). Upload each as a
-- group Image (LegendsOn) and put the IMAGE id here (docs/art/nir-vfx/upload-list.json). "" = not
-- uploaded yet: that particle / sprite layer is skipped (never an old texture in its place).

local C = Color3.fromHex

export type Palette = {
	Main: Color3,
	Hot: Color3,
	Core: Color3,
	Accent: Color3,
	Dark: Color3,
	Smoke: Color3,
	Tint: Color3,
}

local NirFxConfig = {
	Enabled = true,
	MaxDistance = 140, -- effects farther than this from the camera are not drawn
	OwnPostOnly = true, -- screen tint / contrast / shake only for YOUR own casts and hits

	Textures = {
		Ember = "rbxassetid://101405506310102", -- T_Ember.png, a spark (one image)
		Flash = "rbxassetid://95883280933272", -- FB_Flash.png, 4x4 flipbook (a star flash that grows and fades)
		Flame = "rbxassetid://121142824702022", -- FB_Flame.png, 4x4 flipbook
		Smoke = "rbxassetid://107086790888016", -- FB_Smoke.png, 4x4 flipbook (dark smoke: normal blend)
		Wisp = "rbxassetid://119602524396260", -- FB_Wisp.png, 4x4 flipbook
		Icons = "rbxassetid://85351439358567", -- AT_Icons.png, 4x4 atlas: 0 eye, 1 crosshair, 2 drop, 3 shield, 4 fangs, 5 gem, 6 plus, 7 star
		Frost = "rbxassetid://117260791495688", -- T_Frost.png, a frost star (ground decal)
		Glow = "rbxassetid://102717221507852", -- T_Glow.png, a soft round glow
	},

	-- Orel's colours: black, red, white, cyan, blue, purple (no orange in attacks).
	Palettes = {
		Mage = {
			Main = C("8a2bff"),
			Hot = C("4de8ff"),
			Core = C("ffffff"),
			Accent = C("1f4bff"),
			Dark = C("05050a"),
			Smoke = C("0d0820"),
			Tint = C("6a3bff"),
		} :: Palette,
		Assassin = {
			Main = C("ff1a2e"),
			Hot = C("ff6b7a"),
			Core = C("ffffff"),
			Accent = C("8a2bff"),
			Dark = C("05050a"),
			Smoke = C("140a1c"),
			Tint = C("c0102a"),
		} :: Palette,
		Archer = {
			Main = C("4de8ff"),
			Hot = C("bff6ff"),
			Core = C("ffffff"),
			Accent = C("1f4bff"),
			Dark = C("05050a"),
			Smoke = C("0a1220"),
			Tint = C("3ad0ff"),
		} :: Palette,
		Blood = { -- fire skills: red / black / white
			Main = C("ff1a2e"),
			Hot = C("ffffff"),
			Core = C("ffffff"),
			Accent = C("b0001a"),
			Dark = C("05050a"),
			Smoke = C("12040a"),
			Tint = C("ff2040"),
		} :: Palette,
		Heal = {
			Main = C("4de8ff"),
			Hot = C("bff6ff"),
			Core = C("ffffff"),
			Accent = C("1f4bff"),
			Dark = C("05050a"),
			Smoke = C("0a1220"),
			Tint = C("4de8ff"),
		} :: Palette,
	},
	-- Which palette a hero's hits use (by the player's Class attribute).
	ClassPalette = {
		Mage = "Mage",
		Assassin = "Assassin",
		Archer = "Archer",
		Warrior = "Assassin",
		Tank = "Assassin",
	} :: { [string]: string },

	-- Light pulse on an impact: Brightness = LightPower * power * e^(-age * decay) (sample: 11 * pw).
	LightPower = 2.2,
	LightRange = 14,

	-- N1-B: an energy ball (hex shell) with a ring round it flies from the staff crystal to each
	-- monster hit; a ring opens at the crystal on release; the hit is a shell + ring + shards.
	Bolt = {
		Actions = "^MageCombo",
		WaitForHitSeconds = 0.12, -- after the windup, wait this long for the server's hits
		FlySeconds = 0.32,
		Arc = 0.8, -- studs up at mid-flight
		BallRadius = 0.38,
		RingRadius = 0.7, -- + 0.2 * sin(t * 40)
		MuzzleSeconds = 0.16,
		MuzzleRadius = { 0.2, 1.1 },
		HitPower = 0.8,
		FizzleStuds = 10, -- no hit: flies this far along the facing and pops small
	},

	-- N2-C: a frost orb rises over the spot with three trails circling it; it slams down: frost star
	-- on the ground, a shockwave ring, nine cracks of light running out, a light pillar, a screen chill.
	ColdBurst = {
		-- The sample's orb rises 0.65 s; the server freezes at the marker, so in game the orb flies
		-- crystal -> over the spot in RiseSeconds and the slam lands with the freeze.
		RiseSeconds = 0.2,
		DropSeconds = 0.05,
		OrbHeight = { 2.6, 6.5 },
		OrbGrow = { 0.2, 1.2 },
		Cracks = 9,
		CrackWidth = 0.5,
		PillarHeight = 9,
		PillarSeconds = 0.6,
		RingSeconds = 0.5,
		FrostFadeAt = { 1.4, 2.1 },
		FreezeSeconds = 2.1, -- monsters glow ice-blue this long after the slam
	},

	-- N3-B: the bomb: a black dome with a violet shell swells and thins away, a violet ground ring,
	-- small stones thrown; the vanished hero is a ghost with a violet glow, back with a violet pop.
	Smoke = {
		DomeSeconds = 0.5,
		DomeRadius = { 0.5, 3.8 }, -- scaled by the skill radius / 3.8 (at least 1)
		ThinAt = { 1.4, 2.0 },
		RingSeconds = 0.4,
		RingRadius = 4.4,
		Stones = 8,
		Ghost = 0.82, -- how see-through the vanished hero is
		GhostGlow = 0.6,
		PopSeconds = 0.3,
		PopRadius = { 0.4, 2 },
	},

	-- N4-C: a white-to-cyan ribbon behind every arrow and a thin beam along its path, a ring at the
	-- bow on release, and at the hit a flash drawn ON TOP of the monster + crossed beams.
	Arrow = {
		TrailSeconds = 0.12,
		TrailWidth = 0.32,
		PathBeamWidth = 0.25,
		ReleaseSeconds = 0.15,
		HitPower = 0.9,
	},

	-- N5-B: a solid crescent opens along the swing (white-hot leading edge, a deep-red outer arc),
	-- dark shards at the hit, a short warm screen tint on your own slash.
	EmberSlash = {
		LeadSeconds = 0.14, -- the crescent starts this long before the hit moment
		OpenSeconds = 0.22,
		FadeAt = { 0.24, 0.57 }, -- after it starts
		Radius = 2.6,
		ArcRadians = math.pi * 0.95,
		HitPower = 0.9,
	},

	-- N6-B: a fire ball swells (white core), a fire pillar rises, a ground ring, stones thrown.
	Ignite = {
		BallSeconds = 0.4,
		BallRadius = { 0.6, 2.6 }, -- scaled by the radius / 11
		PillarSeconds = 1.1,
		PillarHeight = { 7, 9 },
		RingSeconds = 0.55,
		RingRadius = 4.2,
		Stones = 8,
	},

	-- N7-A: up to 3 little flames (flipbook) over a monster; full = they pulse white-hot + "SLASH!".
	Scorch = {
		Height = 2.4, -- studs above the monster's top
		Spacing = 0.9,
		FlameSize = 1,
		PopSeconds = 0.2,
		PulseSpeed = 14,
		SlashText = "SLASH!",
	},

	-- N8-B: an icon over the head with two floating rings; Hunter's Mark adds four orbiting spikes;
	-- the hero's shield is a hex dome; fury makes the hero glow red.
	Marks = {
		Height = 2.2, -- over the model's top
		IconSize = 0.9,
		Spacing = 1.3,
		ShieldRadius = 2.6,
		ShieldSquash = 1.25,
		FuryGlow = 0.35,
	},

	-- N9-B: three rings rise round a healing hero, a light column; "+N" for a big heal.
	Heal = {
		MinStep = 0.5, -- health gained since the last check before it shows
		Seconds = 0.6, -- keeps going this long after the last gain
		RingRadius = 1.9,
		RingRise = 5,
		PillarHeight = 6,
		BigRatio = 0.25, -- a heal this share of max health within BigWindow shows "+N"
		BigWindow = 1.2,
		NumberColor = C("bff6ff"),
		MaxHeroes = 6,
	},

	-- N10-A: a dark star behind, a flash, many sparks, a star icon.
	Crit = {
		Sparks = 24,
		FlashSize = { 2.4, 4.6 },
		StarSize = { 2.6, 5 },
		IconSize = 2.2,
	},

	-- N11-A: every landed hit by a hero: a small flash, a dark star, sparks, a faint flash of the monster.
	HitFlash = {
		Power = 0.75,
		BodyFlash = 0.5,
		MinGapSeconds = 0.06, -- per monster (multi-hits, ticks)
	},

	-- ===================================================================== round 2 (NirMore)
	-- Picked and built straight in the toolkit (coordinator 3.12: "pick the best variant yourself"):
	-- a black core with a purple / red wrap where it fits; ice = cyan / white, storm = blue / violet.

	-- Gear powers (server GearService sends SkillFx Gear*; the barrier comes from the Barrier attribute).
	Gear = {
		FreezeSpikes = 5,
		ChainSeconds = 0.28,
		ChainWidth = 0.45,
		BiteSeconds = 0.22,
		SplashSeconds = 0.35,
		DrainSeconds = 0.35,
		BurnRate = 14, -- flames per second while it burns
		BlastSeconds = 0.4,
		BarrierRadius = 3.2,
	},

	-- Kill burst (KillJuice): every open-world kill.
	Kill = {
		FlashSize = { 2.4, 5 },
		StarSize = { 3, 5.5 },
		Sparks = 14,
		ChunkSpeed = 9,
		ChunkLife = 0.7,
		RingSeconds = 0.5,
	},

	-- Boss / leader fights (BossFightFx).
	Boss = {
		DustCount = 10,
		PillarSeconds = 2.4,
		RageRate = 18,
		FountainLife = 1.6,
	},

	-- Weapon skills: Frost Lance, Chain Bolt (+ Shatter, Overload, the chain), chill / static pips,
	-- the ice block on a frozen monster.
	Weapon = {
		LanceSpikes = 9,
		LanceSeconds = 0.25, -- the lance runs its whole range in this
		LanceHold = 0.7,
		ShatterShards = 14,
		OverloadBolts = 6,
		ChainLinkDelay = 0.04,
		PipSize = 0.8,
		PipSpacing = 0.8,
		PipRowUp = 0.9, -- each element row sits this much above the last
	},

	-- Class skills (Archer, Mage, Assassin; Warrior and Tank have their own sets).
	Class = {
		FanSeconds = 0.22,
		MarkSeconds = 0.35,
		StormStreaks = 7,
		MissileSeconds = 0.38,
		MeteorHeight = 26,
		StepPuff = 1.6,
	},
}

return NirFxConfig
