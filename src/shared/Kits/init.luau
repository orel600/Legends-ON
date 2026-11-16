--!strict
-- Registry of class kits, by name. Add a kit: a module next to this one, plus one line here.

local CombatConfig = require(script.Parent.Config.CombatConfig)

local Kits: { [string]: CombatConfig.KitDef } = {
	Tank = require(script.Tank),
}

return table.freeze(Kits)
