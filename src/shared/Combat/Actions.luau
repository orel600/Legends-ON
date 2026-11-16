--!strict
-- Every action in the game: the test actions in CombatConfig plus every kit's actions.
-- Server and client look actions up here (never in CombatConfig.Actions directly).

local Shared = script.Parent.Parent
local CombatConfig = require(Shared.Config.CombatConfig)
local Kits = require(Shared.Kits)

local all: { [string]: CombatConfig.ActionDef } = table.clone(CombatConfig.Actions)
for kitName, kit in Kits do
	for id, def in kit.Actions do
		assert(all[id] == nil, `Actions: "{id}" from kit {kitName} already exists`)
		all[id] = def
	end
end
table.freeze(all)

local Actions = {}

Actions.all = all

function Actions.get(id: string): CombatConfig.ActionDef?
	return all[id]
end

return table.freeze(Actions)
