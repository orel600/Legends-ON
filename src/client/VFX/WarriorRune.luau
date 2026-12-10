--!strict
-- The Warrior's picked moves, rebuilt 1:1 from the approved sample, the same way as the Tank (TankRune). Source:
-- art/vfx/class-preview-3d warrior.js (W = 'A', the WN moves, way "storm") + engine.js (hit, crunch, darkCore,
-- burst, ring, beam, trail; look 2 = toonHits + lookPost) + toon.js on branch claude/project-thread-ot3xmq. Every
-- layer is a real Roblox system instead of the old camera-facing recordings (WarriorFlipbook / WarriorLayers):
--   rings, crack, hex sigil   flat SurfaceGui decals with the look-2 bands baked in (black core, set colour,
--                             white-hot edge); fade = a 2x2 sheet of band levels swapped as the layer fades
--   streaks, blade of light   Beams with banded strips
--   the swoosh                two Trails on the blade (red body, cyan edge)
--   the dark core             a black Ball with a painted red rim
--   flash, sparks, smoke ...  ParticleEmitter:Emit with the sample's sprites
--   toon impact volumes       the sample's crown, cup, jagged ring and spikes as meshes (the Tank's uploads)
--   afterimages               snapshots of the hero's limbs, Neon red, fading
--   post                      shake, contrast, tint, desaturation and the look's inverted frames (local screen)
-- Timings, sizes and alphas are the sample's (1 sample unit = Unit studs); each beat is re-based on the game moment
-- that matches it (art/char/warrior/vfx/move-sheets.md). Client only, cosmetic: no gameplay number is read or set.

local AssetService = game:GetService("AssetService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Cfg = require(ReplicatedStorage.Shared.Config.WarriorFXConfig)

local R = Cfg.Rune
local WarriorRune = {}

export type Ctx = {
	folder: () -> Instance,
	ground: (Vector3) -> Vector3,
	scale: () -> (number, boolean, boolean), -- particle scale, lights allowed, extras (highlights) allowed
	blade: (Model) -> (Attachment?, Attachment?), -- the sword's middle and tip attachments
	isLocal: (Instance?) -> boolean,
}
local ctx: Ctx = nil :: any

local U: number = R.Unit -- studs per sample unit
local rng = Random.new()
local TAU = math.pi * 2

-- Studio film only: ReplicatedStorage attribute "WarriorFXSolo" = "particles" | "sprites" | "beams" | "meshes" |
-- "post" shows that one system alone (the layer breakdown film). Unset (always, outside Studio): everything shows.
local SOLO_ATTRIBUTE = "WarriorFXSolo"
local solo: string? = nil
local function shown(kind: string): boolean
	return solo == nil or solo == kind
end
local function dest(kind: string): Instance?
	return if shown(kind) then ctx.folder() else nil
end

local function clamp(x: number): number
	return math.clamp(x, 0, 1)
end
local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end
local function eo(k: number): number
	return 1 - (1 - k) ^ 3
end
local function ei(k: number): number
	return k * k * k
end
local function sm(a: number, b: number, x: number): number
	local k = clamp((x - a) / (b - a))
	return k * k * (3 - 2 * k)
end
local function img(id: number): string
	return `rbxassetid://{id}`
end
local function later(delay: number, fn: () -> ())
	if delay > 0 then
		task.delay(delay, fn)
	else
		fn()
	end
end

-- FRAME CLOCK ------------------------------------------------------------------------------------------------
-- alive (optional): the job ends early (done runs) the first frame it returns false
type Job = { t0: number, life: number, step: (age: number) -> (), done: () -> (), alive: (() -> boolean)? }
local jobs: { Job } = {}
local running = false

local function run(life: number, step: (age: number) -> (), done: (() -> ())?, alive: (() -> boolean)?)
	table.insert(jobs, { t0 = os.clock(), life = life, step = step, done = done or function() end, alive = alive })
	if running then
		return
	end
	running = true
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for i = #jobs, 1, -1 do
			local j = jobs[i]
			local age = now - j.t0
			if age > j.life or (j.alive and not j.alive()) then
				table.remove(jobs, i)
				pcall(j.done)
			else
				local ok, err = pcall(j.step, age)
				if not ok then
					warn("[WarriorRune] " .. tostring(err))
					table.remove(jobs, i)
					pcall(j.done)
				end
			end
		end
	end)
end

local function holder(size: Vector3, cf: CFrame, kind: string): Part
	local p = Instance.new("Part")
	p.Name = "WarriorRune"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	p.Parent = dest(kind)
	return p
end

local function flat(v: Vector3, fallback: Vector3?): Vector3
	local f = v * Vector3.new(1, 0, 1)
	if f.Magnitude > 0.01 then
		return f.Unit
	end
	return fallback or Vector3.zAxis
end

-- BANDED DECALS (rings, crack, hex sigil) ----------------------------------------------------------------------

type Decal = { set: (pos: Vector3, radius: number, a: number, rot: number) -> (), kill: () -> () }

-- kind = "Ring" | "Crack" | "Hex"; col = "Red" | "White" | "Cyan"; facing = nil (flat on the floor) or the normal
local function decal(kind: string, col: string, facing: Vector3?, bright: number?): Decal
	local tex = R.Tex[kind .. col]
	local levels: { number } = R.Levels[kind]
	local p = holder(Vector3.new(1, 0.02, 1), CFrame.identity, "sprites")
	local labels: { ImageLabel } = {}
	local faces = if facing then { Enum.NormalId.Top, Enum.NormalId.Bottom } else { Enum.NormalId.Top }
	for _, face in faces do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.LightInfluence = 0
		gui.Brightness = bright or R.DecalBrightness
		gui.CanvasSize = Vector2.new(512, 512)
		gui.Parent = p
		local label = Instance.new("ImageLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Image = img(tex)
		label.ImageRectSize = Vector2.new(512, 512)
		label.Parent = gui
		table.insert(labels, label)
	end
	local cell = -1
	return {
		set = function(pos: Vector3, radius: number, a: number, rot: number)
			if a <= 0.01 or radius <= 0.01 then
				for _, l in labels do
					l.ImageTransparency = 1
				end
				return
			end
			local w = radius * 2 * U
			p.Size = Vector3.new(w, 0.02, w)
			if facing then
				local n = facing.Unit
				local upv = if math.abs(n.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
				p.CFrame = CFrame.fromMatrix(pos, n:Cross(upv).Unit, n)
			else
				p.CFrame = CFrame.new(pos + Vector3.yAxis * R.FloorLift)
			end
			local idx, trans = #levels, 0
			if a < levels[#levels] then
				trans = 1 - a / levels[#levels]
			else
				local best = math.huge
				for i, lv in levels do
					local d = math.abs(lv - a)
					if d < best then
						best, idx = d, i
					end
				end
			end
			if idx ~= cell then
				cell = idx
				local x, y = (idx - 1) % 2, (idx - 1) // 2
				for _, l in labels do
					l.ImageRectOffset = Vector2.new(x * 512, y * 512)
				end
			end
			for _, l in labels do
				l.ImageTransparency = trans
				l.Rotation = math.deg(rot)
			end
		end,
		kill = function()
			p:Destroy()
		end,
	}
end

local function decalJob(
	kind: string,
	col: string,
	life: number,
	facing: Vector3?,
	fn: (age: number) -> (Vector3, number, number, number),
	bright: number?
)
	local d = decal(kind, col, facing, bright)
	run(life, function(age)
		d.set(fn(age))
	end, d.kill)
end

-- the sample's ring(pos, radius, col, a, w, normal), growing from `from` to `to` (sample units) over `life`
local function ringJob(
	pos: Vector3,
	from: number,
	to: number,
	life: number,
	a0: number,
	col: string,
	normal: Vector3?,
	delay: number?,
	bright: number?
)
	later(delay or 0, function()
		decalJob("Ring", col, life, normal, function(age)
			local k = clamp(age / life)
			return pos, lerp(from, to, eo(k)), a0 * 1.25 * (1 - k), 0
		end, bright)
	end)
end

-- BEAMS ------------------------------------------------------------------------------------------------------

local function makeBeam(tex: number, width: number): (Part, Attachment, Attachment, Beam)
	local p = holder(Vector3.one * 0.1, CFrame.identity, "beams")
	local a0 = Instance.new("Attachment")
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Parent = p
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Texture = img(tex)
	b.TextureMode = Enum.TextureMode.Stretch
	b.TextureLength = 1
	b.Width0 = width
	b.Width1 = width
	b.FaceCamera = true
	b.LightEmission = R.BeamLight
	b.LightInfluence = 0
	b.Brightness = R.BeamBrightness
	b.Segments = 1
	b.Parent = p
	return p, a0, a1, b
end

-- the sample's beam(p0, p1, w, col, a): fn(age) -> p0, p1, width (units), alpha
local function beamJob(life: number, col: string, fn: (age: number) -> (Vector3, Vector3, number, number))
	local p, a0, a1, b = makeBeam(R.Tex["Beam" .. col], 1)
	run(life, function(age)
		local s, e, w, a = fn(age)
		a0.WorldPosition = s
		a1.WorldPosition = e
		b.Width0 = math.max(0.01, w * U)
		b.Width1 = math.max(0.01, w * U)
		b.Transparency = NumberSequence.new(1 - clamp(a))
	end, function()
		p:Destroy()
	end)
end

-- PARTICLES --------------------------------------------------------------------------------------------------

type Emit = {
	count: number,
	tex: number,
	grid: Enum.ParticleFlipbookLayout?,
	random: boolean?,
	fps: number?,
	color: ColorSequence,
	size: NumberSequence,
	trans: NumberSequence?,
	life: NumberRange,
	speed: NumberRange,
	spread: number?,
	accel: Vector3?,
	drag: number?,
	light: number?,
	bright: number?,
	orient: Enum.ParticleOrientation?,
	spin: NumberRange?,
	rot: NumberRange?,
	z: number?,
	box: Vector3?,
	shape: Enum.ParticleEmitterShape?,
}

local function emit(cf: CFrame, e: Emit)
	local scale = ctx.scale()
	local n = math.max(1, math.floor(e.count * scale + 0.5))
	local p = holder(e.box or Vector3.one * 0.2, cf, "particles")
	local pe = Instance.new("ParticleEmitter")
	pe.Rate = 0
	pe.Texture = img(e.tex)
	pe.Color = e.color
	pe.Size = e.size
	pe.Transparency = e.trans
		or NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.6, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
	pe.Lifetime = e.life
	pe.Speed = e.speed
	pe.SpreadAngle = Vector2.new(e.spread or 180, e.spread or 180)
	pe.Acceleration = e.accel or Vector3.zero
	pe.Drag = e.drag or 0
	pe.LightEmission = e.light or 0
	pe.Brightness = e.bright or 1
	pe.LightInfluence = 0
	pe.ZOffset = e.z or 0
	pe.Orientation = e.orient or Enum.ParticleOrientation.FacingCamera
	pe.Rotation = e.rot or NumberRange.new(0, 360)
	pe.RotSpeed = e.spin or NumberRange.new(0)
	pe.EmissionDirection = Enum.NormalId.Top
	if e.grid then
		pe.FlipbookLayout = e.grid
		pe.FlipbookMode = if e.random then Enum.ParticleFlipbookMode.Random else Enum.ParticleFlipbookMode.OneShot
		pe.FlipbookStartRandom = e.random == true
		pe.FlipbookFramerate = NumberRange.new(e.fps or 0)
	end
	if e.shape then
		pe.Shape = e.shape
		pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	end
	pe.Parent = p
	pe:Emit(n)
	Debris:AddItem(p, e.life.Max + 0.3)
end

local function seq(a: number, b: number): NumberSequence
	return NumberSequence.new(math.max(0, a), math.max(0, b))
end
local function cols(...: Color3): ColorSequence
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
-- a CFrame whose +Y is `dir` (ParticleEmitter EmissionDirection Top)
local function up(dir: Vector3?): CFrame
	local d = if dir and dir.Magnitude > 0.01 then dir.Unit else Vector3.yAxis
	if math.abs(d.Y) > 0.999 then
		return if d.Y > 0 then CFrame.identity else CFrame.Angles(math.pi, 0, 0)
	end
	return CFrame.fromMatrix(Vector3.zero, d:Cross(Vector3.yAxis).Unit, d)
end
-- the sample's spread (0..1.5, of a hemisphere) -> degrees
local function deg(spread: number): number
	return math.min(180, spread * 90)
end

-- the sample's ember burst (stretched snap sparks along their flight)
local function embers(at: Vector3, dir: Vector3?, n: number, o: { [string]: any })
	emit(CFrame.new(at) * up(dir), {
		count = n,
		tex = R.Tex.Ember,
		color = o.color,
		size = seq(o.s0 * U * 2, o.s1 * U * 2),
		trans = o.trans,
		life = NumberRange.new(o.life * 0.7, o.life * 1.3),
		speed = NumberRange.new(o.speed * U * 0.5, o.speed * U * 1.3),
		spread = deg(o.spread or 1),
		drag = o.drag,
		accel = Vector3.yAxis * (o.grav or 0) * U,
		light = R.SparkLight,
		bright = R.SparkBrightness,
		orient = if (o.stretch or 1) > 1.5 then Enum.ParticleOrientation.VelocityParallel else nil,
		rot = NumberRange.new(0),
	})
end

-- the sample's smoke burst (black, frames 1)
local function smoke(at: Vector3, dir: Vector3?, n: number, o: { [string]: any })
	emit(CFrame.new(at) * up(dir), {
		count = n,
		tex = R.Tex.Smoke,
		grid = Enum.ParticleFlipbookLayout.Grid4x4,
		fps = 16 / o.life,
		color = cols(R.Smoke),
		size = seq(o.s0 * U * 2, o.s1 * U * 2),
		trans = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1 - (o.a or 1)),
			NumberSequenceKeypoint.new(0.4, 1 - (o.a or 1)),
			NumberSequenceKeypoint.new(1, 1),
		}),
		life = NumberRange.new(o.life * 0.7, o.life * 1.3),
		speed = NumberRange.new(o.speed * U * 0.5, o.speed * U * 1.3),
		spread = deg(o.spread or 1),
		drag = o.drag,
		z = -1,
	})
end

-- FLAT BITS: dark core, sphere, rocks, light, post -------------------------------------------------------------

-- the sample's darkCore(): a black orb with the set colour's rim, swelling then shrinking away over `life`
local function darkCore(pos: Vector3, size: number, life: number)
	local ball = holder(Vector3.one, CFrame.new(pos), "meshes")
	ball.Shape = Enum.PartType.Ball
	ball.Transparency = 0
	ball.Material = Enum.Material.SmoothPlastic
	ball.Color = R.Black
	local bb = Instance.new("BillboardGui")
	bb.LightInfluence = 0
	bb.Brightness = R.RimBrightness
	bb.Adornee = ball
	bb.Parent = ball
	local rim = Instance.new("ImageLabel")
	rim.BackgroundTransparency = 1
	rim.Size = UDim2.fromScale(1, 1)
	rim.Image = img(R.Tex.CoreRim)
	rim.Parent = bb
	run(life, function(age)
		local k = age / life
		local r = size * R.CoreScale * (0.35 + 0.65 * eo(clamp(k * 2.2))) * U
		ball.Size = Vector3.new(r * 2, r * 2 * 0.8, r * 2)
		local a = clamp((1 - ei(k)) * 1.1)
		ball.Transparency = 1 - a
		bb.Size = UDim2.fromScale(r * 2 / 0.8, r * 2 / 0.8)
		rim.ImageTransparency = 1 - a
	end, function()
		ball:Destroy()
	end)
end

-- the sample's sphere(pos, r, col, a, core, hex, t, squash): a Neon ball, radius/alpha from fn(age)
local function sphere(pos: Vector3, color: Color3, squash: number, life: number, fn: (age: number) -> (number, number))
	local ball = holder(Vector3.one, CFrame.new(pos), "meshes")
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = color
	run(life, function(age)
		local r, a = fn(age)
		r *= U
		ball.Size = Vector3.new(r * 2, math.max(0.05, r * 2 * squash), r * 2)
		ball.Transparency = 1 - clamp(a * R.SphereAlpha)
	end, function()
		ball:Destroy()
	end)
end

type Chip = { part: BasePart, v: Vector3, spin: CFrame, floorY: number, born: number, life: number }
local chips: { Chip } = {}
local stepping = false
local function stepChips(dt: number)
	local now = os.clock()
	for i = #chips, 1, -1 do
		local c = chips[i]
		local age = now - c.born
		if age > c.life or not c.part.Parent then
			c.part:Destroy()
			table.remove(chips, i)
			continue
		end
		c.v += Vector3.new(0, -R.Gravity * dt, 0)
		local cf = c.part.CFrame * c.spin
		local pos = cf.Position + c.v * dt
		local half = c.part.Size.Y * 0.5
		if pos.Y < c.floorY + half then
			pos = Vector3.new(pos.X, c.floorY + half, pos.Z)
			c.v = Vector3.new(c.v.X * 0.4, math.abs(c.v.Y) * 0.25, c.v.Z * 0.4)
			c.spin = c.spin:Lerp(CFrame.identity, 0.5)
		end
		c.part.CFrame = cf.Rotation + pos
		local k = age / c.life
		if k > 0.8 then
			c.part.Transparency = (k - 0.8) / 0.2
		end
	end
end
-- the sample's rockBurst(): slate chips on a ballistic path, a red glow on each (glow)
local function rocks(floor: Vector3, n: number, speed: number, upv: number, size: number, life: number)
	if not stepping then
		stepping = true
		RunService.Heartbeat:Connect(stepChips)
	end
	local scale = ctx.scale()
	for _ = 1, math.max(1, math.floor(n * scale + 0.5)) do
		local th = rng:NextNumber(0, TAU)
		local sp = speed * (0.5 + 0.7 * rng:NextNumber()) * U
		local u = upv * (0.6 + 0.6 * rng:NextNumber()) * U
		local s = size * (0.5 + rng:NextNumber()) * U * 2
		local p = Instance.new("Part")
		p.Name = "WarriorRuneRock"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Slate
		p.Color = R.Rock
		p.Size = Vector3.new(s, s * rng:NextNumber(0.7, 1), s * rng:NextNumber(0.7, 1.1))
		p.CFrame = CFrame.new(floor + Vector3.yAxis * s) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
		local glow = Instance.new("SelectionBox") -- the glow on each chip (rockBurst glow: the set colour)
		glow.Adornee = p
		glow.Color3 = R.Main
		glow.LineThickness = 0.03
		glow.SurfaceTransparency = 0.75
		glow.SurfaceColor3 = R.Main
		glow.Transparency = 0.2
		glow.Parent = p
		p.Parent = dest("meshes")
		table.insert(chips, {
			part = p,
			v = Vector3.new(math.cos(th) * sp, u, math.sin(th) * sp),
			spin = CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.2, 0.2)),
			floorY = floor.Y,
			born = os.clock(),
			life = life,
		})
	end
end

local lightsLive = 0
local function light(at: Vector3, color: Color3, brightness: number, range: number, life: number)
	local _, lights = ctx.scale()
	if not lights or lightsLive >= R.MaxLights then
		return
	end
	lightsLive += 1
	local p = holder(Vector3.one * 0.2, CFrame.new(at), "post")
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Shadows = false
	l.Parent = p
	TweenService
		:Create(l, TweenInfo.new(life, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Brightness = 0 })
		:Play()
	task.delay(life + 0.1, function()
		lightsLive -= 1
		p:Destroy()
	end)
end

-- the post on this screen: contrast, brightness, saturation, a set-colour tint, fading out over `life`
local function post(o: { contrast: number?, tint: number?, bright: number?, sat: number?, life: number })
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "WarriorRunePost"
	cc.Contrast = o.contrast or 0
	cc.Brightness = o.bright or 0
	cc.Saturation = o.sat or 0
	cc.TintColor = Color3.new(1, 1, 1):Lerp(R.Main, o.tint or 0)
	cc.Enabled = shown("post")
	cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(o.life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Contrast = 0,
		Brightness = 0,
		Saturation = 0,
		TintColor = Color3.new(1, 1, 1),
	}):Play()
	Debris:AddItem(cc, o.life + 0.1)
end

-- the look's two inverted frames on a big hit (engine.js lookPost: 2 frames at 30 fps)
local function invert()
	local inv = R.Invert
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "WarriorRuneInvert"
	cc.Brightness = inv.Brightness
	cc.Contrast = inv.Contrast
	cc.Saturation = inv.Saturation
	cc.Enabled = shown("post")
	cc.Parent = Lighting
	Debris:AddItem(cc, inv.Frames / 30)
end

-- the sample's post.shake: a decaying camera jitter (sample units -> studs), this screen only
local shakeAmp, shakeUntil, shakeStart = 0, 0, 0
local shakeBound = false
local function shake(amount: number, seconds: number)
	if not shown("post") then
		return
	end
	local now = os.clock()
	if amount * U > shakeAmp * clamp((shakeUntil - now) / math.max(0.01, shakeUntil - shakeStart)) then
		shakeAmp, shakeStart, shakeUntil = amount * U, now, now + seconds
	end
	if shakeBound then
		return
	end
	shakeBound = true
	RunService:BindToRenderStep("WarriorRuneShake", Enum.RenderPriority.Camera.Value + 1, function()
		local t = os.clock()
		if t >= shakeUntil then
			return
		end
		local k = 1 - (t - shakeStart) / (shakeUntil - shakeStart)
		local s = shakeAmp * k * R.ShakeScale
		local cam = workspace.CurrentCamera
		if cam then
			cam.CFrame *= CFrame.new(math.sin(t * 91) * s, math.sin(t * 73 + 1) * s * 0.7, 0)
		end
	end)
end

-- TOON IMPACT VOLUMES (look 2) ---------------------------------------------------------------------------------

local meshes: { [string]: MeshPart } = {}
local meshTried = false
local function loadMeshes()
	if meshTried then
		return
	end
	meshTried = true
	for name, entry in R.Meshes do
		task.spawn(function()
			local ok, made = pcall(function()
				return (AssetService :: any):CreateMeshPartAsync(entry.Id, {
					CollisionFidelity = Enum.CollisionFidelity.Box,
					RenderFidelity = Enum.RenderFidelity.Precise,
				})
			end)
			if ok and made then
				meshes[name] = made
			else
				warn(`[WarriorRune] mesh {name} not made: {made}`)
			end
		end)
	end
end

local highlights = 0
local function volume(name: string, cf: CFrame, life: number, scale: (number) -> Vector3, erode: (number) -> number)
	local tpl = meshes[name]
	local entry = R.Meshes[name]
	if not tpl then
		return
	end
	local m = tpl:Clone()
	m.Anchored = true
	m.CanCollide = false
	m.CanQuery = false
	m.CanTouch = false
	m.CastShadow = false
	m.Material = Enum.Material.Neon
	m.Color = R.ToonMid
	m.Parent = dest("meshes")
	local hl: Highlight? = nil
	local _, _, extras = ctx.scale()
	if extras and highlights < R.MaxHighlights then
		highlights += 1
		local h = Instance.new("Highlight")
		h.Adornee = m
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.FillColor = R.Black
		h.FillTransparency = R.ToonCoreFill
		h.OutlineColor = R.ToonEdge
		h.OutlineTransparency = 0
		h.Parent = m
		hl = h
	end
	local base: Vector3 = entry.Size
	run(life, function(age)
		local s = scale(age) * U
		m.Size = Vector3.new(math.max(0.05, base.X * s.X), math.max(0.05, base.Y * s.Y), math.max(0.05, base.Z * s.Z))
		m.CFrame = cf * CFrame.new(0, m.Size.Y * entry.Lift, 0)
		local e = clamp(erode(age))
		m.Transparency = e
		if hl then
			hl.OutlineTransparency = e
			hl.FillTransparency = lerp(R.ToonCoreFill, 1, e)
		end
	end, function()
		m:Destroy()
		if hl then
			highlights -= 1
		end
	end)
end

-- toon.js impact(): crown + cup + jagged rings + speed spikes along `normal` (default up)
local function toonImpact(pos: Vector3, size: number, rings: number, normal: Vector3?, life: number?)
	local L = life or 1.0
	local q = CFrame.new(pos) * up(normal)
	local s = size
	volume("Crown", q, L, function(age)
		local k = age / L
		local g = eo(clamp(age / 0.16))
		return Vector3.new(
			s * (0.5 + 0.6 * g + 0.15 * k),
			s * (0.2 + 1.0 * g) * (1 - 0.25 * k),
			s * (0.5 + 0.6 * g + 0.15 * k)
		)
	end, function(age)
		return sm(0.25, 1, age / L)
	end)
	volume("Cup", q, L * 0.8, function(age)
		local g = eo(clamp(age / 0.1))
		return Vector3.new(s * (0.6 + 1.3 * g), s * (0.3 + 0.6 * g), s * (0.6 + 1.3 * g))
	end, function(age)
		return sm(0.15, 1, age / (L * 0.8))
	end)
	local n = if normal then normal.Unit else Vector3.yAxis
	for i = 0, rings - 1 do
		local RL = 0.55 + i * 0.15
		task.delay(i * 0.07, function()
			volume("Ring", (q + n * (0.05 + i * 0.25) * U) * CFrame.Angles(0, i * 1.3 + 3, 0), RL, function(age)
				local k = age / RL
				local w = s * (0.6 + (2.6 + i) * eo(k))
				return Vector3.new(w, s * (1.4 - k), w)
			end, function(age)
				return sm(0.3, 1, age / RL)
			end)
		end)
	end
	volume("Spikes", q, 0.42, function(age)
		local v = s * (0.6 + 2.6 * eo(age / 0.42))
		return Vector3.new(v, v, v)
	end, function(age)
		return sm(0.2, 1, age / 0.42)
	end)
end

-- BILLBOARDS: glow, stars ----------------------------------------------------------------------------------------

-- the sample's P.glow: a soft dot of `color`, size(age) units, alpha(age), on `adornee` (an attachment or part)
local function glowJob(
	adornee: Instance,
	color: Color3,
	life: number,
	fn: (age: number) -> (number, number),
	alive: (() -> boolean)?
)
	local bb = Instance.new("BillboardGui")
	bb.Name = "WarriorRuneGlow"
	bb.LightInfluence = 0
	bb.Brightness = R.GlowBrightness
	bb.AlwaysOnTop = false
	bb.Adornee = adornee
	bb.Parent = dest("sprites")
	local im = Instance.new("ImageLabel")
	im.BackgroundTransparency = 1
	im.Size = UDim2.fromScale(1, 1)
	im.Image = img(R.Tex.Ember)
	im.ImageColor3 = color
	im.Parent = bb
	run(life, function(age)
		local s, a = fn(age)
		bb.Size = UDim2.fromScale(s * U * 2, s * U * 2)
		im.ImageTransparency = 1 - clamp(a * R.GlowAlpha)
	end, function()
		bb:Destroy()
	end, function()
		return adornee.Parent ~= nil and (alive == nil or alive())
	end)
end

-- the stagger / stun stars: 3 purple twinkles turning over `model`'s head (sample: r .7, 4.4 up, t*5 + i*2.1)
local function stars(model: Instance?, seconds: number)
	local root = if model and model:IsA("Model")
		then model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
		else nil
	if not root or not root:IsA("BasePart") then
		return
	end
	local list: { { bb: BillboardGui, im: ImageLabel } } = {}
	for _ = 1, 3 do
		local bb = Instance.new("BillboardGui")
		bb.Name = "WarriorRuneStar"
		bb.Size = UDim2.fromScale(0.5 * U * 2, 0.5 * U * 2)
		bb.LightInfluence = 0
		bb.Brightness = R.GlowBrightness
		bb.Adornee = root
		bb.Parent = dest("sprites")
		local im = Instance.new("ImageLabel")
		im.BackgroundTransparency = 1
		im.Size = UDim2.fromScale(1, 1)
		im.Image = img(R.Tex.Star)
		im.ImageRectSize = Vector2.new(256, 256)
		im.ImageColor3 = R.Acc
		im.Parent = bb
		table.insert(list, { bb = bb, im = im })
	end
	run(seconds, function(age)
		local g = sm(0, 0.1, age) * (1 - sm(seconds - 0.3, seconds, age))
		for i, s in list do
			local an = age * 5 + (i - 1) * 2.1
			s.bb.StudsOffsetWorldSpace = Vector3.new(math.cos(an) * 0.7, R.StarsUp, math.sin(an) * 0.7) * U
			local frame = math.floor(((age * 1.2 + (i - 1) * 0.33) % 1) * 16)
			s.im.ImageRectOffset = Vector2.new((frame % 4) * 256, (frame // 4) * 256)
			s.im.ImageTransparency = 1 - g
		end
	end, function()
		for _, s in list do
			s.bb:Destroy()
		end
	end)
end

-- AFTERIMAGES ---------------------------------------------------------------------------------------------------

-- one snapshot of the hero's visible limbs and armour, Neon `color`, fading from alpha a0 over `life`
local function afterimage(character: Model, color: Color3, a0: number, life: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local ghosts: { BasePart } = {}
	for _, part in character:GetDescendants() do
		if #ghosts >= R.GhostParts then
			break
		end
		if
			part:IsA("BasePart")
			and part ~= root
			and part.Transparency < 0.9
			and part.Size.Magnitude > 0.3
			and part.Size.Magnitude < 12
			and not part:FindFirstAncestor("KitWeapon")
			and string.sub(part.Name, 1, 11) ~= "WarriorRune"
		then
			local g: BasePart
			if part:IsA("MeshPart") then
				g = part:Clone()
				g:ClearAllChildren()
			else
				local p = Instance.new("Part")
				p.Size = part.Size
				g = p
			end
			g.Name = "WarriorRuneGhost"
			g.Anchored = true
			g.CanCollide = false
			g.CanQuery = false
			g.CanTouch = false
			g.CastShadow = false
			g.Massless = true
			g.Material = Enum.Material.Neon
			g.Color = color
			g.CFrame = part.CFrame
			if g:IsA("MeshPart") then
				g.TextureID = ""
			end
			g.Transparency = 1 - a0
			g.Parent = dest("meshes")
			table.insert(ghosts, g)
		end
	end
	for _, g in ghosts do
		TweenService:Create(g, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Transparency = 1,
		}):Play()
		Debris:AddItem(g, life + 0.1)
	end
end

-- a run of afterimages: one every `every` s for `seconds`, each alpha a(i) (the sample: .12 * (1 - i/7))
local function afterimages(character: Model, seconds: number, every: number, a0: number)
	local n = math.floor(seconds / every)
	for i = 0, n - 1 do
		task.delay(i * every, function()
			if character.Parent then
				afterimage(character, R.Main, a0 * R.GhostAlpha, every * 6)
			end
		end)
	end
end

-- THE BLADE: swoosh trails ---------------------------------------------------------------------------------------

-- the sample's swoosh(): a wide red body trail (mid+.1d .. tip+.2w d) and a cyan edge trail (tip+.1w d .. tip+.24w d)
local function swoosh(character: Model, seconds: number, w: number)
	local mid, tip = ctx.blade(character)
	if not mid or not tip then
		return
	end
	local part = tip.Parent
	if not part or not part:IsA("BasePart") then
		return
	end
	local m, p = mid.Position, tip.Position -- (local to the blade part when both sit on it)
	if mid.Parent ~= part then
		m = part.CFrame:PointToObjectSpace(mid.WorldPosition)
	end
	local d = p - m
	local made: { Instance } = {}
	local function trail(a: Vector3, b: Vector3, tex: number, life: number, alpha: number)
		local a0 = Instance.new("Attachment")
		a0.Name = "WarriorRuneSwoosh"
		a0.Position = a
		a0.Parent = part
		local a1 = Instance.new("Attachment")
		a1.Name = "WarriorRuneSwoosh"
		a1.Position = b
		a1.Parent = part
		local t = Instance.new("Trail")
		t.Name = "WarriorRuneSwoosh"
		t.Attachment0 = a0
		t.Attachment1 = a1
		t.Texture = img(tex)
		t.TextureMode = Enum.TextureMode.Stretch
		t.Lifetime = life
		t.Transparency = NumberSequence.new(1 - alpha)
		t.LightEmission = R.BeamLight
		t.LightInfluence = 0
		t.Brightness = R.BeamBrightness
		t.FaceCamera = true
		t.MinLength = 0.05
		t.Enabled = shown("beams")
		t.Parent = part
		table.insert(made, a0)
		table.insert(made, a1)
		table.insert(made, t)
	end
	local S = R.Swoosh
	trail(m + d * 0.1, p + d * 0.2 * w, R.Tex.TrailRed, S.BodyLife, S.BodyAlpha)
	trail(p + d * 0.1 * w, p + d * 0.24 * w, R.Tex.TrailCyan, S.EdgeLife, S.EdgeAlpha)
	task.delay(seconds, function()
		for _, inst in made do
			if inst:IsA("Trail") then
				inst.Enabled = false
			end
		end
		task.wait(S.BodyLife + 0.1)
		for _, inst in made do
			inst:Destroy()
		end
	end)
end

-- RECIPES (warrior.js shared pieces, engine.js crunch) ---------------------------------------------------------

-- engine.js crunch(): white snap sparks, a black smoke kick, the dark core, a light, a contrast spike
local function crunch(pos: Vector3, pw: number, normal: Vector3?, local_: boolean)
	local pn = math.min(pw, 1)
	embers(pos, normal, math.round(8 * pn), {
		color = cols(Color3.new(1, 1, 1), R.Core),
		s0 = 0.14,
		s1 = 0.03,
		life = 0.14,
		speed = 20 * pw,
		drag = 7,
		spread = 1,
		stretch = 6,
	})
	smoke(
		pos,
		normal,
		math.round(6 * pn),
		{ s0 = 0.5 * pw, s1 = 1.4 * pw, life = 0.45, speed = 7 * pw, drag = 6, spread = 0.9 }
	)
	darkCore(pos, 1.2 * pw, 0.34 + 0.1 * pw)
	light(pos, R.Hot, R.LightBrightness * pw, 16 * pw * U * 0.5, 0.25)
	if local_ then
		post({ contrast = 0.3 * pw, life = 0.12 })
		shake(0.14 * pw, 0.25)
	end
end

-- warrior.js sparks(): red -> purple embers plus half as many cyan ones
local function sparks(pos: Vector3, n: number, dir: Vector3?, pw: number)
	embers(pos, dir, n, {
		color = cols(R.Main, R.Acc),
		s0 = 0.2,
		s1 = 0.05,
		life = 0.45,
		speed = 13 * pw,
		drag = 4,
		grav = -9,
		spread = 0.9,
		stretch = 3,
	})
	embers(pos, dir, math.round(n * 0.5), {
		color = cols(R.Hot),
		s0 = 0.16,
		s1 = 0.04,
		life = 0.35,
		speed = 9 * pw,
		drag = 4,
		grav = -6,
		spread = 1,
		stretch = 4,
	})
end

-- warrior.js pring(): a ring of particles flying out flat (2 of 3 red, 1 cyan) + one thin hot ring
local function pring(pos: Vector3, radius: number, n: number, normal: Vector3?, delay: number?)
	later(delay or 0, function()
		local nn = if normal then normal.Unit else Vector3.yAxis
		local tmp = if math.abs(nn.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
		local u = tmp:Cross(nn).Unit
		local w = nn:Cross(u)
		local count = math.max(6, math.floor(n * ctx.scale() + 0.5))
		local dots: { { bb: BillboardGui, im: ImageLabel, an: number } } = {}
		local anchor = holder(Vector3.one * 0.1, CFrame.new(pos), "sprites")
		for i = 0, count - 1 do
			local an = i / count * TAU
			local bb = Instance.new("BillboardGui")
			bb.LightInfluence = 0
			bb.Brightness = R.SparkBrightness
			bb.Adornee = anchor
			bb.Parent = anchor
			local im = Instance.new("ImageLabel")
			im.BackgroundTransparency = 1
			im.Size = UDim2.fromScale(1, 1)
			im.Image = img(R.Tex.Ember)
			im.ImageColor3 = if i % 3 ~= 0 then R.Main else R.Hot
			im.Parent = bb
			table.insert(dots, { bb = bb, im = im, an = an })
		end
		run(0.45, function(age)
			local k = eo(clamp(age / 0.45))
			for _, d in dots do
				local off = (u * math.cos(d.an) + w * math.sin(d.an)) * radius * k * U
				d.bb.StudsOffsetWorldSpace = off
				local s = 0.32 * (1 - k * 0.6) * U * 2
				d.bb.Size = UDim2.fromScale(s * 2.5, s)
				d.im.ImageTransparency = 1 - clamp(1.5 * (1 - k))
			end
		end, function()
			anchor:Destroy()
		end)
		decalJob("Ring", "Cyan", 0.45, if normal then normal else nil, function(age)
			local k = eo(clamp(age / 0.45))
			return pos, radius * k, 0.35 * (1 - k) * 1.25 * R.PringRingBoost, 0
		end)
	end)
end

-- warrior.js hit() + look 2 toonHits(): the blow on a target
-- at = the struck point (chest), toHero = flat direction from the target back to the attacker
local function hit(at: Vector3, dir: Vector3?, toHero: Vector3?, pw: number, big: boolean, local_: boolean)
	crunch(at, pw, dir, local_)
	darkCore(at, 0.9 * pw, 0.35)
	emit(CFrame.new(at), {
		count = 1,
		tex = R.Tex.Flash,
		grid = Enum.ParticleFlipbookLayout.Grid4x4,
		fps = 16 / 0.18,
		color = cols(R.Core),
		size = seq(1.1 * pw * U * 2, 2.2 * pw * U * 2),
		trans = seq(0.2, 1),
		life = NumberRange.new(0.18),
		speed = NumberRange.new(0),
		light = 1,
		bright = R.FlashBrightness,
	})
	sparks(at, math.round(12 * pw), dir or Vector3.new(1, 0.3, 0), pw)
	-- the red slash flipbook (0.3 s, 16 frames)
	emit(CFrame.new(at), {
		count = 1,
		tex = R.Tex.Slash,
		grid = Enum.ParticleFlipbookLayout.Grid4x4,
		fps = 16 / 0.3,
		color = cols(R.Main),
		size = seq(1.8 * pw * U * 2, 1.8 * pw * U * 2),
		trans = NumberSequence.new(0.2, 1),
		life = NumberRange.new(0.3),
		speed = NumberRange.new(0),
		light = R.SlashLight,
		bright = R.SlashBrightness,
		z = 1,
	})
	-- look 2: the toon impact (big on the ground under the target, small at the chest facing the hero)
	local th = toHero or Vector3.xAxis
	if big then
		toonImpact(ctx.ground(at) + Vector3.yAxis * 0.05, R.ToonBig, 2)
		if local_ then
			invert()
		end
	else
		toonImpact(at + th * 0.5 * U, R.ToonSmall, 1, th + Vector3.new(0, 0.35, 0), 0.5)
	end
	if local_ then
		post({ tint = 0.1 * pw, contrast = 0.1 * pw, life = 0.25 })
	end
end

-- PUBLIC API ---------------------------------------------------------------------------------------------------

function WarriorRune.init(c: Ctx)
	ctx = c
	loadMeshes()
	if RunService:IsStudio() then
		local function read()
			local v = ReplicatedStorage:GetAttribute(SOLO_ATTRIBUTE)
			solo = if type(v) == "string" and v ~= "" then v else nil
		end
		read()
		ReplicatedStorage:GetAttributeChangedSignal(SOLO_ATTRIBUTE):Connect(read)
	end
end

function WarriorRune.textureIds(): { number }
	local out = {}
	for _, v in R.Tex do
		table.insert(out, v)
	end
	return out
end

-- WN2: a Warrior blow landing on a target (every owned action but the combo)
function WarriorRune.hit(at: Vector3, attackerPos: Vector3?, pw: number, big: boolean, local_: boolean)
	local toHero = if attackerPos then flat(attackerPos - at) else Vector3.xAxis
	hit(at, -toHero + Vector3.new(0, 0.3, 0), toHero, pw, big, local_)
end

-- the windup (AttackStarted): the beats the sample plays before its hit time
function WarriorRune.windup(character: Model, root: BasePart, move: string, seconds: number)
	local _, tip = ctx.blade(character)
	local feet = ctx.ground(root.Position)
	if move == "WN4" then
		-- .1-.6: the cyan glow growing at the tip, a red ring at the feet shrinking 1.4 -> .8
		local s = math.max(0.15, seconds)
		if tip then
			glowJob(tip, R.Hot, s + 0.15, function(age)
				local k = sm(0, s, age)
				return 0.5 + 1.6 * k, 0.35 * k * 2
			end)
		end
		decalJob("Ring", "Red", s + 0.1, nil, function(age)
			local k = sm(0, s, age)
			return ctx.ground(root.Position), 1.4 - 0.6 * k, 0.7 * k * 1.25, 0
		end)
	elseif move == "WCRY" then
		-- .3-.55: black smoke at the sword point on the floor
		local at = if tip then ctx.ground(tip.WorldPosition) else feet
		smoke(
			at + Vector3.yAxis * 0.15 * U,
			Vector3.yAxis,
			10,
			{ s0 = 0.5, s1 = 1.4, life = 0.5, speed = 8, drag = 3, spread = 1.2, a = 0.8 }
		)
	elseif move == "WSKY" then
		-- .45-.6: takeoff smoke; .55-1.3: afterimages in the air; .75-1.5: the blade of light grows at the apex
		smoke(
			feet + Vector3.yAxis * 0.2 * U,
			Vector3.yAxis,
			14,
			{ s0 = 0.6, s1 = 1.8, life = 0.8, speed = 7, drag = 3, spread = 1.4, a = 0.8 }
		)
		afterimages(character, seconds, 0.04, 0.09 * 5)
		local mid, tip2 = ctx.blade(character)
		if mid and tip2 then
			local life = seconds * 0.65 + 0.35
			local t0 = seconds * 0.35
			task.delay(t0, function()
				local function grow(age: number): number
					local t = age + t0
					return sm(seconds * 0.35, seconds * 0.85, t) * (1 - sm(seconds + 0.05, seconds + 0.25, t))
				end
				local function ends(age: number): (Vector3, Vector3, number)
					local bl = grow(age)
					local m, p = mid.WorldPosition, tip2.WorldPosition
					local d = (p - m)
					d = if d.Magnitude > 0.01 then d.Unit else Vector3.yAxis
					return m, p + d * (1 + 3.5 * bl) * U, bl
				end
				beamJob(life, "Red", function(age)
					local s, e, bl = ends(age)
					return s, e, 0.9 * bl, 1.1 * bl
				end)
				beamJob(life, "Gold", function(age)
					local s, e, bl = ends(age)
					return s, e, 0.3 * bl, 1.5 * bl
				end)
				glowJob(tip2, R.Gold, life, function(age)
					local bl = grow(age)
					return 2.5 * bl, 0.4 * bl * 2
				end)
			end)
		end
	end
end

-- the strike (the clip's Hit marker / ActionState Active): the sample's beats from its hit time on
-- move = "WN3" (charged spin) | "Whirl" (the skill) | "WN4" | "Cut" (Rising Cut, Overhead) | "WCRY" | "WSKY"
function WarriorRune.strike(character: Model, root: BasePart, move: string, fit: number?)
	local local_ = ctx.isLocal(character)
	local feet = ctx.ground(root.Position)
	local f = flat(root.CFrame.LookVector)
	local M = R.Moves
	if move == "WN3" or move == "Whirl" then
		local spec = if move == "WN3" then M.Spin else M.Whirl
		local k = (fit or spec.Radius) / 3.6 -- the sample's enemies stand at 3.6: the rings follow the real reach
		swoosh(character, 0.55, 1.4)
		-- the whirl: a cyan ring at the waist (3.9) and a red one (3.4, w .2), for .55 s
		local waist = feet + Vector3.yAxis * 1.9 * U
		decalJob("Ring", "Cyan", 0.57, nil, function(age)
			return waist, 3.9 * k, 0.6 * (1 - sm(0.42, 0.57, age)) * 1.25, -age * 6
		end)
		decalJob("Ring", "Red", 0.57, nil, function(age)
			return waist + Vector3.yAxis * 0.1 * U, 3.4 * k, 0.9 * (1 - sm(0.42, 0.57, age)) * 1.25, age * 6
		end)
		pring(feet + Vector3.yAxis * 0.15 * U, 6 * k, 32, nil, 0.25)
		pring(feet + Vector3.yAxis * 0.15 * U, 4 * k, 22, nil, 0.33)
		task.delay(0.3, function()
			smoke(
				feet + Vector3.yAxis * 0.3 * U,
				Vector3.yAxis,
				18,
				{ s0 = 0.8, s1 = 2.2, life = 0.9, speed = 9, drag = 3, spread = 1.5, a = 0.7 }
			)
		end)
		if local_ then
			task.delay(0.6, function()
				shake(0.12, 0.25)
			end)
		end
	elseif move == "WN4" then
		swoosh(character, 0.4, 1)
		afterimages(character, 0.4, 0.03, 0.12 * 6)
		-- the streak: from where the dash starts to 1.5 ahead of him, fading over .4 s
		local start = root.Position * Vector3.new(1, 0, 1) + Vector3.yAxis * (feet.Y + 2.3 * U)
		local function tipAt(): Vector3
			return root.Position * Vector3.new(1, 0, 1) + Vector3.yAxis * (feet.Y + 2.3 * U) + f * 1.5 * U
		end
		beamJob(0.4, "Red", function(age)
			local sk = clamp(age / 0.4)
			return start, tipAt(), 1.3 * (1 - sk), 1.3 * (1 - sk)
		end)
		beamJob(0.4, "White", function(age)
			local sk = clamp(age / 0.4)
			return start + f * U, tipAt(), 0.3, 1.5 * (1 - sk)
		end)
		-- the skid: black smoke + cyan embers kicked back from his feet (.85-1.25)
		for i = 0, 7 do
			task.delay(0.25 + i * 0.05, function()
				if not root.Parent then
					return
				end
				local at = ctx.ground(root.Position)
				local back = -f + Vector3.yAxis
				smoke(
					at + Vector3.yAxis * 0.15 * U,
					back,
					3,
					{ s0 = 0.5, s1 = 1.4, life = 0.6, speed = 5, drag = 3, spread = 0.7, a = 0.7 }
				)
				embers(at - f * 0.5 * U + Vector3.yAxis * 0.1 * U, back, 2, {
					color = cols(R.Hot),
					s0 = 0.14,
					s1 = 0.04,
					life = 0.35,
					speed = 9,
					drag = 3,
					grav = -12,
					spread = 0.6,
					stretch = 3,
				})
			end)
		end
	elseif move == "Cut" then
		swoosh(character, 0.3, 1.2)
	elseif move == "WCRY" then
		local fit_ = (fit or M.Cry.Radius) / 7.5
		local head = feet + Vector3.yAxis * 4.6 * U
		-- 3 roar waves, .14 s apart: a red floor ring .5 -> 7.5, an air ring .4 -> 4.9 at the head, facing out
		for w = 0, 2 do
			ringJob(
				feet + Vector3.yAxis * 0.1 * U,
				0.5,
				7.5 * fit_,
				0.7,
				R.CryFloorAlpha,
				"Red",
				nil,
				w * 0.14,
				R.CryBrightness
			)
			ringJob(head, 0.4, 4.9, 0.7, 0.9, if w % 2 == 1 then "Cyan" else "Red", f, w * 0.14, R.CryBrightness)
		end
		crunch(feet + Vector3.yAxis * 2.8 * U, 0.8, Vector3.yAxis, local_)
		pring(feet + Vector3.yAxis * 0.2 * U, 6.5 * fit_, 36)
		if local_ then
			shake(0.2, 0.6)
			post({ tint = 0.2, contrast = 0.15, life = 0.6 })
		end
		WarriorRune.fury(character, M.Cry.FurySeconds)
	elseif move == "WSKY" then
		swoosh(character, 0.15, 2)
		local spec = M.Sky
		local g = feet + f * spec.Ahead * U
		task.delay(0, function()
			-- the landing on the ground (the sample's g = 1.6 ahead of the hero's x at the hit)
			pring(g + Vector3.yAxis * 0.2 * U, 7, 40)
			pring(g + Vector3.yAxis * 0.2 * U, 4.5, 28, nil, 0.08)
			decalJob("Crack", "Red", 1.75, nil, function(age)
				return g, 4.2, (sm(0, 0.05, age) * (1 - sm(1.15, 1.75, age))) * 1.6, 0.7
			end)
			rocks(g, 14, 7, 8, 0.35, 1.4)
			smoke(
				g + Vector3.yAxis * 0.3 * U,
				Vector3.yAxis,
				22,
				{ s0 = 1, s1 = 2.6, life = 1.1, speed = 10, drag = 3, spread = 1.5, a = 0.8 }
			)
			ringJob(g, 0.5, 8.5, 0.5, 0.8, "Cyan")
			sphere(g, R.Main, 0.35, 0.5, function(age)
				local k = clamp(age / 0.5)
				return 0.5 + 3.5 * eo(k), 0.7 * (1 - k)
			end)
			-- the sample's landing hit (1.5 pw, big) on the ground spot, then the post
			hit(g + Vector3.yAxis * 1.6 * U, Vector3.yAxis, -f, 1.5, true, local_)
			if local_ then
				shake(0.35, 0.5)
				post({ contrast = 0.4, tint = 0.25, life = 0.5 })
			end
		end)
	end
end

-- the fury after Battle Cry: rising red -> orange embers round him, a pulsing red aura, the blade glow
function WarriorRune.fury(character: Model, seconds: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local _, tip = ctx.blade(character)
	local n = math.floor(seconds / 0.1)
	for i = 0, n - 1 do
		task.delay(i * 0.1, function()
			if not root.Parent then
				return
			end
			local fury = sm(0, 0.25, i * 0.1) * (1 - sm(seconds - 0.6, seconds, i * 0.1))
			if fury <= 0.05 then
				return
			end
			embers(ctx.ground(root.Position) + Vector3.yAxis * 0.5 * U, Vector3.yAxis, 4, {
				color = cols(R.Main, R.Ember),
				s0 = 0.18,
				s1 = 0.05,
				life = 1.2,
				speed = 3,
				drag = 1,
				grav = 2,
				spread = 0.5,
			})
			if i % 3 == 0 then
				afterimage(character, R.Main, 0.06 * fury * R.AuraAlpha * (0.7 + 0.3 * math.sin(i * 1.2)), 0.35)
			end
		end)
	end
	if tip then
		glowJob(tip, R.Main, seconds, function(age)
			local fury = sm(0, 0.25, age) * (1 - sm(seconds - 0.6, seconds, age))
			return 0.9 * (1 + 0.5 * fury), 0.22 * 1.5 * fury
		end)
	end
end

-- a hit that leaves its target staggered (WN4) or stunned (WN6): the purple stars
function WarriorRune.stars(target: Instance?, seconds: number)
	stars(target, seconds)
end

-- WN3 held charge: drag sparks scraping off the floor at the tip, a red ring shrinking at the feet, the tip
-- glow, desaturation. Returns stop().
export type Held = { stop: () -> () }
function WarriorRune.charge(character: Model, root: BasePart, maxSeconds: number): Held
	local stopped: number? = nil
	local _, tip = ctx.blade(character)
	local local_ = ctx.isLocal(character)
	local cc: ColorCorrectionEffect? = nil
	if local_ then
		local c = Instance.new("ColorCorrectionEffect")
		c.Name = "WarriorRuneCharge"
		c.Enabled = shown("post")
		c.Parent = Lighting
		cc = c
	end
	local ring = decal("Ring", "Red", nil)
	local lastSpark = 0
	local t0 = os.clock()
	run(maxSeconds + 3, function(age)
		local ch = sm(0.1, maxSeconds, age)
		ring.set(ctx.ground(root.Position), 1.6 - 0.8 * ch, 0.8 * ch * 1.25, 0)
		if cc then
			cc.Saturation = -0.25 * ch
		end
		if tip and age - lastSpark >= 0.05 and age > 0.05 then
			lastSpark = age
			local tp = tip.WorldPosition
			local at = ctx.ground(tp) + Vector3.yAxis * 0.1 * U
			embers(at, Vector3.yAxis, 3, {
				color = cols(R.Hot, R.Main),
				s0 = 0.14,
				s1 = 0.04,
				life = 0.4,
				speed = 8,
				drag = 3,
				grav = -14,
				spread = 0.9,
				stretch = 3,
			})
		end
	end, function()
		ring.kill()
		if cc then
			cc:Destroy()
		end
	end, function()
		return stopped == nil and root.Parent ~= nil
	end)
	local function alive(): boolean
		return stopped == nil
	end
	if tip then
		glowJob(tip, R.Hot, maxSeconds + 3, function(age)
			local ch = sm(0.1, maxSeconds, age)
			return 0.6 + 1.4 * ch, 0.4 * ch * 2
		end, alive)
		-- the red glow on the floor under the tip (sample P.glow 1.2, main, .5)
		local spot = holder(Vector3.one * 0.1, CFrame.new(ctx.ground(tip.WorldPosition)), "sprites")
		glowJob(spot, R.Main, maxSeconds + 3, function(age)
			spot.CFrame = CFrame.new(ctx.ground(tip.WorldPosition) + Vector3.yAxis * 0.1 * U)
			return 1.2, 0.5 * sm(0.15, 0.3, age)
		end, alive)
		task.spawn(function()
			while stopped == nil and os.clock() - t0 < maxSeconds + 3 do
				task.wait(0.1)
			end
			spot:Destroy()
		end)
	end
	return {
		stop = function()
			if stopped then
				return
			end
			stopped = os.clock()
		end,
	}
end

-- WN5 guard held: the red glow along the blade. Returns stop().
function WarriorRune.guardHold(character: Model): Held
	-- the pick's held guard: the upright blade's edge lit cyan end to end (a crackling line past the tip), a cyan
	-- glow on the blade, a red glow at the hilt, and the weapon outlined cyan so it reads on a daylight stage
	local mid, tip = ctx.blade(character)
	local stopped: number? = nil
	if not mid or not tip then
		return { stop = function() end }
	end
	local part = tip.Parent
	local function fade(): number
		return if stopped then 1 - clamp((os.clock() - stopped) / 0.2) else 1
	end
	local function alive(): boolean
		return part ~= nil and part.Parent ~= nil and fade() > 0
	end
	local function ends(): (Vector3, Vector3)
		local m, t = mid.WorldPosition, tip.WorldPosition
		local d = t - m
		return m - d * 0.9, t + d * 0.35
	end
	local spot = Instance.new("Attachment")
	spot.Name = "WarriorRuneGuardGlow"
	local hilt = Instance.new("Attachment")
	hilt.Name = "WarriorRuneGuardHilt"
	if part and part:IsA("BasePart") then
		spot.Parent = part
		hilt.Parent = part
	end
	local function place()
		if spot.Parent then
			local h, t = ends()
			spot.WorldPosition = h:Lerp(t, 0.55)
			hilt.WorldPosition = h
		end
	end
	place()
	glowJob(spot, R.Hot, 3600, function(age)
		place()
		return 2.2, 0.45 * sm(0, 0.15, age) * fade()
	end, alive)
	glowJob(hilt, R.Main, 3600, function(age)
		return 1.1, 0.6 * sm(0, 0.15, age) * fade()
	end, alive)
	-- the edge line: a cyan beam, flickering like the pick's crackle
	local bp, b0, b1, beam = makeBeam(R.Tex.BeamCyan, 1)
	run(3600, function(age)
		local h, t = ends()
		b0.WorldPosition = h
		b1.WorldPosition = t
		local w = (0.22 + 0.06 * math.sin(age * 40)) * U
		beam.Width0 = w
		beam.Width1 = w * 0.4
		beam.Transparency =
			NumberSequence.new(1 - clamp((0.75 + 0.25 * math.sin(age * 23)) * sm(0, 0.12, age) * fade()))
	end, function()
		bp:Destroy()
	end, alive)
	-- the weapon outlined (one Highlight, only while held)
	local weapon = part and part:FindFirstAncestorWhichIsA("Model")
	local hl: Highlight? = nil
	if weapon and weapon ~= character then
		local h = Instance.new("Highlight")
		h.Name = "WarriorRuneGuardOutline"
		h.Adornee = weapon
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.FillColor = R.Hot
		h.FillTransparency = 0.75
		h.OutlineColor = R.Hot
		h.OutlineTransparency = 0
		h.Parent = dest("post")
		hl = h
	end
	return {
		stop = function()
			if stopped then
				return
			end
			stopped = os.clock()
			if hl then
				hl:Destroy()
			end
			task.delay(0.25, function()
				spot:Destroy() -- (the glow jobs end with their adornees gone)
				hilt:Destroy()
			end)
		end,
	}
end

-- WN5: a blow on his guard: crunch .6 at the blade, shards, the hex sigil and a ring toward the attacker, smoke at
-- his feet, the skid trail behind him
function WarriorRune.guarded(defender: Model, at: Vector3, toward: Vector3)
	local local_ = ctx.isLocal(defender)
	local root = defender:FindFirstChild("HumanoidRootPart")
	local mid, tip = ctx.blade(defender)
	local gp = if mid and tip then mid.WorldPosition:Lerp(tip.WorldPosition, 0.35) else at
	local t = flat(toward)
	crunch(gp, 0.6, t + Vector3.new(0, 0.2, 0), local_)
	emit(CFrame.new(gp) * up(t + Vector3.new(0, 0.3, 0)), {
		count = 10,
		tex = R.Tex.Shard,
		grid = Enum.ParticleFlipbookLayout.Grid4x4,
		random = true,
		color = cols(R.Hot, R.Main),
		size = seq(0.3 * U * 2, 0.1 * U * 2),
		life = NumberRange.new(0.42, 0.78),
		speed = NumberRange.new(4 * U, 10 * U),
		spread = 72,
		drag = 3,
		accel = Vector3.yAxis * -10 * U,
		light = R.SparkLight,
		bright = R.SparkBrightness,
		spin = NumberRange.new(-460, 460),
	})
	decalJob("Hex", "Cyan", 0.3, t, function(age)
		local k = clamp(age / 0.3)
		return gp + t * 0.25 * U, 0.7 + 1.3 * eo(k), 1.3 * (1 - k), 0
	end)
	decalJob("Ring", "Red", 0.3, t, function(age)
		local k = clamp(age / 0.3)
		return gp + t * 0.2 * U, 0.3 + 1.5 * eo(k), (1 - k) * 1.25, 0
	end)
	if root and root:IsA("BasePart") then
		local feet = ctx.ground(root.Position)
		smoke(
			feet + Vector3.yAxis * 0.15 * U,
			-t + Vector3.yAxis,
			5,
			{ s0 = 0.5, s1 = 1.4, life = 0.6, speed = 4, drag = 3, spread = 0.7, a = 0.7 }
		)
		-- the skid trail on the floor behind his feet (a red / purple strip, .35 alpha, fading by 1.7 s)
		local back = feet - t * 1.2 * U
		beamJob(1.7, "Red", function(age)
			local a = 0.35 * sm(0, 0.2, age) * (1 - sm(1.2, 1.7, age))
			return feet + Vector3.yAxis * 0.05, back + Vector3.yAxis * 0.05, 0.5, a * 2
		end)
	end
end

-- WN6: a perfect parry at `at` (between him and the attacker, chest/head height), facing `toward` the attacker
function WarriorRune.parry(parrier: Model, at: Vector3, toward: Vector3, attacker: Instance?)
	local local_ = ctx.isLocal(parrier) or ctx.isLocal(attacker)
	local t = flat(toward)
	decalJob("Ring", "White", 0.5, t, function(age)
		local k = clamp(age / 0.5)
		return at, 0.3 + 3.2 * eo(k), 1.4 * (1 - k) * 1.25, 0
	end)
	decalJob("Ring", "Red", 0.5, t, function(age)
		local k = clamp(age / 0.5)
		return at + t * 0.02, 0.3 + 2.4 * eo(k), 1.2 * (1 - k) * 1.25, 0
	end)
	sphere(at, R.Core, 1, 0.5, function(age)
		local k = clamp(age / 0.5)
		return 0.4 + 0.8 * eo(k), 1 - k
	end)
	crunch(at, 1, t + Vector3.new(0, 0.5, 0), local_)
	sparks(at, 22, t + Vector3.new(0, 0.6, 0), 1.2)
	pring(at, 2.8, 24, t, 0.02)
	light(at, R.Core, R.LightBrightness * 1.3, 14, 0.3)
	if local_ then
		-- a bright flash (.14 s, sat .3), then desaturation recovering over .46 s
		post({ bright = 0.2, sat = -0.7, life = 0.14 })
		task.delay(0.14, function()
			post({ sat = -0.5, life = 0.46 })
		end)
		shake(0.14, 0.3)
	end
	task.delay(0.2, function()
		stars(attacker, 1.5)
	end)
end

return WarriorRune
