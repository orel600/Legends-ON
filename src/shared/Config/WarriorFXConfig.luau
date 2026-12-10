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
	UseNew = true, -- live since 4.12 (MAX: Orel picked and approved them, PR 173 / 178); legacy code stays until #177
	-- true once ARI's *_Strike clips carry the "Hit" KeyframeMarker at frame 0: the swing then syncs to
	-- GetMarkerReachedSignal("Hit"). false = the strike phase start (the same frame) drives it.
	HitMarkers = true, -- ARI's clips v2 carry it (1402e10); a clip without it strikes at its recovery start
	-- Warrior AAA Phase 6 (pick 9A): directional camera kicks (WarriorCamera) instead of noise shake, and the
	-- Skyfall look-up beat. false = the old noise shake (rollback).
	Kicks = true,
	-- Warrior AAA Phase 8: the Stormforged kit (VFX/WarriorStorm + VFX/Storm, vfx-designer) and its sounds
	-- (sfx-designer, StormAssets.Sounds) on the WAAA clip markers, in place of the WN rune / flipbook look and its
	-- sounds. false = the previous look and sounds (rollback).
	Storm = true,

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
	-- The only colours drawn with glow (LightEmission, Neon): white and cyan accents. Everything red
	-- or black is solid and unlit (QUINN 3.12: additive red over green grass read cream / gold).
	GlowColors = { Core = 0.35, Edge = 0.5 } :: { [string]: number },

	-- Graphics quality (UserGameSettings.SavedQualityLevel, 1-10; 0 = Automatic) -> scale on every
	-- particle count, and whether the one short light per effect is allowed.
	Quality = {
		{ Max = 3, Scale = 0.4, Lights = false },
		{ Max = 7, Scale = 0.7, Lights = true },
		{ Max = 10, Scale = 1, Lights = true },
	},
	AutomaticQuality = 5, -- what "Automatic" (0) counts as on a computer or console: the middle tier
	AutomaticQualityPhone = 3, -- ...and on a touch-only device: the low tier (no lights)

	-- The approved pick 1:1 (WarriorRune, art/char/warrior/vfx/move-sheets.md): warrior.js WN moves, Neon Toon
	-- look 2, way "storm". On = every owned Warrior action except the combo plays it, and the old
	-- flipbook / layer / crescent looks are off for those actions. Numbers are the sample's (Unit studs per
	-- sample unit). Cosmetic only.
	Rune = {
		On = true,
		Unit = 1.4, -- the sample hero's chest (2.5 units) = the R15 chest (3.5 studs)
		Main = Color3.fromHex("FF1A2E"), -- red: the blade's force
		Hot = Color3.fromHex("4DE8FF"), -- cyan: the cutting edge
		Core = Color3.fromHex("FFFFFF"), -- white: contact
		Acc = Color3.fromHex("8A2BFF"), -- purple: stun / stagger stars
		Gold = Color3.fromHex("FFE9A0"), -- the Skyfall blade of light
		Ember = Color3.fromHex("FF7828"), -- the fury embers' end colour
		Smoke = Color3.fromHex("05060C"),
		Black = Color3.fromHex("04050C"),
		Rock = Color3.fromHex("2A2733"),
		ToonMid = Color3.fromHex("FF1A2E"),
		ToonEdge = Color3.fromHex("4DE8FF"),
		ToonCoreFill = 0.35,
		ToonBig = 1.35, -- engine.js toonHits sizes
		ToonSmall = 0.55,
		MaxHighlights = 6,
		-- LegendsOn group images (art/char/warrior/vfx/ids.json; the cyan and white-mask ones are the Tank's
		-- uploads of the same generator and colour)
		Tex = {
			RingRed = 100706661170156, -- 2x2 sheet of band levels (Levels.Ring)
			RingWhite = 122981198462817,
			RingCyan = 119869002091188, -- Tank ring_acc (#4DE8FF)
			BeamRed = 89469048681275,
			BeamWhite = 121349855557121,
			BeamGold = 123981578635544,
			BeamCyan = 125439213613015, -- Tank beam_acc
			TrailRed = 129219092969875,
			TrailCyan = 95804261051504, -- Tank trail_acc
			CrackRed = 84204127773118, -- 2x2 band levels (Levels.Crack)
			HexCyan = 129395859232295, -- 2x2 band levels (Levels.Hex)
			CoreRim = 99716694384748,
			Slash = 98555868572963, -- 4x4 flipbook, white mask
			Star = 124014783224539, -- 4x4 flipbook, white mask
			Shard = 128040218534476, -- 4x4 random, white mask
			Flash = 137627579745205, -- Tank flash (4x4 flipbook)
			Smoke = 98880486495032, -- Tank smoke (4x4 flipbook)
			Ember = 95424856817827, -- Tank ember (soft dot)
		} :: { [string]: number },
		Levels = {
			Ring = { 1.75, 1.2, 0.8, 0.45 },
			Crack = { 1.6, 1.1, 0.75, 0.5 },
			Hex = { 1.6, 1.1, 0.75, 0.5 },
		} :: { [string]: { number } },
		-- toon.js volumes (the Tank's group meshes, colour-free)
		Meshes = {
			Crown = { Id = "rbxassetid://109245243567376", Size = Vector3.new(2.453, 1.274, 2.492), Lift = 0.5 },
			Cup = { Id = "rbxassetid://82243583501585", Size = Vector3.new(3.619, 0.466, 3.861), Lift = 0.5 },
			Ring = { Id = "rbxassetid://111244641531344", Size = Vector3.new(2.256, 0.06, 2.256), Lift = 0 },
			Spikes = { Id = "rbxassetid://86517536393153", Size = Vector3.new(1.766, 1.031, 1.943), Lift = 0.5 },
		} :: { [string]: { Id: string, Size: Vector3, Lift: number } },
		DecalBrightness = 1.6,
		-- Battle Cry's rings on a daylight ground: at 1.6 brightness and the top band the red washed pink/white;
		-- a lower band and plain brightness keep the pick's deep red with a thin white line (Orel review 12-09)
		CryFloorAlpha = 0.85,
		CryBrightness = 1,
		FloorLift = 0.08,
		BeamLight = 0.35,
		BeamBrightness = 1.8,
		SparkLight = 0.6,
		SparkBrightness = 2.4,
		SlashLight = 0.3,
		SlashBrightness = 1.6,
		GlowBrightness = 2,
		GlowAlpha = 1,
		RimBrightness = 2.5,
		FlashBrightness = 3,
		LightBrightness = 3,
		MaxLights = 2,
		SphereAlpha = 0.6,
		CoreScale = 0.6, -- (as the Tank: the sample's size reads as a radius in game)
		Gravity = 70,
		ShakeScale = 1,
		PringRingBoost = 1,
		StarsUp = 3.2, -- units over the struck's root (the sample's 4.4 over the floor)
		GhostParts = 24, -- limbs + armour pieces per afterimage
		GhostAlpha = 1,
		AuraAlpha = 1,
		Invert = { Brightness = 0.35, Contrast = 1, Saturation = -1, Frames = 2 },
		Swoosh = { BodyLife = 0.22, BodyAlpha = 0.95, EdgeLife = 0.15, EdgeAlpha = 1 },
		-- sfx-designer: one sound per visual layer, at the beat the layer starts (seconds after the event:
		-- Windup = the action's start, Strike = its strike). Played past the phone budget (the pick's whole mix).
		MaxSounds = 14, -- live Warrior sounds at once while the pick's beats play
		-- The realistic rebuild (Orel 12-09, sfx-designer full workflow): every beat is ONE mastered sound with all
		-- its layers inside, synced to the visual layers offline (art/char/warrior/vfx/sfx/sounds.md: the
		-- layer -> sound table; recipes in art/char/warrior/vfx/sfx/recipes). Per event: delay, key.
		Beats = {
			Windup = {
				WN4 = { { 0, "WRLungeWindup" } },
				WCRY = { { 0, "WRCryWindup" } },
				WSKY = { { 0, "WRSkyWindup" } },
			},
			Strike = {
				WN3 = { { 0.018, "WRSpin" } },
				Whirl = { { 0, "WRWhirl" } },
				WN4 = { { 0, "WRLunge" } },
				Cut = { { 0, "WRCut" } },
				Heavy = { { 0, "WRCut" } },
				WCRY = { { 0, "WRCry" } },
				WSKY = { { 0, "WRSkyLand" } },
			},
			HitSmall = { { 0, "WRHitSmall" } },
			HitBig = { { 0, "WRHitBig" } },
			Stars = { { 0, "WRStars" } },
			Charge = { { 0, "WRCharge" } },
			ChargeRepeat = "WRDrag", -- every .9 s while he holds
			GuardOn = { { 0, "WRGuard" } },
			Guarded = { { 0, "WRBlocked" } },
			Parried = { { 0, "WRParry" } },
		} :: { [string]: any },
		Moves = {
			Spin = { Radius = 7, ChargeSeconds = 0.8 }, -- WarriorKitConfig.Spin (studs / seconds, read only for the look)
			Whirl = { Radius = 9 }, -- ClassWarriorWhirl Shape.Radius
			Cry = { Radius = 10, FurySeconds = 2 }, -- Buff.Radius; the sample's fury lasts its card (~2 s)
			Sky = { Ahead = 0 }, -- the landing on his own feet (the leap ends on the target)
			-- hit power per move (the sample's pw) and whether the look counts it big (toon crown + invert)
			HitPower = {
				WN3 = { 0.9, true },
				Whirl = { 0.5, false },
				WN4 = { 1.2, true },
				Cut = { 0.9, false },
				Heavy = { 1.1, true },
				WCRY = { 0.8, false },
				WSKY = { 1.5, true },
			} :: { [string]: { any } },
		},
	},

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
		LightningFork = "rbxassetid://85816136010331", -- 4x4 (ARI 3.12, bac512e)
		HexShell = "rbxassetid://111142168185651", -- the guard bubble's hex cells (bac512e)
	} :: { [string]: string },
	Flipbooks = {
		Smear = true,
		Flash = true,
		ParryX = true,
		GuardRipple = true,
		LightningFork = true,
	} :: { [string]: boolean },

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
		Lifetime = 0.28, -- (Orel 3.12: readable on a phone)
		WidthScale = 1,
		LightEmission = 0.15, -- (was 0.8: the trail read white, QUINN 3.12)
		Texture = "rbxassetid://120609792590787", -- ARI's T_SlashGradient
		Texture_legacy = "",
	},

	-- The sword at rest (step 4), on the client only: the builder makes no lights when UseNew is on.
	-- Only Warriors within NearStuds of the camera show it; the rest emitters' rate is scaled by
	-- quality, and the one rest light is skipped at quality <= 3 (Quality[1].Lights).
	Rest = {
		NearStuds = 60,
		ScanSeconds = 0.5, -- how often near / far and the quality are checked (no per-frame work)
		Light = { Attachment = "BladeLight", Color = "Body", Brightness = 0.9, Range = 6 }, -- v5: was 1.8 / 9 (the blade reads as steel first)
		-- Tints for the VFX Studio rest emitters (by name), palette keys, start -> end of life.
		Tints = {
			VFXSparks = { "Edge", "Body" },
			VFXHaze = { "Body", "Dark" }, -- (no purple: Orel 3.12 black + red + white)
			VFXEmbers = { "Fury", "Core" },
		} :: { [string]: { string } },
		-- With Storm on (Orel 9.12 pick 1A: cyan + dark forged steel), the same emitters and the rest
		-- light take the Storm kit's colours instead (start -> end of life). No red is left on the sword.
		StormTints = {
			VFXSparks = { Color3.fromRGB(170, 236, 255), Color3.fromRGB(80, 205, 255) },
			VFXHaze = { Color3.fromRGB(40, 120, 180), Color3.fromRGB(20, 26, 34) },
			VFXEmbers = { Color3.fromRGB(150, 225, 255), Color3.fromRGB(40, 170, 245) },
		} :: { [string]: { Color3 } },
		StormLightColor = Color3.fromRGB(80, 205, 255),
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
				Length = 12,
				Forward = 3,
				Height = 0.6,
				Tilt = 18,
				Sweep = 50,
				Seconds = 0.2,
			},
			Smear = { Width = 3, Taper = 0.4, Color = "Fury", Color2 = "Fury", Color3 = "Dark", Seconds = 0.2 },
		},
		Finisher = { -- red with a white edge, bigger and steeper (the finisher, Rising Cut, Overhead)
			TrailColor = "Fury",
			TrailTip = "Core",
			Sound = "SwingHeavy",
			Crescent = {
				Color = "Fury",
				Shadow = "Dark",
				Edge = "Core",
				Length = 18,
				Forward = 4,
				Height = 0.9,
				Tilt = 35, -- (QUINN 3.12: steeper read edge-on from the default camera)
				Sweep = 70,
				Seconds = 0.26,
			},
			Smear = { Width = 4, Taper = 0.4, Color = "Fury", Color2 = "Fury", Color3 = "Dark", Seconds = 0.24 },
		},
		Lunge = { -- WN4: a red streak with a cyan core
			TrailColor = "Fury",
			TrailTip = "Edge",
			Sound = "Lunge",
			Crescent = {
				Color = "Fury",
				Shadow = "Dark",
				Edge = "Edge",
				Length = 13,
				Forward = 4,
				Height = 0.4,
				Tilt = 0,
				Sweep = 0,
				Seconds = 0.18,
			},
			Streak = { -- WN4: along the dash, and afterimages of the hero behind him
				Width = 2.5,
				Taper = 1,
				Length = 12,
				Color = "Fury",
				Color2 = "Dark",
				Color3 = "Fury",
				Seconds = 0.3,
				Afterimages = 3,
				Spacing = 2.4, -- studs between silhouettes, behind him
				GhostColors = { "Fury", "Dark", "Body" }, -- solid red / black / deep red (WN4)
				GhostScale = 1.1,
				GhostTransparency = 0.15, -- the nearest one; each further one + GhostFadeStep
				GhostFadeStep = 0.12,
				GhostSeconds = 0.55,
			},
		},
		Spin = {
			TrailColor = "Fury",
			TrailTip = "Edge",
			Sound = "Spin",
			Cast = "SpinRing",
			WhirlRing = {
				Count = 3,
				Radius = 6,
				Length = 9,
				Height = 0.6,
				Spin = 100,
				Color = "Fury",
				Shadow = "Dark",
				Seconds = 0.32,
			},
		},
		-- the Whirlwind skill: its wind-up whoosh at the strike, the release in its ring
		Whirl = {
			TrailColor = "Fury",
			TrailTip = "Edge",
			Sound = "WhirlCharge",
			Cast = "WhirlRing",
			WhirlRing = {
				Count = 3,
				Radius = 6,
				Length = 9,
				Height = 0.6,
				Spin = 100,
				Color = "Fury",
				Shadow = "Dark",
				Seconds = 0.32,
			},
		},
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
		-- Sizes for the PHONE camera (Orel 3.12 rejected e013be0: "only a small glow"): every blow is
		-- big and the ground answers it (cracks, scorch, a dark red light), within the 40 / 120 budgets.
		Hit = { -- WN2
			Lightning = { Count = 2, Size = 6, Color = "Core", Color2 = "Edge", Lifetime = 0.2 },
			Flash = { Count = 1, Size = 6, Color = "Core", Lifetime = 0.16 },
			Star = { Count = 1, Size = 11, Color = "Dark", Lifetime = 0.22 },
			Sparks = { Count = 12, Size = 1, Color = "Core", Color2 = "Fury", Speed = 40, Lifetime = 0.35 },
			Glints = { Count = 5, Size = 0.8, Color = "Edge", Speed = 32, Lifetime = 0.3 },
			Shards = { Count = 7, Size = 0.9, Color = "Dark", Speed = 26, Rise = -40, Lifetime = 0.45 },
			Smoke = { Count = 3, Size = 5, Color = "Dark", Speed = 4, Lifetime = 0.6 },
			Embers = { Count = 6, Size = 0.6, Color = "Fury", Color2 = "Body", Speed = 8, Rise = 16, Lifetime = 0.8 },
			Crack = { Count = 1, Size = 7, Color = "Fury", Flat = true, Lifetime = 1.2, Grow = 1 },
			Scorch = { Count = 1, Size = 6, Color = "Body", Flat = true, Lifetime = 0.6, Grow = 1.3 },
			Meshes = {
				{
					Mesh = "ShockRing",
					Color = "Fury",
					Outline = "Dark",
					From = 3,
					To = 14,
					Seconds = 0.25,
					Face = "Camera",
				},
			},
			Ring = { Color = "Fury", Outline = "Dark", From = 2, To = 12, Seconds = 0.22, Thickness = 0.3, Start = 0 },
			Light = { Brightness = 1.8, Range = 14, Color = "Body", Seconds = 0.15 },
			HitFlash = { Seconds = 0.1 },
			Shake = { Seconds = 0.12, Strength = 0.35, Studs = 25 },
			Sounds = { "HitBody" },
		},
		Heavy = { -- the finisher (WN1 + WN2): red ring, black shockwave, red cracks, shake, the screen
			Lightning = { Count = 2, Size = 9, Color = "Core", Color2 = "Edge", Lifetime = 0.22 },
			Flash = { Count = 1, Size = 10, Color = "Core", Lifetime = 0.2 },
			Star = { Count = 1, Size = 18, Color = "Dark", Lifetime = 0.28 },
			Sparks = { Count = 14, Size = 1.3, Color = "Core", Color2 = "Fury", Speed = 48, Lifetime = 0.45 },
			Glints = { Count = 5, Size = 0.9, Color = "Edge", Speed = 38, Lifetime = 0.35 },
			Shards = { Count = 8, Size = 1.2, Color = "Dark", Speed = 30, Rise = -45, Lifetime = 0.6 },
			Smoke = { Count = 4, Size = 7, Color = "Dark", Speed = 5, Lifetime = 0.8 },
			Embers = { Count = 3, Size = 0.7, Color = "Fury", Color2 = "Body", Speed = 10, Rise = 18, Lifetime = 0.9 },
			Crack = { Count = 1, Size = 16, Color = "Fury", Flat = true, Lifetime = 1.5, Grow = 1 },
			GroundRing = { Count = 1, Size = 8, Color = "Fury", Flat = true, Lifetime = 0.4, Grow = 3.2 },
			Meshes = {
				{
					Mesh = "ShockRing",
					Color = "Fury",
					Outline = "Dark",
					From = 4,
					To = 24,
					Seconds = 0.32,
					Face = "Camera",
				},
				{ Mesh = "ShockRing", Color = "Dark", From = 4, To = 30, Seconds = 0.4, Face = "Ground", Start = 0.05 },
				{ Mesh = "GroundCrack", Color = "Fury", From = 16, To = 18, Seconds = 1.2, Face = "Ground" },
			},
			Ring = { Color = "Fury", Outline = "Dark", From = 3, To = 22, Seconds = 0.3, Thickness = 0.6, Start = 0 },
			Light = { Brightness = 3, Range = 14, Color = "Body", Seconds = 0.25 },
			HitFlash = { Seconds = 0.12 },
			Shake = { Seconds = 0.35, Strength = 1.2, Studs = 45 },
			NearPulse = {
				Seconds = 0.25,
				Brightness = -0.15,
				Contrast = 0.35,
				Saturation = -0.3,
				TintColor = "Fury",
				Studs = 45,
			},
			Sounds = { "FinisherBody", "Lightning" },
		},
		Blocked = { -- WN5: a red flash and ripple on the guard, black shards, the metal ring
			Flash = { Count = 1, Size = 4, Color = "Fury", Lifetime = 0.14 },
			Ripple = { Count = 1, Size = 9, Color = "Fury", Lifetime = 0.45 },
			Sparks = { Count = 10, Size = 0.8, Color = "Core", Color2 = "Fury", Speed = 30, Lifetime = 0.3 },
			Shards = { Count = 6, Size = 0.7, Color = "Dark", Speed = 20, Rise = -35, Lifetime = 0.4 },
			Light = { Brightness = 1.5, Range = 12, Color = "Body", Seconds = 0.1 },
			Sounds = { "BlockRing" },
		},
		Parried = { -- WN6: the white X, a red star ring outlined black, stun stars, the screen darkens
			Cross = { Count = 1, Size = 12, Color = "Core", Lifetime = 0.4 },
			Flash = { Count = 1, Size = 6, Color = "Core", Lifetime = 0.16 },
			Sparks = { Count = 12, Size = 1, Color = "Core", Color2 = "Parry", Speed = 36, Lifetime = 0.35 },
			Shards = { Count = 6, Size = 0.8, Color = "Dark", Speed = 24, Rise = -35, Lifetime = 0.45 },
			Stars = { Count = 6, Size = 0.9, Color = "Fury", Color2 = "Core", Speed = 4, Rise = 3, Lifetime = 0.9 },
			Meshes = {
				{
					Mesh = "ParryStarRing",
					Color = "Parry",
					Outline = "Dark",
					From = 3,
					To = 16,
					Seconds = 0.35,
					Face = "Camera",
				},
			},
			Ring = { Color = "Parry", Outline = "Dark", From = 2, To = 12, Seconds = 0.25, Thickness = 0.3, Start = 0 },
			Light = { Brightness = 2.4, Range = 14, Color = "Parry", Seconds = 0.15 },
			Shake = { Seconds = 0.15, Strength = 0.4, Studs = 25 },
			Sounds = { "Parry", "Stun" }, -- the parry, then the attacker's stun
			-- Client-only post pulse for the PARRIER only (the screen darkens, WN6), never permanent.
			Pulse = { Seconds = 0.35, Brightness = -0.3, Contrast = 0.35, Saturation = -0.45, TintColor = "Parry" },
		},
		-- A hit the Warrior TAKES unguarded (QUINN 4.12 / Orel's no-old-VFX rule: it replaces the generic
		-- HitConfirm + HitFlash on him). Particles, a ground ring (mesh + tween), a light (none at low
		-- quality), a red flash on him and, on his own screen only, a short dark-red pulse. No new SFX.
		Taken = {
			Flash = { Count = 1, Size = 3.5, Color = "Fury", Lifetime = 0.12 },
			Sparks = { Count = 8, Size = 0.7, Color = "Fury", Color2 = "Dark", Speed = 22, Lifetime = 0.28 },
			Shards = { Count = 4, Size = 0.6, Color = "Dark", Speed = 16, Rise = -30, Lifetime = 0.35 },
			Ring = {
				Color = "Fury",
				Outline = "Dark",
				From = 1.5,
				To = 6,
				Seconds = 0.18,
				Thickness = 0.2,
				Start = 0.2,
			},
			Light = { Brightness = 1.2, Range = 8, Color = "Fury", Seconds = 0.1 },
			HitFlash = { Seconds = 0.12, Color = "Fury", FillTransparency = 0.35 },
			Sounds = { "HitBody" }, -- the existing Warrior hit take (no new SFX)
			SoundsBelowLive = 3, -- skipped while 3+ Warrior sounds play (half of Budget.SoundsAtOnce)
			Pulse = {
				Name = "WarriorTakenPulse",
				Seconds = 0.2,
				Brightness = -0.08,
				Contrast = 0.15,
				Saturation = -0.2,
				TintColor = "Fury",
			},
		},
		-- Damage over time on the Warrior (burns, wall ticks): only this flash per tick, no sound.
		TakenTick = {
			HitFlash = { Seconds = 0.08, Color = "Fury", FillTransparency = 0.6 },
		},
		Pierce = { -- WN4: a white flash and a red cut line on the enemy
			Flash = { Count = 1, Size = 6, Color = "Core", Lifetime = 0.14 },
			Sparks = { Count = 12, Size = 0.9, Color = "Core", Color2 = "Fury", Speed = 44, Lifetime = 0.3 },
			Glints = { Count = 5, Size = 0.7, Color = "Edge", Speed = 36, Lifetime = 0.28 },
			Shards = { Count = 6, Size = 0.8, Color = "Dark", Speed = 26, Rise = -40, Lifetime = 0.4 },
			Crack = { Count = 1, Size = 6, Color = "Fury", Flat = true, Lifetime = 1, Grow = 1 },
			Meshes = {
				{
					Mesh = "ImpactCrescent",
					Color = "Fury",
					Outline = "Dark",
					From = 7,
					To = 11,
					Seconds = 0.32,
					Face = "Camera",
				},
			},
			Light = { Brightness = 2.1, Range = 14, Color = "Body", Seconds = 0.12 },
			HitFlash = { Seconds = 0.1 },
			Shake = { Seconds = 0.12, Strength = 0.35, Studs = 25 },
			Sounds = { "HitBody" },
		},
		-- Casts (at the Warrior's feet, at the strike). WN3: a 360 red / black slash ring at chest
		-- height, glowing red cracks, black debris, a shake.
		SpinRing = {
			Lightning = { Count = 3, Size = 8, Color = "Core", Color2 = "Edge", Lifetime = 0.22 },
			Flash = { Count = 1, Size = 8, Color = "Fury", Lifetime = 0.16 },
			Sparks = { Count = 14, Size = 1.2, Color = "Core", Color2 = "Fury", Speed = 44, Lifetime = 0.4 },
			Glints = { Count = 5, Size = 0.8, Color = "Edge", Speed = 36, Lifetime = 0.35 },
			Shards = { Count = 8, Size = 1.1, Color = "Dark", Speed = 32, Rise = -40, Lifetime = 0.6 },
			Smoke = { Count = 6, Size = 7, Color = "Dark", Speed = 12, Lifetime = 0.7 },
			Crack = { Count = 1, Size = 18, Color = "Fury", Flat = true, Lifetime = 1.4, Grow = 1 },
			GroundRing = { Count = 1, Size = 8, Color = "Fury", Flat = true, Lifetime = 0.4, Grow = 3.5 },
			Meshes = {
				{
					Mesh = "ShockRing",
					Color = "Fury",
					Outline = "Dark",
					From = 4,
					To = 26,
					Seconds = 0.38,
					Face = "Flat",
					Lift = 2.5,
				},
				{ Mesh = "GroundCrack", Color = "Fury", From = 16, To = 18, Seconds = 1.2, Face = "Ground" },
			},
			Ring = { Color = "Fury", Outline = "Dark", From = 4, To = 26, Seconds = 0.38, Thickness = 0.7, Start = 0 },
			Light = { Brightness = 3, Range = 14, Color = "Body", Seconds = 0.22 },
			Shake = { Seconds = 0.3, Strength = 0.8, Studs = 35 },
			NearPulse = {
				Seconds = 0.2,
				Brightness = -0.1,
				Contrast = 0.3,
				Saturation = -0.25,
				TintColor = "Fury",
				Studs = 35,
			},
			Sounds = {},
		},
		WhirlRing = { -- the Whirlwind skill's ring (as SpinRing) and its release sound
			Lightning = { Count = 3, Size = 8, Color = "Core", Color2 = "Edge", Lifetime = 0.22 },
			Flash = { Count = 1, Size = 8, Color = "Fury", Lifetime = 0.16 },
			Sparks = { Count = 14, Size = 1.2, Color = "Core", Color2 = "Fury", Speed = 44, Lifetime = 0.4 },
			Glints = { Count = 5, Size = 0.8, Color = "Edge", Speed = 36, Lifetime = 0.35 },
			Shards = { Count = 8, Size = 1.1, Color = "Dark", Speed = 32, Rise = -40, Lifetime = 0.6 },
			Smoke = { Count = 6, Size = 7, Color = "Dark", Speed = 12, Lifetime = 0.7 },
			Crack = { Count = 1, Size = 18, Color = "Fury", Flat = true, Lifetime = 1.4, Grow = 1 },
			GroundRing = { Count = 1, Size = 8, Color = "Fury", Flat = true, Lifetime = 0.4, Grow = 3.5 },
			Meshes = {
				{
					Mesh = "ShockRing",
					Color = "Fury",
					Outline = "Dark",
					From = 4,
					To = 26,
					Seconds = 0.38,
					Face = "Flat",
					Lift = 2.5,
				},
				{ Mesh = "GroundCrack", Color = "Fury", From = 16, To = 18, Seconds = 1.2, Face = "Ground" },
			},
			Ring = { Color = "Fury", Outline = "Dark", From = 4, To = 26, Seconds = 0.38, Thickness = 0.7, Start = 0 },
			Light = { Brightness = 3, Range = 14, Color = "Body", Seconds = 0.22 },
			Shake = { Seconds = 0.3, Strength = 0.8, Studs = 35 },
			NearPulse = {
				Seconds = 0.2,
				Brightness = -0.1,
				Contrast = 0.3,
				Saturation = -0.25,
				TintColor = "Fury",
				Studs = 35,
			},
			Sounds = { "Spin" }, -- the release
		},
		CryRing = {
			Lightning = { Count = 2, Size = 9, Color = "Core", Color2 = "Edge", Lifetime = 0.22 },
			Flash = { Count = 1, Size = 10, Color = "Fury", Lifetime = 0.2 },
			Sparks = { Count = 16, Size = 1.2, Color = "Core", Color2 = "Fury", Speed = 34, Lifetime = 0.5 },
			Shards = { Count = 10, Size = 1, Color = "Dark", Speed = 28, Rise = -35, Lifetime = 0.55 },
			Embers = { Count = 8, Size = 0.8, Color = "Fury", Color2 = "Body", Speed = 8, Rise = 18, Lifetime = 1 },
			GroundRing = { Count = 1, Size = 8, Color = "Fury", Flat = true, Lifetime = 0.45, Grow = 4 },
			Meshes = {
				{
					Mesh = "ShockRing",
					Color = "Fury",
					Outline = "Dark",
					From = 4,
					To = 28,
					Seconds = 0.42,
					Face = "Flat",
					Lift = 2.5,
				},
				{ Mesh = "ShockRing", Color = "Dark", From = 4, To = 32, Seconds = 0.5, Face = "Ground", Start = 0.05 },
			},
			Ring = { Color = "Fury", Outline = "Dark", From = 4, To = 28, Seconds = 0.42, Thickness = 0.8, Start = 0 },
			Light = { Brightness = 3, Range = 14, Color = "Body", Seconds = 0.3 },
			Shake = { Seconds = 0.3, Strength = 0.7, Studs = 35 },
			NearPulse = {
				Seconds = 0.3,
				Brightness = -0.12,
				Contrast = 0.35,
				Saturation = -0.3,
				TintColor = "Fury",
				Studs = 35,
			},
			Sounds = {},
		},
		SkyfallLand = {
			Lightning = { Count = 2, Size = 9, Color = "Core", Color2 = "Edge", Lifetime = 0.22 },
			Flash = { Count = 1, Size = 10, Color = "Core", Lifetime = 0.2 },
			Star = { Count = 1, Size = 18, Color = "Dark", Lifetime = 0.28 },
			Sparks = { Count = 14, Size = 1.2, Color = "Core", Color2 = "Fury", Speed = 42, Lifetime = 0.45 },
			Shards = { Count = 8, Size = 1.1, Color = "Dark", Speed = 30, Rise = -40, Lifetime = 0.6 },
			Smoke = { Count = 4, Size = 7, Color = "Dark", Speed = 7, Lifetime = 0.8 },
			Crack = { Count = 1, Size = 20, Color = "Fury", Flat = true, Lifetime = 1.6, Grow = 1 },
			GroundRing = { Count = 1, Size = 8, Color = "Fury", Flat = true, Lifetime = 0.4, Grow = 3.5 },
			Meshes = {
				{ Mesh = "ShockRing", Color = "Dark", From = 4, To = 30, Seconds = 0.4, Face = "Ground", Start = 0.05 },
				{
					Mesh = "ShockRing",
					Color = "Fury",
					Outline = "Dark",
					From = 4,
					To = 22,
					Seconds = 0.35,
					Face = "Flat",
					Lift = 0.4,
				},
				{ Mesh = "GroundCrack", Color = "Fury", From = 18, To = 20, Seconds = 1.3, Face = "Ground" },
			},
			Ring = { Color = "Fury", Outline = "Dark", From = 3, To = 22, Seconds = 0.35, Thickness = 0.6, Start = 0 },
			Light = { Brightness = 3, Range = 14, Color = "Body", Seconds = 0.25 },
			Shake = { Seconds = 0.4, Strength = 1.3, Studs = 45 },
			NearPulse = {
				Seconds = 0.25,
				Brightness = -0.15,
				Contrast = 0.35,
				Saturation = -0.3,
				TintColor = "Fury",
				Studs = 45,
			},
			Sounds = { "Skyfall" }, -- the landing (the Heavy impact on a target adds its own; 3 per action)
		},
	} :: { [string]: any },

	-- Studio "/dbg wfx demo": the Music SoundGroup's volume while the demo is on (Orel 3.12: the music
	-- drowned the effects). The player's own music setting is never changed.
	DemoMusicVolume = 0.04,

	-- WN5, the guard bubble (Orel's guard B): while a Warrior's ActionState is "Guarding", a dark
	-- sphere with a red force-field skin around him, and the GuardRaise sound as it goes up. One part
	-- pair per guarding Warrior, gone when the guard drops.
	Guard = {
		Radius = 2.4, -- (QUINN 3.12: about 2/3 of the first 3.6, it swallowed the enemy in front)
		Skin = "Fury", -- the ForceField-material shell
		SkinTransparency = 0.35,
		Inner = "Fury", -- the HexShell cells, tinted
		InnerTransparency = 0.7,
		InnerTexture = "HexShell",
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
		Cry = {} :: { string }, -- (the old path's Battle Cry key; the pick plays WRoar + WShock waves)
		-- sfx-designer layers for the pick's beats that had no take (LegendsOn group audio, CC0 recordings +
		-- the skill's presets: art/char/warrior/vfx/sfx/sounds.md). One per visual layer: see Rune.Beats.
		-- the realistic rebuild v3 (12-09): real recordings only (no synth whoosh, riser, aura, snap or gravel), one mastered
		-- sound per beat, 3 variations each, LegendsOn group audio (art/audio/warrior-rune/realistic)
		WRHitSmall = { "rbxassetid://73285239378182", "rbxassetid://97035930876233", "rbxassetid://91228677447749" }, -- w2-hit-small (realistic v3)
		WRHitBig = { "rbxassetid://81866892718946", "rbxassetid://109651885067914", "rbxassetid://82908774886450" }, -- w2-hit-big (realistic v3)
		WRCharge = { "rbxassetid://91385690501404", "rbxassetid://130699851217038", "rbxassetid://89078599204561" }, -- w3-charge (realistic v3)
		WRDrag = { "rbxassetid://71243647693365", "rbxassetid://90577439996260", "rbxassetid://114825211964294" }, -- w3-drag (realistic v3)
		WRSpin = { "rbxassetid://116814186808262", "rbxassetid://101472691174997", "rbxassetid://96595500473248" }, -- w3-release (realistic v3)
		WRWhirl = { "rbxassetid://100924162409896", "rbxassetid://96733277689766", "rbxassetid://83455859993634" }, -- w-whirl (realistic v3)
		WRLungeWindup = {
			"rbxassetid://99125243123465",
			"rbxassetid://113628362553007",
			"rbxassetid://130801832374162",
		}, -- w4-windup (realistic v3)
		WRLunge = { "rbxassetid://87636928857590", "rbxassetid://140358598781912", "rbxassetid://101238423598411" }, -- w4-strike (realistic v3)
		WRStars = { "rbxassetid://107366951177848", "rbxassetid://126889465456731", "rbxassetid://114617324863218" }, -- w4-stars (realistic v3)
		WRCut = { "rbxassetid://129119921694272", "rbxassetid://138617614196213", "rbxassetid://106710370330769" }, -- w-cut (realistic v3)
		WRGuard = { "rbxassetid://92318915878571", "rbxassetid://109159011455923", "rbxassetid://74337631229133" }, -- w5-guard (realistic v3)
		WRBlocked = { "rbxassetid://114297917601342", "rbxassetid://83769102130643", "rbxassetid://98513422211347" }, -- w5-blocked (realistic v3)
		WRParry = { "rbxassetid://83813429300797", "rbxassetid://140665860485606", "rbxassetid://70869166605881" }, -- w6-parry (realistic v3)
		WRCryWindup = { "rbxassetid://94856592707621", "rbxassetid://87955601159026", "rbxassetid://128892440967796" }, -- w-cry-windup (realistic v3)
		WRCry = { "rbxassetid://84372926039433", "rbxassetid://131900358252312", "rbxassetid://120531296356945" }, -- w-cry (realistic v3)
		WRSkyWindup = { "rbxassetid://132149157450668", "rbxassetid://94828158578675", "rbxassetid://70966671605372" }, -- w-sky-windup (realistic v3)
		WRSkyLand = { "rbxassetid://96146588688201", "rbxassetid://84986834660397", "rbxassetid://110494325793248" }, -- w-sky-land (realistic v3)
		WRoar = { "rbxassetid://123751432794232" }, -- Cry roar wave (CC0 roar, distorted, recorded chest sub)
		WShock = { "rbxassetid://92902766551815" }, -- rings / pring / toon crown (bass-impact)
		WSnap = { "rbxassetid://113805823517923" }, -- crunch snap + invert frames (combat-crack)
		WSmoke = { "rbxassetid://93960820406713" }, -- black smoke puffs (short dark whoosh)
		WSkid = { "rbxassetid://123047433077590" }, -- the skid trail (CC0 gravel stop)
		WScrape = { "rbxassetid://126728072067673" }, -- the charge's drag sparks (CC0 metal scrape + grit)
		WBladeHum = { "rbxassetid://130162415442528" }, -- tip glow / Skyfall blade of light (power-up rise)
		WFury = { "rbxassetid://82293600081951" }, -- Cry fury aura (charge-aura)
		WRubble = { "rbxassetid://95829250047321" }, -- Skyfall rocks (CC0 rock hit + debris, recorded sub)
		WTakeoff = { "rbxassetid://86252050708156" }, -- Skyfall takeoff smoke (big whoosh)
		Skyfall = { "rbxassetid://137445235746004" }, -- hit_finisher (the landing)
		-- WB-B Thunder Blade, the picked takes (AUDIO_SOURCES.md: WB_windup_v1, WB_hit_v3), trimmed to
		-- the sample's mix (art/audio/picked-attacks/game/), LegendsOn group audio.
		WBWindup = { "rbxassetid://131128608674766" }, -- WB_windup_v1_game.mp3
		WBHit = { "rbxassetid://114515163647927" }, -- WB_hit_v3_game.mp3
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
	-- Per-key volume (x SoundVolume). WBHit: matched to the sample mix (QUINN / Orel 12-04).
	SoundVolumeScale = {
		WBHit = 1.7,
		WSmoke = 0.45,
		WBladeHum = 0.55,
		WScrape = 0.7,
		WShock = 0.8,
		WSkid = 0.7,
		WFury = 0.5,
		WSnap = 0.8,
	} :: { [string]: number }, -- (QUINN 12-04: x2.2 sat +5 dB over the windup, the reference +2.8: -2.2 dB)
	-- The picked takes play exactly as mixed, every time: no per-action layer budget, no live-sound
	-- cap and no pitch jitter (QUINN 12-04: the finisher hit was +8.0 / +2.2 / +0.4 dB on different
	-- chains, because a budget or the cap dropped or shifted it).
	ExactSounds = { WBWindup = true, WBHit = true } :: { [string]: boolean },
	PitchJitter = 0.06, -- +-6 %
	SoundRollOff = { Min = 8, Max = 90 },

	-- The legacy ids the old path plays today (SoundConfig / StormrendConfig): kept, never deleted.
	Sounds_legacy = {
		Swing = { "rbxassetid://137628815514180", "rbxassetid://125132253621935" },
		Thunder = { "rbxassetid://9120016241", "rbxassetid://9120018172" },
	},
}

return WarriorFXConfig
