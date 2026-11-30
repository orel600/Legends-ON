--!strict
-- The town wall's outline (TownConfig.Outline, the real Carcassonne trace): its edges with outward
-- normals, tower spots, offset outlines (moat, banks) and an inside test (the "Town" zone).
-- Pure geometry, no instances; used by TownService (build + zones) and TownDressing (wall detail).
-- Points are flat Vector3s (y = 0) in the town's axes (x, z).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)

local O = TownConfig.Outline

export type Edge = {
	a: Vector3,
	b: Vector3,
	along: Vector3, -- unit, a -> b
	length: number,
	normal: Vector3, -- unit, out of the town
	gate: boolean, -- the gate opening (between the gate towers): no wall, the gatehouse fills it
	index: number,
}

local TownOutline = {}

local points: { Vector3 } = {}
for _, p in O.Points do
	table.insert(points, Vector3.new(p.X, 0, p.Y))
end

-- Signed area in (x, z): > 0 = counter-clockwise, so the outward normal of an edge is (dz, -dx).
local area2 = 0
for i, a in points do
	local b = points[i % #points + 1]
	area2 += a.X * b.Z - b.X * a.Z
end
local turn = if area2 > 0 then 1 else -1

local function isGateFront(p: Vector3): boolean
	return math.abs(p.Z - O.GateZ) < 0.01 and math.abs(p.X) <= O.GateFrontX + 0.01
end

local edges: { Edge } = {}
for i, a in points do
	local b = points[i % #points + 1]
	local d = b - a
	local along = d.Unit
	table.insert(edges, {
		a = a,
		b = b,
		along = along,
		length = d.Magnitude,
		normal = Vector3.new(along.Z, 0, -along.X) * turn,
		gate = isGateFront(a) and isGateFront(b) and math.abs(a.X + b.X) < 0.01,
		index = i,
	})
end

-- Round tower spots: every corner except the gate front, plus spread along long edges.
local towers: { Vector3 } = {}
local joints: { Vector3 } = {} -- corners without a tower (a pillar hides the wall joint)
for i, p in points do
	if isGateFront(p) then
		table.insert(joints, p)
	else
		table.insert(towers, p)
	end
	local e = edges[i]
	if not e.gate then
		local extra = math.floor(e.length / O.TowerEvery)
		for k = 1, extra do
			table.insert(towers, e.a + e.along * (e.length * k / (extra + 1)))
		end
	end
end

TownOutline.GateZ = O.GateZ
TownOutline.Points = points
TownOutline.Edges = edges
TownOutline.Towers = towers
TownOutline.Joints = joints

-- Closest distance from a flat point to the wall centre line.
function TownOutline.distance(p: Vector3): number
	local best = math.huge
	local q = Vector3.new(p.X, 0, p.Z)
	for _, e in edges do
		local t = math.clamp((q - e.a):Dot(e.along), 0, e.length)
		best = math.min(best, (q - (e.a + e.along * t)).Magnitude)
	end
	return best
end

-- True inside the wall line, at least `inset` studs from it.
function TownOutline.contains(p: Vector3, inset: number?): boolean
	local inside = false
	local n = #points
	local j = n
	for i = 1, n do
		local a, b = points[i], points[j]
		if (a.Z > p.Z) ~= (b.Z > p.Z) and p.X < (b.X - a.X) * (p.Z - a.Z) / (b.Z - a.Z) + a.X then
			inside = not inside
		end
		j = i
	end
	return inside and (inset == nil or TownOutline.distance(p) >= inset)
end

-- The outline pushed out by `dist` studs (negative = in), mitred corners. Same order as Points.
function TownOutline.offset(dist: number): { Vector3 }
	local out = {}
	local n = #edges
	for i, p in points do
		local n1 = edges[(i - 2) % n + 1].normal
		local n2 = edges[i].normal
		table.insert(out, p + (n1 + n2) * (dist / (1 + n1:Dot(n2))))
	end
	return out
end

return TownOutline
