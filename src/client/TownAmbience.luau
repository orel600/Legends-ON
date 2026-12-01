--!strict
-- Town ambience (client only, cosmetic; TownDressingConfig). Switches the town's particles with the
-- time of day (dust in the sun by day, fireflies at night), flickers the wall torches (not on phones),
-- and adds a soft warm glow (Bloom + SunRays, created locally) while your Zone is the town or the
-- meadow around it. Outside those zones the glow fades out, so the arena and wild zones keep their look.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local TownClock = require(ReplicatedStorage.Shared.TownClock)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local TownDressingConfig = require(ReplicatedStorage.Shared.Config.TownDressingConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local UiKit = require(script.Parent.UiKit)

local Glow = TownDressingConfig.Glow
local localPlayer = Players.LocalPlayer

local TownAmbience = {}

local function inGlowZone(): boolean
	local zone = localPlayer:GetAttribute("Zone")
	return type(zone) == "string" and table.find(Glow.Zones, zone) ~= nil
end

local function setEmitters(tag: string, on: boolean)
	for _, e in CollectionService:GetTagged(tag) do
		if e:IsA("ParticleEmitter") and e.Enabled ~= on then
			e.Enabled = on
		end
	end
end

local bloom: BloomEffect? = nil
local rays: SunRaysEffect? = nil
local glowLevel: number? = nil -- last bloom intensity we faded to

local function ensureGlow()
	if bloom and bloom.Parent then
		return
	end
	local b = Instance.new("BloomEffect")
	b.Name = "TownBloom"
	b.Intensity = 0
	b.Size = Glow.Bloom.Size
	b.Threshold = Glow.Bloom.Threshold
	b.Parent = Lighting
	bloom = b
	local r = Instance.new("SunRaysEffect")
	r.Name = "TownSunRays"
	r.Intensity = 0
	r.Spread = Glow.SunRays.Spread
	r.Parent = Lighting
	rays = r
	glowLevel = nil
end

local function updateGlow(night: number)
	ensureGlow()
	local on = inGlowZone()
	-- after dark the bloom drops to NightShare (white plaster under lamps blew out)
	local share = if night >= 0.5 then Glow.Bloom.NightShare else 1
	local level = if on then Glow.Bloom.Intensity * share else 0
	if level == glowLevel then
		return
	end
	glowLevel = level
	local info = TweenInfo.new(Glow.FadeSeconds)
	if bloom then
		TweenService:Create(bloom, info, { Intensity = level }):Play()
	end
	if rays then
		TweenService:Create(rays, info, { Intensity = if on then Glow.SunRays.Intensity else 0 }):Play()
	end
end

local function update()
	local night = TownClock.nightAmount(Lighting.ClockTime)
	local here = inGlowZone()
	setEmitters("TownDayFx", here and night < 0.5)
	setEmitters("TownNightFx", here and night >= 0.5)
	updateGlow(night)
end

local function startFlicker()
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	if touchOnly or Glow.TorchFlicker <= 0 then
		return
	end
	local acc = 0
	local t = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		t += dt
		if acc < 0.08 then
			return
		end
		acc = 0
		local night = TownClock.nightAmount(Lighting.ClockTime)
		if night < 0.05 then
			return -- daytime: torches stay at TownLife's dim day level
		end
		local scale = TownConfig.Lamp.DayScale + (1 - TownConfig.Lamp.DayScale) * night
		for i, light in CollectionService:GetTagged("TownTorch") do
			if light:IsA("PointLight") then
				local base = light:GetAttribute("BaseBrightness")
				if type(base) == "number" then
					local n = math.noise(t * 3, i * 7.3)
					light.Brightness = base * scale * (1 + n * Glow.TorchFlicker * 2)
				end
			end
		end
	end)
end

-- A short message when the gate shuts while you are in town (or you join at night): where the lever is.
local function showGateMessage()
	local gui = UiKit.screen("TownGateMessage")
	local panel = UiKit.panel(gui, UDim2.new(0.6, 0, 0, 54), UDim2.fromScale(0.5, 0.16), Vector2.new(0.5, 0.5))
	local label = UiKit.label(panel, TownConfig.GateHint.Message, 20)
	label.TextWrapped = true
	label.Size = UDim2.new(1, -20, 1, 0)
	label.Position = UDim2.fromOffset(10, 0)
	task.delay(7, function()
		local info = TweenInfo.new(1)
		TweenService:Create(panel, info, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.wait(1)
		gui:Destroy()
	end)
end

local function watchGate()
	local attr = TownConfig.GateHint.Attribute
	local shown = false
	local function check()
		local raised = workspace:GetAttribute(attr) == true
		if not raised then
			shown = false
			return
		end
		local zone = localPlayer:GetAttribute("Zone")
		-- Asta 5: a hero still in the tutorial gets the bridge lowered for them, so no lever talk
		local step = localPlayer:GetAttribute("TutorialStep")
		local learning = type(step) == "number" and step < UiConfig.Tutorial.DoneStep
		if not shown and zone == "Town" and not learning then
			shown = true
			showGateMessage()
		end
	end
	workspace:GetAttributeChangedSignal(attr):Connect(check)
	localPlayer:GetAttributeChangedSignal("Zone"):Connect(check)
	check()
end

function TownAmbience.start()
	watchGate()
	startFlicker()
	task.spawn(function()
		while true do
			update()
			task.wait(0.5)
		end
	end)
end

return TownAmbience
