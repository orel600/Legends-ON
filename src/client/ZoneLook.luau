--!strict
-- Zone atmosphere (client only, cosmetic; WorldZonesConfig; plan agreed with Kat 1.12). Each world
-- zone has its own light (Lighting + the town's TownHaze / TownGrade, written locally) and weather
-- layers (snow, gusts and mist in Frostfang; embers, ash and smoke in the Ember Wastes); the meadow
-- has pollen and leaves. A zone grows stronger the deeper you walk past its edge (BorderBand), so
-- walking back and forth fades it smoothly both ways; weather rates follow the same weight.
-- A world zone's name shows once as you walk in. While this player is in an arena run (RunView;
-- ArenaLook draws the run's darkness) the light is left alone.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local WorldZonesConfig = require(ReplicatedStorage.Shared.Config.WorldZonesConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local UiKit = require(script.Parent.UiKit)
local RunView = require(script.Parent.RunView)

type Zone = WorldZonesConfig.Zone
type Look = WorldZonesConfig.Look
type Layer = WorldZonesConfig.Layer

-- What one area brings to the weather.
type Atmos = { Id: string, Layers: { Layer } }

local localPlayer = Players.LocalPlayer
local ZoneLook = {}

local atmosById: { [string]: Atmos } = {}
for _, zone in WorldZonesConfig.Zones do
	atmosById[zone.Id] = { Id = zone.Id, Layers = zone.Layers }
end
for id, lobby in WorldZonesConfig.Lobby do
	atmosById[id] = { Id = id, Layers = lobby.Layers }
end

local busyCache = false
local busyCheckIn = 0

-- Checked 4x a second, not every frame (GetAttributes builds a table).
local function skyBusy(dt: number): boolean
	busyCheckIn -= dt
	if busyCheckIn > 0 then
		return busyCache
	end
	busyCheckIn = 0.25
	busyCache = RunView.inRun() -- a run this player is in: ArenaLook owns the sky (audit 2.12)
	return busyCache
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
		FogColor = Lighting.FogColor,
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

-- What we wrote and what the server had there, so a stage run can get its light back clean.
type Written = { inst: Instance, prop: string, value: any, base: any }
local written: { [string]: Written } = {}

-- Writes only when the value really changes (cheap, and no needless re-render of the haze).
local function set(inst: Instance, prop: string, value: any, base: any)
	if (inst :: any)[prop] ~= value then
		(inst :: any)[prop] = value
	end
	local key = inst.Name .. "." .. prop
	local w = written[key]
	if w and w.inst == inst then
		w.value, w.base = value, base
	else
		written[key] = { inst = inst, prop = prop, value = value, base = base }
	end
end

-- Puts back the server's value wherever ours is still on screen (a value the server rewrote since
-- is left alone), then forgets.
local function revert()
	for _, w in written do
		if w.inst.Parent and (w.inst :: any)[w.prop] == w.value then
			(w.inst :: any)[w.prop] = w.base
		end
	end
	table.clear(written)
end

-- The light at weight w between the server's light (0) and a zone's Look (1). Ambient, exposure,
-- grade and haze density blend smoothly; the haze's colour and Haze amount do not blend well
-- (Roblox re-shades the sky on each change, DevForum), so they switch once at the middle of the
-- border band, where the haze density dips (BorderBand.HazeDip) so the switch is not visible.
local function apply(
	base: Look,
	zone: Look,
	w: number,
	fogScale: number,
	hazeDip: number,
	night: number,
	orig: Look -- the server's own light: what revert() puts back
)
	local ambient, outdoor, exposure = zone.Ambient, zone.OutdoorAmbient, zone.ExposureCompensation
	local hazeDensity, gradeBrightness = zone.Haze.Density, zone.Grade.Brightness
	local tint = zone.Grade.TintColor
	local brightness = zone.Brightness
	local baseFog = base.FogColor or Lighting.FogColor
	local fog = zone.FogColor or baseFog
	local lift = zone.Night
	if lift and night > 0 then
		ambient = ambient:Lerp(lift.Ambient, night)
		outdoor = outdoor:Lerp(lift.OutdoorAmbient, night)
		exposure = mix(exposure, lift.ExposureCompensation, night)
		hazeDensity = mix(hazeDensity, lift.HazeDensity or hazeDensity, night)
		gradeBrightness = mix(gradeBrightness, lift.GradeBrightness or gradeBrightness, night)
		tint = tint:Lerp(lift.TintColor or tint, night)
		brightness = mix(brightness, lift.Brightness or brightness, night)
		fog = fog:Lerp(lift.FogColor or fog, night)
	end
	set(Lighting, "Brightness", mix(base.Brightness, brightness, w), orig.Brightness)
	set(Lighting, "FogColor", baseFog:Lerp(fog, w), orig.FogColor or baseFog)
	set(Lighting, "Ambient", base.Ambient:Lerp(ambient, w), orig.Ambient)
	set(Lighting, "OutdoorAmbient", base.OutdoorAmbient:Lerp(outdoor, w), orig.OutdoorAmbient)
	set(Lighting, "ColorShift_Top", base.ColorShift_Top:Lerp(zone.ColorShift_Top, w), orig.ColorShift_Top)
	set(Lighting, "ExposureCompensation", mix(base.ExposureCompensation, exposure, w), orig.ExposureCompensation)
	local haze = hazeOf()
	if haze then
		local dip = 1 - hazeDip * (1 - math.abs(2 * w - 1))
		set(haze, "Density", mix(base.Haze.Density, hazeDensity * fogScale, w) * dip, orig.Haze.Density)
		set(haze, "Offset", mix(base.Haze.Offset, zone.Haze.Offset, w), orig.Haze.Offset)
		set(haze, "Glare", mix(base.Haze.Glare, zone.Haze.Glare, w), orig.Haze.Glare)
		local side = if w >= 0.5 then zone.Haze else base.Haze
		local color, decay = side.Color, side.Decay
		-- A zone's own night haze colour, switched once in the middle of dusk (same no-blend rule).
		if w >= 0.5 and lift and night >= 0.5 then
			color = lift.HazeColor or color
			decay = lift.HazeDecay or decay
		end
		set(haze, "Color", color, orig.Haze.Color)
		set(haze, "Decay", decay, orig.Haze.Decay)
		set(haze, "Haze", side.Haze, orig.Haze.Haze)
	end
	local grade = gradeOf()
	if grade then
		set(grade, "Brightness", mix(base.Grade.Brightness, gradeBrightness, w), orig.Grade.Brightness)
		set(grade, "Contrast", mix(base.Grade.Contrast, zone.Grade.Contrast, w), orig.Grade.Contrast)
		set(grade, "Saturation", mix(base.Grade.Saturation, zone.Grade.Saturation, w), orig.Grade.Saturation)
		set(grade, "TintColor", base.Grade.TintColor:Lerp(tint, w), orig.Grade.TintColor)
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
local bannerShown = 0 -- a later banner cancels an earlier one's fade-out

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
	-- Asta 6 (2.12): arriving at a world boss, the zone name drew over the boss bar: go under it
	local frame = b.title.Parent :: Frame
	frame.Position = UDim2.fromScale(0.5, if UiKit.guiShown("BossBar") then 0.38 else 0.2)
	b.title.Text = string.upper(zone.Name)
	b.sub.Text = zone.Tagline
	local seconds = WorldZonesConfig.BannerSeconds
	bannerShown += 1
	local mine = bannerShown
	for _, label in { b.title, b.sub } do
		label.TextTransparency = 1
		label.TextStrokeTransparency = 1
		TweenService:Create(label, TweenInfo.new(0.6), { TextTransparency = 0, TextStrokeTransparency = 0.5 }):Play()
		task.delay(seconds, function()
			if bannerShown == mine then
				TweenService:Create(label, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 })
					:Play()
			end
		end)
	end
end

-- ── where you stand ───────────────────────────────────────────────────

-- 0..1 how far into a world zone p is: 0 at BorderBand.Width/2 outside its box, 1 that far inside.
local function depthInto(zone: Zone, p: Vector3): number
	local inside = math.min(p.X - zone.Min.X, zone.Max.X - p.X, p.Z - zone.Min.Y, zone.Max.Y - p.Z)
	local band = WorldZonesConfig.BorderBand.Width
	return math.clamp((inside + band / 2) / band, 0, 1)
end

local function standingAt(): Vector3?
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	local camera = workspace.CurrentCamera
	return if camera then camera.Focus.Position else nil
end

local function dipOf(zone: Zone): number
	return zone.HazeDip or WorldZonesConfig.BorderBand.HazeDip
end

local function nightNow(): number
	return TownClock.nightAmount(Lighting.ClockTime)
end

local function approach(value: number, goal: number, step: number): number
	if value < goal then
		return math.min(value + step, goal)
	end
	return math.max(value - step, goal)
end

-- ── loop ───────────────────────────────────────────────────────────────

-- The lobby's (town + meadow) look at this night amount: its haze and fog turn dark by night
-- (Noelle 5, Studio 2.12: the day's cream haze painted the far horizon peaks pale against the black
-- sky). Colours switch once at the middle of dusk (they do not blend well), density and fog blend.
local function lobbyAt(base: Look, night: number): Look
	local N = WorldZonesConfig.LobbyNight
	if night <= 0 then
		return base
	end
	local dark = night >= 0.5
	local h = base.Haze
	return {
		Brightness = mix(base.Brightness, N.Brightness or base.Brightness, night),
		Ambient = base.Ambient:Lerp(N.Ambient or base.Ambient, night),
		OutdoorAmbient = base.OutdoorAmbient:Lerp(N.OutdoorAmbient or base.OutdoorAmbient, night),
		ColorShift_Top = base.ColorShift_Top,
		ExposureCompensation = base.ExposureCompensation,
		FogColor = (base.FogColor or Lighting.FogColor):Lerp(N.FogColor, night),
		Haze = {
			Density = mix(h.Density, N.HazeDensity, night),
			Offset = h.Offset,
			Color = if dark then N.HazeColor else h.Color,
			Decay = if dark then N.HazeDecay else h.Decay,
			Glare = mix(h.Glare, 0, night),
			Haze = if dark then N.Haze else h.Haze,
		},
		Grade = base.Grade,
	}
end

function ZoneLook.start()
	local phone = UiKit.isTouch()
	local fogScale = if phone then WorldZonesConfig.PhoneFogScale else 1
	local baseline: Look? = nil -- the server's light, re-read while none of ours is on screen
	local showing: Zone? = nil -- the zone whose light is (partly) on screen
	local shown = 0 -- the weight last written for it
	local lobbyOn = false -- our lobby night look is on screen
	local lobbyIn = 0
	local refreshIn = 0
	local weights: { [string]: number } = {} -- on-screen weight per atmos id (light + weather)
	local lastZone: any = nil
	local calm = 0 -- seconds since a stage run last owned the sky
	local lastCamera: Camera? = nil

	localPlayer:GetAttributeChangedSignal("Zone"):Connect(function()
		local id = localPlayer:GetAttribute("Zone")
		local zone = WorldZones.get(id)
		if zone and id ~= lastZone then
			showBanner(zone)
		end
		lastZone = id
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		local busy = skyBusy(dt)
		calm = if busy then 0 else calm + dt
		local zoneAttr = localPlayer:GetAttribute("Zone")
		local at = standingAt()
		local follow = dt / WorldZonesConfig.FollowSeconds

		-- weights: world zones by depth past their border, lobby areas by the Zone attribute
		local worldSum = 0
		for _, zone in WorldZonesConfig.Zones do
			local goal = if busy or not at then 0 else depthInto(zone, at :: Vector3)
			local w = approach(weights[zone.Id] or 0, goal, follow)
			weights[zone.Id] = w
			worldSum += w
		end
		local overworld = WorldZones.isOverworld(zoneAttr)
		for id in WorldZonesConfig.Lobby do
			local inIt = not busy and (zoneAttr == id or (overworld and WorldZones.isWorldZone(zoneAttr)))
			local w = approach(weights[id] or 0, if inIt then 1 else 0, dt / WorldZonesConfig.BlendSeconds)
			weights[id] = w
		end

		-- light: zones never overlap, so at most one world zone has weight
		if busy then
			if showing then
				revert() -- give back what we changed; the run's own values stay
			end
			showing, shown, baseline, lobbyOn = nil, 0, nil, false -- a run owns the sky: hands off, re-read after
		else
			local top: Zone? = nil
			for _, zone in WorldZonesConfig.Zones do
				if (weights[zone.Id] or 0) > 0 and (not top or weights[zone.Id] > weights[top.Id]) then
					top = zone
				end
			end
			if not showing and not lobbyOn and calm >= WorldZonesConfig.SettleSeconds then
				refreshIn -= dt
				if not baseline or (not top and refreshIn <= 0) then
					refreshIn = 2
					baseline = capture() -- none of ours on screen: exactly the server's light
				end
			end
			local base = baseline
			if base then
				local night = nightNow()
				if top then
					local w = weights[top.Id]
					refreshIn -= dt
					if top ~= showing or math.abs(w - shown) > 0.002 or refreshIn <= 0 then
						refreshIn = 1 -- also keeps the look if the server rewrites a value
						-- blends from the lobby's look at this hour, so crossing a gate by night has no pale flash
						apply(lobbyAt(base, night), top.Look, w, fogScale, dipOf(top), night, base)
						showing, shown = top, w
						lobbyOn = night > 0
					end
				else
					showing, shown = nil, 0
					lobbyIn -= dt
					if night > 0 and (lobbyIn <= 0 or not lobbyOn) then
						lobbyIn = 0.5
						apply(base, lobbyAt(base, night), 1, 1, 0, 0, base)
						lobbyOn = true
					elseif night <= 0 and (lobbyOn or next(written) ~= nil) then
						apply(base, base, 1, 1, 0, 0, base) -- exactly what the server had set
						table.clear(written)
						lobbyOn = false
					end
				end
			end
		end

		-- weather: every layer's rate follows its area's weight
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		if camera ~= lastCamera then
			-- a new camera: the old one took our emitter parts with it
			for _, list in emitters do
				for _, em in list do
					em.part:Destroy()
				end
			end
			table.clear(emitters)
			lastCamera = camera
		end
		local eye = camera.CFrame.Position
		local night = TownClock.nightAmount(Lighting.ClockTime)
		for id, w in weights do
			local atmos = atmosById[id]
			if WorldZonesConfig.Lobby[id] then
				w *= math.max(1 - worldSum, 0) -- the meadow's weather gives way to a zone's
			end
			if w <= 0 and not emitters[id] then
				continue
			end
			for _, em in emittersFor(atmos) do
				local layer = em.layer
				local scale = if phone then layer.PhoneScale or WorldZonesConfig.PhoneRateScale else 1
				local rate = layer.Rate * w * scale * timeWeight(layer, night)
				if em.emitter.Rate ~= rate then
					em.emitter.Rate = rate
				end
				if rate <= 0 then
					continue
				end
				local y = if layer.Anchor == "Ground"
					then WorldZonesConfig.GroundTop + layer.Height + (layer.Thickness or 1) / 2
					else eye.Y + layer.Height
				em.part.CFrame = CFrame.new(eye.X, y, eye.Z)
				if em.part.Parent ~= camera then
					em.part.Parent = camera
				end
			end
		end
	end)
end

return ZoneLook
