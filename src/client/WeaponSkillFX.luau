--!strict
-- Weapon skill looks (Gauche 3). Client only, purely cosmetic; the server decides every hit.
--   * Ember Slash: a two-layer flame crescent that sweeps across the swing, flame + ember bursts
--     along it, a fire flare on the weapon, a light pulse, and (your own slash) a short warm screen tint.
--   * Ignite: an expanding fire ring, a flash ball, a flame/ember fountain and a boom.
--   * Scorch pips: 1-3 flame pips over a monster (server attribute); at full they pulse white-hot,
--     telling you "slash now".
--   * Cooldown: on the phone "Skill" button (a dark fill + seconds) and a small R-key card on PC.
-- Numbers: WeaponSkillConfig (Fx + the skill's colours).

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)
local WeaponSkillConfig = require(ReplicatedStorage.Shared.Config.WeaponSkillConfig)
local Net = require(ReplicatedStorage.Shared.Net)

local Ember = WeaponSkillConfig.Skills.EmberSlash
local Fx = WeaponSkillConfig.Fx
local localPlayer = Players.LocalPlayer

local FIRE_TEXTURE = "rbxasset://textures/particles/fire_main.dds"
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

local WeaponSkillFX = {}

local fxFolder: Folder? = nil
local function folder(): Folder
	if fxFolder and fxFolder.Parent then
		return fxFolder
	end
	local f = Instance.new("Folder")
	f.Name = "WeaponSkillFX"
	f.Parent = workspace
	fxFolder = f
	return f
end

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

local function neon(size: Vector3, cframe: CFrame, color: Color3, transparency: number, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Transparency = transparency
	p.Parent = folder()
	return p
end

local function tween(instance: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService
		:Create(instance, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
		:Play()
end

-- A one-shot particle burst at a world point.
local function burst(at: Vector3, kind: "Flame" | "Ember", count: number, speed: NumberRange, spread: number)
	local holder = Instance.new("Attachment")
	holder.WorldPosition = at
	holder.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.LightEmission = 1
	e.LightInfluence = 0
	e.SpreadAngle = Vector2.new(spread, spread)
	e.Speed = speed
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-180, 180)
	if kind == "Flame" then
		e.Texture = FIRE_TEXTURE
		e.Lifetime = NumberRange.new(0.25, 0.5)
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.6),
			NumberSequenceKeypoint.new(0.4, 2.4),
			NumberSequenceKeypoint.new(1, 0.2),
		})
		e.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Ember.CoreColor),
			ColorSequenceKeypoint.new(0.35, Ember.EmberColor),
			ColorSequenceKeypoint.new(1, Ember.EdgeColor),
		})
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Acceleration = Vector3.new(0, 10, 0)
		e.Drag = 4
	else
		e.Texture = SPARK_TEXTURE
		e.Lifetime = NumberRange.new(0.5, 1.1)
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 0),
		})
		e.Color = ColorSequence.new(Ember.CoreColor, Ember.EmberColor)
		e.Acceleration = Vector3.new(0, 6, 0)
		e.Drag = 2
	end
	e.Parent = holder
	e:Emit(count)
	Debris:AddItem(holder, 1.4)
end

local function lightPulse(at: Vector3, brightness: number, range: number, seconds: number)
	local holder = Instance.new("Attachment")
	holder.WorldPosition = at
	holder.Parent = workspace.Terrain
	local light = Instance.new("PointLight")
	light.Color = Ember.EmberColor
	light.Brightness = brightness
	light.Range = range
	light.Shadows = false
	light.Parent = holder
	tween(light, seconds, { Brightness = 0 })
	Debris:AddItem(holder, seconds + 0.1)
end

local soundIds: { [string]: number } = {}
local function playSound(eventName: string, at: Vector3, speed: number, volume: number)
	local def = (SoundConfig.Events :: any)[eventName]
	if not def then
		return
	end
	local id = soundIds[eventName] or def.Ids[1]
	soundIds[eventName] = id
	local holder = Instance.new("Attachment")
	holder.WorldPosition = at
	holder.Parent = workspace.Terrain
	local sound = Instance.new("Sound")
	sound.SoundId = `rbxassetid://{id}`
	sound.Volume = volume
	sound.PlaybackSpeed = speed
	sound.RollOffMaxDistance = def.RollOffMaxDistance
	sound.Parent = holder
	sound:Play()
	Debris:AddItem(holder, 3)
end

-- The weapon catches fire for the swing.
local function weaponFlare(attacker: Model, seconds: number)
	for _, child in attacker:GetDescendants() do
		if child:IsA("BasePart") and child:FindFirstAncestor("KitWeapon") then
			local fire = Instance.new("ParticleEmitter")
			fire.Texture = FIRE_TEXTURE
			fire.LightEmission = 1
			fire.Rate = 60
			fire.Lifetime = NumberRange.new(0.15, 0.3)
			fire.Speed = NumberRange.new(1, 3)
			fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
			fire.Color = ColorSequence.new(Ember.CoreColor, Ember.EdgeColor)
			fire.Acceleration = Vector3.new(0, 8, 0)
			fire.Parent = child
			Debris:AddItem(fire, seconds)
		end
	end
end

local screenTint: ColorCorrectionEffect? = nil
local function screenFlash()
	if not screenTint or not screenTint.Parent then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "EmberSlashTint"
		cc.Parent = Lighting
		screenTint = cc
	end
	local cc = screenTint :: ColorCorrectionEffect
	cc.TintColor = Fx.ScreenTint
	cc.Brightness = 0.08
	cc.Saturation = 0.15
	tween(cc, Fx.ScreenFlashSeconds, {
		TintColor = Color3.new(1, 1, 1),
		Brightness = 0,
		Saturation = 0,
	})
end

-- The flame crescent: segments appear one after another across the swing (right to left), each an
-- outer orange blade and a pale-hot core, thick in the middle and thin at the tips, then they rise,
-- swell and fade.
local function slash(attacker: Model, aim: Vector3?)
	local root = rootOf(attacker)
	if not root then
		return
	end
	local look = if aim then Vector3.new(aim.X, 0, aim.Z) else Vector3.zero
	if look.Magnitude < 0.01 then
		look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	if look.Magnitude < 0.01 then
		return
	end
	local frame = CFrame.lookAt(root.Position, root.Position + look.Unit)
	local half = math.rad(Ember.Action.Shape and (Ember.Action.Shape :: any).AngleDegrees or 160) / 2
	local n = Fx.ArcSegments
	local radius = Fx.ArcRadius
	local segLength = 2 * radius * math.sin(half / n) * 1.25
	weaponFlare(attacker, 0.6)
	lightPulse(frame.Position + frame.LookVector * radius * 0.6, 5, 22, 0.45)
	if attacker == localPlayer.Character then
		screenFlash()
	end
	playSound("Swing", root.Position, 0.75, 0.9)
	for i = 0, n - 1 do
		local t = i / (n - 1) -- 0 = right tip, 1 = left tip
		local angle = half - 2 * half * t
		local profile = math.sin(math.pi * t) -- 0 at the tips, 1 in the middle
		local tilt = (t - 0.5) * 0.9 -- the blade rises slightly to the left (a diagonal cut)
		local cf = frame
			* CFrame.Angles(0, angle, 0)
			* CFrame.new(0, tilt, -radius)
			* CFrame.Angles(0, 0, math.rad(-12))
		task.delay(Fx.SweepSeconds * t, function()
			local width = 0.5 + 2.1 * profile
			local outer = neon(Vector3.new(segLength, 0.25, width), cf, Ember.EdgeColor, 0.15)
			local core = neon(
				Vector3.new(segLength * 0.9, 0.3, width * 0.45),
				cf * CFrame.new(0, 0.02, -width * 0.15),
				Ember.CoreColor,
				0.05
			)
			for _, part in { outer, core } do
				tween(part, Fx.FadeSeconds, {
					Transparency = 1,
					Size = part.Size * Vector3.new(1, 1, 1.6),
					CFrame = part.CFrame * CFrame.new(0, 0.8, -0.6),
				})
				Debris:AddItem(part, Fx.FadeSeconds + 0.05)
			end
			if i % 3 == 0 then
				burst(cf.Position, "Flame", 4, NumberRange.new(2, 5), 25)
				burst(cf.Position, "Ember", 6, NumberRange.new(6, 12), 60)
			end
		end)
	end
end

local function ignite(at: Vector3, radius: number)
	local flat = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90))
	-- Asta 30.11 (iPhone): the old white-hot ball + strong light flooded a third of the screen.
	-- Now: an orange ring along the ground, a small short ball, a softer light.
	local ring = neon(Vector3.new(0.3, 2, 2), flat, Ember.EdgeColor, 0.35, Enum.PartType.Cylinder)
	tween(ring, Fx.IgniteRingSeconds, { Size = Vector3.new(0.3, radius * 2, radius * 2), Transparency = 1 })
	Debris:AddItem(ring, Fx.IgniteRingSeconds + 0.05)
	local ball = neon(Vector3.one * 1.5, CFrame.new(at), Ember.EmberColor, 0.45, Enum.PartType.Ball)
	tween(ball, 0.2, { Size = Vector3.one * radius * 0.45, Transparency = 1 })
	Debris:AddItem(ball, 0.25)
	burst(at, "Flame", 14, NumberRange.new(8, 16), 180)
	burst(at, "Ember", 30, NumberRange.new(14, 26), 180)
	lightPulse(at, 3, radius * 2, 0.45)
	playSound("Slam", at, 1.15, 1)
end

-- ---------- Scorch pips
local pips: { [Model]: BillboardGui } = {}

local function setPips(model: Model)
	local stacks = model:GetAttribute(WeaponSkillConfig.StacksAttribute)
	local count = if type(stacks) == "number" then stacks else 0
	local gui = pips[model]
	if count <= 0 then
		if gui then
			gui:Destroy()
			pips[model] = nil
		end
		return
	end
	local root = rootOf(model)
	if not root then
		return
	end
	if not gui then
		local g = Instance.new("BillboardGui")
		g.Name = "ScorchPips"
		g.Adornee = root
		g.AlwaysOnTop = true
		g.MaxDistance = 90
		g.StudsOffset = Vector3.new(0, Fx.PipOffsetY, 0)
		g.Size = UDim2.fromOffset(Fx.PipSize * Ember.MaxStacks + 4 * (Ember.MaxStacks - 1), Fx.PipSize * 1.4)
		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.VerticalAlignment = Enum.VerticalAlignment.Center
		layout.Padding = UDim.new(0, 4)
		layout.Parent = g
		for i = 1, Ember.MaxStacks do
			local pip = Instance.new("Frame")
			pip.Name = `Pip{i}`
			pip.LayoutOrder = i
			pip.Size = UDim2.fromOffset(Fx.PipSize, Fx.PipSize * 1.3)
			pip.BorderSizePixel = 0
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = pip
			local stroke = Instance.new("UIStroke")
			stroke.Color = Color3.fromRGB(60, 20, 0)
			stroke.Thickness = 1.5
			stroke.Parent = pip
			local gradient = Instance.new("UIGradient")
			gradient.Rotation = -90
			gradient.Parent = pip
			pip.Parent = g
		end
		g.Parent = root
		pips[model] = g
		gui = g
	end
	local full = count >= Ember.MaxStacks
	for i = 1, Ember.MaxStacks do
		local pip = (gui :: BillboardGui):FindFirstChild(`Pip{i}`) :: Frame?
		if pip then
			local lit = i <= count
			pip.BackgroundColor3 = Color3.new(1, 1, 1)
			pip.BackgroundTransparency = if lit then 0 else 0.75
			local gradient = pip:FindFirstChildOfClass("UIGradient")
			if gradient then
				gradient.Color = if full
					then ColorSequence.new(Color3.fromRGB(255, 255, 230), Ember.CoreColor)
					elseif lit then ColorSequence.new(Ember.EdgeColor, Ember.CoreColor)
					else ColorSequence.new(Color3.fromRGB(60, 40, 30), Color3.fromRGB(90, 60, 40))
			end
			local stroke = pip:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = if full then Ember.EdgeColor else Color3.fromRGB(60, 20, 0)
				stroke.Thickness = if full then 2.5 else 1.5
			end
		end
	end
	gui.Size = UDim2.fromOffset(
		(Fx.PipSize * Ember.MaxStacks + 4 * (Ember.MaxStacks - 1)) * (if full then 1.25 else 1),
		Fx.PipSize * 1.4 * (if full then 1.25 else 1)
	)
end

local function watchCombatant(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local model = instance
	model:GetAttributeChangedSignal(WeaponSkillConfig.StacksAttribute):Connect(function()
		setPips(model)
	end)
	model.Destroying:Connect(function()
		pips[model] = nil
	end)
	setPips(model)
end

-- ---------- cooldown HUD
local function skillDef(): any?
	local weapon = localPlayer:GetAttribute("Gear_Weapon")
	local id = if type(weapon) == "string" then WeaponSkillConfig.ByWeapon[weapon] else nil
	return if id then (WeaponSkillConfig.Skills :: any)[id] else nil
end

local function remaining(def: any): number
	local character = localPlayer.Character
	local readyAt = if character
		then character:GetAttribute(CombatConfig.CooldownAttributePrefix .. def.ActionId)
		else nil
	return if type(readyAt) == "number" then math.max(0, readyAt - workspace:GetServerTimeNow()) else 0
end

local function makeCooldownOverlay(parent: GuiObject): (Frame, TextLabel)
	local shade = Instance.new("Frame")
	shade.Name = "SkillCooldown"
	shade.AnchorPoint = Vector2.new(0, 1)
	shade.Position = UDim2.fromScale(0, 1)
	shade.Size = UDim2.fromScale(1, 0)
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.35
	shade.BorderSizePixel = 0
	shade.ZIndex = (parent.ZIndex or 1) + 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = shade
	shade.Parent = parent
	local seconds = Instance.new("TextLabel")
	seconds.Name = "SkillSeconds"
	seconds.BackgroundTransparency = 1
	seconds.Size = UDim2.fromScale(1, 1)
	seconds.Font = Enum.Font.GothamBlack
	seconds.TextScaled = true
	seconds.TextColor3 = Color3.new(1, 1, 1)
	seconds.ZIndex = shade.ZIndex + 1
	seconds.Text = ""
	seconds.Parent = parent
	return shade, seconds
end

local function startHud()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	-- PC / gamepad card (bottom right): key, name, cooldown.
	local card: Frame? = nil
	local cardShade: Frame? = nil
	local cardSeconds: TextLabel? = nil
	-- Everyone except phone-only players (they get the cooldown on the Skill button instead).
	if UserInputService.KeyboardEnabled or not UserInputService.TouchEnabled then
		local gui = Instance.new("ScreenGui")
		gui.Name = "WeaponSkillHud"
		gui.ResetOnSpawn = false
		gui.Parent = playerGui
		local c = Instance.new("Frame")
		c.AnchorPoint = Vector2.new(1, 1)
		c.Position = UDim2.new(1, -16, 1, -16)
		c.Size = UDim2.fromOffset(180, 44)
		c.BackgroundColor3 = Color3.fromRGB(30, 22, 18)
		c.BackgroundTransparency = 0.2
		c.Visible = false
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10)
		corner.Parent = c
		local stroke = Instance.new("UIStroke")
		stroke.Color = Ember.EdgeColor
		stroke.Thickness = 2
		stroke.Parent = c
		local key = Instance.new("TextLabel")
		key.BackgroundColor3 = Ember.EdgeColor
		key.Position = UDim2.fromOffset(6, 6)
		key.Size = UDim2.fromOffset(32, 32)
		key.Font = Enum.Font.GothamBlack
		key.TextScaled = true
		key.TextColor3 = Color3.new(1, 1, 1)
		key.Text = Fx.HudKeyText
		local keyCorner = Instance.new("UICorner")
		keyCorner.CornerRadius = UDim.new(0, 8)
		keyCorner.Parent = key
		key.Parent = c
		local name = Instance.new("TextLabel")
		name.Name = "SkillName"
		name.BackgroundTransparency = 1
		name.Position = UDim2.fromOffset(46, 0)
		name.Size = UDim2.new(1, -52, 1, 0)
		name.Font = Enum.Font.GothamBold
		name.TextScaled = true
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextColor3 = Ember.CoreColor
		name.Text = Ember.DisplayName
		name.Parent = c
		c.Parent = gui
		card = c
		cardShade, cardSeconds = makeCooldownOverlay(key)
	end

	local touchButton: TextButton? = nil
	local touchShade: Frame? = nil
	local touchSeconds: TextLabel? = nil
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed < 0.1 then
			return
		end
		elapsed = 0
		local def = skillDef()
		if card then
			card.Visible = def ~= nil
			local name = card:FindFirstChild("SkillName")
			if def and name and name:IsA("TextLabel") then
				name.Text = def.DisplayName
			end
		end
		if not touchButton or not touchButton.Parent then
			local found = playerGui:FindFirstChild("TouchCombat")
			local button = if found then found:FindFirstChild("Skill", true) else nil
			if button and button:IsA("TextButton") then
				touchButton = button
				touchShade, touchSeconds = makeCooldownOverlay(button)
			end
		end
		if not def then
			return
		end
		local left = remaining(def)
		local fraction = math.clamp(left / def.Action.Cooldown, 0, 1)
		local text = if left > 0 then tostring(math.ceil(left)) else ""
		for _, pair in { { cardShade, cardSeconds }, { touchShade, touchSeconds } } do
			local shade, label = pair[1] :: Frame?, pair[2] :: TextLabel?
			if shade then
				shade.Size = UDim2.fromScale(1, fraction)
			end
			if label then
				label.Text = text
			end
		end
	end)
end

function WeaponSkillFX.start()
	for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
		watchCombatant(instance)
	end
	CollectionService:GetInstanceAddedSignal(CombatConfig.Tag):Connect(watchCombatant)

	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "AttackStarted" and payload.actionId == Ember.ActionId then
			local attacker = payload.attacker
			if typeof(attacker) == "Instance" and attacker:IsA("Model") then
				local action = Actions.get(Ember.ActionId)
				local aim = if typeof(payload.aim) == "Vector3" then payload.aim else nil
				-- the crescent starts a hair before the hit moment, so it reads as the cause
				task.delay(math.max(0, (if action then action.Windup else 0.2) - Fx.SweepSeconds * 0.5), function()
					if attacker.Parent then
						slash(attacker, aim)
					end
				end)
			end
		elseif kind == "SkillFx" and payload.kind == "Ignite" and typeof(payload.at) == "Vector3" then
			ignite(payload.at, if type(payload.radius) == "number" then payload.radius else Ember.IgniteRadius)
		end
	end)

	task.spawn(startHud)
end

return WeaponSkillFX
