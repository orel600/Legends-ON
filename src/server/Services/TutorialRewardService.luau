--!strict
-- First-time tutorial rewards (Asta 4, Kat's onboarding research 30.11): a small win at every
-- step, so a new player earns coins + XP within ~20 seconds, before any fight. Numbers:
-- UiConfig.Tutorial.Rewards. The client only reports its step (PrefsService); this service pays
-- only when the server can see the proof itself:
--   step 2 (at the gate)    - the character stands near the Gate landmark
--   step 3 (a wild kill)    - player attribute WildKills > 0 (set by GameAnalytics on the server)
--   step 4 (gathered loot)  - PlayerData.Firsts has First_Gather (GameAnalytics)
-- Steps only move forward and a skip pays nothing, so each reward is paid at most once.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnalyticsConfig = require(ReplicatedStorage.Shared.Config.AnalyticsConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local LevelService = require(script.Parent.LevelService)
local ArenaService = require(script.Parent.ArenaService)
local HealthService = require(script.Parent.HealthService)
local PlayerData = require(script.Parent.PlayerData)
local PrefsService = require(script.Parent.PrefsService)
local RewardService = require(script.Parent.RewardService)

local Tutorial = UiConfig.Tutorial

local TutorialRewardService = {}

-- A player still learning: tutorial not finished or skipped, and a low level (so leaving the last
-- step undone can't keep the newcomer shield forever).
function TutorialRewardService.isNewcomer(player: Player): boolean
	local step = player:GetAttribute("TutorialStep")
	if type(step) ~= "number" or step >= Tutorial.DoneStep then
		return false
	end
	local level = player:GetAttribute("Level")
	return type(level) ~= "number" or level <= Tutorial.NewcomerMaxLevel
end

-- Asta 5 (first minute): creatures hit a newcomer softer in the open world, so the first fight is a
-- win, not a death and a long walk back. Arena runs are untouched.
local function newcomerDamage(target: HealthService.Combatant, amount: number, info: HealthService.DamageInfo): number
	local player = target.player
	if not player or info.attackerPlayer ~= nil then
		return amount
	end
	-- the hit player's own spot, not the server-wide run state: another party's run must not turn
	-- the shield off for a newcomer out in the meadow
	if ArenaService.isInArena(target.model:GetPivot().Position, WaveConfig.Limits.FallDepth) then
		return amount
	end
	if TutorialRewardService.isNewcomer(player) then
		-- Studio 1.12: 6 night biters still beat an idle Lv1 hero at x0.3, so a newcomer also never
		-- drops below NewcomerMinHealth: the first fight can hurt, but never ends in a walk back
		local floor = math.max(0, target.health - Tutorial.NewcomerMinHealth)
		return math.min(amount * Tutorial.NewcomerDamageScale, floor)
	end
	return amount
end

local function atGate(player: Player): boolean
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return false
	end
	for _, landmark in CollectionService:GetTagged("Landmark") do
		if landmark:GetAttribute("Kind") == "Gate" then
			local position = if landmark:IsA("BasePart")
				then landmark.Position
				elseif landmark:IsA("Model") then landmark:GetPivot().Position
				else nil
			if position then
				local flat = Vector3.new(position.X - root.Position.X, 0, position.Z - root.Position.Z)
				if flat.Magnitude <= Tutorial.GateProofStuds then
					return true
				end
			end
		end
	end
	return false
end

local function proven(player: Player, step: number): boolean
	if step == 2 then
		return atGate(player)
	elseif step == 3 then
		local kills = player:GetAttribute("WildKills")
		return type(kills) == "number" and kills > 0
	elseif step == 4 then
		local data = PlayerData.get(player)
		local firsts = if data then data.Firsts else nil
		return type(firsts) == "table" and firsts[AnalyticsConfig.Firsts.Gather] == true
	end
	return false
end

local function onStep(player: Player, oldStep: number, newStep: number)
	if newStep >= Tutorial.SkipStep then
		return -- skipped: no rewards
	end
	for step = oldStep + 1, math.min(newStep, Tutorial.DoneStep) do
		local reward = Tutorial.Rewards[step]
		if reward and proven(player, step) then
			RewardService.addCoins(player, reward.Coins, "tutorial")
			LevelService.addXp(player, reward.Xp, "Tutorial")
			RewardService.notify(player, `{reward.Text}  +{reward.Coins} coins`)
		end
	end
end

function TutorialRewardService.start()
	PrefsService.onTutorialStep(onStep)
	HealthService.addDamageModifier("newcomer", newcomerDamage)
end

return TutorialRewardService
