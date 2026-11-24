--!strict
-- Player settings (Gauche): music and effects volume (0-10), camera shake on/off, UI size.
-- Saved on the server (PrefsService): loaded once from the player attribute "SavedSettings" (JSON),
-- each change sent with "SettingsSave" (debounced per key). Other modules read Settings.get() and listen to Settings.changed.
-- Volumes are applied straight to the SoundGroups by name (Music, CombatSFX, UiSFX).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig)
local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local Net = require(ReplicatedStorage.Shared.Net)

export type Values = {
	Music: number, -- 0..10
	Effects: number, -- 0..10
	Shake: boolean,
	UiSize: string, -- "Small" | "Normal" | "Large"
}

local values: Values = {
	Music = 7,
	Effects = 8,
	Shake = true,
	UiSize = "Normal",
}

local changedEvent = Instance.new("BindableEvent")

local Settings = {
	changed = changedEvent.Event, -- fires (key: string)
}

-- Group name -> its base volume at level 10.
local function baseVolumes(): { [string]: number }
	return {
		Music = AudioConfig.MusicVolume / 0.7, -- the default level (7) gives the configured volume
		CombatSFX = SoundConfig.MasterVolume / 0.8,
		UiSFX = AudioConfig.UiVolume / 0.8,
	}
end

local function applyGroup(group: Instance)
	if not group:IsA("SoundGroup") then
		return
	end
	local base = baseVolumes()[group.Name]
	if not base then
		return
	end
	local level = if group.Name == "Music" then values.Music else values.Effects
	group.Volume = base * level / 10
end

local function applyAll()
	for _, child in SoundService:GetChildren() do
		applyGroup(child)
	end
end
SoundService.ChildAdded:Connect(function(child: Instance)
	task.defer(applyGroup, child) -- after its creator set its own volume
end)

function Settings.get(): Values
	return values
end

local SAVE_DELAY = 0.5
local saveTokens: { [string]: number } = {}

local function save(key: string)
	saveTokens[key] = (saveTokens[key] or 0) + 1
	local token = saveTokens[key]
	task.delay(SAVE_DELAY, function()
		if saveTokens[key] == token then
			pcall(function()
				Net.getEvent("SettingsSave"):FireServer(key, (values :: any)[key])
			end)
		end
	end)
end

local function assign(key: string, value: any): boolean
	local t = values :: any
	if t[key] == value or type(t[key]) ~= type(value) then
		return false
	end
	t[key] = value
	applyAll()
	changedEvent:Fire(key)
	return true
end

function Settings.set(key: string, value: any)
	if assign(key, value) then
		save(key)
	end
end

-- The saved values arrive as a player attribute once the server loaded this player's data.
local function loadSaved()
	local raw = Players.LocalPlayer:GetAttribute("SavedSettings")
	if type(raw) ~= "string" then
		return false
	end
	local ok, saved = pcall(HttpService.JSONDecode, HttpService, raw)
	if ok and type(saved) == "table" then
		for key, value in saved do
			assign(key, value) -- no save back: these came from the server
		end
	end
	return true
end
if not loadSaved() then
	local connection: RBXScriptConnection
	connection = Players.LocalPlayer:GetAttributeChangedSignal("SavedSettings"):Connect(function()
		if loadSaved() then
			connection:Disconnect()
		end
	end)
end

-- The UI scale for this screen and the chosen size: phones get smaller, big screens a bit bigger.
function Settings.uiScale(): number
	local look = UiConfig.Scaling
	local camera = workspace.CurrentCamera
	local short = if camera then math.min(camera.ViewportSize.X, camera.ViewportSize.Y) else look.ReferenceShortSide
	local scale = math.clamp(short / look.ReferenceShortSide, look.MinScale, look.MaxScale)
	return scale * (look.SizeSteps[values.UiSize] or 1)
end

applyAll()

return Settings
