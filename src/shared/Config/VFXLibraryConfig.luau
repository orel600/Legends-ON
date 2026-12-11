--!strict
-- The shared VFX library's numbers (vfx-library/Documentation/ARCHITECTURE.md). The effects themselves are
-- data in src/shared/VFXLibrary/<Category>/; the runtime that plays them is src/client/VFX/Library.
-- Textures and meshes are NOT copied here: the shared set points at the ids the Warrior and Tank configs
-- already own (one place per id), and new library textures sit in Library with their own id
-- (0 / "" = not uploaded yet: the layer uses its Fallback texture, so the effect still plays).

local TankFXConfig = require(script.Parent.TankFXConfig)
local WarriorFXConfig = require(script.Parent.WarriorFXConfig)

local function img(id: number): string
	return if id > 0 then "rbxassetid://" .. tostring(id) else ""
end

local W = WarriorFXConfig.Textures

export type Texture = {
	Id: string, -- rbxassetid://..., "" = not uploaded
	Grid: string?, -- "4x4" / "8x8" for flipbook sheets (ParticleEmitter FlipbookLayout), nil = a still image
	Fallback: string?, -- another texture name in this table, used while Id is ""
}

local VFXLibraryConfig = {
	-- Quality tiers, picked from the player's graphics level like every class FX module. Tier gates layers
	-- (a layer with Tier = 2 is skipped on tier 1), Scale multiplies particle counts and part counts.
	AutomaticQuality = TankFXConfig.AutomaticQuality, -- graphics "Automatic" on a PC
	AutomaticQualityPhone = TankFXConfig.AutomaticQualityPhone, -- graphics "Automatic" on a phone
	Tiers = {
		{ Max = 3, Tier = 1, Scale = 0.5 }, -- phones / low: the lite version of every effect
		{ Max = 6, Tier = 2, Scale = 0.75 },
		{ Max = 10, Tier = 3, Scale = 1 },
	},
	-- Studio-only overrides (attributes on the local player), for QA on "mobile-oriented settings":
	-- VfxLibTier = 1..3 forces a tier; the test hook is in src/client/VFX/Library/LibraryTest.luau.
	ForceTierAttribute = "VfxLibTier",
	TestAttribute = "VfxLibPlay",

	-- Performance manager: limits for ALL library effects together (the class kits keep their own).
	Budget = {
		MaxActive = { Phone = 4, PC = 10 }, -- effects alive at once; a new one evicts the oldest of lower priority
		MaxLights = 2, -- PointLights alive at once (each costs on phones)
		MaxPartsPerEffect = { Phone = 24, PC = 48 }, -- moving parts (rings, lines, streaks, debris)
		ParticlesInFlight = { Phone = 220, PC = 700 }, -- over this, new effects drop their Tier >= 2 layers
		CullStuds = 260, -- farther from the camera than this: nothing plays
		LiteStuds = 110, -- farther than this: tier 1 layers only
		PostStuds = 70, -- screen layers (grade, invert frames, shake) only within this of the camera
		InvertMaxPerSecond = 2, -- invert frames are strong: at most this many effects may flash per second
	},

	-- Screen layer (Post). Our own invert frame, not the Warrior kit's: the kit's (Brightness 0.35,
	-- Contrast 1) whited out the whole screen for 2 frames in the benchmark (QUINN 12-05, AFTER3 0.25x).
	-- This one is a hard black-and-white frame without the white lift. Grade = peak values at Strength 1.
	Post = {
		Invert = { Brightness = 0.05, Contrast = 0.7, Saturation = -1, Fps = 30 },
		GradeBrightness = 0.1,
		GradeContrast = 0.35,
		GradeSaturation = 0.3,
	},

	-- Colour roles every layer uses: Dark (the black core, Orel's rule), Rim (the effect colour), Core
	-- (white-hot), Accent (second colour). A palette is picked by name or made from one Color3.
	Palettes = {
		-- Warrior (Stormguard): read from WarriorFXConfig.Colors so the kit and the library never drift. Only
		-- white and cyan glow on the Warrior (QUINN 3.12: additive red over grass read cream), so the glowing
		-- Rim is the cyan edge and the red stays a solid Accent.
		Storm = {
			Dark = WarriorFXConfig.Colors.Dark,
			Rim = WarriorFXConfig.Colors.Edge,
			Core = WarriorFXConfig.Colors.Core,
			Accent = WarriorFXConfig.Colors.Fury,
			Smoke = Color3.fromRGB(26, 29, 36), -- #1A1D24 dark dust (DANA N2)
			Haze = Color3.fromRGB(34, 50, 79), -- #22324F navy, the dust's end colour
		},
		Void = { -- Tank: black, purple, cyan
			Dark = Color3.fromRGB(8, 4, 16),
			Rim = Color3.fromRGB(150, 70, 255),
			Core = Color3.fromRGB(235, 245, 255),
			Accent = Color3.fromRGB(60, 230, 255),
		},
		Sapphire = { -- Archer
			Dark = Color3.fromRGB(4, 8, 20),
			Rim = Color3.fromRGB(50, 130, 255),
			Core = Color3.fromRGB(240, 250, 255),
			Accent = Color3.fromRGB(140, 220, 255),
		},
		Frost = { -- Mage
			Dark = Color3.fromRGB(6, 10, 22),
			Rim = Color3.fromRGB(90, 200, 255),
			Core = Color3.fromRGB(245, 255, 255),
			Accent = Color3.fromRGB(180, 140, 255),
		},
		Crimson = { -- Assassin
			Dark = Color3.fromRGB(14, 2, 6),
			Rim = Color3.fromRGB(220, 20, 50),
			Core = Color3.fromRGB(255, 235, 240),
			Accent = Color3.fromRGB(120, 0, 30),
		},
		Inferno = { -- Mage Meteor (ClassMageMeteor): charcoal rock, orange fire, white-hot core
			Dark = Color3.fromRGB(22, 9, 5),
			Rim = Color3.fromRGB(255, 110, 40),
			Core = Color3.fromRGB(255, 238, 200),
			Accent = Color3.fromRGB(255, 196, 70),
			Smoke = Color3.fromRGB(72, 56, 46), -- warm grey-brown: a near-black column read as a black ball by day (12-09)
			Haze = Color3.fromRGB(122, 94, 74),
			Paint = Color3.new(1, 1, 1), -- painted fire textures keep their own colours
		},
		-- Meteor skins (MeteorFXConfig.Skins, Nir 12-09). They draw the white fire copies, so Rim / Accent ARE the fire.
		Glacier = { -- Ice Meteor
			Dark = Color3.fromRGB(8, 22, 44),
			Rim = Color3.fromRGB(110, 200, 255),
			Core = Color3.fromRGB(240, 252, 255),
			Accent = Color3.fromRGB(190, 240, 255),
			Smoke = Color3.fromRGB(190, 215, 235), -- frost mist
			Haze = Color3.fromRGB(150, 185, 215),
		},
		Abyss = { -- Dark Meteor
			Dark = Color3.fromRGB(10, 2, 18),
			Rim = Color3.fromRGB(170, 70, 255),
			Core = Color3.fromRGB(245, 220, 255),
			Accent = Color3.fromRGB(215, 120, 255),
			Smoke = Color3.fromRGB(40, 20, 60),
			Haze = Color3.fromRGB(80, 50, 110),
		},
		Radiant = { -- Holy gold Meteor
			Dark = Color3.fromRGB(70, 46, 12),
			Rim = Color3.fromRGB(255, 200, 70),
			Core = Color3.fromRGB(255, 252, 235),
			Accent = Color3.fromRGB(255, 232, 150),
			Smoke = Color3.fromRGB(240, 225, 190), -- warm light dust
			Haze = Color3.fromRGB(220, 200, 160),
		},
		Venom = { -- Poison Meteor
			Dark = Color3.fromRGB(10, 22, 6),
			Rim = Color3.fromRGB(120, 255, 60),
			Core = Color3.fromRGB(235, 255, 200),
			Accent = Color3.fromRGB(190, 255, 90),
			Smoke = Color3.fromRGB(70, 110, 45),
			Haze = Color3.fromRGB(110, 150, 70),
		},
	} :: { [string]: { [string]: Color3 } },
	DefaultPalette = "Void",

	Textures = {
		-- Shared set (already uploaded to the LegendsOn group by the Warrior / Tank work).
		Spark = { Id = W.Spark },
		Shard = { Id = W.Shard },
		Glow = { Id = W.Glow },
		Ring = { Id = W.Ring },
		StarBurst = { Id = W.StarburstRing },
		Smear = { Id = W.Smear, Grid = "4x4" },
		ImpactFlash = { Id = W.Flash, Grid = "4x4" }, -- FB_ImpactFlash, the "raw asset" of the benchmark
		LightningFork = { Id = W.LightningFork, Grid = "4x4" },
		Smoke = { Id = img(TankFXConfig.Textures.Smoke), Grid = "4x4" },
		SoftGlow = { Id = img(TankFXConfig.Textures.Glow) },
		EngineSmoke = { Id = "rbxasset://textures/particles/smoke_main.dds" },
		EngineSpark = { Id = "rbxasset://textures/particles/sparkles_main.dds" },
		-- Library textures (vfx-library/SharedTextures, made by us with tools/vfx-library/make_energy_textures.py,
		-- CC0-equivalent: ours). Upload list: vfx-library/SharedTextures/upload-list.json.
		EnergyBurst = { Id = "rbxassetid://110283352149502", Grid = "4x4", Fallback = "ImpactFlash" }, -- T_EnergyBurst_4x4: toon spike burst
		ToonSmoke = { Id = "rbxassetid://139681146865872", Grid = "4x4", Fallback = "Smoke" }, -- T_ToonSmoke_4x4: two-tone cel puffs
		ImpactLines = { Id = "rbxassetid://84251055797697", Fallback = "StarBurst" }, -- T_ImpactLines: anime radial speed lines
		ToonRing = { Id = "rbxassetid://119687238440152", Fallback = "Ring" }, -- T_ToonRing: jagged cel shockwave ring
		-- Painted fire (vfx-designer skill library, assets/library/fire, ours). Meteor (Nir 12-09). "" until
		-- uploaded to the LegendsOn group; the Fallback plays meanwhile. Pre-coloured: drawn with Role "Paint".
		EngineFire = { Id = "rbxasset://textures/particles/fire_main.dds" },
		FireComet = { Id = "rbxassetid://113492363367239", Fallback = "EngineFire" }, -- fire_comet: a meteor head with its fire trail
		FireStreak = { Id = "rbxassetid://89924607061509", Fallback = "EngineFire" }, -- fire_streak: tiling band of flame streaks (trail beam)
		FireballSheet = { Id = "rbxassetid://113826005168582", Grid = "4x4", Fallback = "ToonSmoke" }, -- fireball_violent_sheet
		FlameSheet = { Id = "rbxassetid://127632372993867", Grid = "4x4", Fallback = "EngineFire" }, -- flame_sheet: one flame licking up
		FireRing = { Id = "rbxassetid://100218766161399", Fallback = "ToonRing" }, -- fire_ring: a broken ring of flames, from above
		FireScorch = { Id = "rbxassetid://107036244308754", Fallback = "" }, -- fire_scorch: glowing crack web, from above
		ScorchSoot = { Id = "rbxassetid://92565453203591", Fallback = "" }, -- scorch_soot: soot stain that darkens the ground
		-- White copies of the painted fire (same art, colour removed) so a Meteor skin tints them its own colour.
		-- Uploaded to the LegendsOn group 12-09 (Nir 12-09: Meteor skins).
		FireCometW = { Id = "rbxassetid://108847668721729", Fallback = "FireComet" },
		FireStreakW = { Id = "rbxassetid://102762983270259", Fallback = "FireStreak" },
		FireballSheetW = { Id = "rbxassetid://82215378795031", Grid = "4x4", Fallback = "FireballSheet" },
		FlameSheetW = { Id = "rbxassetid://101206226078791", Grid = "4x4", Fallback = "FlameSheet" },
		FireRingW = { Id = "rbxassetid://120529596315140", Fallback = "FireRing" },
		FireScorchW = { Id = "rbxassetid://125926240072513", Fallback = "FireScorch" },
	} :: { [string]: Texture },

	-- Meshes: the Warrior's v2 set (ARI, Blender). Same ids, read from WarriorFXConfig.
	Meshes = WarriorFXConfig.Meshes,
	MeshThickness = WarriorFXConfig.MeshThickness,

	-- Library effects played on class actions (src/client/VFX/Library/Bindings.luau). Action = a Lua pattern
	-- on the action id; On = "Strike" (default: the action goes Active, plays on a whiff too, under the
	-- attacker) or "Hit" (each confirmed hit, at the hit). Empty = nothing in live combat changes.
	Bindings = {
		-- BENCHMARK B on Benchmark A (the Warrior in Stormguard, Orel 12-04: one VFX attached to the one
		-- sample character). Skyfall's landing has no concept card of its own (it borrows WN2's hit), so the
		-- impact adds to it without changing a picked card.
		{
			Class = "Warrior",
			Action = "^ClassWarriorSkyfall$",
			Effect = "EnergyImpact",
			On = "Strike", -- the landing, hit or whiff
			Palette = "Storm",
			Scale = 1,
			Benchmark = true, -- only while workspace "BenchmarkLook" is on (BenchmarkLookConfig, live A/B)
		},
	} :: {
		{
			Class: string,
			Action: string,
			Effect: string,
			On: string?,
			Palette: string?,
			Scale: number?,
			Intensity: number?,
			Benchmark: boolean?,
		}
	},

	-- Sounds (LegendsOn group audio, ours: ElevenLabs via Creative Claw, see art/audio/*/AUDIO_SOURCES.md).
	Sounds = {
		HeavyImpact = "rbxassetid://137445235746004", -- Warrior hit_finisher
		VoidImpact = img(TankFXConfig.Sounds.TN8), -- Tank Titan Slam landing
		MeteorImpact = "rbxassetid://106121150746876", -- meteor impact v3: rock smash + boom + rumble (Nir 12-09: "powerful")
		-- Meteor skins' booms (art/audio/meteor/skins, LegendsOn 12-09; "" = the Lava boom plays)
		MeteorImpactFrost = "rbxassetid://102684864048740", -- glass + ice shatter over the boom
		MeteorImpactVoid = "rbxassetid://134757267551518", -- low plasma impact over the boom
		MeteorImpactHoly = "rbxassetid://71093622870792", -- bright shimmer over the boom
		MeteorImpactVenom = "rbxassetid://83038504316573", -- wet splash + slime over the boom
	} :: { [string]: string },
	-- Seconds of silence at the start of a sound file, skipped so the hit lands on the frame (the meteor booms were
	-- delivered with a pre-roll: Nir 12-11, "the explosion only at the moment of impact").
	SoundStart = {
		MeteorImpact = 0.085,
		MeteorImpactFrost = 0.048,
		MeteorImpactVoid = 0.085,
		MeteorImpactHoly = 0.034,
	} :: { [string]: number },
}

return VFXLibraryConfig
