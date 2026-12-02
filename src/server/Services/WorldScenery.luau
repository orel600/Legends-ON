--!strict
-- World scenery (WorldSceneryConfig, Noelle 5): ground apron past every walkable edge, a horizon of
-- hills and mountains, and meadow dressing (grass patches, flowers, tall grass, bushes, stones, groves).
-- Server only, built once after the other world builders (it keeps clear of everything they placed).
-- Looks only: every part is anchored, non-colliding, unqueryable and casts no shadow, except grove
-- tree trunks (TownProps.tree, the same trees as the town forest).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local WorldSceneryConfig = require(ReplicatedStorage.Shared.Config.WorldSceneryConfig)
local TownOutline = require(ReplicatedStorage.Shared.TownOutline)
local TownProps = require(script.Parent.TownProps)

type Sector = WorldSceneryConfig.Sector

local Cfg = WorldSceneryConfig
local part = TownProps.part
local LOOK: TownProps.PartOpts = { decor = true, collide = false }
local WEDGE: TownProps.PartOpts = { decor = true, collide = false, wedge = true }
local TOP = TownConfig.Ground.GrassTop

local WorldScenery = {}

local function count(n: number): number
	return math.max(0, math.floor(n * Cfg.Density + 0.5))
end

-- ── walkable boxes ────────────────────────────────────────────────────

local function boxDistance(box, x: number, z: number): number
	local dx = math.max(box.X.Min - x, 0, x - box.X.Max)
	local dz = math.max(box.Z.Min - z, 0, z - box.Z.Max)
	return math.sqrt(dx * dx + dz * dz)
end

-- Distance to the nearest walkable box (0 inside one) and that box's sector.
local function nearest(x: number, z: number): (number, Sector)
	local best, sector = math.huge, "Green" :: Sector
	for _, box in Cfg.Walkable do
		local d = boxDistance(box, x, z)
		if d < best then
			best, sector = d, box.Sector
		end
	end
	return best, sector
end

local function bounds(): (number, number, number, number)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, box in Cfg.Walkable do
		x0, x1 = math.min(x0, box.X.Min), math.max(x1, box.X.Max)
		z0, z1 = math.min(z0, box.Z.Min), math.max(z1, box.Z.Max)
	end
	return x0, x1, z0, z1
end

-- ── apron ─────────────────────────────────────────────────────────────

-- The ground outside the walkable boxes, cut into rectangles on the boxes' own edge lines, each row
-- merged where its cells share a sector.
local function buildApron(parent: Instance)
	local A = Cfg.Apron
	local x0, x1, z0, z1 = bounds()
	local xs, zs = { x0 - A.Reach, x1 + A.Reach }, { z0 - A.Reach, z1 + A.Reach }
	for _, box in Cfg.Walkable do
		table.insert(xs, box.X.Min)
		table.insert(xs, box.X.Max)
		table.insert(zs, box.Z.Min)
		table.insert(zs, box.Z.Max)
	end
	table.sort(xs)
	table.sort(zs)
	local function cellSector(cx: number, cz: number): Sector?
		local d, sector = nearest(cx, cz)
		return if d <= 0 then nil else sector
	end
	local n = 0
	for j = 1, #zs - 1 do
		local za, zb = zs[j], zs[j + 1]
		if zb - za < 0.5 then
			continue
		end
		local runStart: number? = nil
		local runSector: Sector? = nil
		local function flush(xEnd: number)
			if runStart and runSector then
				local g = A.Ground[runSector]
				n += 1
				part(
					parent,
					"Apron",
					Vector3.new(xEnd - runStart, A.Depth, zb - za),
					CFrame.new((runStart + xEnd) / 2, A.Top - A.Depth / 2, (za + zb) / 2),
					g.Color,
					g.Material,
					LOOK
				)
			end
			runStart, runSector = nil, nil
		end
		for i = 1, #xs - 1 do
			local xa, xb = xs[i], xs[i + 1]
			if xb - xa < 0.5 then
				continue
			end
			local s = cellSector((xa + xb) / 2, (za + zb) / 2)
			if s ~= runSector then
				flush(xa)
				if s then
					runStart, runSector = xa, s
				end
			end
		end
		flush(xs[#xs])
	end
	return n
end

-- ── hills and peaks ───────────────────────────────────────────────────

-- A ridge: two wedges back to back along local X (length L), height H, base depth D; cf = base centre.
local function ridge(
	parent: Instance,
	name: string,
	cf: CFrame,
	L: number,
	H: number,
	D: number,
	color: Color3,
	mat: Enum.Material
)
	part(parent, name, Vector3.new(L, H, D / 2), cf * CFrame.new(0, H / 2, -D / 4), color, mat, WEDGE)
	part(
		parent,
		name,
		Vector3.new(L, H, D / 2),
		cf * CFrame.new(0, H / 2, D / 4) * CFrame.Angles(0, math.pi, 0),
		color,
		mat,
		WEDGE
	)
end

-- Two crossed ridges sharing one apex: reads as a peak from every side. `cap` (0..1) is the top
-- share recoloured (snow, a glowing crater).
local function peak(
	parent: Instance,
	ground: Vector3,
	yaw: number,
	H: number,
	D1: number,
	L1: number,
	D2: number,
	L2: number,
	color: Color3,
	mat: Enum.Material,
	cap: number?,
	capColor: Color3?,
	capMat: Enum.Material?
)
	local m = Instance.new("Model")
	m.Name = "Peak"
	m.Parent = parent
	local base = CFrame.new(ground) * CFrame.Angles(0, yaw, 0)
	local cross = base * CFrame.Angles(0, math.pi / 2, 0)
	ridge(m, "Rock", base, L1, H, D1, color, mat)
	ridge(m, "Rock", cross, L2, H, D2, color, mat)
	if cap and capColor then
		-- the top of a ridge is the same ridge scaled down: same apex, same slope, a hair proud
		local k = cap
		local lift = Vector3.new(0, H * (1 - k) + 0.05, 0)
		local cm = capMat or Enum.Material.Snow
		-- a glowing crater is a short point at the apex, not the ridge's whole length (Studio 2.12: at
		-- night the dark peak vanishes and a long glow strip floated in the sky like a red bar)
		local glow = cm == Enum.Material.Neon
		local c1 = if glow then math.min(L1, D1 * k) * 0.8 else L1 + 0.4
		local c2 = if glow then math.min(L2, D2 * k) * 0.8 else L2 + 0.4
		ridge(m, "Cap", base + lift, c1, H * k, D1 * k * 1.04, capColor, cm)
		ridge(m, "Cap", cross + lift, c2, H * k, D2 * k * 1.04, capColor, cm)
	end
end

local function buildHorizon(parent: Instance, rng: Random): number
	local H = Cfg.Horizon
	if Cfg.Density <= 0 then
		return 0
	end
	local x0, x1, z0, z1 = bounds()
	local made = 0
	local ashCount = 0
	local function band(name: string, b)
		local reach = b.Distance.Max
		local step = b.Spacing / math.sqrt(Cfg.Density)
		local x = x0 - reach
		while x <= x1 + reach do
			local z = z0 - reach
			while z <= z1 + reach do
				local px = x + rng:NextNumber(-0.4, 0.4) * step
				local pz = z + rng:NextNumber(-0.4, 0.4) * step
				local d, sector = nearest(px, pz)
				if d >= b.Distance.Min and d <= b.Distance.Max and b.Sectors[sector] then
					local height = rng:NextNumber(b.Height.Min, b.Height.Max)
					-- never wider than the gap to the walkable edge: nothing spills onto roads or camps
					local width = math.min(rng:NextNumber(b.Width.Min, b.Width.Max), (d - H.EdgeMargin) * 2)
					if width < b.Width.Min * 0.5 then
						z += step
						continue
					end
					local yaw = rng:NextNumber(0, math.pi)
					local ground = Vector3.new(px, -2, pz)
					if name == "Hills" then
						-- a sunk ellipsoid: only its gentle top shows (a pointed ridge read as a tent)
						local depthBelow = height * 1.6
						local hill = part(
							parent,
							"Hill",
							Vector3.new(width, height + depthBelow, width * rng:NextNumber(0.55, 0.9)),
							CFrame.new(px, height - (height + depthBelow) / 2, pz) * CFrame.Angles(0, yaw, 0),
							b.Colors[rng:NextInteger(1, #b.Colors)],
							b.Material,
							LOOK
						)
						local mesh = Instance.new("SpecialMesh")
						mesh.MeshType = Enum.MeshType.Sphere
						mesh.Scale = Vector3.one -- the part has the real size (a tiny part + big scale gets culled early)
						mesh.Parent = hill
					else
						local rock = H.Rock[sector]
						local cap, capColor, capMat = nil, nil, nil
						if sector == "Ash" then
							ashCount += 1
							if ashCount % H.AshCap.Every == 0 then
								cap, capColor, capMat = H.AshCap.Share, H.AshCap.Color, Enum.Material.Neon
							end
						elseif height >= H.SnowCap.MinHeight then
							cap, capColor = H.SnowCap.Share, H.SnowCap.Color
						end
						peak(
							parent,
							ground,
							yaw,
							height,
							width,
							width * rng:NextNumber(0.25, 0.7),
							width * rng:NextNumber(0.7, 1),
							width * rng:NextNumber(0.2, 0.5),
							rock.Color:Lerp(Color3.new(), rng:NextNumber(0, 0.12)),
							rock.Material,
							cap,
							capColor,
							capMat
						)
					end
					made += 1
				end
				z += step
			end
			x += step
		end
	end
	band("Hills", H.Hills)
	band("Near", H.Near)
	band("Far", H.Far)
	band("Distant", H.Distant)
	return made
end

-- ── meadow dressing ───────────────────────────────────────────────────

-- Occupancy grid over the meadow: a cell is taken when any built part's footprint (plus Clear)
-- covers it. Big ground slabs and invisible walls don't count.
type Grid = { cell: number, x0: number, z0: number, nx: number, nz: number, taken: { [number]: boolean } }

local function newGridRect(x0: number, x1: number, z0: number, z1: number): Grid
	local cell = Cfg.Meadow.Cell
	return {
		cell = cell,
		x0 = x0,
		z0 = z0,
		nx = math.ceil((x1 - x0) / cell),
		nz = math.ceil((z1 - z0) / cell),
		taken = {},
	}
end

local function newGrid(only: Sector): Grid
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, box in Cfg.Walkable do
		if box.Sector == only then
			x0, x1 = math.min(x0, box.X.Min), math.max(x1, box.X.Max)
			z0, z1 = math.min(z0, box.Z.Min), math.max(z1, box.Z.Max)
		end
	end
	return newGridRect(x0, x1, z0, z1)
end

local function mark(g: Grid, ax: number, az: number, bx: number, bz: number)
	local i0 = math.max(0, math.floor((ax - g.x0) / g.cell))
	local i1 = math.min(g.nx - 1, math.floor((bx - g.x0) / g.cell))
	local j0 = math.max(0, math.floor((az - g.z0) / g.cell))
	local j1 = math.min(g.nz - 1, math.floor((bz - g.z0) / g.cell))
	for i = i0, i1 do
		for j = j0, j1 do
			g.taken[j * g.nx + i] = true
		end
	end
end

local function isFree(g: Grid, x: number, z: number, r: number): boolean
	local i0, i1 = math.floor((x - r - g.x0) / g.cell), math.floor((x + r - g.x0) / g.cell)
	local j0, j1 = math.floor((z - r - g.z0) / g.cell), math.floor((z + r - g.z0) / g.cell)
	if i0 < 0 or j0 < 0 or i1 >= g.nx or j1 >= g.nz then
		return false
	end
	for i = i0, i1 do
		for j = j0, j1 do
			if g.taken[j * g.nx + i] then
				return false
			end
		end
	end
	return true
end

-- exact: an upright part marks only the cells its turned box really covers (a long slanted wall's
-- square bounds would swallow the yards beside it); otherwise the square bounds are marked.
local function markParts(g: Grid, clear: number, skip: ((BasePart) -> boolean)?, exact: boolean?)
	for _, inst in workspace:GetDescendants() do
		if not inst:IsA("BasePart") or inst.Transparency >= 1 or (skip and skip(inst :: BasePart)) then
			continue
		end
		local s = inst.Size
		-- ground slabs only (Grass, zone ground, apron: 300+ studs wide); camp clearings (~60 wide)
		-- count (Studio 2.12: an ash dune sat on the Cinder Nest clearing)
		if s.X * s.Z > 20000 or s.X * s.Y > 20000 or s.Y * s.Z > 20000 then
			continue
		end
		local cf = inst.CFrame
		local p = cf.Position
		if p.Y - s.Magnitude / 2 > 30 then
			continue -- high up (arena rooms, sky things)
		end
		-- world-space footprint of the rotated box
		local r = cf.RightVector * s.X / 2
		local u = cf.UpVector * s.Y / 2
		local b = cf.LookVector * s.Z / 2
		local hx = math.abs(r.X) + math.abs(u.X) + math.abs(b.X)
		local hz = math.abs(r.Z) + math.abs(u.Z) + math.abs(b.Z)
		if hx ~= hx or hz ~= hz or p.X ~= p.X or p.Z ~= p.Z then
			continue -- a broken (NaN) frame would mark the whole meadow
		end
		if exact and math.abs(cf.UpVector.Y) > 0.98 then
			local right = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z).Unit
			local back = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z).Unit
			local ex, ez = s.X / 2 + clear + g.cell * 0.5, s.Z / 2 + clear + g.cell * 0.5
			local i0 = math.max(0, math.floor((p.X - hx - clear - g.x0) / g.cell))
			local i1 = math.min(g.nx - 1, math.floor((p.X + hx + clear - g.x0) / g.cell))
			local j0 = math.max(0, math.floor((p.Z - hz - clear - g.z0) / g.cell))
			local j1 = math.min(g.nz - 1, math.floor((p.Z + hz + clear - g.z0) / g.cell))
			for i = i0, i1 do
				for j = j0, j1 do
					local d = Vector3.new(g.x0 + (i + 0.5) * g.cell - p.X, 0, g.z0 + (j + 0.5) * g.cell - p.Z)
					if math.abs(d:Dot(right)) <= ex and math.abs(d:Dot(back)) <= ez then
						g.taken[j * g.nx + i] = true
					end
				end
			end
		else
			mark(g, p.X - hx - clear, p.Z - hz - clear, p.X + hx + clear, p.Z + hz + clear)
		end
	end
end

-- Every Vector3 in the shared configs near the ground (errand finds, quest spots, NPCs, camps...).
local function markConfigPoints(g: Grid, clear: number?)
	local r = clear or Cfg.Meadow.PointClear
	local seen: { [any]: boolean } = {}
	local function walk(t: any, depth: number)
		if depth > 6 or seen[t] then
			return
		end
		seen[t] = true
		for _, v in t do
			if typeof(v) == "Vector3" then
				if math.abs(v.Y) < 30 then
					mark(g, v.X - r, v.Z - r, v.X + r, v.Z + r)
				end
			elseif type(v) == "table" then
				walk(v, depth + 1)
			end
		end
	end
	local folder = ReplicatedStorage.Shared.Config
	for _, name in Cfg.Meadow.PointConfigs do
		local mod = folder:FindFirstChild(name)
		if mod and mod:IsA("ModuleScript") then
			local cfg = (require :: any)(mod)
			if type(cfg) == "table" then
				walk(cfg, 0)
			end
		end
	end
end

local function meadowSpot(g: Grid, rng: Random, r: number): Vector3?
	local M = Cfg.Meadow
	for _ = 1, 40 do
		local x = g.x0 + rng:NextNumber(0, g.nx * g.cell)
		local z = g.z0 + rng:NextNumber(0, g.nz * g.cell)
		local p = Vector3.new(x, TOP, z)
		local d = nearest(x, z)
		if d > 0 or TownOutline.contains(p) or TownOutline.distance(p) < M.TownClear then
			continue
		end
		if isFree(g, x, z, r) then
			return p
		end
	end
	return nil
end

local function buildMeadow(parent: Instance, rng: Random): number
	local M = Cfg.Meadow
	local g = newGrid("Green")
	markParts(g, Cfg.Meadow.Clear)
	markConfigPoints(g)
	local before = #parent:GetDescendants()

	-- grass colour patches (flat discs just above the grass, under roads and camp clearings)
	local placedPatches: { Vector3 } = {}
	for i = 1, count(M.Patches.Count) do
		local w = rng:NextNumber(M.Patches.Size.Min, M.Patches.Size.Max)
		local p = meadowSpot(g, rng, w * 0.3)
		local k = if p then rng:NextInteger(1, #M.Patches.Colors) else 0 -- same draws as before: layout below unchanged
		local ang = if p then rng:NextNumber(0, math.pi) else 0 -- drawn even for a skipped patch
		-- Noelle 6: overlapping discs looked blotchy from a high camera; a patch that would cover much of
		-- another is skipped
		if p then
			for _, q in placedPatches do
				if
					(Vector3.new(q.X, 0, q.Z) - Vector3.new(p.X, 0, p.Z)).Magnitude
					< (q.Y + w) * 0.5 * M.Patches.Overlap
				then
					p = nil
					break
				end
			end
		end
		if p then
			table.insert(placedPatches, Vector3.new(p.X, w, p.Z)) -- Y holds the width
			part(
				parent,
				"GrassPatch",
				Vector3.new(0.1, w, w), -- a Cylinder part is always round (diameter = min of Y, Z)
				CFrame.new(p + Vector3.new(0, 0.02 + (i % 7) * 0.004, 0))
					* CFrame.Angles(0, ang, 0)
					* CFrame.Angles(0, 0, math.rad(90)),
				M.Patches.Colors[k],
				M.Patches.Materials[k],
				{ decor = true, collide = false, shape = Enum.PartType.Cylinder }
			)
		end
	end

	-- small groves of the town forest's trees (taken cells, so nothing below lands in them)
	for _ = 1, count(M.Groves.Count) do
		local c = meadowSpot(g, rng, M.Groves.Spread)
		if c then
			for _ = 1, rng:NextInteger(M.Groves.Trees.Min, M.Groves.Trees.Max) do
				local p = c
					+ Vector3.new(rng:NextNumber(-1, 1) * M.Groves.Spread, 0, rng:NextNumber(-1, 1) * M.Groves.Spread)
				local inMeadow = nearest(p.X, p.Z) <= 0
				local clearOfTown = not TownOutline.contains(p) and TownOutline.distance(p) >= M.TownClear
				if inMeadow and clearOfTown and isFree(g, p.X, p.Z, 3) then
					TownProps.tree(parent, Vector3.new(p.X, 0, p.Z), rng)
					mark(g, p.X - 6, p.Z - 6, p.X + 6, p.Z + 6)
				end
			end
		end
	end

	-- bushes: two or three round clumps
	for _ = 1, count(M.Bushes.Count) do
		local p = meadowSpot(g, rng, 3)
		if p then
			local m = Instance.new("Model")
			m.Name = "Bush"
			m.Parent = parent
			local s = rng:NextNumber(0.8, 1.4)
			for k = 1, rng:NextInteger(2, 3) do
				local r = (3.4 - k * 0.5) * s
				local off = Vector3.new(rng:NextNumber(-1.2, 1.2) * s, r * 0.32, rng:NextNumber(-1.2, 1.2) * s)
				part(
					m,
					"Leaves",
					Vector3.new(r, r * 0.8, r),
					CFrame.new(p + off),
					M.Bushes.Colors[rng:NextInteger(1, #M.Bushes.Colors)],
					Enum.Material.Grass,
					{ decor = true, collide = false, shape = Enum.PartType.Ball }
				)
			end
			mark(g, p.X - 3, p.Z - 3, p.X + 3, p.Z + 3)
		end
	end

	-- stones: a sunk rock and a chip beside it
	for _ = 1, count(M.Stones.Count) do
		local p = meadowSpot(g, rng, 2)
		if p then
			local m = Instance.new("Model")
			m.Name = "Stone"
			m.Parent = parent
			local s = rng:NextNumber(1.2, 2.6)
			local color = M.Stones.Color:Lerp(Color3.new(), rng:NextNumber(0, 0.15))
			part(
				m,
				"Rock",
				Vector3.new(s * 1.4, s, s * 1.1),
				CFrame.new(p + Vector3.new(0, s * 0.25, 0))
					* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, math.pi), rng:NextNumber(-0.4, 0.4)),
				color,
				Enum.Material.Slate,
				LOOK
			)
			part(
				m,
				"Rock",
				Vector3.new(s * 0.6, s * 0.45, s * 0.5),
				CFrame.new(p + Vector3.new(s * 0.9, s * 0.12, rng:NextNumber(-0.5, 0.5) * s))
					* CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, math.pi), 0),
				color,
				Enum.Material.Slate,
				LOOK
			)
		end
	end

	-- tall grass tufts: three thin leaning blades
	for _ = 1, count(M.Grass.Count) do
		local p = meadowSpot(g, rng, 1)
		if p then
			local m = Instance.new("Model")
			m.Name = "Tuft"
			m.Parent = parent
			local green = M.Patches.Colors[rng:NextInteger(1, 3)]
			for k = 1, 3 do
				local h = rng:NextNumber(1.6, 2.6)
				local a = k * 2.1 + rng:NextNumber(-0.3, 0.3)
				part(
					m,
					"Blade",
					Vector3.new(0.25, h, 0.6),
					CFrame.new(p + Vector3.new(math.cos(a) * 0.35, h / 2 - 0.1, math.sin(a) * 0.35))
						* CFrame.Angles(0, -a, 0)
						* CFrame.Angles(0, 0, rng:NextNumber(0.15, 0.4)),
					green,
					Enum.Material.Grass,
					LOOK
				)
			end
		end
	end

	-- flower clusters: small heads on a stalk-less dot, one colour per cluster (two for some)
	for _ = 1, count(M.Flowers.Count) do
		local c = meadowSpot(g, rng, 3)
		if c then
			local m = Instance.new("Model")
			m.Name = "Flowers"
			m.Parent = parent
			local colors = M.Flowers.Colors
			local a, b = colors[rng:NextInteger(1, #colors)], colors[rng:NextInteger(1, #colors)]
			for k = 1, rng:NextInteger(M.Flowers.PerCluster.Min, M.Flowers.PerCluster.Max) do
				local s = rng:NextNumber(0.5, 0.8)
				part(
					m,
					"Bloom",
					Vector3.new(s, s * 0.7, s),
					CFrame.new(
						c
							+ Vector3.new(
								rng:NextNumber(-2.5, 2.5),
								0.45 + rng:NextNumber(0, 0.5),
								rng:NextNumber(-2.5, 2.5)
							)
					),
					if k % 3 == 0 then b else a,
					Enum.Material.SmoothPlastic,
					{ decor = true, collide = false, shape = Enum.PartType.Ball }
				)
			end
		end
	end
	return #parent:GetDescendants() - before
end

-- ── zone ground dressing (pass 2) ─────────────────────────────────────

local function sunkEllipsoid(
	parent: Instance,
	name: string,
	at: Vector3,
	w: number,
	d: number,
	h: number,
	yaw: number,
	color: Color3,
	mat: Enum.Material
)
	-- only the top h studs show; the rest is under the ground (a low, soft mound)
	local below = h * 3 -- a flat dome (a deep ellipsoid shows only its gentle top)
	local p = part(
		parent,
		name,
		Vector3.new(w, h + below, d),
		CFrame.new(at.X, TOP + h - (h + below) / 2, at.Z) * CFrame.Angles(0, yaw, 0),
		color,
		mat,
		LOOK
	)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
end

-- A free spot r studs round (then taken); `edge` keeps a big mound inside the zone box.
local function zoneSpot(g: Grid, rng: Random, r: number, edge: number?): Vector3?
	local e = math.max(r, edge or 0)
	for _ = 1, 40 do
		local x = g.x0 + rng:NextNumber(e, g.nx * g.cell - e)
		local z = g.z0 + rng:NextNumber(e, g.nz * g.cell - e)
		if isFree(g, x, z, r) then
			mark(g, x - r, z - r, x + r, z + r)
			return Vector3.new(x, TOP, z)
		end
	end
	return nil
end

local function buildZoneGround(parent: Instance, rng: Random): number
	local Z = Cfg.Zones
	local before = #parent:GetDescendants()
	-- Frostfang Peaks: soft snow drifts, frosted shrubs, fallen snowy logs
	local F = Z.Frost
	local g = newGrid("Snow")
	markParts(g, Cfg.Zones.Clear)
	markConfigPoints(g)
	for _ = 1, count(F.Drifts.Count) do
		local w = rng:NextNumber(F.Drifts.Width.Min, F.Drifts.Width.Max)
		local p = zoneSpot(g, rng, w * 0.4, w * 0.5) -- (Studio 2.12: 0.22 let a drift touch the Frozen Titan)
		if p then
			local h = rng:NextNumber(F.Drifts.Height.Min, F.Drifts.Height.Max)
			sunkEllipsoid(
				parent,
				"Drift",
				p,
				w,
				w * rng:NextNumber(0.4, 0.7),
				h,
				rng:NextNumber(0, math.pi),
				F.Drifts.Color,
				Enum.Material.Snow
			)
			mark(g, p.X - w / 2, p.Z - w / 2, p.X + w / 2, p.Z + w / 2) -- nothing smaller gets buried in it
		end
	end
	for _ = 1, count(F.Shrubs.Count) do
		local p = zoneSpot(g, rng, 2.5)
		if p then
			local m = Instance.new("Model")
			m.Name = "FrostShrub"
			m.Parent = parent
			local s = rng:NextNumber(0.8, 1.3)
			for k = 1, 2 do
				local r = (2.8 - k * 0.6) * s
				local at = p + Vector3.new(rng:NextNumber(-0.8, 0.8) * s, r * 0.35, rng:NextNumber(-0.8, 0.8) * s)
				part(m, "Leaves", Vector3.new(r, r * 0.8, r), CFrame.new(at), F.Shrubs.Color, Enum.Material.Grass, {
					decor = true,
					collide = false,
					shape = Enum.PartType.Ball,
				})
				part(
					m,
					"Frost",
					Vector3.new(r * 0.7, r * 0.3, r * 0.7),
					CFrame.new(at + Vector3.new(0, r * 0.32, 0)),
					F.Drifts.Color,
					Enum.Material.Snow,
					{
						decor = true,
						collide = false,
						shape = Enum.PartType.Ball,
					}
				)
			end
		end
	end
	for _ = 1, count(F.Logs.Count) do
		local p = zoneSpot(g, rng, 3.5)
		if p then
			local m = Instance.new("Model")
			m.Name = "SnowLog"
			m.Parent = parent
			local len = rng:NextNumber(6, 10)
			local r = rng:NextNumber(1.1, 1.6)
			local cf = CFrame.new(p + Vector3.new(0, r * 0.4, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
			part(m, "Log", Vector3.new(len, r, r), cf, F.Logs.Color, Enum.Material.Wood, {
				decor = true,
				collide = false,
				shape = Enum.PartType.Cylinder,
			})
			part(
				m,
				"Snow",
				Vector3.new(len * 0.85, 0.35, r * 0.7),
				cf * CFrame.new(0, r * 0.48, 0),
				F.Drifts.Color,
				Enum.Material.Snow,
				LOOK
			)
		end
	end

	-- Ember Wastes: ash dunes, glowing ground cracks, charred rocks
	local E = Z.Ember
	g = newGrid("Ash")
	markParts(g, Cfg.Zones.Clear)
	markConfigPoints(g)
	for _ = 1, count(E.Dunes.Count) do
		local w = rng:NextNumber(E.Dunes.Width.Min, E.Dunes.Width.Max)
		local p = zoneSpot(g, rng, w * 0.4, w * 0.5) -- (Studio 2.12: 0.22 let a drift touch the Frozen Titan)
		if p then
			local h = rng:NextNumber(E.Dunes.Height.Min, E.Dunes.Height.Max)
			local c = E.Dunes.Colors[rng:NextInteger(1, #E.Dunes.Colors)]
			sunkEllipsoid(
				parent,
				"AshDune",
				p,
				w,
				w * rng:NextNumber(0.4, 0.7),
				h,
				rng:NextNumber(0, math.pi),
				c,
				Enum.Material.Sand
			)
			mark(g, p.X - w / 2, p.Z - w / 2, p.X + w / 2, p.Z + w / 2) -- nothing smaller gets buried in it
		end
	end
	for _ = 1, count(E.Cracks.Count) do
		local p = zoneSpot(g, rng, 7) -- the zigzag runs up to ~13 studs
		if p then
			local m = Instance.new("Model")
			m.Name = "GlowCrack"
			m.Parent = parent
			-- a zigzag of two or three thin glowing slivers lying in the ground
			local at = p
			local yaw = rng:NextNumber(0, math.pi * 2)
			for _ = 1, rng:NextInteger(2, 3) do
				local len = rng:NextNumber(2.5, 4.5)
				local dir = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
				local mid = at + dir * len / 2
				part(
					m,
					"Crack",
					Vector3.new(len, 0.12, rng:NextNumber(0.25, 0.4)),
					CFrame.lookAt(mid + Vector3.new(0, 0.03, 0), mid + Vector3.new(0, 0.03, 0) + dir)
						* CFrame.Angles(0, math.pi / 2, 0),
					E.Cracks.Color,
					Enum.Material.Neon,
					LOOK
				)
				at += dir * len
				yaw += rng:NextNumber(-0.9, 0.9)
			end
		end
	end
	for _ = 1, count(E.Rocks.Count) do
		local p = zoneSpot(g, rng, 2.5)
		if p then
			local m = Instance.new("Model")
			m.Name = "CharredRock"
			m.Parent = parent
			local s = rng:NextNumber(1.4, 3)
			for k = 1, 2 do
				local f = if k == 1 then 1 else 0.5
				part(
					m,
					"Rock",
					Vector3.new(s * 1.3 * f, s * f, s * f),
					CFrame.new(p + Vector3.new((k - 1) * s * 0.9, s * f * 0.3, 0))
						* CFrame.Angles(
							rng:NextNumber(-0.4, 0.4),
							rng:NextNumber(0, math.pi),
							rng:NextNumber(-0.4, 0.4)
						),
					E.Rocks.Color,
					Enum.Material.Basalt,
					LOOK
				)
			end
		end
	end
	return #parent:GetDescendants() - before
end

-- ── town yards (pass 3) ───────────────────────────────────────────────

local function townSpot(g: Grid, rng: Random, r: number): Vector3?
	local T = Cfg.Town
	for _ = 1, 50 do
		local x = g.x0 + rng:NextNumber(0, g.nx * g.cell)
		local z = g.z0 + rng:NextNumber(0, g.nz * g.cell)
		local p = Vector3.new(x, TOP, z)
		if TownOutline.contains(p, T.WallClear + r) and isFree(g, x, z, r) then
			mark(g, x - r, z - r, x + r, z + r)
			return p
		end
	end
	return nil
end

-- A vegetable plot: a dark soil bed with rows of round sprouts and a low rail on two sides.
local function garden(parent: Instance, at: Vector3, yaw: number, rng: Random)
	local T = Cfg.Town.Gardens
	local m = Instance.new("Model")
	m.Name = "Garden"
	m.Parent = parent
	local w, d = rng:NextNumber(T.Width.Min, T.Width.Max), rng:NextNumber(T.Depth.Min, T.Depth.Max)
	local cf = CFrame.new(at) * CFrame.Angles(0, yaw, 0)
	part(m, "Soil", Vector3.new(w, 0.3, d), cf * CFrame.new(0, 0.1, 0), T.Soil, Enum.Material.Ground, LOOK)
	local rows = math.max(2, math.floor(d / 2.2))
	local crop = T.Crops[rng:NextInteger(1, #T.Crops)]
	for r = 1, rows do
		local z = -d / 2 + (r - 0.5) * d / rows
		local n = math.max(2, math.floor(w / 1.8))
		for k = 1, n do
			local x = -w / 2 + (k - 0.5) * w / n
			local s = rng:NextNumber(1, 1.4)
			part(m, "Crop", Vector3.new(s, s * 0.8, s), cf * CFrame.new(x, 0.5, z), crop, Enum.Material.Grass, {
				decor = true,
				collide = false,
				shape = Enum.PartType.Ball,
			})
		end
	end
	-- a low rail along the back and one side
	part(
		m,
		"Rail",
		Vector3.new(w + 0.6, 0.3, 0.3),
		cf * CFrame.new(0, 1.2, d / 2 + 0.3),
		T.Rail,
		Enum.Material.Wood,
		LOOK
	)
	part(
		m,
		"Rail",
		Vector3.new(0.3, 0.3, d + 0.6),
		cf * CFrame.new(w / 2 + 0.3, 1.2, 0),
		T.Rail,
		Enum.Material.Wood,
		LOOK
	)
	for _, c in { Vector3.new(-w / 2, 0, d / 2), Vector3.new(w / 2, 0, d / 2), Vector3.new(w / 2, 0, -d / 2) } do
		part(
			m,
			"Post",
			Vector3.new(0.4, 1.6, 0.4),
			cf * CFrame.new(c.X + (if c.X > 0 then 0.3 else -0), 0.8, c.Z + (if c.Z > 0 then 0.3 else 0)),
			T.Rail,
			Enum.Material.Wood,
			LOOK
		)
	end
end

-- A woodpile: logs stacked in a little pyramid, ends out, and a chopping block with an axe-head.
local function woodpile(parent: Instance, at: Vector3, yaw: number, rng: Random)
	local T = Cfg.Town.Woodpiles
	local m = Instance.new("Model")
	m.Name = "Woodpile"
	m.Parent = parent
	local cf = CFrame.new(at) * CFrame.Angles(0, yaw, 0)
	local r, len = 0.9, rng:NextNumber(3.5, 5)
	local rows = { 3, 2, 1 }
	for i, n in rows do
		for k = 1, n do
			local x = (k - (n + 1) / 2) * r * 1.05
			part(
				m,
				"Log",
				Vector3.new(len, r, r),
				cf * CFrame.new(x, r * 0.5 + (i - 1) * r * 0.88, 0) * CFrame.Angles(0, math.pi / 2, 0),
				T.Log,
				Enum.Material.Wood,
				{ decor = true, collide = false, shape = Enum.PartType.Cylinder }
			)
		end
	end
	local block = cf * CFrame.new(3.2, 0.6, rng:NextNumber(-1, 1))
	part(m, "Block", Vector3.new(1.2, 1.6, 1.6), block * CFrame.Angles(0, 0, math.pi / 2), T.Log, Enum.Material.Wood, {
		decor = true,
		collide = false,
		shape = Enum.PartType.Cylinder,
	})
	part(
		m,
		"Axe",
		Vector3.new(0.15, 1.6, 0.15),
		block * CFrame.new(0, 1.2, 0) * CFrame.Angles(0, 0, 0.35),
		T.Log:Lerp(Color3.new(), 0.3),
		Enum.Material.Wood,
		LOOK
	)
end

-- A lean-to shed against the inner wall: two posts, a sloping plank roof, crates and a barrel under it.
local function shed(parent: Instance, cf: CFrame, rng: Random)
	local T = Cfg.Town.Sheds
	local m = Instance.new("Model")
	m.Name = "WallShed"
	m.Parent = parent
	local w = rng:NextNumber(T.Width.Min, T.Width.Max)
	local depth, h, rise = 5, 8.5, 2.6 -- the roof runs from h at the wall down by `rise` at the front
	local front = h - rise - 0.3
	-- cf: on the ground at the wall's inner face, looking away from the wall (into town)
	for _, sx in { -w / 2 + 0.3, w / 2 - 0.3 } do
		part(
			m,
			"Post",
			Vector3.new(0.5, front, 0.5),
			cf * CFrame.new(sx, front / 2, -depth + 0.3),
			T.Wood,
			Enum.Material.Wood,
			LOOK
		)
		-- a beam from the post back to the wall under the roof
		part(
			m,
			"Beam",
			Vector3.new(0.4, 0.4, depth),
			cf * CFrame.new(sx, front - 0.1 + rise / 2, -depth / 2) * CFrame.Angles(-math.atan2(rise, depth), 0, 0),
			T.Wood,
			Enum.Material.Wood,
			LOOK
		)
	end
	local slope = math.atan2(rise, depth)
	part(
		m,
		"Roof",
		Vector3.new(w + 0.8, 0.35, depth / math.cos(slope) + 0.8),
		cf * CFrame.new(0, h - rise / 2 + 0.1, -depth / 2) * CFrame.Angles(-slope, 0, 0), -- high at the wall
		T.Roof[rng:NextInteger(1, #T.Roof)],
		Enum.Material.WoodPlanks,
		LOOK
	)
	part(
		m,
		"Fascia",
		Vector3.new(w + 0.8, 0.5, 0.25),
		cf * CFrame.new(0, front + 0.05, -depth - 0.35),
		T.Wood,
		Enum.Material.Wood,
		LOOK
	)
	-- goods under it
	local inner = cf * CFrame.new(0, 0, -depth * 0.45)
	TownProps.crate(m, inner * CFrame.new(-w * 0.25, 0, 0) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0), 1.8)
	TownProps.crate(
		m,
		inner * CFrame.new(-w * 0.25 + 0.2, 1.8, 0.1) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0),
		1.3
	)
	TownProps.barrel(m, (inner * CFrame.new(w * 0.22, 0, 0)).Position)
	-- TownProps goods are solid props: here they are looks only (no bumping, no shadows on phones)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
end

local function buildTown(parent: Instance, rng: Random): number
	local T = Cfg.Town
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in TownOutline.Points do
		x0, x1 = math.min(x0, p.X), math.max(x1, p.X)
		z0, z1 = math.min(z0, p.Z), math.max(z1, p.Z)
	end
	local g = newGridRect(x0, x1, z0, z1)
	markParts(g, T.Clear, nil, true)
	markConfigPoints(g, T.PointClear)
	local before = #parent:GetDescendants()

	-- lean-to sheds along the inner face of the wall (stairs, towers and the gate stay clear): their
	-- own grid where the wall itself doesn't count
	local wallGrid = newGridRect(x0, x1, z0, z1)
	-- the long straight wall pieces (their slanted boxes would cover the whole strip) and their
	-- face detail; stairs, towers and the gate arch still count
	markParts(wallGrid, 2, function(p: BasePart): boolean
		local parent = p.Parent
		if parent == nil then
			return false
		end
		return parent.Name == "WallDetail" or (parent.Name == "Walls" and p.Name ~= "Stair" and p.Name ~= "GateArch")
	end, true)
	markConfigPoints(wallGrid, T.PointClear)
	local half = TownConfig.Wall.Thickness / 2
	local made = 0
	for _, e in TownOutline.Edges do
		if e.gate or e.length < 30 or made >= count(T.Sheds.Count) then
			continue
		end
		for _ = 1, 4 do -- a few tries along each edge
			local s = rng:NextNumber(12, e.length - 12)
			local foot = e.a + e.along * s - e.normal * (half + 0.2)
			local w = T.Sheds.Width.Max
			local ground = Vector3.new(foot.X, TOP, foot.Z)
			-- looking into town: forward = -normal, so the shed's back (+Z local) is at the wall
			local cf = CFrame.lookAt(ground, ground - e.normal)
			local free = true
			for _, x in { -w / 2, 0, w / 2 } do
				for _, d in { 0.8, 2.6, 4.6 } do -- the roof is 4.5 deep
					local q = (cf * CFrame.new(x, 0, -d)).Position
					free = free and isFree(wallGrid, q.X, q.Z, 1)
				end
			end
			if free then
				shed(parent, cf, rng)
				for _, x in { -w / 2, 0, w / 2 } do
					local q = (cf * CFrame.new(x, 0, -2.5)).Position
					mark(g, q.X - 3, q.Z - 3, q.X + 3, q.Z + 3)
				end
				made += 1
				break
			end
			if made >= count(T.Sheds.Count) then
				break
			end
		end
	end

	for _ = 1, count(T.Gardens.Count) do
		local p = townSpot(g, rng, 5)
		if p then
			garden(parent, p, rng:NextInteger(0, 3) * math.pi / 2 + rng:NextNumber(-0.15, 0.15), rng)
		end
	end
	for _ = 1, count(T.Woodpiles.Count) do
		local p = townSpot(g, rng, 3.5)
		if p then
			woodpile(parent, p, rng:NextNumber(0, math.pi * 2), rng)
		end
	end
	for _ = 1, count(T.Hedges.Count) do
		local len = rng:NextNumber(T.Hedges.Length.Min, T.Hedges.Length.Max)
		local p = townSpot(g, rng, len / 2)
		if p then
			-- a row of overlapping round clumps (a box read as a green brick)
			local m = Instance.new("Model")
			m.Name = "Hedge"
			m.Parent = parent
			local cf = CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
			local n = math.max(3, math.floor(len / 1.8))
			for k = 1, n do
				local r = rng:NextNumber(2.2, 2.8)
				part(
					m,
					"Leaves",
					Vector3.new(r, r * 0.85, r),
					cf * CFrame.new(-len / 2 + (k - 0.5) * len / n, r * 0.36, rng:NextNumber(-0.2, 0.2)),
					T.Hedges.Color:Lerp(Color3.new(), rng:NextNumber(0, 0.1)),
					Enum.Material.Grass,
					{ decor = true, collide = false, shape = Enum.PartType.Ball }
				)
			end
		end
	end
	for _ = 1, count(T.Patches.Count) do
		local w = rng:NextNumber(T.Patches.Size.Min, T.Patches.Size.Max)
		local p = townSpot(g, rng, w * 0.5)
		if p then
			part(
				parent,
				"TrodGround",
				Vector3.new(0.1, w, w),
				CFrame.new(p + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				T.Patches.Colors[rng:NextInteger(1, #T.Patches.Colors)],
				Enum.Material.Ground,
				{ decor = true, collide = false, shape = Enum.PartType.Cylinder }
			)
		end
	end
	return #parent:GetDescendants() - before
end

function WorldScenery.start()
	local folder = Instance.new("Folder")
	folder.Name = Cfg.FolderName
	folder:SetAttribute("PerfSweep", true)
	folder.Parent = workspace
	local rng = Random.new(Cfg.Seed)
	local apron = Instance.new("Folder")
	apron.Name = "Apron"
	apron.Parent = folder
	local horizon = Instance.new("Folder")
	horizon.Name = "Horizon"
	horizon.Parent = folder
	local meadow = Instance.new("Folder")
	meadow.Name = "Meadow"
	meadow.Parent = folder
	-- meadow first: the occupancy grid must not see our own horizon/apron parts (they are outside it
	-- anyway, but this keeps the scan small)
	local dressed = buildMeadow(meadow, rng)
	local slabs = buildApron(apron)
	local peaks = buildHorizon(horizon, rng)
	local zones = Instance.new("Folder")
	zones.Name = "ZoneGround"
	zones.Parent = folder
	-- own random: the meadow and horizon layout above stays exactly as Studio-tested
	local zoneParts = buildZoneGround(zones, Random.new(Cfg.Seed + 1))
	local yards = Instance.new("Folder")
	yards.Name = "TownYards"
	yards.Parent = folder
	local townParts = buildTown(yards, Random.new(Cfg.Seed + 2))
	print(
		`World scenery built ({slabs} apron slabs, {peaks} hills/peaks, {dressed} meadow, {zoneParts} zone ground, {townParts} town yard instances)`
	)
end

return WorldScenery
