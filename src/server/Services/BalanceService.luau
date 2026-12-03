--!strict
-- Applies BalanceConfig: the director asks it for health / count multipliers when a wave starts and
-- tells it the wave's stage and player count; a damage modifier scales creature and hazard damage to
-- players for that wave.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BalanceConfig = require(ReplicatedStorage.Shared.Config.BalanceConfig)
local HealthService = require(script.Parent.HealthService)

local BalanceService = {}

local currentStage = 1
local currentPlayers = 1

local function pick(list: { number }, players: number): number
	if #list == 0 then
		return 1
	end
	return list[math.clamp(players, 1, #list)]
end

-- On in BalanceConfig (everywhere, live included: kept false), in Studio (StudioAlways: a dev
-- place), or for one place via a Workspace attribute (the "save test place" workflow sets it on
-- Nir's test place). Read per call, so a place attribute set after start still counts.
local function soloEnabled(): boolean
	local solo = BalanceConfig.SoloLaterStages
	if solo.Enabled or (solo.StudioAlways and RunService:IsStudio()) then
		return true
	end
	return workspace:GetAttribute(solo.PlaceAttribute) == true
end

local function solo(stage: number, players: number): boolean
	return soloEnabled() and stage >= 2 and players <= 1
end

-- May a party this small enter / continue into a stage that asks for more players?
function BalanceService.soloAllowed(): boolean
	return soloEnabled()
end

local function scaleOf(stage: number, players: number, field: "Health" | "Damage" | "Count"): number
	local stageScale = BalanceConfig.Stages[stage]
	local value = if stageScale then pick(stageScale[field], players) else 1
	if solo(stage, players) then
		value *= (BalanceConfig.SoloLaterStages :: any)[field]
	end
	return value
end

function BalanceService.healthScale(stage: number, players: number): number
	return scaleOf(stage, players, "Health")
end

-- A spawn group's count after the multiplier (a group that sends any creature still sends one).
function BalanceService.count(count: number, stage: number, players: number): number
	if count <= 0 then
		return 0
	end
	return math.max(1, math.floor(count * scaleOf(stage, players, "Count") + 0.5))
end

-- The director calls this at every wave start (damage to players follows the wave's numbers).
function BalanceService.setWave(stage: number, players: number)
	currentStage = stage
	currentPlayers = players
end

local function isCreatureHit(info: HealthService.DamageInfo): boolean
	if info.attackerPlayer ~= nil then
		return false
	end
	if info.actionId == "Hazard" then
		return true
	end
	local attacker = info.attacker
	if attacker then
		local combatant = HealthService.get(attacker)
		return combatant ~= nil and combatant.team ~= "Players"
	end
	-- stage 3 death blasts / mortars land after their creature may be gone: their ids say so
	return type(info.actionId) == "string"
		and (info.actionId:match("_Blast$") or info.actionId:match("_Mortar$")) ~= nil
end

local function playerDamage(target: HealthService.Combatant, amount: number, info: HealthService.DamageInfo): number
	if target.player == nil or not isCreatureHit(info) then
		return amount
	end
	-- arena creatures only: open-world ones (negative RunId) are not part of the run's balance
	local runId = if info.attacker then info.attacker:GetAttribute("RunId") else nil
	if type(runId) ~= "number" or runId < 0 then
		return amount
	end
	local scale = scaleOf(currentStage, currentPlayers, "Damage")
	return if scale == 1 then amount else amount * scale
end

function BalanceService.start()
	HealthService.addDamageModifier("balance", playerDamage)
end

return BalanceService
