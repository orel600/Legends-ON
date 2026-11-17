--!strict
-- Builds the Storm Maces (Orel 17.11) at server start into ServerStorage.Models.Weapons (MaceR /
-- MaceL), the Stormrend way, so the normal weapon path (ModelSwapConfig.WeaponAttach.Tank) mounts
-- them crossed on the tank's back. Geometry, materials and colours ported from the installer's
-- part-builder (design space: studs at scale 1, +Y up the mace, the grip centre at the origin);
-- side = 1 is the right-hand mace, side = -1 its exact mirror (runes, flanges and cord spiral turn
-- the other way). NOT ported: its Tool, scripts, remotes, BindableEvents, poses, attacks / stats /
-- keys and every effect; effects come from VFX Studio later, on the "VFX_*" hooks.
-- Each mace: an invisible "Grip" root (PrimaryPart, the pivot), every part welded to it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local StormMacesConfig = require(ReplicatedStorage.Shared.Config.StormMacesConfig)

local StormMacesBuilder = {}

local COL = StormMacesConfig.Colors
local M = Enum.Material
local BLOCK, BALL, CYL = Enum.PartType.Block, Enum.PartType.Ball, Enum.PartType.Cylinder
local VERT = CFrame.Angles(0, 0, math.pi / 2) -- cylinders run along X: stand them on Y
local rad = math.rad
local HY = 2.72 -- design-space height of the head's centre

function StormMacesBuilder.build(name: string, side: number, scale: number): Model
	local model = Instance.new("Model")
	model.Name = name

	local root = Instance.new("Part")
	root.Name = "Grip"
	root.Size = Vector3.new(0.2, 0.2, 0.2) * scale
	root.Transparency = 1
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.Massless = true
	root.CastShadow = false
	root.CFrame = CFrame.identity
	root.Parent = model
	model.PrimaryPart = root

	local count: { [string]: number } = {}
	-- A part at design-space `cf` (its position scaled here: uniform scaling commutes with the
	-- rotations), welded to the root. shape nil = a WedgePart.
	local function part(
		partName: string,
		shape: Enum.PartType?,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		mat: Enum.Material
	): BasePart
		local p: BasePart
		if shape then
			local block = Instance.new("Part")
			block.Shape = shape
			p = block
		else
			p = Instance.new("WedgePart")
		end
		count[partName] = (count[partName] or 0) + 1
		p.Name = if count[partName] > 1 then `{partName}{count[partName]}` else partName
		p.Size = size * scale
		p.CFrame = cf.Rotation + cf.Position * scale
		p.Color = color
		p.Material = mat
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CastShadow = mat ~= M.Neon and mat ~= M.ForceField
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = p
		weld.Parent = p
		return p
	end
	local function cyl(
		partName: string,
		len: number,
		dia: number,
		y: number,
		color: Color3,
		mat: Enum.Material,
		tilt: number?
	)
		part(
			partName,
			CYL,
			Vector3.new(len, dia, dia),
			CFrame.new(0, y, 0) * CFrame.Angles(0, 0, tilt or 0) * VERT,
			color,
			mat
		)
	end

	-- pommel + grip
	part("Pommel", BALL, Vector3.new(0.44, 0.44, 0.44), CFrame.new(0, -0.8, 0), COL.Steel, M.Metal)
	cyl("PommelRune", 0.06, 0.40, -0.66, COL.Energy, M.Neon)
	cyl("LowerCollar", 0.12, 0.42, -0.60, COL.Trim, M.Metal)
	cyl("Wrap", 1.16, 0.34, 0, COL.Grip, M.Fabric)
	for _, y in { -0.44, -0.22, 0, 0.22, 0.44 } do
		cyl("Cord", 0.07, 0.38, y, COL.Cord, M.Fabric, rad(14) * side) -- spiral tilt = the mirror cue
	end
	cyl("Guard", 0.16, 0.50, 0.66, COL.Trim, M.Metal)

	-- haft
	cyl("Haft", 1.30, 0.28, 1.37, COL.Steel, M.Metal)
	cyl("HaftBand", 0.08, 0.34, 1.00, COL.Trim, M.Metal)
	cyl("HaftBand", 0.08, 0.34, 1.72, COL.Trim, M.Metal)
	part("HaftRune", BLOCK, Vector3.new(0.05, 0.95, 0.08), CFrame.new(0.135 * side, 1.37, 0), COL.Arc, M.Neon)
	cyl("Neck", 0.20, 0.52, 2.04, COL.Trim, M.Metal)
	cyl("NeckFlare", 0.10, 0.62, 2.12, COL.Trim, M.Metal)

	-- head
	part("Head", BALL, Vector3.new(1.5, 1.5, 1.5), CFrame.new(0, HY, 0), COL.Steel, M.Metal)
	cyl("RuneBand", 0.14, 1.56, HY, COL.Energy, M.Neon)
	cyl("ArcBand", 0.07, 1.30, HY + 0.42, COL.Arc, M.Neon)
	cyl("ArcBand", 0.07, 1.30, HY - 0.42, COL.Arc, M.Neon)
	for i = 0, 11 do
		local a = rad(side * (15 + 30 * i))
		local h = if i % 2 == 0 then 0.22 else 0.13
		part(
			"Rune",
			BLOCK,
			Vector3.new(0.09, h, 0.05),
			CFrame.new(0, HY, 0) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -0.785),
			COL.Core,
			M.Neon
		)
	end
	for i = 0, 7 do
		local cf = CFrame.new(0, HY, 0)
			* CFrame.Angles(0, rad(side * 45 * i), 0)
			* CFrame.new(0, 0, -0.72)
			* CFrame.Angles(0, 0, rad(12) * side)
		part("Flange", BLOCK, Vector3.new(0.11, 0.86, 0.46), cf, COL.Trim, M.Metal)
		part("FlangeTip", nil, Vector3.new(0.11, 0.22, 0.46), cf * CFrame.new(0, 0.54, 0), COL.Trim, M.Metal)
		part(
			"FlangeTip",
			nil,
			Vector3.new(0.11, 0.22, 0.46),
			cf * CFrame.new(0, -0.54, 0) * CFrame.Angles(0, 0, math.pi),
			COL.Trim,
			M.Metal
		)
	end
	if StormMacesConfig.ForceFieldShell then
		part("EnergyShell", BALL, Vector3.new(1.95, 1.95, 1.95), CFrame.new(0, HY, 0), COL.Energy, M.ForceField)
	end
	part("StormCore", BALL, Vector3.new(0.3, 0.3, 0.3), CFrame.new(0, HY + 0.75, 0), COL.Core, M.Neon)

	-- VFX hook points (design-space positions)
	local function hook(hookName: string, position: Vector3)
		local attachment = Instance.new("Attachment")
		attachment.Name = hookName
		attachment.Position = position * scale
		attachment.Parent = root
	end
	hook("VFX_HeadCore", Vector3.new(0, HY, 0))
	hook("VFX_HeadTop", Vector3.new(0, HY + 0.95, 0))
	hook("VFX_HeadBottom", Vector3.new(0, HY - 0.95, 0))
	hook("VFX_StormCore", Vector3.new(0, HY + 0.75, 0))
	hook("VFX_Haft", Vector3.new(0, 1.37, 0))
	hook("VFX_Pommel", Vector3.new(0, -0.8, 0))

	model.WorldPivot = root.CFrame -- grip centre, +Y up the mace
	return model
end

local function folder(parent: Instance, folderName: string): Instance
	local found = parent:FindFirstChild(folderName)
	if found then
		return found
	end
	local created = Instance.new("Folder")
	created.Name = folderName
	created.Parent = parent
	return created
end

-- Before KitService (weapons on characters). Imported models of the same names are renamed aside
-- (runtime only, never deleted) when ReplaceImported is on; otherwise they win.
function StormMacesBuilder.start()
	local weapons = folder(folder(ServerStorage, ModelSwapConfig.RootFolder), ModelSwapConfig.WeaponsFolder)
	local sides: { { name: string, side: number } } = {
		{ name = StormMacesConfig.RightName, side = 1 },
		{ name = StormMacesConfig.LeftName, side = -1 },
	}
	for _, entry in sides do
		local existing = weapons:FindFirstChild(entry.name)
		if existing then
			if not StormMacesConfig.ReplaceImported then
				continue
			end
			existing.Name = `{entry.name}_Imported`
		end
		StormMacesBuilder.build(entry.name, entry.side, StormMacesConfig.Scale).Parent = weapons
	end
end

return StormMacesBuilder
