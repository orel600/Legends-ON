--!strict
-- The VFX toolkit pieces Nir's rebuilt effects are made of (NirFxConfig). Client only, cosmetic.
-- Each piece is created once per effect and then set every frame by the effect's own clock, the
-- way the sample page draws them (art/vfx/nir-ideas-3d), so the timing is the sample's:
--   particles  ParticleEmitter bursts, 4x4 flipbooks (flash, flame, smoke, wisp, ember)
--   sprites    BillboardGui images (glows, icons, flipbook frames held by hand)
--   beams      Beam lines and rings (a ring = four curved Beams), Trails
--   meshes     Ball / Cylinder / Wedge parts moved and faded by the clock (shells, domes, pillars,
--              spikes, shards, stones)
--   post       one ColorCorrection + camera shake (your own effects only) and one PointLight each
-- Nothing collides, is queried or casts shadows; everything is removed when its effect ends.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Cfg = require(ReplicatedStorage.Shared.Config.NirFxConfig)

local NirKit = {}

-- ===================================================================== maths (the sample's helpers)

function NirKit.clamp(x: number): number
	return math.clamp(x, 0, 1)
end
function NirKit.lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end
function NirKit.eo(k: number): number -- ease out cubic
	return 1 - (1 - k) ^ 3
end
function NirKit.sm(a: number, b: number, x: number): number -- smoothstep
	local k = math.clamp((x - a) / (b - a), 0, 1)
	return k * k * (3 - 2 * k)
end
function NirKit.rng(seed: number): () -> number
	local r = Random.new(seed)
	return function()
		return r:NextNumber()
	end
end

local clamp, lerp = NirKit.clamp, NirKit.lerp

-- ===================================================================== scope + clock

local fxFolder: Folder? = nil
function NirKit.folder(): Folder
	if fxFolder and fxFolder.Parent then
		return fxFolder
	end
	local f = Instance.new("Folder")
	f.Name = "NirFX"
	f.Parent = workspace
	fxFolder = f
	return f
end

export type Scope = { items: { Instance }, add: (self: Scope, item: Instance) -> Instance }

local function add(self: Scope, item: Instance): Instance
	table.insert(self.items, item)
	return item
end

function NirKit.scope(): Scope
	return { items = {}, add = add }
end

function NirKit.clear(scope: Scope)
	for _, item in scope.items do
		item:Destroy()
	end
	table.clear(scope.items)
end

-- Is this spot worth drawing for this client?
function NirKit.near(at: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - at).Magnitude <= Cfg.MaxDistance
end

-- Runs step(age, dt) every frame for `seconds` (or until it returns false), then clears the scope.
function NirKit.run(scope: Scope, seconds: number, step: (age: number, dt: number) -> boolean?): () -> ()
	local started = os.clock()
	local connection: RBXScriptConnection? = nil
	local function stop()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		NirKit.clear(scope)
	end
	connection = RunService.RenderStepped:Connect(function(dt: number)
		local age = os.clock() - started
		if age > seconds then
			stop()
			return
		end
		local ok, keep = pcall(step, age, dt)
		if not ok then
			warn(`[NirFX] {keep}`)
			stop()
		elseif keep == false then
			stop()
		end
	end)
	return stop
end

local function hidden(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Locked = true
end

-- An invisible anchored holder (for emitters, lights, billboards).
function NirKit.holder(scope: Scope, at: Vector3): Part
	local part = Instance.new("Part")
	part.Name = "NirFxHolder"
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	hidden(part)
	part.CFrame = CFrame.new(at)
	part.Parent = NirKit.folder()
	scope:add(part)
	return part
end

-- ===================================================================== particles

export type BurstOptions = {
	tex: string, -- a NirFxConfig.Textures key
	n: number,
	speed: number, -- studs / s (spread 0.5x - 1.3x, as the sample)
	life: number, -- seconds (0.7x - 1.3x)
	s0: number, -- size at birth / at death (studs, sample units)
	s1: number?,
	col: Color3,
	col2: Color3?,
	a: number?, -- opacity (the sample's a; over 1 = brighter)
	dir: Vector3?, -- the emission direction (default all round)
	spread: number?, -- 0..1 of a half-sphere around dir (default all round)
	hemi: boolean?, -- upper half only
	drag: number?,
	grav: number?, -- studs / s^2, + = up
	delay: number?, -- particles are born over this many seconds
	inward: number?, -- gather: born on a sphere of this radius, flying to the centre
	additive: boolean?, -- default true (false = dark smoke, normal blend)
	flipbook: boolean?, -- default true (play the 4x4 sheet over each particle's life)
	fadeAt: number?, -- the life share where it starts to fade (default 0.6)
	spin: number?,
	stretch: number?, -- sparks: longer along their motion
}

local function sequence(points: { { number } }): NumberSequence
	local keys = {}
	for _, p in points do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(keys)
end

-- One burst at `at` (fire and forget). The holder goes with the scope or after its life.
function NirKit.burst(scope: Scope, at: Vector3, o: BurstOptions)
	local texture = (Cfg.Textures :: any)[o.tex]
	if type(texture) ~= "string" or texture == "" or o.n <= 0 then
		return
	end
	local holder = NirKit.holder(scope, at)
	if o.dir and o.dir.Magnitude > 1e-3 then
		holder.CFrame = CFrame.lookAt(at, at + o.dir) * CFrame.Angles(-math.pi / 2, 0, 0) -- Top = dir
	end
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Enabled = false
	e.LightEmission = if o.additive == false then 0 else 1
	e.LightInfluence = 0
	e.Brightness = math.max(1, o.a or 1)
	e.Color = ColorSequence.new(o.col, o.col2 or o.col)
	local alpha = math.clamp(o.a or 1, 0, 1)
	local fadeAt = o.fadeAt or 0.6
	e.Transparency = sequence({ { 0, 1 - alpha }, { fadeAt, 1 - alpha }, { 1, 1 } })
	e.Size = sequence({ { 0, o.s0 * 0.5 }, { 1, (o.s1 or o.s0) * 0.5 } })
	e.Lifetime = NumberRange.new(o.life * 0.7, o.life * 1.3)
	e.Speed = NumberRange.new(o.speed * 0.5, o.speed * 1.3)
	e.Drag = o.drag or 0
	e.Acceleration = Vector3.new(0, o.grav or 0, 0)
	e.EmissionDirection = Enum.NormalId.Top
	if o.spread then
		local deg = 90 * o.spread
		e.SpreadAngle = Vector2.new(deg, deg)
	elseif o.hemi then
		e.SpreadAngle = Vector2.new(90, 90)
	else
		e.SpreadAngle = Vector2.new(180, 180)
	end
	if o.inward then
		e.Shape = Enum.ParticleEmitterShape.Sphere
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
		holder.Size = Vector3.one * (o.inward * 2)
		e.Speed = NumberRange.new(o.inward / o.life)
	end
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-(o.spin or 0) * 57, (o.spin or 0) * 57)
	if o.stretch and o.stretch > 1 then
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Squash = sequence({ { 0, -(o.stretch - 1) * 0.6 }, { 1, -(o.stretch - 1) * 0.6 } })
	end
	if o.flipbook ~= false then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	e.Parent = holder
	local delay = o.delay or 0
	if delay > 0.02 then
		e.Rate = o.n / delay
		e.Enabled = true
		task.delay(delay, function()
			e.Enabled = false
		end)
	else
		e:Emit(o.n)
	end
	task.delay(delay + o.life * 1.3 + 0.1, function()
		holder:Destroy()
	end)
end

-- ===================================================================== sprites (billboard images)

export type Sprite = {
	gui: BillboardGui,
	image: ImageLabel,
	holder: Part,
	set: (self: Sprite, at: Vector3, size: number, color: Color3, alpha: number, frame: number?) -> (),
}

local function setSprite(self: Sprite, at: Vector3, size: number, color: Color3, alpha: number, frame: number?)
	self.holder.CFrame = CFrame.new(at)
	self.gui.Size = UDim2.fromScale(size, size)
	self.image.ImageColor3 = color
	self.image.ImageTransparency = 1 - clamp(alpha)
	self.gui.Enabled = alpha > 0.01 and size > 0.01
	if frame then
		local f = math.clamp(math.floor(frame), 0, 15)
		local cell = self.image:GetAttribute("Cell") :: number
		self.image.ImageRectOffset = Vector2.new((f % 4) * cell, math.floor(f / 4) * cell)
	end
end

-- tex: a NirFxConfig.Textures key; atlasPx = the sheet's size when it is a 4x4 sheet.
function NirKit.sprite(scope: Scope, tex: string, atlasPx: number?, onTop: boolean?): Sprite?
	local texture = (Cfg.Textures :: any)[tex]
	if type(texture) ~= "string" or texture == "" then
		return nil
	end
	local holder = NirKit.holder(scope, Vector3.zero)
	local gui = Instance.new("BillboardGui")
	gui.LightInfluence = 0
	gui.AlwaysOnTop = onTop == true
	gui.MaxDistance = Cfg.MaxDistance
	gui.Enabled = false
	gui.Adornee = holder
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Image = texture
	if atlasPx then
		local cell = atlasPx / 4
		image:SetAttribute("Cell", cell)
		image.ImageRectSize = Vector2.new(cell, cell)
	end
	image.Parent = gui
	gui.Parent = holder
	return { gui = gui, image = image, holder = holder, set = setSprite }
end

-- ===================================================================== beams

local function attachment(scope: Scope): Attachment
	local a = Instance.new("Attachment")
	a.Parent = workspace.Terrain
	scope:add(a)
	return a
end

local function newBeam(scope: Scope, a0: Attachment, a1: Attachment): Beam
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.FaceCamera = true
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Segments = 12
	b.Enabled = false
	b.Parent = a0
	scope:add(b)
	return b
end

local function fade(alpha: number): NumberSequence
	return NumberSequence.new(1 - clamp(alpha))
end

local function brightness(alpha: number): number
	return math.max(1, alpha) * 1.5
end

-- A straight glowing line (the sample's beam(): a bright core in a soft wider glow).
export type Line = {
	a0: Attachment,
	a1: Attachment,
	core: Beam,
	glow: Beam,
	set: (self: Line, p0: Vector3, p1: Vector3, width: number, color: Color3, alpha: number) -> (),
}

local function setLine(self: Line, p0: Vector3, p1: Vector3, width: number, color: Color3, alpha: number)
	local on = alpha > 0.01 and width > 0.01 and (p1 - p0).Magnitude > 0.02
	self.core.Enabled = on
	self.glow.Enabled = on
	if not on then
		return
	end
	self.a0.WorldPosition = p0
	self.a1.WorldPosition = p1
	self.core.Width0, self.core.Width1 = width * 0.35, width * 0.35
	self.glow.Width0, self.glow.Width1 = width, width
	self.core.Color = ColorSequence.new(Color3.new(1, 1, 1):Lerp(color, 0.35))
	self.glow.Color = ColorSequence.new(color)
	self.core.Transparency = fade(alpha)
	self.glow.Transparency = fade(alpha * 0.55)
	self.core.Brightness = brightness(alpha)
	self.glow.Brightness = brightness(alpha)
end

function NirKit.line(scope: Scope): Line
	local a0, a1 = attachment(scope), attachment(scope)
	return { a0 = a0, a1 = a1, core = newBeam(scope, a0, a1), glow = newBeam(scope, a0, a1), set = setLine }
end

-- A ring of light (the sample's ring(), a Mesh ring tweened open): four curved Beams make the circle,
-- a thin bright one and a wider soft one. normal = the ring's axis (default up: flat on the ground).
export type Ring = {
	points: { Attachment },
	core: { Beam },
	glow: { Beam },
	set: (self: Ring, center: Vector3, radius: number, color: Color3, alpha: number, w: number, normal: Vector3?) -> (),
}

local KAPPA = 0.5523 -- a quarter circle as a cubic curve

local function setRing(
	self: Ring,
	center: Vector3,
	radius: number,
	color: Color3,
	alpha: number,
	w: number,
	normal: Vector3?
)
	local on = alpha > 0.01 and radius > 0.02
	for i = 1, 4 do
		self.core[i].Enabled = on
		self.glow[i].Enabled = on
	end
	if not on then
		return
	end
	local n = if normal and normal.Magnitude > 1e-3 then normal.Unit else Vector3.yAxis
	local helper = if math.abs(n.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
	local u = helper:Cross(n).Unit
	local v = n:Cross(u).Unit
	for i = 1, 4 do
		local angle = (i - 1) * math.pi / 2
		local p = center + (u * math.cos(angle) + v * math.sin(angle)) * radius
		local tangent = -u * math.sin(angle) + v * math.cos(angle)
		self.points[i].WorldCFrame = CFrame.fromMatrix(p, tangent, n)
	end
	local width = math.max(0.12, 1.8 * w * radius)
	for i = 1, 4 do
		local core, glow = self.core[i], self.glow[i]
		core.CurveSize0, core.CurveSize1 = KAPPA * radius, KAPPA * radius
		glow.CurveSize0, glow.CurveSize1 = KAPPA * radius, KAPPA * radius
		core.Width0, core.Width1 = width * 0.4, width * 0.4
		glow.Width0, glow.Width1 = width * 1.6, width * 1.6
		core.Color = ColorSequence.new(Color3.new(1, 1, 1):Lerp(color, 0.4))
		glow.Color = ColorSequence.new(color)
		core.Transparency = fade(alpha)
		glow.Transparency = fade(alpha * 0.5)
		core.Brightness = brightness(alpha)
		glow.Brightness = brightness(alpha)
	end
end

function NirKit.ring(scope: Scope): Ring
	local points = { attachment(scope), attachment(scope), attachment(scope), attachment(scope) }
	local core, glow = {}, {}
	for i = 1, 4 do
		local a0, a1 = points[i], points[i % 4 + 1]
		core[i] = newBeam(scope, a0, a1)
		glow[i] = newBeam(scope, a0, a1)
	end
	return { points = points, core = core, glow = glow, set = setRing }
end

-- A crescent arc opening along a swing (Ember Slash B): three curved Beams following a circle in the
-- plane `frame` (its XZ plane, centre = frame.Position), from angle 0 to `open` * arc. The leading
-- third goes white-hot.
export type Arc = {
	points: { Attachment },
	beams: { Beam },
	set: (
		self: Arc,
		frame: CFrame,
		radius: number,
		arc: number,
		open: number,
		thick: number,
		color: Color3,
		hot: Color3,
		alpha: number
	) -> (),
}

local function setArc(
	self: Arc,
	frame: CFrame,
	radius: number,
	arc: number,
	open: number,
	thick: number,
	color: Color3,
	hot: Color3,
	alpha: number
)
	local on = alpha > 0.01 and open > 0.01
	for _, b in self.beams do
		b.Enabled = on
	end
	if not on then
		return
	end
	local span = arc * clamp(open)
	local step = span / 3
	local k = 4 / 3 * math.tan(step / 4) * radius
	for i = 1, 4 do
		local angle = (i - 1) * step
		local p = frame:PointToWorldSpace(Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius))
		local tangent = frame:VectorToWorldSpace(Vector3.new(-math.sin(angle), 0, math.cos(angle)))
		self.points[i].WorldCFrame = CFrame.fromMatrix(p, tangent, frame.UpVector)
	end
	for i = 1, 3 do
		local b = self.beams[i]
		b.CurveSize0, b.CurveSize1 = k, k
		local lead0, lead1 = (i - 1) / 3, i / 3 -- share of the open arc: the head is i = 3
		b.Width0 = thick * (0.35 + 0.65 * lead0)
		b.Width1 = thick * (0.35 + 0.65 * lead1)
		b.Color = ColorSequence.new(color:Lerp(hot, lead0 * lead0), color:Lerp(hot, lead1 * lead1))
		b.Transparency = NumberSequence.new(1 - clamp(alpha * (0.35 + lead0)), 1 - clamp(alpha * (0.35 + lead1)))
		b.Brightness = brightness(alpha)
	end
end

function NirKit.arc(scope: Scope): Arc
	local points = { attachment(scope), attachment(scope), attachment(scope), attachment(scope) }
	local beams = {}
	for i = 1, 3 do
		beams[i] = newBeam(scope, points[i], points[i + 1])
	end
	return { points = points, beams = beams, set = setArc }
end

-- A Trail between two attachments that the effect moves each frame (a ribbon behind it).
export type Ribbon = {
	a0: Attachment,
	a1: Attachment,
	trail: Trail,
	set: (self: Ribbon, top: Vector3, bottom: Vector3) -> (),
}

local function setRibbon(self: Ribbon, top: Vector3, bottom: Vector3)
	self.a0.WorldPosition = top
	self.a1.WorldPosition = bottom
end

function NirKit.ribbon(scope: Scope, seconds: number, head: Color3, tail: Color3, alpha: number): Ribbon
	local a0, a1 = attachment(scope), attachment(scope)
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = seconds
	trail.Color = ColorSequence.new(head, tail)
	trail.Transparency = NumberSequence.new(1 - clamp(alpha), 1)
	trail.WidthScale = NumberSequence.new(1, 0.2)
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Brightness = brightness(alpha)
	trail.FaceCamera = true
	trail.MinLength = 0.05
	trail.Parent = a0
	scope:add(trail)
	return { a0 = a0, a1 = a1, trail = trail, set = setRibbon }
end

-- ===================================================================== meshes (parts moved by the clock)

local function fxPart(scope: Scope, shape: Enum.PartType, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = "NirFxMesh"
	part.Shape = shape
	part.Material = material
	part.Size = Vector3.one
	part.Transparency = 1
	hidden(part)
	part.Parent = NirKit.folder()
	scope:add(part)
	return part
end

-- A shell (the sample's sphere(): a fresnel shell, `hex` = an energy pattern, `core` = a bright
-- centre). The shell is a ForceField ball (rim-lit, shimmering); the core a Neon ball inside.
export type Shell = {
	shell: Part,
	core: Part,
	set: (self: Shell, at: Vector3, radius: number, color: Color3, alpha: number, core: number?, squash: number?) -> (),
}

local function setShell(
	self: Shell,
	at: Vector3,
	radius: number,
	color: Color3,
	alpha: number,
	core: number?,
	squash: number?
)
	local r = math.max(radius, 0.05)
	local sy = squash or 1
	self.shell.CFrame = CFrame.new(at)
	self.shell.Size = Vector3.new(r * 2, r * 2 * sy, r * 2)
	self.shell.Color = color
	self.shell.Transparency = 1 - clamp(alpha * 0.85)
	local c = (core or 0) * alpha
	self.core.CFrame = CFrame.new(at)
	self.core.Size = Vector3.new(r, r * sy, r) * 0.9
	self.core.Color = Color3.new(1, 1, 1):Lerp(color, 0.3)
	self.core.Transparency = 1 - clamp(c * 0.8)
end

function NirKit.shell(scope: Scope, dark: boolean?): Shell
	local shell = fxPart(scope, Enum.PartType.Ball, if dark then Enum.Material.Glass else Enum.Material.ForceField)
	local core = fxPart(scope, Enum.PartType.Ball, if dark then Enum.Material.SmoothPlastic else Enum.Material.Neon)
	return { shell = shell, core = core, set = setShell }
end

-- A column of light (the sample's pillar()): a ForceField cylinder standing on `base`.
export type Pillar = {
	part: Part,
	set: (self: Pillar, base: Vector3, radius: number, height: number, color: Color3, alpha: number) -> (),
}

local function setPillar(self: Pillar, base: Vector3, radius: number, height: number, color: Color3, alpha: number)
	local h = math.max(height, 0.05)
	self.part.CFrame = CFrame.new(base + Vector3.yAxis * (h / 2)) * CFrame.Angles(0, 0, math.pi / 2)
	self.part.Size = Vector3.new(h, radius * 2, radius * 2)
	self.part.Color = color
	self.part.Transparency = 1 - clamp(alpha * 0.8)
end

function NirKit.pillar(scope: Scope): Pillar
	return { part = fxPart(scope, Enum.PartType.Cylinder, Enum.Material.ForceField), set = setPillar }
end

-- An ice / dark spike (the sample's thorn(), a cone MeshPart): two crossed wedges along `dir`.
export type Spike = {
	a: WedgePart,
	b: WedgePart,
	set: (self: Spike, base: Vector3, dir: Vector3, length: number, width: number) -> (),
}

local function setSpike(self: Spike, base: Vector3, dir: Vector3, length: number, width: number)
	local on = length > 0.02
	self.a.Transparency = if on then 0.08 else 1
	self.b.Transparency = if on then 0.08 else 1
	if not on then
		return
	end
	local up = dir.Unit
	local helper = if math.abs(up.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
	local right = helper:Cross(up).Unit
	local back = right:Cross(up).Unit
	local w = 0.44 * width
	local mid = base + up * (length / 2)
	-- a wedge's slope rises toward its -Z face: point the slope's top along `up`
	local cf = CFrame.fromMatrix(mid, right, back, -up)
	self.a.Size = Vector3.new(w, w, length)
	self.a.CFrame = cf * CFrame.Angles(0, 0, 0)
	self.b.Size = Vector3.new(w, w, length)
	self.b.CFrame = cf * CFrame.Angles(0, 0, math.pi / 2)
end

function NirKit.spike(scope: Scope, color: Color3, material: Enum.Material?): Spike
	local function wedge(): WedgePart
		local w = Instance.new("WedgePart")
		w.Name = "NirFxSpike"
		w.Material = material or Enum.Material.Ice
		w.Color = color
		w.Transparency = 1
		hidden(w)
		w.Parent = NirKit.folder()
		scope:add(w)
		return w
	end
	return { a = wedge(), b = wedge(), set = setSpike }
end

-- Thrown pieces, fire and forget (the sample's shardBurst / rockBurst): dark-red glowing shards or
-- stones flying out with drag and gravity, shrinking at the end.
export type ThrowOptions = {
	n: number,
	seed: number,
	speed: number,
	up: number?, -- stones: upward speed (shards fly all round)
	size: number,
	life: number,
	color: Color3,
	material: Enum.Material,
}

function NirKit.throw(at: Vector3, o: ThrowOptions)
	local scope = NirKit.scope()
	local r = NirKit.rng(o.seed)
	local pieces = {}
	for _ = 1, o.n do
		local th = r() * math.pi * 2
		local ph = math.acos(1 - r() * 2)
		local sp = o.speed * (0.5 + 0.7 * r())
		local dir = if o.up
			then Vector3.new(math.cos(th), 0, math.sin(th))
			else Vector3.new(math.sin(ph) * math.cos(th), math.cos(ph), math.sin(ph) * math.sin(th))
		local part = fxPart(scope, Enum.PartType.Block, o.material)
		part.Color = o.color
		part.Transparency = 0
		local s = o.size * (0.5 + r())
		table.insert(pieces, {
			part = part,
			dir = dir,
			sp = sp,
			up = if o.up then o.up * (0.6 + 0.6 * r()) else 0,
			s = s,
			spin = Vector3.new(r() - 0.5, r() - 0.5, r() - 0.5) * 14,
		})
	end
	NirKit.run(scope, o.life, function(age: number)
		local k = age / o.life
		local shrink = 1 - NirKit.sm(0.6, 1, k)
		for _, p in pieces do
			local pos: Vector3
			if o.up then
				local y = math.max(p.up * age - 4.9 * age * age, 0)
				pos = at + p.dir * p.sp * age + Vector3.yAxis * (y + p.s * 0.5)
			else
				local dd = (1 - math.exp(-3 * age)) / 3
				pos = at + p.dir * p.sp * dd + Vector3.yAxis * (-4 * age * age)
			end
			local spin = p.spin * age
			p.part.Size = Vector3.new(p.s, p.s * (if o.up then 1 else 2.2), p.s) * math.max(shrink, 0.02)
			p.part.CFrame = CFrame.new(pos) * CFrame.Angles(spin.X, spin.Y, spin.Z)
		end
		return nil
	end)
end

-- A flat textured decal on the ground (the sample's frost decal): grows in by `reveal`.
export type GroundDecal = {
	part: Part,
	decal: Decal,
	set: (self: GroundDecal, at: Vector3, radius: number, color: Color3, alpha: number) -> (),
}

local function setGround(self: GroundDecal, at: Vector3, radius: number, color: Color3, alpha: number)
	self.part.CFrame = CFrame.new(at + Vector3.yAxis * 0.06)
	self.part.Size = Vector3.new(radius * 2, 0.05, radius * 2)
	self.decal.Color3 = color
	self.decal.Transparency = 1 - clamp(alpha)
end

function NirKit.ground(scope: Scope, tex: string): GroundDecal?
	local texture = (Cfg.Textures :: any)[tex]
	if type(texture) ~= "string" or texture == "" then
		return nil
	end
	local part = fxPart(scope, Enum.PartType.Block, Enum.Material.SmoothPlastic)
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Top
	decal.Texture = texture
	decal.Parent = part
	return { part = part, decal = decal, set = setGround }
end

-- ===================================================================== light, text, glow

export type Light = {
	holder: Part,
	light: PointLight,
	set: (self: Light, at: Vector3, color: Color3, power: number) -> (),
}

local function setLight(self: Light, at: Vector3, color: Color3, power: number)
	self.holder.CFrame = CFrame.new(at)
	self.light.Color = color
	self.light.Brightness = Cfg.LightPower * power
	self.light.Enabled = power > 0.02
end

function NirKit.light(scope: Scope): Light
	local holder = NirKit.holder(scope, Vector3.zero)
	local light = Instance.new("PointLight")
	light.Range = Cfg.LightRange
	light.Shadows = false
	light.Enabled = false
	light.Parent = holder
	return { holder = holder, light = light, set = setLight }
end

-- Floating text (BillboardGui): "+45", "SLASH!".
export type Label = {
	gui: BillboardGui,
	label: TextLabel,
	holder: Part,
	set: (self: Label, at: Vector3, height: number, alpha: number) -> (),
}

local function setLabel(self: Label, at: Vector3, height: number, alpha: number)
	self.holder.CFrame = CFrame.new(at)
	self.gui.Size = UDim2.fromScale(height * 4, height)
	self.label.TextTransparency = 1 - clamp(alpha)
	self.label.TextStrokeTransparency = 1 - clamp(alpha) * 0.7
	self.gui.Enabled = alpha > 0.01
end

function NirKit.label(scope: Scope, text: string, color: Color3): Label
	local holder = NirKit.holder(scope, Vector3.zero)
	local gui = Instance.new("BillboardGui")
	gui.LightInfluence = 0
	gui.MaxDistance = Cfg.MaxDistance
	gui.Enabled = false
	gui.Adornee = holder
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.Text = text
	label.Parent = gui
	gui.Parent = holder
	return { gui = gui, label = label, holder = holder, set = setLabel }
end

-- A model glowing a colour (the sample's emissive glow on a monster or hero): its own Highlight is
-- recoloured when it has one (two Highlights on one model fight), else a short-lived one.
type GlowState = {
	highlight: Highlight,
	own: boolean,
	color: Color3,
	fill: number,
	depth: Enum.HighlightDepthMode,
	level: number,
}
local glows: { [Model]: GlowState } = {}

function NirKit.glow(model: Model, color: Color3, k: number)
	local state = glows[model]
	if not state then
		if k <= 0.01 then
			return
		end
		local existing = model:FindFirstChildWhichIsA("Highlight", true)
		if existing and (existing.Adornee == nil or existing.Adornee == model) then
			state = {
				highlight = existing,
				own = false,
				color = existing.FillColor,
				fill = existing.FillTransparency,
				depth = existing.DepthMode,
				level = 0,
			}
		else
			local h = Instance.new("Highlight")
			h.Name = "NirFxGlow"
			h.OutlineTransparency = 1
			h.FillTransparency = 1
			h.Adornee = model
			h.Parent = model
			state = { highlight = h, own = true, color = h.FillColor, fill = 1, depth = h.DepthMode, level = 0 }
		end
		glows[model] = state
	end
	local s = state :: GlowState
	s.level = math.max(s.level, k)
	s.highlight.FillColor = s.color:Lerp(color, clamp(s.level * 2))
	s.highlight.FillTransparency = lerp(s.fill, 0.1, clamp(s.level))
end

-- ===================================================================== post (your own effects only)

local post = { tint = Color3.new(1, 1, 1), tintAmt = 0, sat = 0, con = 0 }

-- Adds this frame's grade (the strongest wins). tintAmt 0..1, sat = -1..0, con = 0..1.
function NirKit.post(tint: Color3, tintAmt: number, sat: number?, con: number?)
	if tintAmt > post.tintAmt then
		post.tint = tint
		post.tintAmt = tintAmt
	end
	post.sat = math.min(post.sat, sat or 0)
	post.con = math.max(post.con, con or 0)
end

local correction: ColorCorrectionEffect? = nil

function NirKit.start()
	RunService:BindToRenderStep("NirFxFrame", Enum.RenderPriority.Last.Value, function()
		-- the glows set this frame stay; the rest go back to what they were
		for model, s in glows do
			if s.level <= 0.01 or not model.Parent then
				if s.own then
					s.highlight:Destroy()
				else
					s.highlight.FillColor = s.color
					s.highlight.FillTransparency = s.fill
				end
				glows[model] = nil
			else
				s.level = 0
			end
		end
		local cc = correction
		if not cc or not cc.Parent then
			local made = Instance.new("ColorCorrectionEffect")
			made.Name = "NirFxPost"
			made.Parent = Lighting
			correction = made
			cc = made
		end
		local c = cc :: ColorCorrectionEffect
		c.Enabled = post.tintAmt > 0.005 or post.sat < -0.005 or post.con > 0.005
		c.TintColor = Color3.new(1, 1, 1):Lerp(post.tint, post.tintAmt)
		c.Saturation = post.sat
		c.Contrast = post.con
		post.tintAmt, post.sat, post.con = 0, 0, 0
	end)
end

return NirKit
