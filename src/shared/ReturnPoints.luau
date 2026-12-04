--!strict
-- Rest points for coming back after leaving the game (Nir 4.12; WorldDiscoveryConfig.Return).
-- Pure helpers (no services), shared so tests/specs can check them:
--   * all: the waystones and supply caches that are safe to wake at (outside every camp's and world
--     boss's leash box, plus a margin), each with its region;
--   * nearest: the rest point of YOUR region closest to a spot (never another region's: a Charger Ridge
--     player must not wake in the Ember Wastes);
--   * resolve: turns what a save holds into a rest point, or nil = the normal town spawn. A save is
--     never trusted: wrong type, unknown id, a point no longer safe, a time in the future or too old
--     all give nil.

local Cfg = require(script.Parent.Config.WorldDiscoveryConfig)
local WildConfig = require(script.Parent.Config.WildConfig)
local WorldBossConfig = require(script.Parent.Config.WorldBossConfig)
local WorldZones = require(script.Parent.WorldZones)

export type Point = {
	Id: string, -- saved; a place id or a cache id (never shared between the two lists)
	Name: string, -- player-facing
	Kind: "Waystone" | "Cache",
	Region: string,
	At: Vector3, -- ground point of the stone or chest
	Yaw: number, -- degrees
}

local ReturnPoints = {}

-- Distance in the leash boxes' own measure: a box of half size h holds every point with max(|dx|,|dz|) <= h.
local function boxDistance(a: Vector3, b: Vector3): number
	return math.max(math.abs(a.X - b.X), math.abs(a.Z - b.Z))
end

-- Inside a camp's or a world boss's leash box (plus the margin)?
function ReturnPoints.isThreatened(at: Vector3): boolean
	local margin = Cfg.Return.ThreatMarginStuds
	for _, camp in WildConfig.Camps do
		if boxDistance(at, camp.Position) <= WildConfig.CampHalfSize + margin then
			return true
		end
	end
	for _, boss in WorldBossConfig.Bosses do
		if boxDistance(at, boss.Position) <= WorldBossConfig.LeashHalfSize + margin then
			return true
		end
	end
	return false
end

local points: { Point } = {}
local byId: { [string]: Point } = {}

local function add(point: Point)
	if byId[point.Id] or ReturnPoints.isThreatened(point.At) then
		return
	end
	byId[point.Id] = point
	table.insert(points, point)
end

for _, place in Cfg.Places do
	add({
		Id = place.Id,
		Name = place.Name,
		Kind = "Waystone",
		Region = place.Region,
		At = place.Waystone,
		Yaw = place.Yaw,
	})
end
for _, cache in Cfg.Caches do
	add({
		Id = cache.Id,
		Name = Cfg.Return.CacheNames[cache.Id] or cache.Id,
		Kind = "Cache",
		Region = cache.Region,
		At = cache.Position,
		Yaw = cache.Yaw,
	})
end

function ReturnPoints.all(): { Point }
	return points
end

function ReturnPoints.get(id: any): Point?
	return if type(id) == "string" then byId[id] else nil
end

-- The region a ground point is in: a world zone id (Frostfang, Ember) or the meadow round the town.
function ReturnPoints.regionAt(at: Vector3): string
	local zone = WorldZones.zoneAt(at)
	return if zone then zone.Id else "Meadow"
end

-- The rest point of the spot's own region nearest to it (flat distance), or nil.
function ReturnPoints.nearest(at: Vector3): Point?
	local region = ReturnPoints.regionAt(at)
	local best, bestDistance = nil, math.huge
	for _, point in points do
		if point.Region == region then
			local distance = Vector3.new(point.At.X - at.X, 0, point.At.Z - at.Z).Magnitude
			if distance < bestDistance then
				best, bestDistance = point, distance
			end
		end
	end
	return best
end

-- What the save holds -> a rest point, or nil (the town spawn). nowUnix = os.time().
function ReturnPoints.resolve(saved: any, nowUnix: number): Point?
	if not Cfg.Return.Enabled or type(saved) ~= "table" then
		return nil
	end
	local point = ReturnPoints.get(saved.Id)
	local at = saved.At
	if not point or type(at) ~= "number" or at ~= at then
		return nil
	end
	local age = nowUnix - at
	-- a little slack for clocks that differ between servers; a time far in the future is bad data
	if age < -300 or age > Cfg.Return.MaxAwayDays * 86400 then
		return nil
	end
	return point
end

return ReturnPoints
