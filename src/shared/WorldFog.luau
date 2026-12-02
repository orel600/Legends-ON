--!strict
-- Fog of war maths (WorldFogConfig), shared by the server (what you have seen, saved) and the world
-- map (what to cover). Pure, unit tested with Lune (tests/specs/worldfog.spec.luau).
--   * The world map's sheet (UiConfig.WorldMap.Min..Max) is cut into square cells, row by row
--     from the top-left (Min). Cell i = row * Cols + col + 1.
--   * "Seen" is a set of cells: { [number]: true }. Saved and sent as a short text, 6 cells a letter.
--   * Regions (the meadow and every world zone) list their cells, for "x% mapped".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local WorldFogConfig = require(ReplicatedStorage.Shared.Config.WorldFogConfig)
local WorldZonesConfig = require(ReplicatedStorage.Shared.Config.WorldZonesConfig)
local TownOutline = require(ReplicatedStorage.Shared.TownOutline)

local WorldFog = {}

local CELL = WorldFogConfig.Cell
local MIN: Vector2 = UiConfig.WorldMap.Min
local MAX: Vector2 = UiConfig.WorldMap.Max

WorldFog.Cell = CELL
WorldFog.Min = MIN
WorldFog.Cols = math.ceil((MAX.X - MIN.X) / CELL)
WorldFog.Rows = math.ceil((MAX.Y - MIN.Y) / CELL)
WorldFog.Count = WorldFog.Cols * WorldFog.Rows

export type Seen = { [number]: boolean }
export type Region = { id: string, name: string, cells: { number } }

-- Cell index at world x/z, or nil off the sheet.
function WorldFog.index(x: number, z: number): number?
	local col = math.floor((x - MIN.X) / CELL)
	local row = math.floor((z - MIN.Y) / CELL)
	if col < 0 or row < 0 or col >= WorldFog.Cols or row >= WorldFog.Rows then
		return nil
	end
	return row * WorldFog.Cols + col + 1
end

-- Column and row (0-based) of a cell.
function WorldFog.colRow(i: number): (number, number)
	return (i - 1) % WorldFog.Cols, (i - 1) // WorldFog.Cols
end

-- World x/z of a cell's centre.
function WorldFog.centre(i: number): Vector2
	local col, row = WorldFog.colRow(i)
	return Vector2.new(MIN.X + (col + 0.5) * CELL, MIN.Y + (row + 0.5) * CELL)
end

-- Every cell whose centre is within `radius` studs of x/z.
function WorldFog.near(x: number, z: number, radius: number): { number }
	local out: { number } = {}
	local c0 = math.max(0, math.floor((x - radius - MIN.X) / CELL))
	local c1 = math.min(WorldFog.Cols - 1, math.floor((x + radius - MIN.X) / CELL))
	local r0 = math.max(0, math.floor((z - radius - MIN.Y) / CELL))
	local r1 = math.min(WorldFog.Rows - 1, math.floor((z + radius - MIN.Y) / CELL))
	local r2 = radius * radius
	for row = r0, r1 do
		local cz = MIN.Y + (row + 0.5) * CELL - z
		for col = c0, c1 do
			local cx = MIN.X + (col + 0.5) * CELL - x
			if cx * cx + cz * cz <= r2 then
				table.insert(out, row * WorldFog.Cols + col + 1)
			end
		end
	end
	return out
end

-- Cells whose centre lies inside the x/z box (Min..Max corners), appended to `out`.
local function cellsIn(min: Vector2, max: Vector2, out: { number }, has: { [number]: boolean })
	for i = 1, WorldFog.Count do
		local c = WorldFog.centre(i)
		if not has[i] and c.X >= min.X and c.X <= max.X and c.Y >= min.Y and c.Y <= max.Y then
			has[i] = true
			table.insert(out, i)
		end
	end
end

-- The town (its wall's box + a margin): mapped from the start.
local openCells: { number } = {}
do
	local lo = Vector2.new(math.huge, math.huge)
	local hi = Vector2.new(-math.huge, -math.huge)
	for _, edge in TownOutline.Edges do
		lo = Vector2.new(math.min(lo.X, edge.a.X), math.min(lo.Y, edge.a.Z))
		hi = Vector2.new(math.max(hi.X, edge.a.X), math.max(hi.Y, edge.a.Z))
	end
	local m = Vector2.new(WorldFogConfig.OpenMargin, WorldFogConfig.OpenMargin)
	cellsIn(lo - m, hi + m, openCells, {})
end
WorldFog.OpenCells = openCells

-- Regions for "x% mapped": the meadow (grass square + the strip south of the gate) and every world
-- zone. A cell belongs to the first region that holds its centre.
local regions: { Region } = {}
do
	local taken: { [number]: boolean } = {}
	for _, zone in WorldZonesConfig.Zones do
		local cells: { number } = {}
		cellsIn(zone.Min, zone.Max, cells, taken)
		table.insert(regions, { id = zone.Id, name = zone.Name, cells = cells })
	end
	local half = TownConfig.MeadowHalfSize
	local south = TownConfig.Ground.South
	local meadow: { number } = {}
	cellsIn(Vector2.new(-half, -half), Vector2.new(half, half), meadow, taken)
	cellsIn(south.Center - south.Size / 2, south.Center + south.Size / 2, meadow, taken)
	table.insert(regions, { id = "Meadow", name = UiConfig.WorldMap.Text.Zones.Meadow, cells = meadow })
end
WorldFog.Regions = regions
local regionOf: { [number]: Region } = {}
for _, region in regions do
	for _, i in region.cells do
		regionOf[i] = region
	end
end

-- Share (0..1) of a region's cells you have seen.
function WorldFog.share(region: Region, seen: Seen): number
	if #region.cells == 0 then
		return 1
	end
	local n = 0
	for _, i in region.cells do
		if seen[i] then
			n += 1
		end
	end
	return n / #region.cells
end

-- Share (0..1) of all regions' cells (the whole land) you have seen.
function WorldFog.total(seen: Seen): number
	local n, all = 0, 0
	for _, region in regions do
		all += #region.cells
		for _, i in region.cells do
			if seen[i] then
				n += 1
			end
		end
	end
	return if all > 0 then n / all else 1
end

-- The region at world x/z (by cell), or nil.
function WorldFog.regionAt(x: number, z: number): Region?
	local i = WorldFog.index(x, z)
	return if i then regionOf[i] else nil
end

-- Text form: the grid's shape, then 6 cells per letter (URL-safe base64 letters).
local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local VALUE: { [string]: number } = {}
for k = 1, #ALPHABET do
	VALUE[string.sub(ALPHABET, k, k)] = k - 1
end

-- Saves start with the grid's shape ("23x26:"); a save from another grid (Cell or the sheet changed)
-- would land on the wrong cells, so it loads as nothing seen instead.
local PREFIX = `{WorldFog.Cols}x{WorldFog.Rows}:`

function WorldFog.encode(seen: Seen): string
	local out = table.create(math.ceil(WorldFog.Count / 6))
	table.insert(out, PREFIX)
	for start = 1, WorldFog.Count, 6 do
		local v = 0
		for bit = 0, 5 do
			if seen[start + bit] then
				v += 2 ^ bit
			end
		end
		table.insert(out, string.sub(ALPHABET, v + 1, v + 1))
	end
	return table.concat(out)
end

-- Bad letters and anything past the grid are ignored.
function WorldFog.decode(text: any): Seen
	local seen: Seen = {}
	if type(text) ~= "string" or string.sub(text, 1, #PREFIX) ~= PREFIX then
		return seen
	end
	text = string.sub(text, #PREFIX + 1)
	for k = 1, math.min(#text, math.ceil(WorldFog.Count / 6)) do
		local v = VALUE[string.sub(text, k, k)]
		if v then
			for bit = 0, 5 do
				local i = (k - 1) * 6 + bit + 1
				if i <= WorldFog.Count and (v // 2 ^ bit) % 2 == 1 then
					seen[i] = true
				end
			end
		end
	end
	return seen
end

return WorldFog
