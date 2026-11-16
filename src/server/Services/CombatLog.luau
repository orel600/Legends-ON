--!strict
-- One server output line per hit or rejection, for QA. Studio only, behind CombatConfig.Debug.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)

local ENABLED = RunService:IsStudio() and CombatConfig.Debug.Enabled and CombatConfig.Debug.LogHits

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

return CombatLog
