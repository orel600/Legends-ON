--!strict
-- Treasure juice (Rill 4, 2.12): opening a secret chest / hidden treasure must feel rewarding, like a
-- big kill (KillJuice). Client only, cosmetic, never sends anything. WorldDiscoveryUi calls play() when
-- the server adds a secret to your DiscSecrets attribute (not for old finds on join).
--   * A gold flash + light at the chest, a ring on the ground, a gold beam shooting up.
--   * Gold coins spring out of the chest in arcs and spin, then fade.
--   * Coin and XP sparks fly into the counters (KillJuice.flyLoot), a phone buzz.
--   * "TREASURE FOUND!" banner with the treasure's name; the trophy chime + unlock sound.
-- Phone-light: ~16 anchored parts for ~1.5 s, one Heartbeat while coins fly. Numbers:
-- WorldDiscoveryConfig.Juice.

local HapticService = game:GetService("HapticService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Cfg = require(ReplicatedStorage.Shared.Config.WorldDiscoveryConfig)
local KillJuice = require(script.Parent.KillJuice)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)

local Juice = Cfg.Juice
local rng = Random.new()

local TreasureJuice = {}

local gui: ScreenGui? = nil
local title: TextLabel? = nil
local subtitle: TextLabel? = nil
local token = 0

local function fxPart(shape: Enum.PartType, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = workspace
	return p
end

local function tween(instance: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService
		:Create(instance, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
		:Play()
end

-- A short strong buzz on gamepads / phones that can vibrate.
local function buzz()
	pcall(function()
		if HapticService:IsVibrationSupported(Enum.UserInputType.Gamepad1) then
			HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, 1)
			task.delay(0.25, function()
				HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, 0)
			end)
		end
	end)
end

local function makeBanner()
	if gui then
		return
	end
	local screen = UiKit.screen("TreasureJuice", 30)
	gui = screen
	local t = UiKit.label(screen, "", 46)
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.26)
	t.Size = UDim2.new(0.9, 0, 0, 58)
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = Juice.Gold
	t.TextStrokeColor3 = Color3.fromRGB(70, 40, 0)
	t.TextStrokeTransparency = 0.1
	t.TextTransparency = 1
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 46
	limit.Parent = t
	local scale = Instance.new("UIScale")
	scale.Parent = t
	title = t
	local s = UiKit.label(screen, "", 24)
	s.AnchorPoint = Vector2.new(0.5, 0.5)
	s.Position = UDim2.fromScale(0.5, 0.26)
	s.Size = UDim2.new(0.9, 0, 0, 30)
	s.Font = Enum.Font.GothamBold
	s.TextColor3 = Color3.new(1, 1, 1)
	s.TextStrokeColor3 = Color3.new(0, 0, 0)
	s.TextStrokeTransparency = 0.3
	s.TextTransparency = 1
	subtitle = s
end

-- Is the LEVEL UP card (XpBar) on screen? It sits mid-screen where the banner goes.
local function levelCardShowing(): boolean
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local xpBar = playerGui and playerGui:FindFirstChild("XpBar")
	local card = xpBar and xpBar:FindFirstChild("LevelUpCard", true)
	return card ~= nil and card:IsA("GuiObject") and card.Visible
end

-- The banner queues behind the LEVEL UP card (the first treasure often levels you up, Studio 2.12):
-- it hides while the card shows and pops back for the rest of its time once the card is gone.
local function showBanner(name: string)
	makeBanner()
	local t, s = title, subtitle
	if not (t and s) then
		return
	end
	token += 1
	local mine = token
	s.Position = UDim2.new(0.5, 0, 0.26, 44) -- under the title (title height + a gap)
	t.Text = Juice.Banner
	s.Text = name
	local function setShown(on: boolean)
		t.TextTransparency = if on then 0 else 1
		t.TextStrokeTransparency = if on then 0.1 else 1
		s.TextTransparency = if on then 0 else 1
		s.TextStrokeTransparency = if on then 0.3 else 1
		local scale = t:FindFirstChildOfClass("UIScale")
		if on and scale then
			scale.Scale = 1.8
			tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end
	task.spawn(function()
		task.wait(0.2) -- the level-up XP lands with the reward: let its card show first (no one-frame overlap)
		local shownFor = 0
		local visible = false
		local waited = 0
		while token == mine and shownFor < Juice.BannerSeconds do
			if levelCardShowing() and waited < Juice.QueueMaxSeconds then
				if visible then
					setShown(false)
					visible = false
				end
				waited += 0.1
			else
				if not visible then
					setShown(true)
					visible = true
				end
				shownFor += 0.1
			end
			task.wait(0.1)
		end
		if token == mine then
			tween(t, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
			tween(s, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end
	end)
end

-- Coins spring out of the chest on arcs, spinning, land around it and fade.
local function coinFountain(from: Vector3)
	type Coin = { part: Part, start: Vector3, land: Vector3, height: number, spin: number }
	local coins: { Coin } = {}
	for _ = 1, Juice.Coins do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(2, 5)
		local p = fxPart(
			Enum.PartType.Cylinder,
			Vector3.new(0.16, 0.9, 0.9),
			CFrame.new(from),
			Juice.Gold,
			Enum.Material.Metal
		)
		table.insert(coins, {
			part = p,
			start = from,
			land = from + Vector3.new(math.cos(a) * r, -1.6, math.sin(a) * r),
			height = rng:NextNumber(3.5, 6.5),
			spin = rng:NextNumber(8, 16),
		})
	end
	local t0 = os.clock()
	local seconds = Juice.CoinSeconds
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		local t = math.min(1, (os.clock() - t0) / seconds)
		for _, c in coins do
			local p = c.start:Lerp(c.land, t) + Vector3.new(0, c.height * 4 * t * (1 - t), 0)
			c.part.CFrame = CFrame.new(p) * CFrame.Angles(0, t * c.spin, math.rad(90) + t * c.spin * 0.6)
		end
		if t >= 1 and conn then
			conn:Disconnect()
			for _, c in coins do
				tween(c.part, 0.5, { Transparency = 1 })
				task.delay(0.55, function()
					c.part:Destroy()
				end)
			end
		end
	end)
end

-- Plays the open effect at a secret chest (a WorldDiscovery "SecretChest" model).
function TreasureJuice.play(chest: Model, name: string)
	local body = chest.PrimaryPart
	local camera = workspace.CurrentCamera
	if not body or not camera then
		return
	end
	local _, size = chest:GetBoundingBox()
	local top = body.Position + Vector3.new(0, size.Y / 2 + 0.6, 0)
	local floor = body.Position - Vector3.new(0, body.Size.Y / 2 - 0.1, 0)

	showBanner(name)
	local lid = chest:FindFirstChild("Lid")
	MusicDirector.playAt("Trophy", if lid and lid:IsA("BasePart") then lid else body)
	MusicDirector.playUi("Unlock")
	KillJuice.flyLoot(top, Juice.LootRank)
	buzz()

	if (camera.CFrame.Position - top).Magnitude > Juice.MaxDistance then
		return -- far away (e.g. the camera swung off): sounds and banner only
	end
	-- flash + light
	local flash = fxPart(Enum.PartType.Ball, Vector3.one, CFrame.new(top), Juice.Gold, Enum.Material.Neon)
	flash.Transparency = 0.1
	local glow = Instance.new("PointLight")
	glow.Color = Juice.Gold
	glow.Range = Juice.FlashRange
	glow.Brightness = 5
	glow.Shadows = false
	glow.Parent = flash
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(Juice.Gold)
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Lifetime = NumberRange.new(0.6, 1.1)
	sparkle.Speed = NumberRange.new(8, 14)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Acceleration = Vector3.new(0, -10, 0)
	sparkle.Rate = 0
	sparkle.Parent = flash
	sparkle:Emit(24)
	tween(flash, 0.35, { Size = Vector3.one * 7, Transparency = 1 })
	tween(glow, 0.9, { Brightness = 0 })
	task.delay(1.2, function()
		flash:Destroy()
	end)
	-- ground ring
	local ring = fxPart(
		Enum.PartType.Cylinder,
		Vector3.new(0.15, 2, 2),
		CFrame.new(floor) * CFrame.Angles(0, 0, math.rad(90)),
		Juice.Gold,
		Enum.Material.Neon
	)
	ring.Transparency = 0.3
	tween(ring, 0.55, { Size = Vector3.new(0.15, 16, 16), Transparency = 1 })
	task.delay(0.6, function()
		ring:Destroy()
	end)
	-- the beam: shoots up out of the chest, then thins and fades
	local h = Juice.BeamHeight
	local beam = fxPart(
		Enum.PartType.Cylinder,
		Vector3.new(1, 2.4, 2.4),
		CFrame.new(top) * CFrame.Angles(0, 0, math.rad(90)),
		Juice.Gold,
		Enum.Material.Neon
	)
	beam.Transparency = 0.25
	tween(beam, 0.3, {
		Size = Vector3.new(h, 2.4, 2.4),
		CFrame = CFrame.new(top + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
	})
	task.delay(0.3, function()
		tween(beam, Juice.BeamSeconds - 0.3, { Size = Vector3.new(h, 0.2, 0.2), Transparency = 1 })
	end)
	task.delay(Juice.BeamSeconds + 0.1, function()
		beam:Destroy()
	end)
	coinFountain(top)
end

return TreasureJuice
