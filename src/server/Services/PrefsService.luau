--!strict
-- Saved player preferences (Gauche): the client's settings (volumes, camera shake, UI size) and
-- how far the first-time tutorial got. Both are cosmetic: nothing here touches gameplay.
-- Clients read player attributes "SavedSettings" (JSON) and "TutorialStep" (number) once loaded,
-- and send "SettingsSave" (key, value) / "TutorialStep" (step). Every value is validated here.

local HttpService = game:GetService("HttpService")

local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(script.Parent.Remotes)

local PrefsService = {}

-- Tutorial-step listeners (GameAnalytics): called after a new, higher step is saved.
type StepListener = (player: Player, oldStep: number, newStep: number) -> ()
local stepListeners: { StepListener } = {}

function PrefsService.onTutorialStep(listener: StepListener)
	table.insert(stepListeners, listener)
end

local TUTORIAL_MAX_STEP = 20
local UI_SIZES = { Small = true, Normal = true, Large = true }

-- key -> is this value allowed?
local SETTINGS: { [string]: (any) -> boolean } = {
	Music = function(value: any): boolean
		return type(value) == "number" and value >= 0 and value <= 10 and math.floor(value) == value
	end,
	Effects = function(value: any): boolean
		return type(value) == "number" and value >= 0 and value <= 10 and math.floor(value) == value
	end,
	Shake = function(value: any): boolean
		return type(value) == "boolean"
	end,
	UiSize = function(value: any): boolean
		return type(value) == "string" and UI_SIZES[value] == true
	end,
}

local function publishSettings(player: Player, settings: { [string]: any })
	local clean = {}
	for key, value in settings do
		local check = SETTINGS[key]
		if check and check(value) then
			clean[key] = value
		end
	end
	player:SetAttribute("SavedSettings", HttpService:JSONEncode(clean))
end

local function validateSetting(key: any, value: any, ...: any): boolean
	return select("#", ...) == 0 and type(key) == "string" and SETTINGS[key] ~= nil and SETTINGS[key](value)
end

local function validateStep(step: any, ...: any): boolean
	return select("#", ...) == 0
		and type(step) == "number"
		and step >= 0
		and step <= TUTORIAL_MAX_STEP
		and math.floor(step) == step
end

-- Register before PlayerData.start() and before Remotes.publish().
function PrefsService.start()
	PlayerData.onLoaded(function(player: Player, data)
		if type(data.Settings) ~= "table" then
			data.Settings = {}
		end
		if type(data.TutorialStep) ~= "number" then
			data.TutorialStep = 0
		end
		publishSettings(player, data.Settings)
		player:SetAttribute("TutorialStep", data.TutorialStep)
	end)

	Remotes.onEvent("SettingsSave", validateSetting, function(player: Player, key: any, value: any)
		local data = PlayerData.get(player)
		if data and type(data.Settings) == "table" then
			data.Settings[key] = value
		end
	end)

	-- Tutorial progress only moves forward (a step the player already passed is ignored).
	Remotes.onEvent("TutorialStep", validateStep, function(player: Player, step: any)
		local data = PlayerData.get(player)
		local old = if data then data.TutorialStep or 0 else 0
		if data and step > old then
			data.TutorialStep = step
			player:SetAttribute("TutorialStep", step)
			for _, listener in stepListeners do
				task.spawn(listener, player, old, step)
			end
		end
	end)
end

return PrefsService
