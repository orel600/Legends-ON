--!strict
-- Registry of class kits, by name. Add a kit: a module next to this one, plus one line in rebuild().
-- Studio only: the tank's picks can be overridden at runtime by ReplicatedStorage attributes
-- "TankChoice_<Pick>" (set by "/dbg kit <Pick> <value>"); server and client both rebuild when they
-- change. Live servers always use TankKitConfig.Choices.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(script.Parent.Config.CombatConfig)
local TankKitConfig = require(script.Parent.Config.TankKitConfig)
local Tank = require(script.Tank)

type KitDef = CombatConfig.KitDef

local CHOICE_PREFIX = "TankChoice_"
local OPTIONS: { [string]: { string } } = TankKitConfig.Options :: any

local Kits = {}

Kits.ChoiceAttributePrefix = CHOICE_PREFIX

local current: { [string]: KitDef } = {}
local listeners: { () -> () } = {}

-- The tank picks in force: the config, plus valid Studio overrides.
function Kits.tankChoices(): Tank.Choices
	local choices: Tank.Choices = {
		ChainLength = TankKitConfig.Choices.ChainLength,
		Combo = TankKitConfig.Choices.Combo,
		EarthBreaker = TankKitConfig.Choices.EarthBreaker,
		HookMode = TankKitConfig.Choices.HookMode,
		Guard = TankKitConfig.Choices.Guard,
	}
	if RunService:IsStudio() then
		for pick, options in OPTIONS do
			local value = ReplicatedStorage:GetAttribute(CHOICE_PREFIX .. pick)
			if type(value) == "string" and table.find(options, value) then
				(choices :: any)[pick] = value
			end
		end
	end
	return choices
end

-- Rebuilds every kit from the current picks and tells listeners (Actions registry).
function Kits.rebuild()
	current = { Tank = Tank.build(Kits.tankChoices()) }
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
	for pick in OPTIONS do
		ReplicatedStorage:GetAttributeChangedSignal(CHOICE_PREFIX .. pick):Connect(Kits.rebuild)
	end
end

return Kits
