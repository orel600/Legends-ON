--!strict
-- Shared rules for the 2 skill buttons (Gauche 4). Server and client use the SAME functions, so
-- what the Skills screen shows is exactly what the server allows. Data: ClassSkillConfig.
--
-- A slot holds a skill id: a class skill id (ClassSkillConfig.Skills) or "Weapon" (the equipped
-- Armory weapon's skill, WeaponSkillConfig). The server writes the result as player attributes
-- SkillSlot1 / SkillSlot2 (server-written, so clients can't fake them).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaConfig = require(ReplicatedStorage.Shared.Config.ArenaConfig)
local ClassSkillConfig = require(ReplicatedStorage.Shared.Config.ClassSkillConfig)
local WeaponSkillConfig = require(ReplicatedStorage.Shared.Config.WeaponSkillConfig)

export type SkillDef = ClassSkillConfig.SkillDef

-- What a button needs to show and fire, for either kind of skill.
export type SlotInfo = {
	Id: string, -- slot id ("Weapon" or a class skill id)
	ActionId: string,
	DisplayName: string,
	Icon: string,
	Cooldown: number,
	Color: Color3,
	IsWeapon: boolean,
}

local SkillSlots = {}

SkillSlots.ATTRIBUTE_PREFIX = "SkillSlot" -- player attributes SkillSlot1, SkillSlot2

local byId: { [string]: SkillDef } = {}
local byClass: { [string]: { SkillDef } } = {}
for _, skill in ClassSkillConfig.Skills do
	byId[skill.Id] = skill
	local list = byClass[skill.Class]
	if not list then
		list = {}
		byClass[skill.Class] = list
	end
	table.insert(list, skill)
end
for _, list in byClass do
	table.sort(list, function(a, b)
		return a.Level < b.Level
	end)
end

function SkillSlots.get(id: string): SkillDef?
	return byId[id]
end

-- The class's skills, lowest level first (locked ones too: the Skills screen shows them greyed).
function SkillSlots.forClass(class: string): { SkillDef }
	return byClass[class] or {}
end

-- The equipped weapon's skill def (WeaponSkillConfig.Skills entry) or nil.
function SkillSlots.weaponSkill(weaponId: unknown): any?
	local id = if type(weaponId) == "string" then WeaponSkillConfig.ByWeapon[weaponId] else nil
	return if id then (WeaponSkillConfig.Skills :: any)[id] else nil
end

-- Every slot id this hero may put on a button right now, in screen order: the weapon skill first,
-- then the unlocked class skills by level.
function SkillSlots.available(class: string, level: number, weaponId: unknown): { string }
	local out = {}
	if SkillSlots.weaponSkill(weaponId) then
		table.insert(out, ClassSkillConfig.WeaponSlotId)
	end
	for _, skill in SkillSlots.forClass(class) do
		if level >= skill.Level then
			table.insert(out, skill.Id)
		end
	end
	return out
end

-- The buttons in force: each saved choice that is still available keeps its place; empty or
-- invalid places fill with the first available skill not already on a button. Length = Slots,
-- "" = nothing to put there.
function SkillSlots.resolve(class: string, level: number, weaponId: unknown, saved: { any }?): { string }
	local available = SkillSlots.available(class, level, weaponId)
	local slots: { string } = {}
	local used: { [string]: boolean } = {}
	for i = 1, ClassSkillConfig.Slots do
		local choice = if saved then saved[i] else nil
		if type(choice) == "string" and table.find(available, choice) and not used[choice] then
			slots[i] = choice
			used[choice] = true
		else
			slots[i] = ""
		end
	end
	for i = 1, ClassSkillConfig.Slots do
		if slots[i] == "" then
			for _, id in available do
				if not used[id] then
					slots[i] = id
					used[id] = true
					break
				end
			end
		end
	end
	return slots
end

-- Button info for a slot id (nil when it can't be shown: no weapon skill, unknown id).
function SkillSlots.info(id: unknown, weaponId: unknown): SlotInfo?
	if id == ClassSkillConfig.WeaponSlotId then
		local def = SkillSlots.weaponSkill(weaponId)
		if not def then
			return nil
		end
		return {
			Id = id :: string,
			ActionId = def.ActionId,
			DisplayName = def.DisplayName,
			Icon = def.Icon,
			Cooldown = def.Action.Cooldown,
			Color = def.EdgeColor,
			IsWeapon = true,
		}
	end
	local skill = if type(id) == "string" then byId[id] else nil
	if not skill then
		return nil
	end
	return {
		Id = skill.Id,
		ActionId = skill.Id,
		DisplayName = skill.DisplayName,
		Icon = skill.Icon,
		Cooldown = skill.Action.Cooldown,
		Color = skill.Color,
		IsWeapon = false,
	}
end

-- Inside Orel's arena (same rule as the Armory powers: near ArenaConfig.Origin.X)?
function SkillSlots.inArena(position: Vector3): boolean
	return math.abs(position.X - ArenaConfig.Origin.X) < ClassSkillConfig.ArenaHalfWidth
end

-- May a class skill be used at this spot? (always, when ArenaToo)
function SkillSlots.classSkillsHere(position: Vector3): boolean
	return ClassSkillConfig.ArenaToo or not SkillSlots.inArena(position)
end

return SkillSlots
