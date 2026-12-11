--!strict
-- The Mage's Lv 30 Meteor (ClassMageMeteor): warning circle, sky glow, the burning rock's fall, the landing
-- (library effect MeteorImpact) and the burning crater. Numbers: MeteorFXConfig. Called by ClassSkillFX on the
-- server's "ClassArea" event, which every client gets; nothing is sent. Client only, cosmetic.

local AssetService = game:GetService("AssetService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Cfg = require(ReplicatedStorage.Shared.Config.MeteorFXConfig)
local Budget = require(script.Parent.Library.Budget)
local Layers = require(script.Parent.Library.Layers)
local VfxLibrary = require(script.Parent.Library.VfxLibrary)
local LibCfg = require(ReplicatedStorage.Shared.Config.VFXLibraryConfig)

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
local function startPoint(base: Vector3, tune: { [string]: number }?): Vector3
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
	local t = tune or {}
	return base
		+ away * F.Away * (t.Away or 1)
		+ right * F.Side * (t.Side or 1)
		+ Vector3.yAxis * F.Height * (t.Height or 1)
end

-- A skin's resolved look: the Lava numbers above, with the skin's own colours / textures on top.
type Look = {
	name: string,
	palette: string,
	swap: { [string]: string }?,
	fire: ColorSequence,
	fireHot: Color3,
	fireCool: Color3,
	core: Color3,
	light: Color3,
	sky: Color3,
	ember: Color3,
	smoke: ColorSequence,
	rockTexture: string?, -- nil = keep the lava texture
	rockColor: Color3?,
	rockMaterial: Enum.Material?,
	white: boolean,
	shower: {
		Count: number,
		LiteCount: number?,
		Scale: number,
		Spread: number,
		Stagger: number,
		Before: boolean?,
	}?,
	tune: { [string]: number }, -- MeteorFXConfig.Skins[x].Tune multipliers (missing key = 1)
}

-- painted-fire textures and their white copies (VFXLibraryConfig.Textures)
local WHITE = {
	FireComet = "FireCometW",
	FireStreak = "FireStreakW",
	FireballSheet = "FireballSheetW",
	FlameSheet = "FlameSheetW",
	FireRing = "FireRingW",
	FireScorch = "FireScorchW",
}

local looks: { [string]: Look } = {}
local function lookOf(name: string): Look
	local cached = looks[name]
	if cached then
		return cached
	end
	local sk = (Cfg.Skins :: any)[name] or Cfg.Skins.Lava
	local hot = if sk.Fire then sk.Fire[1] else Cfg.FireColor[1]
	local cool = if sk.Fire then sk.Fire[2] else Cfg.FireColor[2]
	local swap: { [string]: string }? = nil
	if sk.White or (sk.Sound and LibCfg.Sounds[sk.Sound] and LibCfg.Sounds[sk.Sound] ~= "") then
		local t: { [string]: string } = {}
		if sk.White then
			for from, to in WHITE do
				t[from] = to
			end
		end
		if sk.Sound and LibCfg.Sounds[sk.Sound] and LibCfg.Sounds[sk.Sound] ~= "" then
			t.MeteorImpact = sk.Sound -- "" = not uploaded yet: the Lava boom plays
		end
		swap = t
	end
	local look: Look = {
		name = if (Cfg.Skins :: any)[name] then name else "Lava",
		palette = sk.Palette or Cfg.Palette,
		swap = swap,
		fire = ColorSequence.new(hot, cool),
		fireHot = hot,
		fireCool = cool,
		core = sk.Core or Cfg.Rock.Core.Color,
		light = sk.Light or Color3.fromRGB(255, 140, 60),
		sky = sk.Sky or Color3.fromRGB(255, 160, 80),
		ember = sk.Ember or Color3.fromRGB(255, 235, 170),
		smoke = if sk.Smoke
			then ColorSequence.new(sk.Smoke[1], sk.Smoke[2])
			else ColorSequence.new(Color3.fromRGB(40, 30, 26), Color3.fromRGB(80, 50, 34)),
		rockTexture = sk.RockTexture,
		rockColor = sk.RockColor,
		rockMaterial = sk.RockMaterial,
		white = sk.White == true,
		shower = sk.Shower,
		tune = sk.Tune or {},
	}
	looks[name] = look
	return look
end

-- A skin's multiplier (Tune), 1 when it has none.
local function tn(look: Look, key: string): number
	return look.tune[key] or 1
end

-- The texture a skin draws for a painted-fire name (its white copy when the skin tints the fire).
local function skinTexture(look: Look, name: string): string
	if look.white and WHITE[name] then
		return texture(WHITE[name])
	end
	return texture(name)
end

-- The Meteor skin of whoever cast it (Player attribute "MeteorSkin"); "Lava" for anyone else.
function MeteorFX.skinOf(attacker: Instance?): string
	local player = if attacker and attacker:IsA("Model") then Players:GetPlayerFromCharacter(attacker) else nil
	local name = if player then player:GetAttribute("MeteorSkin") else nil
	if type(name) == "string" and (Cfg.Skins :: any)[name] then
		return name
	end
	return "Lava"
end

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

local function buildRock(lite: boolean, look: Look, scale: number): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = "Meteor"
	local r = Cfg.Rock
	local size = r.Size * scale
	if rockTemplate then
		-- the cracked mesh + a neon molten core glowing through the gaps
		local rock = rockTemplate:Clone()
		local m = rockTemplate.Size
		rock.Size = m * (size / math.max(m.X, m.Y, m.Z))
		if look.rockTexture ~= nil then
			-- a skin's own painted rock; before its upload, the bare mesh in the skin's colour and material
			rock.TextureID = look.rockTexture
			if look.rockTexture == "" then
				rock.Color = look.rockColor or r.Color
				rock.Material = look.rockMaterial or Enum.Material.Slate
			end
		end
		rock.Parent = model
		model.PrimaryPart = rock
		local inner = newPart(
			Vector3.one * size * r.Core.Scale * tn(look, "Molten"),
			look.core,
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		inner.Name = "Molten"
		inner:SetAttribute("Offset", Vector3.zero)
		inner.Parent = model
		local light = Instance.new("PointLight")
		light.Color = look.light
		light.Range = r.LightRange * math.max(scale, 0.6) * tn(look, "Light")
		light.Brightness = r.LightBrightness * tn(look, "Light")
		light.Shadows = false
		light.Parent = rock
		return model, rock
	end
	local stone = look.rockColor or r.Color
	local material = look.rockMaterial or r.Material
	local core = newPart(Vector3.one * size, stone, material, Enum.PartType.Ball)
	core.Name = "Core"
	core.Parent = model
	model.PrimaryPart = core
	-- two smaller chunks fused on: an uneven stone, never a perfect ball
	if not lite then
		for i, spec in { { 0.62, Vector3.new(0.9, 0.5, -0.4) }, { 0.5, Vector3.new(-0.8, -0.6, 0.6) } } do
			local chunk = newPart(Vector3.one * size * spec[1], stone, material, Enum.PartType.Ball)
			chunk.Name = "Chunk" .. i
			chunk:SetAttribute("Offset", spec[2] * size * 0.42)
			chunk.Parent = model
		end
	end
	local glow = newPart(Vector3.one * size * r.Glow.Scale, look.core, Enum.Material.Neon, Enum.PartType.Ball)
	glow.Name = "Glow"
	glow.Transparency = r.Glow.Transparency
	glow:SetAttribute("Offset", Vector3.zero)
	glow.Parent = model
	local light = Instance.new("PointLight")
	light.Color = look.light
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

-- The burning crater: flame spots inside the area and a small light in the skin's colour, for BurnSeconds.
local function crater(base: Vector3, radius: number, lite: boolean, look: Look)
	local holder = newPart(Vector3.one * 0.2, Color3.new(), Enum.Material.SmoothPlastic)
	holder.Transparency = 1
	holder.CFrame = CFrame.new(base + Vector3.yAxis * 0.2)
	holder.Parent = fxFolder()
	local spots = if lite then 3 else math.round(Cfg.CraterFlames * tn(look, "Crater"))
	local rng = Random.new()
	local emitters: { ParticleEmitter } = {}
	local flameName = if look.white then "FlameSheetW" else "FlameSheet"
	for i = 1, spots do
		local angle = (i / spots) * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local dist = radius * rng:NextNumber(0.25, 0.8)
		local att = Instance.new("Attachment")
		att.Position = Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
		att.Parent = holder
		local e = emitter(att, flameName, {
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
			Color = look.fire,
		})
		if e then
			e:Emit(1)
			table.insert(emitters, e)
		end
	end
	-- sparks drifting up out of the crater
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
		Color = ColorSequence.new(look.ember, look.fireCool),
	})
	if embers then
		table.insert(emitters, embers)
	end
	local light = Instance.new("PointLight")
	light.Color = look.light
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

-- One rock falling from `start` onto `target` in `fall` seconds; `onStep(e, age)` each frame, `onLand()` once.
local function dropRock(
	start: Vector3,
	target: Vector3,
	fall: number,
	look: Look,
	scale: number,
	lite: boolean,
	rate: number,
	rim: Color3,
	onStep: ((e: number, age: number) -> ())?,
	onLand: () -> ()
)
	local dir = (target - start).Unit
	-- a skin's Tune: rock size, trail size, particle amounts, tumble and the fall's curve
	local rockScale = scale * tn(look, "Rock")
	local trail = scale * tn(look, "Trail")
	local model, core = buildRock(lite, look, rockScale)
	local tilt = CFrame.lookAt(start, target)
	placeRock(model, core, tilt)
	model.Parent = fxFolder()

	-- the sky glow where it appears
	local glowHolder = newPart(Vector3.one * 0.2, Color3.new(), Enum.Material.SmoothPlastic)
	glowHolder.Transparency = 1
	glowHolder.CFrame = CFrame.new(start)
	glowHolder.Parent = fxFolder()
	local skySize = Cfg.SkyGlow.Size * scale * tn(look, "Sky")
	local sky = emitter(glowHolder, "SoftGlow", {
		Enabled = false,
		Lifetime = NumberRange.new(Cfg.SkyGlow.Seconds),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, skySize * 0.4),
			NumberSequenceKeypoint.new(0.3, skySize),
			NumberSequenceKeypoint.new(1, skySize * 0.8),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.4),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Speed = NumberRange.new(0),
		LightEmission = 1,
		Color = ColorSequence.new(look.sky),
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
	comet.Texture = skinTexture(look, "FireComet")
	comet.TextureMode = Enum.TextureMode.Stretch
	comet.Attachment0 = tail
	comet.Attachment1 = head
	comet.Width0 = T.TailWidth * trail
	comet.Width1 = T.HeadWidth * trail
	comet.FaceCamera = true
	comet.LightEmission = 1
	comet.LightInfluence = 0
	-- white (tinted) fire is brighter than the painted orange: a skin's comet runs dimmer and in its deep colour
	comet.Brightness = if look.white then T.CometBrightness * 0.7 else T.CometBrightness
	comet.Transparency = NumberSequence.new(if look.white then 0.15 else 0)
	comet.Color = if look.white
		then ColorSequence.new(look.fireCool, look.fireCool:Lerp(look.fireHot, 0.4))
		else ColorSequence.new(look.fireCool, look.fireHot)
	comet.Segments = 2
	comet.Parent = core
	-- hot core streak: an untextured beam fading to the tail, so the path reads even without the painted comet
	local hot = Instance.new("Attachment")
	hot.Parent = tailHolder
	local core2 = Instance.new("Beam")
	core2.Attachment0 = hot
	core2.Attachment1 = head
	core2.Width0 = 0
	core2.Width1 = T.CoreWidth * trail
	core2.FaceCamera = true
	core2.LightEmission = 1
	core2.LightInfluence = 0
	core2.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.7, 0.45),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	core2.Color = ColorSequence.new(look.fireCool, look.fireHot)
	core2.Segments = 1
	core2.Parent = core
	if not lite then
		local s = Instance.new("Beam")
		s.Texture = skinTexture(look, "FireStreak")
		s.TextureMode = Enum.TextureMode.Stretch
		s.TextureSpeed = T.StreakScroll
		s.Attachment0 = streakTail
		s.Attachment1 = head
		s.Width0 = 0.2
		s.Width1 = T.StreakWidth * trail
		s.FaceCamera = true
		s.LightEmission = 1
		s.LightInfluence = 0
		s.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.6, 0.35),
			NumberSequenceKeypoint.new(1, 0.1),
		})
		s.Color = ColorSequence.new(look.fireHot, if not look.white then rim else look.fireCool)
		s.Segments = 2
		s.Parent = core
	end

	-- fire, sparks and smoke torn off the rock (world space: they stay behind as it falls)
	local flames = emitter(core, if look.white then "FlameSheetW" else "FlameSheet", {
		Rate = Cfg.Flames * rate * tn(look, "Flames"),
		Lifetime = NumberRange.new(0.25, 0.4),
		Size = seq(Cfg.FlameSize[1] * rockScale, Cfg.FlameSize[2] * rockScale),
		-- white flames tinted read as a pale veil over the rock: thinner and in the skin's deep colour
		Transparency = fadeSeq(if look.white then 0.5 else 0.2),
		Speed = NumberRange.new(1, 3),
		SpreadAngle = Vector2.new(180, 180),
		LightEmission = if look.white then 0.6 else 0.9,
		Color = if look.white then ColorSequence.new(look.fireCool) else look.fire,
	})
	local embers = emitter(core, "Spark", {
		Rate = Cfg.Embers * rate * tn(look, "Embers"),
		Lifetime = NumberRange.new(0.4, 0.8),
		Size = seq(0.45, 0.05),
		Transparency = fadeSeq(0),
		Speed = NumberRange.new(4, 10),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 3,
		LightEmission = 1,
		Color = ColorSequence.new(look.ember, if not look.white then rim else look.fireCool),
	})
	local smoke = emitter(core, "ToonSmoke", {
		Rate = Cfg.Smoke * rate * tn(look, "Smoke"),
		Lifetime = NumberRange.new(0.6, 1.0),
		Size = seq(2.5 * rockScale, 6 * rockScale),
		Transparency = fadeSeq(0.35),
		Speed = NumberRange.new(0.5, 1.5),
		SpreadAngle = Vector2.new(180, 180),
		LightEmission = 0,
		LightInfluence = 1,
		Color = look.smoke,
	})

	-- the sound rides on the rock: the incoming whistle (Nir 12-11: "a whistle from far away that comes closer,
	-- then the explosion only at the hit"), started part-way in so it ends exactly at the landing; before the
	-- whistle's upload, the old fire roar
	local roar = Instance.new("Sound")
	local w = Cfg.Whistle
	if w.Id ~= "" then
		local speed = tn(look, "WhistlePitch") * (if scale < 1 then w.SmallPitch else 1)
		roar.SoundId = w.Id
		roar.Volume = w.Volume * math.min(1, scale + 0.3)
		roar.PlaybackSpeed = speed
		roar.TimePosition = math.max(0, w.Seconds - fall * speed)
		roar.RollOffMinDistance = w.RollOffMin
	else
		roar.SoundId = Cfg.FallSound
		roar.Volume = Cfg.FallVolume * math.min(1, scale + 0.2)
		roar.PlaybackSpeed = if scale < 1 then 1.15 else 1
		roar.RollOffMinDistance = 14
	end
	roar.RollOffMaxDistance = Cfg.SoundRange
	roar.Parent = core
	roar:Play()

	-- the fall: accelerates into the ground, tumbling
	local t0 = os.clock()
	local spinRate = Cfg.Fall.Spin * tn(look, "Spin")
	local spin = Vector3.new(spinRate, spinRate * 0.6, spinRate * 0.3)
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
		onLand()
	end
	connection = RunService.RenderStepped:Connect(function()
		local k = math.clamp((os.clock() - t0) / fall, 0, 1)
		local e = k ^ (Cfg.Fall.Ease * tn(look, "Ease"))
		local pos = start:Lerp(target, e)
		local age = os.clock() - t0
		local cf = CFrame.new(pos) * (tilt - tilt.Position) * CFrame.Angles(spin.X * age, spin.Y * age, spin.Z * age)
		if core.Parent then
			placeRock(model, core, cf)
			tail.WorldPosition = pos - dir * T.Length * trail
			hot.WorldPosition = pos - dir * T.CoreLength * trail
			streakTail.WorldPosition = pos - dir * T.StreakLength * trail
		end
		if onStep then
			onStep(e, age)
		end
		if k >= 1 then
			land()
		end
	end)
	task.delay(fall + 0.5, land) -- safety: a frame that never comes (window hidden) still lands it
end

-- VERSION EXTRAS (MeteorFXConfig Skins[x].Tune: Chunks, Pillar, Crack, Shock). Looks only.

-- Burning rock chunks thrown out of the hit on a parabola, bouncing once and fading (anchored: they touch nobody).
local function chunks(base: Vector3, radius: number, count: number, look: Look)
	local template = rockTemplate
	if count <= 0 or not template then
		return
	end
	local rng = Random.new()
	local items = {}
	for _ = 1, count do
		local c = template:Clone()
		local m = c.Size
		c.Size = m * (rng:NextNumber(0.9, 2.0) / math.max(m.X, m.Y, m.Z))
		if look.rockTexture ~= nil and look.rockTexture ~= "" then
			c.TextureID = look.rockTexture
		end
		local angle = rng:NextNumber(0, math.pi * 2)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		c.CFrame = CFrame.new(base + Vector3.yAxis * 1.5)
		c.Parent = fxFolder()
		table.insert(items, {
			part = c,
			vel = out * radius * rng:NextNumber(1.6, 2.8) + Vector3.yAxis * rng:NextNumber(28, 46),
			spin = CFrame.Angles(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), 0),
		})
	end
	local age = 0
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt)
		age += dt
		for _, it in items do
			it.vel += Vector3.new(0, -110 * dt, 0)
			local pos = it.part.Position + it.vel * dt
			if pos.Y < base.Y + 0.4 then
				pos = Vector3.new(pos.X, base.Y + 0.4, pos.Z)
				it.vel = Vector3.new(it.vel.X * 0.35, math.abs(it.vel.Y) * 0.25, it.vel.Z * 0.35)
			end
			local turn = it.part.CFrame.Rotation:Lerp(it.part.CFrame.Rotation * it.spin, math.min(1, dt))
			it.part.CFrame = CFrame.new(pos) * turn
			if age > 1.6 then
				it.part.Transparency = math.clamp((age - 1.6) / 0.6, 0, 1)
			end
		end
		if age > 2.3 then
			conn:Disconnect()
			for _, it in items do
				it.part:Destroy()
			end
		end
	end)
end

-- A tall column of fire roaring up out of the crater for `seconds`.
local function pillar(base: Vector3, radius: number, seconds: number, lite: boolean, look: Look)
	if seconds <= 0 then
		return
	end
	local holder = newPart(Vector3.one * 0.2, Color3.new(), Enum.Material.SmoothPlastic)
	holder.Transparency = 1
	holder.CFrame = CFrame.new(base + Vector3.yAxis * 0.5)
	holder.Parent = fxFolder()
	local w = radius * 0.55
	local flame = emitter(holder, if look.white then "FlameSheetW" else "FlameSheet", {
		Rate = if lite then 22 else 55,
		Lifetime = NumberRange.new(0.7, 1.0),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, w * 1.1),
			NumberSequenceKeypoint.new(0.5, w * 1.5),
			NumberSequenceKeypoint.new(1, w * 0.6),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(0.7, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Speed = NumberRange.new(22, 34),
		SpreadAngle = Vector2.new(6, 6),
		Acceleration = Vector3.new(0, 6, 0),
		Rotation = NumberRange.new(-15, 15),
		LightEmission = 0.8,
		Color = look.fire,
	})
	local smoke = emitter(holder, "ToonSmoke", {
		Rate = if lite then 5 else 12,
		Lifetime = NumberRange.new(1.2, 1.8),
		Size = seq(w * 1.2, w * 3),
		Transparency = fadeSeq(0.35),
		Speed = NumberRange.new(26, 32),
		SpreadAngle = Vector2.new(8, 8),
		LightEmission = 0,
		LightInfluence = 1,
		Color = look.smoke,
	})
	local light = Instance.new("PointLight")
	light.Color = look.light
	light.Brightness = 4
	light.Range = radius * 3.5
	light.Shadows = false
	light.Parent = holder
	task.delay(seconds, function()
		if flame then
			flame.Enabled = false
		end
		if smoke then
			smoke.Enabled = false
		end
		TweenService:Create(light, TweenInfo.new(0.8), { Brightness = 0 }):Play()
	end)
	Debris:AddItem(holder, seconds + 2)
end

-- A glowing crack web burned into the ground, `scale` x the hit area, cooling over a few seconds.
local function crack(base: Vector3, radius: number, scale: number, look: Look)
	if scale <= 0 then
		return
	end
	local p, d = plate(base, radius * 2 * scale, if look.white then "FireScorchW" else "FireScorch", look.fireHot, 0)
	if not (p and d) then
		return
	end
	p.CFrame = CFrame.new(base + Vector3.yAxis * 0.12) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	TweenService:Create(d, TweenInfo.new(3.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Color3 = look.fireCool,
		Transparency = 1,
	}):Play()
	Debris:AddItem(p, 3.4)
end

-- A shock ring racing out along the ground to `scale` x the hit area.
local function shock(base: Vector3, radius: number, scale: number, look: Look)
	if scale <= 0 then
		return
	end
	local p, d = plate(base, 1, "ToonRing", look.fireHot, 0)
	if not (p and d) then
		return
	end
	local to = radius * 2 * scale
	TweenService:Create(p, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.new(to, 0.05, to),
	}):Play()
	TweenService:Create(d, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Transparency = 1,
		Color3 = look.fireCool,
	}):Play()
	Debris:AddItem(p, 0.5)
end

-- Plays the whole meteor at a ground point: `delay` = seconds until the server's hit (the rock lands then).
-- `skin` = a MeteorFXConfig.Skins key (MeteorFX.skinOf); looks only.
function MeteorFX.play(base: Vector3, radius: number, delay: number, rim: Color3, skin: string?)
	local look = lookOf(skin or "Lava")
	local tier = Budget.tier()
	local lite = tier <= 1
	local rate = if lite then Cfg.LowScale else 1
	local fall = math.max(delay - 0.02, Cfg.Fall.MinSeconds)
	local diameter = radius * 2
	local warnColor = if not look.white then rim else look.fireCool

	-- 1. warning circle at the real hit radius; its fill grows to the edge as the main rock arrives
	local ringPart, ringDecal = plate(base, diameter, "ToonRing", warnColor, 1)
	local fillPart, fillDecal = plate(base, 0.5, "SoftGlow", warnColor, 1)
	if ringDecal then
		TweenService:Create(ringDecal, TweenInfo.new(0.15), { Transparency = Cfg.Warning.Transparency }):Play()
	end
	local function onStep(e: number, age: number)
		if fillPart and fillDecal and fillPart.Parent then
			local size = math.max(0.5, diameter * e)
			fillPart.Size = Vector3.new(size, 0.05, size)
			local pulse = 0.08 * math.sin(age * Cfg.Warning.Pulse)
			local w = Cfg.Warning
			fillDecal.Transparency = math.clamp(w.FillTransparency + (w.FillEnd - w.FillTransparency) * e + pulse, 0, 1)
		end
	end
	local libOptions = { Color = look.palette, Swap = look.swap }

	-- 2. the main rock: lands with the server's hit -> the landing effect and the burning crater
	-- a version may show only the end of the fall (Tune.FallPart < 1: the rock appears late and streaks in fast)
	local t = look.tune
	local visible = math.max(fall * math.min(1, t.FallPart or 1), Cfg.Fall.MinSeconds)
	local function land()
		if ringPart then
			ringPart:Destroy()
		end
		if fillPart then
			fillPart:Destroy()
		end
		VfxLibrary.Play("MeteorImpact", base, {
			Color = libOptions.Color,
			Swap = libOptions.Swap,
			Scale = tn(look, "Impact") * radius / Cfg.AreaStuds,
			Intensity = tn(look, "Intensity"),
			Pitch = tn(look, "Pitch"),
			ShakeScale = tn(look, "Shake"),
		})
		crater(base, radius, lite, look)
		shock(base, radius, t.Shock or 0, look)
		crack(base, radius, t.Crack or 0, look)
		chunks(base, radius, math.round((t.Chunks or 0) * (if lite then 0.5 else 1)), look)
		pillar(base, radius, t.Pillar or 0, lite, look)
	end
	task.delay(fall - visible, function()
		dropRock(startPoint(base, t), base, visible, look, 1, lite, rate, rim, onStep, land)
	end)

	-- 3. a shower skin: smaller rocks inside the area, landing in turn before and after the main rock
	local sh = look.shower
	if sh then
		local count = if lite then math.min(sh.LiteCount or 1, sh.Count) else sh.Count
		local rng = Random.new()
		for i = 1, count do
			local angle = rng:NextNumber(0, math.pi * 2)
			local at = base + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius * sh.Spread
			local offset = if sh.Before
				then -sh.Stagger * (count + 1 - i) -- all before the main rock, one after another
				else (if i % 2 == 1 then -1 else 1) * sh.Stagger * math.ceil(i / 2) -- before, after, before...
			local extraFall = math.max(fall + offset, Cfg.Fall.MinSeconds)
			local from = startPoint(at, look.tune)
				+ Vector3.new(rng:NextNumber(-6, 6), rng:NextNumber(-2, 4), rng:NextNumber(-6, 6))
			dropRock(from, at, extraFall, look, sh.Scale, true, rate * 0.5, rim, nil, function()
				VfxLibrary.Play("MeteorImpact", at, {
					Color = libOptions.Color,
					Swap = libOptions.Swap,
					Scale = sh.Scale * radius / Cfg.AreaStuds,
					Intensity = 0.6 * tn(look, "ExtraIntensity"),
					Pitch = tn(look, "ExtraPitch"),
					Post = false,
					Priority = 0,
				})
			end)
		end
	end
end

return MeteorFX
