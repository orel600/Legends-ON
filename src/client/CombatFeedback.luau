--!strict
-- Hit feedback: a rising damage number (the old red flash, crit sparks, chain beam and arrow glow
-- were removed with the pre-toolkit VFX, Orel 3.12; new ones come from the VFX toolkit).
-- Driven only by the server's "Hit" events.

local CollectionService = game:GetService("CollectionService")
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
local Net = require(ReplicatedStorage.Shared.Net)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local CharacterAnimator = require(script.Parent.CharacterAnimator)
local StormrendFX = require(script.Parent.StormrendFX)

local ClientConfig = CombatConfig.Client

local CombatFeedback = {}

local function anchorOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if root and root:IsA("BasePart") then
		return root
	end
	return model:FindFirstChildWhichIsA("BasePart")
end

local telling: { [Model]: number } = {} -- windup tells running (os.clock end)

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

-- Nir 3.12: YOUR critical hit freezes your swing a moment and buzzes the phone (numbers in
-- CritConfig). The old crit sparks were removed with the pre-toolkit VFX (Orel 3.12).
local function critStop(mine: boolean)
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

-- A creature's attack windup: its outline fills with the tell colour for exactly the windup, so the
-- warning is readable in the dark before animations exist. Reuses the CreatureRim highlight when
-- there is one (no extra highlights), else a short-lived one.
local function windupTell(attacker: Model, seconds: number)
	telling[attacker] = os.clock() + seconds
	task.delay(seconds + 0.05, function()
		if telling[attacker] and os.clock() >= telling[attacker] then
			telling[attacker] = nil
		end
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
		arrow = part
	end
	arrow:PivotTo(CFrame.lookAt(origin, origin + direction))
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

-- Visual only: a ring on the ground where an area attack (a hazard, a boss power, arrow rain) will land.
local function drawArea(payload: { [string]: any })
	if payload.fx == "Smoke" or payload.fx == "ColdBurst" then
		return -- hero skills: their looks come from the new VFX toolkit (the old ones were removed)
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
			drawProjectile(payload)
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
			drawArea(payload)
			return
		end
		if kind == "AttackStarted" then
			local action = if type(payload.actionId) == "string" then Actions.get(payload.actionId) else nil
			local attacker = payload.attacker
			if
				action
				and typeof(attacker) == "Instance"
				and attacker:IsA("Model")
				and attacker:GetAttribute("Creature") ~= nil
				and action.Windup > 0
			then
				windupTell(attacker, action.TellSeconds or action.Windup)
			end
			return
		end
		if kind ~= "Hit" then
			return
		end
		local target = payload.target
		local amount = payload.amount
		if typeof(target) == "Instance" and target:IsA("Model") and type(amount) == "number" then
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
			damageNumber(target, shown, killing, crit)
			if crit then
				critStop(payload.attacker == Players.LocalPlayer.Character)
			end
		end
	end)
end

return CombatFeedback
