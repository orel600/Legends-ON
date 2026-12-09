--!strict
-- The Tank's picked moves, rebuilt 1:1 from the approved sample (Orel 12-04: TN1-TN8 style C "rune", Neon Toon
-- look 2, void set colour; source art/vfx/class-preview-3d tank.js + engine.js + toon.js on branch
-- claude/project-thread-ot3xmq, recorded in assets/fx/TN). Every layer of the sample's style-C recipe is a real
-- Roblox system here instead of a camera-facing recording:
--   rune circles and shock rings  flat SurfaceGui decals on the floor (or facing the blow), the sample's own art
--                                 redrawn at 4x with the Neon Toon bands baked in (black core, set colour, white-hot
--                                 edge); fade = a 2x2 sheet of band levels swapped as the layer fades
--   light pillars, beams, trails  Beams / Trails with banded strip textures
--   the black core                a black Ball with a painted glowing rim (billboard)
--   glyphs, flash, smoke, sparks  ParticleEmitter:Emit with the sample's masks
--   toon impact volumes           the sample's crown, cup, jagged ring and spikes as meshes (toon.js geometry)
--   rocks                         anchored chips thrown on a ballistic path
--   post                          contrast punch, a tint, the look's two inverted frames on big hits, a point light
-- Timings, sizes and alphas are the sample's (1 sample unit = Unit studs). Client only, cosmetic.
-- Move sheets and the frame-by-frame comparison: art/char/tank/vfx/move-sheets.md.

local AssetService = game:GetService("AssetService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Cfg = require(ReplicatedStorage.Shared.Config.TankFXConfig)

local R = Cfg.Rune
local TankRune = {}

export type Ctx = {
	folder: () -> Folder,
	ground: (Vector3) -> Vector3,
	scale: () -> (number, boolean, boolean),
}
local ctx: Ctx = nil :: any

local U: number = R.Unit -- studs per sample unit
local rng = Random.new()
local TAU = math.pi * 2

-- Studio film only: ReplicatedStorage attribute "TankFXSolo" = "particles" | "sprites" | "beams" | "meshes" |
-- "post" shows that one system alone (the layer breakdown film). Unset (always, outside Studio): everything shows.
local solo: string? = nil
local function shown(kind: string): boolean
	return solo == nil or solo == kind
end

local function clamp(x: number): number
	return math.clamp(x, 0, 1)
end
local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end
local function eo(k: number): number -- ease out (cubic)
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

-- FRAME CLOCK ------------------------------------------------------------------------------------------------
-- Each layer is a function of its age, called every frame like the sample's fx(t): return false when done.
type Job = { t0: number, life: number, step: (age: number) -> (), done: () -> () }
local jobs: { Job } = {}
local running = false

local function run(life: number, step: (age: number) -> (), done: (() -> ())?)
	table.insert(jobs, { t0 = os.clock(), life = life, step = step, done = done or function() end })
	if running then
		return
	end
	running = true
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for i = #jobs, 1, -1 do
			local j = jobs[i]
			local age = now - j.t0
			if age > j.life then
				table.remove(jobs, i)
				pcall(j.done)
			else
				local ok, err = pcall(j.step, age)
				if not ok then
					warn("[TankRune] " .. tostring(err))
					table.remove(jobs, i)
					pcall(j.done)
				end
			end
		end
	end)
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

local lastSfx: { [string]: number } = {}

-- LAYER SOUNDS (Cfg.Rune.Sfx): one take at random, a little pitch jitter, at the layer (or on `parent`, which it
-- follows). gain scales the layer's Volume (the hit's power). Loops return their Sound; stop() it to end it.
local function sfx(key: string, at: Vector3, gain: number?, pitch: number?, parent: Instance?, from: number?): Sound?
	local spec = R.Sfx[key]
	if not spec then
		return nil
	end
	-- one play per key per instant: a slam that strikes three enemies sounds its layers once, not three times
	local now = os.clock()
	if not spec.Loop and now - (lastSfx[key] or 0) < R.SfxDedupe then
		return nil
	end
	lastSfx[key] = now
	local host: Instance = parent or holder(Vector3.one * 0.1, CFrame.new(at))
	local snd = Instance.new("Sound")
	snd.Name = "TankRune" .. key
	snd.SoundId = `rbxassetid://{spec.Ids[rng:NextInteger(1, #spec.Ids)]}`
	snd.Volume = spec.Volume * (gain or 1)
	snd.PlaybackSpeed = (pitch or 1) * (1 + rng:NextNumber(-R.PitchJitter, R.PitchJitter))
	snd.RollOffMaxDistance = R.SfxRange
	snd.Looped = spec.Loop == true
	snd.TimePosition = from or spec.From or 0
	snd.Parent = host
	snd:Play()
	if not snd.Looped then
		Debris:AddItem(if parent then snd else host, 6)
	end
	return snd
end

-- BANDED DECALS (rune circles, rings) ------------------------------------------------------------------------

type Decal = { set: (pos: Vector3, radius: number, a: number, rot: number) -> (), kill: () -> () }

-- kind = "Circle" | "Ring"; col = "Main" | "Acc"; facing = nil (flat on the floor) or the normal it faces.
-- reveal (circles drawn glyph by glyph): a wipe 0..1 across the circle.
local function decal(kind: string, col: string, facing: Vector3?, revealing: boolean?): Decal
	local tex = R.Tex[kind .. col]
	local levels: { number } = R.Levels[kind]
	local p = holder(Vector3.new(1, 0.02, 1), CFrame.identity)
	local labels: { ImageLabel } = {}
	local grads: { UIGradient } = {}
	local faces = if facing then { Enum.NormalId.Top, Enum.NormalId.Bottom } else { Enum.NormalId.Top }
	for _, face in faces do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.Enabled = shown("sprites")
		gui.LightInfluence = 0
		gui.Brightness = R.DecalBrightness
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
		if revealing then
			local g = Instance.new("UIGradient")
			g.Parent = label
			table.insert(grads, g)
		end
	end
	local cell = -1
	return {
		set = function(pos: Vector3, radius: number, a: number, rot: number, reveal: number?)
			if a <= 0.01 or radius <= 0.01 then
				for _, l in labels do
					l.ImageTransparency = 1
				end
				return
			end
			local w = radius * 2 * U
			p.Size = Vector3.new(w, 0.02, w)
			local lift = Vector3.yAxis * R.FloorLift
			if facing then
				-- the part's Top face looks along `facing`
				local n = facing.Unit
				local up = if math.abs(n.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
				p.CFrame = CFrame.fromMatrix(pos, n:Cross(up).Unit, n)
			else
				p.CFrame = CFrame.new(pos + lift)
			end
			-- pick the band level: the nearest cell, faded below the last one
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
			if reveal then
				local k = math.clamp(reveal, 0.001, 0.999)
				for _, g in grads do
					g.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0),
						NumberSequenceKeypoint.new(k, 0),
						NumberSequenceKeypoint.new(math.min(0.999, k + 0.001), 1),
						NumberSequenceKeypoint.new(1, 1),
					})
				end
			end
		end,
		kill = function()
			p:Destroy()
		end,
	} :: any
end

-- a decal that runs by itself: fn(age) -> pos, radius, a, rot (and reveal)
local function decalJob(
	kind: string,
	col: string,
	life: number,
	facing: Vector3?,
	fn: (age: number) -> (Vector3, number, number, number, number?),
	revealing: boolean?
)
	local d = decal(kind, col, facing, revealing)
	run(life, function(age)
		local pos, radius, a, rot, rev = fn(age);
		(d.set :: any)(pos, radius, a, rot, rev)
	end, d.kill)
end

-- the sample's ring(): a thin shock ring growing flat (or facing `normal`) with the look's bands
local function ringJob(
	pos: Vector3,
	from: number,
	to: number,
	life: number,
	a0: number,
	col: string,
	normal: Vector3?,
	delay: number?
)
	local start = function()
		decalJob("Ring", col, life, normal, function(age)
			local k = clamp(age / life)
			return pos, lerp(from, to, eo(k)), a0 * 1.25 * (1 - k), 0
		end)
	end
	if delay and delay > 0 then
		task.delay(delay, start)
	else
		start()
	end
end

-- BEAMS, PILLARS, TRAILS -------------------------------------------------------------------------------------

local function beamParts(p0: Vector3, p1: Vector3): (Part, Attachment, Attachment)
	local a = holder(Vector3.one * 0.1, CFrame.new(p0))
	local a0 = Instance.new("Attachment")
	a0.Parent = a
	local a1 = Instance.new("Attachment")
	a1.WorldPosition = p1
	a1.Parent = a
	a1.WorldPosition = p1
	return a, a0, a1
end

local function makeBeam(a0: Attachment, a1: Attachment, tex: number, width: number): Beam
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
	b.Enabled = shown("beams")
	b.Parent = a0.Parent
	return b
end

-- the sample's beam(p0, p1, w, col, a): a flat banded bar between two points, a(age) its alpha
local function beamJob(life: number, col: string, w: number, fn: (age: number) -> (Vector3, Vector3, number))
	local p, a0, a1 = beamParts(Vector3.zero, Vector3.zero)
	local b = makeBeam(a0, a1, R.Tex["Beam" .. col], w * U)
	run(life, function(age)
		local s, e, a = fn(age)
		p.CFrame = CFrame.new(s)
		a0.WorldPosition = s
		a1.WorldPosition = e
		b.Transparency = NumberSequence.new(1 - clamp(a))
	end, function()
		p:Destroy()
	end)
end

-- the sample's pillar(pos, r, h, col, a): a light column standing on the floor
local function pillarJob(life: number, col: string, fn: (age: number) -> (Vector3, number, number, number))
	local p, a0, a1 = beamParts(Vector3.zero, Vector3.zero)
	local b = makeBeam(a0, a1, R.Tex["Pillar" .. col], 1)
	run(life, function(age)
		local pos, r, h, a = fn(age)
		p.CFrame = CFrame.new(pos)
		a0.WorldPosition = pos
		a1.WorldPosition = pos + Vector3.yAxis * math.max(0.05, h * U)
		b.Width0 = r * 2 * U
		b.Width1 = r * 2 * U * 0.8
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
	if not shown("particles") then
		return
	end
	local scale = ctx.scale()
	local n = math.max(1, math.floor(e.count * scale + 0.5))
	local p = holder(e.box or Vector3.one * 0.2, cf)
	local pe = Instance.new("ParticleEmitter")
	pe.Rate = 0
	pe.Texture = img(e.tex)
	pe.Color = e.color
	pe.Size = e.size
	pe.Transparency = e.trans
		or NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.7, 0.1),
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

local function up(dir: Vector3?): CFrame
	local d = if dir and dir.Magnitude > 0.01 then dir.Unit else Vector3.yAxis
	if math.abs(d.Y) > 0.999 then
		return if d.Y > 0 then CFrame.identity else CFrame.Angles(math.pi, 0, 0)
	end
	return CFrame.fromMatrix(Vector3.zero, d:Cross(Vector3.yAxis).Unit, d)
end

-- glyphs ('rune' particles): the sample's 16 glyphs, flat purple in the look (core -> the set hue)
local function glyphs(
	at: Vector3,
	dir: Vector3?,
	n: number,
	speed: number,
	spread: number,
	life: number,
	s0: number,
	s1: number,
	drag: number?,
	grav: number?
)
	emit(CFrame.new(at) * up(dir), {
		count = n,
		tex = R.Tex.Glyphs,
		grid = Enum.ParticleFlipbookLayout.Grid4x4,
		random = true,
		color = cols(R.Core, R.Main),
		size = seq(s0 * U, s1 * U),
		trans = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.6),
			NumberSequenceKeypoint.new(0.1, 0),
			NumberSequenceKeypoint.new(0.75, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		life = NumberRange.new(life * 0.8, life),
		speed = NumberRange.new(speed * U * 0.5, speed * U * 1.2),
		spread = spread,
		drag = drag,
		accel = Vector3.yAxis * (grav or 0) * U,
		light = R.GlyphLight,
		bright = R.GlyphBrightness,
		rot = NumberRange.new(-20, 20),
	})
end

-- FLAT BITS: the dark core, rocks, the light, post --------------------------------------------------------------

-- the sample's darkCore(): a black orb with a glowing rim, swelling then shrinking away over `life`
local function darkCore(pos: Vector3, size: number, life: number, delay: number?)
	local function go()
		local ball = holder(Vector3.one, CFrame.new(pos))
		ball.Shape = Enum.PartType.Ball
		ball.Transparency = 0
		ball.Material = Enum.Material.SmoothPlastic
		ball.Color = R.Black
		ball.LocalTransparencyModifier = if shown("meshes") then 0 else 1
		local bb = Instance.new("BillboardGui")
		bb.Enabled = shown("meshes")
		bb.LightInfluence = 0
		bb.Brightness = R.RimBrightness
		bb.Parent = ball
		bb.Adornee = ball
		local rim = Instance.new("ImageLabel")
		rim.BackgroundTransparency = 1
		rim.Size = UDim2.fromScale(1, 1)
		rim.Image = img(R.Tex.CoreRim)
		rim.Parent = bb
		run(life, function(age)
			local k = age / life
			local r = size * (0.35 + 0.65 * eo(clamp(k * 2.2))) * U
			ball.Size = Vector3.new(r * 2, r * 2 * 0.8, r * 2)
			local a = clamp((1 - ei(k)) * 1.1)
			ball.Transparency = 1 - a
			bb.Size = UDim2.fromScale(r * 2 / 0.8, r * 2 / 0.8)
			rim.ImageTransparency = 1 - a
		end, function()
			ball:Destroy()
		end)
	end
	if delay and delay > 0 then
		task.delay(delay, go)
	else
		go()
	end
end

-- the impact's vertical shell (sample sphere(), squash .45): a soft glowing dome swelling out
local function shell(pos: Vector3, to: number, life: number, a0: number)
	local ball = holder(Vector3.one, CFrame.new(pos))
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = R.Main
	ball.LocalTransparencyModifier = if shown("meshes") then 0 else 1
	run(life, function(age)
		local k = clamp(age / life)
		-- the recording's dome: swells in .2 s, holds, cools from the set colour to the accent as it fades
		local r = lerp(0.6, to, eo(clamp(k * 4))) * U
		ball.Size = Vector3.new(r * 2, r * 2 * R.ShellSquash, r * 2)
		-- lavender at the swell (set colour lifted toward the core), cooling early to the cyan accent and
		-- holding it, as the pick's dome does
		ball.Color = R.Main:Lerp(R.Core, 0.45):Lerp(R.Acc:Lerp(R.Main, 0.35), sm(0.25, 0.6, k))
		ball.Transparency = 1 - a0 * R.ShellAlpha * (1 - sm(0.5, 1, k))
	end, function()
		ball:Destroy()
	end)
end

-- rocks thrown on a ballistic path (anchored, moved here)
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
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Slate
		p.LocalTransparencyModifier = if shown("meshes") then 0 else 1
		p.Color = R.Rock
		p.Size = Vector3.new(s, s * rng:NextNumber(0.7, 1), s * rng:NextNumber(0.7, 1.1))
		p.CFrame = CFrame.new(floor + Vector3.yAxis * s) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
		p.Parent = ctx.folder()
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

local function light(at: Vector3, brightness: number, range: number, life: number)
	local _, lights = ctx.scale()
	if not lights or not shown("post") then
		return
	end
	local p = holder(Vector3.one * 0.2, CFrame.new(at))
	local l = Instance.new("PointLight")
	l.Color = R.Core
	l.Brightness = brightness
	l.Range = range
	l.Shadows = false
	l.Parent = p
	TweenService
		:Create(l, TweenInfo.new(life, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Brightness = 0 })
		:Play()
	Debris:AddItem(p, life + 0.1)
end

-- the post punch on this screen: contrast up, a set-colour tint, fading over `life`
local function post(contrast: number, tint: number, bright: number, life: number)
	if not shown("post") then
		return
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "TankRunePost"
	cc.Contrast = contrast
	cc.Brightness = bright
	cc.TintColor = Color3.new(1, 1, 1):Lerp(R.Main, tint)
	cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(life, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Contrast = 0,
		Brightness = 0,
		TintColor = Color3.new(1, 1, 1),
	}):Play()
	Debris:AddItem(cc, life + 0.1)
end

-- the look's two inverted frames on a big hit (engine.js lookPost: 2 frames at 30 fps)
local function invert()
	if not shown("post") then
		return
	end
	local inv = R.Invert
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "TankRuneInvert"
	cc.Brightness = inv.Brightness
	cc.Contrast = inv.Contrast
	cc.Saturation = inv.Saturation
	cc.Parent = Lighting
	Debris:AddItem(cc, inv.Frames / 30)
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
				warn(`[TankRune] mesh {name} not made: {made}`)
			end
		end)
	end
end

local highlights = 0
-- one cel volume: `name` mesh at `cf`, scale(age) -> Vector3 in sample units, erode(age) -> 0..1, for `life`
local function volume(name: string, cf: CFrame, life: number, scale: (number) -> Vector3, erode: (number) -> number)
	local tpl = meshes[name]
	local entry = R.Meshes[name]
	if not tpl or not shown("meshes") then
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
	m.Parent = ctx.folder()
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
		-- the mesh's pivot is its box centre: keep its base on `cf`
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

-- toon.js impact(): crown + cup + 1-2 jagged rings + speed spikes along `normal` (default up)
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

-- RECIPES (tank.js impact(), smallHit(), markAbove(), the moves' fx) ------------------------------------------

-- impact(t, t0, pos, 'C', pw, seed, {radius}): the shared big-hit recipe, style C, Neon Toon look
local function impact(pos: Vector3, pw: number, radius: number, local_: boolean)
	local floor = ctx.ground(pos)
	local Rr = radius * pw
	local pn = math.min(pw, 1)
	local ka = 0.55
	-- the layers' sounds (UNDER the picked TN clip), louder and lower on the bigger hits
	local sg = math.clamp(0.55 + 0.35 * pw, 0.7, 1.25)
	local sp = math.clamp(1.12 - 0.1 * pw, 0.9, 1.06)
	sfx("Stamp", floor, sg, sp)
	sfx("Core", floor, sg, sp)
	task.delay(0.02, function()
		sfx("Dome", floor, sg, sp)
	end)
	task.delay(0.05, function()
		sfx("Pillar", floor, sg, sp)
		sfx("Glyphs", floor, sg * 0.8)
	end)
	if local_ then
		sfx("Invert", floor, 1)
	end
	sfx("Ring", floor, sg, sp) -- the two shock rings
	sfx("Beam", floor, sg * 0.8, sp) -- the cross beams and the X
	sfx("Sparks", floor, sg) -- the spark burst
	sfx("Rocks", floor, sg * pn, sp) -- the rocks
	sfx("Crown", floor, sg * 0.8, sp) -- the toon crown out of the floor
	task.delay(0.3, function()
		sfx("Glyphs", floor, sg * 0.5, 1.08) -- the late glyphs
	end)
	task.delay(0.35, function()
		sfx("Smoke", floor, sg, sp) -- the drifting smoke, the dark cores fading
	end)
	-- flash flipbook (acc) + light
	emit(CFrame.new(floor + Vector3.yAxis * 0.4 * U), {
		count = 1,
		tex = R.Tex.Flash,
		grid = Enum.ParticleFlipbookLayout.Grid4x4,
		fps = 16 / 0.32,
		color = cols(R.Acc),
		size = seq(1.8 * pw * U * 2, 2.8 * pw * U * 2),
		trans = seq(0.45, 1),
		life = NumberRange.new(0.32),
		speed = NumberRange.new(0),
		light = 1,
		bright = R.FlashBrightness,
	})
	light(floor + Vector3.yAxis * 1.2 * U, R.LightBrightness * pw, Rr * U * 1.3, 0.35)
	-- shock rings (acc then main, later and wider)
	ringJob(floor, 0.5, Rr, 0.45, 1.4 * ka, "Acc")
	ringJob(floor, 0.3, Rr * 1.25, 0.7, 0.8 * ka, "Main", nil, 0.06)
	-- the flare (a bar across, a column up)
	beamJob(0.35, "Acc", 0.9 * pw, function(age)
		local fk = clamp(age / 0.35)
		return floor + Vector3.new(-Rr * 1.1 * eo(fk), 1, 0) * U,
			floor + Vector3.new(Rr * 1.1 * eo(fk), 1, 0) * U,
			0.9 * (1 - fk)
	end)
	beamJob(0.35, "Main", 0.7 * pw, function(age)
		local fk = clamp(age / 0.35)
		return floor + Vector3.yAxis * 0.2 * U, floor + Vector3.yAxis * (1 + 6 * pw * eo(fk)) * U, 0.9 * (1 - fk)
	end)
	-- the vertical shell
	task.delay(0.02, function()
		shell(floor, Rr * R.ShellRadius, R.ShellLife, 1)
	end)
	-- white-hot snap sparks, the crunch
	emit(CFrame.new(floor + Vector3.yAxis * 0.5 * U), {
		count = math.round(10 * pn) + math.round(8 * pn),
		tex = R.Tex.Ember,
		color = cols(Color3.new(1, 1, 1), R.Hot),
		size = seq(0.3 * U, 0.06 * U),
		life = NumberRange.new(0.16, 0.35),
		speed = NumberRange.new(14 * pw * U, 24 * pw * U),
		spread = 80,
		drag = 5,
		accel = Vector3.new(0, -6 * U, 0),
		light = 1,
		bright = 3,
		orient = Enum.ParticleOrientation.VelocityParallel,
		rot = NumberRange.new(0),
	})
	-- black smoke burst + the dark cores
	emit(CFrame.new(floor + Vector3.yAxis * 0.7 * U), {
		count = math.round(10 * pn),
		tex = R.Tex.Smoke,
		grid = Enum.ParticleFlipbookLayout.Grid4x4,
		fps = 16 / 0.6,
		color = cols(R.Smoke),
		size = seq(0.9 * pw * U * 2, 2.2 * pw * U * 2),
		trans = seq(0, 1),
		life = NumberRange.new(0.6),
		speed = NumberRange.new(5 * pw * U, 10 * pw * U),
		spread = 80,
		drag = 5,
		z = -1,
	})
	darkCore(floor + Vector3.yAxis * 0.9 * U, 1.6 * pw * R.CoreScale, 0.5)
	darkCore(floor + Vector3.yAxis * 0.15 * U, 2.4 * pw * R.CoreScale, 0.7 * R.CoreHold, 0.04)
	-- the thin white-hot streaks standing round the hit (the recording's ring of light lines)
	for _ = 1, R.Streaks.Count do
		local an = rng:NextNumber(0, TAU)
		local d = Rr * rng:NextNumber(0.25, 0.8) * U
		local base = floor + Vector3.new(math.cos(an) * d, 0, math.sin(an) * d)
		local h = rng:NextNumber(R.Streaks.Min, R.Streaks.Max) * math.min(pw, 1.4)
		local life = R.Streaks.Life * rng:NextNumber(0.7, 1)
		task.delay(rng:NextNumber(0, 0.12), function()
			pillarJob(life, "Acc", function(age)
				local kk = clamp(age / life)
				return base, R.Streaks.Width, h * eo(clamp(kk * 5)), (1 - kk) * 1.2
			end)
		end)
	end
	rocks(floor, 8 * pn + 6 * pn, 7 * pw, 6 * pw, 0.2 * pw + 0.08, 1.3)
	-- the stamped rune circle (shrinking from 1.35R to .8R as it lands), its inner acc circle turning back
	decalJob("Circle", "Main", 2.2, nil, function(age)
		local ks = clamp(age / 0.2)
		return floor, Rr * lerp(1.35, 0.8, eo(ks)), (0.7 + 0.8 * (1 - ks)) * (1 - sm(1, 2.2, age)), age * 0.6
	end)
	decalJob("Circle", "Acc", 1.8, nil, function(age)
		local ks = clamp(age / 0.2)
		return floor + Vector3.yAxis * 0.01, Rr * 0.5, (0.8 + (1 - ks)) * (1 - sm(0.8, 1.8, age)), -age * 1.6
	end)
	-- the light pillar rising from the hit
	task.delay(0.05, function()
		pillarJob(0.9, "Main", function(age)
			local kp = clamp(age / 0.9)
			return floor, 0.9 * pw, 9 * pw * eo(clamp(kp * 3)), (1 - kp) * 0.65
		end)
		pillarJob(0.9, "Acc", function(age)
			local kp = clamp(age / 0.9)
			return floor, 0.3 * pw, 12 * pw * eo(clamp(kp * 3)), (1 - kp) * 0.45
		end)
	end)
	-- glyphs shot up, then 6 orbiting up and away
	task.delay(0.05, function()
		glyphs(floor + Vector3.yAxis * 0.4 * U, Vector3.yAxis, math.round(12 * pn), 5 * pw, 20, 1.3, 0.7, 0.4, 1.2)
	end)
	for i = 0, 5 do
		local g = holder(Vector3.one * 0.1, CFrame.new(floor))
		local bb = Instance.new("BillboardGui")
		bb.Enabled = shown("sprites")
		bb.Size = UDim2.fromScale(0.7 * U * 2, 0.7 * U * 2)
		bb.LightInfluence = 0
		bb.Brightness = R.GlyphBrightness
		bb.Parent = g
		local im = Instance.new("ImageLabel")
		im.BackgroundTransparency = 1
		im.Size = UDim2.fromScale(1, 1)
		im.Image = img(R.Tex.GlyphsBand)
		im.ImageRectSize = Vector2.new(256, 256)
		local cell = (i * 2) % 16
		im.ImageRectOffset = Vector2.new((cell % 4) * 256, (cell // 4) * 256)
		im.Parent = bb
		run(1.6, function(age)
			local an = i / 6 * TAU + age * 2.2
			local rr = Rr * 0.75 * U
			g.CFrame = CFrame.new(floor + Vector3.new(math.cos(an) * rr, (0.5 + age * 1.6) * U, math.sin(an) * rr))
			im.ImageTransparency = 1 - (1 - age / 1.6) * sm(0, 0.1, age)
		end, function()
			g:Destroy()
		end)
	end
	-- the X of light across the hit
	beamJob(0.3, "Acc", 1.1, function(age)
		local xk = clamp(age / 0.3)
		return floor + Vector3.new(-2.5, 3.5, 0) * U, floor + Vector3.new(2.5, 0.3, 0) * U, 1.0 * (1 - xk)
	end)
	beamJob(0.3, "Main", 1.1, function(age)
		local xk = clamp(age / 0.3)
		return floor + Vector3.new(-2.5, 0.3, 0) * U, floor + Vector3.new(2.5, 3.5, 0) * U, 1.2 * (1 - xk)
	end)
	-- late glyphs and smoke drifting up
	task.delay(0.3, function()
		glyphs(
			floor + Vector3.yAxis * 0.2 * U,
			Vector3.yAxis,
			math.round(6 * pn),
			1.1,
			40,
			2.2,
			0.16 * 2,
			0.05 * 2,
			0.6,
			1.4
		)
	end)
	task.delay(0.35, function()
		emit(CFrame.new(floor + Vector3.yAxis * 0.2 * U), {
			count = math.round(4 * pn),
			tex = R.Tex.Smoke,
			grid = Enum.ParticleFlipbookLayout.Grid4x4,
			fps = 16 / 2.4,
			color = cols(R.Smoke),
			size = seq(1 * U * 2, 2.6 * U * 2),
			trans = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.3, 0.55),
				NumberSequenceKeypoint.new(1, 1),
			}),
			life = NumberRange.new(2.4),
			speed = NumberRange.new(0.7 * U),
			spread = 25,
			accel = Vector3.yAxis * 0.9 * U,
			drag = 0.4,
			z = -1,
		})
	end)
	-- the look: a toon crown on the ground, two inverted frames, a contrast punch
	toonImpact(floor + Vector3.yAxis * 0.05, 1.35, 2)
	if local_ then
		invert()
		post(R.PostContrast * 0.4 / 0.4, R.PostTint, 0.05, 0.4)
	end
end

-- smallHit(): combo hits, blocks, counters (flash, glyph burst, two facing rings, a bar, a small core)
local function smallHit(pos: Vector3, normal: Vector3?, local_: boolean)
	local n = normal or Vector3.yAxis
	emit(CFrame.new(pos), {
		count = 1,
		tex = R.Tex.Flash,
		grid = Enum.ParticleFlipbookLayout.Grid4x4,
		fps = 16 / 0.2,
		color = cols(R.Core),
		size = seq(1.2 * U * 2, 2.4 * U * 2),
		trans = seq(0.2, 1),
		life = NumberRange.new(0.2),
		speed = NumberRange.new(0),
		light = 1,
		bright = R.FlashBrightness,
	})
	glyphs(pos, n, 12, 8, 50, 0.45, 0.25 * 2, 0.08 * 2, 1.5, -10)
	sfx("Glyphs", pos, 0.45, 1.1)
	sfx("Ring", pos, 0.55, 1.15)
	sfx("Sparks", pos, 0.6, 1.1)
	sfx("Beam", pos, 0.45, 1.2)
	sfx("Core", pos, 0.35, 1.25)
	local face = if normal then normal else (workspace.CurrentCamera.CFrame.Position - pos)
	ringJob(pos, 0.2, 1.6, 0.3, 1.4, "Main", face)
	ringJob(pos, 0.3, 2.4, 0.4, 0.9, "Main", face, 0.03)
	local nn = (if normal then normal else Vector3.xAxis).Unit
	local side = -nn:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.01 then side.Unit else Vector3.zAxis
	beamJob(0.18, "Main", 0.6, function(age)
		local k = age / 0.18 + 0.3
		return pos - side * 1.8 * k * U, pos + side * 1.8 * k * U, 1.2 * (1 - age / 0.18)
	end)
	darkCore(pos, 1.1, 0.32)
	emit(CFrame.new(pos) * up(n), {
		count = 5,
		tex = R.Tex.Smoke,
		grid = Enum.ParticleFlipbookLayout.Grid4x4,
		fps = 16 / 0.4,
		color = cols(R.Smoke),
		size = seq(0.5 * U * 2, 1.3 * U * 2),
		trans = seq(0, 1),
		life = NumberRange.new(0.4),
		speed = NumberRange.new(7 * U),
		spread = 60,
		drag = 6,
		z = -1,
	})
	emit(CFrame.new(pos) * up(n), {
		count = 6,
		tex = R.Tex.Ember,
		color = cols(Color3.new(1, 1, 1), R.Hot),
		size = seq(0.24 * U, 0.05 * U),
		life = NumberRange.new(0.12),
		speed = NumberRange.new(20 * U),
		spread = 70,
		drag = 7,
		light = 1,
		bright = 3,
		orient = Enum.ParticleOrientation.VelocityParallel,
		rot = NumberRange.new(0),
	})
	rocks(ctx.ground(pos), 4, 5, 4, 0.1, 0.9)
	light(pos, R.LightBrightness * 0.5, 8, 0.2)
	-- the look's small toon burst at the contact (spikes + one ring), facing the blow
	toonImpact(pos, 0.55, 1, n, 0.5)
	if local_ then
		post(R.PostContrast * 0.6, 0, 0, 0.2)
	end
end

-- markAbove(): the "exposed" mark, a turning glyph with a glow over a struck enemy
local function markAbove(model: Instance?, seconds: number)
	local root = if model and model:IsA("Model")
		then model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
		else nil
	if not root or not root:IsA("BasePart") then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Enabled = shown("sprites")
	bb.Size = UDim2.fromScale(1.1 * U * 2, 1.1 * U * 2)
	bb.StudsOffsetWorldSpace = Vector3.yAxis * R.MarkUp
	bb.LightInfluence = 0
	bb.Brightness = R.GlyphBrightness
	bb.Adornee = root
	bb.Parent = ctx.folder()
	local im = Instance.new("ImageLabel")
	im.BackgroundTransparency = 1
	im.Size = UDim2.fromScale(1, 1)
	im.Image = img(R.Tex.GlyphsBand)
	im.ImageRectSize = Vector2.new(256, 256)
	local cell = rng:NextInteger(0, 15)
	im.ImageRectOffset = Vector2.new((cell % 4) * 256, (cell // 4) * 256)
	im.Parent = bb
	sfx("GlyphTick", root.Position, 1, 0.85)
	run(seconds, function(age)
		im.Rotation = math.deg(math.sin(age * 3) * 0.3)
		im.ImageTransparency = 1 - sm(0.1, 0.3, age) * (1 - sm(seconds - 0.6, seconds, age))
	end, function()
		bb:Destroy()
	end)
end

-- PUBLIC API (same calls as before: TankFX does not change its wiring) ------------------------------------------

-- a layer sound by key (Cfg.Rune.Sfx), for beats TankFX owns (swings, the chain pull, jumps)
function TankRune.sound(key: string, at: Vector3, gain: number?, pitch: number?, from: number?)
	sfx(key, at, gain, pitch, nil, from)
end

function TankRune.init(c: Ctx)
	ctx = c
	loadMeshes()
	solo = nil
	if RunService:IsStudio() then
		local function readSolo()
			local v = ReplicatedStorage:GetAttribute("TankFXSolo")
			solo = if type(v) == "string" and v ~= "" then v else nil
		end
		readSolo()
		ReplicatedStorage:GetAttributeChangedSignal("TankFXSolo"):Connect(readSolo)
	end
end

-- a big ground hit by move: spec.Power, spec.Radius (sample numbers), spec.Pillars (ring of pillars after it)
function TankRune.slam(at: Vector3, spec: { [string]: any }, local_: boolean)
	impact(at, spec.Power, spec.Radius, local_)
	if spec.Pillars then
		local floor = ctx.ground(at)
		local P = spec.Pillars
		task.delay(P.Delay, function()
			sfx("Pillar", floor, 0.8, 0.94)
			for i = 0, P.Count - 1 do
				local an = i / P.Count * TAU
				local base = floor + Vector3.new(math.cos(an) * P.Radius, 0, math.sin(an) * P.Radius) * U
				pillarJob(P.Life, "Main", function(age)
					return base, P.Width, P.Height * eo(clamp(age * 4)), (1 - age / P.Life) * P.Alpha
				end)
			end
		end)
	end
end

-- TN6 Quake Stomp: the big hit, then the square of runes (four bars) with a pillar at each corner
function TankRune.quake(at: Vector3, local_: boolean)
	local spec = R.Moves.Quake
	impact(at, spec.Power, spec.Radius, local_)
	local c = ctx.ground(at) + Vector3.yAxis * 0.12
	local life = 2.1
	sfx("Pillar", c, 0.75, 0.9)
	sfx("Beam", c, 0.7, 0.85) -- the four bars of the square
	for i = 0, 3 do
		local function corner(j: number, k: number): Vector3
			local hs = spec.Half * k * 0.7
			local v = ({
				Vector3.new(-hs, 0, -hs),
				Vector3.new(hs, 0, -hs),
				Vector3.new(hs, 0, hs),
				Vector3.new(-hs, 0, hs),
			})[j % 4 + 1]
			return c + v * U
		end
		beamJob(life, "Main", 0.7, function(age)
			local k = eo(clamp(age / 0.25))
			return corner(i, k), corner(i + 1, k), 0.8 * (1 - sm(1.4, 2.1, age))
		end)
		pillarJob(life, "Main", function(age)
			local k = eo(clamp(age / 0.25))
			return corner(i, k), 0.3, 3.5 * k, 0.35 * (1 - sm(1.4, 2.1, age)) * 2
		end)
	end
end

-- TN1 cuts: the sample draws no extra layer on a whiff (the rod trails carry the swing)
function TankRune.slash(_root: BasePart, _step: number) end

function TankRune.hit(at: Vector3, normal: Vector3?, _big: boolean, local_: boolean?)
	smallHit(at, normal, local_ == true)
end

-- an enemy struck by Quake / Titan: the "exposed" mark over it
function TankRune.mark(target: Instance?, seconds: number)
	markAbove(target, seconds)
end

-- TN2: a blocked hit: the small hit at the guard circles (which flash white: hold())
local guardFlash: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
function TankRune.guarded(at: Vector3, toward: Vector3, defender: Model?)
	smallHit(at, toward, false)
	if defender then
		guardFlash[defender] = os.clock()
	end
end

-- TN3: a perfect parry: a big rune circle stamped in the air toward the attacker, a small one on him, glyphs
-- fired at him, the small hit, contrast and the set tint, the inverted frames
function TankRune.parry(at: Vector3, toward: Vector3, local_: boolean, attacker: Instance?)
	smallHit(at, toward, local_)
	local face = toward
	sfx("Stamp", at, 0.8, 1.25)
	-- (in the accent colour, so it reads over the guard's own purple circles)
	decalJob("Circle", "Acc", 1.2, face, function(age)
		local k = clamp(age / 0.25)
		return at + toward * 1.2 * U, lerp(4, 2.6, eo(k)), (1.6 - k * 0.6) * (1 - sm(0.6, 1.2, age)), age
	end)
	decalJob("Circle", "Acc", 0.9, face, function(age)
		return at + toward * 3.5 * U, 1.6, 1.2 * (1 - sm(0.3, 0.9, age)), -age * 2
	end)
	glyphs(at + toward * U, toward, 16, 9, 25, 0.8, 0.6 * 2, 0.3 * 2, 2)
	-- the stun: glyphs turning over the attacker's head (sample .85-2.5 s)
	task.delay(0.85, function()
		markAbove(attacker, 1.65)
		sfx("Glyphs", at, 0.4, 1.2)
	end)
	light(at, R.LightBrightness * 1.25, 12, 0.4)
	if local_ then
		invert()
		sfx("Invert", at, 0.8)
		post(0.5, 0.45, 0.05, 0.45)
	end
end

-- TN7 thorns: the shield answers the blow. Five rune spikes shoot from the shield ring all the way to the
-- attacker (beams), the ring and its pillars flash white and jump (hold("Shield") reads reflectAt), a rune
-- circle is stamped on the attacker with a burst of glyphs, then the small hit lands on him.
local reflectAt: { pos: Vector3, t: number }? = nil
function TankRune.beam(from: Vector3, to: Vector3)
	local dir = (to - from) * Vector3.new(1, 0, 1)
	dir = if dir.Magnitude > 0.01 then dir.Unit else Vector3.zAxis
	reflectAt = { pos = from, t = os.clock() }
	local right = dir:Cross(Vector3.yAxis)
	for i = -2, 2 do
		local s0 = from + dir * 3.1 * U + right * i * 0.55 * U + Vector3.yAxis * (0.25 * math.abs(i) - 0.3) * U
		local tip = to + right * i * 0.25 * U + Vector3.yAxis * 0.15 * i * U
		task.delay(math.abs(i) * 0.03, function()
			beamJob(0.5, if i % 2 == 0 then "Main" else "Acc", 0.95 - math.abs(i) * 0.15, function(age)
				local k = eo(clamp(age / 0.1))
				local tail = eo(clamp((age - 0.12) / 0.3))
				return s0:Lerp(tip, tail * 0.85), s0:Lerp(tip, k), 1.5 * (1 - sm(0.25, 0.5, age))
			end)
		end)
	end
	task.delay(0.1, function()
		decalJob("Circle", "Acc", 0.7, -dir, function(age)
			local k = eo(clamp(age / 0.2))
			return to - dir * 0.4 * U, lerp(1.2, 2.6, k), 1.7 * (1 - sm(0.3, 0.7, age)), age * 3
		end)
		glyphs(to, -dir, 12, 9, 30, 0.6, 0.6, 0.3, 2)
		light(to, R.LightBrightness * 1.2, 10, 0.35)
		smallHit(to, dir, false)
	end)
	sfx("Beam", from + dir * 3.1 * U, 0.9, 0.95)
end

-- TN5 hook thrown: the chain's beam out to the target, glyphs running along it
function TankRune.throwLine(from: Vector3, to: Vector3)
	beamJob(0.4, "Main", 0.7, function(age)
		local k = eo(clamp(age / 0.22))
		return from, from:Lerp(to, k), 1 - sm(0.25, 0.4, age)
	end)
	sfx("Beam", from, 0.6, 0.85)
	sfx("Glyphs", from:Lerp(to, 0.5), 0.35, 1.15)
	task.delay(0.1, function()
		sfx("Stamp", to, 0.4, 1.35) -- the circle locks on the target
	end)
	for i = 0, 3 do
		local g = holder(Vector3.one * 0.1, CFrame.new(from))
		local bb = Instance.new("BillboardGui")
		bb.Enabled = shown("sprites")
		bb.Size = UDim2.fromScale(0.5 * U * 2, 0.5 * U * 2)
		bb.LightInfluence = 0
		bb.Brightness = R.GlyphBrightness
		bb.Parent = g
		local im = Instance.new("ImageLabel")
		im.BackgroundTransparency = 1
		im.Size = UDim2.fromScale(1, 1)
		im.Image = img(R.Tex.GlyphsBand)
		im.ImageRectSize = Vector2.new(256, 256)
		local cell = (i * 4) % 16
		im.ImageRectOffset = Vector2.new((cell % 4) * 256, (cell // 4) * 256)
		im.Parent = bb
		run(1.6, function(age)
			local k = (age * 1.6 + i / 4) % 1
			local tip = from:Lerp(to, eo(clamp(age / 0.22)))
			g.CFrame = CFrame.new(from:Lerp(tip, k))
			im.ImageTransparency = 1 - 0.9 * (1 - sm(1.2, 1.6, age))
		end, function()
			g:Destroy()
		end)
	end
	-- the circle locked on the target
	decalJob("Circle", "Main", 1.6, workspace.CurrentCamera.CFrame.Position - to, function(age)
		return to - (to - from).Unit * 0.6 * U, 1.3, 1.2 * (1 - sm(1.2, 1.6, age)) * sm(0, 0.1, age), age * 2
	end)
end

-- rodTrails(): per rod head, the core trail (core -> main) and a longer outer one (main -> acc)
function TankRune.trails(heads: { Attachment }, seconds: number, only: number?)
	for i, head in heads do
		if only and i ~= only then
			continue
		end
		local part = head.Parent
		if not part or not part:IsA("BasePart") then
			continue
		end
		local made: { Instance } = {}
		for _, layer in R.Trails do
			local half = layer.Width / 2
			local a0 = Instance.new("Attachment")
			a0.CFrame = head.CFrame * CFrame.new(0, half + layer.Out, 0)
			a0.Parent = part
			local a1 = Instance.new("Attachment")
			a1.CFrame = head.CFrame * CFrame.new(0, -half + layer.Out, 0)
			a1.Parent = part
			local t = Instance.new("Trail")
			t.Attachment0 = a0
			t.Attachment1 = a1
			t.Texture = img(R.Tex["Trail" .. layer.Col])
			t.TextureMode = Enum.TextureMode.Stretch
			t.Lifetime = layer.Life
			t.Transparency = NumberSequence.new(1 - layer.Alpha)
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
		task.delay(seconds, function()
			for _, inst in made do
				if inst:IsA("Trail") then
					inst.Enabled = false
				end
			end
			task.wait(0.4)
			for _, inst in made do
				inst:Destroy()
			end
		end)
	end
end

-- the wind-up (engine windup()): each rod head gathers a glow (the sample's additive glow, drawn here as a
-- small banded ring that closes in on the head)
function TankRune.charge(heads: { Attachment }, seconds: number)
	if seconds <= 0.05 then
		return
	end
	if heads[1] then
		local C = R.Sfx.Charge
		sfx("Charge", heads[1].WorldPosition, 1, 1, nil, math.max(0, C.Length - seconds))
	end
	for _, head in heads do
		decalJob("Ring", "Main", seconds, workspace.CurrentCamera.CFrame.Position - head.WorldPosition, function(age)
			local w = clamp(age / seconds)
			return head.WorldPosition, 0.3 + 0.7 * w, 0.6 + 1.1 * w, 0
		end)
	end
end

-- TN4 held charge: the rune circle at the feet drawn as the charge fills, glyphs appearing one by one round it
export type Held = { stop: () -> () }
function TankRune.earthCharge(root: BasePart, maxSeconds: number): Held
	local stopped = false
	local feet = ctx.ground(root.Position)
	local d = decal("Circle", "Main", nil, true)
	local marks: { BillboardGui } = {}
	local t0 = os.clock()
	run(maxSeconds + 0.3, function(age)
		if stopped then
			d.set(feet, 0, 0, 0)
			for _, m in marks do
				m.Enabled = false
			end
			return
		end
		local ch = sm(0.15, maxSeconds, age);
		(d.set :: any)(feet, 4.2, 1.4 * ch + 0.2, age * 0.2, ch * 1.02)
		local n = math.floor(ch * 8)
		while #marks < n do
			local i = #marks
			local an = i / 8 * TAU
			local bb = Instance.new("BillboardGui")
			bb.Enabled = shown("sprites")
			bb.Size = UDim2.fromScale(0.7 * U * 2, 0.7 * U * 2)
			bb.LightInfluence = 0
			bb.Brightness = R.GlyphBrightness
			bb.StudsOffsetWorldSpace = Vector3.new(math.cos(an) * 3.6, 0.4, math.sin(an) * 3.6) * U
			local anchor = holder(Vector3.one * 0.1, CFrame.new(feet))
			bb.Adornee = anchor
			bb.Parent = anchor
			local im = Instance.new("ImageLabel")
			im.BackgroundTransparency = 1
			im.Size = UDim2.fromScale(1, 1)
			im.Image = img(R.Tex.GlyphsBand)
			im.ImageRectSize = Vector2.new(256, 256)
			local cell = (i * 2) % 16
			im.ImageRectOffset = Vector2.new((cell % 4) * 256, (cell // 4) * 256)
			im.Parent = bb
			table.insert(marks, bb)
			sfx("GlyphTick", feet, 0.8, 0.9 + 0.04 * i)
		end
		for i, m in marks do
			local an = (i - 1) / 8 * TAU
			m.StudsOffsetWorldSpace = Vector3.new(
				math.cos(an) * 3.6,
				0.4 + 0.2 * math.sin((os.clock() - t0) * 4 + i),
				math.sin(an) * 3.6
			) * U
		end
	end, function()
		d.kill()
		for _, m in marks do
			if m.Parent then
				m.Parent:Destroy()
			end
		end
	end)
	return {
		stop = function()
			stopped = true
		end,
	}
end

-- TN8 Titan Slam: the landing mark drawn while he leaps, one rod's trail per lash (R, L, R, L) at the clip's
-- lash times, glyphs streaming off him in the air. The landing itself is slam(..., Moves.Titan).
function TankRune.titanStart(root: BasePart, heads: { Attachment }, windup: number)
	local land = ctx.ground(root.Position)
	sfx("TitanJump", root.Position)
	sfx("Charge", land, 0.8, 0.9, nil, math.max(0, R.Sfx.Charge.Length - windup)) -- the landing mark drawn
	decalJob("Circle", "Main", windup + 0.15, nil, function(age)
		local mk = sm(0, 0.3, age) * (1 - sm(windup, windup + 0.09, age))
		return land, 3.5, 1.3 * mk, age * 0.4, sm(0, windup * 0.95, age)
	end, true)
	for n, t in R.Moves.Titan.Lashes do
		task.delay(t * windup, function()
			TankRune.trails(heads, 0.2, if n % 2 == 1 then 1 else 2)
			if root.Parent then
				sfx("Lash", root.Position, 0.85 + 0.05 * n, if n % 2 == 1 then 1 else 0.92)
			end
		end)
	end
	task.delay(windup * 0.3, function()
		if root.Parent then
			sfx("Glyphs", root.Position, 0.5)
			glyphs(
				root.Position + Vector3.yAxis * 2.5 * U - Vector3.yAxis * 3,
				Vector3.yAxis,
				14,
				1.5,
				180,
				0.4,
				0.25 * 2,
				0.1 * 2
			)
		end
	end)
end

-- HELD LOOKS: TN2 guard (two rune circles turning in front of the crossed rods, flashing white on a block) and
-- the TN7 shield (a ring of 8 pillars on a rune circle round every shielded hero)
function TankRune.hold(character: Model, root: BasePart, kind: string): Held
	local stopped: number? = nil
	local parts: { Decal } = {}
	local hum = sfx(if kind == "Guard" then "GuardHum" else "ShieldHum", root.Position, 1, 1, root)
	if hum then
		hum.Volume = 0
		local full = R.Sfx[if kind == "Guard" then "GuardHum" else "ShieldHum"].Volume
		TweenService:Create(hum, TweenInfo.new(0.2), { Volume = full }):Play()
	end
	local fade = function(age: number): number
		local g = sm(0.05, 0.2, age)
		if stopped then
			g *= 1 - clamp((os.clock() - stopped) / 0.25)
		end
		return g
	end
	if kind == "Guard" then
		local look = function(): (Vector3, Vector3)
			local f = root.CFrame.LookVector * Vector3.new(1, 0, 1)
			f = if f.Magnitude > 0.01 then f.Unit else Vector3.zAxis
			return ctx.ground(root.Position) + Vector3.yAxis * 3.3 * U + f * 1.7 * U, f
		end
		local _, f0 = look()
		local big = decal("Circle", "Main", f0)
		local small = decal("Circle", "Main", f0)
		table.insert(parts, big)
		table.insert(parts, small)
		run(3600, function(age)
			if stopped and os.clock() - stopped > 0.25 then
				big.set(Vector3.zero, 0, 0, 0)
				small.set(Vector3.zero, 0, 0, 0)
				return
			end
			local g = fade(age)
			local at, f = look()
			local flash = guardFlash[character]
			local white = if flash then 1 - clamp((os.clock() - flash) / 0.3) else 0
			-- (the facing is fixed at the start: the guard holds the Tank still)
			big.set(at, 2.2, (1.6 + white) * g, age * 0.8)
			small.set(at + f * 0.02, 1.3, (0.9 + white) * g, -age * 1.4)
		end)
	else
		local floor = function(): Vector3
			return ctx.ground(root.Position)
		end
		local circle = decal("Circle", "Main", nil)
		table.insert(parts, circle)
		local pillars: { { Part } } = {}
		local beams: { Beam } = {}
		for i = 0, 7 do
			local p, a0, a1 = beamParts(Vector3.zero, Vector3.zero)
			local b = makeBeam(a0, a1, R.Tex[if i % 2 == 1 then "PillarAcc" else "PillarMain"], 0.25 * 2 * U)
			table.insert(pillars, { p })
			table.insert(beams, b)
		end
		run(3600, function(age)
			local g = fade(age) * (0.6 + 0.4 * eo(clamp(age / 0.35)))
			local c = floor()
			-- a reflected blow (TankRune.beam): the ring flashes white and its pillars jump
			local hit = 0
			local r = reflectAt
			if r and (r.pos - root.Position).Magnitude < 6 then
				hit = 1 - clamp((os.clock() - r.t) / 0.4)
			end
			local Rr = 3.1 + 0.3 * sm(0.0, 0.35, age) + 0.4 * hit
			circle.set(c, Rr + 0.6, (1.3 + 1.2 * hit) * g, age * 0.3)
			for i, b in beams do
				local an = (i - 1) / 8 * TAU
				local base = c + Vector3.new(math.cos(an) * Rr, 0, math.sin(an) * Rr) * U
				local a0 = b.Attachment0 :: Attachment
				local a1 = b.Attachment1 :: Attachment
				a0.WorldPosition = base
				a1.WorldPosition = base + Vector3.yAxis * (4.5 + 2.5 * hit) * g * U
				b.Transparency = NumberSequence.new(1 - clamp((0.55 + 0.45 * hit) * g * 1.6))
			end
		end)
		table.insert(
			parts,
			{
				set = function() end,
				kill = function()
					for _, p in pillars do
						p[1]:Destroy()
					end
				end,
			} :: any
		)
	end
	return {
		stop = function()
			if stopped then
				return
			end
			stopped = os.clock()
			if root.Parent then
				sfx("GuardDrop", root.Position, 1, if kind == "Guard" then 1 else 0.9)
			end
			if hum then
				TweenService:Create(hum, TweenInfo.new(0.25), { Volume = 0 }):Play()
				Debris:AddItem(hum, 0.3)
			end
			task.delay(0.3, function()
				for _, d in parts do
					d.kill()
				end
			end)
		end,
	}
end

-- TN7 cast: the shield's own impact (small, in front), the circle and pillars come from hold("Shield")
function TankRune.bulwarkCast(root: BasePart, local_: boolean)
	local f = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	f = if f.Magnitude > 0.01 then f.Unit else Vector3.zAxis
	impact(root.Position + f * 1.2 * U, R.Moves.Bulwark.Power, R.Moves.Bulwark.Radius, local_)
end

return TankRune
