--!strict
-- Registry of class kits, by name. Add a kit: a module next to this one, its config with Choices +
-- Options, and one entry in KIT_SOURCES.
-- Studio only: each kit's picks can be overridden at runtime by ReplicatedStorage attributes
-- "<Kit>Choice_<Pick>" (set by "/dbg kit ..."); server and client both rebuild when they change.
-- Live servers always use the configs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(script.Parent.Config.CombatConfig)
local TankKitConfig = require(script.Parent.Config.TankKitConfig)
local WarriorKitConfig = require(script.Parent.Config.WarriorKitConfig)
local ArcherKitConfig = require(script.Parent.Config.ArcherKitConfig)
local Archer = require(script.Archer)
local MageKitConfig = require(script.Parent.Config.MageKitConfig)
local Mage = require(script.Mage)
local AssassinKitConfig = require(script.Parent.Config.AssassinKitConfig)
local Assassin = require(script.Assassin)
local Tank = require(script.Tank)
local Warrior = require(script.Warrior)

type KitDef = CombatConfig.KitDef

type KitSource = {
	prefix: string,
	choices: { [string]: any },
	options: { [string]: { string } },
	build: (any) -> KitDef,
}

local KIT_SOURCES: { [string]: KitSource } = {
	Tank = {
		prefix = "TankChoice_",
		choices = TankKitConfig.Choices :: any,
		options = TankKitConfig.Options :: any,
		build = Tank.build :: any,
	},
	Warrior = {
		prefix = "WarriorChoice_",
		choices = WarriorKitConfig.Choices :: any,
		options = WarriorKitConfig.Options :: any,
		build = Warrior.build :: any,
	},
	Archer = {
		prefix = "ArcherChoice_",
		choices = ArcherKitConfig.Choices :: any,
		options = ArcherKitConfig.Options :: any,
		build = Archer.build :: any,
	},
	Mage = {
		prefix = "MageChoice_",
		choices = MageKitConfig.Choices :: any,
		options = MageKitConfig.Options :: any,
		build = Mage.build :: any,
	},
	Assassin = {
		prefix = "AssassinChoice_",
		choices = AssassinKitConfig.Choices :: any,
		options = AssassinKitConfig.Options :: any,
		build = Assassin.build :: any,
	},
}

local Kits = {}

Kits.ChoiceAttributePrefix = KIT_SOURCES.Tank.prefix -- kept for the tank's "/dbg kit <Pick>"

local current: { [string]: KitDef } = {}
local listeners: { () -> () } = {}

-- A kit's picks in force: its config, plus valid Studio overrides.
function Kits.choicesFor(kitName: string): { [string]: any }
	local source = KIT_SOURCES[kitName]
	assert(source, `Kits: unknown kit "{kitName}"`)
	local choices = table.clone(source.choices)
	if RunService:IsStudio() then
		for pick, options in source.options do
			local value = ReplicatedStorage:GetAttribute(source.prefix .. pick)
			if type(value) == "string" and table.find(options, value) then
				choices[pick] = value
			end
		end
	end
	return choices
end

-- The tank picks in force (kept for existing callers).
function Kits.tankChoices(): Tank.Choices
	return Kits.choicesFor("Tank") :: any
end

-- Pick names and allowed values of a kit (for the debug command), or nil.
function Kits.optionsFor(kitName: string): { [string]: { string } }?
	local source = KIT_SOURCES[kitName]
	return if source then source.options else nil
end

function Kits.attributePrefixFor(kitName: string): string?
	local source = KIT_SOURCES[kitName]
	return if source then source.prefix else nil
end

-- Rebuilds every kit from the current picks and tells listeners (Actions registry).
function Kits.rebuild()
	local nextKits: { [string]: KitDef } = {}
	for kitName, source in KIT_SOURCES do
		nextKits[kitName] = source.build(Kits.choicesFor(kitName))
	end
	current = nextKits
	for _, listener in listeners do
		listener()
	end
end

function Kits.get(name: string): KitDef?
	return current[name]
end

function Kits.all(): { [string]: KitDef }
	return current
end

function Kits.onChanged(listener: () -> ())
	table.insert(listeners, listener)
end

Kits.rebuild()
if RunService:IsStudio() then
	for _, source in KIT_SOURCES do
		for pick in source.options do
			ReplicatedStorage:GetAttributeChangedSignal(source.prefix .. pick):Connect(Kits.rebuild)
		end
	end
end

return Kits
