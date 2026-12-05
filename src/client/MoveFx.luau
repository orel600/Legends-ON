--!strict
-- Small "alive" effects on heroes (Nir 3.12). Client only, purely cosmetic; reads only what already
-- replicates (characters, their Health / MaxHealth attributes). Numbers in MoveFxConfig.
--   * Dust at the feet while a hero runs; the ground (zone kind, then part / terrain material) picks
--     the look. One ParticleEmitter per tracked hero, its Rate set 10 times a second.
--   * Green sparkles while a hero heals; "+N" for a big heal.
--   * A light column + ring when a hero (re)spawns near you.
-- Phones: fewer heroes tracked, less dust. Heroes far from the camera are dropped.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Cfg = require(ReplicatedStorage.Shared.Config.MoveFxConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local UiKit = require(script.Parent.UiKit)

local Dust = Cfg.Dust
local Heal = Cfg.Heal
local Arrive = Cfg.Arrive

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

type Tracked = {
	character: Model,
	root: BasePart,
	humanoid: Humanoid,
	attachment: Attachment,
	dust: ParticleEmitter,
	heal: { ParticleEmitter },
	healPoints: { Attachment },
	look: string?,
	ground: string?, -- the last ground key under the feet: a zone Kind ("Frost") or a material name (Footsteps)
	lastHealth: number?,
	hurtAt: number?,
	healUntil: number,
	bigSum: number,
	bigStart: number,
}

local MoveFx = {}

local tracked: { [Model]: Tracked } = {}
local startedAt = os.clock()
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

local function numberAttr(model: Model, name: string): number?
	local value = model:GetAttribute(name)
	return if type(value) == "number" then value else nil
end

local function makeDust(attachment: Attachment): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "MoveDust"
	e.Texture = SMOKE
	e.Rate = 0
	e.Lifetime = Dust.Lifetime
	e.Speed = Dust.Speed
	e.SpreadAngle = Vector2.new(Dust.Spread, Dust.Spread)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, Dust.Rise, 0)
	e.Drag = 3
	e.RotSpeed = NumberRange.new(-60, 60)
	e.Rotation = NumberRange.new(0, 360)
	e.LightInfluence = 0.3
	e.LockedToPart = false
	e.Parent = attachment
	return e
end

local function makeHeal(attachment: Attachment): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "MoveHeal"
	e.Texture = SPARKLE
	e.Enabled = false
	e.Rate = Heal.Rate
	e.Color = ColorSequence.new(Heal.Color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Lifetime = NumberRange.new(0.7, 1.0)
	e.Speed = NumberRange.new(3.5, 5.5)
	e.SpreadAngle = Vector2.new(15, 15)
	e.EmissionDirection = Enum.NormalId.Top
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new(0, 1)
	e.LockedToPart = true
	e.Parent = attachment
	return e
end

local function applyLook(t: Tracked, lookName: string)
	if t.look == lookName then
		return
	end
	t.look = lookName
	local look = Dust.Looks[lookName]
	if not look then
		return
	end
	t.dust.Color = ColorSequence.new(look.Color)
	t.dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, look.Size),
		NumberSequenceKeypoint.new(1, look.Size * 2.2),
	})
	t.dust.Transparency = NumberSequence.new(look.Transparency, 1)
end

-- Which dust look is under this hero, or nil for none.
local function groundLook(t: Tracked): string?
	local at = t.root.Position
	local zone = WorldZones.zoneAt(at)
	local kind = zone and (zone :: any).Kind
	if type(kind) == "string" and Dust.Kinds[kind] then
		t.ground = kind
		return Dust.Kinds[kind]
	end
	rayParams.FilterDescendantsInstances = { t.character }
	local hit = workspace:Raycast(at, Vector3.new(0, -(t.humanoid.HipHeight + t.root.Size.Y / 2 + 1.5), 0), rayParams)
	if not hit then
		t.ground = nil
		return nil
	end
	t.ground = hit.Material.Name
	return Dust.Materials[hit.Material.Name]
end

local function bigHealNumber(t: Tracked, amount: number)
	local gui = Instance.new("BillboardGui")
	gui.Name = "HealNumber"
	gui.Adornee = t.root
	gui.AlwaysOnTop = false -- AlwaysOnTop billboards did not show on Nir's phone (Gauche 3)
	gui.LightInfluence = 0
	gui.Size = UDim2.fromOffset(90, 34)
	gui.StudsOffsetWorldSpace = Vector3.new(1.5, 3, 0)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Heal.NumberColor
	label.TextStrokeTransparency = 0.3
	label.Text = `+{math.floor(amount + 0.5)}`
	label.Parent = gui
	gui.Parent = t.character
	TweenService:Create(gui, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffsetWorldSpace = Vector3.new(1.5, 5, 0),
	}):Play()
	TweenService:Create(label, TweenInfo.new(0.5, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 0.4), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	Debris:AddItem(gui, 1)
end

local function updateHeal(t: Tracked, now: number)
	local health = numberAttr(t.character, CombatConfig.HealthAttribute)
	if not health then
		return
	end
	local last = t.lastHealth
	t.lastHealth = health
	if last and health < last then
		t.hurtAt = now
	end
	-- no sparkles for a parry refund, or in combat (Orel 12.03: no pre-toolkit effects in combat)
	local fighting = now - (t.hurtAt or -math.huge) < Heal.CombatQuietSeconds
		or (t.character:GetAttribute(CombatConfig.ActionStateAttribute) or "Idle") ~= "Idle"
	local quiet = t.character:GetAttribute(CombatConfig.QuietHealAttribute) == health or fighting
	if last and health - last >= Heal.MinStep and not quiet then
		t.healUntil = now + Heal.SparkleSeconds
		if now - t.bigStart > Heal.BigWindow then
			t.bigStart, t.bigSum = now, 0
		end
		t.bigSum += health - last
		local maxHealth = numberAttr(t.character, CombatConfig.MaxHealthAttribute) or 100
		if t.bigSum >= maxHealth * Heal.BigRatio then
			bigHealNumber(t, t.bigSum)
			t.bigSum, t.bigStart = 0, now
		end
	end
	local on = now < t.healUntil and health > 0
	for _, e in t.heal do
		e.Enabled = on
	end
end

local function updateDust(t: Tracked, scale: number)
	local v = t.root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local grounded = math.abs(v.Y) < 8 and t.humanoid.Health > 0
	if speed < Dust.MinSpeed or not grounded then
		t.dust.Rate = 0
		return
	end
	local lookName = groundLook(t)
	local look = lookName and Dust.Looks[lookName]
	if not look or not lookName then
		t.dust.Rate = 0
		return
	end
	applyLook(t, lookName)
	t.dust.Rate = look.Rate * math.clamp(speed / Dust.FullSpeed, 0.3, 1.2) * scale
end

local function untrack(character: Model)
	local t = tracked[character]
	if t then
		tracked[character] = nil
		t.attachment:Destroy()
		for _, point in t.healPoints do
			point:Destroy()
		end
	end
end

local function track(character: Model): Tracked?
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid then
		return nil
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "MoveFx"
	attachment.Position = Vector3.new(0, -(humanoid.HipHeight + root.Size.Y / 2) + 0.3, 0)
	attachment.Parent = root
	-- Heal sparkles rise from a ring around the hero (a single point hid inside the body).
	local heal: { ParticleEmitter } = {}
	local healPoints: { Attachment } = {}
	for i = 1, Heal.RingPoints do
		local angle = (i / Heal.RingPoints) * math.pi * 2
		local point = Instance.new("Attachment")
		point.Name = "MoveFxHeal"
		point.Position = attachment.Position
			+ Vector3.new(math.cos(angle) * Heal.RingRadius, 0.2, math.sin(angle) * Heal.RingRadius)
		point.Parent = root
		table.insert(healPoints, point)
		table.insert(heal, makeHeal(point))
	end
	local t: Tracked = {
		character = character,
		root = root,
		humanoid = humanoid,
		attachment = attachment,
		dust = makeDust(attachment),
		heal = heal,
		healPoints = healPoints,
		look = nil,
		lastHealth = nil,
		healUntil = 0,
		bigSum = 0,
		bigStart = 0,
	}
	tracked[character] = t
	return t
end

-- ===== Arrive (spawn / respawn) =====

local function arrive(character: Model)
	if os.clock() - startedAt < Arrive.SkipFirstSeconds then
		return
	end
	local root = character:WaitForChild("HumanoidRootPart", 5)
	local camera = workspace.CurrentCamera
	if not root or not root:IsA("BasePart") or not camera then
		return
	end
	task.wait(0.1) -- let the server place the hero first
	if (camera.CFrame.Position - root.Position).Magnitude > Cfg.Range * 2 then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local feet = root.Position - Vector3.new(0, (if humanoid then humanoid.HipHeight else 2) + root.Size.Y / 2, 0)
	local info = TweenInfo.new(Arrive.Seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	local column = Instance.new("Part")
	column.Name = "ArriveColumn"
	column.Shape = Enum.PartType.Cylinder
	column.Anchored, column.CanCollide, column.CanQuery, column.CanTouch = true, false, false, false
	column.CastShadow = false
	column.Material = Enum.Material.Neon
	column.Color = Arrive.Color
	column.Transparency = 0.35
	column.Size = Vector3.new(Arrive.ColumnHeight, Arrive.ColumnWidth, Arrive.ColumnWidth)
	column.CFrame = CFrame.new(feet + Vector3.new(0, Arrive.ColumnHeight / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	column.Parent = workspace
	TweenService:Create(column, info, {
		Transparency = 1,
		Size = Vector3.new(Arrive.ColumnHeight, 0.3, 0.3),
	}):Play()

	local ring = Instance.new("Part")
	ring.Name = "ArriveRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch = true, false, false, false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = Arrive.Color
	ring.Transparency = 0.2
	ring.Size = Vector3.new(0.15, 1.5, 1.5)
	ring.CFrame = CFrame.new(feet + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = workspace
	TweenService:Create(ring, info, {
		Transparency = 1,
		Size = Vector3.new(0.15, Arrive.RingSize, Arrive.RingSize),
	}):Play()

	local a = Instance.new("Attachment")
	a.WorldPosition = feet + Vector3.new(0, 1, 0)
	a.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARKLE
	e.Enabled = false
	e.Color = ColorSequence.new(Arrive.Color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Lifetime = NumberRange.new(0.6, 1)
	e.Speed = NumberRange.new(6, 11)
	e.SpreadAngle = Vector2.new(40, 40)
	e.EmissionDirection = Enum.NormalId.Top
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	e.Parent = a
	e:Emit(if UiKit.isTouch() then math.ceil(Arrive.Sparkles / 2) else Arrive.Sparkles)

	local light = Instance.new("PointLight")
	light.Color = Arrive.Color
	light.Range = Arrive.LightRange
	light.Brightness = 2
	light.Shadows = false
	light.Parent = a
	TweenService:Create(light, info, { Brightness = 0 }):Play()

	Debris:AddItem(column, Arrive.Seconds + 0.1)
	Debris:AddItem(ring, Arrive.Seconds + 0.1)
	Debris:AddItem(a, 1.2)
end

-- ===== Loop =====

local function tick()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local phone = UiKit.isTouch()
	local maxHeroes = if phone then Cfg.MaxHeroesPhone else Cfg.MaxHeroes
	local scale = if phone then Dust.PhoneRateScale else 1
	local eye = camera.CFrame.Position
	local now = os.clock()

	-- The nearest heroes in range (yours first), up to maxHeroes.
	local wanted: { { character: Model, distance: number } } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and root and root:IsA("BasePart") then
			local distance = (root.Position - eye).Magnitude
			if player == Players.LocalPlayer then
				distance = -1
			end
			if distance <= Cfg.Range then
				table.insert(wanted, { character = character, distance = distance })
			end
		end
	end
	table.sort(wanted, function(a, b)
		return a.distance < b.distance
	end)
	local keep: { [Model]: boolean } = {}
	for i = 1, math.min(#wanted, maxHeroes) do
		keep[wanted[i].character] = true
	end
	for character in tracked do
		if not keep[character] or not character.Parent then
			untrack(character)
		end
	end
	for character in keep do
		local t = tracked[character] or track(character)
		if t and t.root.Parent then
			updateDust(t, scale)
			updateHeal(t, now)
		end
	end
end

-- The ground under a tracked hero, as last probed while it ran (Footsteps): a zone Kind ("Frost",
-- "Ember") or a material name ("Grass", "WoodPlanks"...). nil = not tracked / not probed / air.
function MoveFx.groundOf(character: Model): string?
	local t = tracked[character]
	return if t then t.ground else nil
end

function MoveFx.start()
	local function watchPlayer(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			task.spawn(arrive, character)
		end)
	end
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)

	task.spawn(function()
		while true do
			task.wait(Cfg.TickSeconds)
			local ok, err = pcall(tick)
			if not ok then
				warn(`[MoveFx] {err}`)
				task.wait(2)
			end
		end
	end)
end

return MoveFx
