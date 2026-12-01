--!strict
-- Zone atmosphere (client only, cosmetic; WorldZonesConfig). Every area can have its own light
-- (Lighting + the town's TownHaze / TownGrade, written locally) and its own weather layers (snow,
-- gusts and mist in Frostfang, embers, ash and smoke in the Ember Wastes, pollen and leaves in the
-- meadow). Crossing from one area to another crossfades both: the light blends from whatever is on
-- screen to the new area's light (or back to what the server set), and each area's particles fade
-- out while the next one's fade in. A world zone's name shows once as you walk in.
-- While a stage run owns the sky (ReplicatedStorage "<Name>_State" not Idle) nothing is written.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local WorldZonesConfig = require(ReplicatedStorage.Shared.Config.WorldZonesConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local UiKit = require(script.Parent.UiKit)

type Zone = WorldZonesConfig.Zone
type Look = WorldZonesConfig.Look
type Layer = WorldZonesConfig.Layer

-- What one area brings: its light (nil = the server's) and its weather.
type Atmos = { Id: string, Look: Look?, Layers: { Layer } }

local localPlayer = Players.LocalPlayer
local ZoneLook = {}

local atmosById: { [string]: Atmos } = {}
for _, zone in WorldZonesConfig.Zones do
	atmosById[zone.Id] = { Id = zone.Id, Look = zone.Look, Layers = zone.Layers }
end
for id, lobby in WorldZonesConfig.Lobby do
	atmosById[id] = { Id = id, Look = lobby.Look, Layers = lobby.Layers }
end

local function atmosFor(zoneId: any): Atmos?
	return if type(zoneId) == "string" then atmosById[zoneId] else nil
end

local function skyBusy(): boolean
	for name, value in ReplicatedStorage:GetAttributes() do
		if string.sub(name, -6) == "_State" and value ~= nil and value ~= "Idle" then
			return true
		end
	end
	return false
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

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

type Emitter = { part: BasePart, emitter: ParticleEmitter, layer: Layer }
local emitters: { [string]: { Emitter } } = {} -- by atmos id, built the first time it is needed

local defaultFade = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.15, 0.1),
	NumberSequenceKeypoint.new(0.85, 0.2),
	NumberSequenceKeypoint.new(1, 1),
})

local function buildEmitter(atmosId: string, layer: Layer): Emitter
	local p = Instance.new("Part")
	p.Name = `Weather_{atmosId}_{layer.Name}`
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(layer.Spread, layer.Thickness or 1, layer.Spread)
	local e = Instance.new("ParticleEmitter")
	e.Texture = layer.Texture
	e.Color = layer.Color
	e.Size = layer.Size
	e.Lifetime = layer.Lifetime
	e.Speed = layer.Speed
	e.Rate = 0
	e.LightInfluence = layer.LightInfluence or 0.6
	e.LightEmission = layer.LightEmission or 0
	local angle = layer.SpreadAngle or 18
	e.SpreadAngle = Vector2.new(angle, angle)
	e.EmissionDirection = if layer.Direction == "Up" then Enum.NormalId.Top else Enum.NormalId.Bottom
	e.Acceleration = layer.Acceleration or Vector3.new(2, 0, 1) -- a light breeze
	e.Drag = layer.Drag or 0
	if layer.RotSpeed then
		e.RotSpeed = layer.RotSpeed
		e.Rotation = NumberRange.new(0, 360)
	end
	e.Transparency = layer.Transparency or defaultFade
	e.Parent = p
	p.Parent = workspace.CurrentCamera
	return { part = p, emitter = e, layer = layer }
end

local function emittersFor(atmos: Atmos): { Emitter }
	local list = emitters[atmos.Id]
	if not list then
		local built: { Emitter } = {}
		for _, layer in atmos.Layers do
			table.insert(built, buildEmitter(atmos.Id, layer))
		end
		emitters[atmos.Id] = built
		list = built
	end
	return list :: { Emitter }
end

-- 0..1 for a Day / Night only layer (fades over the dusk and dawn hour).
local function timeWeight(layer: Layer, night: number): number
	if layer.Time == "Day" then
		return 1 - night
	elseif layer.Time == "Night" then
		return night
	end
	return 1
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
	local phone = UiKit.isTouch()
	local current: Atmos? = nil -- the area you are in now (nil = no atmosphere of its own)
	local baseline: Look? = nil -- the server's light, re-read while nothing of ours is on screen
	local from: Look? = nil -- what was on screen when the current blend started
	local t = 1 -- light blend progress 0..1 toward current (or baseline)
	local onScreen: Look? = nil -- the light we are showing or blending to (nil = the server's own)
	local refreshIn = 0
	local weights: { [string]: number } = {} -- weather fade per atmos id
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
		local busy = skyBusy()
		local want = if busy then nil else atmosFor(localPlayer:GetAttribute("Zone"))

		-- light ------------------------------------------------------------
		if busy then
			-- a run owns the sky: hands off, and read the server's light afresh afterwards
			current, from, onScreen, baseline, t = want, nil, nil, nil, 1
		else
			if onScreen == nil and t >= 1 then
				refreshIn -= dt
				if baseline == nil or refreshIn <= 0 then
					refreshIn = 2
					baseline = capture() -- nothing of ours on screen: this is exactly the server's light
				end
			end
			if want ~= current then
				local wasLook = if current then current.Look else nil
				local nextLook = if want then want.Look else nil
				current = want
				if wasLook ~= nextLook and baseline then
					from = capture() -- whatever is on screen now, even halfway through another blend
					onScreen = nextLook
					t = 0
				end
			end
			local base = baseline
			if base and from and t < 1 then
				t = math.min(t + dt / WorldZonesConfig.BlendSeconds, 1)
				local target = (if current and current.Look then current.Look else base) :: Look
				apply(from, target, smooth(t))
				if t >= 1 then
					from = nil
					refreshIn = 1
				end
			elseif onScreen and t >= 1 then
				refreshIn -= dt
				if refreshIn <= 0 then
					refreshIn = 1 -- keep the look even if the server rewrites a value
					apply(onScreen, onScreen, 1)
				end
			end
		end

		-- weather ----------------------------------------------------------
		local step = dt / WorldZonesConfig.BlendSeconds
		if want then
			emittersFor(want) -- build on first visit
			weights[want.Id] = weights[want.Id] or 0
		end
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local at = camera.CFrame.Position
		local night = TownClock.nightAmount(Lighting.ClockTime)
		for id, list in emitters do
			local w = weights[id] or 0
			w = math.clamp(w + (if want and want.Id == id then step else -step), 0, 1)
			weights[id] = w
			for _, em in list do
				local layer = em.layer
				if w <= 0 then
					em.emitter.Rate = 0
					continue
				end
				local scale = if phone then layer.PhoneScale or WorldZonesConfig.PhoneRateScale else 1
				em.emitter.Rate = layer.Rate * w * scale * timeWeight(layer, night)
				local y = if layer.Anchor == "Ground"
					then WorldZonesConfig.GroundTop + layer.Height + (layer.Thickness or 1) / 2
					else at.Y + layer.Height
				em.part.CFrame = CFrame.new(at.X, y, at.Z)
				if em.part.Parent ~= camera then
					em.part.Parent = camera
				end
			end
		end
	end)
end

return ZoneLook
