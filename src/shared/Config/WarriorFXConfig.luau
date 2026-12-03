--!strict
-- The Warrior's rebuilt VFX and SFX (Orel's Phase 2 brief, 3.12.2026; ARI's audit, docs/art/
-- warrior-vfx-audit.md). Every colour, count, timing and asset id lives here, so tuning needs no
-- code edit. The client module is src/client/VFX/WarriorFX.luau.
--
-- UseNew = false keeps the LEGACY Warrior effects (StormrendFX, CombatVFX's impact, SoundFX's
-- Warrior sounds) exactly as they are. true hands the actions in Actions below to WarriorFX and
-- silences the legacy path for them. One flag; Studio can override it per session with the
-- ReplicatedStorage attribute "WarriorFXUseNew" (the /dbg wfx harness sets it).
--
-- Asset ids: "" = that layer is skipped (ARI fills them in as they are uploaded to the LegendsOn
-- group). The old ids the legacy path uses are kept under *_legacy, never deleted.
-- BOB PLACEHOLDER: counts, sizes and timings until ARI's recipes and the Studio look check.

local WarriorFXConfig = {
	UseNew = false,
	-- true once ARI's *_Strike clips carry the "Hit" KeyframeMarker at frame 0: the swing then syncs to
	-- GetMarkerReachedSignal("Hit"). false = the strike phase start (the same frame) drives it.
	HitMarkers = true, -- ARI's clips v2 carry it (1402e10); a clip without it strikes at its recovery start

	-- Which actions WarriorFX owns when UseNew is on (by pattern), and their swing / impact recipes.
	-- The combo's last step (ComboNext nil: hit 3, or hit 4 with the 4-hit pick) takes the Finisher ones.
	-- The strike is the clip's (CharacterAnimator phases / "Hit" marker) when one plays, else the
	-- server's ActionState turning "Active" (skills have no clips): never a client timer.
	Actions = {
		{
			Pattern = "^WarriorCombo%d+$",
			Swing = "Cut",
			Impact = "Hit",
			FinisherSwing = "Finisher",
			FinisherImpact = "Heavy",
		},
		-- Q3: Piercing Lunge, or Rising Cut (the Launcher pick)
		{
			Pattern = "^WarriorSpecial$",
			Pick = { Name = "Special", Value = "Lunge" },
			Swing = "Lunge",
			Impact = "Pierce",
		},
		{
			Pattern = "^WarriorSpecial$",
			Pick = { Name = "Special", Value = "Launcher" },
			Swing = "Finisher",
			Impact = "Hit",
		},
		-- Q2: the charged Whirlwind release, or Overhead Break
		{ Pattern = "^WarriorCharge$", Pick = { Name = "Charge", Value = "Spin" }, Swing = "Spin", Impact = "Hit" },
		{
			Pattern = "^WarriorCharge$",
			Pick = { Name = "Charge", Value = "Overhead" },
			Swing = "Finisher",
			Impact = "Heavy",
		},
		-- the three class skills
		{ Pattern = "^ClassWarriorWhirl$", Swing = "Whirl", Impact = "Hit" },
		{ Pattern = "^ClassWarriorCry$", Swing = "Cry", Impact = "Hit" },
		{ Pattern = "^ClassWarriorSkyfall$", Swing = "Skyfall", Impact = "Heavy" },
	} :: {
		{
			Pattern: string,
			Pick: { Name: string, Value: string }?, -- only with this kit pick (Kits.choicesFor("Warrior"))
			Swing: string,
			Impact: string,
			FinisherSwing: string?,
			FinisherImpact: string?,
		}
	},

	-- The approved preview's palette (claude.ai/artifact/SeUHMdCxo3B23zp7Kzhz8b, WN1-WN6; Orel 3.12:
	-- "more black and red"): red bodies with black shadows, cyan / white edges, a little purple.
	Colors = {
		Edge = Color3.fromRGB(77, 232, 255), -- cyan #4DE8FF: the cut's edge, glints
		Body = Color3.fromRGB(176, 18, 42), -- deep red #B0122A: cut bodies, trails, the rest glow
		Energy = Color3.fromRGB(138, 43, 255), -- purple #8A2BFF: a little, the stun stars
		Core = Color3.fromRGB(255, 255, 255), -- white: cores, flashes, the finisher's edge
		Dark = Color3.fromRGB(5, 5, 10), -- black #05050A: shadows, shockwaves, shards, smoke
		Parry = Color3.fromRGB(255, 26, 46), -- red #FF1A2E: the parry
		Fury = Color3.fromRGB(255, 26, 46), -- red #FF1A2E: rings, sparks, cracks
		Ember = Color3.fromRGB(255, 120, 40), -- orange: the rising embers' end colour
	},
	Body_legacy = Color3.fromRGB(31, 75, 255), -- the blue body before the preview pass (kept)

	-- Graphics quality (UserGameSettings.SavedQualityLevel, 1-10; 0 = Automatic) -> scale on every
	-- particle count, and whether the one short light per effect is allowed.
	Quality = {
		{ Max = 3, Scale = 0.4, Lights = false },
		{ Max = 7, Scale = 0.7, Lights = true },
		{ Max = 10, Scale = 1, Lights = true },
	},
	AutomaticQuality = 5, -- what "Automatic" (0) counts as on a computer or console: the middle tier
	AutomaticQualityPhone = 3, -- ...and on a touch-only device: the low tier (no lights)

	-- Hard phone budgets (the brief).
	Budget = {
		ParticlesPerEffect = 40,
		ParticlesWholeKit = 120, -- live, all Warriors on this client together
		LightsPerEffect = 1,
		LightsAtOnce = 2, -- live impact / cast lights on this client (a 10-target spin lights 2)
		SoundLayersPerAction = 3,
		SoundsAtOnce = 6,
		CleanupSlackSeconds = 0.5, -- every instance gone within its lifetime + this
	},

	-- ARI's textures (LegendsOn group images, art/import/warrior-fx-ids.json; the image ids, never the
	-- decal ids). "" = the emitter's default sprite. Flipbooks (512 px, 4x4) play once per particle.
	Textures = {
		Slash = "rbxassetid://120609792590787",
		Smear = "rbxassetid://90038384412735",
		Spark = "rbxassetid://114178276793211",
		Shard = "rbxassetid://81071048770661",
		Smoke = "rbxassetid://81561408116703",
		Flash = "rbxassetid://105105543735369",
		StarburstRing = "rbxassetid://111924641094393",
		CrackDecal = "rbxassetid://80224786037909",
		ParryX = "rbxassetid://71053878790028",
		GuardRipple = "rbxassetid://111870088963743",
		Ring = "rbxassetid://84969929417848",
		Glow = "rbxassetid://92499677428140",
	} :: { [string]: string },
	Flipbooks = { Smear = true, Flash = true, ParryX = true, GuardRipple = true } :: { [string]: boolean },

	-- ARI's meshes v2 (e221241: flat in XZ, Y up). They import clamped to 2048 studs with the right
	-- proportions, so the size is set here: Ratio = X / Z of the mesh (Z is its long side). Made on
	-- the client once (AssetService:CreateMeshPartAsync); if that fails a recipe keeps its ring part.
	Meshes = {
		SlashCrescent = { Id = "rbxassetid://71123160055974", Ratio = 1238.926 / 2048 },
		ShockRing = { Id = "rbxassetid://80517210484854", Ratio = 1 },
		ImpactCrescent = { Id = "rbxassetid://105367208368892", Ratio = 1397.626 / 2048 },
		ParryStarRing = { Id = "rbxassetid://103107993096013", Ratio = 1 },
		GroundCrack = { Id = "rbxassetid://108040246197312", Ratio = 1981.34 / 2048 },
	} :: { [string]: { Id: string, Ratio: number } },
	MeshThickness = 0.05,
	-- true if the slash crescent bulges backwards in game (its open side to the front): turns it 180.
	CrescentFlip = false,

	-- The blade trail on Stormrend during the strike (sword attachments from StormrendBuilder).
	Trail = {
		From = "VFX_Blade",
		To = "VFX_Tip",
		Lifetime = 0.14,
		WidthScale = 1,
		LightEmission = 0.8,
		Texture = "rbxassetid://120609792590787", -- ARI's T_SlashGradient
		Texture_legacy = "",
	},

	-- The sword at rest (step 4), on the client only: the builder makes no lights when UseNew is on.
	-- Only Warriors within NearStuds of the camera show it; the rest emitters' rate is scaled by
	-- quality, and the one rest light is skipped at quality <= 3 (Quality[1].Lights).
	Rest = {
		NearStuds = 60,
		ScanSeconds = 0.5, -- how often near / far and the quality are checked (no per-frame work)
		Light = { Attachment = "BladeLight", Color = "Body", Brightness = 1.8, Range = 9 },
		-- Tints for the VFX Studio rest emitters (by name), palette keys, start -> end of life.
		Tints = {
			VFXSparks = { "Edge", "Body" },
			VFXHaze = { "Body", "Energy" },
			VFXEmbers = { "Energy", "Edge" },
		} :: { [string]: { string } },
	},

	-- Swing recipes, at the strike. TrailColor nil = no blade trail (Battle Cry is a roar, not a cut).
	-- Trail colours along its length: TrailTip (fresh) -> TrailColor -> black (its tail).
	-- Crescent = ARI's SlashCrescent mesh in front of the Warrior (WN1): Color body, Shadow a bigger
	-- black one under it, Edge a slightly bigger bright one between; Length studs, Forward / Height from
	-- the root, Tilt degrees (the combo alternates its sign each cut), Sweep degrees it turns while
	-- it grows and fades over Seconds.
	-- Cast = an Impacts recipe played at the Warrior's own feet at the strike (rings, the landing).
	Swings = {
		Cut = {
			TrailColor = "Body",
			TrailTip = "Edge",
			Sound = "Swing",
			Crescent = {
				Color = "Body",
				Shadow = "Dark",
				Edge = "Edge",
				Length = 8,
				Forward = 3,
				Height = 0.6,
				Tilt = 18,
				Sweep = 50,
				Seconds = 0.2,
			},
		},
		Finisher = { -- red with a white edge, bigger and steeper (the finisher, Rising Cut, Overhead)
			TrailColor = "Fury",
			TrailTip = "Core",
			Sound = "SwingHeavy",
			Crescent = {
				Color = "Fury",
				Shadow = "Dark",
				Edge = "Core",
				Length = 12,
				Forward = 3.5,
				Height = 0.9,
				Tilt = 35, -- (QUINN 3.12: steeper read edge-on from the default camera)
				Sweep = 70,
				Seconds = 0.26,
			},
		},
		Lunge = { -- WN4: a red streak with a cyan core
			TrailColor = "Fury",
			TrailTip = "Edge",
			Sound = "Lunge",
			Crescent = {
				Color = "Fury",
				Shadow = "Dark",
				Edge = "Edge",
				Length = 9,
				Forward = 4,
				Height = 0.4,
				Tilt = 0,
				Sweep = 0,
				Seconds = 0.18,
			},
		},
		Spin = { TrailColor = "Fury", TrailTip = "Edge", Sound = "Spin", Cast = "SpinRing" },
		-- the Whirlwind skill: its wind-up whoosh at the strike, the release in its ring
		Whirl = { TrailColor = "Fury", TrailTip = "Edge", Sound = "WhirlCharge", Cast = "WhirlRing" },
		Cry = { Sound = "Cry", Cast = "CryRing" },
		Skyfall = { TrailColor = "Fury", TrailTip = "Core", Sound = "SwingHeavy", Cast = "SkyfallLand" },
	} :: { [string]: any },

	-- Impact recipes, at hitPos on the server's confirm. Counts before the quality scale; each recipe
	-- must stay within Budget.ParticlesPerEffect at scale 1 (WarriorFX checks and trims).
	-- Particle layers (texture): Flash (Flash flipbook), Star (StarburstRing), Cross (ParryX
	-- flipbook), Ripple (GuardRipple flipbook), Sparks / Glints / Stars (Spark), Shards (Shard),
	-- Smoke (Smoke), Embers (Glow). Color2 = the colour at the end of life; Rise = studs/s^2 upwards
	-- (negative falls); Emission = LightEmission (default 1, 0 for Dark).
	-- Meshes: Mesh (Meshes above), Color, Outline (a bigger black one behind), From -> To studs over
	-- Seconds, Face = "Camera" (faces the viewer, random roll) / "Flat" (level, Lift studs up) /
	-- "Ground" (on the ground under the hit), Start = first transparency. Ring = the plain ring part,
	-- played only when the recipe's meshes cannot be made. Shake = the local camera, when the local
	-- player is within Shake.Studs. HitFlash = the target lights white for Seconds.
	Impacts = {
		Hit = { -- WN2
			Flash = { Count = 1, Size = 4, Color = "Core", Lifetime = 0.14 },
			Star = { Count = 1, Size = 5, Color = "Dark", Lifetime = 0.18 },
			Sparks = { Count = 10, Size = 0.5, Color = "Core", Color2 = "Fury", Speed = 32, Lifetime = 0.3 },
			Glints = { Count = 5, Size = 0.4, Color = "Edge", Speed = 26, Lifetime = 0.25 },
			Shards = { Count = 5, Size = 0.45, Color = "Dark", Speed = 20, Rise = -30, Lifetime = 0.35 },
			Smoke = { Count = 2, Size = 2.5, Color = "Dark", Speed = 3, Lifetime = 0.5 },
			Embers = { Count = 5, Size = 0.3, Color = "Fury", Color2 = "Ember", Speed = 6, Rise = 12, Lifetime = 0.6 },
			Meshes = {
				{
					Mesh = "ShockRing",
					Color = "Fury",
					Outline = "Dark",
					From = 1.5,
					To = 7,
					Seconds = 0.22,
					Face = "Camera",
				},
			},
			Ring = { Color = "Fury", Outline = "Dark", From = 1, To = 6, Seconds = 0.2, Thickness = 0.2, Start = 0 },
			Light = { Brightness = 3, Range = 8, Color = "Fury", Seconds = 0.08 },
			HitFlash = { Seconds = 0.08 },
			Sounds = { "HitBody" },
		},
		Heavy = { -- the finisher (WN1 + WN2): red ring, black shockwave, red cracks, shake
			Flash = { Count = 1, Size = 6, Color = "Core", Lifetime = 0.16 },
			Star = { Count = 1, Size = 8, Color = "Dark", Lifetime = 0.22 },
			Sparks = { Count = 14, Size = 0.6, Color = "Core", Color2 = "Fury", Speed = 38, Lifetime = 0.35 },
			Glints = { Count = 6, Size = 0.45, Color = "Edge", Speed = 30, Lifetime = 0.3 },
			Shards = { Count = 8, Size = 0.55, Color = "Dark", Speed = 24, Rise = -35, Lifetime = 0.45 },
			Smoke = { Count = 4, Size = 3.2, Color = "Dark", Speed = 4, Lifetime = 0.65 },
			Embers = { Count = 6, Size = 0.35, Color = "Fury", Color2 = "Ember", Speed = 8, Rise = 14, Lifetime = 0.7 },
			Meshes = {
				{
					Mesh = "ShockRing",
					Color = "Fury",
					Outline = "Dark",
					From = 2,
					To = 13,
					Seconds = 0.3,
					Face = "Camera",
				},
				{ Mesh = "ShockRing", Color = "Dark", From = 2, To = 16, Seconds = 0.35, Face = "Ground", Start = 0.1 },
				{ Mesh = "GroundCrack", Color = "Fury", From = 9, To = 10, Seconds = 0.9, Face = "Ground" },
			},
			Ring = { Color = "Fury", Outline = "Dark", From = 1, To = 11, Seconds = 0.25, Thickness = 0.4, Start = 0 },
			Light = { Brightness = 5, Range = 12, Color = "Fury", Seconds = 0.12 },
			HitFlash = { Seconds = 0.1 },
			Shake = { Seconds = 0.3, Strength = 0.7, Studs = 40 },
			Sounds = { "FinisherBody", "Lightning" },
		},
		Blocked = { -- WN5: a red flash and ripple on the guard, black shards, the metal ring
			Flash = { Count = 1, Size = 2.6, Color = "Fury", Lifetime = 0.12 },
			Ripple = { Count = 1, Size = 5, Color = "Fury", Lifetime = 0.4 },
			Sparks = { Count = 10, Size = 0.4, Color = "Core", Color2 = "Fury", Speed = 26, Lifetime = 0.25 },
			Shards = { Count = 5, Size = 0.35, Color = "Dark", Speed = 16, Rise = -25, Lifetime = 0.3 },
			Light = { Brightness = 2, Range = 6, Color = "Fury", Seconds = 0.06 },
			Sounds = { "BlockRing" },
		},
		Parried = { -- WN6: the white X, a red star ring outlined black, stun stars, the screen darkens
			Cross = { Count = 1, Size = 6, Color = "Core", Lifetime = 0.35 },
			Flash = { Count = 1, Size = 5, Color = "Core", Lifetime = 0.14 },
			Sparks = { Count = 12, Size = 0.5, Color = "Core", Color2 = "Parry", Speed = 30, Lifetime = 0.3 },
			Shards = { Count = 6, Size = 0.4, Color = "Dark", Speed = 20, Rise = -30, Lifetime = 0.35 },
			Stars = { Count = 6, Size = 0.5, Color = "Energy", Color2 = "Fury", Speed = 4, Rise = 3, Lifetime = 0.8 },
			Meshes = {
				{
					Mesh = "ParryStarRing",
					Color = "Parry",
					Outline = "Dark",
					From = 2,
					To = 9,
					Seconds = 0.3,
					Face = "Camera",
				},
			},
			Ring = { Color = "Parry", Outline = "Dark", From = 1, To = 7, Seconds = 0.2, Thickness = 0.2, Start = 0 },
			Light = { Brightness = 5, Range = 10, Color = "Parry", Seconds = 0.1 },
			Sounds = { "Parry", "Stun" }, -- the parry, then the attacker's stun
			-- Client-only post pulse for the PARRIER only (the screen darkens, WN6), never permanent.
			Pulse = { Seconds = 0.3, Brightness = -0.2, Contrast = 0.3, Saturation = -0.4, TintColor = "Parry" },
		},
		Pierce = { -- WN4: a white flash and a red cut line on the enemy
			Flash = { Count = 1, Size = 4, Color = "Core", Lifetime = 0.12 },
			Sparks = { Count = 12, Size = 0.45, Color = "Core", Color2 = "Fury", Speed = 36, Lifetime = 0.25 },
			Glints = { Count = 5, Size = 0.35, Color = "Edge", Speed = 30, Lifetime = 0.22 },
			Shards = { Count = 5, Size = 0.4, Color = "Dark", Speed = 22, Rise = -30, Lifetime = 0.3 },
			Meshes = {
				{
					Mesh = "ImpactCrescent",
					Color = "Fury",
					Outline = "Dark",
					From = 4,
					To = 6,
					Seconds = 0.3,
					Face = "Camera",
				},
			},
			Light = { Brightness = 4, Range = 9, Color = "Fury", Seconds = 0.08 },
			HitFlash = { Seconds = 0.08 },
			Sounds = { "HitBody" },
		},
		-- Casts (at the Warrior's feet, at the strike). WN3: a 360 red / black slash ring at chest
		-- height, glowing red cracks, black debris, a shake.
		SpinRing = {
			Flash = { Count = 1, Size = 6, Color = "Fury", Lifetime = 0.14 },
			Sparks = { Count = 14, Size = 0.6, Color = "Core", Color2 = "Fury", Speed = 34, Lifetime = 0.35 },
			Glints = { Count = 6, Size = 0.45, Color = "Edge", Speed = 30, Lifetime = 0.3 },
			Shards = { Count = 8, Size = 0.5, Color = "Dark", Speed = 26, Rise = -30, Lifetime = 0.5 },
			Smoke = { Count = 6, Size = 3.4, Color = "Dark", Speed = 10, Lifetime = 0.55 },
			Meshes = {
				{
					Mesh = "ShockRing",
					Color = "Fury",
					Outline = "Dark",
					From = 3,
					To = 18,
					Seconds = 0.35,
					Face = "Flat",
					Lift = 2.5,
				},
				{ Mesh = "GroundCrack", Color = "Fury", From = 11, To = 12, Seconds = 0.9, Face = "Ground" },
			},
			Ring = { Color = "Fury", Outline = "Dark", From = 3, To = 18, Seconds = 0.35, Thickness = 0.5, Start = 0 },
			Light = { Brightness = 5, Range = 14, Color = "Fury", Seconds = 0.15 },
			Shake = { Seconds = 0.25, Strength = 0.5, Studs = 30 },
			Sounds = {},
		},
		WhirlRing = { -- the Whirlwind skill's ring (as SpinRing) and its release sound
			Flash = { Count = 1, Size = 6, Color = "Fury", Lifetime = 0.14 },
			Sparks = { Count = 14, Size = 0.6, Color = "Core", Color2 = "Fury", Speed = 34, Lifetime = 0.35 },
			Glints = { Count = 6, Size = 0.45, Color = "Edge", Speed = 30, Lifetime = 0.3 },
			Shards = { Count = 8, Size = 0.5, Color = "Dark", Speed = 26, Rise = -30, Lifetime = 0.5 },
			Smoke = { Count = 6, Size = 3.4, Color = "Dark", Speed = 10, Lifetime = 0.55 },
			Meshes = {
				{
					Mesh = "ShockRing",
					Color = "Fury",
					Outline = "Dark",
					From = 3,
					To = 18,
					Seconds = 0.35,
					Face = "Flat",
					Lift = 2.5,
				},
				{ Mesh = "GroundCrack", Color = "Fury", From = 11, To = 12, Seconds = 0.9, Face = "Ground" },
			},
			Ring = { Color = "Fury", Outline = "Dark", From = 3, To = 18, Seconds = 0.35, Thickness = 0.5, Start = 0 },
			Light = { Brightness = 5, Range = 14, Color = "Fury", Seconds = 0.15 },
			Shake = { Seconds = 0.25, Strength = 0.5, Studs = 30 },
			Sounds = { "Spin" }, -- the release
		},
		CryRing = {
			Flash = { Count = 1, Size = 7, Color = "Fury", Lifetime = 0.18 },
			Sparks = { Count = 16, Size = 0.6, Color = "Core", Color2 = "Fury", Speed = 26, Lifetime = 0.45 },
			Shards = { Count = 10, Size = 0.5, Color = "Dark", Speed = 22, Rise = -25, Lifetime = 0.45 },
			Embers = { Count = 8, Size = 0.4, Color = "Fury", Color2 = "Ember", Speed = 6, Rise = 14, Lifetime = 0.8 },
			Meshes = {
				{
					Mesh = "ShockRing",
					Color = "Fury",
					Outline = "Dark",
					From = 3,
					To = 20,
					Seconds = 0.4,
					Face = "Flat",
					Lift = 2.5,
				},
				{ Mesh = "ShockRing", Color = "Dark", From = 3, To = 22, Seconds = 0.45, Face = "Ground", Start = 0.1 },
			},
			Ring = { Color = "Fury", Outline = "Dark", From = 3, To = 20, Seconds = 0.4, Thickness = 0.6, Start = 0 },
			Light = { Brightness = 6, Range = 16, Color = "Fury", Seconds = 0.18 },
			Shake = { Seconds = 0.2, Strength = 0.4, Studs = 30 },
			Sounds = {},
		},
		SkyfallLand = {
			Flash = { Count = 1, Size = 6, Color = "Core", Lifetime = 0.16 },
			Star = { Count = 1, Size = 8, Color = "Dark", Lifetime = 0.22 },
			Sparks = { Count = 14, Size = 0.55, Color = "Core", Color2 = "Fury", Speed = 32, Lifetime = 0.35 },
			Shards = { Count = 8, Size = 0.5, Color = "Dark", Speed = 24, Rise = -30, Lifetime = 0.45 },
			Smoke = { Count = 6, Size = 3, Color = "Dark", Speed = 6, Lifetime = 0.6 },
			Meshes = {
				{ Mesh = "ShockRing", Color = "Dark", From = 2, To = 16, Seconds = 0.35, Face = "Ground", Start = 0.1 },
				{
					Mesh = "ShockRing",
					Color = "Fury",
					Outline = "Dark",
					From = 2,
					To = 12,
					Seconds = 0.3,
					Face = "Flat",
					Lift = 0.4,
				},
				{ Mesh = "GroundCrack", Color = "Fury", From = 11, To = 12, Seconds = 1, Face = "Ground" },
			},
			Ring = { Color = "Fury", Outline = "Dark", From = 2, To = 12, Seconds = 0.3, Thickness = 0.4, Start = 0 },
			Light = { Brightness = 5, Range = 14, Color = "Fury", Seconds = 0.14 },
			Shake = { Seconds = 0.35, Strength = 0.8, Studs = 40 },
			Sounds = { "Skyfall" }, -- the landing (the Heavy impact on a target adds its own; 3 per action)
		},
	} :: { [string]: any },

	-- WN5, the guard bubble (Orel's guard B): while a Warrior's ActionState is "Guarding", a dark
	-- sphere with a red force-field skin around him, and the GuardRaise sound as it goes up. One part
	-- pair per guarding Warrior, gone when the guard drops.
	Guard = {
		Radius = 2.4, -- (QUINN 3.12: about 2/3 of the first 3.6, it swallowed the enemy in front)
		Skin = "Fury", -- the ForceField-material shell
		SkinTransparency = 0.35,
		Inner = "Dark",
		InnerTransparency = 0.78,
		GrowSeconds = 0.15,
		Sound = "GuardRaise",
	},

	-- Sounds: every key is a list of variants (>= 3 for frequent ones), played with a random pitch.
	-- Real takes (ElevenLabs, LegendsOn group audio, MAX 3.12). One take per key for now; more
	-- variants go in the same lists. An empty list falls back to SoundPlaceholders.
	Sounds = {
		Swing = { "rbxassetid://138363815830821" }, -- swing_light
		SwingHeavy = { "rbxassetid://78541496983450" }, -- swing_heavy (finisher, Overhead, Skyfall)
		HitTransient = {} :: { string },
		HitBody = { "rbxassetid://79068773141189" }, -- hit
		HitThump = {} :: { string },
		FinisherBody = { "rbxassetid://137445235746004" }, -- hit_finisher
		BlockRing = { "rbxassetid://97146165876043" }, -- block
		Parry = { "rbxassetid://129837006057004" }, -- parry
		Stun = { "rbxassetid://100509177868388" }, -- stun
		GuardRaise = { "rbxassetid://110865869751318" }, -- guard_raise (the WN5 bubble)
		Lightning = { "rbxassetid://117679309349025" }, -- lightning (the finisher, Skyfall)
		Lunge = { "rbxassetid://100906692795131" }, -- lunge
		Spin = { "rbxassetid://85100135388220" }, -- whirl_release
		WhirlCharge = { "rbxassetid://128488358458169" }, -- whirl_charge
		Cry = {} :: { string }, -- Battle Cry: placeholder until its own take
		Skyfall = { "rbxassetid://137445235746004" }, -- hit_finisher (the landing)
	} :: { [string]: { string } },
	-- PLACEHOLDERS until ARI's takes land (MAX 3.12: placeholders, swap the ids later): Roblox's
	-- built-in sounds, used for a key whose list above is empty while UsePlaceholderSounds is on.
	UsePlaceholderSounds = true,
	SoundPlaceholders = {
		Swing = { "rbxasset://sounds/swordlunge.wav", "rbxasset://sounds/unsheath.wav" },
		HitTransient = { "rbxasset://sounds/snap.wav" },
		HitBody = { "rbxasset://sounds/hit.wav" },
		HitThump = { "rbxasset://sounds/collide.wav" },
		FinisherBody = { "rbxasset://sounds/collide.wav", "rbxasset://sounds/hit.wav" },
		BlockRing = { "rbxasset://sounds/electronicpingshort.wav" },
		Parry = { "rbxasset://sounds/electronicpingshort.wav", "rbxasset://sounds/snap.wav" },
		Lunge = { "rbxasset://sounds/swordlunge.wav" },
		Spin = { "rbxasset://sounds/unsheath.wav", "rbxasset://sounds/swordlunge.wav" },
		Cry = { "rbxasset://sounds/electronicpingshort.wav" },
		Skyfall = { "rbxasset://sounds/swordlunge.wav" },
	} :: { [string]: { string } },
	SoundVolume = 0.6,
	PitchJitter = 0.06, -- +-6 %
	SoundRollOff = { Min = 8, Max = 90 },

	-- The legacy ids the old path plays today (SoundConfig / StormrendConfig): kept, never deleted.
	Sounds_legacy = {
		Swing = { "rbxassetid://137628815514180", "rbxassetid://125132253621935" },
		Thunder = { "rbxassetid://9120016241", "rbxassetid://9120018172" },
	},
}

return WarriorFXConfig
