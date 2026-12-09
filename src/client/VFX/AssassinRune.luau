--!strict
-- The Assassin's picked moves (AS1-AS7, style C "razor glint", set crimson, look 2 neon toon), rebuilt 1:1 from
-- the approved sample in real Roblox systems, the way the Tank (TankRune), the Warrior (WarriorRune) and the Mage
-- (AssassinRune) were. Source: art/vfx/class-preview-3d assassin.js (style C paths: cut, airSlash, xcut, ghost, the
-- seven fx(t)) + engine.js (burst, rockBurst, crunch, ring, beam, sphere, decal, afterimage; look 2 = toonHits +
-- the inverted frames). The sample is immediate-mode (fx(t) draws every frame), so this is too: AssassinFX calls
-- AssassinRune.frame(clip, tau) each frame with the clip's sample clock and every layer is redrawn from pools.
-- Systems:
--   crescent slashes, sigils, rings,   flat parts with a SurfaceGui on both faces (sprites: the banded crescent,
--   stars                              the hexsigil / starsigil decals, the banded ring sheet, the star flipbook)
--   X cuts, flash lines, blink lines,  Beams with banded strips (white core + crimson body)
--   star lines, knife trails
--   white flash spheres, dark cores,   Neon balls, a black ball with a painted rim, the sample's rock mesh
--   thrown knives, glowing chips       (MageRock, the group's icosahedron) as knives and chips
--   afterimages                        snapshots of the hero's real limbs and armour, Neon white, fading
--   flash, smoke, embers, shards       ParticleEmitter:Emit with the sample's sprites (event beats, once each)
--   toon impact volumes                the sample's crown, cup, jagged ring and spikes (the Tank's uploads)
--   post                               AssassinFX: the sample's grade, its inverted frames, the camera kick
-- Sample frame: the hero starts at the move's Start facing +x (right = +z). A sample point maps into the
-- caster's frame or, past the move's split, into the target's frame.
-- Client only, cosmetic: no gameplay number is read or set.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Cfg = require(ReplicatedStorage.Shared.Config.AssassinFXConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)

local R = Cfg.Rune
local AssassinRune = {}

local TAU = math.pi * 2
local UP = Vector3.yAxis
local S: number = Cfg.UnitStuds

-- Studio film only: ReplicatedStorage attribute "AssassinFXSolo" = "particles" | "sprites" | "beams" | "meshes" |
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

-- PALETTE (crimson, style C, look 2): the neon toon bands turn the white-hot cuts crimson-edged, the cores black
local MAIN: Color3 = R.Main
local WHITE: Color3 = Color3.new(1, 1, 1)
local DARK: Color3 = R.Dark
local STEEL: Color3 = R.Steel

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
	knives: { Solid },
	nknife: number,
	glows: { Glow },
	ng: number,
	fired: { [string]: boolean },
	low: boolean,
	character: Model?,
	enemies: { Model }?,
}

local function newQuad(folder: Instance): Quad
	local p = Instance.new("Part")
	p.Name = "AssassinRune"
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
	p.Name = "AssassinRuneBeam"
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
	p.Name = "AssassinRuneSolid"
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
		rim.ImageColor3 = MAIN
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
				warn(`[AssassinRune] mesh {name} not made: {made}`)
			end
		end)
	end
end

-- the sample's P.glow / P.flash: a soft camera-facing dot (world, studs)
local function glow(st: State, pos: Vector3, size: number, col: Color3, a: number, tex: number?, cell: number?)
	if not shown("sprites") or a <= 0.01 or size < 0.03 then
		return
	end
	st.ng += 1
	local g = st.glows[st.ng]
	if not g then
		local p = Instance.new("Part")
		p.Name = "AssassinRuneGlow"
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
	if cell then -- a 4 x 4 flipbook cell (the sample's P.star / P.flash frame)
		local c = R.CellPx
		g.image.ImageRectOffset = Vector2.new((cell % 4) * c, (cell // 4 % 4) * c)
		g.image.ImageRectSize = Vector2.new(c, c)
	else
		g.image.ImageRectOffset = Vector2.zero
		g.image.ImageRectSize = Vector2.zero
	end
	g.image.ImageColor3 = col
	g.image.ImageTransparency = 1 - clamp(a)
end

local function beginFrame(st: State)
	st.nq, st.nb, st.nball, st.ncore, st.nknife, st.ng = 0, 0, 0, 0, 0, 0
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
	hide(st.knives, st.nknife)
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
		warn("[AssassinRune] " .. tostring(err))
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
	p.Name = "AssassinRuneBurst"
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
		color = cols(o.col or MAIN, o.col2),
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
		m.Material = Enum.Material.Neon
		m.Color = o.glow or MAIN
		local base: Vector3 = R.Meshes.Rock.Size
		m.Size = base * s
		m.CFrame = CFrame.new(floor + UP * s) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
		local sel = Instance.new("SelectionBox") -- the glow on each chip (rockBurst glow: the set colour)
		sel.Adornee = m
		sel.Color3 = MAIN
		sel.LineThickness = 0.02
		sel.SurfaceTransparency = 0.8
		sel.SurfaceColor3 = MAIN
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
	m.Color = MAIN
	m.Parent = st.folder
	local hl: Highlight? = nil
	if not st.low and highlights < R.MaxHighlights then
		highlights += 1
		local h = Instance.new("Highlight")
		h.Adornee = m
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.FillColor = DARK
		h.FillTransparency = R.ToonCoreFill
		h.OutlineColor = WHITE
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

-- RINGS, BEAMS, TRAILS, DECALS (sample space in, world out) -----------------------------------------------------

local function P(st: State, pS: Vector3): Vector3
	return W(st.F, pS)
end

-- the camera's position (the sample faces its slashes, X cuts and rings to the camera)
local function camPos(): Vector3
	local c = workspace.CurrentCamera
	return if c then c.CFrame.Position else Vector3.new(0, 50, 50)
end
-- a sample-space normal that faces the camera from a sample point
local function toCam(st: State, pS: Vector3): Vector3
	local d = camPos() - P(st, pS)
	local F = st.F
	-- world -> sample direction
	return Vector3.new(d:Dot(F.f), d.Y, d:Dot(F.r))
end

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
		glowCol = WHITE,
		glowA = clamp(a * 1.6),
		bright = R.RingBrightness,
	})
end

-- engine.js beam(p0, p1, w, col, a): core (white) or body (crimson) strip
local function sbeam(st: State, p0: Vector3, p1: Vector3, w: number, hot: boolean, a: number)
	local F = st.F
	beam(st, W(F, p0), W(F, p1), w * 1.3 * S, w * 1.3 * S, a * 1.2, if hot then R.Tex.BeamHot else R.Tex.BeamMain)
end

-- engine.js trail(t, len, sampler): a tapered streak from the sampler's position `len` seconds ago to now
local function strail(st: State, t: number, len: number, at: (number) -> Vector3, a: number, w: number?, hot: boolean?)
	local F = st.F
	local p1 = at(t)
	local p0 = at(math.max(0, t - len))
	local mid = at(math.max(0, t - len * 0.5))
	local width = (w or 0.24) * S
	local tex = if hot then R.Tex.TrailHot else R.Tex.Trail
	beam(st, W(F, p0), W(F, mid), 0.02, width * 0.7, a * 0.7, tex)
	beam(st, W(F, mid), W(F, p1), width * 0.7, width, a, tex)
end

-- engine.js decal(kind, pos, radius, col, a, reveal, rot, normal): a banded sigil flat on the floor (or facing
-- `normal`), turned `rot`
local function decal(st: State, kind: string, pS: Vector3, radius: number, a: number, rot: number, normal: Vector3?)
	if a <= 0.01 or radius < 0.02 then
		return
	end
	local F = st.F
	local Rs, Us = basis(normal or UP)
	local N = Rs:Cross(Us)
	Rs, Us = rotAbout(Rs, N, rot), rotAbout(Us, N, rot)
	local pos = if normal then pS else V(pS.X, math.max(pS.Y, 0.03), pS.Z)
	local d = radius * 2 * S
	quad(st, "sprites", W(F, pos), Wd(F, Rs).Unit, Wd(F, Us).Unit, d, d, {
		image = img(if kind == "hexsigil" then R.Tex.Hexsigil else R.Tex.Starsigil),
		glowCol = WHITE,
		glowA = clamp(a),
		bright = R.DecalBrightness,
	})
end

-- P.star.add(pos, size, core, a, frame): a white twinkle from the star flipbook
local function star(st: State, pS: Vector3, size: number, a: number, frame: number)
	glow(st, P(st, pS), size * S * 2, WHITE, a, R.Tex.Star, math.floor(frame) % 16)
end
-- P.glow.add(pos, size, col, a)
local function pglow(st: State, pS: Vector3, size: number, a: number)
	glow(st, P(st, pS), size * S * 2, MAIN, a)
end

-- the sample's sphere() in sample space
local function ssphere(st: State, pS: Vector3, r: number, col: Color3, a: number)
	sphere(st, P(st, pS), r * S, col, a)
end

-- SHARED MOMENTS (engine.js crunch; assassin.js airSlash, cut, xcut, ghost, style C) -------------------------------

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
			col = WHITE,
			col2 = WHITE,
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

-- airSlash style C: a thin white crescent hanging in the air (facing the camera) + a white streak across it
local function airSlash(st: State, t0: number, pS: Vector3, size: number, roll: number, life: number)
	local age = st.t - t0
	if age < 0 or age > life then
		return
	end
	local k = age / life
	local F = st.F
	local pos = W(F, pS)
	local n = (camPos() - pos).Unit
	local u = rotAbout(UP, n, roll)
	local w = u:Cross(n).Unit
	u = n:Cross(w).Unit
	local sweep = eo(clamp(age / 0.08))
	local half = size / 0.8 * S
	quad(st, "sprites", pos - w * size * 0.6 * S, w, u, half * 2, half * 2, {
		image = img(R.Tex.Crescent),
		glowCol = WHITE,
		glowA = (1 - k) * 1.3 * sweep,
		bright = R.CrescentBrightness,
	})
	beam(
		st,
		pos - u * size * 1.2 * S + w * size * 0.3 * S,
		pos + u * size * 1.2 * S - w * size * 0.3 * S,
		0.25 * (1 - k) * 1.3 * S,
		0.25 * (1 - k) * 1.3 * S,
		1.4 * (1 - k) * 1.2,
		R.Tex.BeamHot
	)
end

-- cut style C (razor glint): thin white X crescents, glass shards, a hard white flash line, a white pop
local function cut(st: State, t0: number, pS: Vector3, pw: number, seed: number, normal: Vector3?)
	local age = st.t - t0
	if age < 0 then
		return
	end
	local pn = math.min(pw, 1)
	crunch(st, t0, pS, pw, seed, normal)
	local pos = P(st, pS)
	once(st, "cut" .. seed, t0, function()
		burst(
			st,
			pos,
			{ n = 1, speed = 0, life = 0.22, s0 = 1.2 * pw, s1 = 2.3 * pw, col = MAIN, kind = "flash", a = 0.65 }
		)
		burst(st, pos, {
			n = math.round(14 * pn),
			speed = 10 * pw,
			drag = 3,
			grav = -6,
			life = 0.6,
			s0 = 0.35,
			s1 = 0.1,
			col = WHITE,
			col2 = MAIN,
			kind = "shard",
			a = 1,
		})
	end)
	local nrm = normal or toCam(st, pS)
	local k = clamp(age / 0.28)
	if k < 1 then
		ring(st, pS, lerp(0.2, 1.7 * pw, eo(k)), true, 1.3 * (1 - k), toCam(st, pS))
	end
	airSlash(st, t0, pS, 1.5 * pw, 0.8 + seed, 0.5)
	airSlash(st, t0 + 0.03, pS, 1.5 * pw, -0.8 + seed, 0.5)
	if age < 0.12 then
		local side = UP:Cross(nrm.Unit)
		side = if side.Magnitude > 1e-3 then side.Unit else V(0, 0, 1)
		sbeam(st, pS - side * 3 * pw, pS + side * 3 * pw, 0.2, true, 1.6 * (1 - age / 0.12))
	end
	local sk = clamp(age / 0.2)
	if sk < 1 then
		ssphere(st, pS, lerp(0.2, 0.9 * pw, eo(sk)), WHITE, 1 - sk)
	end
end

-- xcut: a frozen white X (two crossed core + crimson strips) with a star at its heart, facing the camera
local function xcut(st: State, t: number, pS: Vector3, size: number, a: number, roll: number?)
	if a <= 0.01 then
		return
	end
	local n = toCam(st, pS).Unit
	local u = rotAbout(UP, n, (roll or 0) + 0.78)
	local w = u:Cross(n).Unit
	for _, d in { u, w } do
		sbeam(st, pS - d * size, pS + d * size, 0.22, true, 1.3 * a)
		sbeam(st, pS - d * size * 1.1, pS + d * size * 1.1, 0.6, false, 0.5 * a)
	end
	star(st, pS, 0.9 * size, a, t * 20)
end

-- AFTERIMAGES (engine.js afterimage: the hero's posed clone, style C = the core colour at alpha .16) ------------------

local GHOST_NAMES = {
	Head = true,
	UpperTorso = true,
	LowerTorso = true,
	LeftUpperArm = true,
	LeftLowerArm = true,
	LeftHand = true,
	RightUpperArm = true,
	RightLowerArm = true,
	RightHand = true,
	LeftUpperLeg = true,
	LeftLowerLeg = true,
	LeftFoot = true,
	RightUpperLeg = true,
	RightLowerLeg = true,
	RightFoot = true,
}

type Pose = { { part: BasePart, cf: CFrame } }

-- the hero's limbs (and armour plates) right now
local function poseOf(character: Model?): Pose?
	if not character then
		return nil
	end
	local out: Pose = {}
	for _, d in character:GetDescendants() do
		if #out >= R.GhostParts then
			break
		end
		if
			d:IsA("BasePart")
			and d.Name ~= "HumanoidRootPart"
			and d.Transparency < 0.9
			and d.Size.Magnitude > 0.3
			and d.Size.Magnitude < 12
			and (GHOST_NAMES[d.Name] or d:FindFirstAncestor("KitArmor") ~= nil)
		then
			table.insert(out, { part = d, cf = d.CFrame })
		end
	end
	return if #out > 0 then out else nil
end

-- one afterimage of `pose`, moved by `offset` (world), Neon white at alpha a0, fading over `life`; or held
-- (life = 0): returns the parts so the caller can move and fade them
local function afterimage(st: State, pose: Pose?, a0: number, life: number, offset: Vector3?): { BasePart }
	local list: { BasePart } = {}
	if not pose or not shown("meshes") or a0 <= 0.01 then
		return list
	end
	for _, e in pose do
		local part = e.part
		local g: BasePart
		if part:IsA("MeshPart") then
			g = part:Clone()
			g:ClearAllChildren();
			(g :: MeshPart).TextureID = ""
		else
			local p = Instance.new("Part")
			p.Size = part.Size
			g = p
		end
		g.Name = "AssassinRuneGhost"
		g.Anchored = true
		g.CanCollide = false
		g.CanQuery = false
		g.CanTouch = false
		g.CastShadow = false
		g.Massless = true
		g.Material = Enum.Material.Neon
		g.Color = WHITE
		g.CFrame = e.cf + (offset or Vector3.zero)
		g.Transparency = 1 - clamp(a0 * R.GhostAlpha)
		g.Parent = st.folder
		table.insert(list, g)
	end
	if life > 0 then
		for _, g in list do
			TweenService:Create(g, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Transparency = 1,
			}):Play()
			Debris:AddItem(g, life + 0.1)
		end
	end
	return list
end

-- a run of afterimages behind the moving hero (the sample: ghost(p(t - i*gap), 1 - i/n)): one snapshot every
-- `gap` sample seconds while the clock is in [a, b), each fading over n*gap
local function ghostRun(st: State, a: number, b: number, gap: number, n: number, a0: number)
	if st.t < a or st.t >= b + gap then
		return
	end
	local i = math.floor((st.t - a) / gap)
	once(st, `ghost{a}_{i}`, a + i * gap, function()
		local step = if st.low then 2 else 1
		if i % step == 0 then
			afterimage(st, poseOf(st.character), a0, n * gap / Cfg.Pace, nil)
		end
	end)
end

-- the enemies near a point (the sample's enemies: the stunned two in AS3), found once per cast
local function enemiesNear(st: State, at: Vector3, radius: number): { Model }
	if st.enemies then
		return st.enemies
	end
	local list: { Model } = {}
	for _, m in CollectionService:GetTagged(CombatConfig.Tag) do
		if m:IsA("Model") and m ~= st.character and not Players:GetPlayerFromCharacter(m) then
			local root = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and (root.Position - at).Magnitude <= radius then
				table.insert(list, m)
			end
		end
	end
	st.enemies = list
	return list
end

-- a thrown knife (the sample's E.rock(p, .18, ..., sy = 3): a long steel shard), world, sample size
local function knife(st: State, pos: Vector3, size: number, dir: Vector3, spin: number)
	local tpl = templates.Rock
	if not shown("meshes") or not tpl then
		return
	end
	st.nknife += 1
	local s = solidOf(st, st.knives, st.nknife, function()
		local m = tpl:Clone()
		m.Anchored = true
		m.CanCollide = false
		m.CanQuery = false
		m.CanTouch = false
		m.CastShadow = false
		m.Material = Enum.Material.Metal
		m.Color = STEEL
		local sel = Instance.new("SelectionBox")
		sel.Adornee = m
		sel.Color3 = WHITE
		sel.LineThickness = 0.015
		sel.SurfaceTransparency = 0.85
		sel.SurfaceColor3 = MAIN
		sel.Parent = m
		return m
	end)
	local base: Vector3 = R.Meshes.Rock.Size
	local d = if dir.Magnitude > 1e-3 then dir.Unit else UP
	local k = size * S
	s.part.Size = Vector3.new(base.X * k, base.Y * k * 3, base.Z * k)
	s.part.CFrame = CFrame.new(pos) * upCF(d) * CFrame.Angles(0, spin, 0)
	s.part.Transparency = 0
end

-- the dagger tips (the sample's tipPos(i)): the blade models' far ends, else the hands
local function tips(st: State): { Vector3 }
	local out: { Vector3 } = {}
	local ch = st.character
	if not ch then
		return out
	end
	for _, name in Cfg.BladeModels do
		local m = ch:FindFirstChild(name, true)
		local best: BasePart? = nil
		if m then
			local list = if m:IsA("BasePart") then { m :: Instance } else m:GetDescendants()
			for _, d in list do
				if d:IsA("BasePart") and (best == nil or d.Size.Magnitude > (best :: BasePart).Size.Magnitude) then
					best = d
				end
			end
		end
		if best then
			local s = best.Size
			local axis = if s.X >= s.Y and s.X >= s.Z
				then Vector3.new(s.X / 2, 0, 0)
				elseif s.Y >= s.Z then Vector3.new(0, s.Y / 2, 0)
				else Vector3.new(0, 0, s.Z / 2)
			table.insert(out, best.CFrame:PointToWorldSpace(axis * 0.9))
		end
	end
	if #out == 0 then
		for _, name in { "LeftHand", "RightHand" } do
			local h = ch:FindFirstChild(name)
			if h and h:IsA("BasePart") then
				table.insert(out, h.Position)
			end
		end
	end
	return out
end

-- THE MOVES (assassin.js setup, style C) ------------------------------------------------------------------------

type MoveFn = (st: State, t: number) -> ()
local MOVES: { [string]: MoveFn } = {}
-- where each move's toon impacts land (the sample's nearest enemy)
local TOON_AT: { [string]: Vector3 } = {
	AS1 = V(1.9, 0, 0),
	AS2 = V(2.4, 0, 0),
	AS3 = V(3.4, 0, -1),
	AS4 = V(5.2, 0, 0),
	AS5 = V(2, 0, 0),
	AS6 = V(3.6, 0, 0),
	AS7 = V(3.2, 0, 0),
}
local HITS: { [string]: { { number } } } = {
	AS1 = { { 0.3, 0 }, { 0.55, 0 }, { 0.8, 0 }, { 1.05, 1 } },
	AS2 = { { 1.05, 1 } },
	AS3 = { { 0.32, 1 } },
	AS4 = { { 0.62, 0 } },
	AS5 = { { 0.42, 0 }, { 1.3, 1 } },
	AS6 = { { 0.62, 1 } },
	AS7 = { { 0.75, 1 } },
}

-- AS1 frozen cuts: time stops (the grade), each stab freezes a white X in the air, the 4th sets all four off
MOVES.AS1 = function(st, t)
	local ep = V(1.9, 0, 0)
	local C = ep + V(0, 2.6, 0)
	local pts = { V(-0.5, 2.4, 0.3), V(-0.5, 2.9, -0.3), V(-0.5, 2.3, -0.35), V(-0.5, 2.8, 0.3) }
	for j, d in pts do
		pts[j] = ep + d
	end
	for j, hit in HITS.AS1 do
		local h, big = hit[1], hit[2] == 1
		if t >= h and t < 1.05 then
			xcut(st, t, pts[j], 0.75, sm(h, h + 0.04, t), (j - 1) * 0.5)
		end
		if not big and t > h and t < h + 0.08 then
			star(st, pts[j], 0.8, 1, 3)
		end
	end
	for j, p in pts do
		cut(st, 1.05 + (j - 1) * 0.025, p, 0.8, 70 + (j - 1) * 5, V(-1, 0.1, 0))
	end
	if t > 1.05 and t < 1.25 then
		sbeam(st, C + V(-3, -1, -3), C + V(3, 1, 3), 0.3, true, 1.5 * (1 - (t - 1.05) / 0.2))
	end
end

-- AS2 glass blinks: a charge glow on the blades, three instant blinks in a zigzag (a white line, an afterimage,
-- shattered glass each), the stab in the back, a weak-point mark that stays
MOVES.AS2 = function(st, t)
	local ep = V(2.4, 0, 0)
	if t < 0.66 then
		local k = sm(0, 0.6, t)
		for _, p in tips(st) do
			glow(st, p, (0.6 + 1.4 * k) * S * 2, MAIN, 0.4 * k)
			sphere(st, p, (0.1 + 0.3 * k) * S, MAIN, k)
		end
	end
	local B = { V(-2.6, 0, 0), V(-0.2, 0, 2.6), V(1.2, 0, -2.6), ep + V(2.2, 0, 0) }
	for i, tb in { 0.71, 0.81, 0.91 } do
		local age = t - tb
		if age < 0 or age > 0.5 then
			continue
		end
		local a, b = B[i] + V(0, 2.3, 0), B[i + 1] + V(0, 2.3, 0)
		if age < 0.12 then
			sbeam(st, a, b, 0.25, true, 1.5 * (1 - age / 0.12))
			sbeam(st, a, b, 0.9, false, 0.5 * (1 - age / 0.12))
		end
		once(st, "blink" .. i, tb, function()
			local pose = poseOf(st.character)
			local root = st.character and st.character:FindFirstChild("HumanoidRootPart")
			if pose and root and root:IsA("BasePart") then
				local feet = root.Position - UP * (root.Position.Y - st.F.cW.Y)
				afterimage(st, pose, 0.16, 0.5 / Cfg.Pace, P(st, B[i]) - feet)
			end
			burst(st, P(st, a), {
				n = 10,
				speed = 7,
				drag = 3,
				grav = -6,
				life = 0.5,
				s0 = 0.3,
				s1 = 0.1,
				col = WHITE,
				col2 = MAIN,
				kind = "shard",
				a = 1,
			})
		end)
	end
	local hp = ep + V(0.5, 2.6, 0)
	cut(st, 1.05, hp, 1.5, 210, V(1, 0, 0))
	local wk = sm(1.2, 1.35, t) * (1 - sm(2.4, 2.8, t))
	if wk > 0 then
		local wp = ep + V(0.7, 2.8, 0)
		decal(st, "hexsigil", wp, 1.1, wk * 1.3, t, V(1, 0, 0))
		xcut(st, t, wp + V(0.1, 0, 0), 0.5, wk * (0.6 + 0.4 * math.sin(t * 12)))
	end
end

-- AS3 flashbang: a white flash, glass shards, a white shock ring, stun stars over the enemies, a white line to
-- where he reappears, a star sigil on the floor, a puff of smoke where he comes back
MOVES.AS3 = function(st, t)
	local c = V(-2.6, 0, 0)
	local mid = c + V(0, 2.4, 0)
	local rp = c + V(-3, 2.4, 1.5)
	crunch(st, 0.32, c + V(0, 2, 0), 0.9, 302)
	once(st, "bang", 0.32, function()
		burst(st, P(st, mid), { n = 1, speed = 0, life = 0.4, s0 = 3, s1 = 9, col = WHITE, kind = "flash", a = 1 })
		burst(st, P(st, mid), {
			n = 24,
			speed = 12,
			drag = 2.5,
			grav = -6,
			life = 0.9,
			s0 = 0.35,
			s1 = 0.1,
			col = WHITE,
			col2 = MAIN,
			kind = "shard",
			a = 1,
		})
	end)
	local ak = clamp((t - 0.32) / 0.5)
	if ak > 0 and ak < 1 then
		ring(st, mid, lerp(0.4, 7, eo(ak)), true, 1.2 * (1 - ak), toCam(st, mid))
	end
	local stun = sm(0.5, 0.6, t) * (1 - sm(2.5, 2.7, t))
	if stun > 0 then
		local ens = enemiesNear(st, P(st, c), R.StunRadius)
		for i, m in ens do
			local root = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
			if not root or not root:IsA("BasePart") then
				continue
			end
			local top = root.Position + UP * R.StarsUp
			for s = 0, 2 do
				local an = t * 5 + s * TAU / 3 + i
				glow(
					st,
					top + Vector3.new(math.cos(an) * 0.8 * S, 0, math.sin(an) * 0.8 * S),
					0.6 * S * 2,
					WHITE,
					stun,
					R.Tex.Star,
					(s * 5 + math.floor(t * 10)) % 16
				)
			end
		end
	end
	if t > 0.34 and t < 0.6 then
		local k = sm(0.34, 0.5, t)
		sbeam(st, mid, mid:Lerp(rp, k), 0.25, true, 1.4 * (1 - sm(0.5, 0.6, t)))
	end
	decal(st, "starsigil", V(c.X, 0.03, c.Z), 3, sm(0.3, 0.4, t) * (1 - sm(1.6, 2.4, t)), t * 0.3)
	once(st, "back", 2.5, function()
		burst(
			st,
			P(st, rp),
			{ n = 10, speed = 5, drag = 3, life = 0.6, s0 = 0.8, s1 = 2, col = R.Smoke, kind = "smoke", a = 0.9 }
		)
	end)
	if t > 2.5 then
		ring(st, V(rp.X, 0.06, rp.Z), lerp(0.3, 2.4, eo(clamp((t - 2.5) / 0.3))), false, 1 - clamp((t - 2.5) / 0.5))
	end
end

-- AS4 latch dash, style C: dash smoke, afterimages along the path, glass shards where he steps, a white streak
-- up from the end of the run, the cut, a frozen X over it, a ring. (The sample runs up a wall the game does
-- not have: the wall beats land at the end of the dash, at the hero's height.)
MOVES.AS4 = function(st, t)
	once(st, "smoke", 0.2, function()
		burst(st, P(st, V(-5, 0.3, 0)), {
			n = 10,
			dir = Wd(st.F, V(-1, 0.2, 0)),
			spread = 0.6,
			speed = 7,
			drag = 3.5,
			life = 0.6,
			s0 = 0.8,
			s1 = 2.2,
			col = R.Smoke,
			kind = "smoke",
			a = 0.8,
		})
	end)
	ghostRun(st, 0.18, 1.05, 0.05, 5, 0.9 * 0.16)
	for i, tb in { 0.2, 0.32, 0.5, 0.62, 0.74 } do
		once(st, "step" .. i, tb, function()
			local root = st.character and st.character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				burst(st, root.Position - UP * 0.6 * S + st.F.f * 0.4 * S, {
					n = 6,
					speed = 5,
					drag = 3,
					life = 0.4,
					s0 = 0.25,
					s1 = 0.08,
					col = WHITE,
					col2 = MAIN,
					kind = "shard",
					a = 1,
				})
			end
		end)
	end
	local e = V(5.2, 0, 0)
	if t > 0.45 and t < 0.9 then
		sbeam(st, e + V(0.35, 0.2, 0), e + V(0.35, 0.2 + 4.2 * sm(0.45, 0.85, t), 0), 0.25, true, 1 - sm(0.8, 0.9, t))
	end
	cut(st, 0.62, e + V(0.4, 2.6, 0), 0.6, 425, V(-1, 0, 0))
	local xa = sm(0.95, 1.0, t) * (1 - sm(1.6, 2, t))
	xcut(st, t, e + V(0.4, 3.6, 0), 0.9, xa)
	local ta = t - 0.95
	if ta > 0 and ta < 0.7 then
		ring(
			st,
			e + V(0.7, 3.6, 0),
			lerp(0.3, 2.2, eo(clamp(ta / 0.35))),
			false,
			1 - ta / 0.7,
			toCam(st, e + V(0.7, 3.6, 0))
		)
	end
end

-- AS5 shadow step, style C: afterimages and a crimson-cored streak through the target, the cut; a white
-- afterimage stays where he started and slides in for the ambush, which cuts from both sides with an X
MOVES.AS5 = function(st, t)
	local ep = V(2, 0, 0)
	local amb = sm(0.6, 0.8, t) * (1 - sm(1.3, 1.35, t))
	if amb > 0 then
		for _, p in tips(st) do
			glow(st, p, 1.6 * S * 2, MAIN, 0.5 * amb)
			glow(st, p, 0.8 * S * 2, WHITE, amb, R.Tex.Star, math.floor(t * 20) % 16)
		end
		decal(st, "hexsigil", V(4.6, 0.04, 0), 1.6, amb, t)
	end
	local hp = ep + V(0.5, 2.7, 0)
	if t >= 0.28 and t < 0.62 then
		ghostRun(st, 0.28, 0.62, 0.035, 6, 0.16)
		local x = lerp(-3.2, 5.2, eo(sm(0.3, 0.5, t)))
		local a = 1 - sm(0.5, 0.62, t)
		sbeam(st, V(-3.2, 2.4, 0), V(x, 2.4, 0), 1.6, false, a)
		sbeam(st, V(-3.2, 2.4, 0), V(x, 2.4, 0), 0.3, true, a)
	end
	cut(st, 0.42, ep + V(0, 2.6, 0), 0.6, 510, V(0, 0, 1))
	cut(st, 1.3, hp, 1.5, 520, V(1, 0, 0))
	-- the white afterimage left at the start (the sample's img), sliding 3.8 toward the target at 1.1 -> 1.3
	local ia = sm(0.4, 0.5, t) * (1 - sm(1.4, 1.7, t))
	local held: { BasePart }? = (st :: any).held
	if ia > 0 and not held and st.t < 1.7 then
		local pose: Pose? = (st :: any).pose0
		held = afterimage(st, pose, 1, 0, nil);
		(st :: any).held = held;
		(st :: any).heldCF = {}
		for i, g in held :: { BasePart } do
			(st :: any).heldCF[i] = g.CFrame
		end
	end
	if held then
		local slide = if t > 1.1 then lerp(0, 3.8, eo(clamp((t - 1.1) / 0.2))) else 0
		local off = st.F.f * slide * S
		for i, g in held do
			g.CFrame = (st :: any).heldCF[i] + off
			g.Transparency = 1 - clamp(ia * 1.6 * 0.16 * R.GhostAlpha)
		end
	end
	if t > 1.3 then
		cut(st, 1.3, ep + V(-0.5, 2.7, 0), 1.2, 530, V(-1, 0, 0))
		xcut(st, t, ep + V(0, 2.7, 0), 1.4, 1 - sm(1.3, 1.6, t))
	end
	once(st, "ambushFlash", 1.3, function()
		burst(st, P(st, hp), { n = 1, speed = 0, life = 0.35, s0 = 2.6, s1 = 4, col = WHITE, kind = "flash", a = 0.7 })
	end)
end

-- AS6 venom fan, style C: nine knives fly up into a spinning ring over the enemies, rain down with white trails,
-- a cut where each lands, a white ring in the sky, a star sigil on the floor sparkling with glass
MOVES.AS6 = function(st, t)
	local o = V(-3.4, 2.6, 0)
	local RC = V(3.3, 6.5, 0)
	local rr = 3.2
	for i = 0, 8 do
		local an = i / 9 * TAU + t * 3
		local hang = RC + V(math.cos(an) * rr, math.sin(t * 4 + i) * 0.2, math.sin(an) * rr)
		local g = V(RC.X + math.cos(an) * rr * 0.6, 0.3, RC.Z + math.sin(an) * rr * 0.6)
		local p: Vector3
		if t < 0.3 then
			continue
		elseif t < 0.45 then
			p = o:Lerp(hang, eo(sm(0.3, 0.45, t)))
		elseif t < 0.55 then
			p = hang
		else
			local k = clamp((t - 0.55) / 0.07)
			p = hang:Lerp(g, ei(k))
			if k >= 1 then
				if t < 1 and (not st.low or i % 2 == 0) then
					cut(st, 0.62, V(g.X, 1.2, g.Z), 0.35, 600 + i, V(0, 1, 0))
				end
				continue
			end
		end
		local dir = if t < 0.55 then Wd(st.F, V(-math.sin(an), 0, math.cos(an))) else -UP
		knife(st, P(st, p), 0.18, dir, t * 20 + i)
		star(st, p, 0.5, 0.8, i + t * 12)
		if t > 0.55 then
			strail(st, t, 0.08, function(tt)
				local k = clamp((tt - 0.55) / 0.07)
				local hang2 = RC + V(math.cos(an) * rr, math.sin(tt * 4 + i) * 0.2, math.sin(an) * rr)
				return hang2:Lerp(g, ei(k))
			end, 1, 0.24, true)
		end
	end
	if t > 0.45 and t < 0.62 then
		ring(st, RC, 3.2, true, 0.6)
	end
	local za = sm(0.62, 0.7, t) * (1 - sm(2.3, 2.8, t))
	decal(st, "starsigil", V(RC.X, 0.03, RC.Z), 3.6, za, t * 0.3)
	if za > 0 then
		local b = math.floor(t / 0.25)
		once(st, "glint" .. b, b * 0.25, function()
			local r = rngOf(650 + b)
			for _ = 1, 3 do
				local an, d = r() * TAU, 3 * math.sqrt(r())
				burst(st, P(st, V(RC.X + math.cos(an) * d, 0.3, RC.Z + math.sin(an) * d)), {
					n = 1,
					dir = UP,
					spread = 0.3,
					speed = 1.5,
					life = 0.8,
					s0 = 0.25,
					s1 = 0.05,
					col = WHITE,
					col2 = MAIN,
					kind = "shard",
					a = za,
				})
			end
		end)
	end
end

-- AS7 death mark, style C: a hex mark over the target, six blinks round it drawing white star lines that fire,
-- the strike shatters it into glass and glowing chips, a ring collapses, a last crunch
MOVES.AS7 = function(st, t)
	local ep = V(3.2, 0, 0)
	local hp = ep + V(-0.3, 2.7, 0)
	local mk = sm(0, 0.3, t) * (1 - sm(0.75, 0.9, t))
	if mk > 0 then
		local mp = ep + V(0, 5.3, 0)
		decal(st, "hexsigil", mp, 1.1 + 0.1 * math.sin(t * 9), mk * 1.4, t, toCam(st, mp))
		ring(st, mp, 1.2, true, mk, toCam(st, mp))
	end
	local pts = {}
	for i = 0, 5 do
		local a = i * 2.2 + 0.4
		pts[i + 1] = ep + V(math.cos(a) * 2.2, 2.5, math.sin(a) * 2.2)
	end
	for i = 0, 5 do
		local tb = 0.4 + i * 0.05
		if t < tb + 0.05 or t > 1.0 then
			continue
		end
		local a, b = pts[i + 1], pts[(i + 1) % 6 + 1]
		local fire = if t > 0.72 then 1 + 2 * math.exp(-(t - 0.75) * 10) else 1
		sbeam(st, a, a:Lerp(b, sm(tb + 0.05, tb + 0.08, t)), 0.12, true, 0.9 * fire * (1 - sm(0.9, 1, t)))
		star(st, a, 0.5, 1, i)
	end
	once(st, "shatter", 0.75, function()
		burst(st, P(st, ep + V(0, 2.4, 0)), {
			n = 30,
			speed = 9,
			drag = 2,
			grav = -12,
			life = 1.3,
			s0 = 0.45,
			s1 = 0.12,
			col = WHITE,
			col2 = MAIN,
			kind = "shard",
			a = 1,
		})
		rockBurst(st, P(st, ep + V(0, 2.2, 0)), { n = 12, seed = 751, speed = 6, up = 5, size = 0.3, life = 1.4 })
	end)
	cut(st, 0.75, hp, 1.8, 710, V(-1, 0.2, 0))
	local rk = clamp((t - 1.9) / 0.3)
	local c = V(1.3, 2.3, 0)
	if rk > 0 and rk < 1 then
		ring(st, c, lerp(3, 0.3, eo(rk)), true, 1.3 * (1 - rk * 0.5), V(1, 0, 0))
		pglow(st, c, 2 * (1 - rk), 0.6)
	end
	crunch(st, 2.2, c, 0.4, 730)
end

-- PUBLIC API --------------------------------------------------------------------------------------------------------

export type Anchors = {
	caster: Vector3, -- sample caster anchor (the move's Start)
	target: Vector3?, -- sample target anchor
	split: number?,
}

local states: { [any]: State } = setmetatable({}, { __mode = "k" }) :: any

function AssassinRune.init()
	loadMeshes()
	solo = nil
	if RunService:IsStudio() then
		local function readSolo()
			local v = ReplicatedStorage:GetAttribute("AssassinFXSolo")
			solo = if type(v) == "string" and v ~= "" then v else nil
		end
		readSolo()
		ReplicatedStorage:GetAttributeChangedSignal("AssassinFXSolo"):Connect(readSolo)
	end
end

function AssassinRune.has(key: string): boolean
	return MOVES[key] ~= nil
end

-- the texture ids (PreloadAsync; the meshes come from loadMeshes at init)
function AssassinRune.assets(): { string }
	local list = {}
	for _, id in R.Tex do
		table.insert(list, img(id))
	end
	return list
end

-- One frame of a clip at sample time `tau`. clip: AssassinFX's clip (its key for the pools); anchors: the move's
-- sample anchors; casterAt / targetAt: their world points (feet); fwd: the world forward at the start.
function AssassinRune.frame(
	clip: any,
	key: string,
	tau: number,
	anchors: Anchors,
	casterAt: Vector3,
	targetAt: Vector3?,
	fwd: Vector3,
	character: Model?,
	folder: Instance,
	low: boolean
)
	local fn = MOVES[key]
	if not fn then
		return
	end
	local st = states[clip]
	local F: Frame = {
		cS = anchors.caster,
		tS = anchors.target,
		sf = V(1, 0, 0),
		sr = V(0, 0, 1),
		split = anchors.split or 3,
		cW = casterAt,
		tW = targetAt,
		f = fwd,
		r = fwd:Cross(UP),
	}
	if not st then
		local f = Instance.new("Folder")
		f.Name = "AssassinRune_" .. key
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
			knives = {},
			nknife = 0,
			glows = {},
			ng = 0,
			fired = {},
			low = low,
			character = character,
			enemies = nil,
		} :: any
		(st :: any).pose0 = poseOf(character)
		states[clip] = st
	end
	st.F = F
	st.t = tau
	st.low = low
	beginFrame(st)
	local ok, err = pcall(fn, st, tau)
	if not ok then
		warn("[AssassinRune] " .. key .. ": " .. tostring(err))
	end
	-- look 2: toon impact volumes on every contact (engine.js toonHits; AssassinFX plays the inverted frames)
	for i, hit in HITS[key] or {} do
		local h, big = hit[1], hit[2] == 1
		once(st, "toon" .. i, h, function()
			local aim = TOON_AT[key] or (anchors.caster + V(6, 0, 0))
			if big then
				toonImpact(st, W(F, V(aim.X, 0.05, aim.Z)), 1.35, 2, nil, 1.0)
			else
				local to = (anchors.caster - aim) * Vector3.new(1, 0, 1)
				to = if to.Magnitude > 1e-3 then to.Unit else V(-1, 0, 0)
				local at = V(aim.X, 2.2, aim.Z) + to * 0.5
				toonImpact(st, W(F, at), 0.55, 1, Wd(F, to + V(0, 0.35, 0)), 0.5)
			end
		end)
	end
	endFrame(st)
end

-- the ambush moved the target (Shadow Step): later frames draw at the new target
function AssassinRune.clear(clip: any)
	local st = states[clip]
	if st then
		states[clip] = nil
		st.folder:Destroy()
	end
end

return AssassinRune
