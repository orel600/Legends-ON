--!strict
-- Music per zone + victory/defeat stings + UI sounds (Gauche). Client only, never sends anything.
-- Zone: Boss while a Boss-role creature of the run lives, else the stage's track while a run is on
-- (Stage_Number, from AudioConfig.StageZones), else the player's Zone (Town / TownNight / Meadow). Tracks crossfade; between waves the fight
-- track plays quieter; a sting ducks the music while it plays.
-- UI sounds: MusicDirector.playUi(name) for other HUD modules, plus coin gains, forge levels and
-- wave starts heard here from the server's attributes / StageEvents. M mutes the music.

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local Settings = require(script.Parent.Settings)

type Track = AudioConfig.Track

local MusicDirector = {}

local uiGroup: SoundGroup? = nil
local resolved: { [Track]: Sound | false } = {} -- false = tried, nothing loaded
local lastUi: { [string]: number } = {}

local function group(name: string, volume: number): SoundGroup
	local g = Instance.new("SoundGroup")
	g.Name = name
	g.Volume = volume
	g.Parent = SoundService
	return g
end

-- First candidate id that loads, as a Sound in `parent`; nil if none (cached either way).
local function resolve(track: Track, parent: SoundGroup, looped: boolean): Sound?
	local cached = resolved[track]
	if cached ~= nil then
		return if cached then cached else nil
	end
	for _, id in track.Ids do
		local sound = Instance.new("Sound")
		sound.SoundId = `rbxassetid://{id}`
		sound.Looped = looped
		sound.Volume = 0
		sound.SoundGroup = parent
		local loaded = false
		pcall(function()
			ContentProvider:PreloadAsync({ sound }, function(_, status: Enum.AssetFetchStatus)
				loaded = status == Enum.AssetFetchStatus.Success
			end)
		end)
		if loaded then
			sound.Parent = parent
			resolved[track] = sound
			return sound
		end
		sound:Destroy()
	end
	resolved[track] = false
	return nil
end

function MusicDirector.playUi(name: string)
	local track = AudioConfig.Ui[name]
	local g = uiGroup
	if not track or not g then
		return
	end
	local now = os.clock()
	if now - (lastUi[name] or -math.huge) < AudioConfig.UiCooldown then
		return
	end
	lastUi[name] = now
	task.spawn(function()
		local template = resolve(track, g, false)
		if template then
			local sound = template:Clone()
			sound.Volume = track.Volume
			sound.Parent = g
			sound.Ended:Once(function()
				sound:Destroy()
			end)
			sound:Play()
		end
	end)
end

local function attr(name: string): any
	return ReplicatedStorage:GetAttribute(name)
end

local function bossAlive(): boolean
	for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
		local typeId = instance:GetAttribute("Creature")
		local def = if type(typeId) == "string" then (WaveConfig.CreatureTypes :: any)[typeId] else nil
		if def and def.Role == "Boss" then
			local health = instance:GetAttribute(CombatConfig.HealthAttribute)
			if type(health) ~= "number" or health > 0 then
				return true
			end
		end
	end
	return false
end

-- Finral's day/night clock, only if that module exists in this build.
local townClock: any = nil
do
	local module = ReplicatedStorage:WaitForChild("Shared"):FindFirstChild("TownClock")
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		townClock = if ok then result else nil
	end
end

local function outOfRunZone(): string
	local zone = Players.LocalPlayer:GetAttribute("Zone")
	if zone == "Meadow" then
		return "Meadow"
	end
	if WorldZones.isWorldZone(zone) then
		return if AudioConfig.Music[zone] then zone else "Meadow" -- a zone's own track once one is picked
	end
	if townClock and type(townClock.isNight) == "function" then
		local ok, night = pcall(townClock.isNight, game:GetService("Lighting").ClockTime)
		if ok and night then
			return "TownNight"
		end
	end
	return "Town"
end

local function currentZone(): string
	local state = attr("Stage_State")
	local zone = Players.LocalPlayer:GetAttribute("Zone")
	if state == nil or state == "Idle" or state == "Won" or WorldZones.isOverworld(zone) then
		return outOfRunZone() -- also: a player still in town while others run a stage
	end
	if state == "Wave" and bossAlive() then
		return "Boss"
	end
	local stage = attr("Stage_Number")
	return if type(stage) == "number" then AudioConfig.StageZones[stage] or "Stage1" else "Stage1"
end

function MusicDirector.start()
	local music = group("Music", AudioConfig.MusicVolume)
	local ui = group("UiSFX", AudioConfig.UiVolume)
	uiGroup = ui
	for _, track in AudioConfig.Ui do -- preload so the first play is on time
		task.spawn(resolve, track, ui, false)
	end

	-- M mutes / unmutes the music (UI sounds stay), through Settings so the settings panel agrees.
	local mutedLevel = 7
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == AudioConfig.MuteKey then
			local level = Settings.get().Music
			if level > 0 then
				mutedLevel = level
				Settings.set("Music", 0)
			else
				Settings.set("Music", mutedLevel)
			end
		end
	end)

	-- Music: each playing track has a target volume; Heartbeat moves volumes towards targets.
	local playing: { [Sound]: { target: number, base: number } } = {}
	local zone: string? = nil
	local duckUntil = 0

	local function switchTo(newZone: string)
		if newZone == zone then
			return
		end
		zone = newZone
		for _, entry in playing do
			entry.target = 0
		end
		local track = AudioConfig.Music[newZone]
		if not track then
			return
		end
		task.spawn(function()
			local sound = resolve(track, music, true)
			if not sound or zone ~= newZone then
				return
			end
			local entry = playing[sound]
			if entry then
				entry.target = track.Volume
			else
				playing[sound] = { target = track.Volume, base = track.Volume }
				sound.Volume = 0
				sound.TimePosition = 0
			end
			if not sound.IsPlaying then
				sound:Play()
			end
		end)
	end

	local function sting(name: string)
		local track = AudioConfig.Stings[name]
		if not track then
			return
		end
		task.spawn(function()
			local template = resolve(track, music, false)
			if not template then
				return
			end
			local sound = template:Clone()
			sound.Volume = track.Volume
			sound.Parent = music
			sound.Ended:Once(function()
				sound:Destroy()
			end)
			sound:Play()
			duckUntil = os.clock() + math.max(sound.TimeLength, 2)
		end)
	end

	local zoneCheck = 0
	RunService.Heartbeat:Connect(function(dt: number)
		zoneCheck -= dt
		if zoneCheck <= 0 then
			zoneCheck = 0.5
			switchTo(currentZone())
		end
		local scale = 1
		if attr("Stage_State") == "Pause" then
			scale = AudioConfig.PauseVolumeScale
		end
		if os.clock() < duckUntil then
			scale = math.min(scale, AudioConfig.StingDuckVolume)
		end
		local step = dt / AudioConfig.CrossfadeSeconds
		for sound, entry in playing do
			local goal = entry.target * scale
			local volume = sound.Volume
			if volume < goal then
				sound.Volume = math.min(goal, volume + step * entry.base)
			elseif volume > goal then
				sound.Volume = math.max(goal, volume - step * entry.base)
			end
			if entry.target == 0 and sound.Volume <= 0 then
				sound:Stop()
				playing[sound] = nil
			end
		end
	end)

	Net.getEvent("StageEvent").OnClientEvent:Connect(function(kind: any)
		if kind == "RunWon" then
			sting("Victory")
		elseif kind == "RunLost" then
			sting("Defeat")
		elseif kind == "StageCleared" then
			MusicDirector.playUi("LevelUp")
		elseif kind == "WaveStarted" then
			MusicDirector.playUi("Wave")
		end
	end)

	-- Coins in, forge / armor level up: read the player's server-set attributes.
	local player = Players.LocalPlayer
	local watched = { Coins = "Coins", ForgeLevel = "ForgeUp", ArmorLevel = "ForgeUp" }
	for attribute, sound in watched do
		local last = player:GetAttribute(attribute)
		player:GetAttributeChangedSignal(attribute):Connect(function()
			local value = player:GetAttribute(attribute)
			if type(value) == "number" and type(last) == "number" and value > last then
				MusicDirector.playUi(sound)
				if sound == "ForgeUp" then
					MusicDirector.playUi("LevelUp")
				end
			end
			last = value
		end)
	end
end

return MusicDirector
