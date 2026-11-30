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
local glowOn: boolean? = nil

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
	glowOn = nil
end

local function updateGlow()
	ensureGlow()
	local on = inGlowZone()
	if on == glowOn then
		return
	end
	glowOn = on
	local info = TweenInfo.new(Glow.FadeSeconds)
	if bloom then
		TweenService:Create(bloom, info, { Intensity = if on then Glow.Bloom.Intensity else 0 }):Play()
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
	updateGlow()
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

function TownAmbience.start()
	startFlicker()
	task.spawn(function()
		while true do
			update()
			task.wait(0.5)
		end
	end)
end

return TownAmbience
