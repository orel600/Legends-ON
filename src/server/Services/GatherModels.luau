--!strict
-- The gatherable tree and rock, built in code (low-poly: flat SmoothPlastic blocks), from the shapes of
-- Nir's training templates (roblox-learn world/Templates). The model layout is what GatherService needs:
--   Stump : the base that stays
--   Cut   : the pieces that come off, one per hit (4)
--   Top   : what falls (trees: Trunk first) or bursts (rocks); must hold a part called "Crown"
-- Built at the origin, standing on y = 0; GatherService scales, turns and places copies.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)

local Pal = TownConfig.Palette
local C = Color3.fromRGB

local GatherModels = {}

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- A tall tree (about 6 characters high): 4 trunk quarters to cut, then the trunk and a blocky crown.
function GatherModels.tree(): Model
	local m = Instance.new("Model")
	m.Name = "Tree"
	local bark, barkLight = Pal.WoodDark, Pal.Wood
	part(m, "Stump", Vector3.new(3.4, 1.5, 3.4), CFrame.new(0, 0.75, 0), bark)
	local cut = folder(m, "Cut")
	local q = 0.85
	for i, offset in { Vector3.new(-q, 0, -q), Vector3.new(q, 0, -q), Vector3.new(q, 0, q), Vector3.new(-q, 0, q) } do
		part(
			cut,
			`Quarter{i}`,
			Vector3.new(1.7, 3, 1.7),
			CFrame.new(offset + Vector3.new(0, 3, 0)),
			if i % 2 == 0 then barkLight else bark
		)
	end
	local top = folder(m, "Top")
	part(top, "Trunk", Vector3.new(3, 16.5, 3), CFrame.new(0, 12.75, 0), bark)
	local leaves = Pal.Leaves
	part(top, "Crown", Vector3.new(12, 11, 12), CFrame.new(0, 24, 0) * CFrame.Angles(0, math.rad(20), 0), leaves[1])
	part(
		top,
		"CrownL",
		Vector3.new(7.5, 7, 7.5),
		CFrame.new(-5, 21, 2) * CFrame.Angles(0.2, math.rad(50), 0.15),
		leaves[2]
	)
	part(
		top,
		"CrownR",
		Vector3.new(7, 6.5, 7),
		CFrame.new(4.5, 20.5, -2.5) * CFrame.Angles(-0.15, math.rad(-30), 0.2),
		leaves[3]
	)
	part(
		top,
		"CrownT",
		Vector3.new(6.5, 6, 6.5),
		CFrame.new(1, 30, 1) * CFrame.Angles(0.1, math.rad(65), -0.1),
		leaves[2]
	)
	return m
end

-- A big boulder (2 to 2.5 characters high): 4 outer shells to break, then the core bursts.
function GatherModels.rock(): Model
	local m = Instance.new("Model")
	m.Name = "Rock"
	local light, mid, dark = C(150, 146, 138), Pal.Stone, Pal.StoneDark
	part(
		m,
		"Stump",
		Vector3.new(10, 1.2, 9),
		CFrame.new(0, 0.6, 0, 0.990268, 0, 0.139173, 0, 1, 0, -0.139173, 0, 0.990268),
		dark
	)
	local cut = folder(m, "Cut")
	-- stylua: ignore start
	part(cut, "ShellEast", Vector3.new(3.4, 7, 7.2),
		CFrame.new(3.8, 4.5, 0.2, 0.982278, -0.155578, 0.104528, 0.156434, 0.987688, 0, -0.103242, 0.016352, 0.994522), mid)
	part(cut, "ShellNorth", Vector3.new(7.2, 6.8, 3.4),
		CFrame.new(0.2, 4.4, 3.7, 0.997564, -0.010912, 0.068898, 0, 0.987688, 0.156434, -0.069756, -0.156053, 0.985282), dark)
	part(cut, "ShellWest", Vector3.new(3.4, 6.6, 7),
		CFrame.new(-3.8, 4.3, -0.2, 0.98393, 0.155839, -0.087156, -0.156434, 0.987688, 0, 0.086083, 0.013634, 0.996195), mid)
	part(cut, "ShellSouth", Vector3.new(7, 6.4, 3.4),
		CFrame.new(-0.2, 4.2, -3.7, 0.994522, -0.016352, -0.103242, 0, 0.987688, -0.156434, 0.104528, 0.155578, 0.982278), dark)
	local top = folder(m, "Top")
	part(top, "Crown", Vector3.new(6.4, 8.4, 6.2),
		CFrame.new(0, 5.3, 0, 0.939693, 0.023858, 0.341187, 0, 0.997564, -0.069756, -0.34202, 0.06555, 0.937404), mid)
	part(top, "Peak", Vector3.new(5.2, 4.4, 5),
		CFrame.new(0.4, 10.4, -0.3, 0.797318, 0.212635, 0.564863, -0.137059, 0.975224, -0.173648, -0.587791, 0.061034, 0.806707), light)
	part(top, "Knob", Vector3.new(3.4, 3, 3.6),
		CFrame.new(-1.8, 9.6, 1.6, 0.907673, -0.24321, -0.34202, 0.258819, 0.965926, 0, 0.330366, -0.088521, 0.939693), dark)
	-- stylua: ignore end
	return m
end

return GatherModels
