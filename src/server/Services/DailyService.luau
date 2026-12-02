--!strict
-- Daily login streak (Asta 4, Nir 30.11). Numbers: DailyConfig. Saved in PlayerData.Daily:
-- { LastDay = UTC day number of the last claim (0 = never), Streak = days in a row so far }.
-- Mirrored to the player as attributes:
--   DailyClaimable (bool)  - a reward waits today
--   DailyDay (number)      - which day of the 7-day row today's reward is (1..#Rewards)
--   DailyStreak (number)   - the streak today's claim makes (shown on the card)
-- Client -> server "DailyClaim" (no arguments): the server checks the day and pays. Nothing is
-- trusted from the client; claiming twice in a day does nothing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DailyConfig = require(ReplicatedStorage.Shared.Config.DailyConfig)
local AnalyticsConfig = require(ReplicatedStorage.Shared.Config.AnalyticsConfig)
local GameAnalytics = require(script.Parent.GameAnalytics)
local LevelService = require(script.Parent.LevelService)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(script.Parent.Remotes)
local RewardService = require(script.Parent.RewardService)

local DailyService = {}

type Saved = { LastDay: number, Streak: number }

local function today(): number
	return os.time() // 86400 -- UTC day number (same clock as the daily quests)
end

local function saved(player: Player): Saved?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	local d = data.Daily
	if type(d) ~= "table" or type(d.LastDay) ~= "number" or type(d.Streak) ~= "number" then
		d = { LastDay = 0, Streak = 0 }
		data.Daily = d
	end
	return d :: Saved
end

-- The streak a claim today would make (yesterday claimed = +1, else back to 1).
local function nextStreak(d: Saved, day: number): number
	return if d.LastDay == day - 1 then d.Streak + 1 else 1
end

local function rowDay(streak: number): number
	return (streak - 1) % #DailyConfig.Rewards + 1
end

local function publish(player: Player)
	local d = saved(player)
	if not d then
		return
	end
	local day = today()
	local claimable = d.LastDay < day
	local streak = if claimable then nextStreak(d, day) else d.Streak
	player:SetAttribute("DailyClaimable", claimable)
	player:SetAttribute("DailyStreak", streak)
	player:SetAttribute("DailyDay", rowDay(math.max(streak, 1)))
end

local function claim(player: Player)
	local d = saved(player)
	local day = today()
	if not d or d.LastDay >= day then
		return
	end
	local streak = nextStreak(d, day)
	d.LastDay = day
	d.Streak = streak
	local reward = DailyConfig.Rewards[rowDay(streak)]
	RewardService.addCoins(player, reward.Coins, "daily")
	if reward.Xp then
		LevelService.addXp(player, reward.Xp, "Daily")
	end
	publish(player)
	GameAnalytics.first(player, AnalyticsConfig.Firsts.DailyClaim)
	GameAnalytics.event(player, AnalyticsConfig.Events.DailyClaim, streak)
end

local function noArgs(...: any): boolean
	return select("#", ...) == 0
end

-- Register before PlayerData.start() and before Remotes.publish().
function DailyService.start()
	PlayerData.onLoaded(function(player: Player, _data)
		publish(player)
	end)
	Remotes.onEvent("DailyClaim", noArgs, claim)
	-- TEST BRANCH ONLY, NEVER MERGE (test/failed-service-probe, for QUINN on feat/failed-service-flag).
	-- MAX 2.12: the failure sits AFTER the remote is registered, which is the case worth testing - a
	-- service that half-started and left a live remote behind. The flag has to refuse that remote on
	-- the service's behalf; before the registration there was nothing to refuse.
	error("test/failed-service-probe: deliberate DailyService failure, after DailyClaim is registered")
	-- A server that stays up past midnight (UTC) offers everyone the next day's reward.
	task.spawn(function()
		local day = today()
		while true do
			task.wait(60)
			if today() ~= day then
				day = today()
				for _, player in Players:GetPlayers() do
					if PlayerData.get(player) then
						publish(player)
					end
				end
			end
		end
	end)
end

return DailyService
