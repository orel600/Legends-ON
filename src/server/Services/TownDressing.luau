--!strict
-- Town dressing: detail on top of the town TownService builds (numbers in TownDressingConfig).
--   walls   - stone material + shades, sloped stone foot, single stones on a course grid, corbelled
--             parapet ledge, merlon caps + arrow slits, putlog holes, drain streaks, moss, ivy
--   towers  - sloped foot, corner quoins, corbel ring, pointed slate roofs (flag moved onto the peak)
--   gate    - hanging banners, torches, a stone relieving arch with a crest over the gate
--   shops   - hanging icon signs, striped awnings, flower boxes, goods by the door
--   streets - carts, wood piles, sacks, barrels, a well, a weapon rack
--   fx      - dust in the sun (day), fireflies (night), forge sparks; the client switches them
-- Runs once, after TownService built the town. Cosmetic only: no gameplay, no remotes.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local TownDressingConfig = require(ReplicatedStorage.Shared.Config.TownDressingConfig)
local TownOutline = require(ReplicatedStorage.Shared.TownOutline)
local TownProps = require(script.Parent.TownProps)

local Cfg = TownDressingConfig
local WallCfg = Cfg.Wall
local Pal = TownConfig.Palette
local Wall = TownConfig.Wall
local TowerCfg = TownConfig.Tower
local part = TownProps.part
local cylinder = TownProps.cylinder

local DECOR: TownProps.PartOpts = { decor = true }
local DECOR_NOCOLLIDE: PartOpts = { decor = true, collide = false }
type PartOpts = TownProps.PartOpts

local UP = Vector3.yAxis
local H, T = Wall.Height, Wall.Thickness
local GATE_TOWER_X = TownConfig.Gate.Width / 2 + TowerCfg.Size / 2
local GATE_Z = TownOutline.GateZ
local GATE_FACE_Z = GATE_Z - TowerCfg.Size / 2
local ROUND_R = TownConfig.Outline.TowerRadius

local TownDressing = {}

local rng = Random.new(Cfg.Seed)

local function pick<V>(list: { V }): V
	return list[rng:NextInteger(1, #list)]
end

local function count(n: number): number
	return math.max(0, math.floor(n * Cfg.Density + 0.5))
end

local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- A frame on a wall face: X along the wall, Y up, Z out of the face.
local function faceFrame(pos: Vector3, along: Vector3, normal: Vector3): CFrame
	return CFrame.fromMatrix(pos, along, UP, normal)
end

-- A flat round clump facing along `normal` (a Cylinder's axis is its X).
local function disk(parent: Instance, name: string, pos: Vector3, normal: Vector3, diameter: number, color: Color3)
	part(
		parent,
		name,
		Vector3.new(0.22, diameter, diameter),
		CFrame.fromMatrix(pos, normal, UP),
		color,
		Enum.Material.LeafyGrass,
		{ decor = true, shape = Enum.PartType.Cylinder }
	)
end

-- A flat triangle a-b-c made of two wedges (the classic two-wedge triangle).
local function triangle(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	thickness: number,
	color: Color3,
	material: Enum.Material?,
	opts: PartOpts?
)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local o: PartOpts = table.clone(opts or {})
	o.wedge = true
	part(
		parent,
		name,
		Vector3.new(thickness, height, math.abs(ab:Dot(back))),
		CFrame.fromMatrix((a + b) / 2, right, up, back),
		color,
		material,
		o
	)
	part(
		parent,
		name,
		Vector3.new(thickness, height, math.abs(ac:Dot(back))),
		CFrame.fromMatrix((a + c) / 2, -right, up, -back),
		color,
		material,
		o
	)
end

local function fire(at: BasePart, size: number)
	local f = Instance.new("Fire")
	f.Size = size
	f.Heat = 5
	f.Color = Color3.fromRGB(255, 150, 60)
	f.SecondaryColor = Color3.fromRGB(255, 70, 20)
	f.Parent = at
end

-- The gate's existing torch glows (TownService, each already has its lamp light) become real torches:
-- a small flame with Fire on an iron stem and bracket. No new lights.
local function dressGateTorches(town: Instance, parent: Instance)
	local gate = town:FindFirstChild("Gate")
	if not gate then
		return
	end
	for _, glow in gate:GetChildren() do
		if glow:IsA("BasePart") and glow.Name == "Torch" then
			local pos = glow.CFrame.Position
			local out = if pos.Z < GATE_Z then -Vector3.zAxis else Vector3.zAxis
			glow.Size = Vector3.new(0.6, 0.5, 0.6)
			glow.Color = Color3.fromRGB(255, 150, 60)
			fire(glow, 2.2)
			local light = glow:FindFirstChildOfClass("PointLight")
			if light then
				CollectionService:AddTag(light, "TownTorch")
			end
			local stem = pos - UP * 0.9
			part(
				parent,
				"TorchStem",
				Vector3.new(0.35, 1.3, 0.35),
				CFrame.new(stem),
				Pal.WoodDark,
				Enum.Material.Wood,
				DECOR
			)
			part(
				parent,
				"TorchBracket",
				Vector3.new(0.3, 0.3, 0.7),
				CFrame.new(stem - out * 0.35 - UP * 0.4),
				Pal.Iron,
				Enum.Material.Metal,
				DECOR
			)
		end
	end
end

-- A lantern on the bell post outside the gate, so the road end is lit at night.
local function bellLantern(parent: Instance)
	local base = TownConfig.BellPost
	part(
		parent,
		"LanternArm",
		Vector3.new(2.2, 0.35, 0.35),
		CFrame.new(base + Vector3.new(1, 7.4, 0)),
		Pal.WoodDark,
		Enum.Material.Wood,
		DECOR
	)
	local lantern = part(
		parent,
		"Lantern",
		Vector3.new(0.8, 1, 0.8),
		CFrame.new(base + Vector3.new(1.8, 6.5, 0)),
		Pal.WindowNight,
		Enum.Material.Neon,
		DECOR
	)
	part(
		parent,
		"LanternCap",
		Vector3.new(1, 0.25, 1),
		lantern.CFrame * CFrame.new(0, 0.62, 0),
		Pal.Iron,
		Enum.Material.Metal,
		DECOR
	)
	TownProps.addLight(lantern, 20, 1.5, TownConfig.Lamp.Color, true)
end

---------------------------------------------------------------------------------------------------
-- Walls

type Run = { from: Vector3, along: Vector3, length: number, normal: Vector3 }

local GATE_TOWERS = {
	Vector3.new(-GATE_TOWER_X, 0, GATE_Z),
	Vector3.new(GATE_TOWER_X, 0, GATE_Z),
}

-- True when a point of a wall face (or a piece `half` wide around it) runs into a tower.
local function inTower(p: Vector3, half: number): boolean
	local reach = TowerCfg.Size / 2 + half + 0.4
	for _, t in GATE_TOWERS do
		if math.abs(p.X - t.X) < reach and math.abs(p.Z - t.Z) < reach then
			return true
		end
	end
	local flat = Vector3.new(p.X, 0, p.Z)
	for _, t in TownOutline.Towers do
		if (flat - t).Magnitude < ROUND_R + half + 0.4 then
			return true
		end
	end
	return false
end

-- One run per wall edge of the outline (the gate opening has no wall).
local function wallRuns(): { Run }
	local runs: { Run } = {}
	for _, e in TownOutline.Edges do
		if not e.gate then
			table.insert(runs, { from = e.a, along = e.along, length = e.length, normal = e.normal })
		end
	end
	return runs
end

-- Point on a face of a run: s along the wall, y up, out = distance out of the face (side +1 outer, -1 inner).
local function facePoint(run: Run, s: number, y: number, side: number, out: number): Vector3
	return run.from + run.along * s + run.normal * side * (T / 2 + out) + UP * y
end

local function restyleWallBody(walls: Instance)
	for _, child in walls:GetChildren() do
		if child:IsA("BasePart") and (child.Name == "Wall" or child.Name == "Joint" or child.Name == "GateLintel") then
			child.Material = WallCfg.Material
			child.Color = WallCfg.Color
		elseif child:IsA("Model") and (child.Name == "Tower" or child.Name == "RoundTower") then
			local body = child:FindFirstChild("Body")
			if body and body:IsA("BasePart") then
				body.Material = WallCfg.TowerMaterial
				body.Color = WallCfg.TowerColor
			end
		end
	end
end

local function plinth(parent: Instance, run: Run, s0: number, s1: number)
	local p = WallCfg.Plinth
	local len = s1 - s0
	if len < 1 then
		return
	end
	local mid = facePoint(run, (s0 + s1) / 2, p.Height / 2, 1, p.Depth / 2)
	part(
		parent,
		"Plinth",
		Vector3.new(len, p.Height, p.Depth),
		CFrame.lookAt(mid, mid + run.normal),
		p.Color,
		p.Material,
		{ wedge = true }
	)
	-- inner foot: a low straight course
	local inner = facePoint(run, (s0 + s1) / 2, 0.9, -1, 0.35)
	part(
		parent,
		"Footing",
		Vector3.new(len, 1.8, 0.7),
		faceFrame(inner, run.along, -run.normal),
		p.Color,
		p.Material,
		DECOR
	)
end

-- Splits a run into the stretches between towers.
local function freeStretches(run: Run): { { number } }
	local out: { { number } } = {}
	local start: number? = nil
	local s = 0
	while s <= run.length do
		local free = not inTower(run.from + run.along * s, 0)
		if free and not start then
			start = s
		elseif not free and start then
			table.insert(out, { start, s - 0.5 })
			start = nil
		end
		s += 0.5
	end
	if start then
		table.insert(out, { start, run.length })
	end
	return out
end

local function wallStones(parent: Instance, run: Run, side: number, perArea: number)
	local st = WallCfg.Stones
	local rows = math.floor((H - 3.5) / st.CourseHeight)
	local n = count(run.length * H * perArea)
	local used: { [string]: boolean } = {}
	for _ = 1, n do
		local w = rng:NextNumber(st.Width.Min, st.Width.Max)
		local s = rng:NextNumber(w / 2, run.length - w / 2)
		local row = rng:NextInteger(1, rows)
		local key = `{row}:{math.floor(s / 4)}`
		if not used[key] and not inTower(run.from + run.along * s, w / 2) then
			used[key] = true
			local y = 0.6 + (row + 0.5) * st.CourseHeight
			local h = st.CourseHeight - 0.18
			local pos = facePoint(run, s, y, side, st.Protrude / 2 - 0.1)
			part(
				parent,
				"Stone",
				Vector3.new(w, h, st.Protrude + 0.2),
				faceFrame(pos, run.along, run.normal * side),
				pick(WallCfg.StoneShades),
				st.Material,
				DECOR
			)
		end
	end
end

local function parapet(parent: Instance, run: Run, s0: number, s1: number)
	local led = WallCfg.Ledge
	local len = s1 - s0
	local mid = facePoint(run, (s0 + s1) / 2, H - led.Drop, 1, led.Protrude / 2 - 0.05)
	part(
		parent,
		"Ledge",
		Vector3.new(len, led.Height, led.Protrude + 0.1),
		faceFrame(mid, run.along, run.normal),
		Pal.StoneDark,
		Enum.Material.Slate,
		DECOR
	)
	local cb = WallCfg.Corbels
	local s = s0 + cb.Step / 2
	while s < s1 do
		local pos = facePoint(run, s, H - cb.Drop, 1, cb.Size.Z / 2 - cb.Embed)
		part(
			parent,
			"Corbel",
			cb.Size,
			faceFrame(pos, run.along, run.normal),
			Pal.StoneDark,
			Enum.Material.Slate,
			DECOR
		)
		s += cb.Step
	end
end

local function weathering(parent: Instance, run: Run, s0: number, s1: number)
	local len = s1 - s0
	-- drain spouts with a dark streak running down from them
	local sk = WallCfg.Streaks
	for _ = 1, count(len * sk.PerLength) do
		local s = rng:NextNumber(s0 + 1, s1 - 1)
		local w = rng:NextNumber(sk.Width.Min, sk.Width.Max)
		local l = rng:NextNumber(sk.Length.Min, sk.Length.Max)
		local top = H - WallCfg.Corbels.Drop - 1
		local spout = facePoint(run, s, top + 0.3, 1, 0.5)
		part(
			parent,
			"Spout",
			Vector3.new(0.6, 0.5, 1),
			faceFrame(spout, run.along, run.normal),
			Pal.StoneDark,
			Enum.Material.Slate,
			DECOR
		)
		local streak = facePoint(run, s, top - l / 2, 1, 0.03)
		part(
			parent,
			"Streak",
			Vector3.new(w, l, 0.06),
			faceFrame(streak, run.along, run.normal),
			WallCfg.StreakColor,
			Enum.Material.Slate,
			{ decor = true, transparency = 0.25 }
		)
	end
	-- moss along the foot, on both faces: round patches
	local moss = WallCfg.Moss
	for _ = 1, count(len * moss.PerLength) do
		local s = rng:NextNumber(s0 + 1.5, s1 - 1.5)
		local side = if rng:NextNumber() < 0.6 then 1 else -1
		local y = if side == 1 then WallCfg.Plinth.Height + rng:NextNumber(0, 1.4) else 1.9 + rng:NextNumber(0, 1.2)
		local d = rng:NextNumber(1.2, 2.4)
		disk(parent, "Moss", facePoint(run, s, y, side, 0.05), run.normal * side, d, pick(moss.Colors))
		if rng:NextNumber() < 0.5 then
			disk(
				parent,
				"Moss",
				facePoint(run, s + d * 0.6, y - 0.3, side, 0.05),
				run.normal * side,
				d * 0.7,
				pick(moss.Colors)
			)
		end
	end
end

local function merlonDetail(walls: Instance)
	local cap = WallCfg.MerlonCap
	local i = 0
	for _, d in walls:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Merlon" then
			i += 1
			local size = d.Size
			local cf = d.CFrame
			-- caps only on the gate side (the wall people look at most), to save parts on phones
			local capped = (cf.Position - Vector3.new(0, cf.Position.Y, GATE_Z)).Magnitude < cap.GateSideReach
			if capped then
				part(
					d.Parent :: Instance,
					"MerlonCap",
					Vector3.new(size.X + cap.Overhang, cap.Height, size.Z + cap.Overhang),
					cf * CFrame.new(0, size.Y / 2 + cap.Height / 2, 0),
					Pal.StoneDark,
					Enum.Material.Slate,
					DECOR
				)
			end
			if i % cap.SlitEvery == 0 then
				-- lookAt(pos, pos + outward): -Z faces out
				part(
					d.Parent :: Instance,
					"Slit",
					Vector3.new(0.35, size.Y * 0.62, 0.1),
					cf * CFrame.new(0, -0.1, -size.Z / 2 - 0.02),
					Color3.fromRGB(28, 26, 26),
					nil,
					DECOR
				)
			end
			if rng:NextNumber() < WallCfg.Moss.MerlonChance then
				part(
					d.Parent :: Instance,
					"Moss",
					Vector3.new(size.X + cap.Overhang - 0.2, 0.12, size.Z + cap.Overhang - 0.2),
					cf * CFrame.new(0, size.Y / 2 + cap.Height + 0.06, 0),
					pick(WallCfg.Moss.Colors),
					Enum.Material.Grass,
					DECOR
				)
			end
		end
	end
end

local function dressWalls(walls: Instance, out: Instance)
	restyleWallBody(walls)
	for _, run in wallRuns() do
		for _, stretch in freeStretches(run) do
			local s0, s1 = stretch[1], stretch[2]
			plinth(out, run, s0, s1)
			parapet(out, run, s0, s1)
			weathering(out, run, s0, s1)
		end
		wallStones(out, run, 1, WallCfg.Stones.OuterPerArea)
		wallStones(out, run, -1, WallCfg.Stones.InnerPerArea)
	end
	merlonDetail(walls)
end

---------------------------------------------------------------------------------------------------
-- Towers

local SIDES = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }

local function towerModelAt(walls: Instance, base: Vector3): Model?
	for _, child in walls:GetChildren() do
		if child:IsA("Model") and child.Name == "Tower" then
			local body = child:FindFirstChild("Body")
			if body and body:IsA("BasePart") then
				local p = body.CFrame.Position
				if math.abs(p.X - base.X) < 0.5 and math.abs(p.Z - base.Z) < 0.5 then
					return child
				end
			end
		end
	end
	return nil
end

local roofIndex = 0

local function pyramidRoof(parent: Instance, base: Vector3, size: number, y: number)
	local r = Cfg.Tower.Roof
	roofIndex += 1
	local color = r.Colors[(roofIndex - 1) % #r.Colors + 1]
	local half = size / 2 + r.Overhang
	local peak = base + UP * (y + r.Height)
	local corners = {
		base + Vector3.new(-half, y, -half),
		base + Vector3.new(half, y, -half),
		base + Vector3.new(half, y, half),
		base + Vector3.new(-half, y, half),
	}
	for i = 1, 4 do
		triangle(parent, "Roof", corners[i], corners[i % 4 + 1], peak, 0.5, color, Enum.Material.Slate)
	end
	part(
		parent,
		"Eave",
		Vector3.new(half * 2 + 0.2, 0.6, half * 2 + 0.2),
		CFrame.new(base + UP * (y - 0.3)),
		Pal.WoodDark,
		Enum.Material.Wood
	)
	part(
		parent,
		"Finial",
		Vector3.new(0.9, 0.9, 0.9),
		CFrame.new(peak + UP * 0.2),
		r.Finial,
		Enum.Material.Metal,
		{ decor = true, shape = Enum.PartType.Ball }
	)
	return peak
end

local function dressTower(
	tower: Model,
	base: Vector3,
	height: number,
	roof: boolean,
	quoins: boolean,
	skipSide: Vector3?
)
	local size = TowerCfg.Size
	local pl = Cfg.Tower.Plinth
	local p = WallCfg.Plinth
	for _, side in SIDES do
		local mid = base + side * (size / 2 + pl.Depth / 2) + UP * (pl.Height / 2)
		-- (no sloped foot on a gate tower's passage side: it would narrow the gate)
		if skipSide == nil or side:Dot(skipSide) < 0.5 then
			part(
				tower,
				"Plinth",
				Vector3.new(size, pl.Height, pl.Depth),
				CFrame.lookAt(mid, mid + side),
				p.Color,
				p.Material,
				{ wedge = true }
			)
		end
		-- corbel ring under the top ledge
		local along = side:Cross(UP)
		local n = Cfg.Tower.Corbels
		for i = 1, n do
			local off = (i - (n + 1) / 2) * (size / n)
			local pos = base + side * (size / 2 + 0.4) + along * off + UP * (height - 1.9)
			part(
				tower,
				"Corbel",
				Vector3.new(1.3, 1.6, 1.4),
				faceFrame(pos, along, side),
				Pal.StoneDark,
				Enum.Material.Slate,
				DECOR
			)
		end
	end
	if quoins then
		local q = Cfg.Tower.Quoin
		local row = 0
		local y = pl.Height + q.Row / 2
		while y < height - 2.6 do
			row += 1
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local a = if row % 2 == 0 then q.Long else q.Short
					local b = if row % 2 == 0 then q.Short else q.Long
					local corner = base + Vector3.new(sx * size / 2, y, sz * size / 2)
					local center = corner - Vector3.new(sx * (a / 2 - q.Protrude), 0, sz * (b / 2 - q.Protrude))
					part(
						tower,
						"Quoin",
						Vector3.new(a, q.Row - 0.16, b),
						CFrame.new(center),
						q.Color,
						Enum.Material.Slate,
						DECOR
					)
				end
			end
			y += q.Row
		end
	end
	if roof then
		local peak = pyramidRoof(tower, base, size, height + 3.3)
		-- the flag (pole bottom at the old top) moves up onto the peak
		local lift = peak.Y - (base.Y + height) - 0.8
		for _, d in tower:GetChildren() do
			if d:IsA("BasePart") and (d.Name == "FlagPole" or d.Name == "Flag" or d.Name == "FlagStripe") then
				d.CFrame += UP * lift
			end
		end
	end
end

-- Round tower: a stone foot, a corbel ring, and a tall pointed roof (Carcassonne's slate cones).
local function dressRoundTower(tower: Model, base: Vector3)
	local rc = Cfg.Tower.RoundRoof
	local h = TownConfig.Outline.TowerHeight
	local pl = Cfg.Tower.Plinth
	cylinder(
		tower,
		"Plinth",
		pl.Height,
		ROUND_R * 2 + pl.Depth,
		CFrame.new(base + UP * (pl.Height / 2)),
		WallCfg.Plinth.Color,
		WallCfg.Plinth.Material,
		DECOR
	)
	cylinder(
		tower,
		"Corbel",
		1.4,
		ROUND_R * 2 + 0.7,
		CFrame.new(base + UP * (h - 1.9)),
		Pal.StoneDark,
		Enum.Material.Slate,
		DECOR
	)
	-- the roof sits on the tower top: the open merlons go
	for _, d in tower:GetChildren() do
		if d:IsA("BasePart") and d.Name == "Merlon" then
			d:Destroy()
		end
	end
	roofIndex += 1
	local color = Cfg.Tower.Roof.Colors[(roofIndex - 1) % #Cfg.Tower.Roof.Colors + 1]
	local y = h + 0.2
	local radius = ROUND_R + rc.Overhang
	local peak = base + UP * (y + rc.Height)
	local ring = {}
	for i = 1, rc.Sides do
		local ang = (i - 0.5) * 2 * math.pi / rc.Sides
		table.insert(ring, base + Vector3.new(math.cos(ang) * radius, y, math.sin(ang) * radius))
	end
	for i, a in ring do
		triangle(tower, "ConeRoof", a, ring[i % #ring + 1], peak, 0.45, color, Enum.Material.Slate)
	end
	cylinder(tower, "Eave", 0.6, radius * 2 + 0.3, CFrame.new(base + UP * (y - 0.2)), Pal.WoodDark, Enum.Material.Wood)
	part(
		tower,
		"Finial",
		Vector3.new(0.8, 0.8, 0.8),
		CFrame.new(peak + UP * 0.2),
		Cfg.Tower.Roof.Finial,
		Enum.Material.Metal,
		{ decor = true, shape = Enum.PartType.Ball }
	)
	local lift = peak.Y - (base.Y + h) - 0.8
	for _, d in tower:GetChildren() do
		if d:IsA("BasePart") and (d.Name == "FlagPole" or d.Name == "Flag" or d.Name == "FlagStripe") then
			d.CFrame += UP * lift
		end
	end
end

local function dressTowers(walls: Instance)
	for _, child in walls:GetChildren() do
		if child:IsA("Model") and child.Name == "RoundTower" then
			local body = child:FindFirstChild("Body")
			if body and body:IsA("BasePart") then
				local p = body.CFrame.Position
				dressRoundTower(child, Vector3.new(p.X, 0, p.Z))
			end
		end
	end
	for _, sx in { -1, 1 } do
		local pos = Vector3.new(sx * GATE_TOWER_X, 0, GATE_Z)
		local tower = towerModelAt(walls, pos)
		if tower then
			dressTower(tower, pos, TownConfig.Gate.TowerHeight, true, true, Vector3.xAxis * -sx)
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Gate: banners, torches, relieving arch + crest

local function banner(parent: Instance, x: number)
	local g = Cfg.Gate.Banner
	local face = GATE_FACE_Z - 0.15
	local m = model(parent, "GateBanner")
	local w, len = g.Size.X, g.Size.Y
	local top = g.TopY
	cylinder(
		m,
		"Pole",
		0.4,
		w + 1.4,
		CFrame.new(x, top + 0.3, face - 0.25) * CFrame.Angles(0, 0, math.rad(90)),
		Pal.WoodDark,
		Enum.Material.Wood,
		DECOR
	)
	part(
		m,
		"Cloth",
		Vector3.new(w, len, 0.15),
		CFrame.new(x, top - len / 2, face - 0.2),
		Pal.Banner,
		Enum.Material.Fabric,
		DECOR_NOCOLLIDE
	)
	for _, sx in { -1, 1 } do
		part(
			m,
			"Trim",
			Vector3.new(0.3, len, 0.17),
			CFrame.new(x + sx * (w / 2 - 0.35), top - len / 2, face - 0.21),
			Pal.Gold,
			Enum.Material.Fabric,
			DECOR_NOCOLLIDE
		)
	end
	local tipY = top - len
	triangle(
		m,
		"Tail",
		Vector3.new(x - w / 2, tipY, face - 0.2),
		Vector3.new(x + w / 2, tipY, face - 0.2),
		Vector3.new(x, tipY - 2.6, face - 0.2),
		0.15,
		Pal.Banner,
		Enum.Material.Fabric,
		DECOR_NOCOLLIDE
	)
	-- emblem: a gold diamond with a red heart stone
	part(
		m,
		"Emblem",
		Vector3.new(2, 2, 0.12),
		CFrame.new(x, top - len * 0.42, face - 0.3) * CFrame.Angles(0, 0, math.rad(45)),
		Pal.Gold,
		Enum.Material.Metal,
		DECOR_NOCOLLIDE
	)
	part(
		m,
		"EmblemCore",
		Vector3.new(0.9, 0.9, 0.14),
		CFrame.new(x, top - len * 0.42, face - 0.33) * CFrame.Angles(0, 0, math.rad(45)),
		Pal.Banner,
		Enum.Material.Fabric,
		DECOR_NOCOLLIDE
	)
end

local function gateArch(parent: Instance)
	local a = Cfg.Gate.Arch
	local m = model(parent, "GateArch")
	local z = GATE_Z - T / 2 - a.StoneSize.Z / 2 + 0.1
	local centerY = TownConfig.Gate.Height + 1.2
	-- dark recessed stone inside the arch
	local r = a.Radius
	for i = 0, a.Stones - 1 do
		local ang = math.pi * (i + 0.5) / a.Stones
		local pos = Vector3.new(math.cos(ang) * r, centerY + math.sin(ang) * r, z)
		local key = i == math.floor(a.Stones / 2)
		local size = if key then a.StoneSize + Vector3.new(0.4, 0.8, 0.2) else a.StoneSize
		part(
			m,
			if key then "Keystone" else "Voussoir",
			size,
			CFrame.new(pos) * CFrame.Angles(0, 0, ang - math.pi / 2),
			if key then Cfg.Tower.Quoin.Color else pick(WallCfg.StoneShades),
			Enum.Material.Slate,
			DECOR
		)
	end
	-- the crest: a red shield with a gold rim and cross, on the tympanum
	local cy = Cfg.Gate.CrestY
	local cz = GATE_Z - T / 2 - 0.2
	part(
		m,
		"Tympanum",
		Vector3.new(r * 2 - 1.4, r - 1.6, 0.1),
		CFrame.new(0, centerY + (r - 1.6) / 2, cz + 0.12),
		Pal.StoneDark,
		Enum.Material.Slate,
		DECOR
	)
	part(
		m,
		"ShieldRim",
		Vector3.new(3.2, 2.6, 0.2),
		CFrame.new(0, cy + 0.3, cz - 0.05),
		Pal.Gold,
		Enum.Material.Metal,
		DECOR
	)
	part(
		m,
		"Shield",
		Vector3.new(2.7, 2.3, 0.25),
		CFrame.new(0, cy + 0.35, cz - 0.1),
		Pal.Banner,
		Enum.Material.Fabric,
		DECOR
	)
	triangle(
		m,
		"ShieldTip",
		Vector3.new(-1.6, cy - 1, cz - 0.05),
		Vector3.new(1.6, cy - 1, cz - 0.05),
		Vector3.new(0, cy - 2.6, cz - 0.05),
		0.2,
		Pal.Gold,
		Enum.Material.Metal,
		DECOR
	)
	triangle(
		m,
		"ShieldTip",
		Vector3.new(-1.35, cy - 0.8, cz - 0.12),
		Vector3.new(1.35, cy - 0.8, cz - 0.12),
		Vector3.new(0, cy - 2.2, cz - 0.12),
		0.2,
		Pal.Banner,
		Enum.Material.Fabric,
		DECOR
	)
	part(
		m,
		"Cross",
		Vector3.new(0.4, 3.2, 0.3),
		CFrame.new(0, cy - 0.1, cz - 0.2),
		Pal.Gold,
		Enum.Material.Metal,
		DECOR
	)
	part(
		m,
		"Cross",
		Vector3.new(2.2, 0.4, 0.3),
		CFrame.new(0, cy + 0.5, cz - 0.2),
		Pal.Gold,
		Enum.Material.Metal,
		DECOR
	)
end

local function dressGate(parent: Instance, town: Instance)
	local m = model(parent, "GateDressing")
	for _, sx in { -1, 1 } do
		banner(m, sx * (GATE_TOWER_X + Cfg.Gate.Banner.InsetX))
	end
	dressGateTorches(town, m)
	bellLantern(m)
	gateArch(m)
end

-- Climbing ivy: a chain of round leaf clumps that widens as it climbs, with a few side runners.
local function ivy(parent: Instance, def: { Base: Vector3, Normal: Vector3, Height: number })
	local m = model(parent, "Ivy")
	local along = def.Normal:Cross(UP)
	local y = 0.6
	local x = 0
	local size = 1.4
	while y < def.Height do
		local pos = def.Base + along * x + UP * y + def.Normal * rng:NextNumber(0.08, 0.3)
		disk(m, "Leaves", pos, def.Normal, size + rng:NextNumber(-0.2, 0.6), pick(Cfg.IvyColors))
		if y > def.Height * 0.35 and rng:NextNumber() < 0.45 then
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			local rp = def.Base + along * (x + side * size * 0.8) + UP * (y + 0.4) + def.Normal * 0.2
			disk(m, "Leaves", rp, def.Normal, size * 0.7, pick(Cfg.IvyColors))
		end
		y += size * 0.62
		x += rng:NextNumber(-0.6, 0.6)
		size = math.min(size + 0.18, 3)
	end
end

-- Ivy spots: spread over the outer faces (and a few inner ones), clear of the towers.
local function ivySpots(): { { Base: Vector3, Normal: Vector3, Height: number } }
	local spots = {}
	local runs = wallRuns()
	local tries = 0
	while #spots < count(Cfg.IvyCount) and tries < 200 do
		tries += 1
		local run = runs[rng:NextInteger(1, #runs)]
		local s = rng:NextNumber(2, run.length - 2)
		if not inTower(run.from + run.along * s, 2.5) then
			local side = if rng:NextNumber() < 0.75 then 1 else -1
			local h = rng:NextNumber(Cfg.IvyHeight.Min, Cfg.IvyHeight.Max)
			table.insert(spots, { Base = facePoint(run, s, 0, side, 0), Normal = run.normal * side, Height = h })
		end
	end
	return spots
end

---------------------------------------------------------------------------------------------------
-- Shop fronts and houses

local function flowerBox(parent: Instance, cf: CFrame, width: number)
	part(parent, "FlowerBox", Vector3.new(width, 0.6, 0.7), cf, Pal.WoodDark, Enum.Material.WoodPlanks, DECOR)
	local n = math.max(3, math.floor(width / 0.75))
	for i = 1, n do
		local x = -width / 2 + (i - 0.5) * (width / n)
		part(
			parent,
			"Flower",
			Vector3.new(0.5, 0.5, 0.5),
			cf * CFrame.new(x, 0.45 + rng:NextNumber(0, 0.25), rng:NextNumber(-0.12, 0.12)),
			pick(Cfg.FlowerColors),
			Enum.Material.SmoothPlastic,
			{ decor = true, shape = Enum.PartType.Ball }
		)
	end
	part(
		parent,
		"Greens",
		Vector3.new(width - 0.1, 0.3, 0.55),
		cf * CFrame.new(0, 0.4, 0),
		Pal.Leaves[1],
		Enum.Material.LeafyGrass,
		DECOR
	)
end

local function awning(parent: Instance, cf: CFrame, width: number, color: Color3)
	local stripes = math.max(3, math.floor(width / 0.9))
	local depth = 2.2
	local slope = math.rad(24)
	for i = 1, stripes do
		local x = -width / 2 + (i - 0.5) * (width / stripes)
		part(
			parent,
			"Awning",
			Vector3.new(width / stripes, 0.15, depth),
			cf * CFrame.new(x, 0, -depth / 2 * math.cos(slope)) * CFrame.Angles(-slope, 0, 0),
			if i % 2 == 0 then Pal.Plaster else color,
			Enum.Material.Fabric,
			DECOR_NOCOLLIDE
		)
		-- scalloped edge
		part(
			parent,
			"Valance",
			Vector3.new(width / stripes - 0.08, 0.5, 0.1),
			cf * CFrame.new(x, -depth * math.sin(slope) - 0.2, -depth * math.cos(slope) - 0.02),
			if i % 2 == 0 then Pal.Plaster else color,
			Enum.Material.Fabric,
			DECOR_NOCOLLIDE
		)
	end
end

-- Icon on the hanging sign, in sign space (the board's faces look along the sign frame's X, so people
-- walking along the street see it). S scales the whole icon.
local function signIcon(parent: Instance, cf: CFrame, kind: string)
	local S = Cfg.HangingSign.Scale
	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x * S, y * S, z * S)
	end
	local function box(
		name: string,
		size: Vector3,
		frame: CFrame,
		color: Color3,
		material: Enum.Material?,
		ball: boolean?
	)
		part(parent, name, size * S, frame, color, material, {
			decor = true,
			shape = if ball then Enum.PartType.Ball else nil,
		})
	end
	-- both faces of the board: icons are as thick as the board plus a little
	if kind == "Tavern" then
		cylinder(parent, "Icon", 1.1 * S, 0.9 * S, at(0, -0.1, 0), Pal.Gold, Enum.Material.Metal, DECOR)
		box("IconFoam", Vector3.new(0.45, 0.3, 1), at(0, 0.55, 0), Pal.Plaster)
		box("IconHandle", Vector3.new(0.4, 0.7, 0.25), at(0, 0, 0.6), Pal.Gold, Enum.Material.Metal)
	elseif kind == "Potions" then
		box("Icon", Vector3.new(1.1, 1.1, 1.1), at(0, -0.25, 0), Color3.fromRGB(90, 230, 120), Enum.Material.Neon, true)
		box("IconNeck", Vector3.new(0.5, 0.55, 0.4), at(0, 0.5, 0), Color3.fromRGB(200, 230, 240), Enum.Material.Glass)
		box("IconCork", Vector3.new(0.5, 0.2, 0.45), at(0, 0.85, 0), Pal.Wood)
	elseif kind == "Bakery" then
		box("Icon", Vector3.new(0.45, 0.7, 1.4), at(0, 0, 0), Color3.fromRGB(206, 150, 74))
		for i = -1, 1 do
			box("IconCut", Vector3.new(0.5, 0.12, 0.25), at(0, 0.2, i * 0.4), Color3.fromRGB(240, 206, 140))
		end
	else
		box("Icon", Vector3.new(0.45, 1.1, 0.9), at(0, -0.1, 0), Color3.fromRGB(190, 160, 110), Enum.Material.Fabric)
		box("IconTie", Vector3.new(0.5, 0.18, 0.5), at(0, 0.45, 0), Pal.WoodDark)
	end
end

local function hangingSign(parent: Instance, cf: CFrame, kind: string, color: Color3)
	-- cf: on the wall, facing out (-Z out of the wall)
	local S = Cfg.HangingSign.Scale
	local reach = 1.8 * S
	local m = model(parent, "HangingSign")
	part(
		m,
		"Arm",
		Vector3.new(0.25, 0.25, reach + 1.2),
		cf * CFrame.new(0, 0, -(reach + 1.2) / 2),
		Pal.Iron,
		Enum.Material.Metal,
		DECOR
	)
	part(
		m,
		"Brace",
		Vector3.new(0.2, 0.2, 2.2),
		cf * CFrame.new(0, -0.7, -0.9) * CFrame.Angles(math.rad(-35), 0, 0),
		Pal.Iron,
		Enum.Material.Metal,
		DECOR
	)
	local h, w = 1.9 * S, 2.3 * S
	local boardCf = cf * CFrame.new(0, -0.4 - h / 2, -reach)
	for _, z in { -w / 2 + 0.3, w / 2 - 0.3 } do
		part(
			m,
			"Chain",
			Vector3.new(0.1, 0.4, 0.1),
			cf * CFrame.new(0, -0.2, -reach + z),
			Pal.Iron,
			Enum.Material.Metal,
			DECOR
		)
	end
	part(m, "Board", Vector3.new(0.25, h, w), boardCf, color, Enum.Material.WoodPlanks, DECOR)
	part(m, "Frame", Vector3.new(0.2, h + 0.2, w + 0.2), boardCf, Pal.WoodDark, Enum.Material.Wood, DECOR)
	signIcon(m, boardCf, kind)
end

local function shopGoods(parent: Instance, cf: CFrame, side: CFrame, kind: string)
	-- cf: ground point beside the door, facing out (-Z)
	if kind == "Tavern" then
		for i = 0, 2 do
			TownProps.barrel(parent, (cf * CFrame.new(i * 2, 0, 0)).Position)
		end
		TownProps.barrel(parent, (cf * CFrame.new(1, 2.4, 0)).Position)
		-- a bench with mugs
		local b = side * CFrame.new(0.8, 0, -0.6)
		part(parent, "Bench", Vector3.new(4, 0.4, 1.2), b * CFrame.new(0, 1.6, 0), Pal.Wood, Enum.Material.WoodPlanks)
		for _, x in { -1.6, 1.6 } do
			part(
				parent,
				"BenchLeg",
				Vector3.new(0.4, 1.4, 1),
				b * CFrame.new(x, 0.7, 0),
				Pal.WoodDark,
				Enum.Material.Wood,
				DECOR
			)
		end
		for _, x in { -0.8, 0.6 } do
			cylinder(parent, "Mug", 0.6, 0.45, b * CFrame.new(x, 2.1, 0), Pal.Gold, Enum.Material.Metal, DECOR)
		end
	elseif kind == "Potions" then
		TownProps.crate(parent, cf, 1.8)
		TownProps.crate(parent, cf * CFrame.new(2.1, 0, 0.2) * CFrame.Angles(0, 0.3, 0), 1.5)
		local colors = {
			Color3.fromRGB(90, 200, 120),
			Color3.fromRGB(200, 80, 200),
			Color3.fromRGB(80, 150, 240),
			Color3.fromRGB(240, 90, 70),
		}
		for i = 0, 5 do
			local x = -0.6 + (i % 3) * 0.6
			local z = -0.35 + math.floor(i / 3) * 0.7
			cylinder(
				parent,
				"Bottle",
				0.7,
				0.4,
				cf * CFrame.new(x, 2.15, z),
				colors[i % #colors + 1],
				Enum.Material.Glass,
				DECOR
			)
		end
		-- a cauldron on legs
		local c = side * CFrame.new(0, 0, -0.4)
		cylinder(parent, "Cauldron", 1.3, 2.2, c * CFrame.new(0, 1.1, 0), Pal.Iron, Enum.Material.Metal)
		cylinder(
			parent,
			"Brew",
			0.1,
			1.8,
			c * CFrame.new(0, 1.76, 0),
			Color3.fromRGB(110, 230, 120),
			Enum.Material.Neon,
			DECOR_NOCOLLIDE
		)
	elseif kind == "Bakery" then
		for i = 0, 2 do
			part(
				parent,
				"FlourSack",
				Vector3.new(1.4, 1.8, 1.1),
				cf
					* CFrame.new(i * 1.3, 0.9, rng:NextNumber(-0.2, 0.2))
					* CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), math.rad(rng:NextNumber(-6, 6))),
				Color3.fromRGB(226, 214, 186),
				Enum.Material.Fabric
			)
		end
		-- a bread rack
		local r = side * CFrame.new(0.6, 0, -0.2)
		for _, y in { 1.2, 2.4 } do
			part(
				parent,
				"Shelf",
				Vector3.new(3, 0.25, 1.2),
				r * CFrame.new(0, y, 0),
				Pal.Wood,
				Enum.Material.WoodPlanks,
				DECOR
			)
			for i = -1, 1 do
				part(
					parent,
					"Loaf",
					Vector3.new(0.8, 0.5, 0.9),
					r * CFrame.new(i * 0.95, y + 0.37, 0),
					Color3.fromRGB(196, 136, 66),
					nil,
					DECOR
				)
			end
		end
		for _, x in { -1.4, 1.4 } do
			part(
				parent,
				"RackLeg",
				Vector3.new(0.25, 3, 0.25),
				r * CFrame.new(x, 1.5, 0),
				Pal.WoodDark,
				Enum.Material.Wood,
				DECOR
			)
		end
	else
		TownProps.crate(parent, cf, 2)
		TownProps.crate(parent, cf * CFrame.new(0, 2, 0) * CFrame.Angles(0, 0.4, 0), 1.5)
		TownProps.barrel(parent, (cf * CFrame.new(2.4, 0, 0)).Position)
		-- rope coils and a broom
		for i = 0, 1 do
			cylinder(
				parent,
				"Rope",
				0.5,
				1.4 - i * 0.3,
				side * CFrame.new(0, 0.25 + i * 0.5, -0.4),
				Color3.fromRGB(176, 146, 96),
				Enum.Material.Fabric,
				DECOR
			)
		end
		part(
			parent,
			"Broom",
			Vector3.new(0.2, 4, 0.2),
			side * CFrame.new(1.4, 2, 0.1) * CFrame.Angles(math.rad(-10), 0, math.rad(8)),
			Pal.Wood,
			Enum.Material.Wood,
			DECOR
		)
		part(
			parent,
			"Bristles",
			Vector3.new(0.8, 1, 0.4),
			side * CFrame.new(1.35, 0.5, -0.15),
			Color3.fromRGB(196, 170, 100),
			Enum.Material.Fabric,
			DECOR
		)
	end
end

local function dressBuildings(parent: Instance)
	local houseIndex = 0
	for _, def in TownConfig.Buildings do
		local cf = TownProps.yawCFrame(def.Position, def.Yaw)
		local w, h, d = def.Size.X, def.Size.Y, def.Size.Z
		local front = -d / 2
		local doorH = math.min(6, h * 0.5)
		local winY = math.max(h * 0.72, 1 + doorH + 1.6)
		local kind = if def.Sign then Cfg.ShopFronts[def.Sign] else nil
		local m = model(parent, `Front_{def.Sign or def.Kind}`)
		if kind then
			hangingSign(m, cf * CFrame.new(-w / 2 + 0.6, 1 + doorH + 0.8, front - 0.1), kind, def.Roof)
			if w >= 14 then
				for _, sx in { -1, 1 } do
					awning(m, cf * CFrame.new(sx * w * 0.3, 1 + doorH * 0.6 + 1.6, front - 0.15), 3.4, def.Roof)
				end
			end
			shopGoods(
				m,
				cf * CFrame.new(w / 2 - 2.2, 0, front - 1.2),
				cf * CFrame.new(-w / 2 + 1.1, 0, front - 0.6),
				kind
			)
		end
		local flowers = kind ~= nil
		if def.Kind == "House" then
			houseIndex += 1
			flowers = houseIndex % Cfg.FlowerBoxEvery == 1
		end
		if flowers then
			for _, sx in { -1, 1 } do
				flowerBox(m, cf * CFrame.new(sx * w * 0.28, winY - 1.35, front - 0.5), 2.4)
			end
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Street clutter

local function clutter(parent: Instance, def: TownDressingConfig.Clutter)
	local cf = TownProps.yawCFrame(def.Position, def.Yaw)
	local m = model(parent, def.Kind)
	if def.Kind == "Cart" then
		part(m, "Bed", Vector3.new(4, 0.4, 6), cf * CFrame.new(0, 2.2, 0), Pal.Wood, Enum.Material.WoodPlanks)
		for _, sx in { -1, 1 } do
			part(
				m,
				"Side",
				Vector3.new(0.3, 1.2, 6),
				cf * CFrame.new(sx * 1.9, 3, 0),
				Pal.Wood,
				Enum.Material.WoodPlanks,
				DECOR
			)
			cylinder(
				m,
				"Wheel",
				0.4,
				3.2,
				cf * CFrame.new(sx * 2.25, 1.6, 0.6) * CFrame.Angles(0, 0, math.rad(90)),
				Pal.WoodDark,
				Enum.Material.Wood
			)
			cylinder(
				m,
				"Hub",
				0.5,
				0.7,
				cf * CFrame.new(sx * 2.45, 1.6, 0.6) * CFrame.Angles(0, 0, math.rad(90)),
				Pal.Iron,
				Enum.Material.Metal,
				DECOR
			)
			part(
				m,
				"Shaft",
				Vector3.new(0.3, 0.3, 4),
				cf * CFrame.new(sx * 1.1, 1.6, -4.6) * CFrame.Angles(math.rad(-14), 0, 0),
				Pal.WoodDark,
				Enum.Material.Wood,
				DECOR
			)
		end
		TownProps.crate(m, cf * CFrame.new(-0.6, 2.4, 1.2) * CFrame.Angles(0, 0.2, 0), 1.6)
		part(
			m,
			"Sack",
			Vector3.new(1.3, 1.1, 1.8),
			cf * CFrame.new(0.8, 3, -1) * CFrame.Angles(0, 0.4, math.rad(10)),
			Color3.fromRGB(196, 176, 130),
			Enum.Material.Fabric,
			DECOR
		)
		part(
			m,
			"Hay",
			Vector3.new(2.4, 0.8, 2),
			cf * CFrame.new(0.3, 2.8, -2.2),
			Color3.fromRGB(214, 180, 96),
			Enum.Material.Fabric,
			DECOR
		)
	elseif def.Kind == "Woodpile" then
		for row = 0, 2 do
			for i = 0, 4 - row do
				cylinder(
					m,
					"Log",
					0.9,
					4.2,
					cf
						* CFrame.new((i - (4 - row) / 2) * 0.95, 0.45 + row * 0.82, 0)
						* CFrame.Angles(math.rad(90), 0, 0)
						* CFrame.Angles(0, 0, math.rad(90)),
					if (i + row) % 2 == 0 then Pal.Wood else Color3.fromRGB(140, 98, 60),
					Enum.Material.Wood,
					DECOR
				)
			end
		end
		part(
			m,
			"Axe",
			Vector3.new(0.2, 2.4, 0.2),
			cf * CFrame.new(3, 1.2, 0) * CFrame.Angles(0, 0, math.rad(-15)),
			Pal.Wood,
			Enum.Material.Wood,
			DECOR
		)
		part(m, "Block", Vector3.new(1.4, 1, 1.4), cf * CFrame.new(3.3, 0.5, 0), Pal.WoodDark, Enum.Material.Wood)
	elseif def.Kind == "Sacks" then
		for i = 0, 3 do
			local x = (i % 2) * 1.4 - 0.7
			local y = if i < 2 then 0.8 else 2.2
			part(
				m,
				"Sack",
				Vector3.new(1.4, 1.6, 1.1),
				cf
					* CFrame.new(x + (if i >= 2 then 0.7 else 0), y, 0)
					* CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), math.rad(rng:NextNumber(-8, 8))),
				Color3.fromRGB(200, 182, 140),
				Enum.Material.Fabric,
				if i >= 2 then DECOR else nil
			)
		end
		TownProps.crate(m, cf * CFrame.new(2.2, 0, 0.3), 1.6)
	elseif def.Kind == "Barrels" then
		for i = 0, 2 do
			TownProps.barrel(m, (cf * CFrame.new(i * 2, 0, (i % 2) * 0.4)).Position)
		end
		TownProps.barrel(m, (cf * CFrame.new(1, 2.4, 0.2)).Position)
		TownProps.crate(m, cf * CFrame.new(-2.2, 0, 0.3) * CFrame.Angles(0, 0.3, 0), 1.8)
	elseif def.Kind == "WeaponRack" then
		part(m, "Rail", Vector3.new(5, 0.3, 0.3), cf * CFrame.new(0, 3.2, 0), Pal.WoodDark, Enum.Material.Wood, DECOR)
		part(m, "Base", Vector3.new(5, 0.3, 1.2), cf * CFrame.new(0, 0.4, 0), Pal.WoodDark, Enum.Material.Wood)
		for _, x in { -2.3, 2.3 } do
			part(m, "Post", Vector3.new(0.35, 3.4, 0.35), cf * CFrame.new(x, 1.7, 0), Pal.WoodDark, Enum.Material.Wood)
		end
		for i = -3, 3 do
			part(
				m,
				"Spear",
				Vector3.new(0.16, 5.6, 0.16),
				cf * CFrame.new(i * 0.6, 2.8, -0.25) * CFrame.Angles(math.rad(-8), 0, 0),
				Pal.Wood,
				Enum.Material.Wood,
				DECOR
			)
			part(
				m,
				"Tip",
				Vector3.new(0.25, 0.7, 0.1),
				cf * CFrame.new(i * 0.6, 5.85, -0.65) * CFrame.Angles(math.rad(-8), 0, 0),
				Color3.fromRGB(176, 180, 186),
				Enum.Material.Metal,
				DECOR
			)
		end
	elseif def.Kind == "Well" then
		local n = 8
		for i = 0, n - 1 do
			local a = i / n * math.pi * 2
			part(
				m,
				"WellStone",
				Vector3.new(1.8, 2.6, 0.9),
				cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 1.3, -2.3),
				pick(WallCfg.StoneShades),
				Enum.Material.Slate
			)
		end
		cylinder(m, "Water", 0.1, 4, cf * CFrame.new(0, 1.6, 0), TownConfig.Moat.WaterColor, Enum.Material.Glass, DECOR)
		for _, sx in { -1, 1 } do
			part(
				m,
				"Post",
				Vector3.new(0.4, 5, 0.4),
				cf * CFrame.new(sx * 2.4, 2.5, 0),
				Pal.WoodDark,
				Enum.Material.Wood
			)
		end
		part(m, "Beam", Vector3.new(5.4, 0.4, 0.4), cf * CFrame.new(0, 4.8, 0), Pal.WoodDark, Enum.Material.Wood, DECOR)
		TownProps.gableRoof(m, cf, 5.2, 3.4, 5, 1.6, Color3.fromRGB(150, 62, 44), 0.3)
		part(
			m,
			"Rope",
			Vector3.new(0.1, 2.2, 0.1),
			cf * CFrame.new(0, 3.7, 0),
			Color3.fromRGB(176, 146, 96),
			nil,
			DECOR
		)
		cylinder(m, "Bucket", 0.8, 0.8, cf * CFrame.new(0, 2.3, 0), Pal.Wood, Enum.Material.Wood, DECOR)
	end
end

-- A wooden signpost: a post with pointed boards, each naming a place, text on both faces.
local function signpost(parent: Instance, def: TownDressingConfig.Signpost)
	local m = model(parent, "Signpost")
	local base = def.Position
	part(m, "Post", Vector3.new(0.6, 8.5, 0.6), CFrame.new(base + UP * 4.25), Pal.WoodDark, Enum.Material.Wood)
	part(
		m,
		"PostCap",
		Vector3.new(0.9, 0.35, 0.9),
		CFrame.new(base + UP * 8.6),
		Pal.WoodDark,
		Enum.Material.Wood,
		DECOR
	)
	for i, b in def.Boards do
		local dir = Vector3.new(b.Direction.X, 0, b.Direction.Z).Unit
		local len, h = 6.2, 1.1
		local y = 7.6 - (i - 1) * 1.45
		local center = base + UP * y + dir * (len / 2 + 0.3)
		local frame = CFrame.fromMatrix(center, dir, UP)
		local board = part(m, "Board", Vector3.new(len, h, 0.2), frame, Pal.Wood, Enum.Material.WoodPlanks, DECOR)
		triangle(
			m,
			"BoardTip",
			(frame * CFrame.new(len / 2, h / 2, 0)).Position,
			(frame * CFrame.new(len / 2, -h / 2, 0)).Position,
			(frame * CFrame.new(len / 2 + 0.7, 0, 0)).Position,
			0.2,
			Pal.Wood,
			Enum.Material.WoodPlanks,
			DECOR
		)
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local gui = Instance.new("SurfaceGui")
			gui.Face = face
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 40
			gui.LightInfluence = 1
			gui.Parent = board
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(0.94, 0.86)
			label.Position = UDim2.fromScale(0.03, 0.07)
			label.BackgroundTransparency = 1
			label.Text = b.Text
			label.Font = Enum.Font.Fantasy
			label.TextScaled = true
			label.TextColor3 = Color3.fromRGB(250, 236, 200)
			label.TextStrokeTransparency = 0.3
			label.Parent = gui
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Particles

local function fxVolume(parent: Instance, name: string, center: Vector3, size: Vector3): BasePart
	return part(
		parent,
		name,
		size,
		CFrame.new(center),
		Color3.new(1, 1, 1),
		nil,
		{ decor = true, collide = false, transparency = 1 }
	)
end

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

local function dust(volume: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Dust"
	e.Texture = SPARKLE
	e.Rate = Cfg.Fx.DustRate
	e.Lifetime = NumberRange.new(6, 10)
	e.Speed = NumberRange.new(0.2, 0.6)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0.15, 0.05, 0)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 0.18),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new(0.35)
	e.Color = ColorSequence.new(Color3.fromRGB(255, 236, 196))
	e.LightEmission = 0.4
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Enabled = false -- the client turns it on (day, in town)
	e.Parent = volume
	CollectionService:AddTag(e, "TownDayFx")
end

local function fireflies(volume: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Fireflies"
	e.Texture = SPARKLE
	e.Rate = Cfg.Fx.FireflyRate
	e.Lifetime = NumberRange.new(4, 7)
	e.Speed = NumberRange.new(0.4, 1.2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, 0.5),
		NumberSequenceKeypoint.new(0.5, 0.25),
		NumberSequenceKeypoint.new(0.8, 0.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Color = ColorSequence.new(Color3.fromRGB(214, 255, 120))
	e.LightEmission = 1
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Enabled = false
	e.Parent = volume
	CollectionService:AddTag(e, "TownNightFx")
end

local function sparks(at: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Sparks"
	e.Texture = SPARKLE
	e.Rate = 3
	e.Lifetime = NumberRange.new(0.6, 1.2)
	e.Speed = NumberRange.new(5, 9)
	e.SpreadAngle = Vector2.new(30, 30)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, -14, 0)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
	e.Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 90, 30))
	e.LightEmission = 1
	e.Parent = at
end

local function buildFx(parent: Instance)
	local m = model(parent, "Fx")
	for i, v in Cfg.Fx.Dust do
		dust(fxVolume(m, `DustVolume{i}`, v.Center, v.Size))
	end
	for i, v in Cfg.Fx.Fireflies do
		fireflies(fxVolume(m, `FireflyVolume{i}`, v.Center, v.Size))
	end
	sparks(fxVolume(m, "ForgeSparks", Cfg.Fx.Sparks.Position, Vector3.new(1, 0.2, 1)))
end

---------------------------------------------------------------------------------------------------

function TownDressing.apply(town: Instance)
	if not Cfg.Enabled then
		return
	end
	local walls = town:FindFirstChild("Walls")
	local out = Instance.new("Folder")
	out.Name = "Dressing"
	out.Parent = town
	if walls then
		local wallDetail = Instance.new("Folder")
		wallDetail.Name = "WallDetail"
		wallDetail.Parent = out
		dressTowers(walls) -- first: round towers drop their merlons before the merlon detail pass
		dressWalls(walls, wallDetail)
	end
	dressGate(out, town)
	local ivyFolder = model(out, "IvyAll")
	for _, def in ivySpots() do
		ivy(ivyFolder, def)
	end
	dressBuildings(out)
	local posts = model(out, "Signposts")
	for _, def in Cfg.Signposts do
		signpost(posts, def)
	end
	local streets = model(out, "Clutter")
	for _, def in Cfg.Clutter do
		clutter(streets, def)
	end
	buildFx(out)
	-- phones: only big shapes cast shadows (roofs, eaves); all other dressing and the merlons don't
	for _, d in out:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
		end
	end
	-- the rest of the town: low or thin pieces whose shadow is barely seen, and the forest past the moat
	local noShadow: { [string]: boolean } = {}
	for _, name in Cfg.NoShadowNames do
		noShadow[name] = true
	end
	for _, d in town:GetDescendants() do
		if d:IsA("BasePart") and d.CastShadow then
			local p = d.CFrame.Position
			local outside = not TownOutline.contains(p) and TownOutline.distance(p) > 10
			local crown = d:GetAttribute("CrownShadow") == true -- one crown per tree keeps its shadow
			if noShadow[d.Name] or (outside and d.Name == "Leaves" and not crown) then
				d.CastShadow = false
			end
		end
	end
	if walls then
		for _, d in walls:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "Roof" and d.Name ~= "Eave" and d.Name ~= "Body" then
				local big = math.max(d.Size.X, d.Size.Y, d.Size.Z) > Cfg.ShadowMinStuds
				local skip = d.Name == "Merlon" or d.Name == "MerlonCap" or d.Name == "Plinth" or d.Name == "ConeRoof"
				if not big or skip then
					d.CastShadow = false
				end
			end
		end
	end
end

return TownDressing
