--!strict
-- WAVE CLEAR (vfx-library/UI/WaveClear): the short "you did it" moment on your own hero when an arena wave
-- is cleared (played by src/client/WaveClearFx.luau). Calm and golden, not a hit: no shake, no invert frame,
-- no black core. One idea: a gold ring opens on the floor and a fountain of light lifts off the hero.
-- Beats: 0.00 a small star pops at the chest -> 0.02 the floor ring opens -> 0.05 sparks rise in a thin
-- column and arc out -> gone by about 1.2 s. Thin lines and specks with dark space between, never a fat glow.
-- Phones (tier 1): star, floor ring, rising sparks, light (checked in Studio at tier 1: ~1.3 s, at most 9 parts). Only shared textures (no new uploads).

local Types = require(script.Parent.Parent.Types)

local WaveClear: Types.Effect = {
	Name = "WaveClear",
	Category = "UI",
	Doc = "Arena wave cleared: a gold floor ring and a rising fountain of light on your own hero.",
	Palette = "Victory",
	Priority = 1,
	Layers = {
		-- 0.00 the pop: a small warm light and a star that spins open at the chest, gone in 0.14 s
		{ Kind = "Light", Life = 0.35, Role = "Rim", Brightness = 2.5, Range = 18 },
		{
			Kind = "Flash",
			Life = 0.14,
			Texture = "StarBurst",
			Role = "Core",
			Role2 = "Rim",
			From = 1.5,
			To = 9,
			Spin = 120,
			Offset = 2.6,
		},
		-- 0.02 the floor ring: a thin gold line that opens wide, then a second, softer ring inside it
		{ Kind = "Ring", At = 0.02, Life = 0.7, Role = "Rim", Face = "Ground", Mesh = "ShockRing", From = 2, To = 22 },
		{ Kind = "Ring", At = 0.12, Life = 0.6, Tier = 2, Role = "Accent", Face = "Ground", From = 2, To = 13 },
		-- 0.05 the fountain: specks that lift off the feet in a narrow column and slow as they climb
		{
			Kind = "Burst",
			At = 0.05,
			Life = 1.2,
			Texture = "Spark",
			Role = "Core",
			Role2 = "Rim",
			Count = 30,
			Size = 1,
			Size2 = 0.15,
			Face = "Velocity",
			Speed = 12,
			Speed2 = 24,
			Spread = 18,
			Drag = 0.8,
			Gravity = -4, -- negative: they keep rising
			Emission = 1,
			Hold = 0.4,
			Offset = 0.4,
		},
		-- a few glowing motes that arc up and out, each pulling a short trail (PC / good phones)
		{
			Kind = "Streaks",
			At = 0.06,
			Life = 0.7,
			Tier = 2,
			Role = "Core",
			Role2 = "Rim",
			Count = 6,
			Speed = 26,
			Spread = 40,
			Gravity = 30,
			Thickness = 0.3,
			Offset = 1,
		},
		-- fine glitter that drifts down after the fountain (the settle beat)
		{
			Kind = "Burst",
			At = 0.25,
			Life = 0.9,
			Tier = 2,
			Texture = "Spark",
			Role = "Rim",
			Role2 = "Accent",
			Count = 14,
			Size = 0.35,
			Size2 = 0.08,
			Speed = 4,
			Speed2 = 9,
			Spread = 70,
			Drag = 2,
			Gravity = 4,
			Emission = 1,
			Offset = 4.5,
		},
	},
}

return { WaveClear }
