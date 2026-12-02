--!strict
-- Studio-only test hooks, for testers who can set attributes from the Studio command bar / MCP but
-- can't tap buttons or proximity prompts. Does nothing outside Studio.
-- On the SERVER, set an attribute on workspace (it is cleared again after use):
--   workspace:SetAttribute("Test_Errand", "Hilda")    -- every player "talks" to that giver once
--                                                     -- (takes the next errand, or turns it in)
--   workspace:SetAttribute("Test_SkipTutorial", true) -- every player's tutorial marked done
--   workspace:SetAttribute("Test_Clock", 21)          -- pins the town clock to that hour (clear = real cycle)
--   workspace:SetAttribute("Test_WakeBoss", true)     -- the open-world boss wakes on the next tick
--   workspace:SetAttribute("Test_ClassPicker", true)  -- opens (false: closes) every player's class
--                                                     -- picker (client CharacterSelect reads it)
--   workspace:SetAttribute("Test_GiveXp", 5000)      -- every player gains that much XP (levels up)
--   workspace:SetAttribute("Test_StatsPanel", true)   -- opens (false: closes) the hero stats screen
--   workspace:SetAttribute("Test_Stat", "Might")      -- every player spends 1 point there (like "+")
--   workspace:SetAttribute("Test_StatReset", true)    -- every player resets points (pays like the button)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ErrandService = require(script.Parent.ErrandService)
local HeroStatsService = require(script.Parent.HeroStatsService)
local LevelService = require(script.Parent.LevelService)
local PlayerData = require(script.Parent.PlayerData)
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local WildEliteService = require(script.Parent.WildEliteService)

local StudioTestHooks = {}

local DONE_STEP = 99 -- past the last tutorial step (4 today; PR #30 may add steps)

-- Hooks whose attribute is STATE and not a one-shot command: they stay set until someone clears
-- them. Everything else is cleared as soon as it has run, so setting it again re-fires it.
local KEEPS_VALUE: { [string]: boolean } = {
	Test_ClassPicker = true,
	Test_StatsPanel = true,
	[TownClock.TestAttribute] = true,
}

local function on(name: string, handler: (value: any) -> ())
	workspace:GetAttributeChangedSignal(name):Connect(function()
		local value = workspace:GetAttribute(name)
		if value == nil then
			return
		end
		local ok, err = pcall(handler, value)
		if not ok then
			warn(`StudioTestHooks {name}: {err}`)
		end
		if not KEEPS_VALUE[name] then
			workspace:SetAttribute(name, nil)
		end
	end)
end

function StudioTestHooks.start()
	if not RunService:IsStudio() then
		return
	end
	on("Test_Errand", function(giverId: any)
		for _, player in Players:GetPlayers() do
			print(
				`StudioTestHooks: {player.Name} talks to {giverId}:`,
				ErrandService.debugTalk(player, tostring(giverId))
			)
		end
	end)
	-- The clock itself is read straight from this attribute by TownClock, on the server AND on every
	-- client, so this hook only checks the value and says what it did. Clearing the attribute puts
	-- everyone back on the real cycle; nothing here has to undo anything.
	on(TownClock.TestAttribute, function(hour: any)
		if type(hour) ~= "number" or hour < 0 or hour >= 24 then
			warn(`StudioTestHooks {TownClock.TestAttribute}: {hour} is not an hour (0 to 23.99); cleared`)
			workspace:SetAttribute(TownClock.TestAttribute, nil)
			return
		end
		local part = if TownClock.isNight(hour) then "night" else "day"
		print(`StudioTestHooks: clock pinned to {string.format("%.2f", hour)} ({part}); clear it for the real cycle`)
	end)
	on("Test_SkipTutorial", function()
		for _, player in Players:GetPlayers() do
			local data = PlayerData.get(player)
			if data then
				data.TutorialStep = DONE_STEP
			end
			player:SetAttribute("TutorialStep", DONE_STEP)
		end
	end)
	on("Test_WakeBoss", function()
		WildEliteService.debugWakeBoss()
	end)
	on("Test_GiveXp", function(amount: any)
		for _, player in Players:GetPlayers() do
			LevelService.addXp(player, tonumber(amount) or 0, "studio test")
		end
	end)
	on("Test_StatsPanel", function(open: any)
		for _, player in Players:GetPlayers() do
			player:SetAttribute("Test_StatsPanel", open == true)
		end
	end)
	on("Test_Stat", function(statId: any)
		for _, player in Players:GetPlayers() do
			print(
				`StudioTestHooks: {player.Name} +1 {statId}:`,
				HeroStatsService.request(player, "Add", tostring(statId))
			)
		end
	end)
	on("Test_StatReset", function()
		for _, player in Players:GetPlayers() do
			print(`StudioTestHooks: {player.Name} stat reset:`, HeroStatsService.request(player, "Reset"))
		end
	end)
	on("Test_ClassPicker", function(open: any)
		for _, player in Players:GetPlayers() do
			player:SetAttribute("Test_ClassPicker", open == true)
		end
	end)
end

return StudioTestHooks
