--!strict
-- Player settings (Gauche), client only, for this session: music and effects volume (0-10),
-- camera shake on/off, UI size. Other modules read Settings.get() and listen to Settings.changed.
-- Volumes are applied straight to the SoundGroups by name (Music, CombatSFX, UiSFX).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig)
local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)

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

function Settings.set(key: string, value: any)
	local t = values :: any
	if t[key] == value then
		return
	end
	t[key] = value
	applyAll()
	changedEvent:Fire(key)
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
