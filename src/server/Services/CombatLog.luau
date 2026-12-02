--!strict
-- One server output line per hit or rejection, for QA. Studio only, behind CombatConfig.Debug.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)

local STUDIO_DEBUG = RunService:IsStudio() and CombatConfig.Debug.Enabled
local ENABLED = STUDIO_DEBUG and CombatConfig.Debug.LogHits
local STATES_ENABLED = STUDIO_DEBUG and CombatConfig.Debug.LogStates

local CombatLog = {}

local function name(model: Instance?): string
	return if model then model.Name else "-"
end

-- result: "hit" or "rejected:<reason>". damage is 0 for rejections.
function CombatLog.line(attacker: Instance?, target: Instance?, move: string, damage: number, result: string)
	if ENABLED then
		print(`[Combat] attacker={name(attacker)} target={name(target)} move={move} damage={damage} result={result}`)
	end
end

-- Are hit lines on? For callers that would otherwise build a string (or walk the tree) only to
-- throw it away on a live server.
function CombatLog.hitsOn(): boolean
	return ENABLED
end

-- One line per ActionState change.
function CombatLog.state(model: Instance, from: string, to: string, cause: string?)
	if STATES_ENABLED then
		print(`[State] {name(model)}: {from} -> {to}{if cause then ` ({cause})` else ""}`)
	end
end

-- Always on (also live servers): suspicious movement. Callers throttle it.
function CombatLog.suspicious(model: Instance, detail: string)
	warn(`[Suspicious] {name(model)}: {detail}`)
end

return CombatLog
