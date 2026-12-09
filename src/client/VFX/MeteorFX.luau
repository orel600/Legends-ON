--!strict
-- The Mage's Lv 30 Meteor (ClassMageMeteor): warning circle, sky glow, the burning rock's fall, the landing
-- (library effect MeteorImpact) and the burning crater. Numbers: MeteorFXConfig. Called by ClassSkillFX on the
-- server's "ClassArea" event, which every client gets; nothing is sent. Client only, cosmetic.

local AssetService = game:GetService("AssetService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Cfg = require(ReplicatedStorage.Shared.Config.MeteorFXConfig)
local Budget = require(script.Parent.Library.Budget)
local Layers = require(script.Parent.Library.Layers)
local VfxLibrary = require(script.Parent.Library.VfxLibrary)

local MeteorFX = {}

local folder: Folder? = nil
local function fxFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "MeteorFX"
	f.Parent = workspace
	folder = f
	return f
end

local function texture(name: string): string
	local id = Layers.texture(name)
	return id
end

local function newPart(size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Material = material
	return p
end

-- A flat plate on the ground with a texture on top (the warning circle and its fill).
local function plate(
	at: Vector3,
	diameter: number,
	textureName: string,
	color: Color3,
	transparency: number
): (Part?, Decal?)
	local id = texture(textureName)
	if id == "" then
		return nil, nil
	end
	local p = newPart(Vector3.new(diameter, 0.05, diameter), color, Enum.Material.SmoothPlastic)
	p.Transparency = 1
	p.CFrame = CFrame.new(at + Vector3.yAxis * 0.08)
	local d = Instance.new("Decal")
	d.Face = Enum.NormalId.Top
	d.Texture = id
	d.Color3 = color
	d.Transparency = transparency
	d.Parent = p
	p.Parent = fxFolder()
	return p, d
end

local function emitter(parent: Instance, textureName: string, props: { [string]: any }): ParticleEmitter?
	local id, grid = Layers.texture(textureName)
	if id == "" then
		return nil
	end
	local e = Instance.new("ParticleEmitter")
	e.Texture = id
	if grid then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	e.LightInfluence = 0
	e.Rotation = NumberRange.new(0, 360)
	for key, value in props do
		(e :: any)[key] = value
	end
	e.Parent = parent
	return e
end

local function seq(a: number, b: number): NumberSequence
	return NumberSequence.new(a, b)
end

local function fadeSeq(start: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, start), NumberSequenceKeypoint.new(1, 1) })
end

-- The rock's start: high up, beyond the target and to the right as this player's camera sees it, so the fall
-- crosses the whole screen.
local function startPoint(base: Vector3): Vector3
	local camera = workspace.CurrentCamera
	local away = Vector3.new(0, 0, -1)
	if camera then
		local flat = base - camera.CFrame.Position
		flat = Vector3.new(flat.X, 0, flat.Z)
		if flat.Magnitude > 0.1 then
			away = flat.Unit
		end
	end
	local right = away:Cross(Vector3.yAxis)
	local F = Cfg.Fall
	return base + away * F.Away + right * F.Side + Vector3.yAxis * F.Height
end

local FIRE = ColorSequence.new(Cfg.FireColor[1], Cfg.FireColor[2])

-- The lava rock mesh, made once in the background; until it is ready (or with no id) the ball stone is used.
local rockTemplate: MeshPart? = nil
if Cfg.Rock.MeshId ~= "" then
	task.spawn(function()
		local ok, made = pcall(function(): any
			return (AssetService :: any):CreateMeshPartAsync((Content :: any).fromUri(Cfg.Rock.MeshId), {
				RenderFidelity = Enum.RenderFidelity.Automatic,
				CollisionFidelity = Enum.CollisionFidelity.Box,
			})
		end)
		if ok and typeof(made) == "Instance" and made:IsA("MeshPart") then
			made.Anchored = true
			made.CanCollide = false
			made.CanQuery = false
			made.CanTouch = false
			made.CastShadow = false
			made.Name = "Core"
			if Cfg.Rock.TextureId ~= "" then
				made.TextureID = Cfg.Rock.TextureId
			end
			made.Color = Cfg.Rock.MeshColor
			rockTemplate = made
		elseif RunService:IsStudio() then
			warn(`[MeteorFX] rock mesh not made ({made}); the ball stone is used`)
		end
	end)
end

local function buildRock(lite: boolean): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = "Meteor"
	local r = Cfg.Rock
	if rockTemplate then
		-- the lava rock: cracked mesh + a neon molten core glowing through the gaps
		local rock = rockTemplate:Clone()
		local m = rockTemplate.Size
		rock.Size = m * (r.Size / math.max(m.X, m.Y, m.Z))
		rock.Parent = model
		model.PrimaryPart = rock
		local inner = newPart(Vector3.one * r.Size * r.Core.Scale, r.Core.Color, Enum.Material.Neon, Enum.PartType.Ball)
		inner.Name = "Molten"
		inner:SetAttribute("Offset", Vector3.zero)
		inner.Parent = model
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 140, 60)
		light.Range = r.LightRange
		light.Brightness = r.LightBrightness
		light.Shadows = false
		light.Parent = rock
		return model, rock
	end
	local core = newPart(Vector3.one * r.Size, r.Color, r.Material, Enum.PartType.Ball)
	core.Name = "Core"
	core.Parent = model
	model.PrimaryPart = core
	-- two smaller chunks fused on: an uneven stone, never a perfect ball
	if not lite then
		for i, spec in { { 0.62, Vector3.new(0.9, 0.5, -0.4) }, { 0.5, Vector3.new(-0.8, -0.6, 0.6) } } do
			local chunk = newPart(Vector3.one * r.Size * spec[1], r.Color, r.Material, Enum.PartType.Ball)
			chunk.Name = "Chunk" .. i
			chunk:SetAttribute("Offset", spec[2] * r.Size * 0.42)
			chunk.Parent = model
		end
	end
	local glow = newPart(Vector3.one * r.Size * r.Glow.Scale, r.Glow.Color, Enum.Material.Neon, Enum.PartType.Ball)
	glow.Name = "Glow"
	glow.Transparency = r.Glow.Transparency
	glow:SetAttribute("Offset", Vector3.zero)
	glow.Parent = model
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 140, 60)
	light.Range = r.LightRange
	light.Brightness = r.LightBrightness
	light.Shadows = false
	light.Parent = core
	return model, core
end

local function placeRock(model: Model, core: BasePart, cf: CFrame)
	core.CFrame = cf
	for _, child in model:GetChildren() do
		local offset = child:GetAttribute("Offset")
		if child:IsA("BasePart") and child ~= core and typeof(offset) == "Vector3" then
			child.CFrame = cf * CFrame.new(offset)
		end
	end
end

-- The burning crater: flame spots inside the area and a small warm light, for BurnSeconds.
local function crater(base: Vector3, radius: number, lite: boolean)
	local holder = newPart(Vector3.one * 0.2, Color3.new(), Enum.Material.SmoothPlastic)
	holder.Transparency = 1
	holder.CFrame = CFrame.new(base + Vector3.yAxis * 0.2)
	holder.Parent = fxFolder()
	local spots = if lite then 3 else Cfg.CraterFlames
	local rng = Random.new()
	local emitters: { ParticleEmitter } = {}
	for i = 1, spots do
		local angle = (i / spots) * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local dist = radius * rng:NextNumber(0.25, 0.8)
		local att = Instance.new("Attachment")
		att.Position = Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
		att.Parent = holder
		local e = emitter(att, "FlameSheet", {
			Rate = Cfg.CraterFlameRate,
			Lifetime = NumberRange.new(0.6, 0.9),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.2),
				NumberSequenceKeypoint.new(0.4, 2.6),
				NumberSequenceKeypoint.new(1, 1.6),
			}),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.15),
				NumberSequenceKeypoint.new(0.7, 0.3),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Speed = NumberRange.new(1.5, 3),
			SpreadAngle = Vector2.new(8, 8),
			Rotation = NumberRange.new(-8, 8),
			LightEmission = 0.8,
			Color = FIRE,
		})
		if e then
			e:Emit(1)
			table.insert(emitters, e)
		end
	end
	-- embers drifting up out of the crater
	local embers = emitter(holder, "Spark", {
		Rate = if lite then 6 else 14,
		Lifetime = NumberRange.new(0.8, 1.4),
		Size = seq(0.35, 0.05),
		Transparency = fadeSeq(0),
		Speed = NumberRange.new(3, 7),
		SpreadAngle = Vector2.new(35, 35),
		Acceleration = Vector3.new(0, 4, 0),
		Drag = 1,
		LightEmission = 1,
		Color = ColorSequence.new(Color3.fromRGB(255, 230, 160), Color3.fromRGB(255, 100, 30)),
	})
	if embers then
		table.insert(emitters, embers)
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 120, 50)
	light.Brightness = Cfg.CraterLight.Brightness
	light.Range = Cfg.CraterLight.Range
	light.Shadows = false
	light.Parent = holder
	task.delay(Cfg.BurnSeconds, function()
		for _, e in emitters do
			e.Enabled = false
		end
		TweenService:Create(light, TweenInfo.new(0.6), { Brightness = 0 }):Play()
	end)
	Debris:AddItem(holder, Cfg.BurnSeconds + 1.6)
end

-- True for the Meteor's server area marker: MeteorFX draws its own warning circle, so CombatFeedback skips
-- its flat disc.
function MeteorFX.drawsArea(payload: { [string]: any }): boolean
	return payload.actionId == Cfg.ActionId
end

-- Plays the whole meteor at a ground point: `delay` = seconds until the server's hit (the rock lands then).
function MeteorFX.play(base: Vector3, radius: number, delay: number, rim: Color3)
	local tier = Budget.tier()
	local lite = tier <= 1
	local rate = if lite then Cfg.LowScale else 1
	local fall = math.max(delay - 0.02, Cfg.Fall.MinSeconds)
	local diameter = radius * 2

	-- 1. warning circle at the real hit radius; its fill grows to the edge as the rock arrives
	local ringPart, ringDecal = plate(base, diameter, "ToonRing", rim, 1)
	local fillPart, fillDecal = plate(base, 0.5, "SoftGlow", rim, 1)
	if ringDecal then
		TweenService:Create(ringDecal, TweenInfo.new(0.15), { Transparency = Cfg.Warning.Transparency }):Play()
	end

	-- 2. the rock, its trail and the sky glow where it appears
	local start = startPoint(base)
	local dir = (base - start).Unit
	local model, core = buildRock(lite)
	local tilt = CFrame.lookAt(start, base)
	placeRock(model, core, tilt)
	model.Parent = fxFolder()

	local glowHolder = newPart(Vector3.one * 0.2, Color3.new(), Enum.Material.SmoothPlastic)
	glowHolder.Transparency = 1
	glowHolder.CFrame = CFrame.new(start)
	glowHolder.Parent = fxFolder()
	local sky = emitter(glowHolder, "SoftGlow", {
		Enabled = false,
		Lifetime = NumberRange.new(Cfg.SkyGlow.Seconds),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, Cfg.SkyGlow.Size * 0.4),
			NumberSequenceKeypoint.new(0.3, Cfg.SkyGlow.Size),
			NumberSequenceKeypoint.new(1, Cfg.SkyGlow.Size * 0.8),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.4),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Speed = NumberRange.new(0),
		LightEmission = 1,
		Color = ColorSequence.new(Color3.fromRGB(255, 160, 80)),
	})
	if sky then
		sky:Emit(1)
	end
	Debris:AddItem(glowHolder, Cfg.SkyGlow.Seconds + 0.2)

	-- comet trail: painted fire_comet from the tail (Attachment0) to the rock (Attachment1, the head)
	local head = Instance.new("Attachment")
	head.Parent = core
	local tailHolder = newPart(Vector3.one * 0.2, Color3.new(), Enum.Material.SmoothPlastic)
	tailHolder.Transparency = 1
	tailHolder.Parent = model
	local tail = Instance.new("Attachment")
	tail.Parent = tailHolder
	local streakTail = Instance.new("Attachment")
	streakTail.Parent = tailHolder
	local T = Cfg.Trail
	local comet = Instance.new("Beam")
	comet.Texture = texture("FireComet")
	comet.TextureMode = Enum.TextureMode.Stretch
	comet.Attachment0 = tail
	comet.Attachment1 = head
	comet.Width0 = T.TailWidth
	comet.Width1 = T.HeadWidth
	comet.FaceCamera = true
	comet.LightEmission = 1
	comet.LightInfluence = 0
	comet.Brightness = T.CometBrightness
	comet.Transparency = NumberSequence.new(0)
	comet.Color = ColorSequence.new(Cfg.FireColor[2], Cfg.FireColor[1])
	comet.Segments = 2
	comet.Parent = core
	-- hot core streak: an untextured beam fading to the tail, so the path reads even without the painted comet
	local hot = Instance.new("Attachment")
	hot.Parent = tailHolder
	local core2 = Instance.new("Beam")
	core2.Attachment0 = hot
	core2.Attachment1 = head
	core2.Width0 = 0
	core2.Width1 = T.CoreWidth
	core2.FaceCamera = true
	core2.LightEmission = 1
	core2.LightInfluence = 0
	core2.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.7, 0.45),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	core2.Color = ColorSequence.new(Cfg.FireColor[2], Cfg.FireColor[1])
	core2.Segments = 1
	core2.Parent = core
	if not lite then
		local s = Instance.new("Beam")
		s.Texture = texture("FireStreak")
		s.TextureMode = Enum.TextureMode.Stretch
		s.TextureSpeed = T.StreakScroll
		s.Attachment0 = streakTail
		s.Attachment1 = head
		s.Width0 = 0.2
		s.Width1 = T.StreakWidth
		s.FaceCamera = true
		s.LightEmission = 1
		s.LightInfluence = 0
		s.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.6, 0.35),
			NumberSequenceKeypoint.new(1, 0.1),
		})
		s.Color = ColorSequence.new(Color3.fromRGB(255, 220, 170), rim)
		s.Segments = 2
		s.Parent = core
	end

	-- fire, embers and smoke torn off the rock (world space: they stay behind as it falls)
	local flames = emitter(core, "FlameSheet", {
		Rate = Cfg.Flames * rate,
		Lifetime = NumberRange.new(0.25, 0.4),
		Size = seq(Cfg.FlameSize[1], Cfg.FlameSize[2]),
		Transparency = fadeSeq(0.2),
		Speed = NumberRange.new(1, 3),
		SpreadAngle = Vector2.new(180, 180),
		LightEmission = 0.9,
		Color = FIRE,
	})
	local embers = emitter(core, "Spark", {
		Rate = Cfg.Embers * rate,
		Lifetime = NumberRange.new(0.4, 0.8),
		Size = seq(0.45, 0.05),
		Transparency = fadeSeq(0),
		Speed = NumberRange.new(4, 10),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 3,
		LightEmission = 1,
		Color = ColorSequence.new(Color3.fromRGB(255, 235, 170), rim),
	})
	local smoke = emitter(core, "ToonSmoke", {
		Rate = Cfg.Smoke * rate,
		Lifetime = NumberRange.new(0.6, 1.0),
		Size = seq(2.5, 6),
		Transparency = fadeSeq(0.35),
		Speed = NumberRange.new(0.5, 1.5),
		SpreadAngle = Vector2.new(180, 180),
		LightEmission = 0,
		LightInfluence = 1,
		Color = ColorSequence.new(Color3.fromRGB(40, 30, 26), Color3.fromRGB(80, 50, 34)),
	})

	-- the roar rides on the rock
	local roar = Instance.new("Sound")
	roar.SoundId = Cfg.FallSound
	roar.Volume = Cfg.FallVolume
	roar.RollOffMinDistance = 14
	roar.RollOffMaxDistance = Cfg.SoundRange
	roar.Parent = core
	roar:Play()

	-- 3. the fall: accelerates into the ground, tumbling; the warning fill grows and pulses
	local t0 = os.clock()
	local spin = Vector3.new(Cfg.Fall.Spin, Cfg.Fall.Spin * 0.6, Cfg.Fall.Spin * 0.3)
	local connection: RBXScriptConnection? = nil
	local landed = false
	local function land()
		if landed then
			return
		end
		landed = true
		if connection then
			connection:Disconnect()
		end
		for _, e in { flames, embers, smoke } do
			if e then
				e.Enabled = false
			end
		end
		-- the rock disappears into the explosion (its roar stops with it: the boom takes over)
		model:Destroy()
		if ringPart then
			ringPart:Destroy()
		end
		if fillPart then
			fillPart:Destroy()
		end
		VfxLibrary.Play("MeteorImpact", base, { Color = Cfg.Palette, Scale = radius / Cfg.AreaStuds })
		crater(base, radius, lite)
	end
	connection = RunService.RenderStepped:Connect(function()
		local k = math.clamp((os.clock() - t0) / fall, 0, 1)
		local e = k ^ Cfg.Fall.Ease
		local pos = start:Lerp(base, e)
		local age = os.clock() - t0
		local cf = CFrame.new(pos) * (tilt - tilt.Position) * CFrame.Angles(spin.X * age, spin.Y * age, spin.Z * age)
		if core.Parent then
			placeRock(model, core, cf)
			tail.WorldPosition = pos - dir * T.Length
			hot.WorldPosition = pos - dir * T.CoreLength
			streakTail.WorldPosition = pos - dir * T.StreakLength
		end
		if fillPart and fillDecal then
			local size = math.max(0.5, diameter * e)
			fillPart.Size = Vector3.new(size, 0.05, size)
			local pulse = 0.08 * math.sin(age * Cfg.Warning.Pulse)
			local w = Cfg.Warning
			fillDecal.Transparency = math.clamp(w.FillTransparency + (w.FillEnd - w.FillTransparency) * e + pulse, 0, 1)
		end
		if k >= 1 then
			land()
		end
	end)
	task.delay(fall + 0.5, land) -- safety: a frame that never comes (window hidden) still lands it
end

return MeteorFX
