--!strict
-- Red screen edges (Gauche): a quick flash when YOUR health drops, and a slow pulse while you are
-- low. Reads only your character's Health / MaxHealth attributes (server-set). Cosmetic only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local CustomAudioIds = require(ReplicatedStorage.Shared.Config.CustomAudioIds)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local UiKit = require(script.Parent.UiKit)

local Config = UiConfig.Vignette
local localPlayer = Players.LocalPlayer

local DamageVignette = {}

-- One edge: a full-colour frame whose UIGradient fades it to nothing towards the screen centre.
local function edge(parent: Instance, size: UDim2, position: UDim2, anchor: Vector2, rotation: number): Frame
	local frame = Instance.new("Frame")
	frame.Size = size
	frame.Position = position
	frame.AnchorPoint = anchor
	frame.BackgroundColor3 = Config.Color
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation -- 0 = fades left -> right
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = frame
	frame.Parent = parent
	return frame
end

function DamageVignette.start()
	local gui = UiKit.screen("DamageVignette", 1)
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None -- Asta 6: on notch phones the red edges stopped short of the screen edge
	local t = Config.Thickness
	local edges = {
		edge(gui, UDim2.fromScale(t, 1), UDim2.fromScale(0, 0), Vector2.zero, 0), -- left
		edge(gui, UDim2.fromScale(t, 1), UDim2.fromScale(1, 0), Vector2.new(1, 0), 180), -- right
		edge(gui, UDim2.fromScale(1, t), UDim2.fromScale(0, 0), Vector2.zero, 90), -- top
		edge(gui, UDim2.fromScale(1, t), UDim2.fromScale(0, 1), Vector2.new(0, 1), -90), -- bottom
	}

	local hitAt = -math.huge
	local lowRatio = 1
	local connections: { RBXScriptConnection } = {}
	local function bind(character: Model)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		local last: number? = nil
		local function update()
			local health = character:GetAttribute(CombatConfig.HealthAttribute)
			local maxHealth = character:GetAttribute(CombatConfig.MaxHealthAttribute)
			if type(health) ~= "number" then
				return
			end
			local m = if type(maxHealth) == "number" and maxHealth > 0 then maxHealth else 1
			lowRatio = math.clamp(health / m, 0, 1)
			if last and last - health >= Config.MinDamage then
				hitAt = os.clock()
			end
			last = health
		end
		lowRatio = 1
		update()
		table.insert(connections, character:GetAttributeChangedSignal(CombatConfig.HealthAttribute):Connect(update))
		table.insert(connections, character:GetAttributeChangedSignal(CombatConfig.MaxHealthAttribute):Connect(update))
	end
	localPlayer.CharacterAdded:Connect(bind)
	if localPlayer.Character then
		bind(localPlayer.Character)
	end

	-- Heartbeat while low (Kat 5.12, feel pass): one beat per pulse, at the pulse's strongest point.
	-- The file holds one soft thump, so each beat plays it twice: "lub", then a lighter, higher "dub".
	local Beat = Config.Heartbeat
	local heart: Sound? = nil
	local heartId = CustomAudioIds.get(Beat.Sound)
	if heartId then
		local sound = Instance.new("Sound")
		sound.Name = "LowHealthHeartbeat"
		sound.SoundId = `rbxassetid://{heartId}`
		sound.Volume = Beat.Volume
		sound.Parent = SoundService -- 2D: it is your own heart
		heart = sound
	end
	local function thump(volume: number, pitch: number)
		if heart then
			local one = heart:Clone()
			one.Volume = Beat.Volume * volume
			one.PlaybackSpeed = pitch
			one.Parent = SoundService
			one.Ended:Once(function()
				one:Destroy()
			end)
			one:Play()
		end
	end
	local lastWave = 0

	local current = 1
	RunService.RenderStepped:Connect(function()
		local transparency = 1
		local since = os.clock() - hitAt
		if since < Config.HitFadeSeconds then
			local k = since / Config.HitFadeSeconds
			transparency = Config.HitTransparency + (1 - Config.HitTransparency) * k
		end
		if lowRatio > 0 and lowRatio <= Config.LowHealthRatio then
			local wave = (math.sin(os.clock() * 2 * math.pi / Config.LowPulseSeconds) + 1) / 2
			if heart and lastWave < Beat.AtWave and wave >= Beat.AtWave then
				thump(1, Beat.LubPitch)
				task.delay(Beat.DubDelay, thump, Beat.DubVolume, Beat.DubPitch)
			end
			lastWave = wave
			local pulse = Config.LowPulseTransparency + (1 - Config.LowPulseTransparency) * (1 - wave) * 0.6
			transparency = math.min(transparency, pulse)
		end
		if math.abs(transparency - current) > 0.005 then
			current = transparency
			for _, frame in edges do
				frame.BackgroundTransparency = transparency
			end
		end
	end)
end

return DamageVignette
