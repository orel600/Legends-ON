--!strict
-- Studio-only test hooks, for testers who can set attributes from the Studio command bar / MCP but
-- can't tap buttons or proximity prompts. Does nothing outside Studio.
-- On the SERVER, set an attribute on workspace (it is cleared again after use):
--   workspace:SetAttribute("Test_Errand", "Hilda")    -- every player "talks" to that giver once
--                                                     -- (takes the next errand, or turns it in)
--   workspace:SetAttribute("Test_SkipTutorial", true) -- every player's tutorial marked done
--   workspace:SetAttribute("Test_WakeBoss", true)     -- the open-world boss wakes on the next tick
--   workspace:SetAttribute("Test_ClassPicker", true)  -- opens (false: closes) every player's class
--                                                     -- picker (client CharacterSelect reads it)
--   workspace:SetAttribute("Test_GiveXp", 5000)      -- every player gains that much XP (levels up)
--   workspace:SetAttribute("Test_StatsPanel", true)   -- opens (false: closes) the hero stats screen
--   workspace:SetAttribute("Test_Stat", "Might")      -- every player spends 1 point there (like "+")
--   workspace:SetAttribute("Test_StatReset", true)    -- every player resets points (pays like the button)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ErrandService = require(script.Parent.ErrandService)
local HeroStatsService = require(script.Parent.HeroStatsService)
local LevelService = require(script.Parent.LevelService)
local PlayerData = require(script.Parent.PlayerData)
local WildEliteService = require(script.Parent.WildEliteService)

local StudioTestHooks = {}

local DONE_STEP = 99 -- past the last tutorial step (4 today; PR #30 may add steps)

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
		if name ~= "Test_ClassPicker" and name ~= "Test_StatsPanel" then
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
