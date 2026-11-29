--!strict
-- World zone look (client only, cosmetic; WorldZonesConfig). While your Zone attribute is a world
-- zone, the light fades to that zone's Look (Lighting + the town's TownHaze / TownGrade, written
-- locally), its weather falls (snow) or rises (embers) around your camera, and its name shows once as
-- you walk in. Walk out and everything fades back to what the server had set.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local WorldZonesConfig = require(ReplicatedStorage.Shared.Config.WorldZonesConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local UiKit = require(script.Parent.UiKit)

type Zone = WorldZonesConfig.Zone
type Look = WorldZonesConfig.Look

local localPlayer = Players.LocalPlayer
local ZoneLook = {}

-- ── light ──────────────────────────────────────────────────────────────

local function hazeOf(): Atmosphere?
	local a = Lighting:FindFirstChild("TownHaze")
	return if a and a:IsA("Atmosphere") then a else nil
end

local function gradeOf(): ColorCorrectionEffect?
	local g = Lighting:FindFirstChild("TownGrade")
	return if g and g:IsA("ColorCorrectionEffect") then g else nil
end

-- What the server had set, read the moment we start fading in.
local function capture(): Look
	local haze = hazeOf()
	local grade = gradeOf()
	return {
		Brightness = Lighting.Brightness,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		ColorShift_Top = Lighting.ColorShift_Top,
		ExposureCompensation = Lighting.ExposureCompensation,
		Haze = {
			Density = if haze then haze.Density else 0,
			Offset = if haze then haze.Offset else 0,
			Color = if haze then haze.Color else Color3.new(1, 1, 1),
			Decay = if haze then haze.Decay else Color3.new(1, 1, 1),
			Glare = if haze then haze.Glare else 0,
			Haze = if haze then haze.Haze else 0,
		},
		Grade = {
			Brightness = if grade then grade.Brightness else 0,
			Contrast = if grade then grade.Contrast else 0,
			Saturation = if grade then grade.Saturation else 0,
			TintColor = if grade then grade.TintColor else Color3.new(1, 1, 1),
		},
	}
end

local function mix(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function apply(from: Look, to: Look, t: number)
	Lighting.Brightness = mix(from.Brightness, to.Brightness, t)
	Lighting.Ambient = from.Ambient:Lerp(to.Ambient, t)
	Lighting.OutdoorAmbient = from.OutdoorAmbient:Lerp(to.OutdoorAmbient, t)
	Lighting.ColorShift_Top = from.ColorShift_Top:Lerp(to.ColorShift_Top, t)
	Lighting.ExposureCompensation = mix(from.ExposureCompensation, to.ExposureCompensation, t)
	local haze = hazeOf()
	if haze then
		haze.Density = mix(from.Haze.Density, to.Haze.Density, t)
		haze.Offset = mix(from.Haze.Offset, to.Haze.Offset, t)
		haze.Color = from.Haze.Color:Lerp(to.Haze.Color, t)
		haze.Decay = from.Haze.Decay:Lerp(to.Haze.Decay, t)
		haze.Glare = mix(from.Haze.Glare, to.Haze.Glare, t)
		haze.Haze = mix(from.Haze.Haze, to.Haze.Haze, t)
	end
	local grade = gradeOf()
	if grade then
		grade.Brightness = mix(from.Grade.Brightness, to.Grade.Brightness, t)
		grade.Contrast = mix(from.Grade.Contrast, to.Grade.Contrast, t)
		grade.Saturation = mix(from.Grade.Saturation, to.Grade.Saturation, t)
		grade.TintColor = from.Grade.TintColor:Lerp(to.Grade.TintColor, t)
	end
end

-- ── weather ────────────────────────────────────────────────────────────

type Sky = { part: BasePart, emitter: ParticleEmitter, weather: WorldZonesConfig.Weather }
local skies: { [string]: Sky } = {}

local function skyFor(zone: Zone): Sky
	local existing = skies[zone.Id]
	if existing then
		return existing
	end
	local w = zone.Weather
	local p = Instance.new("Part")
	p.Name = `Weather_{zone.Id}`
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(w.Spread, 1, w.Spread)
	local e = Instance.new("ParticleEmitter")
	e.Texture = w.Texture
	e.Color = w.Color
	e.Size = w.Size
	e.Lifetime = w.Lifetime
	e.Speed = w.Speed
	e.Rate = 0
	e.LightInfluence = 0.6
	e.SpreadAngle = Vector2.new(18, 18)
	e.EmissionDirection = if w.Rise then Enum.NormalId.Top else Enum.NormalId.Bottom
	e.Acceleration = Vector3.new(2, if w.Rise then 1 else 0, 1) -- a light drift
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.1),
		NumberSequenceKeypoint.new(0.85, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Parent = p
	p.Parent = workspace.CurrentCamera
	local sky: Sky = { part = p, emitter = e, weather = w }
	skies[zone.Id] = sky
	return sky
end

-- ── banner ─────────────────────────────────────────────────────────────

local banner: { title: TextLabel, sub: TextLabel }? = nil

local function showBanner(zone: Zone)
	if not banner then
		local gui = UiKit.screen("ZoneBanner")
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		frame.AnchorPoint = Vector2.new(0.5, 0)
		frame.Position = UDim2.fromScale(0.5, 0.2)
		frame.Size = UDim2.new(0.8, 0, 0, 90)
		frame.Parent = gui
		local title = UiKit.label(frame, "", 44)
		title.Size = UDim2.new(1, 0, 0, 52)
		title.TextScaled = true
		local sub = UiKit.label(frame, "", 20)
		sub.Position = UDim2.fromOffset(0, 56)
		sub.Size = UDim2.new(1, 0, 0, 26)
		banner = { title = title, sub = sub }
	end
	local b = banner :: { title: TextLabel, sub: TextLabel }
	b.title.Text = string.upper(zone.Name)
	b.sub.Text = zone.Tagline
	local seconds = WorldZonesConfig.BannerSeconds
	for _, label in { b.title, b.sub } do
		label.TextTransparency = 1
		label.TextStrokeTransparency = 1
		TweenService:Create(label, TweenInfo.new(0.6), { TextTransparency = 0, TextStrokeTransparency = 0.5 }):Play()
		task.delay(seconds, function()
			if label.Text ~= "" then
				TweenService:Create(label, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 })
					:Play()
			end
		end)
	end
end

-- ── loop ───────────────────────────────────────────────────────────────

function ZoneLook.start()
	local alpha = 0
	local active: Zone? = nil -- the zone we are fading into (or out of)
	local baseline: Look? = nil
	local refreshIn = 0
	local lastZone: any = nil

	localPlayer:GetAttributeChangedSignal("Zone"):Connect(function()
		local id = localPlayer:GetAttribute("Zone")
		local zone = WorldZones.get(id)
		if zone and id ~= lastZone then
			showBanner(zone)
		end
		lastZone = id
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		local want = WorldZones.get(localPlayer:GetAttribute("Zone"))
		if want and want ~= active then
			if alpha <= 0 then
				baseline = capture()
			end
			active = want
		end
		local goal = if want then 1 else 0
		local before = alpha
		alpha = math.clamp(alpha + (if goal > alpha then 1 else -1) * dt / WorldZonesConfig.BlendSeconds, 0, 1)

		local zone = active
		if zone and baseline then
			refreshIn -= dt
			if alpha ~= before or refreshIn <= 0 then
				refreshIn = 1 -- keep the look even if the server rewrites a value
				apply(baseline, zone.Look, alpha)
			end
			if alpha <= 0 then
				apply(baseline, zone.Look, 0) -- exactly what the server had set
				active = nil
				baseline = nil
			end
		end

		-- weather follows the camera; only the active zone's sky emits
		local camera = workspace.CurrentCamera
		for id, sky in skies do
			if not zone or id ~= zone.Id then
				sky.emitter.Rate = 0
			end
		end
		if zone and camera then
			local sky = skyFor(zone)
			local at = camera.CFrame.Position
			local y = if sky.weather.Rise then WorldZonesConfig.GroundTop + 0.5 else at.Y + 35
			sky.part.CFrame = CFrame.new(at.X, y, at.Z)
			sky.emitter.Rate = sky.weather.Rate * alpha
			if sky.part.Parent ~= camera then
				sky.part.Parent = camera
			end
		end
	end)
end

return ZoneLook
