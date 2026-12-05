--!strict
-- Full world map (Nir 1.12): a parchment map of the whole open world in a Heroes-style window.
--   Opens from Menu > Map (phones), the Map button or M (PC), or a tap on the compass strip.
--   Drawn once from the configs: zones (WorldZonesConfig), the meadow and the town wall
--   (TownConfig / TownOutline), roads (WorldRoadsConfig), monster lairs (WildConfig.Camps),
--   waystones (WorldDiscoveryConfig). Live while open: you (arrow = where the camera looks), your
--   party, the quest goal (TownMap.goal), the bounty camp / hunter, town buildings and an awake
--   world boss (tagged landmarks), waystones you have found.
--   Fog of war (Rill 3, 2.12): land you have not walked yet is covered in blank, browned parchment
--   (cells from the server's FogSeen attribute, shared WorldFog), fading out at its edge; lairs,
--   waystones and gather spots under it stay hidden. The side shows how much you have mapped.
--   Up = the compass's N (-Z), right = E (+X). Zoom with + / -, a pinch, and drag to move.
-- Numbers and colours: UiConfig.WorldMap.
--
-- How the drawing scales: every piece sits on a "board" in scale units (0..1 of the drawn world),
-- and the board keeps the world's aspect, so a road piece of L studs is L / world width of the
-- board's width at any zoom. Zoom only resizes the board; nothing is rebuilt.

local ContextActionService = game:GetService("ContextActionService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local WorldDiscoveryConfig = require(ReplicatedStorage.Shared.Config.WorldDiscoveryConfig)
local WorldRoadsConfig = require(ReplicatedStorage.Shared.Config.WorldRoadsConfig)
local WorldZonesConfig = require(ReplicatedStorage.Shared.Config.WorldZonesConfig)
local TownOutline = require(ReplicatedStorage.Shared.TownOutline)
local WorldFog = require(ReplicatedStorage.Shared.WorldFog)
local WorldMapLayout = require(ReplicatedStorage.Shared.WorldMapLayout)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local MusicDirector = require(script.Parent.MusicDirector)
local TownMap = require(script.Parent.TownMap)
local UiKit = require(script.Parent.UiKit)

local Config = UiConfig.WorldMap
local Colors = Config.Colors
local Text = Config.Text
local Theme = UiConfig.Theme
local KindColors = UiConfig.Map.KindColors

local MIN = WorldMapLayout.Min
local SPAN = WorldMapLayout.Span -- studs across (x) and down (z)

-- Tagged landmark kinds drawn as small dots (camps, regions and waystones come from the configs).
local DOT_KINDS: { [string]: boolean } =
	{ Forge = true, Trainer = true, Shop = true, Gather = true, Quest = true, Portal = true, Gate = true }

local player = Players.LocalPlayer

local WorldMap = {}

local function noop() end
WorldMap.open = noop
WorldMap.close = noop
WorldMap.toggle = noop

-- World x/z -> board scale (0..1, top-left = Min).
local uv = WorldMapLayout.uv

local function at(x: number, z: number): UDim2
	local p = uv(x, z)
	return UDim2.fromScale(p.X, p.Y)
end

local function frame(parent: Instance, color: Color3, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

-- An x/z box (Min..Max corners) as a frame.
local function box(parent: Instance, min: Vector2, max: Vector2, color: Color3, transparency: number, z: number): Frame
	local f = frame(parent, color, transparency)
	local a = uv(min.X, min.Y)
	local b = uv(max.X, max.Y)
	f.Position = UDim2.fromScale(a.X, a.Y)
	f.Size = UDim2.fromScale(b.X - a.X, b.Y - a.Y)
	f.ZIndex = z
	return f
end

-- A straight ink line between two world points, `thickness` px wide at every zoom.
local function line(
	parent: Instance,
	a: Vector2,
	b: Vector2,
	thickness: number,
	color: Color3,
	z: number,
	transparency: number?
): Frame
	local d = b - a
	local mid = (a + b) / 2
	local f = frame(parent, color, transparency)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = at(mid.X, mid.Y)
	-- + thickness px so joints overlap (no gaps at bends)
	f.Size = UDim2.new(d.Magnitude / SPAN.X, thickness, 0, thickness)
	f.Rotation = math.deg(math.atan2(d.Y, d.X))
	f.ZIndex = z
	return f
end

local function ink(parent: Instance, text: string, size: number, color: Color3, z: number): TextLabel
	local label = UiKit.label(parent, text, size, Theme.BodyFont)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Size = UDim2.fromOffset(WorldMapLayout.LabelWidth, size + 6)
	label.TextColor3 = color
	label.TextStrokeColor3 = Colors.Paper
	label.TextStrokeTransparency = 0.15
	label.ZIndex = z
	return label
end

-- A round marker (waystone, quest, ally) with a rim.
local function disc(parent: Instance, size: number, color: Color3, rim: Color3, z: number): Frame
	local f = frame(parent, color)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(size, size)
	f.ZIndex = z
	UiKit.corner(f, size)
	UiKit.stroke(f, rim, 0, 2)
	return f
end

-- Catmull-Rom through every point (same curve as WorldRoadsService, so the map matches the ground).
local function curve(points: { Vector2 }, step: number): { Vector2 }
	local n = #points
	local out: { Vector2 } = {}
	for i = 1, n - 1 do
		local p1, p2 = points[i], points[i + 1]
		local p0 = if i > 1 then points[i - 1] else p1 * 2 - p2
		local p3 = if i + 2 <= n then points[i + 2] else p2 * 2 - p1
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
	table.insert(out, points[n])
	return out
end

local function commaSet(attr: string): { [string]: boolean }
	local out: { [string]: boolean } = {}
	local value = player:GetAttribute(attr)
	if type(value) == "string" then
		for id in string.gmatch(value, "[^,]+") do
			out[id] = true
		end
	end
	return out
end

-- Where the current hunter's bounty sends you: its camp, or the hunter once the goal is met.
local function bountyGoal(): Vector3?
	local raw = player:GetAttribute("Bounty")
	if type(raw) ~= "string" or raw == "" then
		return nil
	end
	local parts = string.split(raw, "|")
	local progress, goal = tonumber(parts[2]), tonumber(parts[3])
	if progress and goal and progress >= goal then
		return WildConfig.Hunter.Position
	end
	for _, bounty in WildConfig.Bounties do
		if bounty.Text == parts[1] and bounty.Camp then
			for _, camp in WildConfig.Camps do
				if camp.Id == bounty.Camp then
					return camp.Position
				end
			end
		end
	end
	return nil
end

local function zoneName(zone: any): string?
	local world = WorldZones.get(zone)
	if world then
		return world.Name
	end
	return if type(zone) == "string" then Text.Zones[zone] else nil
end

local function positionOf(instance: Instance): Vector3?
	if instance:IsA("BasePart") then
		return instance.Position
	elseif instance:IsA("Model") then
		return instance:GetPivot().Position
	end
	return nil
end

---------------------------------------------------------------------------------------------------
-- The static drawing (built once, the first time the map opens).

-- A label on the board. priority: lower wins when two overlap (WorldMapLayout.declutter).
type Labelled = { label: TextLabel, minZoom: number, priority: number }

local function drawWorld(board: Frame): { { item: GuiObject, x: number, z: number } }
	local gems: { { item: GuiObject, x: number, z: number } } = {}
	-- Faint grid, like a surveyor's sheet.
	local every = Config.GridEvery
	local x = math.ceil(MIN.X / every) * every
	while x < MIN.X + SPAN.X do
		line(board, Vector2.new(x, MIN.Y), Vector2.new(x, MIN.Y + SPAN.Y), 1, Colors.InkSoft, 1, 0.82)
		x += every
	end
	local z = math.ceil(MIN.Y / every) * every
	while z < MIN.Y + SPAN.Y do
		line(board, Vector2.new(MIN.X, z), Vector2.new(MIN.X + SPAN.X, z), 1, Colors.InkSoft, 1, 0.82)
		z += every
	end

	-- The meadow (grass square + the strip south of the gate).
	local half = TownConfig.MeadowHalfSize
	local meadow = box(board, Vector2.new(-half, -half), Vector2.new(half, half), Colors.Meadow, 0.35, 2)
	UiKit.stroke(meadow, Colors.InkSoft, 0.3, 2)
	local south = TownConfig.Ground.South
	box(board, south.Center - south.Size / 2, south.Center + south.Size / 2, Colors.Meadow, 0.35, 2)

	-- World zones: tinted ground, ink border, the name in big letters.
	for _, zone in WorldZonesConfig.Zones do
		local tint = Colors.Paper:Lerp(zone.Ground.Color, Config.ZoneTint)
		local f = box(board, zone.Min, zone.Max, tint, 0.1, 2)
		UiKit.stroke(f, Colors.Ink, 0.15, 2)
	end

	-- The town: filled with thin strips (scanlines through the wall outline), then the wall itself.
	local edges = TownOutline.Edges
	local zMin, zMax = math.huge, -math.huge
	for _, edge in edges do
		zMin = math.min(zMin, edge.a.Z)
		zMax = math.max(zMax, edge.a.Z)
	end
	local strips = Config.TownStrips
	local stripH = (zMax - zMin) / strips
	for i = 0, strips - 1 do
		local zc = zMin + (i + 0.5) * stripH
		local xs: { number } = {}
		for _, edge in edges do
			local a, b = edge.a, edge.b
			if (a.Z <= zc and b.Z > zc) or (b.Z <= zc and a.Z > zc) then
				table.insert(xs, a.X + (zc - a.Z) / (b.Z - a.Z) * (b.X - a.X))
			end
		end
		table.sort(xs)
		for k = 1, #xs - 1, 2 do
			-- a hair taller than the strip so neighbours overlap (no seams)
			box(
				board,
				Vector2.new(xs[k], zc - stripH * 0.6),
				Vector2.new(xs[k + 1], zc + stripH * 0.6),
				Colors.Town,
				0,
				3
			)
		end
	end
	for _, edge in edges do
		if not edge.gate then
			line(board, Vector2.new(edge.a.X, edge.a.Z), Vector2.new(edge.b.X, edge.b.Z), 3, Colors.Wall, 5)
		end
	end

	-- Roads.
	for _, road in WorldRoadsConfig.Roads do
		local color = Colors.Roads[road.Style] or Colors.Roads.Dirt
		local thick = Config.RoadThickness[road.Style] or 3
		local points = curve(road.Points, Config.RoadStep)
		for i = 1, #points - 1 do
			line(board, points[i], points[i + 1], thick, color, 4)
		end
	end

	-- Monster lairs: a red diamond and the camp's name.
	for _, camp in WildConfig.Camps do
		local p = camp.Position
		local gem = frame(board, Colors.Lair)
		gem.AnchorPoint = Vector2.new(0.5, 0.5)
		gem.Size = UDim2.fromOffset(12, 12)
		gem.Rotation = 45
		gem.Position = at(p.X, p.Z)
		gem.ZIndex = 6
		UiKit.stroke(gem, Colors.Ink, 0, 1.5)
		table.insert(gems, { item = gem, x = p.X, z = p.Z })
	end
	return gems
end

---------------------------------------------------------------------------------------------------

function WorldMap.start()
	local gui = UiKit.screen("WorldMap", 23) -- above the HUD and the Book (22), under Settings (25)
	local compact = UiKit.compact()

	-- PC: a Map button right of Gear (row 2), and M. Phones: Menu > Map, or tap the compass.
	local openButton = UiKit.button(gui, Text.Button, UDim2.fromOffset(90, 44), UDim2.fromOffset(518, 112))
	openButton.Name = "OpenMap"
	openButton.Visible = not compact

	local setOpen: (boolean) -> ()
	local panel = UiKit.window(
		gui,
		-- minus room for the close gem that sits on the top-right corner (phones cut it off, 2.12)
		UDim2.new(Config.ScreenShare.X, -Config.CloseRoom, Config.ScreenShare.Y, 0),
		UDim2.fromScale(0.5, 0.5),
		Vector2.new(0.5, 0.5),
		{
			title = Text.Title,
			onClose = function()
				setOpen(false)
			end,
			gem = Theme.Sapphire,
			fit = false,
			blur = true,
		}
	)
	panel.Visible = false
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Config.MaxSize
	cap.Parent = panel

	local side = if compact then Config.CompactSideWidth else Config.SideWidth

	-- The sheet: a parchment well you can drag around in.
	local sheet = Instance.new("ScrollingFrame")
	sheet.Name = "Sheet"
	sheet.Position = UDim2.fromOffset(14, 24)
	sheet.Size = UDim2.new(1, -(side + 34), 1, -38)
	sheet.BackgroundColor3 = Colors.PaperEdge
	sheet.BorderSizePixel = 0
	sheet.ScrollBarThickness = if compact then 0 else 6
	sheet.ScrollBarImageColor3 = Theme.Bronze
	sheet.ScrollingDirection = Enum.ScrollingDirection.XY
	sheet.ElasticBehavior = Enum.ElasticBehavior.Never
	sheet.CanvasSize = UDim2.new()
	UiKit.corner(sheet, 4)
	UiKit.stroke(sheet, Theme.Bronze, 0, 2)
	sheet.Parent = panel

	local board = frame(sheet, Colors.Paper)
	board.Name = "Board"
	board.ClipsDescendants = false
	UiKit.shade(board, 0.9)

	-- Right column.
	local column = Instance.new("Frame")
	column.Name = "Side"
	column.BackgroundTransparency = 1
	column.AnchorPoint = Vector2.new(1, 0)
	column.Position = UDim2.new(1, -14, 0, 24)
	column.Size = UDim2.new(0, side, 1, -38)
	column.Parent = panel

	local hereTitle = UiKit.label(column, Text.Here, 13, Theme.BodyFont)
	hereTitle.Size = UDim2.new(1, 0, 0, 16)
	hereTitle.TextColor3 = Theme.MutedText
	local hereName = UiKit.label(column, "", if compact then 16 else 18)
	hereName.Size = UDim2.new(1, 0, 0, 24)
	hereName.Position = UDim2.fromOffset(0, 16)
	hereName.TextColor3 = Theme.Gold
	hereName.TextScaled = true
	local hereSize = Instance.new("UITextSizeConstraint")
	hereSize.MaxTextSize = if compact then 16 else 18
	hereSize.Parent = hereName

	local buttonY = 46
	local bw = (side - 12) / 3
	local zoomOut = UiKit.button(column, "-", UDim2.fromOffset(bw, 38), UDim2.fromOffset(0, buttonY))
	zoomOut.TextSize = 24
	local zoomIn = UiKit.button(column, "+", UDim2.fromOffset(bw, 38), UDim2.fromOffset(bw + 6, buttonY))
	zoomIn.TextSize = 24
	local center =
		UiKit.button(column, Text.Center, UDim2.fromOffset(bw, 38), UDim2.fromOffset(2 * (bw + 6), buttonY), "Gold")
	center.TextSize = 16

	-- Legend (an inset well under the buttons).
	local legend = Instance.new("Frame")
	legend.Name = "Legend"
	legend.Position = UDim2.fromOffset(0, buttonY + 48)
	-- legend row height (phones: the side column is short; 15 keeps the 7 rows inside it, Studio 2.12)
	local row = if compact then 15 else 22
	legend.Size = UDim2.new(1, 0, 0, #Text.Legend * row + 10)
	UiKit.inset(legend)
	legend.Parent = column
	local legendColors: { [string]: Color3 } = {
		You = Colors.You,
		Quest = Colors.Quest,
		Lair = Colors.Lair,
		Waystone = Colors.Waystone,
		WaystoneOff = Colors.WaystoneOff,
		Treasure = Colors.Treasure,
		Fog = Colors.Fog,
	}
	for index, entry in Text.Legend do
		local y = 5 + (index - 1) * row + row / 2
		local icon = frame(legend, legendColors[entry.Kind] or Colors.Ink)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromOffset(16, y)
		icon.Size = UDim2.fromOffset(11, 11)
		if entry.Kind == "Lair" then
			icon.Rotation = 45
		elseif entry.Kind ~= "Fog" then
			UiKit.corner(icon, 11)
		end
		if entry.Kind == "Treasure" then
			local q = UiKit.label(icon, "?", 10)
			q:SetAttribute("KeepFont", true)
			q.Font = Enum.Font.GothamBlack
			q.TextColor3 = Colors.Ink
			q.TextStrokeTransparency = 1
		end
		UiKit.stroke(icon, Theme.Parchment, 0.2, 1)
		local t = UiKit.label(legend, entry.Text, 13, Theme.BodyFont)
		t.AnchorPoint = Vector2.new(0, 0.5)
		t.Position = UDim2.fromOffset(30, y)
		t.Size = UDim2.new(1, -34, 0, math.min(18, row))
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.TextScaled = true
		local tc = Instance.new("UITextSizeConstraint")
		tc.MaxTextSize = 13
		tc.Parent = t
	end

	local found = UiKit.label(column, "", 13, Theme.BodyFont)
	found.Position = UDim2.fromOffset(0, buttonY + 48 + #Text.Legend * row + 16)
	found.Size = UDim2.new(1, 0, 0, 18)
	found.TextColor3 = Theme.MutedText
	found.TextScaled = true -- waystones + treasures on one line (phones: the side column is narrow)
	local foundSize = Instance.new("UITextSizeConstraint")
	foundSize.MaxTextSize = 13
	foundSize.Parent = found
	local mapped = UiKit.label(column, "", 13, Theme.BodyFont)
	mapped.Position = UDim2.fromOffset(0, buttonY + 48 + #Text.Legend * row + 36)
	mapped.Size = UDim2.new(1, 0, 0, 18)
	mapped.TextColor3 = Theme.Gold
	mapped.TextScaled = true
	local mappedSize = Instance.new("UITextSizeConstraint")
	mappedSize.MaxTextSize = 13
	mappedSize.Parent = mapped

	-- Board pieces --------------------------------------------------------------------------------
	local labels: { Labelled } = {}
	local built = false

	-- Fog of war: the cells you have seen, and the grid cell under each lair / waystone name.
	local seen: WorldFog.Seen = WorldFog.decode(player:GetAttribute("FogSeen"))
	local fogDirty = true -- redraw the fog next time the map shows
	local cellOf: { [TextLabel]: number } = {}
	local fogLayer = frame(board, Colors.Fog, 1)
	fogLayer.Name = "Fog"
	fogLayer.Size = UDim2.fromScale(1, 1)
	fogLayer.ZIndex = 9 -- over the land, lairs and waystones; under names (10) and live markers
	fogLayer.ClipsDescendants = true -- the grid runs a little past the sheet's edge
	local fogPieces: { Frame } = {}

	local function fogged(x: number, z: number): boolean
		local i = WorldFog.index(x, z)
		return i ~= nil and not seen[i]
	end

	-- Each fog cell's shade comes from its distance (studs) to the nearest land you have seen, so
	-- the edge fades out in FogFade steps with rounded corners. Pieces are runs of same-shade cells
	-- per row, laid out in whole pixels that share their edges exactly (no gaps, no overlaps:
	-- Studio 2.12 showed 1px seams with scale sizes).
	local fade = Config.FogFade
	local cols, rows = WorldFog.Cols, WorldFog.Rows
	local sub = WorldFog.Cell -- studs per piece side
	local band = Config.FogBand -- studs per fade step
	type Run = { row: number, from: number, to: number, piece: Frame, deep: boolean }
	local runs: { Run } = {}
	local dist: { number } = table.create(WorldFog.Count, 0)

	-- Distance (in cells, centre to centre) from every cell to the nearest seen one: a two-pass
	-- chamfer sweep, a few thousand steps (cheap enough to redo whenever the fog changes).
	local DIAG = math.sqrt(2)
	local FAR = 1e6
	local function sweep()
		for i = 1, WorldFog.Count do
			dist[i] = if seen[i] then 0 else FAR
		end
		local function relax(i: number, j: number, cost: number)
			local v = dist[j] + cost
			if v < dist[i] then
				dist[i] = v
			end
		end
		for r = 0, rows - 1 do
			for c = 0, cols - 1 do
				local i = r * cols + c + 1
				if c > 0 then
					relax(i, i - 1, 1)
				end
				if r > 0 then
					relax(i, i - cols, 1)
					if c > 0 then
						relax(i, i - cols - 1, DIAG)
					end
					if c < cols - 1 then
						relax(i, i - cols + 1, DIAG)
					end
				end
			end
		end
		for r = rows - 1, 0, -1 do
			for c = cols - 1, 0, -1 do
				local i = r * cols + c + 1
				if c < cols - 1 then
					relax(i, i + 1, 1)
				end
				if r < rows - 1 then
					relax(i, i + cols, 1)
					if c < cols - 1 then
						relax(i, i + cols + 1, DIAG)
					end
					if c > 0 then
						relax(i, i + cols - 1, DIAG)
					end
				end
			end
		end
	end

	-- Shade step of a cell: 0 = clear, 1..#fade = fading, #fade + 1 = deep fog.
	local function shade(c: number, r: number): number
		local d = dist[r * cols + c + 1]
		if d <= 0 then
			return 0
		end
		return math.min(#fade + 1, math.floor((d * sub - sub / 2) / band) + 1)
	end

	-- Places every run in whole pixels for the board's size now (after a redraw or a zoom).
	local function layoutFog()
		local width = board.Size.X.Offset
		if width <= 0 then
			return
		end
		local perStud = width / SPAN.X
		local function px(stud: number): number
			return math.floor(stud * perStud + 0.5)
		end
		for _, run in runs do
			local x0, x1 = px(run.from * sub), px(run.to * sub)
			local y0, y1 = px(run.row * sub), px((run.row + 1) * sub)
			run.piece.Position = UDim2.fromOffset(x0, y0)
			-- deep fog also covers a pixel of its neighbours (hides any rounding seam; it is near
			-- opaque, so the overlap does not show)
			local pad = if run.deep then 1 else 0
			run.piece.Size = UDim2.fromOffset(x1 - x0 + pad, y1 - y0 + pad)
		end
	end

	-- Hidden under fog: lair diamonds and waystone dots (the names go through cellOf + declutter).
	local fogHidden: { { item: GuiObject, cell: number } } = {}

	local function drawFog()
		fogDirty = false
		table.clear(runs)
		sweep()
		local used = 0
		for sr = 0, rows - 1 do
			local sc = 0
			while sc < cols do
				local step = shade(sc, sr)
				local first = sc
				sc += 1
				while sc < cols and shade(sc, sr) == step do
					sc += 1
				end
				if step > 0 then
					used += 1
					local piece = fogPieces[used]
					if not piece then
						piece = frame(fogLayer, Colors.Fog)
						piece.ZIndex = 9
						fogPieces[used] = piece
					end
					piece.BackgroundTransparency = if step > #fade then Config.FogDeep else fade[step]
					piece.Visible = true
					table.insert(runs, { row = sr, from = first, to = sc, piece = piece, deep = step > #fade })
				end
			end
		end
		for i = used + 1, #fogPieces do
			fogPieces[i].Visible = false
		end
		layoutFog()
		for _, entry in fogHidden do
			entry.item.Visible = seen[entry.cell] == true
		end
		print(`[WorldMap] fog redrawn: {used} pieces`)
	end

	player:GetAttributeChangedSignal("FogSeen"):Connect(function()
		seen = WorldFog.decode(player:GetAttribute("FogSeen"))
		fogDirty = true
	end)

	-- Waystones (look changes when you find one).
	type Stone = { id: string, dot: Frame, name: TextLabel }
	local stones: { Stone } = {}
	-- Hidden treasures (Rill 4): "?" once the fog there is gone, a check mark once looted.
	type Treasure = { id: string, dot: Frame, glyph: TextLabel }
	local treasures: { Treasure } = {}

	-- Live markers (reused).
	local you = UiKit.label(board, "▲", 22)
	you.Name = "You"
	you:SetAttribute("KeepFont", true)
	you.Font = Enum.Font.SourceSansBold
	you.AnchorPoint = Vector2.new(0.5, 0.5)
	you.Size = UDim2.fromOffset(22, 22)
	you.TextColor3 = Colors.You
	you.TextStrokeColor3 = Color3.new(1, 1, 1)
	you.TextStrokeTransparency = 0
	you.ZIndex = 20
	local youRing = disc(board, 30, Colors.You, Colors.You, 19)
	youRing.BackgroundTransparency = 0.8

	-- Labels that want to show (zoom / marker state); declutter() decides which really do.
	local want: { [TextLabel]: boolean } = {}
	local ordered: { Labelled } = {} -- every label, best priority first
	local function register(entry: Labelled)
		table.insert(labels, entry)
		table.insert(ordered, entry)
		table.sort(ordered, function(a: Labelled, b: Labelled): boolean
			return a.priority < b.priority
		end)
	end

	type Marker = { dot: Frame, label: TextLabel }
	local function newMarker(color: Color3, size: number, z: number, priority: number): Marker
		local d = disc(board, size, color, Colors.Ink, z)
		local l = ink(board, "", 11, Colors.Ink, z + 1)
		l.AnchorPoint = Vector2.new(0.5, -0.5)
		d.Visible = false
		l.Visible = false
		register({ label = l, minZoom = math.huge, priority = priority })
		return { dot = d, label = l }
	end
	-- Goal labels (-math.huge, first in the list) are placed before anything else, even the arrow and
	-- the goal dots: Studio 2.12 (zora2f) "Story" vanished under the "!" near the gate.
	local quest = newMarker(Colors.Quest, 18, 16, -math.huge)
	local questMark = UiKit.label(quest.dot, "!", 14)
	questMark.TextColor3 = Colors.Ink
	questMark.TextStrokeTransparency = 1
	questMark.ZIndex = 17
	local story = newMarker(Colors.Quest, 18, 16, -math.huge)
	local storyMark = UiKit.label(story.dot, "!", 14)
	storyMark.TextColor3 = Colors.Ink
	storyMark.TextStrokeTransparency = 1
	storyMark.ZIndex = 17
	local bounty = newMarker(Colors.Quest, 16, 15, -math.huge)
	local bountyMark = UiKit.label(bounty.dot, "!", 12)
	bountyMark.TextColor3 = Colors.Ink
	bountyMark.TextStrokeTransparency = 1
	bountyMark.ZIndex = 16
	local allies: { Marker } = {}
	local spots: { Marker } = {} -- tagged landmarks: town buildings, gather spots, the world boss

	local function build()
		if built then
			return
		end
		built = true
		for _, gem in drawWorld(board) do
			local cell = WorldFog.index(gem.x, gem.z)
			if cell then
				table.insert(fogHidden, { item = gem.item, cell = cell })
			end
		end
		local stoneDots: { [string]: Frame } = {}
		for _, place in WorldDiscoveryConfig.Places do
			local p = place.Waystone
			local dot = disc(board, 14, Colors.WaystoneOff, Colors.Ink, 8)
			dot.Position = at(p.X, p.Z)
			stoneDots[place.Id] = dot
			local cell = WorldFog.index(p.X, p.Z)
			if cell then
				table.insert(fogHidden, { item = dot, cell = cell })
			end
		end
		for _, secret in WorldDiscoveryConfig.Secrets do
			local p = secret.MapAt or secret.Position
			local dot = disc(board, 16, Colors.Treasure, Colors.Ink, 8)
			dot.Name = "Treasure"
			dot.Position = at(p.X, p.Z)
			local glyph = UiKit.label(dot, "?", 13)
			glyph:SetAttribute("KeepFont", true)
			glyph.Font = Enum.Font.GothamBlack
			glyph.TextColor3 = Colors.Ink
			glyph.TextStrokeTransparency = 1
			glyph.ZIndex = 8
			table.insert(treasures, { id = secret.Id, dot = dot, glyph = glyph })
			local cell = WorldFog.index(p.X, p.Z)
			if cell then
				table.insert(fogHidden, { item = dot, cell = cell })
			end
		end
		fogDirty = true
		local colors: { [string]: Color3 } = {
			Zone = Colors.Ink,
			Town = Colors.Ink,
			Meadow = Colors.InkSoft,
			Rest = Colors.InkSoft,
			Lair = Colors.Lair,
			Waystone = Colors.Waystone,
		}
		for _, spec in WorldMapLayout.staticLabels(compact) do
			local label = ink(board, spec.text, spec.textSize, colors[spec.kind] or Colors.Ink, 10)
			label.Position = at(spec.x, spec.z)
			if spec.kind == "Lair" or spec.kind == "Waystone" or spec.kind == "Rest" then
				cellOf[label] = WorldFog.index(spec.x, spec.z) -- hidden while that ground is unexplored
			end
			label.AnchorPoint = spec.anchor
			if spec.kind == "Zone" then
				label.TextTransparency = 0.1
			end
			local dot = if spec.id then stoneDots[spec.id] else nil
			if spec.id and dot then
				table.insert(stones, { id = spec.id, dot = dot, name = label })
			end
			register({ label = label, minZoom = spec.minZoom, priority = spec.priority })
		end
	end

	-- Zoom / layout --------------------------------------------------------------------------------
	local zoom = Config.StartZoom

	-- The window's open "pop" scale (1 at rest).
	local function popScale(): number
		local pop = panel:FindFirstChild("Pop")
		return if pop and pop:IsA("UIScale") and pop.Scale > 0 then pop.Scale else 1
	end

	-- The sheet's size in layout px (its measured size without the pop scale).
	local function viewSize(): Vector2
		local size = sheet.AbsoluteSize / popScale()
		return Vector2.new(math.max(40, size.X), math.max(40, size.Y))
	end

	local function boardSize(z: number): (Vector2, Vector2)
		return WorldMapLayout.boardSize(viewSize(), z)
	end

	-- Board scale point at the middle of the view now.
	local function viewCenter(): Vector2
		local view = viewSize()
		local size = Vector2.new(board.Size.X.Offset, board.Size.Y.Offset)
		if size.X <= 0 then
			return Vector2.new(0.5, 0.5)
		end
		local offset = Vector2.new(board.Position.X.Offset, board.Position.Y.Offset)
		return (sheet.CanvasPosition + view / 2 - offset) / size
	end

	local loggedOpen = false -- the [WorldMap] label-count line is printed once per open / zoom
	local function applyZoom(z: number, focus: Vector2?)
		local keep = focus or viewCenter()
		zoom = math.clamp(z, Config.MinZoom, Config.MaxZoom)
		loggedOpen = false -- print the label count again after a zoom
		local size, canvas = boardSize(zoom)
		local offset = Vector2.new(math.floor((canvas.X - size.X) / 2), math.floor((canvas.Y - size.Y) / 2))
		board.Size = UDim2.fromOffset(size.X, size.Y)
		board.Position = UDim2.fromOffset(offset.X, offset.Y)
		sheet.CanvasSize = UDim2.fromOffset(canvas.X, canvas.Y)
		local view = viewSize()
		local goal = offset + keep * size - view / 2 -- (not "want": that is the label table)
		sheet.CanvasPosition = Vector2.new(
			-- whole pixels: the fog's pieces then land on whole screen pixels (no faint seams)
			math.floor(math.clamp(goal.X, 0, math.max(0, canvas.X - view.X))),
			math.floor(math.clamp(goal.Y, 0, math.max(0, canvas.Y - view.Y)))
		)
		for _, entry in labels do
			if entry.minZoom ~= math.huge then
				want[entry.label] = zoom >= entry.minZoom - 1e-3
			end
		end
		layoutFog()
		zoomIn.AutoButtonColor = zoom < Config.MaxZoom
		zoomOut.AutoButtonColor = zoom > Config.MinZoom
		UiKit.style(zoomIn, if zoom < Config.MaxZoom - 1e-3 then "Plain" else "Off")
		UiKit.style(zoomOut, if zoom > Config.MinZoom + 1e-3 then "Plain" else "Off")
	end

	local function here(): Vector3?
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		return if root and root:IsA("BasePart") then root.Position else nil
	end

	local function centerOnMe()
		local p = here()
		if p then
			applyZoom(zoom, uv(p.X, p.Z))
		end
	end

	sheet:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if panel.Visible and math.abs(popScale() - 1) < 1e-3 then
			applyZoom(zoom)
		end
	end)

	-- Show each wanted label unless a better one already sits there or it pokes out of the sheet
	-- (WorldMapLayout.declutter, unit tested).
	local items: { WorldMapLayout.Item } = {}
	local function declutter()
		local view = viewSize()
		local boardPos = Vector2.new(board.Position.X.Offset, board.Position.Y.Offset)
		local boardSz = Vector2.new(board.Size.X.Offset, board.Size.Y.Offset)
		local scroll = sheet.CanvasPosition
		for i, entry in ordered do
			local label = entry.label
			local lo, hi = WorldMapLayout.box(
				Vector2.new(label.Position.X.Scale, label.Position.Y.Scale),
				label.AnchorPoint,
				Vector2.new(label.Size.X.Offset, label.Size.Y.Offset),
				label.Text,
				label.TextSize,
				boardPos,
				boardSz,
				scroll
			)
			local cell = cellOf[label]
			local hidden = cell ~= nil and not seen[cell]
			items[i] = {
				lo = lo,
				hi = hi,
				want = want[label] == true and label.Text ~= "" and not hidden,
				priority = entry.priority,
			}
		end
		-- Your arrow: no name may sit on it (Studio 2.12: "Biter Den" / "Town Gate" under it).
		local youAt = Vector2.new(you.Position.X.Scale, you.Position.Y.Scale) * boardSz + boardPos - scroll
		items[#ordered + 1] = {
			lo = youAt - Vector2.new(13, 13),
			hi = youAt + Vector2.new(13, 13),
			want = you.Visible,
			priority = -math.huge, -- goal labels still go first: they come earlier in the list
			blocker = true,
		}
		-- Zora 2 (Studio 2.12: the Story "!" sat on "Town Gate"): goal dots also keep names off them.
		local extra = #ordered + 1
		for _, marker in { quest, story, bounty } do
			local dot = marker.dot
			extra += 1
			local dotAt = Vector2.new(dot.Position.X.Scale, dot.Position.Y.Scale) * boardSz + boardPos - scroll
			items[extra] = {
				lo = dotAt - Vector2.new(11, 11),
				hi = dotAt + Vector2.new(11, 7), -- its own name starts 8.5 px below the centre
				want = dot.Visible,
				priority = -math.huge,
				blocker = true,
			}
		end
		for i = extra + 1, #items do
			items[i] = nil
		end
		local shown = WorldMapLayout.declutter(items, view)
		local count = 0
		for i, entry in ordered do
			entry.label.Visible = shown[i]
			if shown[i] then
				count += 1
			end
		end
		if not loggedOpen and boardSz.X > 0 then
			loggedOpen = true -- one line per open / zoom, for Studio checks
			print(
				`[WorldMap] zoom {string.format("%.2f", zoom)} view {math.floor(view.X)}x{math.floor(view.Y)}: {count}/{#ordered} labels shown`
			)
		end
	end
	zoomIn.Activated:Connect(function()
		applyZoom(zoom * Config.ZoomStep)
		MusicDirector.playUi("Coins")
	end)
	zoomOut.Activated:Connect(function()
		applyZoom(zoom / Config.ZoomStep)
		MusicDirector.playUi("Coins")
	end)
	center.Activated:Connect(function()
		if zoom < Config.CompactStartZoom then
			zoom = Config.CompactStartZoom
		end
		centerOnMe()
		MusicDirector.playUi("Coins")
	end)

	-- Pinch to zoom (phones), only while the map is open.
	local pinchFrom: number? = nil
	UserInputService.TouchPinch:Connect(function(_touches, scale: number, _velocity, state: Enum.UserInputState)
		if not panel.Visible then
			return
		end
		if state == Enum.UserInputState.Begin or pinchFrom == nil then
			pinchFrom = zoom
		end
		applyZoom((pinchFrom :: number) * scale)
		if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			pinchFrom = nil
		end
	end)

	-- Live update ----------------------------------------------------------------------------------
	local refreshAt = 0
	local goals: { quest: Vector3?, bounty: Vector3?, story: Vector3? } = {}
	local live: { { position: Vector3, kind: string, label: string } } = {}

	local function refresh()
		local attuned = commaSet("DiscPlaces")
		local count = 0
		for _, stone in stones do
			local on = attuned[stone.id] == true
			if on then
				count += 1
			end
			stone.dot.BackgroundColor3 = if on then Colors.Waystone else Colors.WaystoneOff
			stone.name.TextColor3 = if on then Colors.Waystone else Colors.WaystoneOff
		end
		local looted = commaSet("DiscSecrets")
		local opened = 0
		for _, t in treasures do
			local done = looted[t.id] == true
			if done then
				opened += 1
			end
			t.dot.BackgroundColor3 = if done then Colors.Looted else Colors.Treasure
			t.glyph.Text = if done then "✓" else "?"
			t.glyph.TextColor3 = if done then Color3.new(1, 1, 1) else Colors.Ink
		end
		found.Text = `Waystones {count}/{#stones} · Treasures {opened}/{#WorldDiscoveryConfig.Secrets}`
		local world = math.floor(WorldFog.total(seen) * 100)
		local p = here()
		local region = if p then WorldFog.regionAt(p.X, p.Z) else nil
		mapped.Text = if region
			then (string.gsub(
				string.gsub(Text.MappedHere, "{world}", tostring(world)),
				"{here}",
				tostring(math.floor(WorldFog.share(region, seen) * 100))
			))
			else (string.gsub(Text.Mapped, "{world}", tostring(world)))
		goals.quest = TownMap.goal()
		goals.bounty = bountyGoal()
		local storyAt = player:GetAttribute("StoryTarget")
		goals.story = if typeof(storyAt) == "Vector3" then storyAt else nil
		table.clear(live)
		for _, instance in CollectionService:GetTagged(UiConfig.Map.Tag) do
			local kind = instance:GetAttribute("Kind")
			if
				type(kind) == "string"
				and (DOT_KINDS[kind] or kind == "Boss")
				and instance:IsDescendantOf(workspace)
			then
				local p = positionOf(instance)
				local label = instance:GetAttribute("Label")
				if p then
					table.insert(live, {
						position = p,
						kind = kind,
						label = if type(label) == "string" then label else instance.Name,
					})
				end
			end
		end
		hereName.Text = zoneName(player:GetAttribute("Zone")) or (if region then region.name else nil) or "?"
	end

	local function place(marker: Marker, position: Vector3?, text: string?)
		marker.dot.Visible = position ~= nil
		want[marker.label] = position ~= nil and text ~= nil
		if position then
			local spot = at(position.X, position.Z)
			marker.dot.Position = spot
			marker.label.Position = spot
			marker.label.Text = text or ""
		end
	end

	RunService.RenderStepped:Connect(function()
		if not panel.Visible then
			return
		end
		local now = os.clock()
		if fogDirty and built then
			drawFog()
		end
		if now >= refreshAt then
			refreshAt = now + Config.RefreshSeconds
			refresh()
		end

		-- You: the arrow points where the camera looks (as the compass).
		local p = here()
		you.Visible = p ~= nil
		youRing.Visible = p ~= nil
		if p then
			local camera = workspace.CurrentCamera
			local look = if camera then camera.CFrame.LookVector else Vector3.new(0, 0, -1)
			you.Position = at(p.X, p.Z)
			you.Rotation = math.deg(math.atan2(look.X, -look.Z))
			youRing.Position = you.Position
			local pulse = 26 + 8 * math.sin(now * 4)
			youRing.Size = UDim2.fromOffset(pulse, pulse)
		end

		-- Quest goal + bounty (pulsing).
		local beat = 1 + 0.15 * math.sin(now * 6)
		place(quest, goals.quest, Text.Quest)
		quest.dot.Size = UDim2.fromOffset(18 * beat, 18 * beat)
		local b = goals.bounty
		if b and goals.quest and (b - goals.quest).Magnitude < 20 then
			b = nil -- same spot: one marker is enough
		end
		place(bounty, b, Text.Bounty)
		local st = goals.story
		if st and ((goals.quest and (st - goals.quest).Magnitude < 20) or (b and (st - b).Magnitude < 20)) then
			st = nil
		end
		place(story, st, Text.Story)
		story.dot.Size = UDim2.fromOffset(18 * beat, 18 * beat)

		-- Party / other players.
		local used = 0
		for _, other in Players:GetPlayers() do
			local character = other.Character
			local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
			if other ~= player and root and root:IsA("BasePart") then
				used += 1
				local marker = allies[used]
				if not marker then
					marker = newMarker(Colors.Ally, 10, 12, 4)
					allies[used] = marker
				end
				place(marker, root.Position, if zoom >= Config.LabelZoom then other.DisplayName else nil)
			end
		end
		for i = used + 1, #allies do
			place(allies[i], nil)
		end

		-- Town buildings, gather spots, the world boss.
		local n = 0
		for _, spot in live do
			n += 1
			local marker = spots[n]
			if not marker then
				marker = newMarker(Colors.Ink, 9, 10, 6)
				spots[n] = marker
			end
			local boss = spot.kind == "Boss"
			local hidden = not boss and fogged(spot.position.X, spot.position.Z) -- an awake boss always shows
			local size = if boss then 16 * beat else 9
			marker.dot.Size = UDim2.fromOffset(size, size)
			marker.dot.BackgroundColor3 = if boss then Colors.Boss else (KindColors[spot.kind] or KindColors.Other)
			marker.label.TextColor3 = if boss then Colors.Boss else Colors.Ink
			place(
				marker,
				if hidden then nil else spot.position,
				if boss or zoom >= Config.LabelZoom then spot.label else nil
			)
		end
		for i = n + 1, #spots do
			place(spots[i], nil)
		end

		declutter()
	end)

	-- Open / close ---------------------------------------------------------------------------------
	setOpen = function(open: boolean)
		if open == panel.Visible then
			return
		end
		if open then
			build()
			refreshAt = 0
			refresh()
			panel.Visible = true
			-- Every open starts fresh: phones closer in, all centred on you. (Asked now, not at
			-- start: Studio's device emulator changes it.)
			-- Touch screens only: a small PC window still opens on the whole world (Studio 1.12).
			-- (or a phone-high screen: Studio's phone emulator has a keyboard, so isTouch is false there)
			local camera = workspace.CurrentCamera
			local phone = UiKit.isTouch() or (camera ~= nil and camera.ViewportSize.Y <= Config.PhoneHeight)
			local startZoom = if phone then Config.CompactStartZoom else Config.StartZoom
			task.defer(function()
				-- after the layout settles (AbsoluteSize is real now)
				zoom = startZoom
				loggedOpen = false
				applyZoom(zoom)
				centerOnMe()
			end)
			task.delay(Theme.Window.OpenSeconds + 0.05, function()
				-- again once the pop has settled (sizes measured mid-pop are a little small)
				if panel.Visible then
					applyZoom(zoom)
				end
			end)
			MusicDirector.playUi("Whoosh")
		else
			UiKit.hide(panel)
		end
	end

	WorldMap.open = function()
		setOpen(true)
	end
	WorldMap.close = function()
		setOpen(false)
	end
	WorldMap.toggle = function()
		setOpen(not panel.Visible)
	end

	openButton.Activated:Connect(WorldMap.toggle)
	TownMap.onCompassTap(WorldMap.toggle)
	ContextActionService:BindAction("ToggleWorldMap", function(_, state: Enum.UserInputState)
		if state == Enum.UserInputState.Begin then
			WorldMap.toggle()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.M)
end

return WorldMap
