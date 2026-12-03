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

-- ===== Goal routing (Asta 3.12: story arrows pointed straight through the walls and the moat) =====
-- route(from, to) answers where an arrow should point now: the goal itself when the straight line is
-- free, else the gate (leaving or entering the town) or a corner of a ring just outside the moat.
local R = TownConfig.Route
local blockRing = TownOutline.offset(R.BlockStuds) -- the outer moat bank
local cornerRing = TownOutline.offset(R.CornerStuds) -- waypoints, a little further out
local gateIn = Vector3.new(0, 0, O.GateZ + R.GateInside)
local gateOut = Vector3.new(0, 0, O.GateZ - R.GateOutside)

local function flat(p: Vector3): Vector3
	return Vector3.new(p.X, 0, p.Z)
end

-- Does the flat segment a-b cross c-d? Strictly inside a-b, but c-d's ends count: a line through a
-- ring vertex must not slip between its two edges.
local function cross(a: Vector3, b: Vector3, c: Vector3, d: Vector3): boolean
	local r = b - a
	local q = d - c
	local den = r.X * q.Z - r.Z * q.X
	if math.abs(den) < 1e-9 then
		return false
	end
	local w = c - a
	local t = (w.X * q.Z - w.Z * q.X) / den
	local u = (w.X * r.Z - w.Z * r.X) / den
	return t > 1e-4 and t < 1 - 1e-4 and u >= -1e-6 and u <= 1 + 1e-6
end

-- Does a-b cross this ring anywhere but the gate opening (Gate.Width; the gatehouse front is wall)?
local function crossesRing(a: Vector3, b: Vector3, ring: { Vector3 }): boolean
	local n = #ring
	local half = TownConfig.Gate.Width / 2 - 1
	for i, e in edges do
		local c, d = ring[i], ring[i % n + 1]
		if e.gate then
			if cross(a, b, c, Vector3.new(half, 0, c.Z)) or cross(a, b, Vector3.new(-half, 0, d.Z), d) then
				return true
			end
		elseif cross(a, b, c, d) then
			return true
		end
	end
	return false
end

-- Is the straight line a-b blocked by the wall or the moat?
local function blocked(a: Vector3, b: Vector3): boolean
	return crossesRing(a, b, blockRing) or crossesRing(a, b, points)
end

export type Avoid = { center: Vector3, radius: number }

-- Waypoints: the corners round the moat, both sides of the gate, and a ring of points round each
-- avoided camp. Which pairs see each other depends on the camps, so it is cached per set of circles.
local wallNodes: { Vector3 } = table.clone(cornerRing)
table.insert(wallNodes, gateOut)
table.insert(wallNodes, gateIn)

-- Does the flat segment a-b pass within any of the circles?
local function throughCircle(a: Vector3, b: Vector3, circles: { Avoid }): boolean
	local ab = b - a
	local len2 = ab:Dot(ab)
	for _, circle in circles do
		local c = circle.center
		local t = if len2 > 1e-9 then math.clamp((c - a):Dot(ab) / len2, 0, 1) else 0
		if ((a + ab * t) - c).Magnitude < circle.radius then
			return true
		end
	end
	return false
end

type Graph = { nodes: { Vector3 }, sees: { { boolean } }, circles: { Avoid } }
local cache: { [string]: Graph } = {} -- per set of circles (the goal's own camp drops out of its set)
local cached = 0

local function graphFor(circles: { Avoid }): Graph
	local parts = {}
	for _, circle in circles do
		table.insert(parts, `{math.floor(circle.center.X)},{math.floor(circle.center.Z)},{circle.radius}`)
	end
	local key = table.concat(parts, ";")
	local hit = cache[key]
	if hit then
		return hit
	end
	local nodes = table.clone(wallNodes)
	for _, circle in circles do
		local wide = circle.radius * R.AvoidWiden
		for k = 0, R.AvoidPoints - 1 do
			local a = k / R.AvoidPoints * math.pi * 2
			local p = circle.center + Vector3.new(math.cos(a), 0, math.sin(a)) * wide
			if not TownOutline.contains(p) and TownOutline.distance(p) > R.CornerStuds then -- no squeezing past the moat
				table.insert(nodes, p)
			end
		end
	end
	local sees: { { boolean } } = {}
	for i, a in nodes do
		sees[i] = {}
		for j, b in nodes do
			if j < i then
				sees[i][j] = sees[j][i]
			else
				sees[i][j] = i ~= j and not blocked(a, b) and not throughCircle(a, b, circles)
			end
		end
	end
	local graph = { nodes = nodes, sees = sees, circles = circles }
	if cached >= 8 then -- a handful of goals at a time; start over rather than grow
		table.clear(cache)
		cached = 0
	end
	cache[key] = graph
	cached += 1
	return graph
end

-- Where an arrow at `fromWorld` should point on the way to `toWorld`: the goal itself when the straight
-- line is free, else the first waypoint of the shortest way round the town walls (through the gate)
-- and round the `avoid` circles (other camps, Asta 3.12: the Tower arrow led a level-3 hero through
-- the Spitter Bog at night). A circle holding the goal, or you, doesn't count. A few calls a second.
-- Circles for route() round wild camps: each holds the camp's whole square leash box (half size
-- halfSize; creatures only target a player inside it) plus Route.CampMargin. Only camps within
-- Route.AvoidWithin of the town: the far zone camps are where the story leads anyway.
function TownOutline.campCircles(camps: { { Position: Vector3 } }, halfSize: number): { Avoid }
	local circles: { Avoid } = {}
	for _, camp in camps do
		if camp.Position.Magnitude < R.AvoidWithin then
			table.insert(circles, { center = camp.Position, radius = halfSize * math.sqrt(2) + R.CampMargin })
		end
	end
	return circles
end

function TownOutline.route(fromWorld: Vector3, toWorld: Vector3, avoid: { Avoid }?): Vector3
	local from, to = flat(fromWorld), flat(toWorld)
	local circles: { Avoid } = {}
	for _, circle in avoid or {} do
		local c = flat(circle.center)
		if (to - c).Magnitude > circle.radius and (from - c).Magnitude > circle.radius then
			table.insert(circles, { center = c, radius = circle.radius })
		end
	end
	if not blocked(from, to) and not throughCircle(from, to, circles) then
		return toWorld
	end
	local graph = graphFor(circles)
	local nodes, sees = graph.nodes, graph.sees
	local n = #nodes
	local dist: { number } = {}
	local first: { number } = {} -- the first waypoint on the best way to each node
	local done: { boolean } = {}
	local toSees: { boolean } = {}
	for i, p in nodes do
		toSees[i] = not blocked(p, to) and not throughCircle(p, to, circles)
		local d = (p - from).Magnitude
		-- a waypoint you are standing on is passed: never point back at it
		if d > R.ReachStuds and not blocked(from, p) and not throughCircle(from, p, circles) then
			dist[i], first[i] = d, i
		else
			dist[i] = math.huge
		end
	end
	local best, bestFirst = math.huge, 0
	for _ = 1, n do
		local u, du = 0, math.huge
		for i = 1, n do
			if not done[i] and dist[i] < du then
				u, du = i, dist[i]
			end
		end
		if u == 0 or du >= best then
			break
		end
		done[u] = true
		if toSees[u] and du + (nodes[u] - to).Magnitude < best then
			best, bestFirst = du + (nodes[u] - to).Magnitude, first[u]
		end
		for v = 1, n do
			if not done[v] and sees[u][v] then
				local dv = du + (nodes[u] - nodes[v]).Magnitude
				if dv < dist[v] then
					dist[v], first[v] = dv, first[u]
				end
			end
		end
	end
	if bestFirst == 0 then
		-- no way round the camps: at least keep to the walls' way round
		return if #circles > 0 then TownOutline.route(fromWorld, toWorld, nil) else toWorld
	end
	local p = nodes[bestFirst]
	return Vector3.new(p.X, toWorld.Y, p.Z)
end

return TownOutline
