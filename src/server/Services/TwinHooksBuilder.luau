--!strict
-- Builds the Twin Hooked Blades (Orel 17.11) at server start into ServerStorage.Models.Weapons
-- (BladeR / BladeL), the Stormrend way, so the normal weapon path (ModelSwapConfig.WeaponAttach.Assassin)
-- puts them in the hands. Geometry, materials and colours ported from the installer's part-builder:
-- authored once in RIGHT-blade space (studs at scale 1, +Y up the blade, +X the cutting-edge side,
-- the hook sweeping to -X) and mirrored with m = -1 for the left blade.
-- NOT ported: its Tool, scripts, remotes, BindableEvent hits, poses, dash, attacks / stats / keys and
-- every effect (trail, light, particles); effects come from VFX Studio later, on the "VFX_*" hooks.
-- Each blade: an invisible Handle (PrimaryPart, the pivot, at the grip centre), every part welded to it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local TwinHooksConfig = require(ReplicatedStorage.Shared.Config.TwinHooksConfig)

local TwinHooksBuilder = {}

local COL = TwinHooksConfig.Colors
local THICK = 0.05
local NEON, METAL, FABRIC = Enum.Material.Neon, Enum.Material.Metal, Enum.Material.Fabric
local rad = math.rad

type Point = { number }

-- m = 1: the design's right blade; m = -1: its mirror (the left blade).
function TwinHooksBuilder.build(name: string, m: number, scale: number): Model
	local model = Instance.new("Model")
	model.Name = name

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.2, 0.2, 0.2) * scale
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CanQuery = false
	handle.Massless = true
	handle.CastShadow = false
	handle.CFrame = CFrame.identity
	handle.Parent = model
	model.PrimaryPart = handle

	-- A part at design-space `cf` (position scaled here), welded to the Handle.
	local function add(
		partName: string,
		wedge: boolean,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		mat: Enum.Material
	): BasePart
		local p: BasePart = if wedge then Instance.new("WedgePart") else Instance.new("Part")
		p.Name = partName
		p.Size = size * scale
		p.CFrame = cf.Rotation + cf.Position * scale
		p.Color = color
		p.Material = mat
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CastShadow = mat ~= NEON
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = p
		weld.Parent = p
		return p
	end
	local function cylinder(partName: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material)
		local p = add(partName, false, size, cf, color, mat) :: Part
		p.Shape = Enum.PartType.Cylinder
	end
	local function ball(partName: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material)
		local p = add(partName, false, size, cf, color, mat) :: Part
		p.Shape = Enum.PartType.Ball
	end

	-- A box frame from a to b in the blade plane (x mirrored by m); returns it and its length.
	local function frame(a: Point, b: Point): (CFrame, number)
		local ax, bx = a[1] * m, b[1] * m
		local dx, dy = bx - ax, b[2] - a[2]
		local len = math.sqrt(dx * dx + dy * dy)
		return CFrame.new((ax + bx) / 2, (a[2] + b[2]) / 2, 0) * CFrame.Angles(0, 0, math.atan2(-dx, dy)), len
	end
	-- Unit normal of a -> b in the UNMIRRORED design space.
	local function normal(a: Point, b: Point): (number, number)
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local l = math.sqrt(dx * dx + dy * dy)
		return dy / l, -dx / l
	end
	local function off(p: Point, nx: number, ny: number, d: number): Point
		return { p[1] + nx * d, p[2] + ny * d }
	end
	local function bar(
		partName: string,
		a: Point,
		b: Point,
		w: number,
		thick: number,
		color: Color3,
		mat: Enum.Material,
		extra: number?
	): BasePart
		local cf, len = frame(a, b)
		return add(partName, false, Vector3.new(w, len + (extra or 0), thick), cf, color, mat)
	end
	local function wedge(partName: string, a: Point, b: Point, w: number, thick: number, tipSide: number)
		local cf, len = frame(a, b)
		local k = tipSide * m
		local rot = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, -k), Vector3.yAxis)
		add(partName, true, Vector3.new(thick, len, w), cf * rot, COL.Steel, METAL)
	end
	local function edge(partName: string, a: Point, b: Point, w: number, sideSign: number)
		local nx, ny = normal(a, b)
		local d = sideSign * w / 2
		bar(partName, off(a, nx, ny, d), off(b, nx, ny, d), 0.04, THICK + 0.014, COL.Cyan, NEON, 0.02)
	end

	-- Curved main blade: steel segments, a cyan edge on +X, a violet rune line on the first three.
	local SPINE: { { any } } = {
		{ { 0.00, 0.33 }, { 0.03, 0.70 }, 0.22 },
		{ { 0.03, 0.70 }, { 0.045, 1.05 }, 0.24 },
		{ { 0.045, 1.05 }, { 0.02, 1.36 }, 0.20 },
		{ { 0.02, 1.36 }, { -0.02, 1.60 }, 0.14 },
	}
	for i, s in SPINE do
		local a, b, w = s[1] :: Point, s[2] :: Point, s[3] :: number
		local blade = bar(`Blade{i}`, a, b, w, THICK, COL.Steel, METAL, 0.04)
		blade.Reflectance = TwinHooksConfig.SteelReflectance
		edge(`Edge{i}`, a, b, w, 1)
		if i <= 3 then
			bar(`Rune{i}`, a, b, 0.025, THICK + 0.01, COL.Violet, NEON)
		end
	end
	-- Tip (the point on the spine side, flowing into the hook)
	local ta, tb, tw = { -0.02, 1.58 }, { -0.05, 1.85 }, 0.14
	wedge("Tip", ta, tb, tw, THICK, -1)
	local tnx, tny = normal(ta, tb)
	bar("TipEdge", off(ta, tnx, tny, tw / 2), off(tb, tnx, tny, -tw / 2), 0.04, THICK + 0.014, COL.Cyan, NEON)
	-- Hook (back-swept, point facing down / in, inner edge energised)
	local h1a, h1b = { -0.03, 1.57 }, { -0.20, 1.625 }
	local h2a, h2b = { -0.20, 1.625 }, { -0.30, 1.47 }
	local h3a, h3b = { -0.30, 1.47 }, { -0.33, 1.34 }
	bar("Hook1", h1a, h1b, 0.10, THICK, COL.Steel, METAL, 0.05)
	bar("Hook2", h2a, h2b, 0.085, THICK, COL.Steel, METAL, 0.05)
	wedge("HookPoint", h3a, h3b, 0.085, THICK, -1)
	edge("HookEdge1", h1a, h1b, 0.10, -1)
	edge("HookEdge2", h2a, h2b, 0.085, -1)
	local hnx, hny = normal(h3a, h3b)
	bar("HookEdge3", off(h3a, hnx, hny, -0.0425), off(h3b, hnx, hny, -0.0425), 0.04, THICK + 0.014, COL.Cyan, NEON)

	-- Guard (asymmetric quillons, so the L/R mirror reads at a glance)
	add("Guard", false, Vector3.new(0.40, 0.06, 0.11), CFrame.new(0, 0.31, 0), COL.Steel, METAL)
	bar("QuillonOuter", { 0.17, 0.33 }, { 0.33, 0.43 }, 0.045, 0.08, COL.Steel, METAL)
	bar("QuillonInner", { -0.17, 0.30 }, { -0.27, 0.24 }, 0.04, 0.08, COL.Steel, METAL)
	add(
		"GuardGem",
		false,
		Vector3.new(0.07, 0.07, 0.13),
		CFrame.new(0, 0.31, 0) * CFrame.Angles(0, 0, rad(45)),
		COL.Cyan,
		NEON
	)

	-- Wrapped grip + pommel
	cylinder(
		"Grip",
		Vector3.new(0.65, 0.11, 0.11),
		CFrame.new(0, -0.035, 0) * CFrame.Angles(0, 0, rad(90)),
		COL.Grip,
		FABRIC
	)
	for i = 0, 6 do
		local tilt = (if i % 2 == 0 then 14 else -14) * m
		cylinder(
			`Wrap{i + 1}`,
			Vector3.new(0.028, 0.125, 0.125),
			CFrame.new(0, -0.30 + i * 0.087, 0) * CFrame.Angles(0, 0, rad(90 + tilt)),
			COL.Wrap,
			FABRIC
		)
	end
	cylinder(
		"Collar",
		Vector3.new(0.03, 0.135, 0.135),
		CFrame.new(0, -0.37, 0) * CFrame.Angles(0, 0, rad(90)),
		COL.Violet,
		NEON
	)
	ball("Pommel", Vector3.new(0.165, 0.165, 0.165), CFrame.new(0, -0.43, 0), COL.Steel, METAL)
	add(
		"PommelGem",
		false,
		Vector3.new(0.07, 0.07, 0.07),
		CFrame.new(0, -0.50, 0) * CFrame.Angles(0, 0, rad(45)),
		COL.Violet,
		NEON
	)

	-- VFX hook points (design-space positions, x mirrored by m)
	local function hook(hookName: string, x: number, y: number)
		local attachment = Instance.new("Attachment")
		attachment.Name = hookName
		attachment.Position = Vector3.new(x * m, y, 0) * scale
		attachment.Parent = handle
	end
	hook("VFX_EdgeTop", 0.049, 1.611) -- the cyan edge's end near the tip
	hook("VFX_EdgeBottom", 0.11, 0.321) -- the cyan edge's start at the guard
	hook("VFX_Guard", 0, 0.31)
	hook("VFX_Pommel", 0, -0.43)
	hook("VFX_TrailBase", 0, 0.42)
	hook("VFX_TrailTip", 0, 1.80)

	model.WorldPivot = handle.CFrame -- grip centre, +Y up the blade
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
function TwinHooksBuilder.start()
	local weapons = folder(folder(ServerStorage, ModelSwapConfig.RootFolder), ModelSwapConfig.WeaponsFolder)
	local sides: { { name: string, m: number } } = {
		{ name = TwinHooksConfig.RightName, m = 1 },
		{ name = TwinHooksConfig.LeftName, m = -1 },
	}
	for _, side in sides do
		local name, m = side.name, side.m
		local existing = weapons:FindFirstChild(name)
		if existing then
			if not TwinHooksConfig.ReplaceImported then
				continue
			end
			existing.Name = `{name}_Imported`
		end
		TwinHooksBuilder.build(name, m, TwinHooksConfig.Scale).Parent = weapons
	end
end

return TwinHooksBuilder
