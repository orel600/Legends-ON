--!strict
-- Hit feedback: a short white flash on the monster hit (red on a hero) and a rising damage number.
-- Driven only by the server's "Hit" events.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local ArenaConfig = require(ReplicatedStorage.Shared.Config.ArenaConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local KillJuiceConfig = require(ReplicatedStorage.Shared.Config.KillJuiceConfig)
local CritConfig = require(ReplicatedStorage.Shared.Config.CritConfig)
local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local TankKitConfig = require(ReplicatedStorage.Shared.Config.TankKitConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local SkillSlots = require(ReplicatedStorage.Shared.Combat.SkillSlots)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local AssassinSmokeFX = require(script.Parent.AssassinSmokeFX)
local HeroPose = require(script.Parent.HeroPose)
local CharacterAnimator = require(script.Parent.CharacterAnimator)
local StormrendFX = require(script.Parent.StormrendFX)
local MageSpellFX = require(script.Parent.MageSpellFX)
local MageFX = require(script.Parent.VFX.MageFX)
local MageInferno = require(script.Parent.VFX.MageInferno)
local WarriorFX = require(script.Parent.VFX.WarriorFX)
local WarriorHitText = require(script.Parent.VFX.WarriorHitText)
local ArcherFX = require(script.Parent.VFX.ArcherFX)
local HitMarkers = require(script.Parent.HitMarkers)

local ClientConfig = CombatConfig.Client

local CombatFeedback = {}

local function anchorOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if root and root:IsA("BasePart") then
		return root
	end
	return model:FindFirstChildWhichIsA("BasePart")
end

-- One flash highlight per model: a new hit re-arms it instead of stacking another (no solid red).
local flashes: { [Model]: { highlight: Highlight, startTime: number, untilTime: number } } = {}

-- A model showing a state or a tell keeps it (HitMarkers.covered): no flash, the damage number still
-- shows. A night fill Highlight is flashed through instead of stacking a second Highlight.
local function flash(model: Model)
	if HitMarkers.covered(model) then
		return
	end
	local hero = Players:GetPlayerFromCharacter(model) ~= nil
	local color = if hero then ClientConfig.HeroFlashColor else ClientConfig.FlashColor
	local peak = if hero then ClientConfig.HeroFlashFillTransparency else ClientConfig.FlashFillTransparency
	if HitMarkers.flashThroughFill(model, color, peak, ClientConfig.FlashSeconds) then
		return
	end
	local now = os.clock()
	local entry = flashes[model]
	if entry and entry.highlight.Parent then
		entry.startTime = now -- re-arm: back to full strength
		entry.untilTime = now + ClientConfig.FlashSeconds
		return
	end
	local highlight = Instance.new("Highlight")
	highlight.Name = "HitFlash"
	highlight.FillColor = color
	highlight.FillTransparency = peak
	highlight.OutlineTransparency = 1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded -- never through walls
	highlight.Adornee = model
	highlight.Parent = model
	local record = { highlight = highlight, startTime = now, untilTime = now + ClientConfig.FlashSeconds }
	flashes[model] = record
	task.spawn(function()
		-- a monster's white fades out (ease-out: bright longest at the hit); a hero's red holds, then goes
		while highlight.Parent do
			local t = os.clock()
			if t >= record.untilTime then
				break
			end
			if not hero then
				local u = (t - record.startTime) / (record.untilTime - record.startTime)
				highlight.FillTransparency = peak + (1 - peak) * u * u
			end
			task.wait()
		end
		highlight:Destroy()
		if flashes[model] == record then
			flashes[model] = nil
		end
	end)
end

-- "GUARD BROKEN" over a creature while its GuardBroken status runs (server time), and its rim
-- turns the break colour (the CreatureRim highlight, when it has one).
local function guardBrokenTell(model: Model)
	local untilTime = model:GetAttribute("GuardBrokenUntil")
	local existing = model:FindFirstChild("GuardBrokenTell")
	if existing then
		existing:Destroy()
	end
	if type(untilTime) ~= "number" then
		return
	end
	local seconds = untilTime - workspace:GetServerTimeNow()
	if seconds <= 0 then
		return
	end
	local look = ArenaConfig.Readability.GuardBroken
	local anchor = anchorOf(model)
	if not anchor then
		return
	end
	local _, size = model:GetBoundingBox()
	local gui = Instance.new("BillboardGui")
	gui.Name = "GuardBrokenTell"
	gui.Adornee = anchor
	gui.AlwaysOnTop = true
	gui.Size = look.Size
	gui.StudsOffsetWorldSpace = Vector3.new(0, size.Y / 2 + look.Height, 0)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = look.TextColor
	label.TextStrokeTransparency = 0.2
	label.Text = look.Text
	label.Parent = gui
	gui.Parent = model
	local rim = model:FindFirstChild("CreatureRim")
	local oldColor: Color3? = nil
	if rim and rim:IsA("Highlight") then
		oldColor = rim.OutlineColor
		rim.OutlineColor = look.RimColor
	end
	task.delay(seconds, function()
		if gui.Parent then
			gui:Destroy()
		end
		if oldColor and rim and rim:IsA("Highlight") and rim.Parent then
			rim.OutlineColor = oldColor
		end
	end)
end

-- While StaggerConvertUntil runs: a small "FREEZE" label with an ice bar that shrinks to zero.
-- Timed status markers (StaggerConvert, Marked, WeakPoint): label + bar that shrinks to zero.
type MarkerLook = { Text: string, Color: Color3, Height: number, Size: UDim2 }
local TIMED_MARKERS: { [string]: MarkerLook } = {
	StaggerConvert = ArenaConfig.Readability.StaggerConvert,
	Marked = ArenaConfig.Readability.Marked,
	WeakPoint = ArenaConfig.Readability.WeakPoint,
}

local function timedMarker(model: Model, status: string, look: MarkerLook)
	local markerName = `{status}Marker`
	local existing = model:FindFirstChild(markerName)
	if existing then
		existing:Destroy()
	end
	local untilTime = model:GetAttribute(`{status}Until`)
	if type(untilTime) ~= "number" then
		return
	end
	local total = untilTime - workspace:GetServerTimeNow()
	local anchor = anchorOf(model)
	if total <= 0 or not anchor then
		return
	end
	local _, size = model:GetBoundingBox()
	local gui = Instance.new("BillboardGui")
	gui.Name = markerName
	gui.Adornee = anchor
	gui.AlwaysOnTop = true
	gui.Size = look.Size
	gui.StudsOffsetWorldSpace = Vector3.new(0, size.Y / 2 + look.Height, 0)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 0.7)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = look.Color
	label.TextStrokeTransparency = 0.3
	label.Text = look.Text
	label.Parent = gui
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.fromScale(0.5, 0.75)
	bar.Size = UDim2.fromScale(1, 0.25)
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = look.Color
	bar.Parent = gui
	gui.Parent = model
	-- Shrinks with the window (the bar's full width = the window when it was set).
	local tween = TweenService:Create(bar, TweenInfo.new(total, Enum.EasingStyle.Linear), {
		Size = UDim2.fromScale(0, 0.25),
	})
	tween:Play()
	task.delay(total, function()
		if gui.Parent then
			gui:Destroy()
		end
	end)
end

local function watchGuardBreaks(instance: Instance)
	if instance:IsA("Model") then
		instance:GetAttributeChangedSignal("GuardBrokenUntil"):Connect(function()
			guardBrokenTell(instance)
		end)
		for status, look in TIMED_MARKERS do
			instance:GetAttributeChangedSignal(`{status}Until`):Connect(function()
				timedMarker(instance, status, look)
			end)
		end
	end
end

local function damageNumber(model: Model, amount: number, killing: boolean?, crit: boolean?)
	local anchor = anchorOf(model)
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not anchor or not playerGui then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "DamageNumber"
	billboard.Adornee = anchor
	billboard.AlwaysOnTop = true
	-- Gauche: bigger hits = bigger numbers that pop in; damage YOU take is red.
	local look = UiConfig.DamageNumbers
	local onMe = model == Players.LocalPlayer.Character
	local weight = math.clamp(amount / look.BigHit, 0, 1)
	local scale = (1 + (look.MaxScale - 1) * weight)
		* (if killing then KillJuiceConfig.KillNumberScale else 1)
		* (if crit then CritConfig.NumberScale else 1)
	local finalSize = UDim2.fromOffset(look.BaseSize.X * scale, look.BaseSize.Y * scale)
	billboard.Size = UDim2.fromOffset(finalSize.X.Offset * 0.5, finalSize.Y.Offset * 0.5)
	billboard.StudsOffset = Vector3.new((math.random() - 0.5) * 2, 2, 0)
	TweenService:Create(billboard, TweenInfo.new(look.PopSeconds, Enum.EasingStyle.Back), { Size = finalSize }):Play()

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = if onMe
		then look.OwnDamageColor
		elseif crit then CritConfig.Color
		elseif killing then KillJuiceConfig.KillNumberColor
		elseif weight >= 1 then look.BigHitColor
		else ClientConfig.DamageNumberColor
	label.TextStrokeTransparency = 0.3
	label.Text = if killing then `{math.round(amount)}!` else tostring(math.round(amount))
	label.Parent = billboard
	if crit then
		-- Nir 3.12: a critical hit = big gold number with a dark-red edge, a small "CRIT!" above it,
		-- popping in tilted (CritConfig).
		label.TextStrokeColor3 = CritConfig.StrokeColor
		label.TextStrokeTransparency = 0
		label.Size = UDim2.fromScale(1, 0.75)
		label.Position = UDim2.fromScale(0, 0.25)
		label.Rotation = CritConfig.TiltDegrees
		TweenService:Create(label, TweenInfo.new(look.PopSeconds * 1.5, Enum.EasingStyle.Back), { Rotation = 0 }):Play()
		local tag = Instance.new("TextLabel")
		tag.BackgroundTransparency = 1
		tag.Size = UDim2.fromScale(1, 0.3)
		tag.Font = Enum.Font.GothamBlack
		tag.TextScaled = true
		tag.TextColor3 = CritConfig.Color
		tag.TextStrokeColor3 = CritConfig.StrokeColor
		tag.TextStrokeTransparency = 0
		tag.Text = CritConfig.Tag
		tag.Parent = billboard
		local fade = TweenInfo.new(ClientConfig.DamageNumberSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(tag, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end
	billboard.Parent = playerGui

	local info = TweenInfo.new(ClientConfig.DamageNumberSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(billboard, info, {
		StudsOffset = billboard.StudsOffset + Vector3.new(0, ClientConfig.DamageNumberRise, 0),
	}):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(ClientConfig.DamageNumberSeconds, function()
		billboard:Destroy()
	end)
end

-- Nir 4.12: a monster running home after its leash shrugs off hits; a grey "Evade" rises instead
-- of a number, so the player sees why the hit did nothing.
local function evadeText(model: Model)
	local anchor = anchorOf(model)
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not anchor or not playerGui then
		return
	end
	local look = UiConfig.DamageNumbers
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "EvadeText"
	billboard.Adornee = anchor
	billboard.AlwaysOnTop = true
	billboard.Size = UDim2.fromOffset(look.BaseSize.X * 1.6, look.BaseSize.Y * 0.8)
	billboard.StudsOffset = Vector3.new((math.random() - 0.5) * 2, 2.5, 0)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(205, 210, 220)
	label.TextStrokeTransparency = 0.3
	label.Text = "Evade"
	label.Parent = billboard
	billboard.Parent = playerGui
	local info = TweenInfo.new(ClientConfig.DamageNumberSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(billboard, info, {
		StudsOffset = billboard.StudsOffset + Vector3.new(0, ClientConfig.DamageNumberRise, 0),
	}):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(ClientConfig.DamageNumberSeconds, function()
		billboard:Destroy()
	end)
end

-- Nir 3.12: a critical hit's sparks at the target; YOUR crit also freezes your swing a moment and
-- buzzes the phone (numbers in CritConfig).
local function critBurst(target: Model, mine: boolean)
	local anchor = anchorOf(target)
	if not anchor then
		return
	end
	local a = Instance.new("Attachment")
	a.WorldPosition = anchor.Position + Vector3.new(0, 1, 0)
	a.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Enabled = false
	e.Color = ColorSequence.new(CritConfig.SparkColor)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Lifetime = NumberRange.new(0.25, 0.45)
	e.Speed = NumberRange.new(14, 22)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	e.Parent = a
	e:Emit(if mine then CritConfig.Sparks else math.ceil(CritConfig.Sparks / 2))
	Debris:AddItem(a, 0.6)
	if not mine then
		return
	end
	local character = Players.LocalPlayer.Character
	if character and CameraConfig.HitStop.Enabled then
		-- after the light stop every hit already has, so the two make one longer pause
		task.delay(CameraConfig.HitStop.LightSeconds, function()
			if character.Parent then
				StormrendFX.hitStop(character, CritConfig.HitStopSeconds)
				CharacterAnimator.hitStop(character, CritConfig.HitStopSeconds)
			end
		end)
	end
	pcall(function()
		local HapticService = game:GetService("HapticService")
		local input = Enum.UserInputType.Touch
		if
			HapticService:IsVibrationSupported(input)
			and HapticService:IsMotorSupported(input, Enum.VibrationMotor.Large)
		then
			HapticService:SetMotor(input, Enum.VibrationMotor.Large, CritConfig.HapticStrength)
			task.delay(CritConfig.HapticSeconds, function()
				pcall(HapticService.SetMotor, HapticService, input, Enum.VibrationMotor.Large, 0)
			end)
		end
	end)
end

-- Visual only: a chain line from the attacker to the hooked target (the server already decided).
local function chainLine(attacker: Model, target: Model)
	local from = anchorOf(attacker)
	local to = anchorOf(target)
	if not from or not to then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Parent = from
	local a1 = Instance.new("Attachment")
	a1.Parent = to
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = TankKitConfig.Visuals.ChainThickness * 2
	beam.Width1 = TankKitConfig.Visuals.ChainThickness * 2
	beam.Color = ColorSequence.new(TankKitConfig.Visuals.ChainColor)
	beam.FaceCamera = true
	beam.Parent = from
	task.delay(TankKitConfig.Visuals.HookChainSeconds, function()
		beam:Destroy()
		a0:Destroy()
		a1:Destroy()
	end)
end

-- A creature's attack windup: its outline fills with the tell colour for exactly the windup, so the
-- warning is readable in the dark before animations exist. Reuses the CreatureRim highlight when
-- there is one (no extra highlights), else a short-lived one.
local function windupTell(attacker: Model, seconds: number)
	local untilClock = os.clock() + seconds
	HitMarkers.tell(attacker, untilClock)
	task.delay(seconds + 0.05, function()
		HitMarkers.untell(attacker, untilClock)
	end)
	local tell = ArenaConfig.Readability.WindupTell
	local highlight = attacker:FindFirstChild("CreatureRim")
	local temporary = false
	if not highlight or not highlight:IsA("Highlight") then
		local created = Instance.new("Highlight")
		created.OutlineTransparency = 1
		created.Adornee = attacker
		created.Parent = attacker
		highlight = created
		temporary = true
	end
	local h = highlight :: Highlight
	local oldColor, oldFill = h.FillColor, h.FillTransparency
	h.FillColor = tell.Color
	-- A real animated model (the wild boss) already shows its windup: a lighter fill keeps its texture.
	local modelFill = attacker:GetAttribute("WindupFillTransparency")
	h.FillTransparency = if type(modelFill) == "number" then modelFill else tell.FillTransparency
	task.delay(seconds, function()
		if temporary then
			h:Destroy()
		elseif h.Parent then
			h.FillColor = oldColor
			h.FillTransparency = oldFill
		end
	end)
end

-- Visual only: an arrow moving along the server's announced line (the server already decides hits).
local arrows: { [number]: PVInstance } = {}

local arrowStarts: { [PVInstance]: number } = {}
local arrowStops: { [PVInstance]: number } = {}
local ARROW_MIN_SECONDS = 0.12 -- an arrow stays on screen at least this long, even point blank

-- Where an archer arrow stops: a cyan flash + ring drawn ON TOP of everything (BillboardGui
-- AlwaysOnTop), so a point-blank shot into a wolf touching the hero is still seen (Asta 2.12: the
-- arrow hid inside the wolf, and a particle burst was drawn behind the wolf's body).
local IMPACT_CYAN = Color3.fromRGB(90, 220, 255)
local function arrowImpact(at: Vector3)
	local part = Instance.new("Part")
	part.Name = "ArrowImpact"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.CFrame = CFrame.new(at)
	part.Parent = workspace
	local board = Instance.new("BillboardGui")
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.Size = UDim2.fromScale(4, 4) -- studs
	board.Adornee = part
	board.Parent = part
	local glow = Instance.new("Frame") -- a bright disc (a plain circle: no image asset to load)
	glow.BackgroundColor3 = Color3.fromRGB(200, 245, 255)
	glow.BackgroundTransparency = 0.05
	glow.BorderSizePixel = 0
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = glow
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromScale(0.35, 0.35)
	glow.Parent = board
	local ring = Instance.new("Frame")
	ring.BackgroundTransparency = 1
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(0.2, 0.2)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = IMPACT_CYAN
	stroke.Thickness = 3
	stroke.Parent = ring
	ring.Parent = board
	local info = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(glow, info, { Size = UDim2.fromScale(0.6, 0.6), BackgroundTransparency = 1 }):Play()
	TweenService:Create(ring, info, { Size = UDim2.fromScale(0.9, 0.9) }):Play()
	TweenService:Create(stroke, info, { Transparency = 1 }):Play()
	Debris:AddItem(part, 0.3)
end

-- A glowing streak + light on an arrow (any arrow model or the placeholder part).
local function addArrowGlow(arrow: PVInstance)
	local holder: BasePart? = if arrow:IsA("BasePart")
		then arrow
		elseif arrow:IsA("Model") then (arrow.PrimaryPart or arrow:FindFirstChildWhichIsA("BasePart", true))
		else nil
	if not holder then
		return
	end
	local length = math.max(holder.Size.Z, 1)
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, 0.22, length / 2)
	top.Parent = holder
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, -0.22, length / 2)
	bottom.Parent = holder
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Lifetime = 0.22
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 250, 220), Color3.fromRGB(120, 230, 255))
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.WidthScale = NumberSequence.new(1, 0.3)
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Parent = holder
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(150, 230, 255)
	light.Range = 8
	light.Brightness = 2
	light.Parent = holder
end

-- ARI's arrow (copied to ReplicatedStorage.ModelAssets.Projectiles by the server), if the place has it.
local function arrowTemplate(): Model?
	local assets = ReplicatedStorage:FindFirstChild(ModelSwapConfig.ReplicatedAssets)
	local projectiles = if assets then assets:FindFirstChild(ModelSwapConfig.ProjectilesFolder) else nil
	local arrow = if projectiles then projectiles:FindFirstChild(ModelSwapConfig.ArrowModelName) else nil
	return if arrow and arrow:IsA("Model") then arrow else nil
end

local function drawProjectile(payload: { [string]: any })
	local origin, direction = payload.origin, payload.direction
	local speed, lifetime, id = payload.speed, payload.lifetime, payload.id
	if
		typeof(origin) ~= "Vector3"
		or typeof(direction) ~= "Vector3"
		or type(speed) ~= "number"
		or type(lifetime) ~= "number"
		or type(id) ~= "number"
	then
		return
	end
	local isArrow = not payload.net
		and type(payload.actionId) == "string"
		and string.sub(payload.actionId, 1, 6) == "Archer"
	local template = if isArrow then arrowTemplate() else nil
	local arrow: PVInstance
	if template then
		-- The real arrow points along -Z (LookVector), pivot at its centre: CFrame.lookAt fits it.
		local model = template:Clone()
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
			end
		end
		arrow = model
	else
		local part = Instance.new("Part")
		part.Name = "ArrowVisual"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		local look = ArenaConfig.Readability.ArrowPlaceholder
		part.Size = if payload.net then Vector3.new(1.4, 1.4, 0.3) else look.Size
		part.Material = Enum.Material.Neon
		part.Color = if payload.net then Color3.fromRGB(200, 200, 160) else look.Color
		if not payload.net then
			-- A short streak behind it so it reads at range in the fog (QUINN: thin at 60 studs).
			local top = Instance.new("Attachment")
			top.Position = Vector3.new(0, look.TrailWidth / 2, look.Size.Z / 2)
			top.Parent = part
			local bottom = Instance.new("Attachment")
			bottom.Position = Vector3.new(0, -look.TrailWidth / 2, look.Size.Z / 2)
			bottom.Parent = part
			local trail = Instance.new("Trail")
			trail.Attachment0 = top
			trail.Attachment1 = bottom
			trail.Lifetime = look.TrailSeconds
			trail.Color = ColorSequence.new(look.Color)
			trail.Transparency = NumberSequence.new(look.TrailTransparency, 1)
			trail.LightEmission = 1
			trail.FaceCamera = true
			trail.Parent = part
		end
		arrow = part
	end
	arrow:PivotTo(CFrame.lookAt(origin, origin + direction))
	if isArrow and not SkillSlots.inArena(origin) then
		addArrowGlow(arrow) -- open world: a bright streak + light so every shot is seen (Asta: 1 frame)
	end
	arrow.Parent = workspace
	arrows[id] = arrow
	local started = os.clock()
	arrowStarts[arrow] = started
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		local stopAt = arrowStops[arrow]
		if t >= lifetime or (stopAt and os.clock() >= stopAt) or (arrows[id] ~= arrow and not stopAt) then
			arrowStops[arrow] = nil
			arrowStarts[arrow] = nil
			connection:Disconnect()
			arrow:Destroy()
			if arrows[id] == arrow then
				arrows[id] = nil
			end
			return
		end
		if stopAt then
			return -- the hit ended the flight: hold where it struck until the minimum time is up
		end
		local position = origin + direction * speed * t
		arrow:PivotTo(CFrame.lookAt(position, position + direction))
	end)
end

-- Visual only: a ring on the ground where an area attack (arrow rain) will land.
local function drawArea(payload: { [string]: any })
	if AssassinSmokeFX.drawsArea(payload) then
		AssassinSmokeFX.onArea(payload) -- the smoke bomb replaces the disc out here
		return
	end
	if MageSpellFX.drawsArea(payload) then
		return -- the Cold Burst has its own look
	end
	if MageFX.owns(payload.attacker, payload.actionId) or MageInferno.owns(payload.attacker, payload.actionId) then
		return -- MageFX draws the Mage's picked areas (MG7 well, MG8 meteor): no pre-toolkit flat disc
	end
	local position, radius, duration = payload.position, payload.radius, payload.duration
	if typeof(position) ~= "Vector3" or type(radius) ~= "number" or type(duration) ~= "number" then
		return
	end
	local disc = Instance.new("Part")
	disc.Name = "AreaMarker"
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanQuery = false
	disc.CanTouch = false
	disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(0.2, radius * 2, radius * 2)
	disc.CFrame = CFrame.new(position + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
	disc.Material = Enum.Material.Neon
	disc.Color = if typeof(payload.color) == "Color3" then payload.color else Color3.fromRGB(255, 120, 60)
	disc.Transparency = 0.7
	disc.Parent = workspace
	task.delay(duration, function()
		disc:Destroy()
	end)
end

function CombatFeedback.start()
	for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
		watchGuardBreaks(instance)
	end
	CollectionService:GetInstanceAddedSignal(CombatConfig.Tag):Connect(watchGuardBreaks)

	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "Projectile" then
			if not ArcherFX.ownsProjectile(payload) and not MageInferno.owns(payload.owner, payload.actionId) then -- ArcherFX draws the picked arrow B; the Fire Mage its bolts
				drawProjectile(payload)
			end
			return
		elseif kind == "ProjectileEnd" then
			local arrow = if type(payload.id) == "number" then arrows[payload.id] else nil
			if arrow then
				arrows[payload.id] = nil -- the draw loop sees this and removes it
				-- ...but never before the eye caught it: a point-blank shot ended in 1-2 frames
				local started = arrowStarts[arrow]
				if started then
					arrowStops[arrow] = math.max(os.clock(), started + ARROW_MIN_SECONDS)
				end
			end
			return
		elseif kind == "CreatureTell" then
			-- a creature's no-action pause (boss phase change): the windup tell, lit for `seconds`
			local model, seconds = payload.model, payload.seconds
			if typeof(model) == "Instance" and model:IsA("Model") and type(seconds) == "number" and seconds > 0 then
				windupTell(model, seconds)
			end
			return
		elseif kind == "AreaMarker" then
			if not ArcherFX.drawsArea(payload) then -- ArcherFX draws the arrow rain (AR4)
				drawArea(payload)
			end
			return
		elseif kind == "Evaded" then
			local target = payload.target
			if typeof(target) == "Instance" and target:IsA("Model") then
				evadeText(target)
			end
			return
		end
		if kind == "AttackStarted" then
			local action = if type(payload.actionId) == "string" then Actions.get(payload.actionId) else nil
			local attacker, target = payload.attacker, payload.target
			if
				action
				and typeof(attacker) == "Instance"
				and attacker:IsA("Model")
				and attacker:GetAttribute("Creature") ~= nil
				and action.Windup > 0
			then
				windupTell(attacker, action.TellSeconds or action.Windup)
			end
			if
				action
				and action.Hook
				and typeof(attacker) == "Instance"
				and attacker:IsA("Model")
				and typeof(target) == "Instance"
				and target:IsA("Model")
			then
				chainLine(attacker, target)
			end
			return
		end
		if kind ~= "Hit" then
			return
		end
		local target = payload.target
		local amount = payload.amount
		if typeof(target) == "Instance" and target:IsA("Model") and type(amount) == "number" then
			-- (by or on a Warrior: WarriorHitFlash only; an Archer's picked hits: ArcherFX's toon impact only)
			if not WarriorFX.ownsFlash(payload) and not ArcherFX.ownsHit(payload) then
				HeroPose.atImpact(payload, function()
					flash(target) -- with the blade, not at the end of the windup (HeroPose.ImpactAt)
				end)
			end
			-- Magna 7: the finishing blow on a wild creature gets a bigger gold number.
			local room = target:GetAttribute("Room")
			local killing = type(payload.health) == "number"
				and payload.health <= 0
				and type(room) == "number"
				and room >= KillJuiceConfig.FirstRoomId
			local crit = payload.crit == true
			-- Asta 3.12: a killing crit showed only the HP left ("CRIT! 5!"); show the full crit damage.
			local shown = if crit and type(payload.critDamage) == "number"
				then math.max(amount, payload.critDamage)
				else amount
			-- Warrior AAA (10C): a Warrior's own action hits get the forged-steel bold number; all else unchanged
			local warriorAnchor = if WarriorHitText.owns(payload) then anchorOf(target) else nil
			if warriorAnchor then
				WarriorHitText.show(warriorAnchor, shown, payload, killing, crit)
			else
				damageNumber(target, shown, killing, crit)
			end
			if crit then
				critBurst(target, payload.attacker == Players.LocalPlayer.Character)
			end
			-- an archer arrow's hit: the on-top flash at the side facing the archer. From the Hit, not
			-- ProjectileEnd: a piercing arrow flies on through a point-blank wolf and never "ends" there
			local attacker, actionId = payload.attacker, payload.actionId
			if
				type(actionId) == "string"
				and string.sub(actionId, 1, 6) == "Archer"
				and not payload.lingering
				and not ArcherFX.ownsHit(payload) -- ArcherFX plays the picked impact
				and typeof(attacker) == "Instance"
				and attacker:IsA("Model")
			then
				local at = anchorOf(target)
				local from = anchorOf(attacker)
				if at and from and not SkillSlots.inArena(at.Position) then
					local toward = from.Position - at.Position
					local flat = Vector3.new(toward.X, 0, toward.Z)
					local face = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zero
					arrowImpact(at.Position + face * 1.2 + Vector3.new(0, 0.5, 0))
				end
			end
		end
	end)
end

return CombatFeedback
