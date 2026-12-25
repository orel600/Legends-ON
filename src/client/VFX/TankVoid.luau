--!strict
-- The Tank's rebuilt effects (Orel 12-09: "not enough, rebuild it"). Replaces every old Tank layer
-- (the recorded TN flipbook sheets, rune circles, light pillars, wind-up orbs, white invert frames,
-- the Mantaflow layers) with one void identity built from five Roblox systems at once:
--   1. ParticleEmitter:Emit      sparks, the contact spark, low dust (4x4 flipbooks), charge motes
--   2. flipbooks / painted art   hitspark sheet, dust sheet, painted slash crescents and crack decals
--   3. Trails and Beams          tapered rod-head trails, the counter's thin beam
--   4. Parts + TweenService      thin broken shock rings, crack decals that snap and cool, rock chunks that
--                                pop out of the floor and sink, ballistic debris, the guard / shield rings
--   5. Post + light              a short grade punch (no Bloom), one small PointLight per moment
-- Look rules (vfx-designer modern-look): thin and sharp, a black twin behind every bright layer, colour
-- only on small hot things, the floor stays dark, no white blowout. Ground layers lie flat on the floor.
-- v3 (12-09, the full vfx-designer workflow): every move follows its sheet in
-- art/char/tank/vfx/move-sheets.md, with the skill's ink recipe (born white-cyan, void purple, dies black ink;
-- an ink twin behind each bright burst; flat rings as flipbooks on the ground) and its painted library pieces.
-- Numbers: TankFXConfig.Void. Art: LegendsOn group images (tank-overhaul/vfx_v2 + vfx_v3). Client only, cosmetic; nothing here touches damage or timing.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Cfg = require(ReplicatedStorage.Shared.Config.TankFXConfig)

local V = Cfg.Void
local TankVoid = {}

export type Ctx = {
	folder: () -> Folder,
	ground: (Vector3) -> Vector3,
	scale: () -> (number, boolean, boolean), -- particle scale, lights, extras (the graphics tier)
}
local ctx: Ctx = nil :: any

function TankVoid.init(c: Ctx)
	ctx = c
end

local rng = Random.new()
local function r(a: number, b: number): number
	return rng:NextNumber(a, b)
end
local function pick(list: { string }): string
	return list[rng:NextInteger(1, #list)]
end

local function tween(
	inst: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
)
	TweenService
		:Create(inst, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
		:Play()
end

local function seq(...: number): NumberSequence
	local v = { ... }
	if #v == 2 then
		return NumberSequence.new(v[1], v[2])
	end
	local keys = {}
	for i = 1, #v, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(v[i], v[i + 1]))
	end
	return NumberSequence.new(keys)
end

local function holder(size: Vector3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	p.Parent = ctx.folder()
	return p
end

-- PARTICLES ----------------------------------------------------------------------------------------

type Emit = {
	count: number,
	tex: string,
	color: ColorSequence,
	size: NumberSequence,
	trans: NumberSequence?,
	life: NumberRange,
	speed: NumberRange,
	spread: number?,
	accel: Vector3?,
	drag: number?,
	light: number?, -- LightEmission
	bright: number?,
	influence: number?, -- LightInfluence
	z: number?,
	orient: Enum.ParticleOrientation?,
	rot: NumberRange?,
	spin: NumberRange?,
	grid: Enum.ParticleFlipbookLayout?,
	mode: Enum.ParticleFlipbookMode?,
	fps: number?,
	randomFrame: boolean?,
	shape: Enum.ParticleEmitterShape?,
	inOut: Enum.ParticleEmitterShapeInOut?,
	style: Enum.ParticleEmitterShapeStyle?,
	box: Vector3?, -- the emitting part's size (shaped emitters)
}

-- One burst at `cf` (its UpVector = the emission direction). Counts scale with the graphics tier.
local function emit(cf: CFrame, e: Emit, hold: number?)
	local scale = ctx.scale()
	local n = math.max(1, math.floor(e.count * scale + 0.5))
	local p = holder(e.box or Vector3.one * 0.2, cf)
	local pe = Instance.new("ParticleEmitter")
	pe.Rate = 0
	pe.Texture = e.tex
	pe.Color = e.color
	pe.Size = e.size
	pe.Transparency = e.trans or seq(0, 0, 0.6, 0.2, 1, 1)
	pe.Lifetime = e.life
	pe.Speed = e.speed
	pe.SpreadAngle = Vector2.new(e.spread or 180, e.spread or 180)
	pe.Acceleration = e.accel or Vector3.zero
	pe.Drag = e.drag or 0
	pe.LightEmission = e.light or 0
	pe.Brightness = e.bright or 1
	pe.LightInfluence = e.influence or 0
	pe.ZOffset = e.z or 0
	pe.Orientation = e.orient or Enum.ParticleOrientation.FacingCamera
	pe.Rotation = e.rot or NumberRange.new(0, 360)
	pe.RotSpeed = e.spin or NumberRange.new(0)
	pe.EmissionDirection = Enum.NormalId.Top
	if e.grid then
		pe.FlipbookLayout = e.grid
		pe.FlipbookMode = e.mode or Enum.ParticleFlipbookMode.OneShot
		pe.FlipbookFramerate = NumberRange.new(e.fps or 0)
		pe.FlipbookStartRandom = e.randomFrame == true
	end
	if e.shape then
		pe.Shape = e.shape
		pe.ShapeInOut = e.inOut or Enum.ParticleEmitterShapeInOut.Outward
		pe.ShapeStyle = e.style or Enum.ParticleEmitterShapeStyle.Surface
	end
	pe.Parent = p
	pe:Emit(n)
	Debris:AddItem(p, e.life.Max + (hold or 0.2))
end

local function color(...: Color3): ColorSequence
	local c = { ... }
	if #c == 1 then
		return ColorSequence.new(c[1])
	end
	local keys = {}
	for i, v in c do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#c - 1), v))
	end
	return ColorSequence.new(keys)
end

local function img(id: number): string
	return `rbxassetid://{id}`
end

-- sparks: spark streaks along their velocity, rim-hot cooling to the main colour
local function sparks(at: Vector3, dir: Vector3, count: number, speed: number, spread: number)
	emit(CFrame.lookAt(at, at + dir) * CFrame.Angles(-math.pi / 2, 0, 0), {
		count = count,
		tex = img(V.Tex.Sparks),
		grid = Enum.ParticleFlipbookLayout.Grid4x4,
		mode = Enum.ParticleFlipbookMode.Random,
		randomFrame = true,
		color = color(V.Rim, V.Main, V.Main),
		size = seq(0, 0.9, 1, 0.2),
		trans = seq(0, 0, 0.7, 0.1, 1, 1),
		life = NumberRange.new(0.18, 0.34),
		speed = NumberRange.new(speed * 0.6, speed),
		spread = spread,
		accel = Vector3.new(0, -40, 0),
		drag = 4,
		light = 1,
		bright = V.SparkBrightness,
		orient = Enum.ParticleOrientation.VelocityParallel,
		rot = NumberRange.new(0),
	})
end

-- the contact spark: the painted hitspark sheet in the rim colour with an ink twin behind it
local function flash(at: Vector3, size: number)
	local cf = CFrame.new(at)
	local common = {
		count = 1,
		tex = img(V.Tex.HitSpark),
		grid = Enum.ParticleFlipbookLayout.Grid4x4,
		fps = 48,
		life = NumberRange.new(16 / 48),
		speed = NumberRange.new(0),
		trans = seq(0, 0, 1, 0.2),
	}
	local ink = table.clone(common) :: any
	ink.color = color(V.Black)
	ink.size = seq(0, size * 0.5, 0.1, size * 1.25, 1, size * 1.3)
	ink.light = 0
	ink.z = -0.5
	emit(cf, ink)
	local mode = V.Choice.Flash
	if mode ~= "Stars" then
		local hot = table.clone(common) :: any
		hot.color = color(V.Rim, V.Main)
		hot.size = seq(0, size * 0.4, 0.1, size, 1, size * 1.05)
		hot.light = 1
		hot.bright = V.FlashBrightness
		emit(cf, hot)
	end
	if mode ~= "Spark" then
		-- 1-2 impact stars, born white-cyan for 2-4 frames (the skill's contact flash)
		emit(cf, {
			count = if mode == "Stars" then 2 else 1,
			tex = img(V.Tex.Stars),
			grid = Enum.ParticleFlipbookLayout.Grid2x2,
			mode = Enum.ParticleFlipbookMode.Random,
			randomFrame = true,
			color = color(Color3.new(1, 1, 1), V.Rim, V.Main),
			size = seq(0, 0, 0.15, size * 1.1, 1, size * 0.6),
			trans = seq(0, 0, 0.6, 0.1, 1, 1),
			life = NumberRange.new(0.07, 0.11),
			speed = NumberRange.new(0),
			light = 1,
			bright = V.FlashBrightness,
			z = 0.5,
		})
	end
end

-- low dust rolling out along the floor (painted 4x4 dust sheet, lit by the world: it never glows)
local function dust(floor: Vector3, radius: number, count: number)
	emit(CFrame.new(floor + Vector3.yAxis * 0.4), {
		count = count,
		tex = img(V.Tex.DustSheet),
		grid = Enum.ParticleFlipbookLayout.Grid4x4,
		fps = 16 / 1.1,
		color = color(V.Dust),
		size = seq(0, radius * 0.25, 1, radius * 0.65),
		trans = seq(0, 0.25, 0.6, 0.45, 1, 1),
		life = NumberRange.new(0.9, 1.2),
		speed = NumberRange.new(radius * 1.1, radius * 1.9),
		drag = 3.5,
		accel = Vector3.new(0, 0.6, 0),
		influence = 1,
		z = -1,
		shape = Enum.ParticleEmitterShape.Cylinder,
		inOut = Enum.ParticleEmitterShapeInOut.Outward,
		style = Enum.ParticleEmitterShapeStyle.Surface,
		box = Vector3.new(radius * 0.5, 0.2, radius * 0.5),
		spin = NumberRange.new(-20, 20),
	})
end

-- FLAT LAYERS ON THE FLOOR -----------------------------------------------------------------------------

local floorLift = 0
-- A painted image lying on the floor (SurfaceGui on a thin part's top face). glow = self-lit.
local function decal(
	at: Vector3,
	size: number,
	image: string,
	tint: Color3,
	glow: boolean,
	turn: number
): (Part, ImageLabel)
	floorLift = (floorLift + 1) % 8
	local p = holder(
		Vector3.new(size, 0.02, size),
		CFrame.new(at + Vector3.yAxis * (0.03 + floorLift * 0.006)) * CFrame.Angles(0, turn, 0)
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = if glow then 0 else 1
	gui.Brightness = if glow then V.GlowBrightness else 1
	gui.CanvasSize = Vector2.new(512, 512)
	gui.Parent = p
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Image = image
	label.ImageColor3 = tint
	label.Parent = gui
	return p, label
end

-- cracks that snap open in two frames: a dark crack and a self-lit seam on it that cools to black
local function cracks(floor: Vector3, size: number, hold: number)
	local i = rng:NextInteger(1, #V.Tex.Cracks)
	local turn = r(0, math.pi * 2)
	local dark, darkImg = decal(floor, size * 0.7, img(V.Tex.Cracks[i]), V.CrackColor, false, turn)
	local seam, seamImg = decal(floor, size * 0.7, img(V.Tex.CrackGlow[i]), V.Rim, true, turn)
	local full = Vector3.new(size, 0.02, size)
	tween(dark, 0.06, { Size = full })
	tween(seam, 0.06, { Size = full })
	tween(
		seamImg,
		V.SeamCool,
		{ ImageColor3 = V.Main, ImageTransparency = 1 },
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.In
	)
	task.delay(hold, function()
		tween(darkImg, 0.6, { ImageTransparency = 1 })
	end)
	Debris:AddItem(dark, hold + 0.7)
	Debris:AddItem(seam, V.SeamCool + 0.1)
end

-- a thin broken shock ring racing out flat on the floor, with an ink twin a beat behind it
local function shock(floor: Vector3, from: number, to: number, seconds: number)
	if V.Choice.Ring == "Flipbook" then
		-- A: the painted shockwave sheet lying flat (VelocityPerpendicular to an upward emission), ink twin under it
		for k, layer in { { V.Black, 1.08, 0, -0.5 }, { V.Rim, 1, 1, 0 } } do
			emit(CFrame.new(floor + Vector3.yAxis * (0.12 + k * 0.02)), {
				count = 1,
				tex = img(V.Tex.ShockSheet),
				grid = Enum.ParticleFlipbookLayout.Grid4x4,
				fps = 16 / seconds,
				color = if k == 1 then color(V.Black) else color(Color3.new(1, 1, 1), V.Rim, V.Main),
				size = seq(0, to * 2 * (layer[2] :: number), 1, to * 2 * (layer[2] :: number)),
				trans = seq(0, if k == 1 then 0.35 else 0, 1, 1),
				life = NumberRange.new(seconds),
				speed = NumberRange.new(0.01),
				spread = 0,
				light = layer[3] :: number,
				bright = if k == 2 then V.GlowBrightness * 2 else 1,
				z = layer[4] :: number,
				orient = Enum.ParticleOrientation.VelocityPerpendicular,
			})
		end
		return
	end
	local turn = r(0, math.pi * 2)
	local ring, ringImg = decal(floor, from * 2, img(pick(V.Tex.Rings)), V.Rim, true, turn)
	tween(ring, seconds, { Size = Vector3.new(to * 2, 0.02, to * 2) }, Enum.EasingStyle.Quint)
	tween(
		ringImg,
		seconds,
		{ ImageTransparency = 1, ImageColor3 = V.Main },
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.In
	)
	local ink, inkImg = decal(floor, from * 1.8, img(pick(V.Tex.Rings)), V.Black, false, turn + 0.6)
	inkImg.ImageTransparency = 0.2
	tween(ink, seconds * 1.3, { Size = Vector3.new(to * 1.85, 0.02, to * 1.85) }, Enum.EasingStyle.Quint)
	tween(inkImg, seconds * 1.3, { ImageTransparency = 1 })
	Debris:AddItem(ring, seconds + 0.1)
	Debris:AddItem(ink, seconds * 1.3 + 0.1)
end

-- a standing ring facing `dir` (guards, parries, counters): bursts from `from` to `to` studs
local function wall(at: Vector3, dir: Vector3, from: number, to: number, seconds: number, tint: Color3)
	local p = holder(Vector3.new(from * 2, from * 2, 0.02), CFrame.lookAt(at, at + dir))
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.LightInfluence = 0
		gui.Brightness = V.GlowBrightness
		gui.CanvasSize = Vector2.new(512, 512)
		gui.Parent = p
		local label = Instance.new("ImageLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Image = img(pick(V.Tex.Rings))
		label.ImageColor3 = tint
		label.Rotation = r(0, 360)
		label.Parent = gui
		tween(
			label,
			seconds,
			{ ImageTransparency = 1, Rotation = label.Rotation + 40 },
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.In
		)
	end
	tween(p, seconds, { Size = Vector3.new(to * 2, to * 2, 0.02) }, Enum.EasingStyle.Quint)
	Debris:AddItem(p, seconds + 0.1)
end

-- the void core: a dark wispy disc that darkens the floor under a slam, then shrinks away
local function voidCore(floor: Vector3, size: number, hold: number)
	local p, label = decal(floor, size * 0.3, img(V.Tex.VoidCore), V.Black, false, r(0, math.pi * 2))
	label.ImageTransparency = 0.15
	tween(p, 0.08, { Size = Vector3.new(size, 0.02, size) }, Enum.EasingStyle.Quint)
	task.delay(hold, function()
		tween(
			p,
			0.5,
			{ Size = Vector3.new(size * 0.4, 0.02, size * 0.4) },
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.In
		)
		tween(label, 0.5, { ImageTransparency = 1 })
	end)
	Debris:AddItem(p, hold + 0.6)
end

-- black ink smoke: the painted dark smoke sheet, never lit, rising and thinning (what the force leaves)
local function inkSmoke(floor: Vector3, radius: number, count: number)
	emit(CFrame.new(floor + Vector3.yAxis * 0.6), {
		count = count,
		tex = img(V.Tex.InkSmoke),
		grid = Enum.ParticleFlipbookLayout.Grid4x4,
		fps = 16 / 1.3,
		color = color(V.Black, Color3.fromHex("1A1024")),
		size = seq(0, radius * 0.4, 1, radius * 0.9),
		trans = seq(0, 0.1, 0.7, 0.35, 1, 1),
		life = NumberRange.new(1.1, 1.4),
		speed = NumberRange.new(radius * 0.6, radius * 1.2),
		spread = 70,
		drag = 3,
		accel = Vector3.new(0, 2.5, 0),
		z = -0.8,
		spin = NumberRange.new(-25, 25),
	})
end

-- shaded rubble chips (painted 4x4 random) thrown up with the part debris
local function rubble(floor: Vector3, radius: number, count: number)
	emit(CFrame.new(floor + Vector3.yAxis * 0.3), {
		count = count,
		tex = img(V.Tex.Rubble),
		grid = Enum.ParticleFlipbookLayout.Grid4x4,
		mode = Enum.ParticleFlipbookMode.Random,
		randomFrame = true,
		color = color(Color3.fromHex("6C6478")),
		size = seq(0, 0.7, 1, 0.5),
		trans = seq(0, 0, 0.85, 0, 1, 1),
		life = NumberRange.new(0.6, 0.9),
		speed = NumberRange.new(radius * 2.5, radius * 4),
		spread = 55,
		accel = Vector3.new(0, -V.Gravity, 0),
		influence = 1,
		spin = NumberRange.new(-300, 300),
	})
end

-- embers rising (cooling purple -> black)
local function embers(at: Vector3, count: number, spreadBox: number)
	emit(CFrame.new(at), {
		count = count,
		tex = img(V.Tex.Embers),
		grid = Enum.ParticleFlipbookLayout.Grid4x4,
		mode = Enum.ParticleFlipbookMode.Random,
		randomFrame = true,
		color = color(V.Rim, V.Main, V.Black),
		size = seq(0, 0.5, 1, 0.2),
		trans = seq(0, 0, 0.8, 0.2, 1, 1),
		life = NumberRange.new(0.6, 1.1),
		speed = NumberRange.new(2, 5),
		spread = 40,
		accel = Vector3.new(0, 3, 0),
		drag = 1.5,
		light = 1,
		bright = 2,
		shape = Enum.ParticleEmitterShape.Box,
		box = Vector3.new(spreadBox, 0.2, spreadBox),
	})
end

-- ROCK -------------------------------------------------------------------------------------------------

-- chunks that punch up out of the floor in a ring, leaning outward, hold, then sink back
local function rockRing(floor: Vector3, radius: number, count: number, height: number, hold: number)
	local _, _, extras = ctx.scale()
	local n = if extras then count else math.ceil(count * 0.6)
	local a0 = r(0, math.pi * 2)
	for i = 1, n do
		local a = a0 + (i - 1) / n * math.pi * 2 + r(-0.18, 0.18)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local pos = floor + out * radius * r(0.85, 1.12)
		local size = Vector3.new(r(0.9, 1.9), r(1.1, 2.2) * height, r(0.9, 1.7))
		local rock = Instance.new("Part")
		rock.Shape = if rng:NextNumber() < 0.35 then Enum.PartType.Wedge else Enum.PartType.Block
		rock.Anchored = true
		rock.CanCollide = false
		rock.CanQuery = false
		rock.CanTouch = false
		rock.CastShadow = extras
		rock.Material = Enum.Material.Slate
		rock.Color = V.Rock:Lerp(V.RockLight, r(0, 1))
		rock.Size = size
		local lean = CFrame.lookAt(pos, pos + out) * CFrame.Angles(-math.rad(r(22, 42)), 0, math.rad(r(-12, 12)))
		local up = lean * CFrame.new(0, size.Y * 0.3, 0)
		rock.CFrame = lean * CFrame.new(0, -size.Y * 0.7, 0)
		rock.Parent = ctx.folder()
		local delay = (i % 3) * 0.012
		task.delay(delay, function()
			tween(rock, 0.09, { CFrame = up }, Enum.EasingStyle.Back)
		end)
		task.delay(delay + hold, function()
			tween(
				rock,
				0.45,
				{ CFrame = lean * CFrame.new(0, -size.Y, 0) },
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.In
			)
		end)
		Debris:AddItem(rock, delay + hold + 0.5)
	end
end

-- ballistic debris (anchored, moved here: no physics owner, no collisions with players)
type Chip = { part: BasePart, v: Vector3, spin: CFrame, floorY: number, born: number, life: number, bounced: boolean }
local chips: { Chip } = {}
local stepping = false
local function stepChips(dt: number)
	local now = os.clock()
	for i = #chips, 1, -1 do
		local c = chips[i]
		if now - c.born > c.life or not c.part.Parent then
			c.part:Destroy()
			table.remove(chips, i)
			continue
		end
		c.v += Vector3.new(0, -V.Gravity * dt, 0)
		local cf = c.part.CFrame * c.spin
		local pos = cf.Position + c.v * dt
		local half = c.part.Size.Y * 0.5
		if pos.Y < c.floorY + half then
			pos = Vector3.new(pos.X, c.floorY + half, pos.Z)
			if c.bounced then
				c.v = Vector3.zero
				c.spin = CFrame.identity
			else
				c.bounced = true
				c.v = Vector3.new(c.v.X * 0.45, -c.v.Y * 0.3, c.v.Z * 0.45)
			end
		end
		c.part.CFrame = cf.Rotation + pos
		local left = c.life - (now - c.born)
		if left < 0.3 then
			c.part.Transparency = 1 - left / 0.3
		end
	end
end
local function debris(floor: Vector3, count: number, speed: number)
	if not stepping then
		stepping = true
		RunService.Heartbeat:Connect(stepChips)
	end
	local scale = ctx.scale()
	for _ = 1, math.max(2, math.floor(count * scale)) do
		local a = r(0, math.pi * 2)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Slate
		p.Color = V.Rock:Lerp(V.RockLight, r(0, 1))
		local s = r(0.25, 0.7)
		p.Size = Vector3.new(s, s * r(0.6, 1), s * r(0.7, 1.2))
		p.CFrame = CFrame.new(floor + out * r(0.5, 1.5) + Vector3.yAxis * 0.4) * CFrame.Angles(r(0, 6), r(0, 6), 0)
		p.Parent = ctx.folder()
		table.insert(chips, {
			part = p,
			v = out * speed * r(0.4, 1) + Vector3.yAxis * speed * r(0.8, 1.5),
			spin = CFrame.Angles(r(-0.25, 0.25), r(-0.25, 0.25), r(-0.25, 0.25)),
			floorY = floor.Y,
			born = os.clock(),
			life = r(1.1, 1.6),
			bounced = false,
		})
	end
end

-- POST AND LIGHT ---------------------------------------------------------------------------------------

-- a short grade punch on this screen only (no Bloom: Orel 12-09)
function TankVoid.post(power: number)
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "TankVoidPost"
	cc.TintColor = Color3.new(1, 1, 1):Lerp(V.PostTint, math.min(1, power))
	cc.Contrast = V.PostContrast * power
	cc.Brightness = -V.PostDarken * power
	cc.Saturation = -0.1 * power
	cc.Parent = Lighting
	tween(cc, V.PostSeconds, { Contrast = 0, Brightness = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) })
	Debris:AddItem(cc, V.PostSeconds + 0.1)
end

local function light(at: Vector3, brightness: number, range: number, seconds: number)
	local _, lights = ctx.scale()
	if not lights then
		return
	end
	local p = holder(Vector3.one * 0.2, CFrame.new(at))
	local l = Instance.new("PointLight")
	l.Color = V.Main
	l.Brightness = brightness
	l.Range = range
	l.Shadows = false
	l.Parent = p
	tween(l, seconds, { Brightness = 0 })
	Debris:AddItem(p, seconds + 0.1)
end

-- RECIPES ----------------------------------------------------------------------------------------------

-- A ground impact of `power` (TankFXConfig.Void.Moves): contact spark, cracks, two uneven shock rings,
-- rock ring(s), debris, dust, light. `local_` = this screen's Tank or target (the grade punch).
function TankVoid.slam(at: Vector3, spec: { [string]: any }, local_: boolean)
	local floor = ctx.ground(at)
	local radius: number = spec.Radius
	flash(floor + Vector3.yAxis * 1.2, spec.Flash or radius * 0.9)
	voidCore(floor, radius * 1.5, (spec.CrackHold or 1.6) * 0.6)
	if spec.Crater then
		local c, cl = decal(floor, radius * 1.4, img(V.Tex.Crater), V.Black, false, r(0, math.pi * 2))
		cl.ImageTransparency = 0.1
		task.delay(spec.CrackHold or 1.6, function()
			tween(cl, 0.7, { ImageTransparency = 1 })
		end)
		Debris:AddItem(c, (spec.CrackHold or 1.6) + 0.8)
	end
	if spec.Burst then
		-- the Titan's blast: the painted magic burst, born white-cyan, with its ink twin a beat bigger behind
		for k, layer in { { V.Black, 1.2, 0, -0.6 }, { V.Rim, 1, 1, 0.2 } } do
			emit(CFrame.new(floor + Vector3.yAxis * radius * 0.5), {
				count = 1,
				tex = img(V.Tex.Burst),
				grid = Enum.ParticleFlipbookLayout.Grid4x4,
				fps = 16 / 0.5,
				color = if k == 1 then color(V.Black) else color(Color3.new(1, 1, 1), V.Rim, V.Main, V.Black),
				size = seq(0, radius * 1.6 * (layer[2] :: number), 1, radius * 2 * (layer[2] :: number)),
				trans = seq(0, if k == 1 then 0.25 else 0, 1, 1),
				life = NumberRange.new(0.5),
				speed = NumberRange.new(0),
				light = layer[3] :: number,
				bright = if k == 2 then 4 else 1,
				z = layer[4] :: number,
			})
		end
		task.delay(0.2, function()
			emit(CFrame.new(floor + Vector3.yAxis * 0.5), {
				count = 3,
				tex = img(V.Tex.DustBlast),
				grid = Enum.ParticleFlipbookLayout.Grid4x4,
				fps = 16 / 1.2,
				color = color(V.Dust),
				size = seq(0, radius * 0.9, 1, radius * 1.4),
				trans = seq(0, 0.2, 0.7, 0.4, 1, 1),
				life = NumberRange.new(1.2),
				speed = NumberRange.new(radius * 0.5, radius),
				spread = 80,
				drag = 2,
				influence = 1,
				z = -1,
			})
		end)
	end
	inkSmoke(floor, radius, if spec.Burst then 6 else 3)
	rubble(floor, radius, spec.Rubble or 8)
	sparks(floor + Vector3.yAxis * 0.5, Vector3.yAxis, spec.Sparks or 10, radius * 7, 70)
	cracks(floor, radius * 2.4, spec.CrackHold or 1.6)
	shock(floor, radius * 0.3, radius * 2.1, 0.32)
	task.delay(0.07, function()
		shock(floor, radius * 0.2, radius * 1.5, 0.42)
	end)
	rockRing(floor, radius * 0.75, spec.Rocks or 8, spec.RockHeight or 1, spec.RockHold or 0.9)
	if spec.OuterRocks then
		task.delay(0.06, function()
			rockRing(floor, radius * 1.35, spec.OuterRocks, (spec.RockHeight or 1) * 0.8, (spec.RockHold or 0.9) - 0.1)
		end)
	end
	debris(floor, spec.Debris or 8, radius * 2.2)
	dust(floor, radius, spec.Dust or 10)
	light(floor + Vector3.yAxis * 1.2, V.LightBrightness * (spec.Power or 1), radius * 1.3, 0.25)
	if local_ then
		TankVoid.post(spec.Power or 1)
	end
end

-- TN6 Quake Stomp: the ground breaks in waves, uneven (fast, fast, pause, the big one), each wider.
function TankVoid.quake(at: Vector3, local_: boolean)
	local spec = V.Moves.Quake
	local floor = ctx.ground(at)
	flash(floor + Vector3.yAxis * 0.8, 4)
	for i, wave in spec.Waves do
		task.delay(wave.At, function()
			local rad: number = wave.Radius
			cracks(floor + Vector3.new(r(-0.5, 0.5), 0, r(-0.5, 0.5)), rad * 2.3, spec.CrackHold - wave.At)
			shock(floor, rad * 0.5, rad * 1.6, 0.36)
			rockRing(floor, rad, wave.Rocks, wave.Height, spec.RockHold - wave.At * 0.5)
			sparks(floor + Vector3.yAxis * 0.4, Vector3.yAxis, 6, rad * 5, 80)
			debris(floor, wave.Debris, rad * 1.6)
			dust(floor, rad, wave.Dust)
			rubble(floor, rad * 0.6, 4 + i * 2)
			emit(CFrame.new(floor + Vector3.yAxis * 0.3), {
				count = 4 + i * 2,
				tex = img(V.Tex.GroundDust),
				grid = Enum.ParticleFlipbookLayout.Grid4x4,
				fps = 16 / 0.9,
				color = color(V.Dust),
				size = seq(0, rad * 0.3, 1, rad * 0.55),
				trans = seq(0, 0.3, 0.6, 0.5, 1, 1),
				life = NumberRange.new(0.9),
				speed = NumberRange.new(rad * 1.6, rad * 2.2),
				drag = 3,
				influence = 1,
				z = -1,
				shape = Enum.ParticleEmitterShape.Cylinder,
				box = Vector3.new(rad * 0.6, 0.2, rad * 0.6),
			})
			if i == #spec.Waves then
				voidCore(floor, rad * 1.1, 0.8)
				inkSmoke(floor, rad * 0.7, 5)
			end
			light(floor + Vector3.yAxis * 1.2, V.LightBrightness, rad * 1.2, 0.25)
			if local_ and i == #spec.Waves then
				TankVoid.post(spec.Power)
			end
		end)
	end
end

-- a painted crescent slash in the swing plane (cuts 1-2 and the finisher's swing), ink twin behind
function TankVoid.slash(root: BasePart, step: number)
	local spec = V.Moves.Slash
	local tilt = spec.Tilts[step] or 0
	local cf = root.CFrame * CFrame.new(0, spec.Up, -spec.Ahead) * CFrame.Angles(0, 0, math.rad(tilt)) -- in the swing's plane: flat for a side swing, rolled up for the overhead
	local size: number = spec.Size
	local id = pick(V.Tex.Slashes)
	for k, layer in { { V.Black, 1.15, 0, 0.25 }, { V.Rim, 1, 1, 0 } } do
		local tint, grow, glow, ahead = layer[1] :: Color3, layer[2] :: number, layer[3] :: number, layer[4] :: number
		local p = holder(Vector3.new(size * grow * 0.6, 0.02, size * grow * 0.6), cf * CFrame.new(0, -ahead * 0.1, 0))
		for _, face in { Enum.NormalId.Top, Enum.NormalId.Bottom } do
			local gui = Instance.new("SurfaceGui")
			gui.Face = face
			gui.LightInfluence = if glow > 0 then 0 else 1
			gui.Brightness = if glow > 0 then V.GlowBrightness else 1
			gui.CanvasSize = Vector2.new(512, 512)
			gui.Parent = p
			local label = Instance.new("ImageLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Image = id
			label.ImageColor3 = tint
			label.Rotation = if step % 2 == 0 then 180 else 0
			label.Parent = gui
			tween(label, spec.Seconds, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			if k == 2 then
				tween(label, spec.Seconds, { ImageColor3 = V.Main })
			end
		end
		tween(p, 0.05, { Size = Vector3.new(size * grow, 0.02, size * grow) })
		tween(p, spec.Seconds, { CFrame = p.CFrame * CFrame.Angles(0, math.rad(if step % 2 == 0 then 25 else -25), 0) })
		Debris:AddItem(p, spec.Seconds + 0.1)
	end
end

-- a hit on a body: contact spark, sparks along the blow, a thin standing ring
function TankVoid.hit(at: Vector3, normal: Vector3?, big: boolean)
	local dir = normal or Vector3.yAxis
	flash(at, if big then 4.2 else 2.6)
	sparks(at, dir, if big then 14 else 8, if big then 34 else 24, 45)
	wall(at, dir, 0.4, if big then 3.4 else 2.2, 0.2, V.Rim)
end

-- TN2: a blocked hit (sparks thrown back at the attacker off the crossed rods)
function TankVoid.guarded(at: Vector3, toward: Vector3)
	flash(at, 2.4)
	sparks(at, toward, 10, 26, 35)
	wall(at, toward, 0.6, 2.6, 0.18, V.Main)
end

-- TN3: a perfect parry: a hard ring wall, a big spark, sparks driven into the attacker, a grade punch
function TankVoid.parry(at: Vector3, toward: Vector3, local_: boolean)
	flash(at, 5)
	-- the void tears open at the contact (dark/rift): white for 2 frames, purple, closes in 0.25 s
	for k, layer in { { V.Black, 1.15, 0, -0.4 }, { V.Rim, 1, 1, 0.3 } } do
		emit(CFrame.new(at), {
			count = 1,
			tex = img(V.Tex.Rift),
			color = if k == 1 then color(V.Black) else color(Color3.new(1, 1, 1), V.Main, V.Main),
			size = seq(0, 0, 0.1, 4.5 * (layer[2] :: number), 1, 0.5),
			trans = seq(0, 0, 0.7, 0.1, 1, 1),
			life = NumberRange.new(0.25),
			speed = NumberRange.new(0),
			light = layer[3] :: number,
			bright = if k == 2 then V.FlashBrightness * 0.5 else 1,
			z = layer[4] :: number,
			rot = NumberRange.new(-20, 20),
		})
	end
	sparks(at, toward, 20, 40, 25)
	wall(at, toward, 0.5, 4.5, 0.28, V.Rim)
	task.delay(0.05, function()
		wall(at + toward * 0.4, toward, 0.3, 3, 0.3, V.Main)
	end)
	light(at, V.LightBrightness * 1.3, 7, 0.25)
	if local_ then
		TankVoid.post(0.8)
	end
end

-- TN7 counter: a thin beam from the Tank to the attacker who struck him, then a hit
function TankVoid.beam(from: Vector3, to: Vector3)
	local a = holder(Vector3.one * 0.1, CFrame.new(from))
	local b = holder(Vector3.one * 0.1, CFrame.new(to))
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent = a
	a1.Parent = b
	for _, layer in { { V.Black, 0.9, 0 }, { V.Rim, 0.35, 1 } } do
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Color = ColorSequence.new(layer[1] :: Color3)
		beam.Width0 = layer[2] :: number
		beam.Width1 = (layer[2] :: number) * 0.3
		beam.LightEmission = layer[3] :: number
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Transparency = NumberSequence.new(0)
		beam.Parent = a
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < 0.22 and beam.Parent do
				beam.Transparency = NumberSequence.new((os.clock() - t0) / 0.22)
				RunService.Heartbeat:Wait()
			end
		end)
	end
	Debris:AddItem(a, 0.3)
	Debris:AddItem(b, 0.3)
	TankVoid.hit(to, (to - from).Unit, false)
end

-- the hook thrown: a thin line out from the rod head (the taut chain then holds the catch)
function TankVoid.throwLine(from: Vector3, to: Vector3)
	local a = holder(Vector3.one * 0.1, CFrame.new(from))
	local b = holder(Vector3.one * 0.1, CFrame.new(from))
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent = a
	a1.Parent = b
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Color = color(V.Rim, V.Main)
	beam.Width0 = 0.3
	beam.Width1 = 0.1
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Parent = a
	tween(b, 0.12, { CFrame = CFrame.new(to) }, Enum.EasingStyle.Quart)
	task.delay(0.12, function()
		beam.Transparency = NumberSequence.new(0.5)
		sparks(to, (to - from).Unit, 6, 18, 50)
	end)
	Debris:AddItem(a, 0.3)
	Debris:AddItem(b, 0.3)
end

-- TRAILS AND CHARGE ------------------------------------------------------------------------------------

-- tapered rod-head trails for `seconds`: a rim-hot line with an ink trail behind it
function TankVoid.trails(heads: { Attachment }, seconds: number)
	for _, head in heads do
		local part = head.Parent
		if not part or not part:IsA("BasePart") then
			continue
		end
		local made: { Instance } = {}
		for _, layer in { { V.Black, 0.8, 0, V.TrailLife * 1.25 }, { V.Rim, 0.45, 0.8, V.TrailLife } } do
			local half = (layer[2] :: number) / 2
			local a0 = Instance.new("Attachment")
			a0.CFrame = head.CFrame * CFrame.new(0, half, 0)
			a0.Parent = part
			local a1 = Instance.new("Attachment")
			a1.CFrame = head.CFrame * CFrame.new(0, -half, 0)
			a1.Parent = part
			local t = Instance.new("Trail")
			t.Attachment0 = a0
			t.Attachment1 = a1
			t.Lifetime = layer[4] :: number
			t.WidthScale = seq(0, 1, 1, 0)
			t.Transparency = seq(0, 0.05, 0.5, 0.45, 1, 1)
			t.Color = if (layer[3] :: number) > 0 then color(V.Rim, V.Main, V.Black) else color(V.Black)
			if (layer[3] :: number) > 0 then
				t.Texture = img(V.Tex.Trail) -- hits/trail_a: a sharp top edge fading into streaks
				t.TextureMode = Enum.TextureMode.Stretch
			end
			t.LightEmission = layer[3] :: number
			t.LightInfluence = 0
			t.FaceCamera = true
			t.MinLength = 0.05
			t.Parent = part
			table.insert(made, a0)
			table.insert(made, a1)
			table.insert(made, t)
		end
		task.delay(seconds, function()
			for _, inst in made do
				if inst:IsA("Trail") then
					inst.Enabled = false
				end
			end
			task.wait(V.TrailLife * 1.3)
			for _, inst in made do
				inst:Destroy()
			end
		end)
	end
end

-- the charge: void motes drawn into each rod head and a light swelling on it (no orbs)
function TankVoid.charge(heads: { Attachment }, seconds: number)
	if seconds <= 0.05 then
		return
	end
	for _, head in heads do
		local at = head.WorldPosition
		-- tendrils of void curling in toward the rod head (dark/tendrils), purple dying to ink
		emit(CFrame.new(at), {
			count = 4,
			tex = img(V.Tex.Tendrils),
			grid = Enum.ParticleFlipbookLayout.Grid2x2,
			mode = Enum.ParticleFlipbookMode.Random,
			randomFrame = true,
			color = color(V.Main, V.Main, V.Black),
			size = seq(0, 2.6, 1, 0.4),
			trans = seq(0, 1, 0.25, 0.1, 1, 0.6),
			life = NumberRange.new(math.min(seconds, 0.5)),
			speed = NumberRange.new(4, 6),
			light = 1,
			bright = 1.6,
			spin = NumberRange.new(-120, 120),
			shape = Enum.ParticleEmitterShape.Sphere,
			inOut = Enum.ParticleEmitterShapeInOut.Inward,
			style = Enum.ParticleEmitterShapeStyle.Surface,
			box = Vector3.one * 3.2,
		})
		embers(at - Vector3.yAxis * 1.5, 5, 2)
		emit(CFrame.new(at), {
			count = math.floor(10 * math.min(1, seconds / 0.5) + 2),
			tex = img(V.Tex.Sparks),
			grid = Enum.ParticleFlipbookLayout.Grid4x4,
			mode = Enum.ParticleFlipbookMode.Random,
			randomFrame = true,
			color = color(V.Main, V.Rim),
			size = seq(0, 0.5, 1, 0.1),
			trans = seq(0, 1, 0.3, 0.1, 1, 0),
			life = NumberRange.new(math.min(seconds, 0.45)),
			speed = NumberRange.new(5, 7),
			light = 1,
			bright = 3,
			orient = Enum.ParticleOrientation.VelocityParallel,
			rot = NumberRange.new(0),
			shape = Enum.ParticleEmitterShape.Sphere,
			inOut = Enum.ParticleEmitterShapeInOut.Inward,
			style = Enum.ParticleEmitterShapeStyle.Surface,
			box = Vector3.one * 3,
		})
		local _, lights = ctx.scale()
		local part = head.Parent
		if lights and part and part:IsA("BasePart") then
			local l = Instance.new("PointLight")
			l.Color = V.Main
			l.Brightness = 0
			l.Range = 5
			l.Shadows = false
			l.Parent = head
			tween(l, seconds, { Brightness = 2.2 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			Debris:AddItem(l, seconds + 0.05)
		end
	end
end

-- HELD LOOKS (guard, Iron Bulwark) ---------------------------------------------------------------------

export type Held = { stop: () -> () }

-- a held armour charge on `character`: outline on the armour, a slow ring (on the floor or in front),
-- rising motes; `stop` fades it out. kind = "Guard" (in front of the crossed rods) or "Shield" (floor).
function TankVoid.hold(character: Model, root: BasePart, kind: string): Held
	local spec = V.Hold[kind]
	local outline = Instance.new("Highlight")
	outline.Name = "TankVoidHold"
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.FillColor = spec.Fill
	outline.OutlineColor = spec.Outline
	outline.FillTransparency = 1
	outline.OutlineTransparency = 1
	outline.Adornee = character
	outline.Parent = character
	tween(outline, 0.12, { FillTransparency = spec.FillAlpha, OutlineTransparency = spec.OutlineAlpha })
	local ring = holder(Vector3.new(spec.Ring * 2, spec.Ring * 2, 0.02), root.CFrame)
	local labels = {}
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.LightInfluence = 0
		gui.Brightness = V.GlowBrightness
		gui.CanvasSize = Vector2.new(512, 512)
		gui.Parent = ring
		for k, id in { V.Tex.Runes, if kind == "Shield" then V.Tex.VoidOrb else V.Tex.Rings[2] } do
			local label = Instance.new("ImageLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(if k == 1 then 1 else 0.78, if k == 1 then 1 else 0.78)
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.Position = UDim2.fromScale(0.5, 0.5)
			label.Image = img(id)
			label.ImageColor3 = if k == 1 then spec.Outline else V.Main
			label.ImageTransparency = 1
			label.Parent = gui
			table.insert(labels, { label = label, spin = if k == 1 then spec.Spin else -spec.Spin * 1.6 })
		end
	end
	local started = os.clock()
	local ending: number? = nil
	local nextMote = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local fadeIn = math.clamp((now - started) / 0.15, 0, 1)
		local fadeOut = if ending then math.clamp((now - ending) / 0.2, 0, 1) else 0
		if fadeOut >= 1 or not root.Parent then
			conn:Disconnect()
			ring:Destroy()
			outline:Destroy()
			return
		end
		local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		local n = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
		if kind == "Guard" then
			local at = root.Position + n * spec.Ahead + Vector3.yAxis * spec.Up
			ring.CFrame = CFrame.lookAt(at, at + n)
		else
			local floor = ctx.ground(root.Position)
			ring.CFrame = CFrame.lookAt(floor, floor + Vector3.yAxis) -- lying flat, facing up
		end
		local pulse = 0.5 + 0.5 * math.sin((now - started) * spec.Pulse)
		for _, l in labels do
			l.label.Rotation = math.deg(l.spin * (now - started))
			l.label.ImageTransparency = 1 - (spec.RingAlpha - 0.15 * pulse) * fadeIn * (1 - fadeOut)
		end
		outline.OutlineTransparency = 1 - (1 - spec.OutlineAlpha - 0.2 * pulse) * fadeIn * (1 - fadeOut)
		if not ending and now >= nextMote then
			nextMote = now + spec.MoteEvery
			sparks(root.Position + Vector3.new(r(-1.2, 1.2), r(-2, 0.5), r(-1.2, 1.2)), Vector3.yAxis, 1, 5, 10)
		end
	end)
	return {
		stop = function()
			if not ending then
				ending = os.clock()
				tween(outline, 0.2, { FillTransparency = 1 })
			end
		end,
	}
end

-- the Bulwark's cast: a ring wall around the Tank, dust, a flash at the chest
function TankVoid.bulwarkCast(root: BasePart, local_: boolean)
	local floor = ctx.ground(root.Position)
	flash(root.Position + Vector3.yAxis * 0.5, 4.5)
	shock(floor, 1, 7, 0.4)
	-- the rune circle (arcane/circle_runes) snaps from 0 to full in 3 frames, cyan cooling to purple
	local circle, label = decal(floor, 0.5, img(V.Tex.Runes), V.Rim, true, r(0, math.pi * 2))
	tween(circle, 0.05, { Size = Vector3.new(8, 0.02, 8) }, Enum.EasingStyle.Quint)
	tween(label, 0.6, { ImageColor3 = V.Main, ImageTransparency = 1, Rotation = 30 })
	Debris:AddItem(circle, 0.7)
	embers(floor + Vector3.yAxis * 0.3, 10, 6)
	dust(floor, 3, 6)
	sparks(root.Position, Vector3.yAxis, 12, 18, 60)
	light(root.Position, V.LightBrightness, 7, 0.3)
	if local_ then
		TankVoid.post(0.5)
	end
end

return TankVoid
