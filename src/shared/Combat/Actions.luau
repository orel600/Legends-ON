--!strict
-- Every action in the game: the test actions in CombatConfig, creature attacks, every kit's actions.
-- Server and client look actions up here (never in CombatConfig.Actions directly).
-- Rebuilt when the kits are rebuilt (Studio-only runtime pick changes).

local Shared = script.Parent.Parent
local CombatConfig = require(Shared.Config.CombatConfig)
local Creatures = require(Shared.Creatures)
local Kits = require(Shared.Kits)
local WeaponSkillConfig = require(Shared.Config.WeaponSkillConfig)
local ClassSkillConfig = require(Shared.Config.ClassSkillConfig)

local Actions = {}

local all: { [string]: CombatConfig.ActionDef } = {}
local followUps: { [string]: boolean } = {}

local function rebuild()
	local nextAll: { [string]: CombatConfig.ActionDef } = table.clone(CombatConfig.Actions)
	for id, def in Creatures.Actions do
		nextAll[id] = def
	end
	for kitName, kit in Kits.all() do
		for id, def in kit.Actions do
			assert(nextAll[id] == nil, `Actions: "{id}" from kit {kitName} already exists`)
			nextAll[id] = def
		end
	end
	-- Weapon skills (Gauche 3): one action per skill, usable when your Armory weapon carries it.
	for _, skill in WeaponSkillConfig.Skills do
		assert(nextAll[skill.ActionId] == nil, `Actions: skill "{skill.ActionId}" already exists`)
		nextAll[skill.ActionId] = skill.Action
	end
	-- Class skills (Gauche 4): unlocked by hero level, usable from a skill button (SkillSlots).
	for _, skill in ClassSkillConfig.Skills do
		assert(nextAll[skill.Id] == nil, `Actions: class skill "{skill.Id}" already exists`)
		nextAll[skill.Id] = skill.Action
	end
	local nextFollowUps: { [string]: boolean } = {}
	for _, def in nextAll do
		if def.ComboNext then
			nextFollowUps[def.ComboNext] = true
		end
	end
	all, followUps = nextAll, nextFollowUps
end

function Actions.get(id: string): CombatConfig.ActionDef?
	return all[id]
end

-- True for a string naming an existing action (use to validate client input).
function Actions.isValid(id: unknown): boolean
	return type(id) == "string" and all[id] ~= nil
end

-- True for a combo step that may only be reached through its chain (never requested directly).
function Actions.isFollowUp(id: string): boolean
	return followUps[id] == true
end

function Actions.all(): { [string]: CombatConfig.ActionDef }
	return all
end

rebuild()
Kits.onChanged(rebuild)

return Actions
