--!strict
-- The Mage's picked moves (MG1-MG9, style A "stone tablets", set frost, look 2 neon toon), rebuilt 1:1 from the
-- approved sample in real Roblox systems, the way the Tank (TankRune) and the Warrior (WarriorRune) were. Source:
-- art/vfx/class-preview-3d mage.js (style A paths) + engine.js (burst, rockBurst, crunch, ring, beam, sphere,
-- slab; look 2 = toonHits + the inverted frames). The sample is immediate-mode (fx(t) draws every frame),
-- so this is too: MageFX calls MageRune.frame(cast, tau) each frame with the cast's sample clock and every layer
-- is redrawn from pools. Systems:
--   letters, shards, circles, rings    flat parts with a SurfaceGui on both faces (sprites: the letter atlas cut
--                                      by ImageRectOffset, the 3 circle images, the banded ring sheet)
--   streaks, chains of light, trails   Beams with banded strips
--   stone slabs, rocks, tablets        Blender meshes (MageSlab, MageRock) and slate blocks
--   spheres, dark cores                Neon balls, a black ball with a painted rim
--   flash, smoke, embers, shards       ParticleEmitter:Emit with the sample's sprites (event beats, once each)
--   toon impact volumes                the sample's crown, cup, jagged ring and spikes (the Tank's uploads)
--   post                               MageFX: the sample's grade, its 2 inverted frames, the camera kick
-- Sample frame: the hero at MH = (-4, 0, 0) facing +x (right = +z). A sample point maps into the caster's frame
-- or, past the move's split, into the target's frame (the same split the old sheets used: tools/mage-render).
-- Client only, cosmetic: no gameplay number is read or set.

local AssetService = game:GetService("AssetService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Cfg = require(ReplicatedStorage.Shared.Config.MageFXConfig)

local R = Cfg.Rune
local MageRune = {}

local TAU = math.pi * 2
local UP = Vector3.yAxis
local S: number = Cfg.StudsScale

-- Studio film only: ReplicatedStorage attribute "MageFXSolo" = "particles" | "sprites" | "beams" | "meshes" |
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
local function win(t: number, a: number, b: number): boolean
	return t >= a and t < b
end
local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end
local function img(id: number): string
	return `rbxassetid://{id}`
end
local function rngOf(seed: number): () -> number
	local r = Random.new(seed)
	return function()
		return r:NextNumber()
	end
end
-- the sample's basis(N): R x U = N
local function basis(N: Vector3): (Vector3, Vector3, Vector3)
	N = N.Unit
	local up = if math.abs(N.Y) > 0.95 then V(0, 0, -1) else UP
	local Rv = up:Cross(N).Unit
	return Rv, N:Cross(Rv).Unit, N
end
local function rotAbout(v: Vector3, axis: Vector3, angle: number): Vector3
	if axis.Magnitude < 1e-4 then
		return v
	end
	return CFrame.fromAxisAngle(axis.Unit, angle):VectorToWorldSpace(v)
end

-- PALETTE (frost, look 2): the neon toon bands turn the sample's glowing letters icy, its hot cores black
local ICE: Color3 = R.Ice
local HOT: Color3 = R.Hot
local DARK: Color3 = R.Dark
local STONE: Color3 = R.Stone

-- LETTER ATLAS (tex_m.py: 8 x 8 cells of 128 px in a 1024 atlas, mage.js ATL_CHARS order) -----------------------
local CHARS = "אבגדהוזחטיכךלמםנןסעפףצץקרשת✚0123456789'!"
local CELL = 128
local cellOf: { [string]: number } = {}
do
	local k = 0
	for _, code in utf8.codes(CHARS) do
		cellOf[utf8.char(code)] = k
		k += 1
	end
end
local function chars(str: string): { string }
	local out = {}
	for _, code in utf8.codes(str) do
		table.insert(out, utf8.char(code))
	end
	return out
end

-- THE CAST'S FRAME ---------------------------------------------------------------------------------------------

export type Frame = {
	cS: Vector3, -- the sample's caster anchor (floor)
	tS: Vector3?, -- the sample's target anchor (floor)
	sf: Vector3, -- sample forward
	sr: Vector3, -- sample right
	split: number, -- sample units past the caster where the target frame begins
	cW: Vector3, -- world caster anchor (feet)
	tW: Vector3?, -- world target anchor (feet)
	f: Vector3, -- world forward (flat)
	r: Vector3, -- world right
	orbS: Vector3, -- the staff crystal in sample space
}

-- sample point -> world point
local function W(F: Frame, p: Vector3): Vector3
	local d = p - F.cS
	local base = F.cW
	if F.tS and F.tW and d:Dot(F.sf) > F.split then
		d = p - F.tS
		base = F.tW
	end
	return base + F.f * (d:Dot(F.sf) * S) + UP * (p.Y * S) + F.r * (d:Dot(F.sr) * S)
end
-- sample direction -> world direction (unit length kept)
local function Wd(F: Frame, v: Vector3): Vector3
	return F.f * v:Dot(F.sf) + UP * v.Y + F.r * v:Dot(F.sr)
end

-- POOLS ---------------------------------------------------------------------------------------------------------

type Quad = { part: Part, guis: { SurfaceGui }, dark: { ImageLabel }, glow: { ImageLabel }, on: boolean }
type BeamP = { part: Part, a0: Attachment, a1: Attachment, beam: Beam, on: boolean }
type Solid = { part: BasePart, on: boolean, rim: ImageLabel? }
type Glow = { part: Part, gui: BillboardGui, image: ImageLabel, on: boolean }

type State = {
	folder: Folder,
	F: Frame,
	t: number,
	quads: { Quad },
	nq: number,
	beams: { BeamP },
	nb: number,
	balls: { Solid },
	nball: number,
	cores: { Solid },
	ncore: number,
	slabs: { Solid },
	nslab: number,
	boxes: { Solid },
	nbox: number,
	cyls: { Solid },
	ncyl: number,
	glows: { Glow },
	ng: number,
	fired: { [string]: boolean },
	low: boolean,
	isLocal: boolean,
}

local function newQuad(folder: Instance): Quad
	local p = Instance.new("Part")
	p.Name = "MageRune"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 0.05)
	local q: Quad = { part = p, guis = {}, dark = {}, glow = {}, on = true }
	for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.LightInfluence = 0
		g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		g.CanvasSize = Vector2.new(256, 256)
		g.ClipsDescendants = false
		g.ResetOnSpawn = false
		g.Parent = p
		local d = Instance.new("ImageLabel")
		d.BackgroundTransparency = 1
		d.AnchorPoint = Vector2.new(0.5, 0.5)
		d.Position = UDim2.fromScale(0.5, 0.5)
		d.ZIndex = 1
		d.Parent = g
		local l = Instance.new("ImageLabel")
		l.BackgroundTransparency = 1
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(0.5, 0.5)
		l.ZIndex = 2
		l.Parent = g
		table.insert(q.guis, g)
		table.insert(q.dark, d)
		table.insert(q.glow, l)
	end
	p.Parent = folder
	return q
end

type QuadO = {
	image: string,
	rect: { number }?, -- {x, y, w, h} pixels of the image (back face); nil = whole image
	front: { number }?, -- the front face's rect (mirrored slices); defaults to rect
	glowCol: Color3,
	glowA: number,
	glowScale: number?,
	darkCol: Color3?,
	darkA: number?,
	darkScale: number?,
	bright: number?,
}

-- a flat sprite at world `pos` with axes R (right), U (up): w x h studs
local function quad(st: State, kind: string, pos: Vector3, Rv: Vector3, Uv: Vector3, w: number, h: number, o: QuadO)
	if not shown(kind) or w < 0.02 or h < 0.02 or o.glowA <= 0.01 then
		return
	end
	st.nq += 1
	local q = st.quads[st.nq]
	if not q then
		q = newQuad(st.folder)
		st.quads[st.nq] = q
	end
	local N = Rv:Cross(Uv)
	if N.Magnitude < 1e-4 then
		return
	end
	q.part.Size = Vector3.new(w, h, 0.05)
	q.part.CFrame = CFrame.fromMatrix(pos, Rv.Unit, Uv.Unit, N.Unit)
	for i = 1, 2 do
		local g = q.guis[i]
		local rect = if i == 2 then (o.front or o.rect) else o.rect
		g.Brightness = o.bright or 1
		g.Enabled = true
		local l, d = q.glow[i], q.dark[i]
		l.Image = o.image
		if rect then
			l.ImageRectOffset = Vector2.new(rect[1], rect[2])
			l.ImageRectSize = Vector2.new(rect[3], rect[4])
		else
			l.ImageRectOffset = Vector2.zero
			l.ImageRectSize = Vector2.zero
		end
		local gs = o.glowScale or 1
		l.Size = UDim2.fromScale(gs, gs)
		l.ImageColor3 = o.glowCol
		l.ImageTransparency = 1 - clamp(o.glowA)
		if o.darkCol and (o.darkA or 0) > 0.01 then
			d.Visible = true
			d.Image = o.image
			d.ImageRectOffset = l.ImageRectOffset
			d.ImageRectSize = l.ImageRectSize
			local ds = o.darkScale or 1
			d.Size = UDim2.fromScale(ds, ds)
			d.ImageColor3 = o.darkCol
			d.ImageTransparency = 1 - clamp(o.darkA or 0)
		else
			d.Visible = false
		end
	end
	q.on = true
end

local function newBeam(st: State, tex: number): BeamP
	local p = Instance.new("Part")
	p.Name = "MageRuneBeam"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.one * 0.1
	local a0 = Instance.new("Attachment")
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Parent = p
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.FaceCamera = true
	b.LightInfluence = 0
	b.LightEmission = R.BeamLight
	b.Brightness = R.BeamBrightness
	b.Segments = 1
	b.TextureMode = Enum.TextureMode.Stretch
	b.Texture = img(tex)
	b.Parent = p
	p.Parent = st.folder
	return { part = p, a0 = a0, a1 = a1, beam = b, on = true }
end

-- the sample's beam(p0, p1, w, col, a): world points, w in studs; tex = the banded strip
local function beam(st: State, p0: Vector3, p1: Vector3, w0: number, w1: number, a: number, tex: number, col: Color3?)
	if not shown("beams") or a <= 0.01 or (p1 - p0).Magnitude < 0.02 then
		return
	end
	st.nb += 1
	local b = st.beams[st.nb]
	if not b then
		b = newBeam(st, tex)
		st.beams[st.nb] = b
	end
	b.beam.Texture = img(tex)
	b.a0.WorldPosition = p0
	b.a1.WorldPosition = p1
	b.beam.Width0 = w0
	b.beam.Width1 = w1
	b.beam.Color = ColorSequence.new(col or Color3.new(1, 1, 1))
	b.beam.Transparency = NumberSequence.new(1 - clamp(a))
	b.beam.Enabled = true
	b.on = true
end

local function solidOf(st: State, list: { Solid }, n: number, make: () -> BasePart): Solid
	local s = list[n]
	if not s then
		s = { part = make(), on = true }
		s.part.Parent = st.folder
		list[n] = s
	end
	s.on = true
	return s
end

local function plainPart(shape: Enum.PartType, material: Enum.Material, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = "MageRuneSolid"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Shape = shape
	p.Material = material
	p.Color = color
	return p
end

-- the sample's sphere(pos, r, col, a, core, hex, t, squash): a Neon ball (world, studs)
local function sphere(st: State, pos: Vector3, r: number, col: Color3, a: number, squash: number?)
	if not shown("meshes") or a <= 0.01 or r < 0.02 then
		return
	end
	st.nball += 1
	local s = solidOf(st, st.balls, st.nball, function()
		return plainPart(Enum.PartType.Ball, Enum.Material.Neon, col)
	end)
	local p = s.part
	p.Color = col
	p.Size = Vector3.new(r * 2, math.max(0.05, r * 2 * (squash or 1)), r * 2)
	p.CFrame = CFrame.new(pos)
	p.Transparency = 1 - clamp(a * R.SphereAlpha)
end

-- engine.js darkCore: a black orb with the set colour's rim, swelling then shrinking away (world, studs)
local function darkCore(st: State, pos: Vector3, size: number, a: number)
	if not shown("meshes") or a <= 0.01 or size < 0.02 then
		return
	end
	st.ncore += 1
	local s = st.cores[st.ncore]
	if not s then
		local ball = plainPart(Enum.PartType.Ball, Enum.Material.SmoothPlastic, DARK)
		local bb = Instance.new("BillboardGui")
		bb.LightInfluence = 0
		bb.Brightness = R.RimBrightness
		bb.Adornee = ball
		bb.ResetOnSpawn = false
		bb.Parent = ball
		local rim = Instance.new("ImageLabel")
		rim.BackgroundTransparency = 1
		rim.Size = UDim2.fromScale(1, 1)
		rim.Image = img(R.Tex.CoreRim)
		rim.ImageColor3 = ICE
		rim.Parent = bb
		ball.Parent = st.folder
		s = { part = ball, on = true, rim = rim }
		st.cores[st.ncore] = s
	end
	s.on = true
	local ball = s.part
	ball.Size = Vector3.new(size * 2, size * 2 * 0.8, size * 2)
	ball.CFrame = CFrame.new(pos)
	ball.Transparency = 1 - clamp(a)
	local bb = ball:FindFirstChildOfClass("BillboardGui")
	if bb then
		bb.Size = UDim2.fromScale(size * 2.5, size * 2.5)
		bb.Enabled = true
	end
	if s.rim then
		s.rim.ImageTransparency = 1 - clamp(a)
	end
end

local templates: { [string]: MeshPart } = {}
local meshTried = false
local function loadMeshes()
	if meshTried then
		return
	end
	meshTried = true
	local all: { [string]: { Id: string, Size: Vector3, Lift: number } } = table.clone(R.Meshes)
	for name, entry in R.Toon do
		all[name] = entry
	end
	for name, entry in all do
		task.spawn(function()
			local ok, made = pcall(function()
				return (AssetService :: any):CreateMeshPartAsync(entry.Id, {
					CollisionFidelity = Enum.CollisionFidelity.Box,
					RenderFidelity = Enum.RenderFidelity.Precise,
				})
			end)
			if ok and made then
				templates[name] = made
			else
				warn(`[MageRune] mesh {name} not made: {made}`)
			end
		end)
	end
end

-- the sample's slab(p, h, w, ry, tilt): a five-sided stone column standing on p (world, studs)
local function slab(st: State, F: Frame, pS: Vector3, h: number, w: number, ry: number, tilt: number?)
	local tpl = templates.Slab
	if not shown("meshes") or not tpl or h < 0.03 or w < 0.03 then
		return
	end
	st.nslab += 1
	local s = solidOf(st, st.slabs, st.nslab, function()
		local m = tpl:Clone()
		m.Anchored = true
		m.CanCollide = false
		m.CanQuery = false
		m.CanTouch = false
		m.CastShadow = false
		m.Material = Enum.Material.Slate
		m.Color = STONE
		return m
	end)
	local base = W(F, pS)
	local rot = CFrame.fromMatrix(Vector3.zero, F.f, UP, -F.r) -- sample frame -> world
	local size: Vector3 = R.Meshes.Slab.Size
	s.part.Size = Vector3.new(size.X * w * S, h * S, size.Z * w * S)
	s.part.CFrame = CFrame.new(base)
		* rot
		* CFrame.Angles(0, ry, 0)
		* CFrame.Angles(tilt or 0, 0, 0)
		* CFrame.new(0, h * S / 2, 0)
end

-- the sample's put('ST'): a slate block (world centre, axes, studs)
local function stoneBox(st: State, pos: Vector3, Rv: Vector3, Uv: Vector3, sx: number, sy: number, sz: number)
	if not shown("meshes") or sx < 0.02 or sy < 0.02 then
		return
	end
	st.nbox += 1
	local s = solidOf(st, st.boxes, st.nbox, function()
		return plainPart(Enum.PartType.Block, Enum.Material.Slate, STONE)
	end)
	local N = Rv:Cross(Uv)
	s.part.Size = Vector3.new(sx, sy, math.max(0.05, sz))
	s.part.CFrame = CFrame.fromMatrix(pos, Rv.Unit, Uv.Unit, N.Unit)
	s.part.Transparency = 0
end

-- the sample's P.glow / P.flash: a soft camera-facing dot (world, studs)
local function glow(st: State, pos: Vector3, size: number, col: Color3, a: number, tex: number?)
	if not shown("sprites") or a <= 0.01 or size < 0.03 then
		return
	end
	st.ng += 1
	local g = st.glows[st.ng]
	if not g then
		local p = Instance.new("Part")
		p.Name = "MageRuneGlow"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.one * 0.1
		local bb = Instance.new("BillboardGui")
		bb.LightInfluence = 0
		bb.Adornee = p
		bb.ResetOnSpawn = false
		bb.Parent = p
		local l = Instance.new("ImageLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.Parent = bb
		p.Parent = st.folder
		g = { part = p, gui = bb, image = l, on = true }
		st.glows[st.ng] = g
	end
	g.on = true
	g.part.CFrame = CFrame.new(pos)
	g.gui.Size = UDim2.fromScale(size, size)
	g.gui.Brightness = R.GlowBrightness
	g.gui.Enabled = true
	g.image.Image = img(tex or R.Tex.Glow)
	g.image.ImageColor3 = col
	g.image.ImageTransparency = 1 - clamp(a)
end

local function beginFrame(st: State)
	st.nq, st.nb, st.nball, st.ncore, st.nslab, st.nbox, st.ncyl, st.ng = 0, 0, 0, 0, 0, 0, 0, 0
end

local function endFrame(st: State)
	for i = st.nq + 1, #st.quads do
		local q = st.quads[i]
		if q.on then
			q.on = false
			for _, g in q.guis do
				g.Enabled = false
			end
		end
	end
	for i = st.nb + 1, #st.beams do
		local b = st.beams[i]
		if b.on then
			b.on = false
			b.beam.Enabled = false
		end
	end
	local function hide(list: { Solid }, n: number)
		for i = n + 1, #list do
			local s = list[i]
			if s.on then
				s.on = false
				s.part.Transparency = 1
				local bb = s.part:FindFirstChildOfClass("BillboardGui")
				if bb then
					bb.Enabled = false
				end
			end
		end
	end
	hide(st.balls, st.nball)
	hide(st.cores, st.ncore)
	hide(st.slabs, st.nslab)
	hide(st.boxes, st.nbox)
	hide(st.cyls, st.ncyl)
	for i = st.ng + 1, #st.glows do
		local g = st.glows[i]
		if g.on then
			g.on = false
			g.gui.Enabled = false
		end
	end
end

-- EVENT BEATS (once per cast): particles, rocks, toon impacts, the inverted frames ---------------------------

-- fires `fn` the first frame the clock passes t0 (never a beat long gone: a combo step that starts later)
local function once(st: State, key: string, t0: number, fn: () -> ())
	if st.t < t0 or st.fired[key] then
		return
	end
	st.fired[key] = true
	if st.t - t0 > 0.3 then
		return
	end
	local ok, err = pcall(fn)
	if not ok then
		warn("[MageRune] " .. tostring(err))
	end
end

local function particleScale(st: State): number
	return if st.low then R.LowParticleScale else 1
end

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
	inward: number?, -- start on a sphere of this radius and fly in
	z: number?,
}

-- a CFrame whose +Y is `dir` (ParticleEmitter EmissionDirection Top)
local function upCF(dir: Vector3?): CFrame
	local d = if dir and dir.Magnitude > 0.01 then dir.Unit else UP
	if math.abs(d.Y) > 0.999 then
		return if d.Y > 0 then CFrame.identity else CFrame.Angles(math.pi, 0, 0)
	end
	return CFrame.fromMatrix(Vector3.zero, d:Cross(UP).Unit, d)
end

local function emit(st: State, at: Vector3, dir: Vector3?, e: Emit)
	if not shown("particles") then
		return
	end
	local n = math.max(1, math.floor(e.count * particleScale(st) + 0.5))
	local p = Instance.new("Part")
	p.Name = "MageRuneBurst"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	p.CFrame = CFrame.new(at) * upCF(dir)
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
	pe.Rotation = NumberRange.new(0, 360)
	pe.EmissionDirection = Enum.NormalId.Top
	if e.inward then
		pe.Shape = Enum.ParticleEmitterShape.Sphere
		pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		pe.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
		p.Size = Vector3.one * e.inward * 2
	end
	if e.grid then
		pe.FlipbookLayout = e.grid
		pe.FlipbookMode = if e.random then Enum.ParticleFlipbookMode.Random else Enum.ParticleFlipbookMode.OneShot
		pe.FlipbookStartRandom = e.random == true
		pe.FlipbookFramerate = NumberRange.new(e.fps or 0)
	end
	pe.Parent = p
	p.Parent = st.folder
	pe:Emit(n)
	Debris:AddItem(p, e.life.Max + 0.3)
end

local function seq(a: number, b: number): NumberSequence
	return NumberSequence.new(math.max(0, a), math.max(0, b))
end
local function cols(a: Color3, b: Color3?): ColorSequence
	return if b then ColorSequence.new(a, b) else ColorSequence.new(a)
end
local function fade(a: number, at: number?): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1 - clamp(a)),
		NumberSequenceKeypoint.new(at or 0.6, 1 - clamp(a)),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- engine.js burst(): kind = "ember" | "smoke" | "flash" | "shard" | "star"; world point and direction, sample sizes
local function burst(st: State, at: Vector3, o: { [string]: any })
	local kind = o.kind or "ember"
	local tex = if kind == "smoke"
		then R.Tex.Smoke
		elseif kind == "flash" then R.Tex.Flash
		elseif kind == "shard" then R.Tex.Shard
		elseif kind == "star" then R.Tex.Star
		else R.Tex.Ember
	local grid = if kind == "smoke"
			or kind == "flash"
			or kind == "shard"
			or kind == "star"
		then Enum.ParticleFlipbookLayout.Grid4x4
		else nil
	local spread = if o.dir then math.min(180, (o.spread or 1) * 90) else 180
	local speed = (o.speed or 0) * S
	emit(st, at, o.dir, {
		count = o.n,
		tex = tex,
		grid = grid,
		random = kind == "shard",
		fps = if grid then 16 / o.life else nil,
		color = cols(o.col or ICE, o.col2),
		size = seq((o.s0 or 0.5) * S * 2, (o.s1 or 0.2) * S * 2),
		trans = fade(o.a or 1, o.fadeAt),
		life = NumberRange.new(o.life * 0.7, o.life * 1.3),
		speed = NumberRange.new(speed * 0.5, speed * 1.3),
		spread = spread,
		drag = o.drag,
		accel = UP * (o.grav or 0) * S,
		light = if kind == "smoke" then 0 else R.SparkLight,
		bright = if kind == "smoke" then 1 else R.SparkBrightness,
		orient = if (o.stretch or 1) > 1.5 then Enum.ParticleOrientation.VelocityParallel else nil,
		inward = if o.inward then o.inward * S else nil,
		z = if kind == "smoke" then -1 else 0,
	})
end

-- ROCK CHIPS (engine.js rockBurst): stone chips (MageRock) on a ballistic path, an icy glow on each -----------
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
local function rockBurst(st: State, floor: Vector3, o: { [string]: any })
	local tpl = templates.Rock
	if not shown("meshes") or not tpl then
		return
	end
	if not stepping then
		stepping = true
		RunService.Heartbeat:Connect(stepChips)
	end
	local rng = Random.new(o.seed or 1)
	local n = math.max(1, math.floor(o.n * particleScale(st) + 0.5))
	for _ = 1, n do
		local th = rng:NextNumber(0, TAU)
		local sp = o.speed * (0.5 + 0.7 * rng:NextNumber()) * S
		local u = o.up * (0.6 + 0.6 * rng:NextNumber()) * S
		local s = o.size * (0.5 + rng:NextNumber()) * S
		local m = tpl:Clone()
		m.Anchored = true
		m.CanCollide = false
		m.CanQuery = false
		m.CanTouch = false
		m.CastShadow = false
		m.Material = Enum.Material.Slate
		m.Color = STONE
		local base: Vector3 = R.Meshes.Rock.Size
		m.Size = base * s
		m.CFrame = CFrame.new(floor + UP * s) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
		local sel = Instance.new("SelectionBox") -- the glow on each chip (rockBurst glow: the set colour)
		sel.Adornee = m
		sel.Color3 = ICE
		sel.LineThickness = 0.02
		sel.SurfaceTransparency = 0.8
		sel.SurfaceColor3 = ICE
		sel.Transparency = 0.3
		sel.Parent = m
		m.Parent = st.folder
		table.insert(chips, {
			part = m,
			v = Vector3.new(math.cos(th) * sp, u, math.sin(th) * sp),
			spin = CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.2, 0.2)),
			floorY = floor.Y,
			born = os.clock(),
			life = o.life,
		})
	end
end

-- TOON IMPACT VOLUMES (look 2: toon.js impact) ------------------------------------------------------------------
local highlights = 0
type Job = { t0: number, life: number, step: (number) -> (), done: () -> () }
local jobs: { Job } = {}
local jobsBound = false
local function run(life: number, step: (number) -> (), done: () -> ())
	table.insert(jobs, { t0 = os.clock(), life = life, step = step, done = done })
	if jobsBound then
		return
	end
	jobsBound = true
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for i = #jobs, 1, -1 do
			local j = jobs[i]
			local age = now - j.t0
			if age > j.life then
				table.remove(jobs, i)
				pcall(j.done)
			else
				local ok = pcall(j.step, age)
				if not ok then
					table.remove(jobs, i)
					pcall(j.done)
				end
			end
		end
	end)
end

local function volume(
	st: State,
	name: string,
	cf: CFrame,
	life: number,
	scale: (number) -> Vector3,
	erode: (number) -> number
)
	local tpl = templates[name]
	local entry = R.Toon[name]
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
	m.Color = ICE
	m.Parent = st.folder
	local hl: Highlight? = nil
	if not st.low and highlights < R.MaxHighlights then
		highlights += 1
		local h = Instance.new("Highlight")
		h.Adornee = m
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.FillColor = DARK
		h.FillTransparency = R.ToonCoreFill
		h.OutlineColor = HOT
		h.OutlineTransparency = 0
		h.Parent = m
		hl = h
	end
	local base: Vector3 = entry.Size
	run(life, function(age)
		local s = scale(age) * S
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

-- toon.js impact(): crown + cup + jagged rings + speed spikes along `normal` (default up), world position
local function toonImpact(st: State, pos: Vector3, size: number, rings: number, normal: Vector3?, life: number?)
	local L = life or 1.0
	local q = CFrame.new(pos) * upCF(normal)
	local s = size
	volume(st, "Crown", q, L, function(age)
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
	volume(st, "Cup", q, L * 0.8, function(age)
		local g = eo(clamp(age / 0.1))
		return Vector3.new(s * (0.6 + 1.3 * g), s * (0.3 + 0.6 * g), s * (0.6 + 1.3 * g))
	end, function(age)
		return sm(0.15, 1, age / (L * 0.8))
	end)
	local n = if normal then normal.Unit else UP
	for i = 0, rings - 1 do
		local RL = 0.55 + i * 0.15
		task.delay(i * 0.07, function()
			volume(st, "Ring", (q + n * (0.05 + i * 0.25) * S) * CFrame.Angles(0, i * 1.3 + 3, 0), RL, function(age)
				local k = age / RL
				local w = s * (0.6 + (2.6 + i) * eo(k))
				return Vector3.new(w, s * (1.4 - k), w)
			end, function(age)
				return sm(0.3, 1, age / RL)
			end)
		end)
	end
	volume(st, "Spikes", q, 0.42, function(age)
		local v = s * (0.6 + 2.6 * eo(age / 0.42))
		return Vector3.new(v, v, v)
	end, function(age)
		return sm(0.2, 1, age / 0.42)
	end)
end

-- LETTERS ---------------------------------------------------------------------------------------------------------

type Shatter = { age: number, seed: number, speed: number?, life: number?, grav: number?, from: Vector3? }
type GlyphO = {
	pos: Vector3, -- sample space
	R: Vector3,
	U: Vector3,
	size: number?,
	a: number?,
	prog: number?,
	sh: Shatter?,
	plate: boolean?,
	mode: string?,
	d: number?,
}

-- one cut of a letter cell: x0..x1, y0..y1 in the cell's uv (y up)
local function cellRect(k: number, x0: number, y0: number, x1: number, y1: number): ({ number }, { number })
	local cx, cy = (k % 8) * CELL, (k // 8) * CELL
	local back = { cx + x0 * CELL, cy + (1 - y1) * CELL, (x1 - x0) * CELL, (y1 - y0) * CELL }
	local front = { cx + (1 - x1) * CELL, cy + (1 - y1) * CELL, (x1 - x0) * CELL, (y1 - y0) * CELL }
	return back, front
end

-- a letter piece at world centre `c` (axes Rw, Uw), cell cut (x0..x1, y0..y1), whole-letter size `size` (studs)
local function letterQuad(
	st: State,
	k: number,
	c: Vector3,
	Rw: Vector3,
	Uw: Vector3,
	size: number,
	cut: { number },
	a: number,
	stone: boolean
)
	local back, front = cellRect(k, cut[1], cut[2], cut[3], cut[4])
	local w, h = (cut[3] - cut[1]) * size * 1.02, (cut[4] - cut[2]) * size * 1.02
	quad(st, "sprites", c, Rw, Uw, w, h, {
		image = img(R.Tex.Glyphs),
		rect = back,
		front = front,
		glowCol = ICE,
		glowA = clamp(a * (if stone then 1 else 1.1)),
		glowScale = 0.96 / 1.02,
		darkCol = DARK,
		darkA = a * 0.9,
		darkScale = 1,
		bright = 1 + math.max(0, a - 1) * R.FlareBrightness,
	})
end

-- mage.js glyph(): a letter of the stone script (black core, icy engraving), written in, shattered in 2 x 3 shards
local function glyph(st: State, ch: string, o: GlyphO)
	local F = st.F
	local k = cellOf[ch] or cellOf["א"]
	local size = (o.size or 1) * 1.55 * S
	local a = o.a or 1
	local prog = clamp(o.prog or 1)
	if a <= 0.01 or prog <= 0 then
		return
	end
	local Rw, Uw = Wd(F, o.R).Unit, Wd(F, o.U).Unit
	local Nw = Rw:Cross(Uw).Unit
	local stone = (o.mode or "stone") == "stone" or o.mode == "carve"
	local pos = W(F, o.pos)
	if o.plate and not o.sh then
		local dz = (o.d or 0.14) * (o.size or 1) * S
		local pd = (o.size or 1) * 0.16 * S
		stoneBox(st, pos - Nw * (dz + pd / 2), Rw, Uw, size * 0.95, size * 1.05, pd)
	end
	if not o.sh or o.sh.age < 0 then
		local x0 = 1 - prog
		local c = pos + Rw * ((x0 + 1) / 2 - 0.5) * size
		letterQuad(st, k, c, Rw, Uw, size, { x0, 0, 1, 1 }, a, stone)
		if prog < 1 then
			glow(st, pos + Rw * (0.5 - prog) * size, 0.5 * size * 2, HOT, a, R.Tex.Flash1)
		end
		return
	end
	-- shatter: the letter breaks into a 2 x 3 grid of shards that fly off, tumble and fall (low: one piece)
	local sh = o.sh :: Shatter
	local age, life = sh.age, sh.life or 0.9
	local fa = a * (1 - sm(life * 0.45, life, age))
	if fa <= 0.01 then
		return
	end
	local from = if sh.from then W(F, sh.from) else pos
	local gxN, gyN = if st.low then 1 else 2, if st.low then 1 else 3
	for gx = 0, gxN - 1 do
		for gy = 0, gyN - 1 do
			local q = rngOf(sh.seed + gx * 7 + gy * 3)
			local r1, r2, r3 = q(), q(), q()
			local cx, cy = (gx + 0.5) / gxN - 0.5, (gy + 0.5) / gyN - 0.5
			local home = pos + Rw * cx * size + Uw * cy * size
			local dir = home - from
			if dir.Magnitude < 1e-3 then
				dir = Rw * cx + Uw * cy
			end
			if dir.Magnitude < 1e-3 then
				dir = Uw
			end
			dir = (dir.Unit + Nw * (r1 - 0.5) * 0.8).Unit
			local sp = (sh.speed or 4) * (0.6 + 0.8 * r2) * age * S
			local p = home + dir * sp + UP * ((1.5 * r3 + 0.5) * age - (sh.grav or 7) * age * age * 0.5) * S
			local tw = (r1 - 0.5) * age * 8
			local Rt, Ut = rotAbout(Rw, dir, tw), rotAbout(Uw, dir, tw)
			letterQuad(st, k, p, Rt, Ut, size, { gx / gxN, gy / gyN, (gx + 1) / gxN, (gy + 1) / gyN }, fa, stone)
		end
	end
end

-- a word laid right to left (Hebrew reading order); o.pos is the word's centre
local function word(st: State, str: string, o: GlyphO & { space: number? })
	local ch = chars(str)
	local n = #ch
	local sp = (o.size or 1) * (o.space or 1.05)
	for i, c in ch do
		local j = i - 1
		local sh: Shatter? = nil
		if o.sh then
			sh = table.clone(o.sh) :: Shatter
			sh.seed += j * 101
		end
		glyph(st, c, {
			pos = o.pos + o.R * ((n - 1) / 2 - j) * sp,
			R = o.R,
			U = o.U,
			size = o.size,
			a = o.a,
			prog = if o.prog == nil then 1 else clamp((o.prog :: number) * n - j),
			sh = sh,
			plate = o.plate,
			mode = o.mode,
			d = o.d,
		})
	end
end

-- CIRCLES ---------------------------------------------------------------------------------------------------------

-- the 3 image layers of each design (mage.js CIRCLE_SETS.orel3.pick): files seal, sigil, radiant
local FILES = { "Seal", "Sigil", "Radiant" }
local PICK: { [string]: { number } } = { square = { 3, 1, 2 }, seal = { 2, 3, 1 }, penta = { 1, 2, 3 } }

type CircleO = {
	c: Vector3, -- sample space
	N: Vector3?,
	r: number,
	design: string?,
	t: number?,
	a: number?,
	prog: number?,
	rise: number?,
	lift: number?,
	spin: number?,
	rot: number?,
	text: string?,
	sh: Shatter?,
}

-- one image layer: the dark under-shadow and the banded lines; shatter = 4 quarter pieces flying out and falling
local function circleLayer(
	st: State,
	file: string,
	c: Vector3,
	Rw: Vector3,
	Uw: Vector3,
	Nw: Vector3,
	r: number,
	ang: number,
	a: number,
	sh: Shatter?
)
	local ca, sa = math.cos(ang), math.sin(ang)
	local Rr, Ur = Rw * ca + Uw * sa, Uw * ca - Rw * sa
	local image = img(R.Tex[file])
	if not sh or sh.age < 0 then
		quad(st, "sprites", c, Rr, Ur, r * 2.02, r * 2.02, {
			image = image,
			glowCol = Color3.new(1, 1, 1),
			glowA = a,
			glowScale = 1 / 1.01,
			darkCol = DARK,
			darkA = a * 0.9,
			darkScale = 1,
			bright = R.CircleBrightness,
		})
		return
	end
	local age, life = sh.age, sh.life or 0.9
	local fa = a * (1 - sm(life * 0.5, life, age))
	if fa <= 0.01 then
		return
	end
	local px = R.CirclePx
	for qx = 0, 1 do
		for qy = 0, 1 do
			local q = rngOf(sh.seed + qx * 13 + qy * 29)
			local r1, r2 = q(), q()
			local ox, oy = (qx - 0.5) * r, (qy - 0.5) * r
			local out = (Rr * ox + Ur * oy).Unit
			local sp = (sh.speed or 4) * (0.6 + 0.8 * r1) * age * S
			local p = c
				+ Rr * ox
				+ Ur * oy
				+ out * sp
				+ Nw * ((2.5 * r2 + 1) * age - (sh.grav or 6) * age * age * 0.5) * S
			local tw = (r2 - 0.5) * age * 3
			local Rt, Ut = rotAbout(Rr, out, tw), rotAbout(Ur, out, tw)
			local back = { qx * px / 2, (1 - qy) * px / 2, px / 2, px / 2 }
			local front = { (1 - qx) * px / 2, (1 - qy) * px / 2, px / 2, px / 2 }
			quad(st, "sprites", p, Rt, Ut, r * 1.01, r * 1.01, {
				image = image,
				rect = back,
				front = front,
				glowCol = Color3.new(1, 1, 1),
				glowA = fa,
				darkCol = DARK,
				darkA = fa * 0.9,
				bright = R.CircleBrightness,
			})
		end
	end
end

-- mage.js circle(): 3 image layers at different heights and sizes, counter-rotating, + a band of letters
local function circle(st: State, o: CircleO)
	local F = st.F
	local a = o.a or 1
	if a <= 0.01 then
		return
	end
	local Rs, Us, Ns = basis(o.N or UP)
	local Rw, Uw, Nw = Wd(F, Rs).Unit, Wd(F, Us).Unit, Wd(F, Ns).Unit
	local r = o.r
	local prog = o.prog or 1
	local spin = o.spin or 0.6
	local lift = (o.lift or 0.18) * r
	local tt = o.t or 0
	local cW = W(F, o.c)
	for li = 0, 2 do
		local ti = PICK[o.design or "seal"][li + 1]
		local ang = (o.rot or 0) + tt * spin * (if li == 1 then -1.3 elseif li == 2 then 1.8 else 1)
		local sc = ({ 1, 0.64, 0.36 })[li + 1]
		local off = Nw * (li * lift * 1.4 + (o.rise or 0) * (li + 1) * 0.25 * r) * S
		local lp = clamp(prog * 1.6 - li * 0.3)
		if lp > 0 then
			-- the write-in: the layer grows from 70 % and fades in (the sample's angular wipe has no Roblox twin)
			local la = a * (if li == 0 then 1 else 0.9) * clamp(lp * 1.4)
			local sh: Shatter? = nil
			if o.sh then
				sh = table.clone(o.sh) :: Shatter
				sh.seed += li * 997
			end
			circleLayer(st, FILES[ti], cW + off, Rw, Uw, Nw, r * sc * lerp(0.7, 1, eo(lp)) * S, ang, la, sh)
		end
	end
	-- the letter band outside the outer ring
	local text = chars(o.text or "אורכחאשברק")
	local n = #text
	if n > 0 then
		local rr = r * 1.17
		local ga = (o.rot or 0) - tt * spin * 0.7
		for i, ch in text do
			local j = i - 1
			local th = ga + j / n * TAU
			local rad = Rs * math.cos(th) + Us * math.sin(th)
			local gU = rad
			local gR = gU:Cross(Ns).Unit
			local sh: Shatter? = nil
			if o.sh then
				sh = table.clone(o.sh) :: Shatter
				sh.seed += 5000 + j * 31
			end
			glyph(st, ch, {
				pos = o.c + rad * rr - Ns * 0.3 * lift,
				R = gR,
				U = gU,
				size = r * 0.19,
				a = a,
				prog = clamp(prog * n * 1.2 - j),
				sh = sh,
			})
		end
	end
	if not o.sh then
		glow(st, cW, r * 2 * S * 2, ICE, 0.05 * a * prog * R.CircleGlow)
	end
end

-- RINGS, BEAMS, TRAILS (sample space in, world out) ---------------------------------------------------------------

-- engine.js ring(pos, radius, col, a, w, normal): the banded shock ring; alpha picks the band level (2 x 2 sheet)
local function ring(st: State, pS: Vector3, radius: number, hot: boolean, a: number, normal: Vector3?)
	if a <= 0.01 or radius < 0.02 then
		return
	end
	local F = st.F
	local Rs, Us = basis(normal or UP)
	local Rw, Uw = Wd(F, Rs).Unit, Wd(F, Us).Unit
	local level = if a > 0.75 then 0 elseif a > 0.45 then 1 elseif a > 0.2 then 2 else 3
	local half = R.RingPx / 2
	local rect = { (level % 2) * half, (level // 2) * half, half, half }
	local d = radius * 2 * S
	quad(st, "sprites", W(F, pS), Rw, Uw, d, d, {
		image = img(if hot then R.Tex.RingHot else R.Tex.RingMain),
		rect = rect,
		front = rect,
		glowCol = Color3.new(1, 1, 1),
		glowA = clamp(a * 1.6),
		bright = R.RingBrightness,
	})
end

local function sbeam(st: State, p0: Vector3, p1: Vector3, w: number, hot: boolean, a: number)
	local F = st.F
	beam(st, W(F, p0), W(F, p1), w * 1.3 * S, w * 1.3 * S, a, if hot then R.Tex.BeamHot else R.Tex.BeamMain)
end

-- engine.js trail(t, len, sampler): a tapered streak from the sampler's position `len` seconds ago to now
local function strail(st: State, t: number, len: number, at: (number) -> Vector3, a: number, w: number?)
	local F = st.F
	local p1 = at(t)
	local p0 = at(math.max(0, t - len))
	local mid = at(math.max(0, t - len * 0.5))
	local width = (w or 0.5) * S
	beam(st, W(F, p0), W(F, mid), 0.02, width * 0.7, a * 0.7, R.Tex.Trail)
	beam(st, W(F, mid), W(F, p1), width * 0.7, width, a, R.Tex.Trail)
end

-- SHARED MOMENTS (mage.js shatterFX, impact, bolt; engine.js crunch) ------------------------------------------------

local function crunch(st: State, t0: number, pS: Vector3, pw: number, seed: number, normal: Vector3?)
	local F = st.F
	local age = st.t - t0
	local pos = W(F, pS)
	local nW = if normal then Wd(F, normal) else nil
	once(st, "crunch" .. seed, t0, function()
		local pn = math.min(pw, 1)
		burst(st, pos, {
			n = math.round(8 * pn),
			dir = nW or UP,
			spread = 1,
			speed = 20 * pw,
			drag = 7,
			life = 0.14,
			s0 = 0.14,
			s1 = 0.03,
			col = Color3.new(1, 1, 1),
			col2 = HOT,
			kind = "ember",
			a = 1,
			stretch = 6,
		})
		burst(st, pos, {
			n = math.round(6 * pn),
			dir = nW or UP,
			spread = 0.9,
			speed = 7 * pw,
			drag = 6,
			life = 0.45,
			s0 = 0.5 * pw,
			s1 = 1.4 * pw,
			col = R.Smoke,
			kind = "smoke",
			a = 1,
			fadeAt = 0.4,
		})
	end)
	local life = 0.34 + 0.1 * pw
	if age >= 0 and age < life then
		local k = age / life
		darkCore(st, pos, 1.2 * pw * (0.35 + 0.65 * eo(clamp(k * 2.2))) * S * R.CoreScale, (1 - ei(k)) * 1.1)
	end
end

-- shatterFX, style A: a flash, stone chips, black smoke
local function shatterFX(st: State, t0: number, pS: Vector3, pw: number, seed: number)
	local F = st.F
	local age = st.t - t0
	if age < 0 or age > 2 then
		return
	end
	once(st, "shatter" .. seed, t0, function()
		local pos = W(F, pS)
		burst(
			st,
			pos,
			{ n = 1, speed = 0, life = 0.25, s0 = 1.1 * pw, s1 = 2 * pw, col = HOT, kind = "flash", a = 0.45 }
		)
		local floor = W(F, V(pS.X, math.max(0.2, pS.Y - 0.5), pS.Z))
		rockBurst(
			st,
			floor,
			{ n = math.round(8 * pw), seed = seed + 1, speed = 4 * pw, up = 6, size = 0.22 * pw, life = 1.4 }
		)
		burst(st, pos, {
			n = 6,
			speed = 2.5 * pw,
			drag = 2,
			grav = 0.4,
			life = 1.1,
			s0 = 0.9 * pw,
			s1 = 2 * pw,
			col = R.Smoke,
			kind = "smoke",
			a = 0.55,
			fadeAt = 0.3,
		})
	end)
end

type ImpactO = { radius: number?, mark: string?, normal: Vector3? }
local function impact(st: State, t0: number, pS: Vector3, pw: number, seed: number, o: ImpactO?)
	local age = st.t - t0
	if age < 0 then
		return
	end
	local oo: ImpactO = o or {}
	local Rad = (oo.radius or 3) * pw
	crunch(st, t0, pS, pw, seed, oo.normal)
	shatterFX(st, t0, pS, pw, seed + 3)
	local k1 = clamp(age / 0.45)
	if k1 < 1 then
		ring(st, V(pS.X, 0.06, pS.Z), lerp(0.4, Rad * 0.95, eo(k1)), true, 0.75 * (1 - k1) * (1 - k1))
	end
	local sk = clamp(age / 0.4)
	if sk < 1 then
		sphere(st, W(st.F, pS), lerp(0.3, Rad * 0.55, eo(sk)) * S, ICE, (1 - sk) * 0.25, 0.8)
	end
	if oo.mark then
		local a = sm(0, 0.08, age) * (1 - sm(0.8, 1.8, age))
		glyph(
			st,
			oo.mark,
			{ pos = V(pS.X, 0.08, pS.Z), R = V(1, 0, 0), U = V(0, 0, -1), size = Rad * 0.7, a = a, d = 0.05 }
		)
	end
	if age < 1.6 then
		for i = 0, 4 do
			local an = i / 5 * TAU + seed
			slab(
				st,
				st.F,
				V(pS.X + math.cos(an) * Rad * 0.55, 0, pS.Z + math.sin(an) * Rad * 0.55),
				1.2 * pw * eo(clamp(age / 0.15)) * (1 - sm(1, 1.6, age)),
				0.5 * pw,
				an,
				0.35
			)
		end
	end
end

-- a projectile: a spinning letter in a soft glow
local function bolt(st: State, t: number, pS: Vector3, dir: Vector3, ch: string, s: number, seed: number)
	if dir.Magnitude < 1e-4 then
		dir = V(1, 0, 0)
	end
	local Rb, Ub = basis(dir.Unit)
	local sp = t * 6 + seed
	local Rr = Rb * math.cos(sp) + Ub * math.sin(sp)
	local Ur = Ub * math.cos(sp) - Rb * math.sin(sp)
	glyph(st, ch, { pos = pS, R = Rr, U = Ur, size = 0.9 * s, a = 1.2 })
	glow(st, W(st.F, pS), 1.8 * s * S * 2, ICE, 0.4)
end
local function boltTrail(st: State, t: number, len: number, at: (number) -> Vector3, a: number?)
	strail(st, t, len, at, a or 1, 0.5)
end

-- THE MOVES (mage.js setup, style A) ----------------------------------------------------------------------------

local MH = V(-4, 0, 0)
local FL = { V(1, 0, 0), V(0, 0, -1) } -- flat on the ground
local DESIGN = "square" -- design(st) for style A

type MoveFn = (st: State, t: number) -> ()
local MOVES: { [string]: MoveFn } = {}
-- where each move's toon impacts land (the sample's nearest enemy) and the move's hits (sample seconds, big)
local TOON_AT: { [string]: Vector3 } = {
	MG1 = V(2, 0, -1.8),
	MG2 = V(3.2, 0, 0.4),
	MG3 = V(3.6, 0, -2),
	MG4 = V(-1.5, 0, 0.4),
	MG5 = V(6.4, 0, 0),
	MG6 = V(4.6, 0, 0),
	MG7 = V(4.4, 0, 0),
	MG8 = V(4, 0, -1.6),
	MG9 = V(3.6, 0, -1.1),
}

-- MG1 staff shock: the staff writes "ב", a fan of letters (cone 1), the word "ברק" fires (cone 2), branded letters burst
MOVES.MG1 = function(st, t)
	local O = MH + V(1.5, 2.3, 0)
	local NB = V(-0.35, 0, 1).Unit
	local R0, U0 = basis(NB)
	local ens = { V(2, 0, -1.8), V(2.6, 0, 1.4), V(4.6, 0, -0.2) }
	if t < 0.75 then
		glyph(st, "ב", { pos = O, R = R0, U = U0, size = 1.3, prog = sm(0.05, 0.55, t), a = 1 })
	end
	for i, ch in chars("בברקא") do
		local j = i - 1
		local an = (j / 4 - 0.5) * math.pi / 2
		local d = V(math.cos(an), -0.12, math.sin(an))
		local k = clamp((t - 0.62) / 0.25)
		if k > 0 and t <= 1.05 then
			local p = O + d * 7 * eo(k)
			local r1, u1 = basis(-d)
			glyph(st, ch, {
				pos = p,
				R = r1,
				U = u1,
				size = 0.8,
				a = 1 - sm(0.92, 1.05, t),
				sh = if k >= 1 then { age = t - 0.87, seed = 100 + j, speed = 4 } else nil,
			})
			if k < 1 then
				boltTrail(st, t, 0.1, function(tt)
					return O + d * 7 * eo(clamp((tt - 0.62) / 0.25))
				end, 0.8)
			end
		end
	end
	if t > 0.75 then
		for i = 1, 2 do
			shatterFX(st, 0.77, ens[i] + V(-0.3, 2.3, 0), 0.6, 110 + (i - 1) * 9)
		end
	end
	local wp = O + V(-0.2, 1.4, 0)
	if t > 0.95 and t < 1.42 then
		word(
			st,
			"ברק",
			{ pos = wp, R = R0, U = U0, size = 0.85, prog = sm(0.95, 1.25, t), a = 1 - sm(1.32, 1.42, t) }
		)
	end
	if t > 1.3 and t < 1.9 then
		local a = 1 - sm(1.45, 1.9, t)
		for i, p in ens do
			local hp = p + V(-0.3, 2.4, 0)
			sbeam(st, wp, hp, 0.9, i % 2 == 1, a)
			sbeam(st, wp, hp, 0.25, true, a)
		end
		circle(st, {
			c = wp + V(0.6, 0, 0),
			N = V(1, 0, 0),
			r = 1.7,
			design = DESIGN,
			t = t,
			a = a,
			prog = sm(1.25, 1.35, t),
			text = "ברקברק",
		})
	end
	for i, p in ens do
		local hp = p + V(-0.55, 2.4, 0)
		if t > 1.32 and t < 1.62 then
			glyph(st, "ק", { pos = hp, R = V(0, 0, 1), U = UP, size = 0.9, a = 1 + 0.5 * math.sin(t * 40) })
		end
		if t >= 1.62 and t < 2.6 then
			glyph(st, "ק", {
				pos = hp,
				R = V(0, 0, 1),
				U = UP,
				size = 0.9,
				a = 1,
				sh = { age = t - 1.62, seed = 140 + i, speed = 5, life = 0.9 },
			})
		end
		crunch(st, 1.33, hp, 0.8, 150 + i, V(-1, 0, 0))
		impact(st, 1.62, hp, if i == 3 then 0.7 else 0.55, 160 + (i - 1) * 7, { radius = 1.6 })
	end
end

-- MG2 wall: the line writes itself on the ground, monoliths with "אש אש קור" rise, an enemy hits it, the letters lift and shatter
MOVES.MG2 = function(st, t)
	local X0 = 2.4
	local txt = chars("אשאשקור")
	circle(st, {
		c = MH + V(0, 0.06, 0),
		r = 1.8,
		design = DESIGN,
		t = t,
		a = 1 - sm(1.2, 1.5, t),
		prog = sm(0, 0.6, t),
		text = "אשקור",
	})
	for i, ch in txt do
		local j = i - 1
		local z = (j / 6 - 0.5) * 12
		local g0 = sm(0.15 + j * 0.1, 0.5 + j * 0.1, t)
		if t < 1.1 then
			glyph(st, ch, { pos = V(X0, 0.07, z), R = FL[1], U = FL[2], size = 1.2, prog = g0, a = 1, d = 0.05 })
		end
		if t >= 1.1 then
			local upk = eo(clamp((t - 1.1 - j * 0.03) / 0.3))
			local sink = sm(3.05, 3.45, t)
			local h = 3.6 * upk * (1 - sink)
			local crack = j == 4 and t > 2.2
			if not crack then
				slab(st, st.F, V(X0, 0, z), h, 1.4, math.pi / 2, 0)
			end
			local liftv = if t > 2.75 then eo(clamp((t - 2.75 - j * 0.04) / 0.35)) * 1.8 else 0
			local gp = V(X0 - 0.25 - liftv * 0.3, h * 0.62 + liftv, z)
			local flare = if j == 4 and t > 2.2 then 1 + 1.5 * math.exp(-math.max(0, t - 2.2) * 6) else 1
			if not crack or t < 2.2 then
				if t < 2.85 + j * 0.04 then
					glyph(st, ch, {
						pos = gp,
						R = V(0, 0, 1),
						U = UP,
						size = 1.15 * math.min(1, upk * 1.2),
						a = flare,
						mode = "stone",
					})
				else
					glyph(st, ch, {
						pos = gp,
						R = V(0, 0, 1),
						U = UP,
						size = 1.15,
						a = 1,
						sh = { age = t - 2.85 - j * 0.04, seed = 300 + j, speed = 3, life = 0.9 },
					})
				end
			else
				glyph(st, ch, {
					pos = gp,
					R = V(0, 0, 1),
					U = UP,
					size = 1.15,
					a = 1.4,
					sh = { age = t - 2.2, seed = 320, speed = 5, life = 1.1 },
				})
				once(st, "crackRocks", 2.2, function()
					rockBurst(
						st,
						W(st.F, V(X0, 1.2, z)),
						{ n = 10, seed = 321, speed = 4, up = 5, size = 0.35, life = 1.5 }
					)
				end)
			end
			once(st, "rise" .. j, 1.1 + j * 0.03, function()
				rockBurst(
					st,
					W(st.F, V(X0, 0, z)),
					{ n = 2, seed = 340 + j, speed = 2, up = 5, size = 0.2, life = 0.9 }
				)
			end)
		end
	end
	impact(st, 1.1, V(X0, 0.5, 0), 0.9, 350, { radius = 3.5 })
	if t > 2.2 then
		local hp = V(X0 + 0.5, 2.4, 1.1)
		crunch(st, 2.2, hp, 0.9, 360, V(1, 0, 0))
		shatterFX(st, 2.2, hp, 0.8, 361)
		once(st, "stars", 2.2, function()
			burst(
				st,
				W(st.F, V(3.2, 4.6, 0.4)),
				{ n = 3, speed = 0.5, life = 1.1, s0 = 0.7, s1 = 0.5, col = HOT, kind = "star", a = 1 }
			)
		end)
	end
	once(st, "lift", 2.85, function()
		burst(st, W(st.F, V(X0, 2.4, 0)), {
			n = 12,
			speed = 3,
			drag = 2,
			life = 0.8,
			s0 = 0.5,
			s1 = 0.1,
			col = HOT,
			col2 = ICE,
			kind = "ember",
			a = 1,
		})
	end)
end

-- MG3 cold burst: the letter "ק" arcs to the area, counter-rotating circles, letter cages lock the enemies, the cages shatter
MOVES.MG3 = function(st, t)
	local C0 = V(4.4, 0, 0)
	local ens = { V(3.6, 0, -2), V(4.9, 0, 1.4), V(6.3, 0, -0.5) }
	local fr = sm(1.25, 1.35, t) * (if t < 2.35 then 1 else 0)
	local orb = st.F.orbS
	local function at(tt: number): Vector3
		local k = clamp((tt - 0.42) / 0.28)
		local p = orb:Lerp(C0 + V(0, 1.5, 0), eo(k))
		return p + V(0, math.sin(math.pi * k) * 2.5, 0)
	end
	if win(t, 0.42, 0.7) then
		bolt(st, t, at(t), at(t + 0.01) - at(t), "ק", 1.1, 3)
		boltTrail(st, t, 0.15, at)
	end
	impact(st, 0.7, C0 + V(0, 0.6, 0), 1.4, 400, { radius = 3.6, mark = "ק" })
	local ca = sm(0.7, 0.9, t) * (1 - sm(2.6, 3.05, t))
	if ca > 0 then
		circle(st, {
			c = C0 + V(0, 0.06 + 0.4 * sm(0.7, 1, t), 0),
			r = 4.6,
			design = DESIGN,
			t = t,
			a = ca,
			prog = sm(0.7, 1.05, t),
			rise = sm(0.7, 1.2, t) * 0.5,
			text = "קורקורקור",
		})
		circle(st, {
			c = C0 + V(0, 3.6, 0),
			N = V(0, -1, 0),
			r = 2.4,
			design = "seal",
			t = -t * 1.4,
			a = ca * 0.9,
			prog = sm(0.85, 1.2, t),
			text = "קור",
		})
	end
	for i, p in ens do
		local c = p + V(0, 2.1, 0)
		local k = sm(0.85, 1.3, t)
		if t >= 0.85 and t <= 3 then
			for j, ch in chars("קור") do
				local jj = j - 1
				local an = jj / 3 * TAU + (1 - k) * 4 + (i - 1)
				local rr = lerp(3, 1.1, k)
				local rad = V(math.cos(an), 0, math.sin(an))
				local o: GlyphO = {
					pos = c + rad * rr + V(0, (jj - 1) * 0.5 * (1 - k), 0),
					R = V(-math.sin(an), 0, math.cos(an)),
					U = UP,
					size = 1.1,
					a = 1 + 0.4 * fr * math.sin(t * 9 + jj),
					plate = true,
				}
				if t < 2.35 then
					glyph(st, ch, o)
				else
					o.plate = false
					o.sh = { age = t - 2.35, seed = 420 + (i - 1) * 10 + jj, speed = 4.5, life = 0.8 }
					glyph(st, ch, o)
				end
			end
			if fr > 0 then
				sphere(st, W(st.F, c), 1.9 * S, ICE, 0.14 * fr, 1.2)
			end
		end
		once(st, "cageStar" .. i, 1.3, function()
			burst(
				st,
				W(st.F, c + V(0, 2.2, 0)),
				{ n = 2, speed = 0.3, life = 1, s0 = 0.6, s1 = 0.4, col = HOT, kind = "star", a = 1 }
			)
		end)
		shatterFX(st, 2.35, c, 0.9, 440 + (i - 1) * 5)
		crunch(st, 2.36, c, 0.7, 450 + i)
	end
end

-- MG4 collapse: letters spiral in to a shell around the mage, burst outward as projectiles, letters fall and shatter
MOVES.MG4 = function(st, t)
	local c = MH + V(0, 2.2, 0)
	local ens = { V(-1.5, 0, 0.4), V(-7, 0, 2.6), V(-1.6, 0, -3.6), V(-7.4, 0, -2.4) }
	circle(st, {
		c = MH + V(0, 0.06, 0),
		r = 3.2,
		design = DESIGN,
		t = t * (1 + 2 * sm(0.3, 1.4, t)),
		a = 1 - sm(2.8, 3.3, t),
		prog = sm(0, 0.8, t),
		rise = if t < 1.4 then 0.6 * sm(0.3, 1.3, t) else 0.6 * (1 - sm(1.4, 1.6, t)),
		text = "כחכחכחכח",
	})
	local n = 18
	local txt = chars("אורכחאשברקתהאורכחאש")
	for i = 0, n - 1 do
		local g = i * 2.399
		local el = math.acos(1 - 2 * (i + 0.5) / n)
		local dir = V(math.sin(el) * math.cos(g + t * 0.8), math.cos(el), math.sin(el) * math.sin(g + t * 0.8))
		local R1, U1 = basis(dir)
		local ch = txt[i + 1]
		if t < 1.4 then
			local k = sm(0.1 + i * 0.02, 0.9 + i * 0.02, t)
			glyph(st, ch, { pos = c + dir * lerp(10, 2, eo(k)), R = R1, U = U1, size = 0.7, a = k })
		elseif t < 2.4 then
			local k = clamp((t - 1.4) / 0.5)
			local p = c + dir * lerp(2, 8.5, eo(k))
			p = V(p.X, math.max(0.4, p.Y - (if t > 1.9 then (t - 1.9) * 6 else 0)), p.Z)
			glyph(st, ch, { pos = p, R = R1, U = U1, size = 0.8, a = 1 })
			if k < 1 and i % 3 == 0 then
				boltTrail(st, t, 0.08, function(tt)
					return c + dir * lerp(2, 8.5, eo(clamp((tt - 1.4) / 0.5)))
				end, 0.6)
			end
		else
			local p0 = c + dir * 8.5
			glyph(st, ch, {
				pos = V(p0.X, 0.4, p0.Z),
				R = R1,
				U = U1,
				size = 0.8,
				a = 1,
				sh = { age = t - 2.4 - (i % 4) * 0.03, seed = 500 + i, speed = 2.5, life = 0.8 },
			})
		end
	end
	if t < 1.4 then
		local k = sm(0.2, 1.35, t)
		sphere(st, W(st.F, c), 2.2 * S, ICE, 0.14 * k)
	end
	impact(st, 1.4, MH + V(0, 0.5, 0), 1.6, 520, { radius = 3.4, mark = "כ" })
	local ak = clamp((t - 1.4) / 0.6)
	if ak > 0 and ak < 1 then
		for i = 0, 1 do
			ring(st, V(MH.X, 0.5 + i * 1.2, MH.Z), lerp(1, 8.5, eo(ak)), i == 0, (1 - ak) * (1 - ak) * 0.9)
		end
		sphere(st, W(st.F, c), lerp(1, 8, eo(ak)) * S, ICE, (1 - ak) * 0.22, 0.45)
	end
	local hp = ens[1] + V(0.2, 2.5, 0)
	crunch(st, 1.55, hp, 1.1, 530)
	shatterFX(st, 1.55, hp, 1, 531)
	if t > 2.4 then
		for i = 0, 5 do
			shatterFX(st, 2.4 + (i % 4) * 0.03, MH + V(math.cos(i) * 7, 0.5, math.sin(i) * 7), 0.5, 540 + i * 3)
		end
	end
end

-- MG5 blink: a circle under her feet, she breaks into a stream of letters, they fly 10 units and rebuild her in a second circle
MOVES.MG5 = function(st, t)
	local a0, a1 = V(3.4, 1.6, 0), V(-6.6, 1.6, 0)
	if t <= 1 then
		circle(st, {
			c = V(3.4, 0.06, 0),
			r = 1.9,
			design = DESIGN,
			t = t * 3,
			a = 1,
			prog = sm(0, 0.35, t),
			rise = 0.8 * sm(0.2, 0.4, t),
			text = "אור",
		})
	else
		circle(st, {
			c = V(3.4, 0.06, 0),
			r = 1.9,
			design = DESIGN,
			t = 3,
			a = 1,
			prog = 1,
			rise = 0.8,
			text = "אור",
			sh = { age = t - 1, seed = 600, speed = 2.5, life = 0.8 },
		})
	end
	circle(st, {
		c = V(-6.6, 0.06, 0),
		r = 1.9,
		design = DESIGN,
		t = -t * 3,
		a = 1 - sm(1.8, 2.25, t),
		prog = sm(0.5, 0.66, t),
		rise = 0.8 * (1 - sm(0.62, 1.1, t)),
		text = "אור",
	})
	local txt = chars("אורכחאשברקתהי")
	for i = 0, 12 do
		local s0, s1 = 0.36 + i * 0.008, 0.58 + i * 0.004
		if t >= s0 - 0.05 and t <= s1 + 0.06 then
			local off = V(0, (i % 5) * 0.45 - 0.2, ((i * 7) % 5 - 2) * 0.25)
			local function path(tt: number): Vector3
				local kk = clamp((tt - s0) / (s1 - s0))
				local q = (a0 + off):Lerp(a1 + off, ei(kk) * 0.6 + kk * 0.4)
				return q + V(0, math.sin(math.pi * kk) * (1 + (i % 3) * 0.6), 0)
			end
			glyph(st, txt[i + 1], { pos = path(t), R = V(0, 0, 1), U = UP, size = 0.55, a = 1 })
			local k = clamp((t - s0) / (s1 - s0))
			if i % 3 == 0 and k > 0 and k < 1 then
				boltTrail(st, t, 0.07, path, 0.7)
			end
		end
	end
	shatterFX(st, 0.4, a0, 0.8, 610)
	impact(st, 0.62, V(a1.X, 0.5, a1.Z), 0.6, 620, { radius = 2.2 })
end

-- MG6 arcane missiles: three letters orbit the staff, home in on curved paths, brand the target, then link and detonate
MOVES.MG6 = function(st, t)
	local ep = V(4.6, 0, 0)
	local chs = chars("אשת")
	local orb = st.F.orbS
	local hits = { 0.95, 1.1, 1.25 }
	for i = 1, 3 do
		local j = i - 1
		local h = hits[i]
		local t0 = 0.55 + j * 0.1
		local side = (j - 1) * 3.2
		local tgt = ep + V(-0.6, 2.2 + j * 0.55, (j - 1) * 0.55)
		if t < t0 then
			local k = sm(0.05, 0.45, t)
			local an = t * 4 + j * TAU / 3
			glyph(st, chs[i], {
				pos = orb + V(math.cos(an) * 0.9, math.sin(an) * 0.9, 0) * k,
				R = V(0, 0, 1),
				U = UP,
				size = 0.6 * k,
				a = k,
			})
		end
		local function at(tt: number): Vector3
			local k = clamp((tt - t0) / (h - t0))
			local ctrl = MH + V(3.5, 4.5 + j, side)
			return orb * ((1 - k) * (1 - k)) + ctrl * (2 * k * (1 - k)) + tgt * (k * k)
		end
		if win(t, t0, h) then
			bolt(st, t, at(t), at(t + 0.01) - at(t), chs[i], 0.8, j)
			boltTrail(st, t, 0.2, at)
		end
		if t >= h and t < 1.75 then
			glyph(st, chs[i], { pos = tgt, R = V(0, 0, 1), U = UP, size = 0.75, a = 1 + 0.5 * math.sin((t - h) * 30) })
		end
		if t >= 1.75 then
			glyph(st, chs[i], {
				pos = tgt,
				R = V(0, 0, 1),
				U = UP,
				size = 0.75,
				a = 1.2,
				sh = { age = t - 1.75, seed = 650 + j, speed = 5, life = 0.9 },
			})
		end
		crunch(st, h, tgt, 0.5, 660 + j, V(-1, 0, 0))
		shatterFX(st, h, tgt, 0.4, 670 + j * 3)
		if t > 1.3 and t < 1.8 then
			local nj = (j + 1) % 3
			local nx = ep + V(-0.6, 2.2 + nj * 0.55, (nj - 1) * 0.55)
			sbeam(st, tgt, nx, 0.5, true, sm(1.3, 1.45, t))
		end
	end
	if t > 0.55 and t < 0.75 then
		local Rf, Uf = basis(V(1, 0, 0))
		ring(st, orb, lerp(0.3, 1.6, eo((t - 0.55) / 0.2)), true, 1 - (t - 0.55) / 0.2, Rf:Cross(Uf))
	end
	circle(st, {
		c = ep + V(-0.7, 2.75, 0),
		N = V(-1, 0, 0),
		r = 1.6,
		design = DESIGN,
		t = t * 2,
		a = sm(1.3, 1.5, t) * (1 - sm(1.75, 1.95, t)),
		prog = sm(1.3, 1.6, t),
		text = "אשת",
	})
	impact(st, 1.75, ep + V(-0.6, 2.6, 0), 1, 680, { radius = 2.4, normal = V(-1, 0, 0) })
end

-- MG7 gravity well: a circle opens in the sky, a helix of letters pulls them in, the sky circle slams down
MOVES.MG7 = function(st, t)
	local C0 = V(4.4, 0, 0)
	local pull = sm(0.8, 2.4, t)
	local orb = st.F.orbS
	local function at(tt: number): Vector3
		return orb:Lerp(C0 + V(0, 5, 0), eo(clamp((tt - 0.45) / 0.3)))
	end
	if win(t, 0.45, 0.75) then
		bolt(st, t, at(t), at(t + 0.01) - at(t), "כ", 1, 7)
		boltTrail(st, t, 0.14, at)
	end
	local a = sm(0.75, 0.95, t)
	local skyY = if t < 2.75 then 5 else lerp(5, 0.1, ei(clamp((t - 2.75) / 0.25)))
	if t < 3.0 then
		circle(st, {
			c = V(C0.X, skyY, C0.Z),
			N = V(0, -1, 0),
			r = 3.4,
			design = DESIGN,
			t = t * (1.5 + pull * 2),
			a = a,
			prog = sm(0.75, 1.15, t),
			text = "כחכחכחכח",
		})
	else
		circle(st, {
			c = V(C0.X, 0.1, C0.Z),
			N = UP,
			r = 3.4,
			design = DESIGN,
			t = 3,
			a = 1,
			prog = 1,
			text = "כחכחכחכח",
			sh = { age = t - 3, seed = 700, speed = 4, life = 0.9 },
		})
	end
	if t < 3 then
		circle(st, {
			c = V(C0.X, 0.06, C0.Z),
			r = 3.8,
			design = "seal",
			t = -t * 1.2,
			a = a * 0.8,
			prog = sm(0.8, 1.3, t),
			text = "אור",
		})
	end
	if t > 0.8 and t < 3.0 then
		local c = C0 + V(0, 2.4, 0)
		local hel = chars("אורכחאשברקתהיל")
		for i = 0, 13 do
			local u = (t * 0.5 + i / 14) % 1
			local an = u * 12 + i
			local rr = 3.4 * (1 - u * 0.85)
			glyph(st, hel[i + 1], {
				pos = C0 + V(math.cos(an) * rr, 4.6 - u * 4.2, math.sin(an) * rr),
				R = V(-math.sin(an), 0, math.cos(an)),
				U = UP,
				size = 0.55,
				a = a * sm(0, 0.1, u) * (1 - sm(0.85, 1, u)),
			})
		end
		sphere(st, W(st.F, c), 1.4 * S, ICE, a * 0.22)
		for b = 0, 7 do
			once(st, "pull" .. b, 0.8 + b * 0.27, function()
				burst(
					st,
					W(st.F, c),
					{ n = 6, inward = 5, speed = 7, life = 0.7, s0 = 0.8, s1 = 0.15, col = HOT, kind = "shard", a = a }
				)
			end)
		end
	end
	impact(st, 0.75, C0 + V(0, 4.6, 0), 0.5, 720, { radius = 1.5 })
	impact(st, 3.0, C0 + V(0, 0.4, 0), 1.8, 730, { radius = 3.6, mark = "כ" })
end

-- MG8 meteor: a circle written in the sky, a carved stone tablet "אש" falls through it, shatters into its letters
MOVES.MG8 = function(st, t)
	local C0 = V(4.6, 0, 0)
	local SKY = C0 + V(0, 10, 0)
	circle(st, {
		c = SKY,
		N = V(0, -1, 0),
		r = 4.2,
		design = DESIGN,
		t = t * 1.2,
		a = 1 - sm(2, 2.6, t),
		prog = sm(0.2, 0.85, t),
		text = "אשאשאשאש",
	})
	circle(st, {
		c = V(C0.X, 0.06, C0.Z),
		r = 3,
		design = "seal",
		t = -t,
		a = sm(0.5, 0.8, t) * (1 - sm(1.7, 1.8, t)),
		prog = sm(0.5, 0.9, t),
		text = "אש",
	})
	local k0 = sm(0.85, 1.7, t)
	local land = C0 + V(0, 1.6, 0)
	local p = SKY:Lerp(land, ei(k0))
	local spin = (1 - k0) * 2.5
	local R1, U1 = V(math.cos(spin), 0, math.sin(spin)), UP
	if t > 0.85 and t < 1.7 then
		local Rw, Uw = Wd(st.F, R1).Unit, Wd(st.F, U1).Unit
		stoneBox(st, W(st.F, p), Rw, Uw, 3.4 * S, 2.6 * S, 0.6 * S)
		word(
			st,
			"אש",
			{ pos = p + R1:Cross(U1) * 0.32, R = R1, U = U1, size = 1.3, mode = "carve", d = 0.7, a = 1.3 }
		)
		word(
			st,
			"אש",
			{ pos = p - R1:Cross(U1) * 0.32, R = -R1, U = U1, size = 1.3, mode = "carve", d = 0.7, a = 1.3 }
		)
		strail(st, t, 0.25, function(tt)
			return SKY:Lerp(land, ei(sm(0.85, 1.7, tt)))
		end, 1, 2.6)
		glow(st, W(st.F, p), 6 * S * 2, ICE, 0.15)
	end
	if t >= 1.7 then
		word(st, "אש", {
			pos = land,
			R = R1,
			U = U1,
			size = 1.3,
			a = 1.3,
			sh = { age = t - 1.7, seed = 800, speed = 6, life = 1.4 },
		})
		local age = t - 1.7
		for i = 0, 8 do
			local r = rngOf(810 + i)
			local rx, rz, ra, rb = r() - 0.5, r() - 0.5, r() - 0.5, r() - 0.5
			local q = C0 + V(rx * 2.4, 1.6 + 6 * age - 9 * age * age, rz * 2.4) + V(ra, 0, rb) * 5 * age
			if q.Y > 0.2 and age < 1.2 then
				local Rq, Uq = V(1, 0, 0), V(0, math.cos(age * 6 + i), math.sin(age * 6 + i))
				stoneBox(st, W(st.F, q), Wd(st.F, Rq).Unit, Wd(st.F, Uq).Unit, 0.9 * S, 0.7 * S, 0.5 * S)
			end
		end
	end
	impact(st, 1.7, C0 + V(0, 0.3, 0), 2, 820, { radius = 3.2 })
	once(st, "meteorRocks", 1.7, function()
		rockBurst(st, W(st.F, C0), { n = 12, seed = 821, speed = 5, up = 9, size = 0.35, life = 1.6 })
	end)
	local burn = sm(1.9, 2.2, t) * (1 - sm(3.4, 3.9, t))
	if burn > 0 then
		word(st, "אש", {
			pos = V(C0.X, 0.07, C0.Z),
			R = FL[1],
			U = FL[2],
			size = 2.2,
			a = burn * (0.8 + 0.2 * math.sin(t * 9)),
			d = 0.05,
			prog = sm(1.9, 2.3, t),
		})
		once(st, "ember" .. math.floor(t / 0.2), math.floor(t / 0.2) * 0.2, function()
			burst(st, W(st.F, V(C0.X, 0.2, C0.Z)), {
				n = 4,
				dir = UP,
				speed = 2.5,
				spread = 0.9,
				grav = -2.5,
				drag = 1,
				life = 0.9,
				s0 = 0.3,
				s1 = 0.08,
				col = HOT,
				col2 = ICE,
				kind = "ember",
				a = burn,
			})
		end)
	end
end

-- MG9 rune prison: a ground circle and its twin in the sky, stone bars of carved letters lock the group, pulses
-- tick, the sky ring slams down and everything bursts
MOVES.MG9 = function(st, t)
	local C0, SKY, RB, NB = V(4.6, 0, 0), 5.6, 3.3, 8
	local ens = { V(3.6, 0, -1.1), V(5.5, 0, -1.3), V(3.9, 0, 1.2), V(5.6, 0, 0.9), V(4.6, 0, -0.1) }
	local lock = t >= 1.0 and t < 3.75
	local drop = if t < 3.5 then 0 else ei(clamp((t - 3.5) / 0.25))
	local topY = lerp(SKY, 0.35, drop)
	local orb = st.F.orbS
	local function at(tt: number): Vector3
		local k = clamp((tt - 0.5) / 0.3)
		return orb:Lerp(C0 + V(0, SKY, 0), eo(k)) + V(0, math.sin(math.pi * k) * 1.2, 0)
	end
	if win(t, 0.5, 0.8) then
		bolt(st, t, at(t), at(t + 0.01) - at(t), "כ", 1, 9)
		boltTrail(st, t, 0.14, at)
	end
	local ca = sm(0.6, 0.85, t)
	local sh: Shatter? = if t >= 3.75 then { age = t - 3.75, seed = 900, speed = 5, life = 1 } else nil
	if t > 0.6 and (not sh or sh.age < 1.1) then
		circle(st, {
			c = V(C0.X, 0.06, C0.Z),
			r = 4.2,
			design = DESIGN,
			t = t * (1 + 2 * sm(3.3, 3.75, t)),
			a = ca * (if sh then 0.45 else 1),
			prog = sm(0.6, 1.0, t),
			rise = 0.15 * sm(0.6, 1, t),
			text = "כלאכלאכלאכלא",
			sh = sh,
		})
		local sh2: Shatter? = nil
		if sh then
			sh2 = table.clone(sh) :: Shatter
			sh2.seed = 950
		end
		circle(st, {
			c = V(C0.X, topY, C0.Z),
			N = V(0, -1, 0),
			r = 4.2,
			design = DESIGN,
			t = -t * 1.4,
			a = ca * (if sh then 0.45 else 1),
			prog = sm(0.7, 1.05, t),
			text = "אורכחאורכח",
			sh = sh2,
		})
	end
	-- the stone bars: carved letter columns burst up from the ground
	local COL = chars("כלאאורכחאש")
	local function barPos(b: number, tt: number): (Vector3, number)
		local an = b / NB * TAU + 0.2 + tt * 0.15 * (1 - drop)
		return V(C0.X + math.cos(an) * RB, 0, C0.Z + math.sin(an) * RB), an
	end
	if t > 0.85 and t < 3.75 + 1.2 then
		for b = 0, NB - 1 do
			local p0, an = barPos(b, t)
			local R1 = V(-math.sin(an), 0, math.cos(an))
			local sp = (topY - 0.4) / 6
			local rise = eo(sm(0.85 + b * 0.02, 1.0 + b * 0.02, t))
			if t < 3.75 then
				slab(st, st.F, p0, rise * (topY - 0.2), 0.55, an, 0)
				sbeam(st, V(p0.X, 0.15, p0.Z), V(p0.X, topY - 0.1, p0.Z), 0.35, false, 0.35 * rise)
			end
			for j = 0, 5 do
				local o: GlyphO = {
					pos = V(p0.X, 0.55 + j * sp * rise, p0.Z) + R1:Cross(UP) * -0.3,
					R = R1,
					U = UP,
					size = 0.75,
					a = rise * (1 + 0.4 * math.max(0, math.sin(t * 7 + b + j))),
					mode = "carve",
				}
				local ch = COL[(b + j) % #COL + 1]
				if t < 3.75 then
					glyph(st, ch, o)
				else
					o.sh = {
						age = t - 3.75 - j * 0.015,
						seed = 1000 + b * 17 + j,
						speed = 6,
						life = 1.1,
						from = V(C0.X, o.pos.Y, C0.Z),
					}
					glyph(st, ch, o)
				end
			end
			once(st, "topple" .. b, 3.75, function()
				rockBurst(
					st,
					W(st.F, V(p0.X, 1.5, p0.Z)),
					{ n = 4, seed = 1050 + b, speed = 5, up = 5, size = 0.3, life = 1.3 }
				)
			end)
		end
	end
	-- damage ticks: a pulse runs up every bar, a ring closes in
	for ti, h in { 1.6, 2.1, 2.6, 3.1 } do
		local age = t - h
		if age >= -0.35 and age <= 0.9 then
			if age < 0 then
				local u = (age + 0.35) / 0.35
				for b = 0, NB - 1 do
					local p0 = barPos(b, t)
					glow(st, W(st.F, V(p0.X, lerp(0.3, topY, u), p0.Z)), 0.9 * S * 2, HOT, 0.9, R.Tex.Flash1)
				end
			else
				ring(st, V(C0.X, 0.1, C0.Z), lerp(RB, 0.5, eo(clamp(age / 0.3))), true, (1 - clamp(age / 0.25)) * 0.35)
				for i, p in ens do
					crunch(st, h, p + V(0, 2, 0), 0.45, 1100 + ti * 10 + i)
				end
			end
		end
	end
	if t > 0.95 and t < 1.5 then
		local ra = 0.3 * (1 - clamp((t - 1) / 0.25))
		if ra > 0.01 then
			local rr = lerp(1, 4.6, eo(clamp((t - 1) / 0.25)))
			ring(st, V(C0.X, 0.1, C0.Z), rr, true, ra)
			ring(st, V(C0.X, SKY, C0.Z), rr, true, ra)
		end
	end
	if lock then
		once(st, "lockEmber" .. math.floor(t / 0.25), math.floor(t / 0.25) * 0.25, function()
			burst(st, W(st.F, V(C0.X, 0.4, C0.Z)), {
				n = 3,
				dir = UP,
				spread = 0.2,
				speed = 1.5,
				grav = 1.5,
				life = 1.2,
				s0 = 0.25,
				s1 = 0.05,
				col = HOT,
				col2 = ICE,
				kind = "ember",
				a = 0.8,
			})
		end)
	end
	impact(st, 3.75, C0 + V(0, 0.4, 0), 1.5, 1300, { radius = 2.6 })
	if t >= 3.75 then
		local burn = sm(3.85, 4.1, t)
		word(st, "כלא", {
			pos = V(C0.X, 0.07, C0.Z),
			R = FL[1],
			U = FL[2],
			size = 2.4,
			a = burn * (0.75 + 0.25 * math.sin(t * 9)),
			d = 0.04,
		})
		once(st, "burn" .. math.floor(t / 0.2), math.floor(t / 0.2) * 0.2, function()
			burst(st, W(st.F, V(C0.X, 0.2, C0.Z)), {
				n = 4,
				dir = UP,
				speed = 2,
				spread = 0.9,
				grav = -2,
				drag = 1,
				life = 0.8,
				s0 = 0.3,
				s1 = 0.08,
				col = HOT,
				col2 = ICE,
				kind = "ember",
				a = burn,
			})
		end)
	end
end

-- PUBLIC API --------------------------------------------------------------------------------------------------------

export type Anchors = {
	caster: Vector3, -- sample caster anchor
	target: Vector3?, -- sample target anchor
	fwd: Vector3, -- sample forward
	split: number?,
}

local states: { [any]: State } = setmetatable({}, { __mode = "k" }) :: any

function MageRune.init()
	loadMeshes()
	solo = nil
	if RunService:IsStudio() then
		local function readSolo()
			local v = ReplicatedStorage:GetAttribute("MageFXSolo")
			solo = if type(v) == "string" and v ~= "" then v else nil
		end
		readSolo()
		ReplicatedStorage:GetAttributeChangedSignal("MageFXSolo"):Connect(readSolo)
	end
end

function MageRune.has(key: string): boolean
	return MOVES[key] ~= nil
end

-- the texture and mesh ids (PreloadAsync)
function MageRune.assets(): { string }
	local list = {}
	for _, id in R.Tex do
		table.insert(list, img(id))
	end
	-- meshes are not preloaded here: loadMeshes() fetches them at init (a raw mesh id in PreloadAsync
	-- only logs "Asset type does not match")
	return list
end

-- One frame of a cast at sample time `tau`. cast: the MageFX cast (key, fwd, right); anchors: the move's sample
-- anchors; casterAt / targetAt: their world points (feet); orb: the staff crystal; hits: the move's {time, big}.
function MageRune.frame(
	cast: any,
	key: string,
	tau: number,
	anchors: Anchors,
	casterAt: Vector3,
	targetAt: Vector3?,
	orb: Vector3?,
	hits: { { number } },
	folder: Folder,
	low: boolean,
	_isLocal: boolean
)
	local fn = MOVES[key]
	if not fn then
		return
	end
	local st = states[cast]
	local sf = anchors.fwd.Unit
	local F: Frame = {
		cS = anchors.caster,
		tS = anchors.target,
		sf = sf,
		sr = sf:Cross(UP),
		split = anchors.split or 3.4,
		cW = casterAt,
		tW = targetAt,
		f = cast.fwd,
		r = cast.right,
		orbS = anchors.caster + sf * 1.2 + V(0, 4, 0),
	}
	if orb then
		local d = orb - casterAt
		F.orbS = anchors.caster + sf * (d:Dot(cast.fwd) / S) + UP * (d.Y / S) + F.sr * (d:Dot(cast.right) / S)
	end
	if not st then
		local f = Instance.new("Folder")
		f.Name = "MageRune_" .. key
		f.Parent = folder
		st = {
			folder = f,
			F = F,
			t = tau,
			quads = {},
			nq = 0,
			beams = {},
			nb = 0,
			balls = {},
			nball = 0,
			cores = {},
			ncore = 0,
			slabs = {},
			nslab = 0,
			boxes = {},
			nbox = 0,
			cyls = {},
			ncyl = 0,
			glows = {},
			ng = 0,
			fired = {},
			low = low,
			isLocal = _isLocal,
		} :: any
		states[cast] = st
	end
	st.F = F
	st.t = tau
	st.low = low
	beginFrame(st)
	local ok, err = pcall(fn, st, tau)
	if not ok then
		warn("[MageRune] " .. key .. ": " .. tostring(err))
	end
	-- look 2: toon impact volumes on every contact (engine.js toonHits; MageFX plays the inverted frames)
	for i, hit in hits do
		local h, big = hit[1], hit[2] == 1
		once(st, "toon" .. i, h, function()
			local aim = TOON_AT[key] or (MH + V(6, 0, 0))
			if big then
				toonImpact(st, W(F, V(aim.X, 0.05, aim.Z)), 1.35, 2, nil, 1.0)
			else
				local to = (MH - aim) * Vector3.new(1, 0, 1)
				to = if to.Magnitude > 1e-3 then to.Unit else V(-1, 0, 0)
				local at = V(aim.X, 2.2, aim.Z) + to * 0.5
				toonImpact(st, W(F, at), 0.55, 1, Wd(F, to + V(0, 0.35, 0)), 0.5)
			end
		end)
	end
	endFrame(st)
end

function MageRune.clear(cast: any)
	local st = states[cast]
	if st then
		states[cast] = nil
		st.folder:Destroy()
	end
end

return MageRune
