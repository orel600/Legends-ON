--!strict
-- Footsteps by ground (feel pass 5.12). Client only, cosmetic, sends nothing.
-- A step plays every StrideStuds a hero runs on the ground; the surface (grass, stone road, wood
-- floor, snow, ash/sand) comes from MoveFx's ground probe. Your own landing after a fall plays one
-- heavier step. Our takes only: until they load, Roblox's default running sound stays on.
-- Numbers: Shared.Config.FootstepConfig.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local CustomAudioIds = require(ReplicatedStorage.Shared.Config.CustomAudioIds)
local Cfg = require(ReplicatedStorage.Shared.Config.FootstepConfig)
local MoveFx = require(script.Parent.MoveFx)

local localPlayer = Players.LocalPlayer

local Footsteps = {}

local group: SoundGroup
local takes: { [string]: { Sound } } = {} -- surface -> loaded takes
local lastTake: { [string]: Sound } = {}
local anyLoaded = false
local travelled: { [Model]: number } = {}
local lastPos: { [Model]: Vector3 } = {}

local pitchOf: { [string]: number } = {} -- surface -> pitch factor (FootstepConfig Takes.Pitch)

local function loadSurface(
	surface: string,
	def: { File: string, Volume: number, Pitch: number?, Steps: { { number } } }
)
	local id = CustomAudioIds.get(def.File)
	if not id then
		return
	end
	pitchOf[surface] = def.Pitch or 1
	local base = Instance.new("Sound")
	base.Name = def.File
	base.SoundId = `rbxassetid://{id}`
	base.Volume = def.Volume
	base.RollOffMode = Enum.RollOffMode.InverseTapered
	base.RollOffMinDistance = 6
	base.RollOffMaxDistance = Cfg.RollOffMaxDistance
	base.SoundGroup = group
	base.Parent = group
	pcall(function()
		ContentProvider:PreloadAsync({ base })
	end)
	local deadline = os.clock() + 6
	while not (base.IsLoaded and base.TimeLength > 0) and os.clock() < deadline do
		task.wait(0.1)
	end
	if not (base.IsLoaded and base.TimeLength > 0) then
		base:Destroy()
		return
	end
	local list = {}
	for index, region in def.Steps do
		local take = base:Clone()
		take.Name = `{def.File}_{index}`
		take.PlaybackRegionsEnabled = true
		take.PlaybackRegion = NumberRange.new(region[1], region[1] + region[2])
		take:SetAttribute("Length", region[2])
		take.Parent = group
		table.insert(list, take)
	end
	takes[surface] = list
	anyLoaded = true
end

-- Roblox's own "Running" loop (RbxCharacterSounds) would play under ours: muted once ours load.
local function muteDefault(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	local running = root and root:FindFirstChild("Running")
	if running and running:IsA("Sound") then
		running.Volume = 0
	end
end

local function surfaceOf(character: Model): string?
	local ground = MoveFx.groundOf(character)
	if not ground or Cfg.Silent[ground] then
		return nil
	end
	return Cfg.Surfaces[ground] or Cfg.Default
end

local function pick(surface: string): Sound?
	local list = takes[surface] or takes[Cfg.Default]
	if not list or #list == 0 then
		return nil
	end
	local pool = table.clone(list)
	if #pool > 1 then
		local index = table.find(pool, lastTake[surface])
		if index then
			table.remove(pool, index)
		end
	end
	local take = pool[math.random(#pool)]
	lastTake[surface] = take
	return take
end

local function step(root: BasePart, surface: string, volume: number, pitch: number)
	local take = pick(surface)
	if not take then
		return
	end
	local sound = take:Clone()
	sound.Volume = take.Volume * volume
	sound.PlaybackSpeed = pitch * (pitchOf[surface] or 1)
	sound.Parent = root
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	local length = take:GetAttribute("Length")
	local seconds = if type(length) == "number" then length else 1
	task.delay(seconds / math.max(sound.PlaybackSpeed, 0.1) + 0.5, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
	sound:Play()
end

-- Class step layers (FootstepConfig.ClassLayers): class -> { step = Sound, armor = Sound? }, loaded once.
local classTakes: { [string]: { step: Sound, armor: Sound? } } = {}

local function loadRegion(file: string, volume: number, region: { number }): Sound?
	local id = CustomAudioIds.get(file)
	if not id then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = file
	s.SoundId = `rbxassetid://{id}`
	s.Volume = volume
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 6
	s.RollOffMaxDistance = Cfg.RollOffMaxDistance
	s.PlaybackRegionsEnabled = true
	s.PlaybackRegion = NumberRange.new(region[1], region[1] + region[2])
	s:SetAttribute("Length", region[2])
	s.SoundGroup = group
	s.Parent = group
	pcall(function()
		ContentProvider:PreloadAsync({ s })
	end)
	return s
end

local function loadClass(class: string, def: any)
	local stepTake = loadRegion(def.File, def.Volume, def.Region)
	if not stepTake then
		return
	end
	local armor = if def.Armor then loadRegion(def.Armor.File, def.Armor.Volume, def.Armor.Region) else nil
	classTakes[class] = { step = stepTake, armor = armor }
end

local function playTake(take: Sound, root: BasePart, volume: number, pitch: number)
	local sound = take:Clone()
	sound.Volume = take.Volume * volume
	sound.PlaybackSpeed = pitch
	sound.Parent = root
	local length = take:GetAttribute("Length")
	local seconds = if type(length) == "number" then length else 1
	task.delay(seconds / math.max(pitch, 0.1) + 0.5, function()
		sound:Destroy()
	end)
	sound:Play()
end

-- The hero's class layer on top of a surface step (the Tank's armoured weight).
local function classStep(player: Player, root: BasePart, volume: number, pitch: number)
	local class = player:GetAttribute("Class")
	local set = if type(class) == "string" then classTakes[class] else nil
	if not set then
		return
	end
	playTake(set.step, root, volume, pitch)
	local def = Cfg.ClassLayers[class :: string]
	if set.armor and def.Armor and math.random() < def.Armor.Chance then
		playTake(set.armor, root, volume, pitch)
	end
end

local function randomPitch(): number
	return Cfg.Pitch[1] + math.random() * (Cfg.Pitch[2] - Cfg.Pitch[1])
end

-- Foot-plant detection. Each foot's height under the root is watched; a plant is the frame a
-- foot stops coming down while it is near the lowest point either foot reached lately. Works on any
-- run clip (Orel's or the default), with no animation events.
type FootState = { y: number, falling: boolean, last: number }
local feetOf: { [Model]: { [string]: FootState } } = {}
local lowOf: { [Model]: number } = {}
local lastStep: { [Model]: number } = {} -- os.clock() of the hero's last step (StepMinGap)

local function footPlants(character: Model, root: BasePart): (boolean, boolean)
	local states = feetOf[character]
	if not states then
		states = {}
		feetOf[character] = states
	end
	local now = os.clock()
	local any = false
	local planted = false
	local low = lowOf[character]
	for _, name in Cfg.FootParts do
		local foot = character:FindFirstChild(name)
		if not (foot and foot:IsA("BasePart")) then
			continue
		end
		any = true
		local y = root.CFrame:PointToObjectSpace(foot.Position).Y
		-- The lowest foot height lately: drifts up slowly so a new clip or slope re-learns it.
		low = if low then math.min(low + Cfg.PlantLowDrift, y) else y
		local state = states[name]
		if not state then
			states[name] = { y = y, falling = false, last = 0 }
			continue
		end
		local dy = y - state.y
		if dy < -Cfg.PlantFallEpsilon then
			state.falling = true
		elseif state.falling then
			state.falling = false
			if y <= (low :: number) + Cfg.PlantBand and now - state.last >= Cfg.PlantMinGap then
				state.last = now
				planted = true
			end
		end
		state.y = y
	end
	lowOf[character] = low
	return planted, any
end

local function update()
	if not anyLoaded then
		return
	end
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local others = 0
	local seen: { [Model]: boolean } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (character and root and root:IsA("BasePart") and humanoid) then
			continue
		end
		local own = player == localPlayer
		if not own then
			if others >= Cfg.MaxHeroes or (root.Position - eye).Magnitude > Cfg.Range then
				continue
			end
			others += 1
		end
		seen[character] = true
		muteDefault(character)
		local pos = root.Position
		local before = lastPos[character] or pos
		lastPos[character] = pos
		local v = root.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		if speed < Cfg.MinSpeed or math.abs(v.Y) > 8 or humanoid.Health <= 0 then
			travelled[character] = Cfg.StrideStuds * 0.6 -- the first step after a stop comes quickly
			feetOf[character] = nil -- stale foot heights made a double step at walk start (Asta 3)
			continue
		end
		local moved = Vector3.new(pos.X - before.X, 0, pos.Z - before.Z).Magnitude
		if moved > Cfg.StrideStuds * 3 then
			continue -- a teleport, not a run
		end
		local volume = if own then Cfg.OwnVolume else Cfg.OtherVolume
		-- Foot plants first (Kat 5.12: steps on the run clip's foot-down frames, not a timer).
		local planted, hasFeet = footPlants(character, root)
		if hasFeet then
			travelled[character] = 0
			local now = os.clock()
			if planted and now - (lastStep[character] or 0) >= Cfg.StepMinGap then
				lastStep[character] = now
				local surface = surfaceOf(character)
				if surface then
					step(root, surface, volume, randomPitch())
					classStep(player, root, volume, randomPitch())
				end
			end
			continue
		end
		-- No foot parts (a rig without R15 feet): one step per stride of distance run.
		local stride = Cfg.StrideStuds
			* math.clamp(math.sqrt(speed / Cfg.StrideSpeedRef), Cfg.StrideScale[1], Cfg.StrideScale[2])
		local total = (travelled[character] or 0) + moved
		if total >= stride then
			total = math.min(total - stride, stride)
			local surface = surfaceOf(character)
			if surface then
				step(root, surface, volume, randomPitch())
				classStep(player, root, volume, randomPitch())
			end
		end
		travelled[character] = total
	end
	for character in lastPos do
		if not seen[character] then
			lastPos[character] = nil
			travelled[character] = nil
			feetOf[character] = nil
			lowOf[character] = nil
			lastStep[character] = nil
		end
	end
end

local function watchLanding(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not (humanoid and humanoid:IsA("Humanoid") and root and root:IsA("BasePart")) then
		return
	end
	local fall = 0
	humanoid.StateChanged:Connect(function(_, new: Enum.HumanoidStateType)
		if new == Enum.HumanoidStateType.Freefall then
			fall = 0
		elseif new == Enum.HumanoidStateType.Landed then
			if anyLoaded and fall >= Cfg.LandMinFall then
				local surface = surfaceOf(character) or Cfg.Default
				step(root, surface, Cfg.OwnVolume * Cfg.LandVolumeScale, Cfg.LandPitch)
				classStep(localPlayer, root, Cfg.OwnVolume * Cfg.LandVolumeScale, Cfg.LandPitch)
			end
		end
	end)
	local watch = RunService.Heartbeat:Connect(function()
		if humanoid:GetState() == Enum.HumanoidStateType.Freefall then
			fall = math.max(fall, -root.AssemblyLinearVelocity.Y)
		end
	end)
	character.Destroying:Once(function()
		watch:Disconnect()
	end)
	humanoid.Died:Once(function()
		watch:Disconnect()
	end)
end

function Footsteps.start()
	group = Instance.new("SoundGroup")
	group.Name = "Footsteps"
	group.Volume = 1
	group.Parent = SoundService
	for surface, def in Cfg.Takes do
		task.spawn(loadSurface, surface, def)
	end
	for class, def in Cfg.ClassLayers do
		task.spawn(loadClass, class, def)
	end
	if localPlayer.Character then
		task.spawn(watchLanding, localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(watchLanding)
	RunService.Heartbeat:Connect(update)
end

return Footsteps
