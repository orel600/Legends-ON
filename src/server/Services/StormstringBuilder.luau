--!strict
-- Builds the Stormstring Longbow set (Orel 17.11) at server start, the Stormrend way:
--   ServerStorage.Models.Weapons.<Bow>, Weapons.<Quiver>, Projectiles.<Arrow>
-- so the normal paths use them: ModelSwapConfig.WeaponAttach.Archer (our left-hand bow and torso
-- quiver) and the client's arrow drawing (ModelSwap copies Projectiles to ReplicatedStorage).
-- Geometry, materials and colours ported from the installer's part-builder (design space: studs at
-- scale 1, +Y up the bow, -Z toward the target, +Z the string side). NOT ported: its Tool, scripts,
-- remote, BindableEvent hits, attacks / stats / keys, poses, and every effect (particles, beams,
-- lights, trails, lightning). Effects come from VFX Studio later, on the "VFX_*" Attachments.
-- Each model: an invisible root part (PrimaryPart, the pivot) with every other part welded to it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local StormstringConfig = require(ReplicatedStorage.Shared.Config.StormstringConfig)

local StormstringBuilder = {}

local COL = StormstringConfig.Colors
local MAT = Enum.Material
local CYL = Enum.PartType.Cylinder
local BALL = Enum.PartType.Ball
local rad = math.rad

-- Upper limb profile { y, z, thickness }; the lower limb mirrors it in Y.
local LIMB_POINTS = {
	{ 0.583, -0.057, 0.195 },
	{ 1.029, -0.051, 0.144 },
	{ 1.543, 0.111, 0.12 },
	{ 1.954, 0.309, 0.103 },
	{ 2.229, 0.411, 0.069 },
	{ 2.40, 0.343, 0.05 },
}
local NOCK = Vector3.new(0, 2.229, 0.41)

type Options = { shape: Enum.PartType?, wedge: boolean?, transparency: number? }
type Maker = (name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, opts: Options?) -> BasePart

-- A model with an invisible root at the origin; returns the model, the root and a part maker whose
-- CFrames are in design space (scaled here).
local function assembly(name: string, rootName: string, rootSize: Vector3, scale: number): (Model, Part, Maker)
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = rootName
	root.Size = rootSize * scale
	root.Transparency = 1
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.Massless = true
	root.CastShadow = false
	root.CFrame = CFrame.identity
	root.Parent = model
	model.PrimaryPart = root

	local function make(
		partName: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		mat: Enum.Material,
		opts: Options?
	): BasePart
		local o: Options = opts or {}
		local p: BasePart
		if o.wedge then
			p = Instance.new("WedgePart")
		else
			local part = Instance.new("Part")
			if o.shape then
				part.Shape = o.shape
			end
			p = part
		end
		p.Name = partName
		p.Size = size * scale
		p.CFrame = cf.Rotation + cf.Position * scale
		p.Color = color
		p.Material = mat
		p.Transparency = o.transparency or 0
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CastShadow = mat ~= MAT.Neon and mat ~= MAT.ForceField
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = p
		weld.Parent = p
		return p
	end
	return model, root, make
end

-- Design-space CFrame: position, then rotation in degrees (the installer's L()).
local function L(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(rad(rx or 0), rad(ry or 0), rad(rz or 0))
end

local function hook(parent: BasePart, name: string, position: Vector3, scale: number)
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.Position = position * scale
	attachment.Parent = parent
end

local HALOS = StormstringConfig.ForceFieldHalos

function StormstringBuilder.buildBow(scale: number): Model
	local model, root, bp = assembly(StormstringConfig.BowName, "Handle", Vector3.new(0.2, 0.5, 0.2), scale)

	-- grip + riser
	bp("Grip", Vector3.new(0.44, 0.2, 0.2), L(0, 0, 0, 0, 0, 90), COL.Wrap, MAT.Fabric, { shape = CYL })
	for i, y in { -0.17, -0.085, 0, 0.085, 0.17 } do
		bp(
			`GripBand{i}`,
			Vector3.new(0.03, 0.215, 0.215),
			L(0, y, 0, 0, 0, 90),
			if y == 0 then COL.Energy else COL.Trim,
			if y == 0 then MAT.Neon else MAT.Metal,
			{ shape = CYL }
		)
	end
	bp("RiserSpine", Vector3.new(0.1, 1.15, 0.07), L(0, 0, -0.235), COL.Trim, MAT.Metal)
	bp("ArrowRest", Vector3.new(0.1, 0.03, 0.12), L(0.12, 0.24, 0), COL.Trim, MAT.Metal)

	for _, side in { 1, -1 } do
		local tag = if side > 0 then "Upper" else "Lower"
		bp(`Riser{tag}`, Vector3.new(0.16, 0.44, 0.38), L(0, 0.42 * side, -0.03), COL.Metal, MAT.Metal)
		bp(`RiserStud{tag}`, Vector3.new(0.06, 0.16, 0.16), L(0, 0.6 * side, -0.27, 45, 0, 0), COL.Purple, MAT.Neon)
		bp(`Core{tag}`, Vector3.new(0.2, 0.2, 0.2), L(0, 0.42 * side, -0.05), COL.Purple, MAT.Neon, { shape = BALL })
		if HALOS then
			bp(
				`CoreHalo{tag}`,
				Vector3.new(0.34, 0.34, 0.34),
				L(0, 0.42 * side, -0.05),
				COL.Purple,
				MAT.ForceField,
				{ shape = BALL }
			)
		end
		hook(root, `VFX_Core{tag}`, Vector3.new(0, 0.42 * side, -0.05), scale)

		-- limb: a segmented neon blade along the recurve profile
		local firstSegment: CFrame? = nil
		for i = 1, #LIMB_POINTS - 1 do
			local a, b = LIMB_POINTS[i], LIMB_POINTS[i + 1]
			local pa = Vector3.new(0, a[1] * side, a[2])
			local pb = Vector3.new(0, b[1] * side, b[2])
			local d = pb - pa
			local cf = CFrame.fromMatrix((pa + pb) / 2, Vector3.xAxis, d.Unit)
			if i == 1 then
				firstSegment = cf
			end
			local th = (a[3] + b[3]) / 2
			-- QUINN: Cyan, not the white Energy, to match the reference's cyan-white limbs.
			bp(`Limb{tag}{i}`, Vector3.new(0.14, d.Magnitude + 0.06, th), cf, COL.Cyan, MAT.Neon)
			if HALOS then
				bp(`LimbHalo{tag}{i}`, Vector3.new(0.22, d.Magnitude + 0.08, th + 0.08), cf, COL.Cyan, MAT.ForceField)
			end
			if i <= 3 then
				bp(
					`LimbFin{tag}{i}`,
					Vector3.new(0.05, 0.22 - i * 0.03, 0.3 - i * 0.04),
					cf * CFrame.new(0, 0, -(th / 2 + 0.12)),
					if i == 2 then COL.Purple else COL.Trim,
					if i == 2 then MAT.Neon else MAT.Metal,
					{ wedge = true }
				)
			end
		end
		if firstSegment then
			bp(
				`LimbSocket{tag}`,
				Vector3.new(0.19, 0.36, 0.17),
				firstSegment * CFrame.new(0, -0.05, -0.04),
				COL.Metal,
				MAT.Metal
			)
		end
		bp(
			`TipCrystal{tag}`,
			Vector3.new(0.1, 0.24, 0.1),
			L(0, 2.34 * side, 0.3, -25 * side, 45, 0),
			COL.Purple,
			MAT.Neon
		)
		if HALOS then
			bp(
				`TipHalo{tag}`,
				Vector3.new(0.3, 0.3, 0.3),
				L(0, 2.34 * side, 0.3),
				COL.Purple,
				MAT.ForceField,
				{ shape = BALL }
			)
		end
		hook(root, `VFX_Tip{tag}`, Vector3.new(0, 2.34 * side, 0.3), scale)
	end

	-- The string: a thin energy filament between the nocks (the design's Beam, as a Part).
	bp("String", Vector3.new(0.035, NOCK.Y * 2, 0.035), L(NOCK.X, 0, NOCK.Z), COL.Energy, MAT.Neon)
	hook(root, "VFX_NockTop", NOCK, scale)
	hook(root, "VFX_NockBottom", Vector3.new(NOCK.X, -NOCK.Y, NOCK.Z), scale)
	hook(root, "VFX_StringCentre", Vector3.new(NOCK.X, 0, NOCK.Z), scale)
	hook(root, "VFX_ArrowRest", Vector3.new(0.12, 0.24, 0), scale)

	model.WorldPivot = root.CFrame -- grip centre, +Y up the bow
	return model
end

function StormstringBuilder.buildQuiver(scale: number): Model
	local model, root, qp = assembly(StormstringConfig.QuiverName, "QuiverRoot", Vector3.new(0.4, 2.2, 0.4), scale)
	qp("QuiverBody", Vector3.new(2.2, 0.52, 0.52), L(0, 0, 0, 0, 0, 90), COL.Metal, MAT.Metal, { shape = CYL })
	qp("QuiverBase", Vector3.new(0.12, 0.46, 0.46), L(0, -1.12, 0, 0, 0, 90), COL.Trim, MAT.Metal, { shape = CYL })
	qp("QuiverLip", Vector3.new(0.1, 0.58, 0.58), L(0, 1.08, 0, 0, 0, 90), COL.Trim, MAT.Metal, { shape = CYL })
	qp("QuiverMouth", Vector3.new(0.02, 0.48, 0.48), L(0, 1.11, 0, 0, 0, 90), COL.Wrap, MAT.Fabric, { shape = CYL })
	for i, y in { 0.6, -0.1, -0.8 } do
		qp(`QuiverBand{i}`, Vector3.new(0.07, 0.55, 0.55), L(0, y, 0, 0, 0, 90), COL.Energy, MAT.Neon, { shape = CYL })
	end
	for i = 0, 2 do
		local a = i * 120 + 20
		qp(
			`QuiverSeam{i}`,
			Vector3.new(0.05, 1.7, 0.05),
			L(math.sin(rad(a)) * 0.26, 0, math.cos(rad(a)) * 0.26, 0, a, 0),
			COL.Purple,
			MAT.Neon
		)
	end
	qp("QuiverEmblem", Vector3.new(0.28, 0.28, 0.04), L(0, 0.15, 0.27, 0, 0, 45), COL.Purple, MAT.Neon)
	qp("QuiverEmblemRing", Vector3.new(0.4, 0.4, 0.03), L(0, 0.15, 0.262, 0, 0, 45), COL.Trim, MAT.Metal)
	for i, o in { { 0, 0 }, { 0.1, 0.05 }, { -0.1, 0.04 }, { 0.05, -0.1 }, { -0.06, -0.09 } } do
		local tilt = (i - 3) * 4
		qp(
			`QuiverArrowShaft{i}`,
			Vector3.new(0.05, 0.9, 0.05),
			L(o[1], 1.35, o[2], tilt, 0, -tilt),
			COL.Trim,
			MAT.Metal
		)
		qp(
			`QuiverArrowFletch{i}`,
			Vector3.new(0.02, 0.32, 0.14),
			L(o[1], 1.62, o[2], tilt, i * 37, -tilt),
			if i % 2 == 0 then COL.Purple else COL.Energy,
			MAT.Neon
		)
		qp(
			`QuiverArrowNock{i}`,
			Vector3.new(0.08, 0.08, 0.08),
			L(o[1], 1.8, o[2]),
			COL.Energy,
			MAT.Neon,
			{ shape = BALL }
		)
	end
	hook(root, "VFX_QuiverMouth", Vector3.new(0, 1.11, 0), scale)
	model.WorldPivot = root.CFrame
	return model
end

-- Points along -Z, pivot at its centre (what the client's arrow drawing expects).
function StormstringBuilder.buildArrow(scale: number): Model
	local model, root, ap = assembly(StormstringConfig.ArrowName, "ArrowRoot", Vector3.new(0.07, 0.07, 0.07), scale)
	ap("ArrowShaft", Vector3.new(0.07, 0.07, 3.0), CFrame.identity, COL.Energy, MAT.Neon)
	ap("ArrowHeadUp", Vector3.new(0.04, 0.16, 0.5), L(0, 0.08, -1.75), COL.Purple, MAT.Neon, { wedge = true })
	ap(
		"ArrowHeadDown",
		Vector3.new(0.04, 0.16, 0.5),
		L(0, -0.08, -1.75, 0, 0, 180),
		COL.Purple,
		MAT.Neon,
		{ wedge = true }
	)
	ap(
		"ArrowHeadRight",
		Vector3.new(0.04, 0.16, 0.5),
		L(0.08, 0, -1.75, 0, 0, -90),
		COL.Energy,
		MAT.Neon,
		{ wedge = true }
	)
	ap(
		"ArrowHeadLeft",
		Vector3.new(0.04, 0.16, 0.5),
		L(-0.08, 0, -1.75, 0, 0, 90),
		COL.Energy,
		MAT.Neon,
		{ wedge = true }
	)
	ap("ArrowCollar", Vector3.new(0.13, 0.13, 0.13), L(0, 0, -1.5), COL.Trim, MAT.Metal, { shape = BALL })
	if HALOS then
		ap("ArrowTipHalo", Vector3.new(0.45, 0.45, 0.45), L(0, 0, -1.85), COL.Purple, MAT.ForceField, { shape = BALL })
	end
	for k = 0, 2 do
		ap(
			`ArrowVane{k}`,
			Vector3.new(0.02, 0.16, 0.5),
			CFrame.Angles(0, 0, rad(120 * k)) * L(0, 0.11, 1.15),
			if k == 0 then COL.Purple else COL.Energy,
			MAT.Neon
		)
	end
	ap("ArrowNock", Vector3.new(0.1, 0.1, 0.1), L(0, 0, 1.5), COL.Energy, MAT.Neon, { shape = BALL })
	hook(root, "VFX_ArrowHead", Vector3.new(0, 0, -1.5), scale)
	hook(root, "VFX_ArrowTail", Vector3.new(0, 0, 1.4), scale)
	hook(root, "VFX_TrailTop", Vector3.new(0, 0.12, 1.45), scale)
	hook(root, "VFX_TrailBottom", Vector3.new(0, -0.12, 1.45), scale)
	model.WorldPivot = root.CFrame
	return model
end

local function folder(parent: Instance, name: string): Instance
	local found = parent:FindFirstChild(name)
	if found then
		return found
	end
	local created = Instance.new("Folder")
	created.Name = name
	created.Parent = parent
	return created
end

-- Puts one built model in `parent`. An imported model of the same name is renamed aside (runtime
-- only, never deleted) when ReplaceImported is on; otherwise it wins and nothing is built.
local function place(parent: Instance, name: string, build: () -> Model)
	local existing = parent:FindFirstChild(name)
	if existing then
		if not StormstringConfig.ReplaceImported then
			return
		end
		existing.Name = `{name}_Imported`
	end
	build().Parent = parent
end

-- Before KitService (weapons on characters) and ModelSwap.start (copies Projectiles to clients).
function StormstringBuilder.start()
	local root = folder(ServerStorage, ModelSwapConfig.RootFolder)
	local weapons = folder(root, ModelSwapConfig.WeaponsFolder)
	local projectiles = folder(root, ModelSwapConfig.ProjectilesFolder)
	place(weapons, StormstringConfig.BowName, function()
		return StormstringBuilder.buildBow(StormstringConfig.BowScale)
	end)
	place(weapons, StormstringConfig.QuiverName, function()
		return StormstringBuilder.buildQuiver(StormstringConfig.QuiverScale)
	end)
	place(projectiles, StormstringConfig.ArrowName, function()
		return StormstringBuilder.buildArrow(StormstringConfig.ArrowScale)
	end)
end

return StormstringBuilder
