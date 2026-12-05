--!strict
-- BENCHMARK (vfx-library/Energy/EnergyImpact): the anime energy impact / explosion that sets the quality bar
-- before the other 29 library effects (Orel's VFX pipeline brief, 12-04). Neon toon look like the picks:
-- a black core wrapped in a glowing rim, white-hot centre, two-tone volumes, an invert frame.
-- Built from the RAW asset FB_ImpactFlash (EnergyImpact_Raw, below) upgraded with 22 more layers over all
-- five systems. Tier 1 (phones) keeps the read: flash, shell, burst, floor ring, spikes, sparks, light, sound.

local Types = require(script.Parent.Parent.Types)

local EnergyImpact: Types.Effect = {
	Name = "EnergyImpact",
	Category = "Energy",
	Doc = "Anime energy impact / explosion: heavy hits, slams, landings, projectile detonations.",
	Palette = "Storm",
	Priority = 2,
	Layers = {
		-- 0.00 the punch: screen, light, sound, shake (Orel's 12-04 target: a frame-filling icy burst)
		{ Kind = "Post", Life = 0.12, Strength = 0.7, Frames = 1 }, -- DANA round 5: Strength 0.9 -> 0.7; own invert frame
		{ Kind = "Light", Life = 0.15, Role = "Rim", Brightness = 3, Range = 24 }, -- round 5: was 0.25 s / 4 (the bright tail)
		{ Kind = "Sound", Life = 2, Sound = "HeavyImpact", Volume = 1 }, -- plays out on its own; does not hold the effect
		{ Kind = "Shake", Life = 0.38, Strength = 1.4 },
		-- core flash: a white-hot glow that fills the view, then a hard star that spins as it pops
		{ Kind = "Flash", Life = 0.1, Texture = "Glow", Role = "Core", From = 3, To = 12, Hold = 0.02, Offset = 1.2 }, -- 0.10 s, To 12
		{
			Kind = "Flash",
			Life = 0.07, -- DANA round 4 (was 0.10)
			Texture = "StarBurst",
			Role = "Core",
			Role2 = "Rim",
			From = 3,
			To = 14, -- (was 20)
			Spin = 140,
			Offset = 1.2, -- (was 2.5: the white sat on the hero's chest)
		},
		-- anime impact lines: radial speed lines that punch out and vanish (manga hit frame)
		{
			Kind = "Flash",
			Life = 0.12, -- round 3 (was 0.15)
			Tier = 2,
			Texture = "ImpactLines",
			Role = "Core",
			Role2 = "Rim",
			From = 10,
			To = 34,
			Offset = 2.5,
		},
		-- main energy burst: black core collapses while the neon rim shell blows out
		{ Kind = "Shell", Life = 0.25, Role = "Rim", Role2 = "Dark", From = 1.5, To = 8, Offset = 1.2 }, -- E2; offset was 2
		-- the burst sheet (the raw asset's slot, now our toon spike burst, tinted and layered under the volumes)
		{
			Kind = "Burst",
			Life = 0.22, -- round 5 (was 0.3)
			Texture = "EnergyBurst",
			Role = "Rim",
			Count = 1,
			Size = 16, -- round 3 (was 26: the biggest white layer over the hero)
			Emission = 0.45, -- round 5 (was 0.6)
			Offset = 1.5, -- (was 2.5)
		},
		-- lightning: jagged bolts crackling out along the floor (the reference's signature), plus fork sheets
		{
			Kind = "Bolts",
			Life = 0.32, -- round 5 (was 0.42): the cyan floor glow was the bright tail
			Role = "Rim",
			Role2 = "Core",
			Count = 6,
			Size = 16,
			Segments = 7,
			Thickness = 0.55, -- round 3 (was 0.7)
		},
		{
			Kind = "Burst",
			Life = 0.26,
			Tier = 2,
			Texture = "LightningFork",
			Role = "Core",
			Role2 = "Rim",
			Count = 3,
			Size = 7, -- round 3 (was 10)
			Spread = 60,
			Emission = 1,
			Offset = 1, -- (was 2)
		},
		-- anime spike burst: 3D wedges radiating out, grow then snap back
		{
			Kind = "Spikes",
			Life = 0.24,
			Role = "Rim",
			Role2 = "Dark",
			Count = 10,
			Size = 13,
			Thickness = 0.65,
			Offset = 2,
		},
		-- shockwaves: the air ring facing the camera, then two floor rings (rim, then its black wake)
		{ Kind = "Ring", Life = 0.22, Role = "Core", Role2 = "Rim", Face = "Camera", From = 3, To = 24, Offset = 2.5 },
		{ Kind = "Ring", At = 0.02, Life = 0.4, Role = "Rim", Face = "Ground", Mesh = "ShockRing", From = 4, To = 18 }, -- DANA final: inside the outer ring
		{
			Kind = "Ring",
			At = 0.06,
			Life = 0.5,
			Tier = 2,
			Role = "Dark",
			Face = "Ground",
			Mesh = "ShockRing",
			From = 4,
			To = 20, -- DANA final: radius ~10, the 14x14 box corners
		},
		-- secondary particles: white-to-rim sparks fanning out, black shards falling
		{
			Kind = "Burst",
			Life = 0.55,
			Texture = "Spark",
			Role = "Core",
			Role2 = "Rim",
			Count = 40,
			Size = 1.5,
			Size2 = 0.2,
			Face = "Velocity",
			Speed = 50,
			Speed2 = 95,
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
			Size = 1.1,
			Speed = 28,
			Speed2 = 50,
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
			Speed = 52,
			Spread = 70,
			Gravity = 40,
			Thickness = 0.55,
			Offset = 2,
		},
		-- dust / snow spray: a low wall of the floor's own colour blown outward, then fine specks
		{
			Kind = "Burst",
			At = 0.02,
			Life = 0.9,
			Texture = "ToonSmoke",
			Role = "Smoke", -- DANA N2: dark dust, never the ground tint (grass read olive)
			Role2 = "Haze",
			Fade0 = 0.35, -- DANA AFTER5 (was 0.5: the dissipation beat got lost)
			Count = 10,
			Size = 4,
			Size2 = 8, -- (was 10) so the puffs stay at boot height, never at the chest
			Speed = 30,
			Speed2 = 46,
			Spread = 85,
			Drag = 6,
			Gravity = 20, -- holds the dust low (any puff that leaves upward settles)
			Offset = 0.3, -- (was 0.5)
		},
		{
			Kind = "Burst",
			At = 0.03,
			Life = 0.9,
			Tier = 2,
			Texture = "Spark",
			Role = "Core",
			Role2 = "Haze", -- (was the floor colour)
			Count = 30,
			Size = 0.5,
			Size2 = 0.1,
			Speed = 20,
			Speed2 = 45,
			Spread = 80,
			Gravity = 25,
			Drag = 2,
			Offset = 0.5,
		},
		-- impact debris: floor chunks thrown out, bounce once, fade
		{
			Kind = "Debris",
			At = 0.03,
			Life = 0.9, -- round 3 (was 1.1): the effect is gone by about 1 s
			Role = "Dark",
			Role2 = "Rim",
			Count = 4, -- DANA E6
			Tint = "Dark", -- E6: gunmetal shards in the palette's dark, not the floor colour
			Size = 0.4, -- QUINN 12-05: was 1-2 studs, one chunk covered the frame
			Size2 = 0.9,
			Speed = 16,
			Speed2 = 24,
			Range = 6, -- hidden within 6 studs of the camera
		},
		-- lingering: dark toon smoke and the floor crack
		{
			Kind = "Burst",
			At = 0.06,
			Life = 0.9,
			Tier = 2,
			Texture = "ToonSmoke",
			Role = "Smoke", -- DANA N2 (was Dark -> Rim)
			Role2 = "Haze",
			Fade0 = 0.5,
			Count = 6,
			Size = 7,
			Size2 = 12,
			Speed = 4,
			Speed2 = 9,
			Spread = 80,
			Drag = 3,
			Offset = 1,
		},
		{
			Kind = "Decal",
			At = 0.02,
			Life = 0.75, -- DANA E7 + round 3 (was 0.9): gone by 0.77 s
			Role = "Rim",
			Role2 = "Dark",
			Mesh = "GroundCrack",
			Size = 20,
			Hold = 0.15, -- (was 0.4: it read fully opaque at 0.65 s)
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
