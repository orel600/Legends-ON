--!strict
-- Epic boss and pack-leader fights on YOUR screen (server BossFightService, numbers
-- BossFightConfig, "Magna 8"). Client only, cosmetic, never sends anything.
--   * Intro: thin black bars slide in top and bottom (under the HUD), the boss's name in big
--     letters, a shockwave at its feet, a camera shake. A pack leader's war cry: a ring and its
--     name popping over its head.
--   * Rage: a red shockwave, "<name> is ENRAGED!", red embers and a red glow on it from then on.
--   * "⚠ MOVE!" while you stand inside a power circle that is about to hit (any WildTell disc).
--   * Big hits: a boss / leader blow on you, a slam or power landing near you: shake + a blink of
--     hit-stop on your swing (Shake setting turns the shake off).
--   * Death: the colours drain for a moment (the slow-motion feel, with the slower fall the
--     server asks the animators for), a flash, a light pillar, a shockwave, a fountain of loot
--     sparks and a VICTORY banner. A leader gets a smaller burst and a short drain.
-- Phones: a few anchored tweened parts, one ScreenGui, nothing beyond the server's audience range.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local BossFightConfig = require(ReplicatedStorage.Shared.Config.BossFightConfig)
local ClassSkillConfig = require(ReplicatedStorage.Shared.Config.ClassSkillConfig)
local LevelConfig = require(ReplicatedStorage.Shared.Config.LevelConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local CharacterAnimator = require(script.Parent.CharacterAnimator)
local HitFeedback = require(script.Parent.HitFeedback)
local MusicDirector = require(script.Parent.MusicDirector)
local StormrendFX = require(script.Parent.StormrendFX)
local UiKit = require(script.Parent.UiKit)

local Cfg = BossFightConfig
local Fx = Cfg.Fx
local Theme = UiConfig.Theme
local localPlayer = Players.LocalPlayer
local rng = Random.new()

local BossFightFx = {}

-- ── helpers ────────────────────────────────────────────────────────────

local function myRoot(): BasePart?
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

local function tween(instance: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	local t = TweenService:Create(
		instance,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		goal
	)
	t:Play()
	return t
end

local function groundBelow(at: Vector3): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	if localPlayer.Character then
		table.insert(ignore, localPlayer.Character)
	end
	local creatures = workspace:FindFirstChild("Creatures")
	if creatures then
		table.insert(ignore, creatures)
	end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	local hit = workspace:Raycast(at + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), params)
	return if hit then hit.Position.Y else at.Y - 3
end

-- A cosmetic part: never collides, never blocks a hit, gone after `life` seconds.
local function fxPart(shape: Enum.PartType, size: Vector3, color: Color3, cframe: CFrame, life: number): Part
	local p = Instance.new("Part")
	p.Name = "BossFightFx"
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Neon
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = cframe
	p.Parent = workspace
	task.delay(life, function()
		p:Destroy()
	end)
	return p
end

-- A flat ring that races out from `at` to `radius` and fades.
local function shockwave(at: Vector3, radius: number, color: Color3, seconds: number)
	local y = groundBelow(at) + 0.25
	local flat = CFrame.new(at.X, y, at.Z) * CFrame.Angles(0, 0, math.rad(90))
	local ring = fxPart(Enum.PartType.Cylinder, Vector3.new(0.3, 2, 2), color, flat, seconds + 0.05)
	ring.Transparency = 0.15
	tween(ring, seconds, { Size = Vector3.new(0.3, radius * 2, radius * 2), Transparency = 1 })
	-- a softer, slower second wave
	local soft = fxPart(Enum.PartType.Cylinder, Vector3.new(0.2, 2, 2), color, flat, seconds * 1.4 + 0.05)
	soft.Transparency = 0.5
	tween(soft, seconds * 1.4, { Size = Vector3.new(0.2, radius * 1.3, radius * 1.3), Transparency = 1 })
end

local function shakeNear(at: Vector3, range: number, kind: string, strength: number)
	local root = myRoot()
	if not root then
		return
	end
	local d = (root.Position - at).Magnitude
	if d <= range then
		HitFeedback.shake(kind, strength * (1 - 0.5 * d / range))
	end
end

local function myHitStop(seconds: number)
	local character = localPlayer.Character
	if character and seconds > 0 then
		StormrendFX.hitStop(character, seconds)
		CharacterAnimator.hitStop(character, seconds)
	end
end

-- "Old Mossback, the Walking Hill" -> "OLD MOSSBACK", "the Walking Hill"
local function splitName(name: string): (string, string)
	local title, rest = string.match(name, "^(.-),%s*(.+)$")
	if not title then
		title, rest = string.match(name, "^(.-)%s+(the%s.+)$")
	end
	if title and rest then
		return string.upper(title), rest
	end
	return string.upper(name), ""
end

-- ── screen ─────────────────────────────────────────────────────────────

type Screen = {
	top: Frame,
	bottom: Frame,
	title: TextLabel,
	subtitle: TextLabel,
	titleScale: any,
	danger: TextLabel,
	dangerScale: any,
}
local screen: Screen

local function buildScreen(): Screen
	-- bars: under the HUD (lower DisplayOrder), full screen (ignore the top bar inset)
	local barsGui = UiKit.screen("BossFightBars", Theme.DisplayOrder - 1)
	barsGui.IgnoreGuiInset = true
	barsGui.ScreenInsets = Enum.ScreenInsets.None -- Asta 2.12: notch phones left a gap at both ends
	local function bar(top: boolean): Frame
		local f = Instance.new("Frame")
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0, if top then 1 else 0)
		f.Size = UDim2.fromScale(1, Cfg.Intro.BarHeight)
		f.Position = UDim2.fromScale(0, if top then 0 else 1) -- parked just off screen
		f.Visible = false
		f.Parent = barsGui
		return f
	end
	local top, bottom = bar(true), bar(false)

	local gui = UiKit.screen("BossFightText")
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	local touch = UiKit.isTouch()
	-- Asta 2.12: under the boss bar and its "WORLD BOSS · name" title (y 78+), above the notices (y 200)
	holder.Position = UDim2.fromScale(0.5, if touch then Fx.TitleYTouch else Fx.TitleY)
	holder.Size = if touch then UDim2.new(0.6, 0, 0, 90) else UDim2.fromOffset(620, 100)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	local titleScale = UiKit.scaler(holder)
	local title = UiKit.label(holder, "", 44, Theme.Font)
	title.Size = UDim2.new(1, 0, 0, 56)
	title.TextScaled = true
	title.TextStrokeTransparency = 0.15
	title.Visible = false
	local subtitle = UiKit.label(holder, "", 20, Theme.BodyFont)
	subtitle.Position = UDim2.fromOffset(0, 58)
	subtitle.Size = UDim2.new(1, 0, 0, 26)
	subtitle.Visible = false

	local dangerHolder = Instance.new("Frame")
	dangerHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	dangerHolder.Position = UDim2.fromScale(0.5, if touch then 0.6 else 0.64)
	dangerHolder.Size = UDim2.fromOffset(240, 44)
	dangerHolder.BackgroundTransparency = 1
	dangerHolder.Parent = gui
	local dangerScale = UiKit.scaler(dangerHolder)
	local danger = UiKit.label(dangerHolder, Fx.DangerText, 34, Theme.Font)
	danger.TextColor3 = Color3.fromRGB(255, 70, 50)
	danger.TextStrokeTransparency = 0.1
	danger.Visible = false
	return {
		top = top,
		bottom = bottom,
		title = title,
		subtitle = subtitle,
		titleScale = titleScale,
		danger = danger,
		dangerScale = dangerScale,
	}
end

local barsToken = 0
local function showBars(seconds: number)
	barsToken += 1
	local token = barsToken
	for _, f in { screen.top, screen.bottom } do
		f.Visible = true
	end
	tween(screen.top, 0.3, { Position = UDim2.fromScale(0, Cfg.Intro.BarHeight) })
	tween(screen.bottom, 0.3, { Position = UDim2.fromScale(0, 1 - Cfg.Intro.BarHeight) })
	task.delay(seconds, function()
		if token ~= barsToken then
			return
		end
		tween(screen.top, 0.35, { Position = UDim2.fromScale(0, 0) })
		tween(screen.bottom, 0.35, { Position = UDim2.fromScale(0, 1) })
		task.wait(0.36)
		if token == barsToken then
			screen.top.Visible = false
			screen.bottom.Visible = false
		end
	end)
end

local titleToken = 0
local function showTitle(text: string, sub: string, color: Color3, seconds: number)
	titleToken += 1
	local token = titleToken
	local title, subtitle = screen.title, screen.subtitle
	title.Text = text
	title.TextColor3 = color
	subtitle.Text = sub
	subtitle.TextColor3 = Color3.fromRGB(235, 225, 210)
	title.TextTransparency, title.TextStrokeTransparency = 0, 0.15
	subtitle.TextTransparency, subtitle.TextStrokeTransparency = 0, 0.5
	title.Visible = true
	subtitle.Visible = sub ~= ""
	screen.titleScale:pop(1.5, 0.5)
	task.delay(seconds, function()
		if token ~= titleToken then
			return
		end
		tween(title, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 })
		tween(subtitle, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 })
		task.wait(0.5)
		if token == titleToken then
			title.Visible = false
			subtitle.Visible = false
		end
	end)
end

-- Cards that come with a boss kill and sit in the same middle spot (Asta 2.12): the LEVEL UP card
-- (XpBar, LevelConfig.Bar.PopupSeconds) and the NEW SKILL cards (SkillLoadout: after the level card,
-- one after another). Timed from the same server events those scripts use, so VICTORY queues
-- behind them instead of reading their (fading) frames.
local cardsBusyUntil = 0 -- os.clock()
local skillQueueEnd = 0

local function onStageEvent(kind: any)
	local now = os.clock()
	if kind == "LevelUp" then
		cardsBusyUntil = math.max(cardsBusyUntil, now + LevelConfig.Bar.PopupSeconds + 0.2)
	elseif kind == "SkillUnlocked" then
		local at = math.max(now + LevelConfig.Bar.PopupSeconds + 0.3, skillQueueEnd)
		skillQueueEnd = at + ClassSkillConfig.Fx.NewSkillToastSeconds + 0.2
		cardsBusyUntil = math.max(cardsBusyUntil, skillQueueEnd)
	end
end

-- VICTORY: waits until those cards are done (at most Fx.VictoryMaxWait), then shows.
local function showVictory(line: string)
	titleToken += 1
	local token = titleToken
	task.spawn(function()
		local started = os.clock()
		task.wait(0.3) -- the level-up events arrive with the kill rewards
		while token == titleToken and os.clock() < cardsBusyUntil and os.clock() - started < Fx.VictoryMaxWait do
			task.wait(0.2)
		end
		if token == titleToken then
			showTitle(Fx.VictoryTitle, line, Color3.fromRGB(255, 215, 90), Fx.VictorySeconds)
		end
	end)
end

-- The colour drain: a flash, then the world loses its colour and slowly gets it back.
local function drain(seconds: number, saturation: number, flash: number)
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "BossFightDrain"
	cc.Brightness = flash
	cc.Parent = Lighting
	tween(cc, 0.18, { Brightness = 0, Saturation = saturation, Contrast = 0.12 })
	task.delay(0.18, function()
		tween(cc, seconds, { Saturation = 0, Contrast = 0 }, Enum.EasingStyle.Sine)
	end)
	task.delay(seconds + 0.3, function()
		cc:Destroy()
	end)
end

-- A billboard over a model: its name, popping big then fading (a leader's war cry).
local function nameOver(model: Model, text: string, color: Color3, seconds: number)
	local root = rootOf(model)
	if not root then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "WarCryName"
	gui.Size = UDim2.fromOffset(260, 44)
	gui.StudsOffset = Vector3.new(0, root.Size.Y / 2 + 7, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = Cfg.WarCry.AudienceRange
	gui.Adornee = root
	gui.Parent = root
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Theme.Font
	label.TextScaled = true
	label.Text = string.upper(text)
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.TextStrokeTransparency = 0.1
	label.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = 1.8
	scale.Parent = label
	tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(gui, seconds, { StudsOffset = gui.StudsOffset + Vector3.new(0, 2, 0) }, Enum.EasingStyle.Linear)
	task.delay(seconds * 0.6, function()
		tween(label, seconds * 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
	end)
	task.delay(seconds + 0.05, function()
		gui:Destroy()
	end)
end

-- Red embers + a pulsing red light on an enraged boss, until it is gone.
local function rageGlow(model: Model, color: Color3)
	local root = rootOf(model)
	if not root or root:FindFirstChild("BossRage") then
		return
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "BossRage"
	emitter.Texture = "rbxasset://textures/particles/fire_main.dds"
	emitter.Color = ColorSequence.new(color, Color3.fromRGB(255, 170, 60))
	emitter.LightEmission = 0.9
	emitter.LightInfluence = 0
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 0) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	emitter.Lifetime = NumberRange.new(0.8, 1.3)
	emitter.Speed = NumberRange.new(6, 10)
	emitter.SpreadAngle = Vector2.new(35, 35)
	emitter.Acceleration = Vector3.new(0, 6, 0)
	emitter.Rate = if UiKit.isTouch() then 14 else 24
	emitter.Parent = root
	local light = Instance.new("PointLight")
	light.Name = "BossRageLight"
	light.Color = color
	light.Range = 18
	light.Brightness = 1.2
	light.Parent = root
	local pulse = TweenService:Create(
		light,
		TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Brightness = 2.6 }
	)
	pulse:Play()
	light.Destroying:Connect(function()
		pulse:Cancel() -- an endless tween keeps its light alive otherwise
	end)
end

-- Late comers (streamed in after the rage event): the glow comes from the attribute too.
local function watchRage(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local model = instance
	local function check()
		if model:GetAttribute("WildBoss") == true and model:GetAttribute(Cfg.EnragedAttribute) == true then
			local health = model:GetAttribute("Health")
			if type(health) ~= "number" or health > 0 then
				rageGlow(model, Cfg.Enrage.Color)
			end
		end
	end
	model:GetAttributeChangedSignal(Cfg.EnragedAttribute):Connect(check)
	check()
end

local dangerShown = false
local dangerQuietUntil = 0 -- os.clock(): no "MOVE!" until then (right after a boss falls)

-- ── see-through boss (Asta 2.12) ───────────────────────────────────────
-- A 16-stud giant fills a phone screen: with the camera close behind your hero the camera sat
-- inside its body. While the camera is inside it, or it stands between the camera and your hero,
-- the boss turns see-through for YOU (LocalTransparencyModifier; the camera itself is untouched).

-- Also any BIG creature (Asta 2.12: a Thornhide Charger hid the tank completely): one at least
-- Fx.SeeThroughMinHeight studs tall, measured from its bounding box now and then (looks stream in).
type Faded = { parts: { BasePart }, amount: number, height: number? }
local faded: { [Model]: Faded } = {}
local measured: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- os.clock() of the last size check

local function fadeParts(model: Model): { BasePart }
	local list = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(list, d)
		end
	end
	return list
end

local function blocksView(
	model: Model,
	root: BasePart,
	camera: Camera,
	hero: BasePart,
	measuredHeight: number?
): boolean
	local height = model:GetAttribute("ZoneMonsterHeight")
	local size = if type(height) == "number" then height elseif measuredHeight then measuredHeight else root.Size.Y * 2
	local half = math.max(size * Fx.SeeThroughWidth, 3)
	local cam = camera.CFrame.Position
	local base = root.Position
	-- the camera inside the body (an upright capsule around the root)
	local flat = Vector3.new(cam.X - base.X, 0, cam.Z - base.Z).Magnitude
	if flat <= half and cam.Y >= base.Y - size and cam.Y <= base.Y + size then
		return true
	end
	-- the body between the camera and your hero (flat distance from its axis to that line)
	local a, b = Vector3.new(cam.X, 0, cam.Z), Vector3.new(hero.Position.X, 0, hero.Position.Z)
	local p = Vector3.new(base.X, 0, base.Z)
	local ab = b - a
	local t = if ab.Magnitude > 0.01 then math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1) else 0
	return t > 0.05 and t < 0.95 and (a + ab * t - p).Magnitude <= half
end

local function updateSeeThrough(dt: number)
	local camera = workspace.CurrentCamera
	local hero = myRoot()
	local creatures = workspace:FindFirstChild("Creatures")
	if not camera or not creatures then
		return
	end
	local step = math.min(1, dt / Fx.SeeThroughFadeSeconds)
	local clock = os.clock()
	for _, model in creatures:GetChildren() do
		if not model:IsA("Model") or faded[model] then
			continue
		end
		if model:GetAttribute("WildBoss") == true then
			faded[model] = { parts = fadeParts(model), amount = 0 }
		elseif hero and clock - (measured[model] or -math.huge) >= Fx.SeeThroughMeasureSeconds then
			local root = rootOf(model)
			if root and (root.Position - hero.Position).Magnitude <= Fx.SeeThroughRange then
				-- measured the moment it comes near (Asta: the fade started ~2 s late). Too small: its
				-- look may still be streaming in, so look again soon, not after the full wait (Asta 2.12)
				local height = model:GetExtentsSize().Y
				if height >= Fx.SeeThroughMinHeight then
					measured[model] = clock
					faded[model] = { parts = fadeParts(model), amount = 0, height = height }
				else
					measured[model] = clock - Fx.SeeThroughMeasureSeconds + Fx.SeeThroughRetrySeconds
				end
			end
		end
	end
	for model, entry in faded do
		local root = rootOf(model)
		if model.Parent == nil or not root then
			faded[model] = nil
			continue
		end
		local near = hero ~= nil and (root.Position - hero.Position).Magnitude <= Fx.SeeThroughRange
		local want = if near and hero and blocksView(model, root, camera, hero, entry.height) then Fx.SeeThrough else 0
		if want == entry.amount then
			continue
		end
		if #entry.parts == 0 or math.random() < 0.05 then
			entry.parts = fadeParts(model) -- the rigged look arrives / streams in a little later
		end
		entry.amount = if want > entry.amount
			then math.min(want, entry.amount + step)
			else math.max(want, entry.amount - step)
		for _, part in entry.parts do
			part.LocalTransparencyModifier = entry.amount
		end
	end
end

-- ── events ─────────────────────────────────────────────────────────────

local function onIntro(p: { [string]: any })
	local model, color = p.model, p.color
	if typeof(model) ~= "Instance" or not model:IsA("Model") or typeof(color) ~= "Color3" then
		return
	end
	local root = rootOf(model)
	local at = if root then root.Position else model:GetPivot().Position
	showBars(Cfg.Intro.Seconds)
	-- the hourly boss's own wake banner already names it (it may arrive a moment after this):
	-- no second name on top of it
	local wokeAt = workspace:GetAttribute("WorldBossAt")
	local justWoke = p.world == true and type(wokeAt) == "number" and workspace:GetServerTimeNow() - wokeAt < 6
	if not justWoke and not UiKit.guiShown("WorldBossBanner") and type(p.name) == "string" then
		local title, sub = splitName(p.name)
		showTitle(title, sub, color, Cfg.Intro.Seconds - 0.4)
	end
	shockwave(at, 30, color, 0.9)
	task.delay(0.35, function() -- in time with the roar
		shakeNear(at, Cfg.Intro.AudienceRange, "Explosion", 0.8)
	end)
end

local function onWarCry(p: { [string]: any })
	local model, color = p.model, p.color
	if typeof(model) ~= "Instance" or not model:IsA("Model") or typeof(color) ~= "Color3" then
		return
	end
	local root = rootOf(model)
	if not root then
		return
	end
	shockwave(root.Position, 12, color, 0.6)
	if type(p.name) == "string" then
		nameOver(model, p.name, color, Fx.LeaderBillboardSeconds)
	end
	MusicDirector.playAt("EliteSpawn", root)
	shakeNear(root.Position, 30, "Hit", 0.7)
end

local function onEnrage(p: { [string]: any })
	local model, color = p.model, p.color
	if typeof(model) ~= "Instance" or not model:IsA("Model") or typeof(color) ~= "Color3" then
		return
	end
	local root = rootOf(model)
	local at = if root then root.Position else model:GetPivot().Position
	shockwave(at, 34, color, 0.8)
	-- a short red tint on the whole screen
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "BossFightRage"
	cc.TintColor = Color3.fromRGB(255, 190, 180)
	cc.Contrast = 0.12
	cc.Parent = Lighting
	tween(cc, 1.1, { TintColor = Color3.new(1, 1, 1), Contrast = 0 }, Enum.EasingStyle.Sine)
	task.delay(1.2, function()
		cc:Destroy()
	end)
	shakeNear(at, 80, "Explosion", 1)
	if type(p.name) == "string" then
		local text = string.gsub(Cfg.Enrage.Text, "{name}", (splitName(p.name)))
		showTitle(text, "", color, 2)
	end
	rageGlow(model, color)
end

local function onImpact(p: { [string]: any })
	local at, radius = p.at, p.radius
	if typeof(at) ~= "Vector3" or type(radius) ~= "number" then
		return
	end
	local color = if typeof(p.color) == "Color3" then p.color else Color3.fromRGB(255, 120, 60)
	shockwave(at, radius * 1.15, color, if p.big then 0.55 else 0.4)
	shakeNear(at, Fx.ImpactShakeRange + radius, "Explosion", if p.big then 1.1 else 0.6)
end

-- Gold and tier-coloured sparks thrown out of the body, landing around it.
local function fountain(at: Vector3, color: Color3, count: number)
	local y = groundBelow(at)
	local gold = Color3.fromRGB(255, 205, 80)
	for i = 1, count do
		local a = (i / count) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local distance = rng:NextNumber(4, 10)
		local land = Vector3.new(at.X + math.cos(a) * distance, y + 0.4, at.Z + math.sin(a) * distance)
		local peak = (Vector3.new(at.X, y, at.Z) + land) / 2 + Vector3.new(0, rng:NextNumber(7, 12), 0)
		local spark = fxPart(
			Enum.PartType.Ball,
			Vector3.one * rng:NextNumber(0.5, 0.9),
			if i % 3 == 0 then color else gold,
			CFrame.new(at),
			1.6
		)
		local up = rng:NextNumber(0.35, 0.5)
		tween(spark, up, { CFrame = CFrame.new(peak) }, Enum.EasingStyle.Quad)
		task.delay(up, function()
			if spark.Parent then
				TweenService:Create(
					spark,
					TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ CFrame = CFrame.new(land) }
				):Play()
			end
		end)
		task.delay(up + 0.45, function()
			if spark.Parent then
				tween(spark, 0.6, { Transparency = 1, Size = Vector3.one * 0.1 })
			end
		end)
	end
end

local function onDeath(p: { [string]: any })
	local at, color = p.at, p.color
	if typeof(at) ~= "Vector3" or typeof(color) ~= "Color3" then
		return
	end
	-- a power circle cut short by the fall must not leave "MOVE!" over the VICTORY card
	dangerQuietUntil = os.clock() + 2
	dangerShown = false
	screen.danger.Visible = false
	myHitStop(Fx.BossKillStop)
	drain(Fx.DrainSeconds, Fx.DrainSaturation, Fx.FlashBrightness)
	shakeNear(at, Cfg.Death.AudienceRange, "Explosion", 1.2)
	local y = groundBelow(at)
	-- the light pillar
	local pillar = fxPart(
		Enum.PartType.Cylinder,
		Vector3.new(Fx.PillarHeight, 1, 1),
		color,
		CFrame.new(at.X, y + Fx.PillarHeight / 2, at.Z) * CFrame.Angles(0, 0, math.rad(90)),
		2.4
	)
	pillar.Transparency = 0.1
	tween(pillar, 0.25, { Size = Vector3.new(Fx.PillarHeight, 7, 7) }, Enum.EasingStyle.Back)
	task.delay(0.6, function()
		tween(pillar, 1.7, { Size = Vector3.new(Fx.PillarHeight, 0.4, 0.4), Transparency = 1 }, Enum.EasingStyle.Sine)
	end)
	shockwave(at, Fx.ShockwaveRadius, color, 1.1)
	task.delay(0.5, function()
		fountain(at, color, Fx.FountainCount)
	end)
	MusicDirector.sting("Victory")
	if type(p.name) == "string" then
		local name = (splitName(p.name))
		task.delay(0.4, function()
			local line = string.gsub(Fx.VictoryLine, "{name}", name)
			showVictory(line)
		end)
	end
end

local function onLeaderDeath(p: { [string]: any })
	local at, color = p.at, p.color
	if typeof(at) ~= "Vector3" or typeof(color) ~= "Color3" then
		return
	end
	local root = myRoot()
	if root and (root.Position - at).Magnitude <= 40 then
		myHitStop(Fx.LeaderKillStop)
	end
	drain(0.6, Fx.DrainSaturation * 0.5, Fx.FlashBrightness * 0.5)
	shockwave(at, Fx.LeaderShockwaveRadius, color, 0.7)
	fountain(at, color, math.ceil(Fx.FountainCount / 2))
	shakeNear(at, 40, "Hit", 1)
end

-- A boss / leader blow on you; a boss slam or leap landing near you.
local function bigBody(model: any): boolean
	return typeof(model) == "Instance"
		and model:IsA("Model")
		and (model:GetAttribute("WildBoss") == true or model:GetAttribute("PackLeader") == true)
end

local function onHit(p: { [string]: any })
	local character = localPlayer.Character
	if not character or p.target ~= character or p.lingering or not bigBody(p.attacker) then
		return
	end
	if type(p.amount) ~= "number" or p.amount <= 0 then
		return
	end
	local boss = (p.attacker :: Model):GetAttribute("WildBoss") == true
	HitFeedback.shake("Bump", if boss then 1 else 0.6)
	myHitStop(Fx.HitOnYouStop)
end

local function onAttackStarted(p: { [string]: any })
	local attacker = p.attacker
	if typeof(attacker) ~= "Instance" or not attacker:IsA("Model") then
		return
	end
	if attacker:GetAttribute("WildBoss") ~= true or type(p.actionId) ~= "string" then
		return
	end
	local action = Actions.get(p.actionId)
	if not action then
		return
	end
	-- a leap / charge landing shakes from afar; its plain swing only right next to it
	local moves = action.Movement ~= nil
	task.delay(action.Windup, function()
		if attacker.Parent then
			local at = attacker:GetPivot().Position
			shakeNear(at, if moves then Fx.ImpactShakeRange else 14, "Explosion", if moves then 0.9 else 0.4)
		end
	end)
end

-- ── "MOVE!" ────────────────────────────────────────────────────────────

local function checkDanger()
	local root = myRoot()
	local inside = false
	if root and os.clock() >= dangerQuietUntil then
		local me = root.Position
		for _, part in CollectionService:GetTagged("WildTell") do
			if part:IsA("BasePart") and part.Parent then
				local radius = math.max(part.Size.Y, part.Size.Z) / 2
				local d = part.Position - me
				if Vector3.new(d.X, 0, d.Z).Magnitude <= radius + 0.5 and math.abs(d.Y) <= 8 then
					inside = true
					break
				end
			end
		end
	end
	if inside == dangerShown then
		return
	end
	dangerShown = inside
	screen.danger.Visible = inside
	if inside then
		screen.dangerScale:pop(1.6, 0.25)
	end
end

function BossFightFx.start()
	screen = buildScreen()
	game:GetService("RunService").RenderStepped:Connect(updateSeeThrough)
	-- the pulse of the "MOVE!" line
	TweenService:Create(
		screen.danger,
		TweenInfo.new(0.18, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ TextTransparency = 0.35 }
	):Play()
	Net.getEvent("StageEvent").OnClientEvent:Connect(onStageEvent)
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "Hit" then
			onHit(payload)
		elseif kind == "AttackStarted" then
			onAttackStarted(payload)
		elseif kind == Cfg.Event then
			local which = payload.kind
			if which == "Intro" then
				onIntro(payload)
			elseif which == "WarCry" then
				onWarCry(payload)
			elseif which == "Enrage" then
				onEnrage(payload)
			elseif which == "Impact" then
				onImpact(payload)
			elseif which == "Death" then
				onDeath(payload)
			elseif which == "LeaderDeath" then
				onLeaderDeath(payload)
			end
		end
	end)
	task.spawn(function()
		local creatures = workspace:WaitForChild("Creatures", 30)
		if creatures then
			for _, child in creatures:GetChildren() do
				watchRage(child)
			end
			creatures.ChildAdded:Connect(watchRage)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(Fx.DangerCheckSeconds)
			local ok, err = pcall(checkDanger)
			if not ok then
				warn(`BossFightFx: danger check failed: {err}`)
			end
		end
	end)
end

return BossFightFx
