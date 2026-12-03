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
	HitMarkers = false,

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

	-- Phase 1 decision 1 (Orel, 3.12). Red ONLY for the parry. No gold anywhere.
	Colors = {
		Edge = Color3.fromRGB(77, 232, 255), -- cyan #4DE8FF
		Body = Color3.fromRGB(31, 75, 255), -- deep blue #1F4BFF, body and trail
		Energy = Color3.fromRGB(138, 43, 255), -- purple #8A2BFF accent (and the Lunge cut line)
		Core = Color3.fromRGB(255, 255, 255), -- white: cores and flashes only
		Dark = Color3.fromRGB(5, 5, 10), -- black #05050A: contrast, shards, smoke
		Parry = Color3.fromRGB(255, 26, 46), -- red #FF1A2E: the parry
		-- Orel via QUINN 3.12: the Whirlwind and Battle Cry rings in black and red (the parry's red).
		Fury = Color3.fromRGB(255, 26, 46),
	},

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

	-- Textures (256 px) and flipbooks (512 px, 4x4). "" = the emitter's default sprite.
	Textures = {
		Spark = "",
		Shard = "",
		Smoke = "",
		Flash = "",
		Slash = "",
		StarburstRing = "",
	} :: { [string]: string },

	-- The blade trail on Stormrend during the strike (sword attachments from StormrendBuilder).
	Trail = {
		From = "VFX_Blade",
		To = "VFX_Tip",
		Lifetime = 0.14,
		WidthScale = 1,
		LightEmission = 0.8,
		Texture = "",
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
	-- Cast = an Impacts recipe played at the Warrior's own feet at the strike (rings, the landing).
	Swings = {
		Cut = { TrailColor = "Body", TrailTip = "Edge", Sound = "Swing" },
		Finisher = { TrailColor = "Energy", TrailTip = "Edge", Sound = "SwingHeavy" },
		Lunge = { TrailColor = "Energy", TrailTip = "Core", Sound = "Lunge" }, -- the purple cut line
		Spin = { TrailColor = "Body", TrailTip = "Edge", Sound = "Spin", Cast = "SpinRing" },
		-- the Whirlwind skill: its wind-up whoosh at the strike, the release in its ring
		Whirl = { TrailColor = "Body", TrailTip = "Edge", Sound = "WhirlCharge", Cast = "WhirlRing" },
		Cry = { Sound = "Cry", Cast = "CryRing" },
		Skyfall = { TrailColor = "Edge", TrailTip = "Core", Sound = "SwingHeavy", Cast = "SkyfallLand" },
	} :: { [string]: { TrailColor: string?, TrailTip: string?, Sound: string, Cast: string? } },

	-- Impact recipes, at hitPos on the server's confirm. Counts before the quality scale; each recipe
	-- must stay within Budget.ParticlesPerEffect at scale 1 (WarriorFX checks and trims).
	Impacts = {
		Hit = {
			Flash = { Count = 1, Size = 2.2, Color = "Core", Lifetime = 0.12 },
			Sparks = { Count = 14, Size = 0.35, Color = "Edge", Speed = 28, Lifetime = 0.25 },
			Shards = { Count = 5, Size = 0.3, Color = "Dark", Speed = 18, Lifetime = 0.3 },
			Light = { Brightness = 3, Range = 8, Color = "Edge", Seconds = 0.08 },
			Sounds = { "HitBody" },
			HitStopSeconds = 0, -- HitFeedback keeps its own (unchanged)
		},
		Heavy = {
			Flash = { Count = 1, Size = 3.4, Color = "Core", Lifetime = 0.16 },
			Sparks = { Count = 20, Size = 0.45, Color = "Edge", Speed = 34, Lifetime = 0.32 },
			Shards = { Count = 8, Size = 0.4, Color = "Dark", Speed = 22, Lifetime = 0.4 },
			Smoke = { Count = 4, Size = 2.4, Color = "Dark", Speed = 4, Lifetime = 0.6 },
			Ring = { Color = "Energy", From = 1, To = 9, Seconds = 0.25 },
			Light = { Brightness = 5, Range = 12, Color = "Energy", Seconds = 0.12 },
			Sounds = { "FinisherBody" },
			HitStopSeconds = 0,
		},
		Blocked = {
			Flash = { Count = 1, Size = 1.6, Color = "Edge", Lifetime = 0.1 },
			Sparks = { Count = 10, Size = 0.3, Color = "Core", Speed = 24, Lifetime = 0.2 },
			Shards = { Count = 3, Size = 0.25, Color = "Dark", Speed = 14, Lifetime = 0.25 },
			Light = { Brightness = 2, Range = 6, Color = "Edge", Seconds = 0.06 },
			Sounds = { "BlockRing" },
			HitStopSeconds = 0,
		},
		Parried = {
			Flash = { Count = 1, Size = 3.8, Color = "Core", Lifetime = 0.14 },
			Sparks = { Count = 18, Size = 0.4, Color = "Parry", Speed = 30, Lifetime = 0.3 },
			Shards = { Count = 6, Size = 0.3, Color = "Dark", Speed = 20, Lifetime = 0.3 },
			Ring = { Color = "Parry", From = 1, To = 7, Seconds = 0.2 },
			Light = { Brightness = 5, Range = 10, Color = "Parry", Seconds = 0.1 },
			Sounds = { "Parry", "Stun" }, -- the parry, then the attacker's stun
			HitStopSeconds = 0,
			-- Client-only post pulse for the PARRIER only, 0.1 s (the brief), never permanent.
			Pulse = { Seconds = 0.1, Contrast = 0.25, Saturation = -0.3, TintColor = "Parry" },
		},
		-- Lunge through one enemy: a thin bright pierce, purple accent.
		Pierce = {
			Flash = { Count = 1, Size = 2.6, Color = "Core", Lifetime = 0.12 },
			Sparks = { Count = 16, Size = 0.3, Color = "Energy", Speed = 36, Lifetime = 0.22 },
			Shards = { Count = 5, Size = 0.3, Color = "Dark", Speed = 22, Lifetime = 0.3 },
			Light = { Brightness = 4, Range = 9, Color = "Energy", Seconds = 0.08 },
			Sounds = { "HitBody" },
		},
		-- Casts (at the Warrior's feet, at the strike).
		SpinRing = { -- (QUINN 3.12: bigger and brighter, black and red)
			Flash = { Count = 1, Size = 5, Color = "Fury", Lifetime = 0.14 },
			Sparks = { Count = 22, Size = 0.6, Color = "Fury", Speed = 34, Lifetime = 0.35 },
			Smoke = { Count = 6, Size = 3.4, Color = "Dark", Speed = 10, Lifetime = 0.55 },
			Ring = { Color = "Fury", Outline = "Dark", From = 3, To = 18, Seconds = 0.35, Thickness = 0.5, Start = 0 },
			Light = { Brightness = 5, Range = 14, Color = "Fury", Seconds = 0.15 },
			Sounds = {},
		},
		WhirlRing = { -- the Whirlwind skill's ring (as SpinRing) and its release sound
			Flash = { Count = 1, Size = 5, Color = "Fury", Lifetime = 0.14 },
			Sparks = { Count = 22, Size = 0.6, Color = "Fury", Speed = 34, Lifetime = 0.35 },
			Smoke = { Count = 6, Size = 3.4, Color = "Dark", Speed = 10, Lifetime = 0.55 },
			Ring = { Color = "Fury", Outline = "Dark", From = 3, To = 18, Seconds = 0.35, Thickness = 0.5, Start = 0 },
			Light = { Brightness = 5, Range = 14, Color = "Fury", Seconds = 0.15 },
			Sounds = { "Spin" }, -- the release
		},
		CryRing = { -- (QUINN 3.12: bigger and brighter, black and red)
			Flash = { Count = 1, Size = 6, Color = "Fury", Lifetime = 0.18 },
			Sparks = { Count = 20, Size = 0.6, Color = "Fury", Speed = 26, Lifetime = 0.45 },
			Shards = { Count = 10, Size = 0.5, Color = "Dark", Speed = 22, Lifetime = 0.45 },
			Ring = { Color = "Fury", Outline = "Dark", From = 3, To = 20, Seconds = 0.4, Thickness = 0.6, Start = 0 },
			Light = { Brightness = 6, Range = 16, Color = "Fury", Seconds = 0.18 },
			Sounds = {},
		},
		SkyfallLand = {
			Flash = { Count = 1, Size = 5, Color = "Core", Lifetime = 0.16 },
			Sparks = { Count = 18, Size = 0.45, Color = "Edge", Speed = 32, Lifetime = 0.35 },
			Shards = { Count = 8, Size = 0.45, Color = "Dark", Speed = 24, Lifetime = 0.45 },
			Smoke = { Count = 6, Size = 3, Color = "Dark", Speed = 6, Lifetime = 0.6 },
			Ring = { Color = "Edge", From = 2, To = 12, Seconds = 0.3 },
			Light = { Brightness = 5, Range = 14, Color = "Edge", Seconds = 0.14 },
			Sounds = { "Skyfall" }, -- the landing (the Heavy impact on a target adds its own)
		},
	} :: { [string]: any },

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
		GuardRaise = { "rbxassetid://110865869751318" }, -- guard_raise (not played yet: the guard look comes later)
		Lightning = { "rbxassetid://117679309349025" }, -- lightning (not played yet)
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
