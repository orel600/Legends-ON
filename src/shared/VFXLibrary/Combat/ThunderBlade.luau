--!strict
-- WB B "Thunder Blade" hit, native 3D (combat overhaul benchmark, MAX 12-05). The picked look (sample
-- warrior.js MOVES.WB style B): each cut calls a forked bolt from the sky onto the target, a short flash, a
-- floor ring, sparks. Same picks, same hit timing (bound On = "Hit"), sharp at any size, LightEmission by the
-- Storm rule (dark and red solid, glow only on the 1-2 hot core layers). Replaces the blurry WB_Cut1/2 sheets
-- only while the benchmark look is on (VFXLibraryConfig.Bindings, Benchmark = true).
local Types = require(script.Parent.Parent.Types)

local function bolt(thickness: number): Types.Layer
	return {
		Kind = "Bolts",
		Sky = true, -- one forked bolt straight down onto the hit
		Life = 0.2,
		Role = "Rim",
		Role2 = "Core",
		Count = 1,
		Size = 11,
		Segments = 9,
		Thickness = thickness,
	}
end

local ThunderCut: Types.Effect = {
	Name = "ThunderCut",
	Category = "Combat",
	Doc = "Warrior basic cut hit (WB B): sky bolt onto the target, flash, floor ring, sparks.",
	Palette = "Storm",
	Priority = 2,
	Layers = {
		{ Kind = "Light", Life = 0.12, Role = "Rim", Brightness = 2, Range = 14 },
		{ Kind = "Shake", Life = 0.15, Strength = 0.6 },
		bolt(0.5),
		{ Kind = "Flash", Life = 0.07, Texture = "Glow", Role = "Core", From = 1.5, To = 5, Hold = 0.01, Offset = 1 },
		{ Kind = "Shell", Life = 0.14, Role = "Rim", Role2 = "Dark", From = 0.8, To = 3.2, Offset = 1 },
		{ Kind = "Ring", Life = 0.3, Role = "Rim", Face = "Ground", Mesh = "ShockRing", From = 1.5, To = 9 },
		{
			Kind = "Burst",
			Life = 0.3,
			Texture = "Spark",
			Role = "Core",
			Count = 10,
			Size = 0.35,
			Speed = 11,
			Speed2 = 4,
			Drag = 3,
			Gravity = 8,
			Emission = 0.35,
			Offset = 1,
		},
		{
			Kind = "Spikes",
			Life = 0.2,
			Tier = 2,
			Role = "Rim",
			Role2 = "Dark",
			Count = 6,
			Size = 3.2,
			Thickness = 0.28,
			Offset = 1,
		},
	},
}

local ThunderFinisher: Types.Effect = {
	Name = "ThunderFinisher",
	Category = "Combat",
	Doc = "Warrior basic finisher hit (WB B): the storm pillar drives down the blade into the ground.",
	Palette = "Storm",
	Priority = 2,
	Layers = {
		{ Kind = "Post", Life = 0.1, Strength = 0.6, Frames = 1 },
		{ Kind = "Light", Life = 0.18, Role = "Rim", Brightness = 3, Range = 22 },
		{ Kind = "Shake", Life = 0.3, Strength = 1.1 },
		bolt(0.9),
		{ Kind = "Flash", Life = 0.09, Texture = "Glow", Role = "Core", From = 2.5, To = 9, Hold = 0.015, Offset = 1 },
		{ Kind = "Shell", Life = 0.22, Role = "Rim", Role2 = "Dark", From = 1.2, To = 6, Offset = 1 },
		{ Kind = "Ring", Life = 0.4, Role = "Rim", Face = "Ground", Mesh = "ShockRing", From = 2, To = 14 },
		{
			Kind = "Ring",
			At = 0.08,
			Life = 0.35,
			Role = "Core",
			Face = "Ground",
			Mesh = "ShockRing",
			From = 1.5,
			To = 9,
			Tier = 2,
		},
		{ Kind = "Decal", Life = 1.2, Role = "Dark", Mesh = "GroundCrack", Size = 9, Hold = 0.6 },
		{ Kind = "Debris", Life = 0.9, Count = 6, Tint = "Dark", Size = 0.35, Size2 = 0.7 },
		{
			Kind = "Burst",
			Life = 0.4,
			Texture = "Spark",
			Role = "Core",
			Count = 18,
			Size = 0.4,
			Speed = 13,
			Speed2 = 5,
			Drag = 3,
			Gravity = 9,
			Emission = 0.35,
			Offset = 1,
		},
		{
			Kind = "Spikes",
			Life = 0.24,
			Tier = 2,
			Role = "Rim",
			Role2 = "Dark",
			Count = 9,
			Size = 4.5,
			Thickness = 0.35,
			Offset = 1,
		},
	},
}

return { ThunderCut, ThunderFinisher }
