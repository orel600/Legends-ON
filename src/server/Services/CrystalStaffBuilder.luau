--!strict
-- Builds the Crystal Staff (Orel 17.11) at server start into ServerStorage.Models.Weapons.<Staff>,
-- the Stormrend / Stormstring way, so the normal weapon path (ModelSwapConfig.WeaponAttach.Mage)
-- puts it in the mage's right hand. Geometry, materials and colours ported from the installer's
-- part-builder (design space: studs at scale 1, +Y up the staff, the grip centre at the origin).
-- NOT ported: its Tool, scripts, remote, BindableEvents, poses, attacks / stats / keys and every
-- effect (light, particles); effects come from VFX Studio later, on the "VFX_*" Attachments.
-- Joints: static parts are WeldConstraints to the Handle. The floating crystal hangs on one Weld
-- and each shard on its own, as Motor6Ds NAMED "Motor6D" under the moving part (VFX Studio's
-- Motor6DRotation / Motor6DMovement scripts read script.Parent.Motor6D), attribute Joint =
-- "CrystalFloat" / "ShardOrbit". VFX Studio drives them later; CrystalStaffSpin is an off fallback.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CrystalStaffConfig = require(ReplicatedStorage.Shared.Config.CrystalStaffConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)

local CrystalStaffBuilder = {}

local K = CrystalStaffConfig.Colors
local M = Enum.Material
local BLOCK, CYL, BALL = Enum.PartType.Block, Enum.PartType.Cylinder, Enum.PartType.Ball
local VERT = CFrame.Angles(0, 0, math.rad(90)) -- cylinders run along X: stand them on Y
local CORNER = CFrame.fromAxisAngle(Vector3.new(-1, 0, 1).Unit, math.acos(1 / math.sqrt(3))) -- a cube on a vertex
local rad = math.rad

type Extra = { Transparency: number?, Reflectance: number? }

function CrystalStaffBuilder.build(scale: number): Model
	local model = Instance.new("Model")
	model.Name = CrystalStaffConfig.ModelName

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.3, 0.9, 0.3) * scale
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CanQuery = false
	handle.Massless = true
	handle.CastShadow = false
	handle.CFrame = CFrame.identity
	handle.Parent = model
	model.PrimaryPart = handle

	local function scaled(cf: CFrame): CFrame
		return cf.Rotation + cf.Position * scale
	end

	-- A part at design-space `cf` relative to `anchor` (default the Handle), welded to it.
	local function part(
		name: string,
		shape: Enum.PartType,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		material: Enum.Material,
		extra: Extra?,
		anchor: BasePart?
	): Part
		local base = anchor or handle
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape
		p.Size = size * scale
		p.Color = color
		p.Material = material
		p.Transparency = if extra and extra.Transparency then extra.Transparency else 0
		p.Reflectance = if extra and extra.Reflectance then extra.Reflectance else 0
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CastShadow = material ~= M.Neon and material ~= M.Glass
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CFrame = base.CFrame * scaled(cf)
		p.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = base
		weld.Part1 = p
		weld.Parent = p
		return p
	end

	local function hook(parent: BasePart, name: string, position: Vector3)
		local attachment = Instance.new("Attachment")
		attachment.Name = name
		attachment.Position = position * scale
		attachment.Parent = parent
	end

	-- A part on its own Motor6D from the Handle (VFX Studio moves it by the Motor6D later).
	-- Replaces `p`'s WeldConstraint by a Motor6D from the Handle (rest pose C0 = cf, C1 = identity),
	-- named "Motor6D" and parented to `p` (VFX Studio: script.Parent.Motor6D).
	local function motor(p: BasePart, cf: CFrame, joint: string): Motor6D
		local constraint = p:FindFirstChildOfClass("WeldConstraint")
		if constraint then
			constraint:Destroy()
		end
		local m = Instance.new("Motor6D")
		m.Name = "Motor6D"
		m.Part0 = handle
		m.Part1 = p
		m.C0 = scaled(cf)
		m.C1 = CFrame.identity
		m:SetAttribute("Joint", joint)
		m.Parent = p
		return m
	end

	local function jointed(name: string, part0Cf: CFrame, joint: string): Part
		local p = part(name, BLOCK, Vector3.one * 0.1, part0Cf, K.Core, M.SmoothPlastic, { Transparency = 1 })
		motor(p, part0Cf, joint)
		return p
	end

	-- shaft + grip
	part("Shaft", CYL, Vector3.new(3.645, 0.18, 0.18), CFrame.new(0, -0.2025, 0) * VERT, K.Shaft, M.Wood)
	part("GripWrap", CYL, Vector3.new(0.82, 0.235, 0.235), VERT, K.Leather, M.Fabric)
	for i, y in { -0.3, -0.1, 0.1, 0.3 } do
		part(
			`GripRidge{i}`,
			CYL,
			Vector3.new(0.03, 0.25, 0.25),
			CFrame.new(0, y, 0) * CFrame.Angles(rad(12), 0, 0) * VERT,
			K.LeatherDark,
			M.Fabric
		)
	end
	for i, y in { -0.44, 0.44 } do
		part(`GripBand{i}`, CYL, Vector3.new(0.07, 0.275, 0.275), CFrame.new(0, y, 0) * VERT, K.Trim, M.Metal)
	end
	for i, y in { -1.55, -0.95, 0.7, 1.25, 1.42 } do
		part(`RuneBand{i}`, CYL, Vector3.new(0.035, 0.2, 0.2), CFrame.new(0, y, 0) * VERT, K.Rune, M.Neon)
	end

	-- carved runes: glowing strokes on 4 faces, 2 rows
	local STROKES = {
		{ { 0, 0.08, 0, -0.08 }, { -0.035, 0.02, 0.035, 0.065 } },
		{ { -0.035, 0.08, 0.035, -0.08 }, { 0.035, 0.08, -0.035, -0.08 } },
		{ { 0, 0.08, 0, -0.08 }, { 0, -0.01, 0.035, -0.06 }, { 0, -0.01, -0.035, -0.06 } },
		{ { -0.035, 0.07, 0.035, 0.07 }, { 0, 0.07, 0, -0.08 }, { -0.035, -0.02, 0.035, -0.02 } },
	}
	local r = 0
	for _, y in { -1.25, 0.98 } do
		for k = 0, 3 do
			r += 1
			local face = CFrame.new(0, y, 0) * CFrame.Angles(0, rad(k * 90 + 45), 0) * CFrame.new(0, 0, 0.09)
			for s, st in STROKES[(r - 1) % 4 + 1] do
				local x1, y1, x2, y2 = st[1], st[2], st[3], st[4]
				local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) + 0.025
				part(
					`Rune{r}_{s}`,
					BLOCK,
					Vector3.new(len, 0.025, 0.02),
					face
						* CFrame.new((x1 + x2) / 2, (y1 + y2) / 2, 0)
						* CFrame.Angles(0, 0, math.atan2(y2 - y1, x2 - x1)),
					K.Rune,
					M.Neon
				)
			end
		end
	end

	-- pommel + collar
	part("Pommel", BALL, Vector3.one * 0.28, CFrame.new(0, -1.96, 0), K.Trim, M.Metal)
	part("PommelRune", CYL, Vector3.new(0.04, 0.3, 0.3), CFrame.new(0, -1.96, 0) * VERT, K.Rune, M.Neon)
	part("CollarNeck", CYL, Vector3.new(0.14, 0.25, 0.25), CFrame.new(0, 1.52, 0) * VERT, K.Trim, M.Metal)
	part("CollarCup", CYL, Vector3.new(0.1, 0.38, 0.38), CFrame.new(0, 1.64, 0) * VERT, K.Trim, M.Metal)
	part("CollarRune", CYL, Vector3.new(0.03, 0.4, 0.4), CFrame.new(0, 1.64, 0) * VERT, K.Rune, M.Neon)

	-- four claws cradling the floating crystal
	for k = 0, 3 do
		local F = CFrame.Angles(0, rad(45 + k * 90), 0)
		local t1, L1, r0, y0 = rad(44), 0.72, 0.16, 1.66
		local ex, ey = r0 + math.sin(t1) * L1, y0 + math.cos(t1) * L1
		local t2, L2 = rad(-16), 0.62
		part(
			`ClawLower{k + 1}`,
			BLOCK,
			Vector3.new(0.07, L1, 0.11),
			F * CFrame.new(r0 + math.sin(t1) * L1 / 2, y0 + math.cos(t1) * L1 / 2, 0) * CFrame.Angles(0, 0, -t1),
			K.Trim,
			M.Metal
		)
		part(
			`ClawUpper{k + 1}`,
			BLOCK,
			Vector3.new(0.06, L2, 0.09),
			F * CFrame.new(ex + math.sin(t2) * L2 / 2, ey + math.cos(t2) * L2 / 2, 0) * CFrame.Angles(0, 0, -t2),
			K.Trim,
			M.Metal
		)
		part(`ClawJoint{k + 1}`, BALL, Vector3.one * 0.1, F * CFrame.new(ex, ey, 0), K.Trim, M.Metal)
		part(
			`ClawTip{k + 1}`,
			BALL,
			Vector3.one * 0.085,
			F * CFrame.new(ex + math.sin(t2) * L2, ey + math.cos(t2) * L2, 0),
			K.Rune,
			M.Neon
		)
	end

	-- the floating crystal: every gem welded to an invisible pivot on the "CrystalFloat" Motor6D
	local CY = CrystalStaffConfig.CrystalHeight
	local pivot = jointed("CrystalPivot", CFrame.new(0, CY, 0), "CrystalFloat")
	local glass: Extra = { Transparency = 0.3, Reflectance = 0.15 }
	local function gem(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, extra: Extra?)
		part(name, BLOCK, size, cf, color, mat, extra, pivot)
	end
	gem("CrystalCore", Vector3.one * 0.36, CORNER, K.Core, M.Neon)
	gem("CrystalBody", Vector3.new(0.5, 0.9, 0.5), CFrame.Angles(0, rad(45), 0), K.Crystal, M.Glass, glass)
	gem(
		"CrystalBodyInner",
		Vector3.new(0.44, 0.92, 0.44),
		CFrame.identity,
		K.CrystalAlt,
		M.Glass,
		{ Transparency = 0.45 }
	)
	gem("CrystalTipTop", Vector3.one * 0.52, CFrame.new(0, 0.45, 0) * CORNER, K.Crystal, M.Glass, glass)
	gem("CrystalTipBottom", Vector3.one * 0.4, CFrame.new(0, -0.45, 0) * CORNER, K.Crystal, M.Glass, glass)
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local tilt = CFrame.new(0.32 * side, -0.3, 0) * CFrame.Angles(0, 0, rad(-22 * side))
		gem(
			`CrystalSide{tag}`,
			Vector3.new(0.2, 0.45, 0.2),
			tilt * CFrame.Angles(0, rad(45), 0),
			K.CrystalAlt,
			M.Glass,
			{ Transparency = 0.25 }
		)
		gem(
			`CrystalSideTip{tag}`,
			Vector3.one * 0.2,
			tilt * CFrame.new(0, 0.225, 0) * CORNER,
			K.CrystalAlt,
			M.Glass,
			{ Transparency = 0.25 }
		)
	end
	hook(pivot, "VFX_CrystalCore", Vector3.zero)

	-- orbiting shards: each on its own "ShardOrbit" Motor6D (Index / Count attributes)
	local shards = CrystalStaffConfig.Shards
	for i = 1, shards.Count do
		local a = (i / shards.Count) * math.pi * 2
		local centre = CFrame.new(0, CY, 0)
		local offset = CFrame.Angles(0, a, 0) * CFrame.new(shards.Radius, 0, 0) * CFrame.Angles(0, rad(45), 0)
		local cf = centre * offset
		local shard = part(`Shard{i}`, BLOCK, Vector3.new(0.1, 0.26, 0.1), cf, K.Shard, M.Neon)
		local m = motor(shard, cf, "ShardOrbit")
		-- MAX 17.11: C0 = the ring centre, C1 = the inverse orbit offset (the same rest pose:
		-- Part1 = Handle * C0 * Transform * C1:Inverse()), so a Transform rotation about Y orbits the
		-- shard around the staff instead of turning it in place.
		m.C0 = scaled(centre)
		m.C1 = scaled(offset):Inverse()
		m:SetAttribute("Index", i)
		m:SetAttribute("Count", shards.Count)
	end

	hook(handle, "VFX_StaffTip", Vector3.new(0, CY + 0.75, 0))
	hook(handle, "VFX_ShardRing", Vector3.new(0, CY, 0))
	hook(handle, "VFX_Foot", Vector3.new(0, -2.1, 0))

	model:SetAttribute("Scale", scale) -- the client spin works in design studs
	CollectionService:AddTag(model, CrystalStaffConfig.Tag)
	model.WorldPivot = handle.CFrame -- grip centre, +Y up the staff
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

-- Before KitService (weapons on characters). An imported model of the same name is renamed aside
-- (runtime only, never deleted) when ReplaceImported is on; otherwise it wins.
function CrystalStaffBuilder.start()
	local weapons = folder(folder(ServerStorage, ModelSwapConfig.RootFolder), ModelSwapConfig.WeaponsFolder)
	local name = CrystalStaffConfig.ModelName
	local existing = weapons:FindFirstChild(name)
	if existing then
		if not CrystalStaffConfig.ReplaceImported then
			return
		end
		existing.Name = `{name}_Imported`
	end
	CrystalStaffBuilder.build(CrystalStaffConfig.Scale).Parent = weapons
end

return CrystalStaffBuilder
