--!strict
-- The shape of saved player data and how old saves are upgraded.
-- Placeholder only: real fields arrive after Orel's design round.
-- When the shape changes: bump VERSION, add migrations[old] that turns version old into old + 1.

export type Data = { [string]: any }

local PlayerDataSchema = {}

PlayerDataSchema.VERSION = 1

-- Fresh data for a brand-new player.
function PlayerDataSchema.template(): Data
	return {}
end

-- migrations[n] upgrades data from version n to version n + 1.
local migrations: { [number]: (Data) -> Data } = {}

-- Brings saved data up to VERSION and fills any top-level fields the save is missing.
-- Returns nil and a reason if the data cannot be upgraded.
function PlayerDataSchema.migrate(data: Data?, fromVersion: number?): (Data?, string?)
	if type(data) ~= "table" or type(fromVersion) ~= "number" then
		return nil, "saved record has no data table or no version"
	end
	if fromVersion > PlayerDataSchema.VERSION then
		return nil, `saved version {fromVersion} is newer than this server ({PlayerDataSchema.VERSION})`
	end
	local version = fromVersion
	while version < PlayerDataSchema.VERSION do
		local step = migrations[version]
		if not step then
			return nil, `no migration from version {version}`
		end
		data = step(data)
		version += 1
	end
	for key, value in PlayerDataSchema.template() do
		if data[key] == nil then
			data[key] = value
		end
	end
	return data, nil
end

return PlayerDataSchema
