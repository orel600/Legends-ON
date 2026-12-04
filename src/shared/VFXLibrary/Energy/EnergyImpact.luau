--!strict
-- BENCHMARK (vfx-library/Energy/EnergyImpact): the anime energy impact / explosion that sets the quality bar
-- before the other 29 library effects (Orel's VFX pipeline brief, 12-04). Neon toon look like the picks:
-- a black core wrapped in a glowing rim, white-hot centre, two-tone volumes, an invert frame.
-- Built from the RAW asset FB_ImpactFlash (EnergyImpact_Raw, below) upgraded with 15 more layers over all
-- five systems. Tier 1 (phones) keeps the read: flash, shell, burst, floor ring, spikes, sparks, light, sound.

local Types = require(script.Parent.Parent.Types)

local EnergyImpact: Types.Effect = {
	Name = "EnergyImpact",
	Category = "Energy",
	Doc = "Anime energy impact / explosion: heavy hits, slams, landings, projectile detonations.",
	Palette = "Storm",
	Priority = 2,
	Layers = {
		-- 0.00 the punch: screen, light, sound, shake
		{ Kind = "Post", Life = 0.24, Strength = 1, Frames = 1 },
		{ Kind = "Light", Life = 0.26, Role = "Rim", Brightness = 4, Range = 18 },
		{ Kind = "Sound", Life = 2, Sound = "HeavyImpact", Volume = 0.9 },
		{ Kind = "Shake", Life = 0.3, Strength = 1 },
		-- core flash: a white-hot glow and a hard star that spins as it pops
		{ Kind = "Flash", Life = 0.16, Texture = "Glow", Role = "Core", From = 3, To = 16, Hold = 0.03, Offset = 2.5 },
		{
			Kind = "Flash",
			Life = 0.13,
			Texture = "StarBurst",
			Role = "Core",
			Role2 = "Rim",
			From = 2,
			To = 13,
			Spin = 140,
			Offset = 2.5,
		},
		-- anime impact lines: radial speed lines that punch out and vanish (manga hit frame)
		{
			Kind = "Flash",
			Life = 0.14,
			Tier = 2,
			Texture = "ImpactLines",
			Role = "Core",
			Role2 = "Rim",
			From = 8,
			To = 24,
			Offset = 2.5,
		},
		-- main energy burst: black core collapses while the neon rim shell blows out
		{ Kind = "Shell", Life = 0.42, Role = "Rim", Role2 = "Dark", From = 1.2, To = 9, Offset = 2 },
		-- the burst sheet (the raw asset, now tinted, bigger and layered under the volumes)
		{
			Kind = "Burst",
			Life = 0.38,
			Texture = "EnergyBurst",
			Role = "Rim",
			Count = 1,
			Size = 18,
			Emission = 1,
			Offset = 2.5,
		},
		-- anime spike burst: 3D wedges radiating out, grow then snap back
		{
			Kind = "Spikes",
			Life = 0.22,
			Role = "Rim",
			Role2 = "Dark",
			Count = 10,
			Size = 10,
			Thickness = 0.55,
			Offset = 2,
		},
		-- shockwaves: the air ring facing the camera, then two floor rings (rim, then its black wake)
		{ Kind = "Ring", Life = 0.2, Role = "Core", Role2 = "Rim", Face = "Camera", From = 2, To = 16, Offset = 2.5 },
		{ Kind = "Ring", At = 0.02, Life = 0.38, Role = "Rim", Face = "Ground", Mesh = "ShockRing", From = 3, To = 26 },
		{
			Kind = "Ring",
			At = 0.06,
			Life = 0.46,
			Tier = 2,
			Role = "Dark",
			Face = "Ground",
			Mesh = "ShockRing",
			From = 3,
			To = 31,
		},
		-- secondary particles: white-to-rim sparks fanning out, black shards falling
		{
			Kind = "Burst",
			Life = 0.5,
			Texture = "Spark",
			Role = "Core",
			Role2 = "Rim",
			Count = 26,
			Size = 1.3,
			Size2 = 0.2,
			Face = "Velocity",
			Speed = 40,
			Speed2 = 78,
			Spread = 180,
			Drag = 5,
			Emission = 1,
			Offset = 2,
		},
		{
			Kind = "Burst",
			Life = 0.6,
			Tier = 2,
			Texture = "Shard",
			Role = "Dark",
			Count = 10,
			Size = 1,
			Speed = 25,
			Speed2 = 45,
			Spread = 75,
			Gravity = 60,
			Offset = 2,
		},
		-- energy trails: glowing motes on arcs, each pulling a trail
		{
			Kind = "Streaks",
			At = 0.02,
			Life = 0.45,
			Tier = 2,
			Role = "Core",
			Role2 = "Rim",
			Count = 8,
			Speed = 46,
			Spread = 70,
			Gravity = 40,
			Thickness = 0.5,
			Offset = 2,
		},
		-- impact debris: floor chunks thrown out, bounce once, fade
		{
			Kind = "Debris",
			At = 0.03,
			Life = 1.1,
			Role = "Dark",
			Role2 = "Rim",
			Count = 8,
			Size = 0.9,
			Size2 = 1.8,
			Speed = 22,
			Speed2 = 34,
		},
		-- lingering: toon smoke and the floor crack
		{
			Kind = "Burst",
			At = 0.06,
			Life = 0.9,
			Tier = 2,
			Texture = "ToonSmoke",
			Role = "Dark",
			Role2 = "Rim",
			Count = 6,
			Size = 6,
			Size2 = 10,
			Speed = 4,
			Speed2 = 9,
			Spread = 80,
			Drag = 3,
			Offset = 1,
		},
		{
			Kind = "Decal",
			At = 0.02,
			Life = 1.4,
			Role = "Rim",
			Role2 = "Dark",
			Mesh = "GroundCrack",
			Size = 16,
			Hold = 0.6,
		},
	},
}

-- The original asset alone (FB_ImpactFlash as one particle), for the before / after video.
local EnergyImpactRaw: Types.Effect = {
	Name = "EnergyImpact_Raw",
	Category = "Energy",
	Doc = "Benchmark 'before': the raw FB_ImpactFlash sheet as it comes, no upgrade.",
	Palette = "Storm",
	Layers = {
		{ Kind = "Burst", Life = 0.3, Texture = "ImpactFlash", Role = "Core", Count = 1, Size = 12, Offset = 2.5 },
	},
}

return { EnergyImpact, EnergyImpactRaw }
