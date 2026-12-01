--!strict
-- World roads (WorldRoadsConfig): the road ring around the town, the zone trails, the border dressing
-- between meadow, snow and lava, and the roadside landmarks (WorldRoadsProps builds those).
-- Server only, built once at start after the town, the zones, gathering and discovery (it removes the
-- forest trees and zone props standing in its way). Nothing here is gameplay: no prompts, no remotes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cfg = require(ReplicatedStorage.Shared.Config.WorldRoadsConfig)
local WorldZonesConfig = require(ReplicatedStorage.Shared.Config.WorldZonesConfig)
local WorldDiscoveryConfig = require(ReplicatedStorage.Shared.Config.WorldDiscoveryConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local ErrandConfig = require(ReplicatedStorage.Shared.Config.ErrandConfig)
local TownProps = require(script.Parent.TownProps)
local WorldRoadsProps = require(script.Parent.WorldRoadsProps)

local part = TownProps.part
local cylinder = TownProps.cylinder
local FLAT: TownProps.PartOpts = { decor = true, collide = false }

local WorldRoadsService = {}

-- One sampled road: points on the curve (y = 0) and its half width, for clearing and spacing.
type Line = { points: { Vector3 }, half: number, id: string }

local lines: { Line } = {}
local built = false

local function v3(p: Vector2): Vector3
	return Vector3.new(p.X, 0, p.Y)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Catmull-Rom through every point (the ends are mirrored so the curve starts and ends on them).
local function sampleCurve(points: { Vector2 }, step: number): { Vector3 }
	local p: { Vector3 } = {}
	for i, q in points do
		p[i] = v3(q)
	end
	local n = #p
	local out: { Vector3 } = {}
	for i = 1, n - 1 do
		local p1, p2 = p[i], p[i + 1]
		local p0 = if i > 1 then p[i - 1] else p1 * 2 - p2
		local p3 = if i + 2 <= n then p[i + 2] else p2 * 2 - p1
		local count = math.max(1, math.ceil((p2 - p1).Magnitude / step))
		for k = 0, count - 1 do
			local t = k / count
			local t2, t3 = t * t, t * t * t
			table.insert(
				out,
				((p1 * 2) + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2 + (p1 * 3 - p0 - p2 * 3 + p3) * t3)
					* 0.5
			)
		end
	end
	table.insert(out, p[n])
	return out
end

-- Straight-ish runs of samples merged into longer pieces (fewer parts on the straights).
local function joints(samples: { Vector3 }): { Vector3 }
	local out = { samples[1] }
	local start = samples[1]
	local dir: Vector3? = nil
	local cos = math.cos(math.rad(Cfg.MergeDegrees))
	for i = 2, #samples do
		local s = samples[i]
		local d = (s - start)
		local unit = if d.Magnitude > 0.01 then d.Unit else Vector3.zAxis
		local nextOk = dir == nil or (unit:Dot(dir :: Vector3) >= cos and d.Magnitude <= Cfg.MaxSegment)
		if not nextOk then
			start = samples[i - 1]
			table.insert(out, start)
			dir = (s - start).Unit
		elseif dir == nil then
			dir = unit
		end
	end
	if out[#out] ~= samples[#samples] then
		table.insert(out, samples[#samples])
	end
	return out
end

local function distanceToLine(p: Vector3, line: Line): (number, Vector3, Vector3)
	local best, bestAt, bestDir = math.huge, line.points[1], Vector3.zAxis
	local pts = line.points
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local ab = b - a
		local len2 = ab:Dot(ab)
		local t = if len2 > 0 then math.clamp((flat(p) - a):Dot(ab) / len2, 0, 1) else 0
		local q = a + ab * t
		local d = (flat(p) - q).Magnitude
		if d < best then
			best, bestAt, bestDir = d, q, if len2 > 0 then ab.Unit else Vector3.zAxis
		end
	end
	return best, bestAt, bestDir
end

-- Nearest road (any) to p: distance to its centre line minus nothing, point, direction, the line.
local function nearestRoad(p: Vector3, id: string?): (number, Vector3, Vector3, Line?)
	local best, at, dir, which = math.huge, p, Vector3.zAxis, nil
	for _, line in lines do
		if id == nil or line.id == id then
			local d, q, u = distanceToLine(p, line)
			if d < best then
				best, at, dir, which = d, q, u, line
			end
		end
	end
	return best, at, dir, which
end

local function onAnyRoad(p: Vector3, extra: number): boolean
	for _, line in lines do
		if distanceToLine(p, line) < line.half + extra then
			return true
		end
	end
	return false
end

-- ── roads ──────────────────────────────────────────────────────────────

local function jitter(rng: Random, c: Color3, amount: number): Color3
	local d = rng:NextNumber(-amount, amount) / 255
	return Color3.new(math.clamp(c.R + d, 0, 1), math.clamp(c.G + d, 0, 1), math.clamp(c.B + d * 0.8, 0, 1))
end

-- Road pieces skip these spots (a bridge stands there instead): { at, r }.
local breaks: { { at: Vector3, r: number } } = {}

local function inBreak(p: Vector3): boolean
	for _, b in breaks do
		if (flat(p) - flat(b.at)).Magnitude < b.r then
			return true
		end
	end
	return false
end

local function edgePiece(parent: Instance, kind: string, at: Vector3, outward: Vector3, along: Vector3, rng: Random)
	local yaw = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	if kind == "Stones" then
		if rng:NextNumber() < 0.3 then
			-- a grass tuft
			local base = CFrame.lookAt(at, at + along) * CFrame.Angles(0, rng:NextNumber(-0.6, 0.6), 0)
			local green = if rng:NextNumber() < 0.5 then Color3.fromRGB(86, 128, 52) else Color3.fromRGB(122, 158, 70)
			for i = -1, 1, 2 do
				local h = rng:NextNumber(0.9, 1.5)
				part(
					parent,
					"Tuft",
					Vector3.new(0.4, h, 1.2),
					base * CFrame.new(i * 0.25, h / 2, 0) * CFrame.Angles(0, i * 0.5, 0),
					green,
					Enum.Material.Grass,
					{ decor = true, collide = false, wedge = true }
				)
			end
		else
			local s = Vector3.new(rng:NextNumber(0.9, 1.9), rng:NextNumber(0.5, 1.0), rng:NextNumber(0.8, 1.5))
			local grey = rng:NextInteger(104, 140)
			part(
				parent,
				"EdgeStone",
				s,
				CFrame.new(at + Vector3.new(0, s.Y * 0.3, 0))
					* yaw
					* CFrame.Angles(rng:NextNumber(-0.25, 0.25), 0, rng:NextNumber(-0.25, 0.25)),
				Color3.fromRGB(grey, grey - 2, grey - 8),
				Enum.Material.Slate,
				FLAT
			)
		end
	elseif kind == "SnowPoles" then
		-- mountain-pass marker poles: dark wood, a red band to find the trail in a blizzard
		local h = rng:NextNumber(6, 7.2)
		local base = CFrame.new(at) * yaw * CFrame.Angles(rng:NextNumber(-0.05, 0.05), 0, rng:NextNumber(-0.05, 0.05))
		part(
			parent,
			"SnowPole",
			Vector3.new(0.35, h, 0.35),
			base * CFrame.new(0, h / 2, 0),
			Color3.fromRGB(70, 50, 38),
			Enum.Material.Wood
		)
		part(
			parent,
			"PoleBand",
			Vector3.new(0.42, 1.3, 0.42),
			base * CFrame.new(0, h - 0.9, 0),
			Color3.fromRGB(196, 44, 38),
			Enum.Material.SmoothPlastic,
			FLAT
		)
		part(
			parent,
			"PoleSnow",
			Vector3.new(0.5, 0.25, 0.5),
			base * CFrame.new(0, h + 0.1, 0),
			Color3.fromRGB(240, 246, 252),
			Enum.Material.Snow,
			FLAT
		)
	elseif kind == "Shards" then
		local s = Vector3.new(rng:NextNumber(0.6, 1.1), rng:NextNumber(1.6, 3.2), rng:NextNumber(0.9, 1.5))
		local shard = part(
			parent,
			"Obsidian",
			s,
			CFrame.new(at + Vector3.new(0, s.Y * 0.4, 0))
				* yaw
				* CFrame.Angles(rng:NextNumber(-0.35, 0.35), 0, rng:NextNumber(-0.3, 0.3)),
			Color3.fromRGB(36, 28, 44),
			Enum.Material.SmoothPlastic,
			{ decor = true, collide = false, wedge = true }
		)
		shard.Reflectance = 0.15
		if rng:NextNumber() < 0.25 then
			part(
				parent,
				"Ember",
				Vector3.new(0.35, 0.2, 0.35),
				CFrame.new(at + outward * 0.8 + Vector3.new(0, 0.15, 0)) * yaw,
				Cfg.BorderLook.Ember,
				Enum.Material.Neon,
				FLAT
			)
		end
	elseif kind == "Moss" then
		local s = Vector3.new(rng:NextNumber(1.2, 2.2), rng:NextNumber(0.5, 0.9), rng:NextNumber(1, 1.8))
		local cf = CFrame.new(at + Vector3.new(0, s.Y * 0.35, 0)) * yaw * CFrame.Angles(rng:NextNumber(-0.2, 0.2), 0, 0)
		local g = rng:NextInteger(110, 136)
		part(parent, "OldStone", s, cf, Color3.fromRGB(g, g, g - 10), Enum.Material.Cobblestone, FLAT)
		part(
			parent,
			"Moss",
			Vector3.new(s.X * 0.8, 0.12, s.Z * 0.7),
			cf * CFrame.new(0, s.Y / 2 + 0.04, 0),
			Color3.fromRGB(88, 124, 54),
			Enum.Material.Grass,
			FLAT
		)
	end
end

-- The parts of segment a..b outside every break circle (the bridge): { {a, b} }.
local function clipToBreaks(a: Vector3, b: Vector3): { { Vector3 } }
	local pieces = { { a, b } }
	for _, br in breaks do
		local out = {}
		local c = flat(br.at)
		for _, seg in pieces do
			local p, q = seg[1], seg[2]
			local d = q - p
			local f = p - c
			local A = d:Dot(d)
			local B = 2 * f:Dot(d)
			local Cc = f:Dot(f) - br.r * br.r
			local disc = B * B - 4 * A * Cc
			if A < 1e-6 or disc <= 0 then
				table.insert(out, seg)
			else
				local sq = math.sqrt(disc)
				local t1 = (-B - sq) / (2 * A)
				local t2 = (-B + sq) / (2 * A)
				if t1 >= 1 or t2 <= 0 then
					table.insert(out, seg)
				else
					if t1 > 0 then
						table.insert(out, { p, p + d * t1 })
					end
					if t2 < 1 then
						table.insert(out, { p + d * t2, q })
					end
				end
			end
		end
		pieces = out
	end
	return pieces
end

-- Each road lies on its own thin layer so roads that meet (crossroads, gates) never flicker; pieces
-- reach down into the ground so a raised layer shows no gap underneath.
local LAYER = 0.05
local ALTERNATE = 0.015
local JOINT_DROP = 0.02

local function slab(
	parent: Instance,
	name: string,
	width: number,
	topY: number,
	cf: CFrame,
	len: number,
	color: Color3,
	material: Enum.Material
): BasePart
	local depth = topY - 0.05
	return part(
		parent,
		name,
		Vector3.new(width, depth, len),
		cf * CFrame.new(0, (0.05 + topY) / 2 - cf.Position.Y, 0),
		color,
		material,
		FLAT
	)
end

local function buildRoad(parent: Instance, road: any, line: Line, layer: number, rng: Random)
	local style: Cfg.Style = Cfg.Styles[road.Style]
	local folder = Instance.new("Model")
	folder.Name = road.Id
	folder.Parent = parent
	local half = road.Width / 2
	local js = joints(line.points)
	local top = Cfg.Top + layer * LAYER
	-- discs at the joints fill the gaps between turned pieces and round the ends
	for i, j in js do
		if not inBreak(j) and not (style.Gaps and rng:NextNumber() < (style.Gaps :: number) * 0.7) then
			local jt = top - JOINT_DROP
			cylinder(
				folder,
				"Joint",
				jt - 0.05,
				road.Width,
				CFrame.new(j.X, (jt + 0.05) / 2, j.Z),
				jitter(rng, style.Color, style.Jitter * 0.5),
				style.Material,
				FLAT
			)
		end
		local b = js[i + 1]
		if b and not (style.Gaps and rng:NextNumber() < (style.Gaps :: number)) then
			local width = road.Width
			if style.Gaps then
				width *= rng:NextNumber(0.75, 1)
			end
			for _, piece in clipToBreaks(j, b) do
				local pa, pb = piece[1], piece[2]
				local len = (pb - pa).Magnitude
				if len > 0.3 then
					local mid = (pa + pb) / 2
					-- alternate the height a little so overlapping pieces never flicker
					local y = top + (if i % 2 == 0 then ALTERNATE else 0)
					local cf = CFrame.lookAt(Vector3.new(mid.X, y, mid.Z), Vector3.new(pb.X, y, pb.Z))
					slab(folder, "Road", width, y, cf, len, jitter(rng, style.Color, style.Jitter), style.Material)
					local ruts = style.Ruts
					if ruts then
						for side = -1, 1, 2 do
							part(
								folder,
								"Rut",
								Vector3.new(ruts.Width, 0.04, len + 0.6),
								cf * CFrame.new(side * half * ruts.Offset, 0.01, 0),
								ruts.Color,
								style.Material,
								FLAT
							)
						end
					end
					local crack = style.Crack
					if crack and i % crack.Every == 0 and len > 6 then
						-- a zigzag of glowing cracks between the flagstones
						local off = rng:NextNumber(-half * 0.4, half * 0.4)
						for k = -1, 1, 2 do
							part(
								folder,
								"Crack",
								Vector3.new(0.3, 0.04, len * 0.32),
								cf * CFrame.new(off + k * 0.5, 0.01, k * len * 0.15) * CFrame.Angles(0, k * 0.45, 0),
								crack.Color,
								Enum.Material.Neon,
								FLAT
							)
						end
					end
				end
			end
		end
	end

	-- edge pieces, walking the curve
	local every = style.EdgeEvery / math.max(0.25, Cfg.Density)
	local walked, nextAt, side = 0, every * 0.5, 1
	local pts = line.points
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local seg = (b - a).Magnitude
		if seg > 0.01 then
			local dir = (b - a).Unit
			local right = Vector3.new(-dir.Z, 0, dir.X)
			while nextAt <= walked + seg do
				local at = a + dir * (nextAt - walked)
				local outward = right * side
				local spot = at + outward * (half + rng:NextNumber(0.5, 1.4)) + dir * rng:NextNumber(-1.5, 1.5)
				if not inBreak(spot) and not onAnyRoad(spot, 0.3) then
					edgePiece(folder, style.Edge, Vector3.new(spot.X, 0.1, spot.Z), outward, dir, rng)
				end
				side = -side
				nextAt += every * rng:NextNumber(0.7, 1.3)
			end
		end
		walked += seg
	end
end

-- ── milestones ─────────────────────────────────────────────────────────

local function landmarkSpots(): { Vector3 }
	local out = {}
	for _, l in Cfg.Landmarks do
		table.insert(out, l.Position)
	end
	for _, zone in WorldZonesConfig.Zones do
		table.insert(out, zone.Gate) -- no milestone inside a zone gate
	end
	return out
end

local function buildMilestones(parent: Instance, rng: Random)
	local m = Cfg.Milestone
	local spots = landmarkSpots()
	for _, road in Cfg.Roads do
		if road.Milestones then
			local line: Line? = nil
			for _, l in lines do
				if l.id == road.Id then
					line = l
				end
			end
			if line then
				local pts = line.points
				local walked, nextAt = 0, m.Spacing * 0.6
				for i = 1, #pts - 1 do
					local a, b = pts[i], pts[i + 1]
					local seg = (b - a).Magnitude
					if seg > 0.01 then
						local dir = (b - a).Unit
						local right = Vector3.new(-dir.Z, 0, dir.X) * m.Side
						while nextAt <= walked + seg do
							local at = a + dir * (nextAt - walked) + right * (line.half + m.Offset)
							local nearLandmark = false
							for _, s in spots do
								if (flat(s) - at).Magnitude < m.KeepFrom then
									nearLandmark = true
								end
							end
							if not nearLandmark and not onAnyRoad(at, 0.8) then
								-- its carved face looks back at the road
								local face = CFrame.lookAt(at, at - right)
									* CFrame.Angles(0, 0, rng:NextNumber(-0.06, 0.06))
								WorldRoadsProps.milestone(parent, face, rng)
							end
							nextAt += m.Spacing
						end
					end
					walked += seg
				end
			end
		end
	end
end

-- ── borders ────────────────────────────────────────────────────────────

-- Spots border rocks and stumps stay away from (gates, landmarks, discovery, camps, errand finds).
local keepOut: { { at: Vector3, r: number } } = {}

local function inKeepOut(p: Vector3): boolean
	for _, k in keepOut do
		if (flat(p) - flat(k.at)).Magnitude < k.r then
			return true
		end
	end
	return false
end

local function buildBorder(parent: Instance, border: any, rng: Random)
	local folder = Instance.new("Model")
	folder.Name = border.Id
	folder.Parent = parent
	local look = Cfg.BorderLook
	local snow = border.Kind == "Snow"
	local colors = if snow then look.Snow else look.Scorch
	local material = if snow then look.SnowMaterial else look.ScorchMaterial
	local min, max = border.Min, border.Max
	-- 0 at the far side, 1 at the zone side
	local function toward(x: number, z: number): number
		if border.Toward == "North" then
			return (z - min.Y) / (max.Y - min.Y)
		elseif border.Toward == "South" then
			return (max.Y - z) / (max.Y - min.Y)
		elseif border.Toward == "East" then
			return (x - min.X) / (max.X - min.X)
		end
		return (max.X - x) / (max.X - min.X)
	end
	local want = math.floor(border.Patches * Cfg.Density + 0.5)
	local placed, tries = 0, 0
	while placed < want and tries < want * 20 do
		tries += 1
		local x = rng:NextNumber(min.X, max.X)
		local z = rng:NextNumber(min.Y, max.Y)
		local u = toward(x, z)
		if rng:NextNumber() < 0.15 + 0.85 * u ^ 1.6 then
			placed += 1
			local center = Vector3.new(x, 0, z)
			local blobs = rng:NextInteger(2, 3)
			local size = 3.5 + 8 * u
			for k = 1, blobs do
				local d = rng:NextNumber(size * 0.4, size)
				local off = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * size * 0.45
				cylinder(
					folder,
					if snow then "SnowPatch" else "Scorch",
					0.05,
					d,
					CFrame.new(center + off + Vector3.new(0, 0.105 + k * 0.012, 0)),
					colors[rng:NextInteger(1, #colors)],
					material,
					FLAT
				)
			end
			if not snow and rng:NextNumber() < look.EmberShare and not onAnyRoad(center, 0.5) then
				part(
					folder,
					"Ember",
					Vector3.new(0.4, 0.18, 0.4),
					CFrame.new(center + Vector3.new(0, 0.16, 0)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0),
					look.Ember,
					Enum.Material.Neon,
					FLAT
				)
			end
		end
	end
	-- frosted rocks / charred stumps, off the roads
	local wantRocks = math.floor(border.Rocks * Cfg.Density + 0.5)
	placed, tries = 0, 0
	while placed < wantRocks and tries < wantRocks * 30 do
		tries += 1
		local x = rng:NextNumber(min.X, max.X)
		local z = rng:NextNumber(min.Y, max.Y)
		local at = Vector3.new(x, 0.1, z)
		if toward(x, z) > 0.3 and not onAnyRoad(at, 4) and not inKeepOut(at) then
			placed += 1
			if snow then
				WorldRoadsProps.frostRock(folder, at, rng)
			else
				WorldRoadsProps.charredStump(folder, at, rng)
			end
		end
	end
end

-- ── clearing ───────────────────────────────────────────────────────────

-- Things that may stand in a road's way: forest trees (TownService) and zone props (WorldZones).
local ZONE_PROPS = {
	Pine = true,
	BurntTree = true,
	Rock = true,
	RockCap = true,
	Crystal = true,
	Basalt = true,
	Vent = true,
}

local function pivotOf(inst: Instance): Vector3?
	if inst:IsA("Model") then
		return inst:GetPivot().Position
	elseif inst:IsA("BasePart") then
		return inst.Position
	end
	return nil
end

local function clearPath(extraSpots: { { at: Vector3, r: number } })
	local candidates: { Instance } = {}
	local town = workspace:FindFirstChild("Town")
	local trees = town and town:FindFirstChild("Trees")
	if trees then
		for _, t in trees:GetChildren() do
			if t.Name == "Tree" then
				table.insert(candidates, t)
			end
		end
	end
	local zones = workspace:FindFirstChild(WorldZonesConfig.FolderName)
	if zones then
		for _, zoneFolder in zones:GetChildren() do
			for _, child in zoneFolder:GetChildren() do
				if ZONE_PROPS[child.Name] or string.sub(child.Name, 1, 5) == "Patch" then
					table.insert(candidates, child)
				end
			end
		end
	end
	local removed = 0
	for _, inst in candidates do
		local pos = pivotOf(inst)
		if pos then
			-- a flat ground patch goes when any part of its disc reaches a road
			local reach = if string.sub(inst.Name, 1, 5) == "Patch" and inst:IsA("BasePart")
				then math.max(inst.Size.Y, inst.Size.Z) / 2
				else Cfg.ClearMargin
			local hit = onAnyRoad(pos, reach)
			if not hit then
				for _, s in extraSpots do
					if (flat(pos) - flat(s.at)).Magnitude < s.r then
						hit = true
						break
					end
				end
			end
			if hit then
				inst:Destroy()
				removed += 1
			end
		end
	end
	print(`[WorldRoads] cleared {removed} trees / zone props from roads and landmarks`)
end

-- ── landmarks ──────────────────────────────────────────────────────────

-- Landmarks that sit on a road (the arch, the bridge) take its direction; roadside ones face it.
local ON_ROAD = { Arch = "OldRoad", FrozenStream = "FrostTrail" }

local function landmarkFrame(name: string, def: any): CFrame
	local roadId = ON_ROAD[name]
	if roadId then
		local _, at, dir = nearestRoad(def.Position, roadId)
		return CFrame.lookAt(Vector3.new(at.X, 0.1, at.Z), Vector3.new(at.X, 0.1, at.Z) + dir)
	end
	local _, at = nearestRoad(def.Position)
	local p = Vector3.new(def.Position.X, 0.1, def.Position.Z)
	local toRoad = flat(at - p)
	if toRoad.Magnitude < 0.5 then
		return CFrame.new(p) * CFrame.Angles(0, math.rad(def.Yaw), 0)
	end
	-- front (-Z) toward the road, plus the configured extra turn
	return CFrame.lookAt(p, p + toRoad) * CFrame.Angles(0, math.rad(def.Yaw), 0)
end

-- ── start ──────────────────────────────────────────────────────────────

function WorldRoadsService.start()
	if built then
		return
	end
	built = true
	local folder = Instance.new("Folder")
	folder.Name = Cfg.FolderName
	folder:SetAttribute("PerfSweep", true) -- WorldPerf: cheap shadows / touch for the small pieces
	folder.Parent = workspace

	-- sample every road first (clearing, edges and landmarks all read them)
	for _, road in Cfg.Roads do
		table.insert(lines, { points = sampleCurve(road.Points, Cfg.Step), half = road.Width / 2, id = road.Id })
	end

	-- the bridge over the frozen stream replaces the trail there
	local streamDef = Cfg.Landmarks.FrozenStream
	local streamFrame = landmarkFrame("FrozenStream", streamDef)
	table.insert(breaks, { at = streamFrame.Position, r = WorldRoadsProps.BRIDGE_HALF })

	local spots: { { at: Vector3, r: number } } = {}
	for _, def in Cfg.Landmarks do
		table.insert(spots, { at = def.Position, r = def.Clear })
	end
	-- nothing stands right beside the zone gates (a stray boulder looked like a fallen slab)
	for _, zone in WorldZonesConfig.Zones do
		table.insert(spots, { at = zone.Gate, r = 26 })
	end
	for _, at in WorldRoadsProps.streamPath(streamFrame) do
		table.insert(spots, { at = at, r = 5 })
	end
	clearPath(spots)

	local rng = Random.new(Cfg.Seed)
	local roadsFolder = Instance.new("Folder")
	roadsFolder.Name = "Roads"
	roadsFolder.Parent = folder
	for i, road in Cfg.Roads do
		buildRoad(roadsFolder, road, lines[i], i - 1, rng)
	end

	local mileFolder = Instance.new("Folder")
	mileFolder.Name = "Milestones"
	mileFolder.Parent = folder
	buildMilestones(mileFolder, rng)

	for _, s in spots do
		table.insert(keepOut, s)
	end
	for _, place in WorldDiscoveryConfig.Places do
		table.insert(keepOut, { at = place.Center, r = 14 })
		table.insert(keepOut, { at = place.Waystone, r = 8 })
	end
	for _, list in { WorldDiscoveryConfig.Lore, WorldDiscoveryConfig.Caches, WorldDiscoveryConfig.Secrets } do
		for _, item in list :: { any } do
			if item.Position.Magnitude > 0 then
				table.insert(keepOut, { at = item.Position, r = 7 })
			end
		end
	end
	for _, camp in WildConfig.Camps do
		table.insert(keepOut, { at = camp.Position, r = 22 })
	end
	for _, find in ErrandConfig.Finds do
		table.insert(keepOut, { at = find.Position, r = 6 })
	end
	for _, border in Cfg.Borders do
		buildBorder(folder, border, rng)
	end

	local lm = Instance.new("Folder")
	lm.Name = "Landmarks"
	lm.Parent = folder
	for name, def in Cfg.Landmarks do
		local builder = (WorldRoadsProps :: any)[name]
		if builder then
			builder(lm, if name == "FrozenStream" then streamFrame else landmarkFrame(name, def), rng)
		end
	end

	local count = 0
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			count += 1
		end
	end
	print(`[WorldRoads] built {count} parts`)
end

return WorldRoadsService
