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
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart") -- same anchor as HealthBars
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
	-- Asta pass 3: no big ground discs (lane rule: impact short and small), so the ring stops at
	-- Fx.GroundRingMaxStuds across and starts faint.
	local d = math.min(radius * 2, Fx.GroundRingMaxStuds)
	local ring = neon(Vector3.new(0.3, 2, 2), flat, Ember.EdgeColor, 0.6, Enum.PartType.Cylinder)
	tween(ring, Fx.IgniteRingSeconds, { Size = Vector3.new(0.3, d, d), Transparency = 1 })
	Debris:AddItem(ring, Fx.IgniteRingSeconds + 0.05)
	local ball = neon(Vector3.one * 1.5, CFrame.new(at), Ember.EmberColor, 0.45, Enum.PartType.Ball)
	tween(ball, 0.2, { Size = Vector3.one * radius * 0.45, Transparency = 1 })
	Debris:AddItem(ball, 0.25)
	burst(at, "Flame", 14, NumberRange.new(8, 16), 180)
	burst(at, "Ember", 30, NumberRange.new(14, 26), 180)
	lightPulse(at, 3, radius * 2, 0.45)
	playSound("Slam", at, 1.15, 1)
end

-- ---------- ICE (a line of jagged spikes bursting up along the lance; crisp, cold, no glow flood)
local Frost = WeaponSkillConfig.Skills.FrostLance
local Bolt = WeaponSkillConfig.Skills.ChainBolt
local SPARKLE = SPARK_TEXTURE

local function coldBurst(at: Vector3, count: number, speed: NumberRange, color: Color3, life: number)
	local holder = Instance.new("Attachment")
	holder.WorldPosition = at
	holder.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = SPARKLE
	e.LightEmission = 0.6
	e.LightInfluence = 0
	e.SpreadAngle = Vector2.new(180, 180)
	e.Speed = speed
	e.Lifetime = NumberRange.new(life * 0.6, life)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) })
	e.Color = ColorSequence.new(color)
	e.Drag = 3
	e.Parent = holder
	e:Emit(count)
	Debris:AddItem(holder, life + 0.3)
end

local function icePart(size: Vector3, cframe: CFrame, transparency: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Ice
	p.Color = Frost.EdgeColor
	p.Transparency = transparency
	p.Size = size
	p.CFrame = cframe
	p.Parent = folder()
	return p
end

local function lance(attacker: Model, aim: Vector3?)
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
	local dir = look.Unit
	local groundY = root.Position.Y - 2.8
	local range = Frost.Action.Range
	local count = 9
	playSound("Swing", root.Position, 1.35, 0.8)
	for i = 1, count do
		local t = i / count
		task.delay(0.025 * i, function()
			local side = dir:Cross(Vector3.yAxis) * (math.random() - 0.5) * 1.6
			local base = root.Position + dir * (range * t) + side
			local height = 2 + 2.2 * math.sin(math.pi * math.min(1, t * 1.3))
			local lean = CFrame.Angles(math.rad(math.random(-18, 18)), 0, math.rad(math.random(-18, 18)))
			local cf = CFrame.new(base.X, groundY, base.Z) * lean
			local spike = icePart(Vector3.new(0.9, 0.2, 0.9), cf, 0.15)
			tween(spike, 0.08, { Size = Vector3.new(0.9, height, 0.9), CFrame = cf * CFrame.new(0, height / 2, 0) })
			task.delay(0.45, function()
				tween(spike, 0.3, { Transparency = 1, Size = Vector3.new(0.3, height * 0.6, 0.3) })
			end)
			Debris:AddItem(spike, 0.85)
			if i % 3 == 0 then
				coldBurst(base, 6, NumberRange.new(3, 7), Frost.CoreColor, 0.6)
			end
		end)
	end
end

-- The ice block around a frozen monster (from the server's FrozenAttribute).
local iceBlocks: { [Model]: Part } = {}

local function setFrozen(model: Model)
	local untilTime = model:GetAttribute(WeaponSkillConfig.FrozenAttribute)
	local block = iceBlocks[model]
	if type(untilTime) ~= "number" then
		if block then
			iceBlocks[model] = nil
			tween(block, 0.25, { Transparency = 1 })
			Debris:AddItem(block, 0.3)
		end
		return
	end
	if block then
		return
	end
	local ok, box, size = pcall(function()
		return model:GetBoundingBox()
	end)
	local root = rootOf(model)
	if not ok or not root then
		return
	end
	-- Asta pass 3: the whole-model box can include flat ground decor (a pale slab under the monster),
	-- so the block is as wide as the BODY (root part) and as tall as the model, never wider than
	-- Fx.IceBlockMaxStuds.
	local body = root.Size
	local width = math.min(math.max(body.X, body.Z) + 0.8, Fx.IceBlockMaxStuds)
	local height = math.min((size :: Vector3).Y + 0.6, Fx.IceBlockMaxStuds * 1.5)
	local bottom = (box :: CFrame).Position.Y - (size :: Vector3).Y / 2
	local cf = CFrame.new(root.Position.X, bottom + height / 2, root.Position.Z) * root.CFrame.Rotation
	local b = icePart(Vector3.new(width, height, width), cf, 0.5)
	b.Reflectance = 0.15
	iceBlocks[model] = b
	coldBurst(cf.Position, 14, NumberRange.new(2, 5), Frost.CoreColor, 0.7)
	playSound("HitConfirm", cf.Position, 0.7, 0.8)
	-- safety: never outlive the freeze by much
	local seconds = math.max(0.2, untilTime - workspace:GetServerTimeNow()) + 0.5
	task.delay(seconds, function()
		if iceBlocks[model] == b then
			iceBlocks[model] = nil
			b:Destroy()
		end
	end)
end

-- Shatter: the ice block bursts into angular shards that fly out and tumble down. No light flood:
-- the read is SHAPE (many sharp shards) + a crack sound, unlike fire's round glowing blast.
local function shatterFx(at: Vector3, radius: number)
	for _ = 1, 14 do
		local dir = Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5)
		dir = if dir.Magnitude > 0.01 then dir.Unit else Vector3.yAxis
		local size = Vector3.new(0.3 + math.random() * 0.6, 0.6 + math.random() * 1.4, 0.3 + math.random() * 0.4)
		local start = CFrame.new(at) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		local shard = icePart(size, start, 0.1)
		local finish = CFrame.new(at + dir * radius * (0.5 + math.random() * 0.5) - Vector3.new(0, 1.5, 0))
			* CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		tween(shard, 0.45, { CFrame = finish })
		task.delay(0.35, function()
			tween(shard, 0.25, { Transparency = 1 })
		end)
		Debris:AddItem(shard, 0.65)
	end
	-- Asta pass 3: the old 18-stud ice ring on the ground flooded the phone screen; the shards and
	-- the crack sound carry the read on their own.
	coldBurst(at, 24, NumberRange.new(10, 20), Frost.CoreColor, 0.5)
	playSound("Slam", at, 1.7, 0.9)
end

-- ---------- STORM (jagged bolts that flicker for a few frames; thin and fast, never a flash)
local function boltSegment(a: Vector3, b: Vector3, color: Color3, width: number)
	local length = (b - a).Magnitude
	if length < 0.05 then
		return nil
	end
	return neon(Vector3.new(width, width, length), CFrame.lookAt((a + b) / 2, b), color, 0)
end

local function jagged(a: Vector3, b: Vector3, seconds: number)
	local parts: { Part } = {}
	local steps = math.clamp(math.floor((b - a).Magnitude / 2.5), 3, 10)
	local last = a
	for i = 1, steps do
		local t = i / steps
		local point = a:Lerp(b, t)
		if i < steps then
			point += Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2.2
		end
		local core = boltSegment(last, point, Bolt.CoreColor, 0.18)
		local glow = boltSegment(last, point, Bolt.EdgeColor, 0.45)
		if glow then
			glow.Transparency = 0.5
			table.insert(parts, glow)
		end
		if core then
			table.insert(parts, core)
		end
		last = point
	end
	-- flicker: off / on twice, then gone
	task.spawn(function()
		for _, visible in { false, true, false, true } do
			task.wait(seconds / 5)
			for _, p in parts do
				p.LocalTransparencyModifier = if visible then 0 else 1
			end
		end
		task.wait(seconds / 5)
		for _, p in parts do
			p:Destroy()
		end
	end)
end

-- The weapon crackles during the bolt's windup (the bolt itself comes with the server's Chain event).
local function weaponSpark(attacker: Model)
	for _, child in attacker:GetDescendants() do
		if child:IsA("BasePart") and child:FindFirstAncestor("KitWeapon") then
			local e = Instance.new("ParticleEmitter")
			e.Texture = SPARKLE
			e.LightEmission = 1
			e.Rate = 50
			e.Lifetime = NumberRange.new(0.08, 0.15)
			e.Speed = NumberRange.new(4, 8)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Size = NumberSequence.new(0.3, 0)
			e.Color = ColorSequence.new(Bolt.CoreColor, Bolt.EdgeColor)
			e.Parent = child
			Debris:AddItem(e, Bolt.Action.Windup + 0.15)
		end
	end
end

local function chainFx(points: { Vector3 })
	for i = 1, #points - 1 do
		task.delay(0.04 * (i - 1), function()
			jagged(points[i], points[i + 1], 0.22)
			coldBurst(points[i + 1], 8, NumberRange.new(8, 16), Bolt.EdgeColor, 0.3)
		end)
	end
	playSound("Zap", points[1], 1.1, 0.9)
end

local function overloadFx(at: Vector3, radius: number)
	for _ = 1, 6 do
		local angle = math.random() * math.pi * 2
		local tip = at + Vector3.new(math.cos(angle) * radius, (math.random() - 0.3) * 3, math.sin(angle) * radius)
		jagged(at, tip, 0.3)
	end
	coldBurst(at, 20, NumberRange.new(12, 22), Bolt.CoreColor, 0.35)
	playSound("Thunder", at, 1.2, 0.9)
end

-- ---------- stack pips: one row per element; the SHAPE differs (fire = flame drop, ice = diamond,
-- storm = slanted bolt bar) so they read apart even in greyscale. Full row = bigger + bright edge.
type PipStyle = {
	attribute: string,
	max: number,
	edge: Color3,
	core: Color3,
	rotation: number,
	w: number,
	h: number,
	round: number,
}
local PIP_STYLES: { PipStyle } = {
	{
		attribute = WeaponSkillConfig.StacksAttribute,
		max = Ember.MaxStacks,
		edge = Ember.EdgeColor,
		core = Ember.CoreColor,
		rotation = 0,
		w = 1,
		h = 1.3,
		round = 0.5,
	},
	{
		attribute = WeaponSkillConfig.ChillAttribute,
		max = Frost.MaxStacks,
		edge = Frost.EdgeColor,
		core = Frost.CoreColor,
		rotation = 45,
		w = 0.9,
		h = 0.9,
		round = 0.1,
	},
	{
		attribute = WeaponSkillConfig.StaticAttribute,
		max = Bolt.MaxStacks,
		edge = Bolt.EdgeColor,
		core = Bolt.CoreColor,
		rotation = 20,
		w = 0.45,
		h = 1.4,
		round = 0.2,
	},
}

-- Each monster's pips hang on a client Attachment in Terrain that follows its anchor part every
-- frame: the same path as the "miss" text, which shows in every Studio capture (Asta pass 4: guis
-- adorned straight to a server monster part, pips AND health bars, never showed there).
local pips: { [Model]: Attachment } = {}
local pipAnchors: { [Model]: BasePart } = {}

local waitingForAnchor: { [Model]: boolean } = {}
local loggedPips: { [Model]: boolean } = {}

local function setPips(model: Model)
	local rows: { { style: PipStyle, count: number } } = {}
	for _, style in PIP_STYLES do
		local value = model:GetAttribute(style.attribute)
		if type(value) == "number" and value > 0 then
			table.insert(rows, { style = style, count = value })
		end
	end
	local old = pips[model]
	if old then
		old:Destroy()
		pips[model] = nil
		pipAnchors[model] = nil
	end
	if #rows == 0 then
		return
	end
	-- The anchor part (same as the health bars); the gui sits just above the model's own bar height.
	local root = rootOf(model)
	if not root then
		if not waitingForAnchor[model] then
			waitingForAnchor[model] = true
			local connection: RBXScriptConnection
			connection = model.ChildAdded:Connect(function(child)
				if child:IsA("BasePart") then
					connection:Disconnect()
					waitingForAnchor[model] = nil
					setPips(model)
				end
			end)
		end
		return
	end
	local size = Fx.PipSize
	local ownBar = model:GetAttribute("BarOffsetY")
	local barY = if type(ownBar) == "number" then ownBar else CombatConfig.Client.BarOffsetY
	local g = Instance.new("BillboardGui")
	g.Name = "SkillPips"
	local holder = Instance.new("Attachment")
	holder.Name = "SkillPipsAnchor"
	holder.WorldPosition = root.Position
	holder.Parent = workspace.Terrain
	g.Adornee = holder
	g.AlwaysOnTop = CombatConfig.Client.OverheadAlwaysOnTop
	g.MaxDistance = CombatConfig.Client.BarMaxDistance
	g.LightInfluence = 0
	g.StudsOffset = Vector3.new(0, barY + Fx.PipAboveBarStuds, 0)
	g.Size = UDim2.fromOffset(size * 3 * 1.3 + 16, #rows * size * 1.9)
	local column = Instance.new("UIListLayout")
	column.FillDirection = Enum.FillDirection.Vertical
	column.HorizontalAlignment = Enum.HorizontalAlignment.Center
	column.VerticalAlignment = Enum.VerticalAlignment.Bottom
	column.Padding = UDim.new(0, 2)
	column.Parent = g
	for index, row in rows do
		local style, count = row.style, row.count
		local full = count >= style.max
		local scale = if full then 1.25 else 1
		local line = Instance.new("Frame")
		line.LayoutOrder = index
		line.BackgroundTransparency = 1
		line.Size = UDim2.new(1, 0, 0, size * 1.7)
		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.VerticalAlignment = Enum.VerticalAlignment.Center
		layout.Padding = UDim.new(0, 5)
		layout.Parent = line
		for i = 1, style.max do
			local lit = i <= count
			local pip = Instance.new("Frame")
			pip.LayoutOrder = i
			pip.Size = UDim2.fromOffset(size * style.w * scale, size * style.h * scale)
			pip.Rotation = style.rotation
			pip.BorderSizePixel = 0
			pip.BackgroundColor3 = if not lit then Color3.fromRGB(40, 40, 46) elseif full then style.core else style.edge
			pip.BackgroundTransparency = if lit then 0 else 0.4
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(style.round, 0)
			corner.Parent = pip
			local stroke = Instance.new("UIStroke")
			stroke.Color = if full then style.edge else Color3.fromRGB(15, 15, 20)
			stroke.Thickness = if full then 2.5 else 1.5
			stroke.Parent = pip
			pip.Parent = line
		end
		line.Parent = g
	end
	g.Parent = holder
	pips[model] = holder
	pipAnchors[model] = root
	if RunService:IsStudio() and not loggedPips[model] then
		loggedPips[model] = true -- one console line per monster, so a playtest can confirm creation
		print(`[SkillPips] shown over {model.Name}: {#rows} row(s)`)
	end
end

local function watchCombatant(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local model = instance
	for _, style in PIP_STYLES do
		model:GetAttributeChangedSignal(style.attribute):Connect(function()
			setPips(model)
		end)
	end
	model:GetAttributeChangedSignal(WeaponSkillConfig.FrozenAttribute):Connect(function()
		setFrozen(model)
	end)
	model.AncestryChanged:Connect(function()
		local holder = pips[model]
		if holder and not model:IsDescendantOf(workspace) then
			pips[model] = nil
			pipAnchors[model] = nil
			holder:Destroy()
		end
	end)
	model.Destroying:Connect(function()
		local holder = pips[model]
		if holder then
			holder:Destroy() -- it lives in Terrain, so it does not die with the model
		end
		pips[model] = nil
		pipAnchors[model] = nil
		waitingForAnchor[model] = nil
		loggedPips[model] = nil
		local block = iceBlocks[model]
		if block then
			iceBlocks[model] = nil
			block:Destroy()
		end
	end)
	setPips(model)
	setFrozen(model)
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
		key.Name = "SkillKey"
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
				name.TextColor3 = def.CoreColor
				local stroke = card:FindFirstChildOfClass("UIStroke")
				if stroke then
					stroke.Color = def.EdgeColor
				end
				local key = card:FindFirstChild("SkillKey")
				if key and key:IsA("TextLabel") then
					key.BackgroundColor3 = def.EdgeColor
				end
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
		if touchButton and touchButton.Text ~= def.Icon then
			touchButton.Text = def.Icon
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
	RunService.Heartbeat:Connect(function()
		for model, holder in pips do
			local root = pipAnchors[model]
			if root and root.Parent then
				holder.WorldPosition = root.Position
			end
		end
	end)
	for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
		watchCombatant(instance)
	end
	CollectionService:GetInstanceAddedSignal(CombatConfig.Tag):Connect(watchCombatant)

	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "AttackStarted" and payload.actionId == Frost.ActionId then
			local attacker = payload.attacker
			if typeof(attacker) == "Instance" and attacker:IsA("Model") then
				local aim = if typeof(payload.aim) == "Vector3" then payload.aim else nil
				task.delay(math.max(0, Frost.Action.Windup - 0.1), function()
					if attacker.Parent then
						lance(attacker, aim)
					end
				end)
			end
		elseif kind == "AttackStarted" and payload.actionId == Bolt.ActionId then
			local attacker = payload.attacker
			if typeof(attacker) == "Instance" and attacker:IsA("Model") then
				weaponSpark(attacker)
			end
		elseif kind == "SkillFx" and payload.kind == "Shatter" and typeof(payload.at) == "Vector3" then
			shatterFx(payload.at, if type(payload.radius) == "number" then payload.radius else Frost.ShardRadius)
		elseif kind == "SkillFx" and payload.kind == "Overload" and typeof(payload.at) == "Vector3" then
			overloadFx(payload.at, if type(payload.radius) == "number" then payload.radius else Bolt.OverloadRadius)
		elseif kind == "SkillFx" and payload.kind == "Chain" and type(payload.points) == "table" then
			local points: { Vector3 } = {}
			for _, p in payload.points do
				if typeof(p) == "Vector3" then
					table.insert(points, p)
				end
			end
			if #points >= 2 then
				chainFx(points)
			end
		elseif kind == "AttackStarted" and payload.actionId == Ember.ActionId then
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
