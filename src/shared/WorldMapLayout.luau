--!strict
-- World map layout maths (client WorldMap), pure so the label rules can be unit tested with Lune
-- (tests/specs/worldmap.spec.luau): world -> board mapping, the fixed name labels, their boxes and
-- the declutter that decides which labels show.
-- A label's box is worked out from layout numbers only: Roblox stops updating a hidden object's
-- Absolute* values, so reading them would keep a label hidden forever.

local UiConfig = require(script.Parent.Config.UiConfig)
local WildConfig = require(script.Parent.Config.WildConfig)
local WorldDiscoveryConfig = require(script.Parent.Config.WorldDiscoveryConfig)
local WorldRoadsConfig = require(script.Parent.Config.WorldRoadsConfig)
local WorldZonesConfig = require(script.Parent.Config.WorldZonesConfig)

local Config = UiConfig.WorldMap

local WorldMapLayout = {}

WorldMapLayout.Min = Config.Min
WorldMapLayout.Span = Config.Max - Config.Min
WorldMapLayout.Aspect = WorldMapLayout.Span.Y / WorldMapLayout.Span.X -- board height / width
WorldMapLayout.LabelWidth = 220 -- a label's frame width (px); the text is centred in it

export type Kind = "Zone" | "Meadow" | "Town" | "Rest" | "Lair" | "Waystone"

-- One fixed name on the map. priority: lower wins when two labels overlap.
export type Spec = {
	kind: Kind,
	id: string?, -- Waystone: its place id
	text: string,
	x: number,
	z: number,
	textSize: number,
	anchor: Vector2,
	minZoom: number,
	priority: number,
}

-- World x/z -> board scale (0..1, top-left = Min).
function WorldMapLayout.uv(x: number, z: number): Vector2
	local min, span = WorldMapLayout.Min, WorldMapLayout.Span
	return Vector2.new((x - min.X) / span.X, (z - min.Y) / span.Y)
end

-- Rough width of a line of text (Merriweather Bold): capitals are wider.
function WorldMapLayout.textWidth(text: string, textSize: number): number
	local per = if string.upper(text) == text then 0.74 else 0.6
	return #text * textSize * per
end

-- Every fixed name label, in no particular order.
function WorldMapLayout.staticLabels(compact: boolean): { Spec }
	local out: { Spec } = {}
	local centre = Vector2.new(0.5, 0.5)
	for _, zone in WorldZonesConfig.Zones do
		local mid = (zone.Min + zone.Max) / 2
		table.insert(out, {
			kind = "Zone",
			text = string.upper(zone.Name),
			x = mid.X,
			z = zone.Min.Y + (zone.Max.Y - zone.Min.Y) * 0.92, -- far edge: clear of the gate's labels
			textSize = if compact then 13 else 16,
			anchor = centre,
			minZoom = 0,
			priority = 1,
		})
	end
	table.insert(out, {
		kind = "Town",
		text = string.upper(Config.Text.Zones.Town),
		x = 0,
		z = -165, -- the forecourt: clear of the market's shop dots
		textSize = 15,
		anchor = centre,
		minZoom = 0,
		priority = 1,
	})
	table.insert(out, {
		kind = "Meadow",
		text = string.upper(Config.Text.Zones.Meadow),
		x = -80,
		z = 195,
		textSize = 14,
		anchor = centre,
		minZoom = 0,
		priority = 5,
	})
	local rest = WorldRoadsConfig.Landmarks.Rest.Position
	table.insert(out, {
		kind = "Rest",
		text = WorldRoadsConfig.Text.Rest,
		x = rest.X,
		z = rest.Z - 14,
		textSize = 11,
		anchor = centre,
		minZoom = Config.LabelZoom,
		priority = 5,
	})
	for _, camp in WildConfig.Camps do
		table.insert(out, {
			kind = "Lair",
			text = camp.Name,
			x = camp.Position.X,
			z = camp.Position.Z,
			textSize = 12,
			anchor = Vector2.new(0.5, -0.65), -- under the diamond, clear of it
			minZoom = if compact then Config.CompactCampLabelZoom else 0,
			priority = 3,
		})
	end
	for _, place in WorldDiscoveryConfig.Places do
		table.insert(out, {
			kind = "Waystone",
			id = place.Id,
			text = place.Name,
			x = place.Waystone.X,
			z = place.Waystone.Z,
			textSize = 12,
			anchor = Vector2.new(0.5, 1.65), -- over the stone, clear of it
			minZoom = 0,
			priority = 2,
		})
	end
	return out
end

-- A label's text box in sheet px (0,0 = the sheet's visible top-left).
--   at: label position in board scale; frame: the label frame's px size; boardPos / boardSize:
--   the board's px offset and size inside the canvas; scroll: the sheet's CanvasPosition.
function WorldMapLayout.box(
	at: Vector2,
	anchor: Vector2,
	frame: Vector2,
	text: string,
	textSize: number,
	boardPos: Vector2,
	boardSize: Vector2,
	scroll: Vector2
): (Vector2, Vector2)
	local p = at * boardSize + boardPos - scroll
	local centre = p - anchor * frame + frame / 2
	local half = Vector2.new(WorldMapLayout.textWidth(text, textSize) / 2 + 3, textSize / 2 + 1)
	return centre - half, centre + half
end

-- blocker: always taken when wanted (a drawn mark such as the arrow or a goal dot), whatever it overlaps,
-- so a place name can never print through it.
export type Item = { lo: Vector2, hi: Vector2, want: boolean, priority: number, blocker: boolean? }

-- Which items show: best priority first, each only if it wants to, sits fully inside the view
-- (0,0 .. view) and overlaps no item already shown. Returns one boolean per item (same order).
function WorldMapLayout.declutter(items: { Item }, view: Vector2): { boolean }
	local order: { number } = {}
	for i in items do
		table.insert(order, i)
	end
	table.sort(order, function(a: number, b: number): boolean
		if items[a].priority ~= items[b].priority then
			return items[a].priority < items[b].priority
		end
		return a < b
	end)
	local shown: { boolean } = table.create(#items, false)
	local taken: { Item } = {}
	for _, i in order do
		local item = items[i]
		if item.blocker then
			if item.want then
				table.insert(taken, item)
			end
			shown[i] = item.want
			continue
		end
		local ok = item.want and item.lo.X >= 0 and item.lo.Y >= 0 and item.hi.X <= view.X and item.hi.Y <= view.Y
		if ok then
			for _, other in taken do
				if
					item.lo.X < other.hi.X
					and item.hi.X > other.lo.X
					and item.lo.Y < other.hi.Y
					and item.hi.Y > other.lo.Y
				then
					ok = false
					break
				end
			end
		end
		if ok then
			table.insert(taken, item)
		end
		shown[i] = ok
	end
	return shown
end

-- The board size at a zoom for a sheet of `view` px (zoom 1 = the whole world fits), and the
-- canvas (at least the view, so a small board sits centred).
function WorldMapLayout.boardSize(view: Vector2, zoom: number): (Vector2, Vector2)
	local base = math.min(view.X, view.Y / WorldMapLayout.Aspect)
	local size = Vector2.new(base * zoom, base * zoom * WorldMapLayout.Aspect)
	local canvas = Vector2.new(math.max(size.X, view.X), math.max(size.Y, view.Y))
	return size, canvas
end

return WorldMapLayout
