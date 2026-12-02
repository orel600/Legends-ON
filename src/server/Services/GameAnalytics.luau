--!strict
-- Player analytics (Asta 4, Nir 30.11): sends Roblox AnalyticsService events so the Creator Hub
-- dashboard shows where new players stop playing. Numbers and event names: AnalyticsConfig.
--   * Onboarding funnel (once per player): Joined -> TutorialStarted -> LeftTown -> FirstWildKill
--     -> TutorialDone, driven by the saved first-time tutorial step (PrefsService.onTutorialStep).
--   * "First_*" custom events, once per player ever (saved in PlayerData.Firsts).
--   * LevelUp, ZoneEntered_<zone> (once per session per zone), SessionMinutes, TutorialSkipped,
--     DailyClaim custom events.
--   * Economy events for every coin earned / spent (RewardService.onCoins, AnalyticsConfig.Economy).
-- Also mirrors player attribute "WildKills" (this session's creature kills outside the arena):
-- the client tutorial uses it to finish its "defeat a creature" step.
-- Every Roblox call is wrapped: analytics can never break the game.

local AnalyticsService = game:GetService("AnalyticsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnalyticsConfig = require(ReplicatedStorage.Shared.Config.AnalyticsConfig)
local GatherConfig = require(ReplicatedStorage.Shared.Config.GatherConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local ErrandService = require(script.Parent.ErrandService)
local HealthService = require(script.Parent.HealthService)
local KillCredit = require(script.Parent.KillCredit)
local LevelService = require(script.Parent.LevelService)
local PlayerData = require(script.Parent.PlayerData)
local PlayerService = require(script.Parent.PlayerService)
local PrefsService = require(script.Parent.PrefsService)
local RewardService = require(script.Parent.RewardService)
local WildService = require(script.Parent.WildService)

local Firsts = AnalyticsConfig.Firsts
local Events = AnalyticsConfig.Events
local DONE_STEP = UiConfig.Tutorial.DoneStep
local SKIP_STEP = UiConfig.Tutorial.SkipStep

local GameAnalytics = {}

type Session = {
	joinedAt: number, -- os.clock()
	zones: { [string]: boolean }, -- zones already reported this session
	newPlayer: boolean, -- tutorial not finished yet: the onboarding funnel is only for them
}
local sessions: { [Player]: Session } = {}

local function minutesIn(player: Player): number
	local session = sessions[player]
	return if session then math.floor((os.clock() - session.joinedAt) / 60) else 0
end

-- Custom event (value optional). Never throws.
function GameAnalytics.event(player: Player, name: string, value: number?)
	if not AnalyticsConfig.Enabled or not player.Parent then
		return
	end
	local ok, err = pcall(function()
		AnalyticsService:LogCustomEvent(player, name, value or 1)
	end)
	if not ok then
		warn(`GameAnalytics: {name} failed: {err}`)
	end
end

-- Sends a "First_*" event the first time ever for this player (saved), else nothing.
function GameAnalytics.first(player: Player, name: string)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	if type(data.Firsts) ~= "table" then
		data.Firsts = {}
	end
	if data.Firsts[name] then
		return
	end
	data.Firsts[name] = true
	GameAnalytics.event(player, name, minutesIn(player))
end

local function funnel(player: Player, step: number)
	local session = sessions[player]
	local name = AnalyticsConfig.OnboardingSteps[step]
	if not AnalyticsConfig.Enabled or not name or not session or not session.newPlayer then
		return
	end
	local ok, err = pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
	end)
	if not ok then
		warn(`GameAnalytics: onboarding step {step} failed: {err}`)
	end
end

-- TutorialStep (1..DoneStep) -> onboarding funnel step (2..5). A skip saves SkipStep instead.
local function onTutorialStep(player: Player, oldStep: number, newStep: number)
	if newStep >= SKIP_STEP then
		GameAnalytics.event(player, Events.TutorialSkipped, oldStep)
		return
	end
	for step = oldStep + 1, math.min(newStep, DONE_STEP) do
		funnel(player, step + 1)
	end
end

local function onZone(player: Player)
	local zone = player:GetAttribute("Zone")
	local session = sessions[player]
	if type(zone) ~= "string" or not session or session.zones[zone] then
		return
	end
	session.zones[zone] = true
	GameAnalytics.first(player, AnalyticsConfig.FirstZonePrefix .. zone)
	GameAnalytics.event(player, Events.ZoneEntered .. zone, minutesIn(player))
end

local function watchGather(player: Player)
	for _, item in GatherConfig.ItemOrder do
		local last = player:GetAttribute(item)
		player:GetAttributeChangedSignal(item):Connect(function()
			local now = player:GetAttribute(item)
			if type(now) == "number" and type(last) == "number" and now > last then
				GameAnalytics.first(player, Firsts.Gather)
			end
			last = now
		end)
	end
end

-- Coin change -> Roblox economy event (source when earned, sink when spent).
local function onCoins(player: Player, delta: number, balance: number, reason: string)
	if not AnalyticsConfig.Enabled or delta == 0 or not player.Parent then
		return
	end
	local Economy = AnalyticsConfig.Economy
	local sku = if delta > 0 then Economy.Fallback.Earn else Economy.Fallback.Spend
	local kind = if delta > 0 then "Gameplay" else "Shop"
	for _, rule in Economy.Rules do
		if string.find(reason, rule.Pattern) then
			sku, kind = rule.Sku, rule.Type
			break
		end
	end
	local flow = if delta > 0 then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink
	local ok, err = pcall(function()
		AnalyticsService:LogEconomyEvent(player, flow, Economy.Currency, math.abs(delta), balance, kind, sku)
	end)
	if not ok then
		warn(`GameAnalytics: economy event failed: {err}`)
	end
end

-- Register before PlayerData.start() / PlayerService.start() (onLoaded / onLeave hooks).
function GameAnalytics.start()
	PlayerData.onLoaded(function(player: Player, data)
		if type(data.Firsts) ~= "table" then
			data.Firsts = {}
		end
		-- Roblox counts each funnel step once per player, so a returning half-way player is fine.
		local step = if type(data.TutorialStep) == "number" then data.TutorialStep else 0
		sessions[player] = { joinedAt = os.clock(), zones = {}, newPlayer = step < DONE_STEP }
		player:SetAttribute("WildKills", 0)
		funnel(player, 1)
		watchGather(player)
		player:GetAttributeChangedSignal("Zone"):Connect(function()
			onZone(player)
		end)
		onZone(player)
	end)

	PlayerService.onLeave(function(player: Player)
		local session = sessions[player]
		if session then
			local seconds = os.clock() - session.joinedAt
			if seconds >= AnalyticsConfig.MinSessionSeconds then
				GameAnalytics.event(player, Events.Session, math.max(1, math.floor(seconds / 60)))
			end
		end
		sessions[player] = nil
	end)

	PrefsService.onTutorialStep(onTutorialStep)

	HealthService.onDied(function(target: HealthService.Combatant, info: HealthService.DamageInfo?)
		if target.team ~= "Creatures" then
			return
		end
		for _, player in KillCredit.credited(target, info) do -- wild helpers count too
			GameAnalytics.first(player, Firsts.Kill)
			if target.model:GetAttribute("RunId") == WildConfig.RunId then
				local kills = player:GetAttribute("WildKills")
				player:SetAttribute("WildKills", (if type(kills) == "number" then kills else 0) + 1)
			end
		end
	end)

	WildService.onCampCleared(function(player: Player, _campId: string, _night: boolean)
		GameAnalytics.first(player, Firsts.CampClear)
	end)

	ErrandService.onDone(function(player: Player, _errandId: string)
		GameAnalytics.first(player, Firsts.Errand)
	end)

	LevelService.onLevelUp(function(player: Player, newLevel: number, _oldLevel: number)
		GameAnalytics.first(player, Firsts.LevelUp)
		GameAnalytics.event(player, Events.LevelUp, newLevel)
	end)

	RewardService.onCoins(onCoins)

	RewardService.onProgress(function(player: Player, kind: string, _amount: number)
		if kind == "WaveCleared" then
			GameAnalytics.first(player, Firsts.ArenaWave)
		end
	end)
end

return GameAnalytics
