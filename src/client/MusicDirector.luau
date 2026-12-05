--!strict
-- Music per zone + victory/defeat stings + UI sounds (Gauche). Client only, never sends anything.
-- Zone: Boss while a Boss-role creature of the run lives, else the stage's track while a run is on
-- (Stage_Number, from AudioConfig.StageZones), else the player's Zone (Town / TownNight; outside the walls
-- Forest near camps or at night, Road elsewhere, Boss near an alive open-world boss). Tracks crossfade; between waves the fight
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
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local Settings = require(script.Parent.Settings)
local RunView = require(script.Parent.RunView)

type Track = AudioConfig.Track

-- Tracks of the open world outside the walls: switching among these crossfades slower (OpenWorld.FadeSeconds).
local OPEN_WORLD: { [string]: boolean } = { Forest = true, Road = true, Meadow = true }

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

-- Instant tracks: one live Sound per track, replayed (Asta 3, 4.12: a fresh clone per tap started
-- 180-280 ms after the finger; replaying a loaded Sound measured 15-17 ms).
local instantSounds: { [Track]: Sound } = {}
local function playInstant(track: Track, template: Sound, parent: Instance)
	local sound = instantSounds[track]
	if not sound then
		local made = template:Clone()
		made.Volume = volumeOf(track)
		made.Parent = parent
		instantSounds[track] = made
		sound = made
	end
	local live = sound :: Sound
	live.TimePosition = if usedCustom[track] and track.Start then track.Start else 0
	live:Play()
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
	local ready = resolved[track]
	if track.Instant and ready then
		playInstant(track, ready, g)
		return
	end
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

local function isNight(): boolean
	if townClock and type(townClock.isNight) == "function" then
		local ok, night = pcall(townClock.isNight, game:GetService("Lighting").ClockTime)
		return ok and night == true
	end
	return false
end

local function myPosition(): Vector3?
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

-- Open world (Nir 4.12): the forest camps' fires (camps inside Frostfang / Ember keep that zone's music).
local forestCamps: { Vector3 }? = nil
local function campFires(): { Vector3 }
	if not forestCamps then
		local list = {}
		for _, camp in WildConfig.Camps do
			if WorldZones.zoneAt(camp.Position) == nil then
				table.insert(list, camp.Position)
			end
		end
		forestCamps = list
	end
	return forestCamps :: { Vector3 }
end

-- Outside the walls: Forest near a camp (with a wider leave edge) or at night, else Road. Holds a pick
-- for MinSwitchSeconds so walking along a camp's edge never ping-pongs the music.
local meadowPick: string? = nil
local meadowPickedAt = -math.huge
local function meadowTrack(): string
	local cfg = AudioConfig.OpenWorld
	local want = "Road"
	if cfg.NightForest and isNight() then
		want = "Forest"
	else
		local at = myPosition()
		if at then
			local reach = if meadowPick == "Forest" then cfg.ForestLeave else cfg.ForestEnter
			for _, spot in campFires() do
				if flatDistance(at, spot) <= reach then
					want = "Forest"
					break
				end
			end
		elseif meadowPick then
			want = meadowPick -- respawning: keep what plays
		end
	end
	if want ~= meadowPick and (meadowPick == nil or os.clock() - meadowPickedAt >= cfg.MinSwitchSeconds) then
		meadowPick = want
		meadowPickedAt = os.clock()
	end
	local pick = meadowPick or want
	return if hasSource(AudioConfig.Music[pick]) then pick else "Meadow" -- until our ids are in
end

-- An open-world boss (world boss / Gnarlhorn) in a fight near the player: the Boss track.
local nearBoss = false
local bossHealth: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any -- last seen health
local bossSeenAt: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any -- os.clock() of that sample
local bossHitAt: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any -- os.clock() of its last health drop
local function wildBossNear(): boolean
	local at = myPosition()
	if not at then
		return nearBoss
	end
	local reach = if nearBoss then AudioConfig.OpenWorld.BossLeave else AudioConfig.OpenWorld.BossEnter
	local found = false
	for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
		if instance:IsA("Model") and instance:GetAttribute("WildBoss") == true then
			-- Only while its fight is on (alive, lost health in the last FightSeconds): an idle boss nearby,
			-- even a hurt one nobody fights any more, keeps the zone's own music (Asta 3, 4.12).
			local health = instance:GetAttribute(CombatConfig.HealthAttribute)
			local now = os.clock()
			if type(health) == "number" then
				local last = bossHealth[instance]
				-- A stale sample (we were in town or far off) says nothing about a fight going on now.
				if last and health < last and now - (bossSeenAt[instance] or 0) <= 2 then
					bossHitAt[instance] = now
				end
				bossHealth[instance] = health
				bossSeenAt[instance] = now
			end
			local hitAt = bossHitAt[instance]
			local fighting = type(health) == "number"
				and health > 0
				and hitAt ~= nil
				and now - hitAt <= AudioConfig.OpenWorld.FightSeconds
			if fighting and flatDistance(at, instance:GetPivot().Position) <= reach then
				found = true
				break
			end
		end
	end
	nearBoss = found
	return found
end

local function outOfRunZone(): string
	local zone = Players.LocalPlayer:GetAttribute("Zone")
	if zone ~= "Town" and wildBossNear() then
		return "Boss"
	end
	if zone == "Meadow" then
		return meadowTrack()
	end
	if WorldZones.isWorldZone(zone) then
		return if hasSource(AudioConfig.Music[zone]) then zone else "Meadow" -- its own track once it has one
	end
	return if isNight() then "TownNight" else "Town"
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
		task.spawn(function()
			local template = resolve(track, ui, false)
			if template and track.Instant and not instantSounds[track] then
				-- the live copy too: a first play that has to make it started 233 ms late (Asta 3, 4.12)
				local live = template:Clone()
				live.Volume = volumeOf(track)
				live.Parent = ui
				instantSounds[track] = live
			end
		end)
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
		local fade = if OPEN_WORLD[newZone] and (zone == nil or OPEN_WORLD[zone])
			then AudioConfig.OpenWorld.FadeSeconds
			else AudioConfig.CrossfadeSeconds
		zone = newZone
		for _, entry in playing do
			if not entry.bed then
				entry.target = 0
				entry.fade = fade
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
				local entry = playing[sound]
				if entry then
					entry.fade = fade
				end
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
