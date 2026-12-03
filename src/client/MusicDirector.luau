--!strict
-- Music per zone + victory/defeat stings + UI sounds (Gauche). Client only, never sends anything.
-- Zone: Boss while a Boss-role creature of the run lives, else the stage's track while a run is on
-- (Stage_Number, from AudioConfig.StageZones), else the player's Zone (Town / TownNight / Meadow). Tracks crossfade; between waves the fight
-- track plays quieter; a sting ducks the music while it plays.
-- UI sounds: MusicDirector.playUi(name) for other HUD modules, plus coin gains, forge levels and
-- wave starts heard here from the server's attributes / StageEvents. N (AudioConfig.MuteKey) mutes the music.
-- Our own sounds (Zora 3): a track's Custom id (Config.CustomAudioIds) is tried before its library
-- ids. Our music files have a LoopEnd: a fresh copy starts LoopOverlap seconds before it and the
-- two crossfade, so no file ever loops on its own seam. Zone beds (AudioConfig.Ambience) loop under
-- the music outside runs; entering Frostfang / Ember plays its sting. playAt = 3D one-shots.

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig)
local CustomAudioIds = require(ReplicatedStorage.Shared.Config.CustomAudioIds)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local Settings = require(script.Parent.Settings)
local RunView = require(script.Parent.RunView)

type Track = AudioConfig.Track

local MusicDirector = {}

local uiGroup: SoundGroup? = nil
local musicGroup: SoundGroup? = nil
local creatureGroup: SoundGroup? = nil
local resolved: { [Track]: Sound | false } = {} -- false = tried, nothing loaded
local usedCustom: { [Track]: boolean } = {} -- the loaded sound is our own file
local duckUntil = 0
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
	local candidates: { number } = {}
	local customId = if track.Custom then CustomAudioIds.get(track.Custom) else nil
	if customId then
		table.insert(candidates, customId)
	end
	for _, id in track.Ids do
		table.insert(candidates, id)
	end
	for _, id in candidates do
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
			-- One-shots play as clones: the template stays out of the tree, so a play = one Sound.
			sound.Parent = if looped then parent else nil
			resolved[track] = sound
			usedCustom[track] = id == customId
			return sound
		end
		sound:Destroy()
	end
	resolved[track] = false
	return nil
end

-- Our own file's volume once it loaded, else the library one.
local function volumeOf(track: Track): number
	return if usedCustom[track] then track.CustomVolume or track.Volume else track.Volume
end

-- Can this track make any sound at all (a library id, or our own id filled in)?
local function hasSource(track: Track?): boolean
	return track ~= nil and (#track.Ids > 0 or (track.Custom ~= nil and CustomAudioIds.get(track.Custom) ~= nil))
end

-- A one-shot copy of a resolved track, started (skipping Start seconds of our own file's silence).
local function fire(track: Track, template: Sound, parent: Instance): Sound
	local sound = template:Clone()
	sound.Volume = volumeOf(track)
	sound.Parent = parent
	if usedCustom[track] and track.Start then
		sound.TimePosition = track.Start
	end
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
	return sound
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
			fire(track, template, g)
		end
	end)
end

-- A spoken story line (asset id) on the UI group, ducking the music like a sting. Returns the playing
-- Sound once it loaded (so the caller can wait for or stop it), or nil (not started / did not load).
function MusicDirector.playVoice(id: number, volume: number): Sound?
	local g = uiGroup
	if not g then
		warn("[Story voice] MusicDirector not started: no UI sound group")
		return nil
	end
	-- No PreloadAsync callback here: for an asset already preloaded (Story preloads every line) the
	-- callback did not report Success, so every line was dropped (Asta 3, 2.12). Play, then wait for load.
	local sound = Instance.new("Sound")
	sound.SoundId = `rbxassetid://{id}`
	sound.Volume = volume
	sound.SoundGroup = g
	sound.Parent = g
	if not sound.IsLoaded then
		local untilAt = os.clock() + AudioConfig.VoiceLoadSeconds
		while not sound.IsLoaded and os.clock() < untilAt do
			task.wait(0.05)
		end
	end
	if not sound.IsLoaded then
		warn(`[Story voice] {id} did not load in {AudioConfig.VoiceLoadSeconds} s`)
		sound:Destroy()
		return nil
	end
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	-- a tap that stops the line early lets the music back up at once
	sound.Stopped:Once(function()
		duckUntil = math.min(duckUntil, os.clock())
	end)
	sound:Play()
	duckUntil = math.max(duckUntil, os.clock() + math.max(sound.TimeLength, 2))
	return sound
end

-- A sting over the music (ducks it while it plays). Safe to call before start (does nothing).
function MusicDirector.sting(name: string)
	local track = AudioConfig.Stings[name]
	local g = musicGroup
	if not track or not g then
		return
	end
	task.spawn(function()
		local template = resolve(track, g, false)
		if template then
			local sound = fire(track, template, g)
			duckUntil = os.clock() + math.max(sound.TimeLength, 2)
		end
	end)
end

-- A 3D one-shot from AudioConfig.Creatures at `part` (heard up to the track's Range).
function MusicDirector.playAt(name: string, part: BasePart)
	local track = AudioConfig.Creatures[name]
	local g = creatureGroup
	if not track or not g then
		return
	end
	task.spawn(function()
		local template = resolve(track, g, false)
		if template and part.Parent then
			template.RollOffMode = Enum.RollOffMode.InverseTapered
			template.RollOffMinDistance = 12
			template.RollOffMaxDistance = track.Range or 150
			fire(track, template, part)
		end
	end)
end

local function attr(name: string): any
	if name == "Stage_State" then
		return RunView.state() -- a run only shows for its own players (audit 2.12)
	end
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
		return if hasSource(AudioConfig.Music[zone]) then zone else "Meadow" -- its own track once it has one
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
	local ambience = group("Ambience", AudioConfig.AmbienceVolume)
	uiGroup = ui
	musicGroup = music
	creatureGroup = group("CreatureSFX", 1)
	for _, track in AudioConfig.Ui do -- preload so the first play is on time
		task.spawn(resolve, track, ui, false)
	end

	-- AudioConfig.MuteKey (N) mutes / unmutes the music (UI sounds stay), through Settings so the settings panel agrees.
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

	-- Music and zone beds: each playing sound has a target volume; Heartbeat moves volumes towards
	-- targets. `copy` = a crossfade copy of one of our music files (destroyed once silent).
	type Entry = {
		target: number,
		base: number,
		track: Track,
		fade: number,
		bed: boolean, -- a zone bed: not ducked, not scaled between waves
		copy: boolean,
		handed: boolean, -- already crossfading into its next copy
	}
	local playing: { [Sound]: Entry } = {}
	local zone: string? = nil
	local bedZone: string? = nil

	local function start(track: Track, sound: Sound, bed: boolean)
		local entry = playing[sound]
		if entry then
			entry.target = volumeOf(track)
			entry.fade = AudioConfig.CrossfadeSeconds
			entry.handed = false
		else
			local volume = volumeOf(track)
			playing[sound] = {
				target = volume,
				base = volume,
				track = track,
				fade = AudioConfig.CrossfadeSeconds,
				bed = bed,
				copy = false,
				handed = false,
			}
			sound.Volume = 0
			sound.TimePosition = 0
		end
		if not sound.IsPlaying then
			sound:Play()
		end
	end

	local function switchTo(newZone: string)
		if newZone == zone then
			return
		end
		zone = newZone
		for _, entry in playing do
			if not entry.bed then
				entry.target = 0
			end
		end
		local track = AudioConfig.Music[newZone]
		if not track then
			return
		end
		task.spawn(function()
			local sound = resolve(track, music, true)
			if sound and zone == newZone then
				start(track, sound, false)
			end
		end)
	end

	local function switchBed(newZone: string?)
		if newZone == bedZone then
			return
		end
		bedZone = newZone
		for _, entry in playing do
			if entry.bed then
				entry.target = 0
			end
		end
		local track = if newZone then AudioConfig.Ambience[newZone] else nil
		if not track then
			return
		end
		task.spawn(function()
			local sound = resolve(track, ambience, true)
			if sound and bedZone == newZone then
				start(track, sound, true)
			end
		end)
	end

	-- Our music file is about to reach its LoopEnd: start a fresh copy and crossfade into it.
	local function handOff(sound: Sound, entry: Entry)
		entry.handed = true
		entry.target = 0
		entry.fade = AudioConfig.LoopOverlap
		local copy = sound:Clone()
		copy.Volume = 0
		copy.TimePosition = 0
		copy.Parent = sound.Parent
		playing[copy] = {
			target = volumeOf(entry.track),
			base = entry.base,
			track = entry.track,
			fade = AudioConfig.LoopOverlap,
			bed = entry.bed,
			copy = true,
			handed = false,
		}
		copy:Play()
	end

	local zoneCheck = 0
	local lastPlace: any = Players.LocalPlayer:GetAttribute("Zone")
	RunService.Heartbeat:Connect(function(dt: number)
		zoneCheck -= dt
		if zoneCheck <= 0 then
			zoneCheck = 0.5
			local now = currentZone()
			switchTo(now)
			local place = Players.LocalPlayer:GetAttribute("Zone")
			local inRun = now == "Boss" or string.sub(now, 1, 5) == "Stage"
			switchBed(if inRun or type(place) ~= "string" then nil else place)
			if place ~= lastPlace then
				local stingName = if type(place) == "string" then AudioConfig.ZoneStings[place] else nil
				if stingName then
					MusicDirector.sting(stingName)
				end
				lastPlace = place
			end
		end
		local scale = 1
		if attr("Stage_State") == "Pause" then
			scale = AudioConfig.PauseVolumeScale
		end
		if os.clock() < duckUntil then
			scale = math.min(scale, AudioConfig.StingDuckVolume)
		end
		for sound, entry in playing do
			local loopEnd = entry.track.LoopEnd
			if
				loopEnd
				and usedCustom[entry.track]
				and not entry.handed
				and entry.target > 0
				and sound.TimePosition >= loopEnd - AudioConfig.LoopOverlap
			then
				handOff(sound, entry)
			end
			local goal = if entry.bed then entry.target else entry.target * scale
			local step = dt / entry.fade * entry.base
			local volume = sound.Volume
			if volume < goal then
				sound.Volume = math.min(goal, volume + step)
			elseif volume > goal then
				sound.Volume = math.max(goal, volume - step)
			end
			if entry.target == 0 and sound.Volume <= 0 then
				sound:Stop()
				playing[sound] = nil
				if entry.copy then
					sound:Destroy()
				end
			end
		end
	end)

	Net.getEvent("StageEvent").OnClientEvent:Connect(function(kind: any)
		if kind == "RunWon" then
			MusicDirector.sting("Victory")
		elseif kind == "RunLost" then
			MusicDirector.sting("Defeat")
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
