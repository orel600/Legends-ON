--!strict
-- Stage difficulty for the whole server ("Normal" | "Nightmare"). Numbers in HubConfig.Difficulty.
-- Read by WaveDirector (creature health), RewardService (coins) and the damage modifier below.
-- Clients read ReplicatedStorage attribute Stage_Difficulty.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HubConfig = require(ReplicatedStorage.Shared.Config.HubConfig)
local HealthService = require(script.Parent.HealthService)

export type Mode = "Normal" | "Nightmare"

local DifficultyService = {}

local mode: Mode = "Normal"

local function settings()
	return HubConfig.Difficulty[mode]
end

function DifficultyService.get(): Mode
	return mode
end

-- Only call while no run is on (HubService checks).
function DifficultyService.set(newMode: Mode)
	mode = newMode
	ReplicatedStorage:SetAttribute("Stage_Difficulty", mode)
end

function DifficultyService.healthScale(): number
	return settings().HealthScale
end

function DifficultyService.coinScale(): number
	return settings().CoinScale
end

-- Creatures hit players harder on Nightmare.
local function creatureDamage(target: HealthService.Combatant, amount: number, info: HealthService.DamageInfo): number
	local scale = settings().DamageScale
	if scale == 1 or target.player == nil or info.attackerPlayer ~= nil or not info.attacker then
		return amount
	end
	local attacker = HealthService.get(info.attacker)
	if not attacker or attacker.team == "Players" then
		return amount
	end
	-- arena creatures only: open-world ones (negative RunId) keep normal damage during a run (audit 2.12)
	local runId = info.attacker:GetAttribute("RunId")
	if type(runId) ~= "number" or runId < 0 then
		return amount
	end
	return amount * scale
end

function DifficultyService.start()
	ReplicatedStorage:SetAttribute("Stage_Difficulty", mode)
	HealthService.addDamageModifier("difficulty", creatureDamage)
end

return DifficultyService
