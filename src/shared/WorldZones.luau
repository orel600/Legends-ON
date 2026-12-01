--!strict
-- Small helpers over WorldZonesConfig, shared by server and client.

local WorldZonesConfig = require(script.Parent.Config.WorldZonesConfig)

local WorldZones = {}

local byId: { [string]: WorldZonesConfig.Zone } = {}
for _, zone in WorldZonesConfig.Zones do
	byId[zone.Id] = zone
end

-- The world zone a ground point is in, or nil.
function WorldZones.zoneAt(p: Vector3): WorldZonesConfig.Zone?
	for _, zone in WorldZonesConfig.Zones do
		if p.X >= zone.Min.X and p.X <= zone.Max.X and p.Z >= zone.Min.Y and p.Z <= zone.Max.Y then
			return zone
		end
	end
	return nil
end

function WorldZones.get(id: any): WorldZonesConfig.Zone?
	return if type(id) == "string" then byId[id] else nil
end

-- True for a world zone id (player attribute Zone).
function WorldZones.isWorldZone(zone: any): boolean
	return type(zone) == "string" and byId[zone] ~= nil
end

-- True anywhere in the open world outside a stage run: the town, the meadow, or a world zone.
-- HUD pieces that show "in town" (bounty line, gather bag, compass) use this instead of Town/Meadow.
function WorldZones.isOverworld(zone: any): boolean
	return zone == "Town" or zone == "Meadow" or WorldZones.isWorldZone(zone)
end

return WorldZones
