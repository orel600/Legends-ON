--!nocheck
-- The effects library. Every effect is closed-form in time (driven each RenderStepped from its own start
-- time), builds its own instances, and cleans up after itself. Textures are the kit's own grayscale images
-- (folder attribute "Tex_<name>"), coloured here, so one set of images serves any element colour.
--
-- Craft rules this follows (references/craft-guide.md): instant rise, peak in the first quarter, eased fall,
-- layers that fade at different times, a white-hot core over a saturated body over a dark backing, sharp tapered
-- shapes, everything still moving while it dies.

local RunService = game:GetService("RunService")
-- (TweenService: not used by the ported kit)

local Fx = {}
local kit = script.Parent

-- ------------------------------------------------------------------ basics
local function tex(name: string): string
	if name == "" then
		return ""
	end
	return kit:GetAttribute("Tex_" .. name) or ""
end
Fx.tex = tex

local fxFolder = nil
function Fx.folder(): Folder
	if fxFolder == nil or fxFolder.Parent == nil then
		fxFolder = workspace:FindFirstChild("MageInfernoFx") or Instance.new("Folder")
		fxFolder.Name = "MageInfernoFx"
		fxFolder.Parent = workspace
	end
	return fxFolder
end

local function clamp01(x)
	return math.clamp(x, 0, 1)
end
local function remap(t, a, b)
	return if b <= a then (if t >= b then 1 else 0) else clamp01((t - a) / (b - a))
end
local function outExpo(x)
	x = clamp01(x)
	return if x >= 1 then 1 else 1 - 2 ^ (-10 * x)
end
local function outCubic(x)
	x = clamp01(x)
	return 1 - (1 - x) ^ 3
end
local function inCubic(x)
	x = clamp01(x)
	return x ^ 3
end
local function smooth(e0, e1, x)
	local t = clamp01((x - e0) / (e1 - e0))
	return t * t * (3 - 2 * t)
end
Fx.remap, Fx.outExpo, Fx.outCubic, Fx.inCubic = remap, outExpo, outCubic, inCubic

-- Palette from the signature colour: white-hot core, hot (hue-shifted toward white), body, dark edge, accent.
function Fx.palette(c: Color3)
	local h, s, v = c:ToHSV()
	return {
		body = c,
		-- never 0 % or 100 % value or saturation (Riot VFX style guide): the core is nearly white, never white
		hot = Color3.fromHSV((h + 0.025) % 1, math.max(0.3, s * 0.5), 0.98),
		core = Color3.fromHSV((h + 0.03) % 1, math.max(0.07, s * 0.1), 0.97),
		edge = Color3.fromHSV((h - 0.015) % 1, math.min(0.95, s * 1.05), math.max(0.08, v * 0.3)),
		dark = Color3.fromHSV(h, math.min(0.95, s), math.max(0.05, v * 0.12)),
		accent = Color3.fromHSV((h + 0.13) % 1, 0.55, 1),
	}
end
function Fx.pal()
	return Fx.palette(kit:GetAttribute("Color") or Color3.fromRGB(255, 20, 56))
end

-- Run fn(age) every frame until it returns true (or `life` passes). Returns a stop function.
function Fx.run(life: number, fn, onDone)
	local t0 = os.clock()
	local conn
	local function stop()
		if conn then
			conn:Disconnect()
			conn = nil
			if onDone then
				onDone()
			end
		end
	end
	conn = RunService.RenderStepped:Connect(function()
		local a = os.clock() - t0
		local ok, finished = pcall(fn, a)
		if not ok then
			warn("[Inferno] " .. tostring(finished))
			stop()
		elseif finished or a >= life then
			stop()
		end
	end)
	return stop
end

local function anchor(cf: CFrame, name: string?): Part
	local p = Instance.new("Part")
	p.Name = name or "FxAnchor"
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.CFrame = cf
	p.Parent = Fx.folder()
	return p
end
Fx.anchor = anchor

local function seq(points) -- {{t, v}, ...} -> NumberSequence
	local kps = {}
	for _, p in points do
		table.insert(kps, NumberSequenceKeypoint.new(p[1], p[2], p[3] or 0))
	end
	return NumberSequence.new(kps)
end
Fx.seq = seq

local function cseq(points) -- {{t, Color3}, ...}
	local kps = {}
	for _, p in points do
		table.insert(kps, ColorSequenceKeypoint.new(p[1], p[2]))
	end
	return ColorSequence.new(kps)
end
Fx.cseq = cseq

-- Floor height under a point (ignores characters and effects).
function Fx.floorY(pos: Vector3): number
	-- (Legends ON: a short ray from just above the point, solid parts only, so a roof or a tree overhead in the
	-- open world is never taken for the floor)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local ignore = { Fx.folder() }
	for _, p in game:GetService("Players"):GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -40, 0), params)
	return if hit then hit.Position.Y else pos.Y - 3
end

-- ------------------------------------------------------------------ crescent slash (layered beams on an arc)
-- cf: the arc's centre; its plane is cf's XZ plane (angle 0 = cf.LookVector, positive turns toward
-- cf.RightVector). a0 -> a1 degrees, drawn head-first. Layers: dark backing, textured body, white-hot core.
local WIDTH_FLIP = 1 -- set by the builder's probe if beams lie the other way

local function taper(u, hb)
	local x = if u < hb then u / hb * 0.5 else 0.5 + (u - hb) / (1 - hb) * 0.5
	return math.sin(math.pi * clamp01(x)) ^ 0.75
end

function Fx.arc(cf: CFrame, o)
	o = o or {}
	local P = o.pal or Fx.pal()
	local R = o.radius or 8
	local a0, a1 = math.rad(o.a0 or -110), math.rad(o.a1 or 120)
	local W = o.width or 2.4
	local draw, hold, fade = o.draw or 0.07, o.hold or 0.05, o.fade or 0.32
	local spin = math.rad(o.spin or 20)
	local grow = o.grow or 0.12
	local nseg = o.segments or 6
	local life = draw + hold + fade + 0.05
	local base = anchor(cf, "Arc")
	local layers = {}
	local specs = {
		{
			name = "dark",
			tex = "slash_arc",
			w = 1.25,
			r = 0.97,
			lag = 0.03,
			emit = 0,
			bright = 1,
			color = cseq({ { 0, P.dark }, { 1, P.edge } }),
			alpha = 0.55,
		},
		{
			name = "body",
			tex = "slash_arc",
			w = 1.0,
			r = 1.0,
			lag = 0,
			emit = 0.3,
			bright = (o.bright or 2.2) * 0.6,
			color = cseq({ { 0, P.edge }, { 0.45, P.body }, { 0.8, P.hot }, { 1, P.body } }),
			alpha = 1,
		},
		{
			name = "core",
			tex = "",
			w = 0.12,
			r = 1.0 + (o.coreOffset or 0.03),
			lag = 0,
			emit = 1,
			bright = (o.bright or 2.2) * 1.4,
			color = cseq({ { 0, P.hot }, { 0.6, P.core }, { 1, P.core } }),
			alpha = 1,
		},
	}
	if o.noDark then
		table.remove(specs, 1)
	end
	for _, s in specs do
		local atts = {}
		for i = 0, nseg do
			local a = Instance.new("Attachment")
			a.Parent = base
			atts[i] = a
		end
		local beams = {}
		for i = 0, nseg - 1 do
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1 = atts[i], atts[i + 1]
			b.Texture = tex(s.tex)
			b.TextureMode = Enum.TextureMode.Stretch
			b.TextureLength = 1
			b.LightEmission = s.emit
			b.LightInfluence = 0
			b.Brightness = s.bright
			b.Color = s.color
			b.FaceCamera = false
			b.Segments = 12
			b.ZOffset = if s.name == "core" then 0.2 elseif s.name == "dark" then -0.2 else 0
			b.Parent = base
			beams[i] = b
		end
		table.insert(layers, { spec = s, atts = atts, beams = beams })
	end
	local hb = o.headBias or 0.66
	local K = 7
	Fx.run(life, function(age)
		local spinNow = spin * outCubic(age / life)
		local rNow = R * (1 + grow * outCubic(age / life))
		local fadeK = 1 - inCubic(remap(age, draw + hold, life))
		for _, L in layers do
			local s = L.spec
			local x = age - s.lag
			local head = outExpo(x / draw) * 1.08
			local tail = inCubic(remap(x, draw * 0.6, life * 0.95)) * 1.1 - 0.08
			local soft = 0.12
			local r = rNow * s.r
			local d = (a1 - a0)
			local k = 4 / 3 * math.tan(d / nseg / 4) * r
			for i = 0, nseg do
				local u = i / nseg
				local th = a0 + d * u + spinNow * (if d > 0 then 1 else -1)
				local dir = cf.LookVector * math.cos(th) + cf.RightVector * math.sin(th)
				local tan = (-cf.LookVector * math.sin(th) + cf.RightVector * math.cos(th)) * (if d > 0 then 1 else -1)
				local pos = cf.Position + dir * r
				L.atts[i].WorldCFrame = CFrame.fromMatrix(pos, tan, dir * WIDTH_FLIP)
			end
			for i = 0, nseg - 1 do
				local b = L.beams[i]
				local u0, u1 = i / nseg, (i + 1) / nseg
				b.CurveSize0, b.CurveSize1 = k, k
				b.Width0 = W * s.w * taper(u0, hb) + 0.01
				b.Width1 = W * s.w * taper(u1, hb) + 0.01
				local pts = {}
				for j = 0, K - 1 do
					local lu = j / (K - 1)
					local gu = u0 + (u1 - u0) * lu
					local win = smooth(tail, tail + soft, gu) * (1 - smooth(head - soft, head, gu))
					local alpha = win * fadeK * s.alpha
					table.insert(pts, { lu, 1 - clamp01(alpha) })
				end
				b.Transparency = seq(pts)
			end
		end
	end, function()
		base:Destroy()
	end)
end

-- ------------------------------------------------------------------ straight streak (camera-facing, tapered)
function Fx.streak(p0: Vector3, p1: Vector3, o)
	o = o or {}
	local P = o.pal or Fx.pal()
	local W = o.width or 1.0
	local draw, hold, fade = o.draw or 0.05, o.hold or 0.06, o.fade or 0.28
	local life = draw + hold + fade + 0.03
	local base = anchor(CFrame.new(p0), "Streak")
	-- one beam per layer, constant width; the needle taper at both ends lives in the transparency curve
	local layers = {}
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = base, base
	a.WorldPosition, b.WorldPosition = p0, p1
	for _, s in
		{
			{ tex = "slash_arc", w = 1.35, bright = 1, emit = 0, color = ColorSequence.new(P.edge), z = -0.1, k = 0.7 },
			{
				tex = "slash_arc",
				w = 1.0,
				bright = (o.bright or 2.4) * 0.6,
				emit = 0.35,
				color = ColorSequence.new(P.body),
				z = 0,
				k = 1,
			},
			{
				tex = "",
				w = 0.16,
				bright = (o.bright or 2.4) * 1.3,
				emit = 1,
				color = ColorSequence.new(P.core),
				z = 0.3,
				k = 1,
			},
		}
	do
		local bm = Instance.new("Beam")
		bm.Attachment0, bm.Attachment1 = a, b
		bm.Texture = tex(s.tex)
		bm.TextureMode = Enum.TextureMode.Stretch
		bm.LightEmission, bm.LightInfluence, bm.Brightness = s.emit, 0, s.bright
		bm.Color = s.color
		bm.FaceCamera = true
		bm.ZOffset = s.z
		bm.Width0, bm.Width1 = W * s.w, W * s.w
		bm.Segments = 2
		bm.Parent = base
		table.insert(layers, { bm, s.k })
	end
	local K = 11
	Fx.run(life, function(age)
		local head = outExpo(age / draw) * 1.1
		local tail = inCubic(remap(age, draw * 0.5, life)) * 1.1 - 0.1
		local fadeK = 1 - inCubic(remap(age, draw + hold, life))
		local pts = {}
		for j = 0, K - 1 do
			local gu = j / (K - 1)
			local win = smooth(tail, tail + 0.15, gu) * (1 - smooth(head - 0.15, head, gu))
			local taper = math.sin(math.pi * gu) ^ 0.55
			table.insert(pts, gu)
			pts[#pts] = { gu, win * taper * fadeK }
		end
		for _, L in layers do
			local q = {}
			for _, pnt in pts do
				table.insert(q, { pnt[1], 1 - clamp01(pnt[2] * L[2]) })
			end
			L[1].Transparency = seq(q)
		end
	end, function()
		base:Destroy()
	end)
end

-- ------------------------------------------------------------------ particles
local function emitter(parent: Instance, o)
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.Texture = tex(o.tex or "glow")
	e.Color = o.color or ColorSequence.new(Color3.new(1, 1, 1))
	e.Size = o.size or seq({ { 0, 1 }, { 1, 0 } })
	e.Transparency = o.transparency or seq({ { 0, 0 }, { 1, 1 } })
	e.Lifetime = o.lifetime or NumberRange.new(0.3, 0.5)
	e.Speed = o.speed or NumberRange.new(0)
	e.SpreadAngle = o.spread or Vector2.new(0, 0)
	e.Rotation = o.rotation or NumberRange.new(0, 360)
	e.RotSpeed = o.rotSpeed or NumberRange.new(0)
	e.Drag = o.drag or 0
	e.Acceleration = o.accel or Vector3.zero
	e.LightEmission = o.emit or 1
	e.LightInfluence = 0
	e.Brightness = o.bright or 2
	e.ZOffset = o.z or 0
	e.Orientation = o.orient or Enum.ParticleOrientation.FacingCamera
	e.EmissionDirection = o.dir or Enum.NormalId.Top
	if o.squash then
		e.Squash = o.squash
	end
	if o.flipbook then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	if o.locked then
		e.LockedToPart = true
	end
	e.Parent = parent
	return e
end
Fx.emitter = emitter

-- Emit `n` particles at a point (or from a part shape via o.shape). Cleans up after the longest lifetime.
function Fx.burst(cf: CFrame, n: number, o)
	o = o or {}
	local holder
	if o.shape then
		holder = anchor(cf, "Burst")
		holder.Size = o.shapeSize or Vector3.new(4, 0.2, 4)
	else
		holder = anchor(cf, "Burst")
	end
	local parent = holder
	if not o.shape then
		parent = Instance.new("Attachment")
		parent.Parent = holder
	end
	local e = emitter(parent, o)
	if o.shape then
		e.Shape = o.shape
		e.ShapeStyle = o.shapeStyle or Enum.ParticleEmitterShapeStyle.Surface
		e.ShapeInOut = o.inOut or Enum.ParticleEmitterShapeInOut.Outward
	end
	e:Emit(n)
	local maxLife = (o.lifetime and o.lifetime.Max or 0.5) + 0.2
	task.delay(maxLife, function()
		holder:Destroy()
	end)
	return e
end

-- One billboard sprite (hit stars, flashes, slash marks).
function Fx.sprite(pos: Vector3, o)
	o = o or {}
	local rot = o.rot or math.random(0, 359)
	Fx.burst(CFrame.new(pos), 1, {
		tex = o.tex or "glow",
		color = o.color,
		size = o.size,
		transparency = o.transparency,
		lifetime = NumberRange.new(o.life or 0.3),
		rotation = NumberRange.new(rot),
		rotSpeed = NumberRange.new(o.rotSpeed or 0),
		emit = o.emit or 1,
		bright = o.bright or 3,
		z = o.z or 1,
		orient = o.orient,
	})
end

-- The hit: blade-star pop (3 frames to full), a white flash, a slash-mark, sparks.
function Fx.hit(pos: Vector3, o)
	o = o or {}
	local P = o.pal or Fx.pal()
	local S = o.size or 8
	local life = o.life or 0.34
	Fx.sprite(pos, {
		tex = "glow",
		color = ColorSequence.new(P.core),
		size = seq({ { 0, S * 0.3 }, { 0.15, S * 0.6 }, { 1, S * 0.7 } }),
		transparency = seq({ { 0, 0 }, { 0.3, 0.4 }, { 1, 1 } }),
		life = 0.1,
		bright = 3,
		z = 2,
	})
	Fx.sprite(pos, {
		tex = "hitstar",
		color = cseq({ { 0, P.core }, { 0.12, P.hot }, { 0.35, P.body }, { 1, P.body } }),
		emit = 0.35,
		size = seq({ { 0, S * 0.35 }, { 0.09, S * 1.15 }, { 0.3, S * 0.95 }, { 1, S * 0.6 } }),
		transparency = seq({ { 0, 0 }, { 0.55, 0.05 }, { 1, 1 } }),
		life = life,
		bright = o.bright or 3,
		z = 3,
		rotSpeed = math.random(-40, 40),
	})
	Fx.sprite(pos, {
		tex = "hitstar",
		color = ColorSequence.new(P.edge),
		emit = 0,
		size = seq({ { 0, S * 0.5 }, { 0.12, S * 1.45 }, { 1, S * 1.2 } }),
		transparency = seq({ { 0, 0.2 }, { 0.5, 0.35 }, { 1, 1 } }),
		life = life * 1.1,
		bright = 1,
		z = 2.5,
	})
	if o.mark == true then
		Fx.sprite(pos, {
			tex = "crescent",
			color = cseq({ { 0, P.body }, { 1, P.edge } }),
			size = seq({ { 0, S * 0.5 }, { 0.15, S * 0.95 }, { 1, S * 1.05 } }),
			transparency = seq({ { 0, 0 }, { 0.4, 0.15 }, { 1, 1 } }),
			life = life * 0.8,
			bright = 1.8,
			z = 2.8,
		})
	end
	Fx.sparks(pos, o.sparks or 18, { pal = P, speed = o.sparkSpeed })
end

function Fx.sparks(pos: Vector3, n: number, o)
	o = o or {}
	local P = o.pal or Fx.pal()
	local sp = o.speed or NumberRange.new(45, 95)
	Fx.burst(CFrame.new(pos) * (o.dirCF or CFrame.identity), n, {
		tex = "spark",
		color = cseq({ { 0, P.core }, { 0.3, P.hot }, { 1, P.body } }),
		size = seq({ { 0, o.size or 0.9 }, { 1, 0 } }),
		transparency = seq({ { 0, 0 }, { 0.8, 0.1 }, { 1, 1 } }),
		lifetime = o.lifetime or NumberRange.new(0.18, 0.45),
		speed = sp,
		spread = o.spread or Vector2.new(180, 180),
		drag = o.drag or 7,
		accel = Vector3.new(0, o.gravity or -40, 0),
		orient = Enum.ParticleOrientation.VelocityParallel,
		bright = 3,
		z = 1.5,
		squash = seq({ { 0, -1.4 }, { 1, -0.6 } }),
		rotation = NumberRange.new(0),
	})
end

function Fx.petals(cf: CFrame, n: number, o)
	o = o or {}
	local P = o.pal or Fx.pal()
	Fx.burst(cf, n, {
		tex = "petal",
		color = cseq({ { 0, P.body }, { 1, P.edge } }),
		emit = 0,
		bright = 1.1,
		size = seq({ { 0, 0 }, { 0.08, (o.size or 0.75) * 0.6 }, { 0.85, (o.size or 0.75) * 0.5 }, { 1, 0 } }),
		transparency = seq({ { 0, 0 }, { 0.8, 0 }, { 1, 1 } }),
		lifetime = o.lifetime or NumberRange.new(0.9, 1.8),
		speed = o.speed or NumberRange.new(8, 26),
		spread = o.spread or Vector2.new(70, 70),
		drag = o.drag or 2.5,
		accel = o.accel or Vector3.new(0, -5, 0),
		rotSpeed = NumberRange.new(-260, 260),
		dir = o.dir,
		shape = o.shape,
		shapeSize = o.shapeSize,
		inOut = o.inOut,
		squash = seq({ { 0, 0.4 }, { 0.5, -0.4 }, { 1, 0.4 } }),
	})
end

function Fx.smoke(cf: CFrame, n: number, o)
	o = o or {}
	local _P = o.pal or Fx.pal()
	Fx.burst(cf, n, {
		tex = "smoke_sheet",
		flipbook = true,
		emit = 0,
		bright = o.bright or 1.2,
		color = ColorSequence.new(o.color or Color3.fromRGB(235, 228, 232)),
		size = seq({ { 0, (o.size or 4) * 0.6 }, { 1, (o.size or 4) * 1.3 } }),
		transparency = seq({ { 0, 0 }, { 1, 0 } }),
		lifetime = o.lifetime or NumberRange.new(0.55, 0.8),
		speed = o.speed or NumberRange.new(6, 16),
		spread = o.spread or Vector2.new(70, 10),
		drag = 4,
		accel = Vector3.new(0, 3, 0),
		rotation = NumberRange.new(0, 360),
		rotSpeed = NumberRange.new(-30, 30),
		shape = o.shape,
		shapeSize = o.shapeSize,
		dir = o.dir,
		z = -0.5,
	})
end

-- ------------------------------------------------------------------ ground decals (SurfaceGui, can glow)
-- A flat image on the floor: radius grows r0 -> r1 (ease out), spins, alpha envelope. glow=true ignores light.
function Fx.ground(pos: Vector3, o)
	o = o or {}
	local life = o.life or 1
	local y = Fx.floorY(pos) + (o.lift or 0.06)
	local part =
		anchor(CFrame.new(pos.X, y, pos.Z) * CFrame.Angles(0, math.rad(o.yaw or math.random(0, 359)), 0), "Ground")
	part.Size = Vector3.new(1, 0.02, 1)
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Top
	g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	g.CanvasSize = Vector2.new(1024, 1024)
	g.LightInfluence = if o.glow == false then 1 else 0
	g.Brightness = o.bright or 2
	g.AlwaysOnTop = false
	g.Parent = part
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.Image = tex(o.tex or "ring")
	img.ImageColor3 = o.color or Color3.new(1, 1, 1)
	img.Parent = g
	local r0, r1 = o.r0 or 1, o.r1 or 10
	local grow = o.growTime or life * 0.4
	local spin = o.spin or 0
	local fadeIn, fadeOut = o.fadeIn or 0.04, o.fadeOut or life * 0.5
	Fx.run(life, function(age)
		local r = r0 + (r1 - r0) * outExpo(age / grow)
		part.Size = Vector3.new(r * 2, 0.02, r * 2)
		img.Rotation = spin * age
		local a = remap(age, 0, fadeIn) * (1 - inCubic(remap(age, life - fadeOut, life)))
		img.ImageTransparency = 1 - a * (o.alpha or 1)
		if o.pulse then
			g.Brightness = (o.bright or 2) * (1 + o.pulse * math.max(0, 1 - age * 6))
		end
		return part.Parent == nil
	end, function()
		part:Destroy()
	end)
	return part
end

-- ------------------------------------------------------------------ lightning / crackle
function Fx.crackle(p0: Vector3, p1: Vector3, o)
	o = o or {}
	local P = o.pal or Fx.pal()
	local life = o.life or 0.25
	local n = o.points or 7
	local base = anchor(CFrame.new(p0), "Crackle")
	local atts, beams = {}, {}
	for i = 1, n do
		local a = Instance.new("Attachment")
		a.Parent = base
		atts[i] = a
	end
	for i = 1, n - 1 do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = atts[i], atts[i + 1]
		b.Texture = "" -- solid: thin-line textures blur away on narrow beams
		b.TextureMode = Enum.TextureMode.Stretch
		b.LightEmission, b.LightInfluence, b.Brightness = 1, 0, 4
		b.Color = cseq({ { 0, P.core }, { 1, P.hot } })
		b.FaceCamera = true
		b.Width0, b.Width1 = o.width or 0.35, o.width or 0.35
		b.ZOffset = 1
		b.Parent = base
		beams[i] = b
	end
	local d = p1 - p0
	local side = d:Cross(Vector3.yAxis)
	if side.Magnitude < 1e-3 then
		side = d:Cross(Vector3.xAxis)
	end
	side = side.Unit
	local up = d:Cross(side).Unit
	local last = -1
	Fx.run(life, function(age)
		local k = math.floor(age * 30)
		if k ~= last then
			last = k
			local amp = (o.amp or 0.25) * d.Magnitude
			for i = 1, n do
				local u = (i - 1) / (n - 1)
				local env = math.sin(math.pi * u)
				local off = side * (math.random() * 2 - 1) * amp * env + up * (math.random() * 2 - 1) * amp * 0.6 * env
				atts[i].WorldPosition = p0 + d * u + off
			end
			local on = math.random() < (1 - age / life) * 0.9 + 0.1
			for _, b in beams do
				b.Transparency = NumberSequence.new(if on then 0 else 1)
			end
		end
	end, function()
		base:Destroy()
	end)
end

-- ------------------------------------------------------------------ afterimage (ghost of the body, now)
function Fx.ghost(character: Model, o)
	o = o or {}
	local P = o.pal or Fx.pal()
	local life = o.life or 0.3
	local parts = {}
	for _, p in character:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and p.Name ~= "ClothTail" and p.Transparency < 0.99 then
			local ok, c = pcall(function()
				return p:Clone()
			end)
			if ok and c then
				for _, ch in c:GetChildren() do
					if not (ch:IsA("SpecialMesh") or ch:IsA("DataModelMesh")) then
						ch:Destroy()
					end
				end
				c.Anchored, c.CanCollide, c.CanQuery, c.CanTouch, c.CastShadow = true, false, false, false, false
				-- ForceField reads as a translucent shimmer of the body, not a solid red copy
				c.Material = Enum.Material.ForceField
				c.Color = o.color or P.body
				if c:IsA("MeshPart") then
					pcall(function()
						c.TextureID = ""
					end)
				end
				c.CFrame = p.CFrame
				c.Transparency = 0
				c.Parent = Fx.folder()
				table.insert(parts, { c, c.CFrame })
			end
		end
	end
	local drift = o.drift or Vector3.zero
	Fx.run(life, function(age)
		local k = outCubic(age / life)
		for _, it in parts do
			it[1].Transparency = k
			it[1].CFrame = it[2] + drift * k
		end
	end, function()
		for _, it in parts do
			it[1]:Destroy()
		end
	end)
end

-- ------------------------------------------------------------------ debris rocks (closed-form arcs)
function Fx.debris(pos: Vector3, n: number, o)
	o = o or {}
	local y0 = Fx.floorY(pos)
	local rocks = {}
	for _ = 1, n do
		local p = Instance.new("Part")
		local s = (o.size or 1) * (0.35 + math.random() * 0.8)
		p.Size = Vector3.new(s, s * (0.6 + math.random() * 0.5), s * (0.7 + math.random() * 0.5))
		p.Material = Enum.Material.Slate
		p.Color = o.color or Color3.fromRGB(58, 56, 62)
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Parent = Fx.folder()
		local a = math.random() * math.pi * 2
		local sp = (o.speed or 30) * (0.5 + math.random() * 0.7)
		local v = Vector3.new(math.cos(a) * sp * 0.6, sp * (0.7 + math.random() * 0.6), math.sin(a) * sp * 0.6)
		local spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 18
		table.insert(rocks, {
			p = p,
			v = v,
			spin = spin,
			start = Vector3.new(pos.X, y0 + 0.4, pos.Z) + Vector3.new(math.cos(a), 0, math.sin(a)) * (o.radius or 1.5),
			s = p.Size,
		})
	end
	local g = o.gravity or 110
	local life = o.life or 1.4
	Fx.run(life, function(age)
		for _, r in rocks do
			local pos2 = r.start + r.v * age + Vector3.new(0, -0.5 * g * age * age, 0)
			if pos2.Y < y0 + r.s.Y * 0.4 then
				pos2 = Vector3.new(pos2.X, y0 + r.s.Y * 0.4, pos2.Z)
			end
			local shrink = 1 - inCubic(remap(age, life * 0.6, life))
			r.p.Size = r.s * math.max(shrink, 0.01)
			r.p.CFrame = CFrame.new(pos2) * CFrame.Angles(r.spin.X * age, r.spin.Y * age, r.spin.Z * age)
		end
	end, function()
		for _, r in rocks do
			r.p:Destroy()
		end
	end)
end

-- ------------------------------------------------------------------ the blade's glowing edge (on while a move runs)
function Fx.bladeGlow(character: Model, on: boolean)
	local sword = character:FindFirstChild("CrimsonBlade")
	if not sword then
		return
	end
	if sword:GetAttribute("Dressed") then
		-- the mesh katana: its edge strip glows (the blade trail is Trail.luau's, from the blade's own path)
		for _, p in sword:GetDescendants() do
			if p:IsA("BasePart") and p:GetAttribute("Glow") then
				p:SetAttribute("T", if on then 0.02 else 0.55)
				if p.Transparency < 0.99 then
					p.Transparency = p:GetAttribute("T")
				end
			end
		end
		return
	end
	for _, b in sword:GetDescendants() do
		if b:IsA("Beam") or b:IsA("Trail") then
			b.Enabled = on
		end
	end
end

return Fx
