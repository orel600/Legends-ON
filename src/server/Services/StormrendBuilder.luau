--!strict
-- Builds the Stormrend sword (welded Parts, Neon; no lights, particles or trail: those old effects
-- were removed with the pre-toolkit VFX, Orel 3.12) into ServerStorage.Models.Weapons.Stormrend at server start, so the normal weapon
-- path (ModelSwapConfig.WeaponAttach, KitVisuals) puts it in the warrior's hand. An imported model of
-- the same name (ARI, later) wins: nothing is built then.
-- Geometry ported from the installer's part-builder (design space: Y up the blade, grip centre at
-- GRIP_Y); its scripts, remote, damage, Tool and Bloom were NOT ported.
-- The Handle (invisible, at the grip) is the PrimaryPart and the pivot; every other part is welded
-- to it, so the whole sword can swing on one joint.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local StormrendConfig = require(ReplicatedStorage.Shared.Config.StormrendConfig)

local StormrendBuilder = {}

local GRIP_Y = 1.38 -- design-space Y of the grip centre (the Handle origin)

local MAT = Enum.Material
local CYL = Enum.PartType.Cylinder
local BALL = Enum.PartType.Ball
local UP = CFrame.Angles(0, 0, math.rad(90)) -- cylinders run along X: stand them on Y

function StormrendBuilder.build(scale: number): Model
	local COL = StormrendConfig.Colors
	local model = Instance.new("Model")
	model.Name = StormrendConfig.ModelName

	local function v(x: number, y: number, z: number?): Vector3
		return Vector3.new(x, y - GRIP_Y, z or 0) * scale
	end
	local function at(x: number, y: number, z: number?): CFrame
		return CFrame.new(v(x, y, z))
	end

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.24, 1.16, 0.24) * scale
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CanQuery = false
	handle.Massless = true
	handle.CFrame = CFrame.identity
	handle.Parent = model
	model.PrimaryPart = handle

	local function mk(
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		mat: Enum.Material,
		shape: Enum.PartType?
	): Part
		local p = Instance.new("Part")
		if shape then
			p.Shape = shape
		end
		p.Name = name
		p.Size = size * scale
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if mat == MAT.Neon then
			p.CastShadow = false
		end
		p.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = handle
		w.Part1 = p
		w.Parent = p
		return p
	end

	-- A box from point a to b in the blade plane; `off` shifts it along the outward normal.
	local function strip(
		name: string,
		a: { number },
		b: { number },
		width: number,
		depth: number,
		z: number,
		color: Color3,
		mat: Enum.Material,
		off: number?,
		ext: number?
	): Part
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local len = math.sqrt(dx * dx + dy * dy)
		local nx, ny = dy / len, -dx / len
		local o = off or 0
		local mx, my = (a[1] + b[1]) / 2 + nx * o, (a[2] + b[2]) / 2 + ny * o
		return mk(
			name,
			Vector3.new(len + (ext or 0), width, depth),
			at(mx, my, z) * CFrame.Angles(0, 0, math.atan2(dy, dx)),
			color,
			mat
		)
	end

	-- Pommel
	mk(
		"PommelSpike",
		Vector3.new(0.17, 0.17, 0.17),
		at(0, 0.14) * CFrame.Angles(0, math.rad(45), math.rad(45)), -- GLB (ARI 17.11)
		COL.Hilt,
		MAT.Metal
	)
	mk("PommelBase", Vector3.new(0.06, 0.26, 0.26), at(0, 0.28) * UP, COL.Hilt, MAT.Metal, CYL)
	mk("PommelCore", Vector3.new(0.38, 0.38, 0.38), at(0, 0.48), COL.Core, MAT.Neon, BALL)
	for i = 0, 3 do
		local a = math.rad(45 + 90 * i)
		mk(
			`PommelProng{i}`,
			Vector3.new(0.06, 0.46, 0.06),
			at(math.cos(a) * 0.18, 0.48, math.sin(a) * 0.18),
			COL.Hilt,
			MAT.Metal
		)
	end
	mk("PommelCap", Vector3.new(0.14, 0.30, 0.30), at(0, 0.73) * UP, COL.Hilt, MAT.Metal, CYL)

	-- Grip
	mk("Grip", Vector3.new(1.16, 0.24, 0.24), at(0, 1.38) * UP, COL.Leather, MAT.Fabric, CYL)
	for i, y in { 1.0, 1.2, 1.4, 1.6, 1.8 } do
		mk(`GripWrap{i}`, Vector3.new(0.05, 0.27, 0.27), at(0, y) * UP, COL.Hilt, MAT.Metal, CYL)
	end

	-- Crossguard
	mk("GuardCenter", Vector3.new(0.64, 0.42, 0.28), at(0, 2.18), COL.Hilt, MAT.Metal)
	for _, s in { 1, -1 } do
		local side = if s > 0 then "R" else "L"
		-- GLB fidelity (ARI 17.11): wing A path / width, 0.28-deep wings, 0.30-deep inlays.
		strip(`GuardWingA_{side}`, { 0.26 * s, 2.17 }, { 0.88 * s, 2.22 }, 0.32, 0.28, 0, COL.Hilt, MAT.Metal)
		strip(`GuardWingB_{side}`, { 0.84 * s, 2.20 }, { 1.14 * s, 2.62 }, 0.16, 0.28, 0, COL.Hilt, MAT.Metal, 0, 0.04)
		strip(`GuardInlayA_{side}`, { 0.32 * s, 2.13 }, { 0.86 * s, 2.24 }, 0.05, 0.30, 0, COL.Core, MAT.Neon)
		strip(`GuardInlayB_{side}`, { 0.86 * s, 2.25 }, { 1.08 * s, 2.54 }, 0.05, 0.30, 0, COL.Core, MAT.Neon, 0, 0.03)
	end
	-- Gem socket (GLB): two octagon rings (8 boxes each) around the gem, front and back.
	local socketRadius = 0.228
	for _, z in { 0.15, -0.15 } do
		for i = 0, 7 do
			local angle = math.rad(45 * i)
			mk(
				`GuardGemSocket{if z > 0 then "F" else "B"}{i}`,
				Vector3.new(0.19, 0.056, 0.056),
				at(math.cos(angle) * socketRadius, 2.18 + math.sin(angle) * socketRadius, z)
					* CFrame.Angles(0, 0, angle + math.rad(90)),
				COL.Hilt,
				MAT.Metal
			)
		end
	end
	local diamond = CFrame.Angles(0, 0, math.rad(45))
	mk("GuardGem", Vector3.new(0.24, 0.24, 0.42), at(0, 2.18) * diamond, COL.Core, MAT.Neon)

	-- Blade: the outline (right edge up, left edge down), edges, glowing rims, fullers.
	local R = {
		{ 0.29, 2.38 }, -- GLB base point
		{ 0.34, 2.95 },
		{ 0.25, 3.20 },
		{ 0.38, 3.70 },
		{ 0.29, 3.95 },
		{ 0.40, 4.50 },
		{ 0.22, 5.15 },
		{ 0, 5.70 },
	}
	local L = {
		{ -0.29, 2.38 }, -- GLB base point
		{ -0.30, 2.75 },
		{ -0.38, 3.30 },
		{ -0.27, 3.55 },
		{ -0.39, 4.15 },
		{ -0.30, 4.40 },
		{ -0.34, 4.75 },
		{ -0.16, 5.30 },
		{ 0, 5.70 },
	}
	local O: { { number } } = {}
	for _, p in R do
		table.insert(O, p)
	end
	for i = #L - 1, 1, -1 do
		table.insert(O, L[i])
	end
	mk("BladeSpine", Vector3.new(0.44, 2.50, 0.17), at(0, 3.65), COL.Steel, MAT.Metal)
	mk("BladeSpineTip", Vector3.new(0.20, 0.55, 0.17), at(0, 5.175), COL.Steel, MAT.Metal)
	for i = 1, #O - 1 do
		local a, b = O[i], O[i + 1]
		local tipSeg = a[2] == 5.70 or b[2] == 5.70
		local w = if tipSeg then 0.09 else 0.24
		strip(`BladeEdge{i}`, a, b, w, 0.15, 0, COL.Steel, MAT.Metal, -w / 2)
	end
	-- Edge glow on the GLB's own glow outline (ARI 17.11): ~0.09 outside the steel, tip at 5.942
	-- (0.24 past the steel tip). Strips 0.10 wide, offset -0.05 (inward), 0.07 deep.
	local GR = {
		{ 0.349, 2.31 },
		{ 0.432, 2.96 },
		{ 0.344, 3.204 },
		{ 0.474, 3.704 },
		{ 0.383, 3.957 },
		{ 0.492, 4.503 },
		{ 0.305, 5.179 },
		{ 0, 5.942 },
	}
	local GL = {
		{ -0.353, 2.31 },
		{ -0.389, 2.74 },
		{ -0.473, 3.313 },
		{ -0.364, 3.56 },
		{ -0.483, 4.157 },
		{ -0.392, 4.411 },
		{ -0.432, 4.759 },
		{ -0.245, 5.331 },
		{ 0, 5.942 },
	}
	local G: { { number } } = {}
	for _, p in GR do
		table.insert(G, p)
	end
	for i = #GL - 1, 1, -1 do
		table.insert(G, GL[i])
	end
	for i = 1, #G - 1 do
		local a, b = G[i], G[i + 1]
		local tipSeg = a[2] == 5.942 or b[2] == 5.942
		strip(`BladeEdgeGlow{i}`, a, b, 0.10, 0.07, 0, COL.Bolt, MAT.Neon, -0.05, if tipSeg then 0.02 else 0.06)
	end
	local F =
		{ { 0, 2.55 }, { 0.06, 3.05 }, { -0.05, 3.45 }, { 0.07, 3.95 }, { -0.04, 4.40 }, { 0.03, 4.85 }, { 0, 5.20 } }
	for i = 1, #F - 1 do
		for _, z in { 0.096, -0.096 } do
			strip(
				`BladeFuller{i}{if z > 0 then "F" else "B"}`,
				F[i],
				F[i + 1],
				0.07 - i * 0.006,
				0.02,
				z,
				COL.Plasma,
				MAT.Neon,
				0,
				0.05
			)
		end
	end

	-- Attachments: hook points for the new Warrior effects (WarriorFX / WarriorRestFX use these names).
	local function att(name: string, pos: Vector3): Attachment
		local a = Instance.new("Attachment")
		a.Name = name
		a.Position = pos
		a.Parent = handle
		return a
	end
	att("CoreAttachment", v(0, 2.18))
	att("BladeLight", v(0, 3.9))
	att("VFX_Blade", v(0, 4.0))
	att("VFX_Tip", v(0, 5.6))
	att("VFX_Core", v(0, 2.18))
	att("VFX_Pommel", v(0, 0.48)) -- the pommel core's centre
	model.WorldPivot = handle.CFrame -- pivot at the grip, +Y along the blade
	return model
end

-- Puts the built sword at ServerStorage.Models.Weapons.Stormrend unless one is already there.
function StormrendBuilder.start()
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	if not root then
		root = Instance.new("Folder")
		root.Name = ModelSwapConfig.RootFolder
		root.Parent = ServerStorage
	end
	local weapons = root:FindFirstChild(ModelSwapConfig.WeaponsFolder)
	if not weapons then
		weapons = Instance.new("Folder")
		weapons.Name = ModelSwapConfig.WeaponsFolder
		weapons.Parent = root
	end
	if weapons:FindFirstChild(StormrendConfig.ModelName) then
		return -- an imported model wins
	end
	local sword = StormrendBuilder.build(StormrendConfig.Scale)
	sword.Parent = weapons
end

return StormrendBuilder
