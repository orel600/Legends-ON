--!nocheck
-- Storm: the effects of the Warrior "Stormforged" kit. Move sheets: work/warrior/move_sheets.md.
-- The one idea: the storm is the hammer and the warrior is the anvil. Every blow drives cyan lightning out of the
-- dark blade into the ground, and the ground answers with a rune (the forge's mark); the Skyfall closes the circle:
-- the sky itself answers with a sword of light.
-- The battleground recipe (modern-look.md 9) in cyan: NEUTRAL painted sprites (the `storm` ramp, grey heat -> white)
-- coloured by each emitter's Color over life (born ice-white, crackling cyan, dying dark forged steel), a dark steel
-- twin behind every bright stroke (the edge that reads on any floor), Brightness 6-12 on cores and 3-5 on bodies,
-- one-shot bursts that grow from 0 in 2-3 frames, flat things lying flat, contact flashes of 2-4 frames, never a
-- full-screen white. Solids (the crescent sheet, the field blades, the sword of light, chips, shards) are the
-- Blender meshes in MeshDataStorm (blender-3d-modeler).
--
-- Every function is closed-form in time from its own start (Fx.run) and cleans up after itself.

local Fx = require(script.Parent.Fx)
local Sprites = require(script.Parent.Sprites)
local Mesh = require(script.Parent.Mesh)

local Storm = {}
local E = "storm"
local run, seq, cseq = Fx.run, Fx.seq, Fx.cseq
local outExpo, outCubic = Fx.outExpo, Fx.outCubic
local rng = Random.new()
local v = Vector3.new
local TAU = math.pi * 2
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local function nr(a, b)
	return NumberRange.new(a, b or a)
end

-- ------------------------------------------------------------------ colour over life (the meaning)
Storm.ICE = rgb(235, 250, 255) -- the instant of discharge (tiny cores only)
Storm.CYAN = rgb(80, 205, 255) -- the live storm
Storm.BLUE = rgb(150, 225, 255) -- charge released, cooling
Storm.STEEL = rgb(20, 26, 34) -- what the storm leaves; the twin behind every bright stroke
-- a stroke: born ice-white, crackles cyan, cools blue, dies dark steel
local ARC = cseq({
	{ 0, rgb(170, 236, 255) },
	{ 0.08, rgb(90, 210, 255) },
	{ 0.32, rgb(40, 170, 245) },
	{ 0.62, rgb(40, 120, 180) },
	{ 0.84, rgb(22, 40, 58) },
	{ 1, rgb(14, 18, 24) },
})
-- crackle: stays hot (it is the live charge)
local LIVE = cseq({ { 0, rgb(160, 232, 255) }, { 0.25, rgb(70, 200, 255) }, { 1, rgb(30, 140, 230) } })
-- a mark on the ground: written cyan, cools to steel
local MARK = cseq({
	{ 0, rgb(120, 220, 255) },
	{ 0.08, rgb(40, 175, 250) },
	{ 0.45, rgb(30, 130, 210) },
	{ 0.8, rgb(26, 56, 80) },
	{ 1, rgb(16, 22, 30) },
})
local WHITE = ColorSequence.new(Storm.ICE)
local INK = ColorSequence.new(rgb(12, 16, 22))
local _CYAN = ColorSequence.new(Storm.CYAN)
Storm.ARC, Storm.LIVE, Storm.MARK, Storm.INK = ARC, LIVE, MARK, INK

-- ------------------------------------------------------------------ sprites
local SPRITES = {
	{ "slash_arcs" },
	{ "trail_a" },
	{ "bolts" },
	{ "bolt_forks" },
	{ "arcs" },
	{ "crackle" },
	{ "strike_sheet" },
	{ "circle_runes" },
	{ "circle_minimal" },
	{ "rune_band" },
	{ "shock_rings" },
	{ "shockwave_sheet" },
	{ "impact_stars" },
	{ "hitspark_sheet" },
	{ "spark_streaks" },
	{ "glints" },
	{ "motes" },
	{ "speed_lines" },
	{ "light_pillar" },
	{ "god_rays" },
	{ "halo" },
	{ "dust_ring", "smoke" },
	{ "dust_burst_sheet", "smoke" },
	{ "ground_cracks", "smoke" },
	{ "crater", "smoke" },
	{ "rubble", "char" },
}
local RANDOM = {
	slash_arcs = true,
	bolts = true,
	bolt_forks = true,
	arcs = true,
	shock_rings = true,
	impact_stars = true,
	spark_streaks = true,
	glints = true,
	motes = true,
	ground_cracks = true,
	rubble = true,
}
local function tex(name: string, ramp: string?)
	return Sprites.get("storm_" .. name, E, ramp)
end

-- ------------------------------------------------------------------ layers (Orel's 7-layer spec)
-- L1 ground sigil + anticipation, L2 body (the clip; no effect), L3 primary blade sweep, L4 runes / accents, L5 impact +
-- shockwave + 3D debris, L6 audio (sfx-designer), L7 dissipation, light, camera, hit-stop. The kit attribute "Layer"
-- ("L3", ...) plays one layer alone (the layer grid); empty plays them all.
local kitFolder = script.Parent
function Storm.on(layer: string): boolean
	local only = kitFolder:GetAttribute("Layer")
	return only == nil or only == "" or only == layer
end
local on = Storm.on

local _ready = false
Storm.off = {} -- per mesh: its bbox centre (the MeshPart pivot) from the Blender origin, studs
function Storm.prepare()
	local t0 = os.clock()
	-- the meshes first (a cast may need them at once), then the sprites
	local md = script.Parent:FindFirstChild("MeshDataStorm")
	if md then
		local data = require(md)
		for name, m in data do
			if m.o then
				Storm.off[name] = Vector3.new(m.o[1], m.o[2], m.o[3]) / 1000
			end
		end
		Mesh.add(data)
		Storm.bakeMeshes()
	end
	local have = {}
	for _, s in SPRITES do
		if Sprites.has("storm_" .. s[1]) then
			table.insert(have, { "storm_" .. s[1], s[2] })
		end
	end
	Sprites.prepare(E, have)
	print(string.format("[Storm] ready in %.1f s", os.clock() - t0))
	_ready = true
end

-- ------------------------------------------------------------------ emitters
local function emitter(parent: Instance, spec)
	local e = Instance.new("ParticleEmitter")
	local content, grid = tex(spec.sprite, spec.ramp)
	e.TextureContent = content
	e.FlipbookLayout = Sprites.layout(grid)
	if grid > 1 then
		e.FlipbookMode = if spec.random or (RANDOM[spec.sprite] and spec.random ~= false)
			then Enum.ParticleFlipbookMode.Random
			else Enum.ParticleFlipbookMode.OneShot
	end
	e.Rate = spec.rate or 0
	e.Lifetime = spec.lifetime or nr(0.5, 0.8)
	e.Size = spec.size or seq({ { 0, 1 }, { 1, 1 } })
	e.Transparency = spec.transparency or seq({ { 0, 0 }, { 0.75, 0 }, { 1, 1 } })
	e.Color = spec.color or WHITE
	e.Speed = spec.speed or nr(0)
	e.SpreadAngle = spec.spread or Vector2.zero
	e.Rotation = spec.rotation or nr(0, 360)
	e.RotSpeed = spec.rotSpeed or nr(-30, 30)
	e.Drag = spec.drag or 0
	e.Acceleration = spec.accel or Vector3.zero
	e.LightEmission = spec.emit or 0
	e.Brightness = spec.bright or 1
	e.LightInfluence = 0
	e.ZOffset = spec.z or 0
	e.Orientation = spec.orient or Enum.ParticleOrientation.FacingCamera
	e.EmissionDirection = spec.dir or Enum.NormalId.Top
	if spec.squash then
		e.Squash = spec.squash
	end
	if spec.shape then
		e.Shape = spec.shape
		e.ShapeStyle = spec.shapeStyle or Enum.ParticleEmitterShapeStyle.Volume
		e.ShapeInOut = spec.inOut or Enum.ParticleEmitterShapeInOut.Outward
	end
	if spec.locked then
		e.LockedToPart = true
	end
	e.Parent = parent
	return e
end
Storm.emitter = emitter

local function holder(cf: CFrame, life: number?, size: Vector3?)
	local p = Fx.anchor(cf, "Storm")
	if size then
		p.Size = size
	end
	local a = Instance.new("Attachment")
	a.Parent = p
	if life then
		task.delay(life, function()
			p:Destroy()
		end)
	end
	return p, a
end
Storm.holder = holder

local function puff(cf: CFrame, n: number, spec, life: number?)
	local p, a = holder(cf, life or 4, spec.box)
	local e = emitter(if spec.box then p else a, spec)
	e:Emit(n)
	return e
end
Storm.puff = puff

local function snapSize(big: number, snap: number?, from: number?)
	snap = snap or 0.15
	return seq({ { 0, (from or 0) }, { snap, big * 0.88 }, { 1, big } })
end
Storm.snapSize = snapSize

-- a flat holder on the ground (VelocityPerpendicular particles then lie on the floor)
local function flat(pos: Vector3, n: number, spec, life: number?)
	spec.orient = Enum.ParticleOrientation.VelocityPerpendicular
	spec.speed = spec.speed or nr(0.01)
	return puff(CFrame.new(pos), n, spec, life)
end

-- ------------------------------------------------------------------ light: small cool pools
function Storm.light(pos: Vector3, o)
	if not on((o and o.layer) or "L7") then
		return nil
	end
	o = o or {}
	local rise, hold, fall, peak = o.rise or 0.02, o.hold or 0.04, o.fall or 0.4, o.peak or 2.5
	local p = holder(CFrame.new(pos), rise + hold + fall + 0.1)
	local l = Instance.new("PointLight")
	l.Color = o.color or rgb(120, 215, 255)
	l.Range = o.range or 12
	l.Brightness = 0
	l.Shadows = false
	l.Parent = p
	run(rise + hold + fall, function(a)
		local k = if a < rise then a / rise elseif a < rise + hold then 1 else 1 - outCubic((a - rise - hold) / fall)
		l.Brightness = peak * k * (0.8 + 0.2 * math.noise(a * 14, 3.1)) -- lightning flickers
	end)
	return l
end

-- ------------------------------------------------------------------ a thin lightning streak (three beams)
-- the dark steel twin (wide, faint), the cyan body, the ice-white hairline core; the head draws out in 2-3 frames, the
-- tail chases it, a needle taper at both ends (transparency). o.width (studs), o.life, o.bright.
function Storm.streak(p0: Vector3, p1: Vector3, o)
	if not on((o and o.layer) or "L3") then
		return nil
	end
	o = o or {}
	local W = o.width or 0.3
	local life = o.life or 0.18
	local draw = math.min(0.05, life * 0.3)
	local base = holder(CFrame.new(p0), life + 0.1)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = base, base
	a.WorldPosition, b.WorldPosition = p0, p1
	local content = tex("trail_a")
	local layers = {}
	for _, s in
		{
			{ w = 2.2, bright = 1, emit = 0, color = o.edge or rgb(14, 20, 28), z = -0.1, k = 0.55, texd = true },
			{
				w = 1.0,
				bright = (o.bright or 3) * 0.6,
				emit = 0.6,
				color = o.color or Storm.CYAN,
				z = 0,
				k = 1,
				texd = true,
			},
			{ w = 0.22, bright = (o.bright or 3), emit = 1, color = o.core or Storm.ICE, z = 0.3, k = 1, texd = false },
		}
	do
		local bm = Instance.new("Beam")
		bm.Attachment0, bm.Attachment1 = a, b
		if s.texd then
			bm.TextureContent = content
		end
		bm.TextureMode = Enum.TextureMode.Stretch
		bm.LightEmission, bm.LightInfluence, bm.Brightness = s.emit, 0, s.bright
		bm.Color = ColorSequence.new(s.color)
		bm.FaceCamera = true
		bm.ZOffset = s.z
		bm.Width0, bm.Width1 = W * s.w, W * s.w * 0.35
		bm.Segments = 10
		bm.Parent = base
		table.insert(layers, { bm, s.k })
	end
	run(life, function(age)
		local head = outExpo(age / draw) * 1.1
		local tail = math.clamp((age - draw * 0.5) / (life - draw * 0.5), 0, 1) ^ 2 * 1.1 - 0.1
		local pts = {}
		for j = 0, 8 do
			local u = j / 8
			local win = math.clamp((u - tail) / 0.15, 0, 1) * (1 - math.clamp((u - (head - 0.15)) / 0.15, 0, 1))
			pts[j + 1] = { u, win * math.sin(math.pi * math.clamp(u, 0.02, 0.98)) ^ 0.5 }
		end
		for _, L in layers do
			local kps = {}
			for _, q in pts do
				table.insert(kps, NumberSequenceKeypoint.new(q[1], 1 - math.clamp(q[2] * L[2], 0, 1)))
			end
			L[1].Transparency = NumberSequence.new(kps)
		end
	end)
end

-- ------------------------------------------------------------------ L2/L3 support: lightning on the blade
-- crackling cyan forks running along the blade (pick 3A): forks re-rolled on twos (lifetimes 2-4 frames), a few
-- sparks shed off the edge. Returns a handle: h:set(k) (0..1 intensity), h:stop().
function Storm.crackle(blade: BasePart, o)
	if not on("L4") then
		return { set = function() end, stop = function() end }
	end
	o = o or {}
	local box = blade.Size
	local p = Instance.new("Part")
	p.Name = "StormCrackle"
	p.Transparency, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.Anchored = 1, false, false, false, true, true
	p.Size = v(box.X * 0.55, box.Y * 0.92, box.Z + 0.1)
	p.CFrame = blade.CFrame
	p.Parent = Fx.folder()
	local forks = emitter(p, {
		sprite = "bolt_forks",
		shape = Enum.ParticleEmitterShape.Box,
		lifetime = nr(0.05, 0.09),
		size = seq({ { 0, 0.9 }, { 1, 1.3 } }),
		color = LIVE,
		emit = 1,
		bright = 2.7,
		locked = true,
		rotation = nr(0, 360),
		rotSpeed = nr(0),
		transparency = seq({ { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } }),
	})
	local arcs = emitter(p, {
		sprite = "arcs",
		shape = Enum.ParticleEmitterShape.Box,
		lifetime = nr(0.06, 0.1),
		size = seq({ { 0, 1.4 }, { 1, 1.8 } }),
		color = LIVE,
		emit = 1,
		bright = 1.8,
		locked = true,
		rotSpeed = nr(0),
	})
	local sparks = emitter(p, {
		sprite = "spark_streaks",
		shape = Enum.ParticleEmitterShape.Box,
		speed = nr(6, 14),
		drag = 4,
		spread = Vector2.new(180, 180),
		lifetime = nr(0.12, 0.22),
		orient = Enum.ParticleOrientation.VelocityParallel,
		size = seq({ { 0, 0.45 }, { 1, 0.1 } }),
		color = ARC,
		emit = 1,
		bright = 2.7,
		rotation = nr(0),
		rotSpeed = nr(0),
	})
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Shadows, glow.Brightness = rgb(110, 210, 255), 7, false, 0
	glow.Parent = p
	local k = o.k or 1
	local alive = true
	run(o.life or 60, function(t)
		if not alive or blade.Parent == nil then
			return true
		end
		p.CFrame = blade.CFrame
		local flick = (0.7 + 0.3 * math.noise(t * 17, 0.3)) * (if on("L4") then 1 else 0)
		forks.Rate = 46 * k * flick
		arcs.Rate = 14 * k * (if on("L4") then 1 else 0)
		sparks.Rate = 22 * k * flick
		glow.Brightness = 1.4 * k * flick
	end, function()
		forks.Rate, arcs.Rate, sparks.Rate = 0, 0, 0
	end)
	local h = {}
	function h:set(x: number)
		k = x
	end
	function h:stop()
		alive = false
		forks.Rate, arcs.Rate, sparks.Rate, glow.Brightness = 0, 0, 0, 0
		task.delay(0.4, function()
			p:Destroy()
		end)
	end
	return h
end

-- L1 anticipation: forks pulled in from a sphere into a point (the blade tip) over `dur`, the last ones fastest
function Storm.gather(follow: () -> CFrame, dur: number, r: number?, k: number?)
	if not on("L1") then
		return nil
	end
	r = r or 7
	k = k or 1
	local p = holder(follow(), dur + 0.5, v(r, r, r))
	local forks = emitter(p, {
		sprite = "bolt_forks",
		shape = Enum.ParticleEmitterShape.Sphere,
		inOut = Enum.ParticleEmitterShapeInOut.Inward,
		shapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		speed = nr(26, 40),
		lifetime = nr(0.12, 0.18),
		orient = Enum.ParticleOrientation.VelocityParallel,
		size = seq({ { 0, 1.3 }, { 1, 0.4 } }),
		color = LIVE,
		emit = 1,
		bright = 2.2,
		rotation = nr(0),
		rotSpeed = nr(0),
	})
	local motes = emitter(p, {
		sprite = "motes",
		shape = Enum.ParticleEmitterShape.Sphere,
		inOut = Enum.ParticleEmitterShapeInOut.Inward,
		speed = nr(10, 18),
		lifetime = nr(0.25, 0.35),
		size = seq({ { 0, 0.45 }, { 1, 0.12 } }),
		color = LIVE,
		emit = 1,
		bright = 2.7,
	})
	run(dur, function(a)
		p.CFrame = follow()
		local x = math.clamp(a / dur, 0, 1)
		forks.Rate = (40 + 120 * x * x) * k
		motes.Rate = (20 + 50 * x) * k
	end, function()
		forks.Rate, motes.Rate = 0, 0
	end)
end

-- ------------------------------------------------------------------ L3 the primary blade sweep (thin crescent)
-- the Blender crescent sheet drawn head-first along the swing, the tail chasing it, cooling cyan -> steel; a painted
-- slash stroke over it born white; its dark steel twin a little bigger behind. cf: the swing plane (the crescent's
-- normal along cf.UpVector, its middle along cf.LookVector), radius in studs, o.dir = +1 / -1 (sweep direction).
local CRESCENT_STAGES = 14
function Storm.bakeMeshes()
	if not Mesh.ok() then
		return
	end
	-- the crescent: per vertex A = 0 at the needle head .. 1 at the tail, B = 0 inner .. 1 outer (leading) edge.
	-- stage x: the head draws in over x 0..0.35, the tail dissolves from the back over x 0.45..1
	Mesh.bake("storm_crescent", "crescent", CRESCENT_STAGES, function(m)
		m:color(function(_, A, B)
			-- the leading edge is ice-white, the body cyan, the inner edge deep blue
			local c = rgb(40, 120, 190):Lerp(rgb(90, 210, 255), math.clamp(B * 1.4, 0, 1))
			return c:Lerp(rgb(150, 230, 255), math.clamp((B - 0.75) * 4, 0, 1) * (1 - A * 0.5))
		end)
	end, function(m, x)
		local head = math.clamp(x / 0.35, 0, 1) -- how far along the head has drawn (from the tail end A=1 toward A=0)
		local tail = math.clamp((x - 0.45) / 0.55, 0, 1)
		m:alpha(function(_, A, B)
			local drawn = math.clamp(((1 - A) - (1 - head)) * 6 + 1, 0, 1) -- revealed from A=1 (start of swing) to A=0
			local gone = math.clamp((A - (1 - tail)) * 5, 0, 1) -- tail end eaten first
			local edge = 0.35 + 0.65 * B -- the inner edge stays see-through
			return drawn * (1 - gone) * edge
		end)
	end, { material = Enum.Material.Neon })
	for _, name in { "fieldblade", "lightsword" } do
		Mesh.template(name, nil, "storm_" .. name)
	end
	for i = 1, 8 do
		Mesh.template("chip" .. i, nil, "storm_chip" .. i)
	end
	for i = 1, 6 do
		Mesh.template("shard" .. i, nil, "storm_shard" .. i)
	end
end

function Storm.crescent(cf: CFrame, radius: number, o)
	if not on("L3") then
		return nil
	end
	o = o or {}
	local life = o.life or 0.26
	local dir = o.dir or 1
	-- the mesh sheet (L3, Blender): its native radius is 1 stud
	local flip = Mesh.flip("storm_crescent")
	if flip then
		local pl = flip:spawn()
		pl:color(Color3.new(1, 1, 1))
		local turn = (o.spin or 70) * dir
		run(life, function(t)
			local x = t / life
			local k = outExpo(x * 2.5)
			local base = cf * CFrame.Angles(0, -math.pi / 2 + math.rad(turn * (k - 0.5)), 0)
			if dir < 0 then
				base = base * CFrame.Angles(math.pi, 0, 0)
			end -- mirrored about its middle: sweeps the other way
			local sc = radius * (0.92 + 0.12 * k)
			pl:frame(x, base * CFrame.new((Storm.off.crescent or Vector3.zero) * sc), sc, 1)
		end, function()
			pl:free()
		end)
	end
	-- the painted stroke over it, facing the camera and turned to the swing's roll (born white), and its dark steel
	-- twin a little bigger behind it (the ink edge)
	local _, a = holder(cf, life + 0.3)
	local roll = o.roll or 0
	local base =
		{ sprite = "slash_arcs", lifetime = nr(life * 0.9), rotSpeed = nr(dir * 220), rotation = nr(roll - 20 * dir) }
	local twin = table.clone(base)
	twin.size = snapSize(radius * 1.7, 0.12)
	twin.color = INK
	twin.transparency = seq({ { 0, 0.15 }, { 0.6, 0.3 }, { 1, 1 } })
	twin.z = -0.3
	emitter(a, twin):Emit(1)
	local hot = table.clone(base)
	hot.size = snapSize(radius * 1.55, 0.12)
	hot.color = ARC
	hot.emit, hot.bright = 0.6, o.bright or 2.5
	hot.transparency = seq({ { 0, 0 }, { 0.65, 0.05 }, { 1, 1 } })
	emitter(a, hot):Emit(1)
	-- a few forks peeling off the leading edge
	puff(cf * CFrame.new(0, 0, -radius * 0.9), o.forks or 4, {
		sprite = "bolt_forks",
		speed = nr(8, 18),
		spread = Vector2.new(60, 60),
		lifetime = nr(0.06, 0.12),
		size = seq({ { 0, 1.1 }, { 1, 1.6 } }),
		color = LIVE,
		emit = 1,
		bright = 2.7,
		rotSpeed = nr(0),
	}, 0.6)
end

-- ------------------------------------------------------------------ L4 runes: the forge's mark on the ground
-- a rune ring that writes itself (snaps in turning a little, overshoots, settles), glows from its lines only and cools
-- to steel. o.big: the reference's huge sigil (rings + heptagram + rune band) with an outer dial; else the small dial.
function Storm.rune(pos: Vector3, r: number, o)
	if not on((o and o.layer) or "L4") then
		return nil
	end
	o = o or {}
	local life = o.life or (if o.big then 1.6 else 0.75)
	local sprite = if o.big then "circle_runes" else "circle_minimal"
	local at = pos + v(0, 0.06, 0)
	flat(at, 1, {
		sprite = sprite,
		lifetime = nr(life),
		size = seq({ { 0, r * 2 * 0.7 }, { 0.06, r * 2 * 1.04 }, { 0.14, r * 2 }, { 1, r * 2 * 1.02 } }),
		color = MARK,
		emit = 0.8,
		bright = o.bright or 2.2,
		rotation = nr(-30, -30),
		rotSpeed = nr(o.spin or 40),
		transparency = seq({ { 0, 0.5 }, { 0.05, 0 }, { 0.55, 0.15 }, { 1, 1 } }),
	}, life + 0.5)
	if o.big then
		-- the outer dial turning the other way, wider, written a beat later
		task.delay(0.05, function()
			flat(at + v(0, 0.02, 0), 1, {
				sprite = "circle_minimal",
				lifetime = nr(life * 0.9),
				size = seq({ { 0, r * 2.6 * 0.8 }, { 0.08, r * 2.6 }, { 1, r * 2.66 } }),
				color = MARK,
				emit = 0.8,
				bright = 1.4,
				rotation = nr(10),
				rotSpeed = nr(-(o.spin or 40) * 0.6),
				transparency = seq({ { 0, 0.6 }, { 0.06, 0.1 }, { 0.5, 0.25 }, { 1, 1 } }),
			}, life + 0.5)
		end)
		-- ground crackle under it: lightning written into the stone
		flat(at - v(0, 0.02, 0), 1, {
			sprite = "crackle",
			lifetime = nr(life * 0.7),
			size = snapSize(r * 2.4, 0.1),
			color = MARK,
			emit = 1,
			bright = 1.8,
			rotSpeed = nr(0),
			transparency = seq({ { 0, 0 }, { 0.4, 0.2 }, { 1, 1 } }),
		}, life)
	end
	Storm.light(
		pos + v(0, 1.2, 0),
		{ peak = if o.big then 3 else 1.4, range = r * 2.2, hold = 0.06, fall = life * 0.6 }
	)
end

-- ------------------------------------------------------------------ L5 impact: the thin ray star, rings, sparks
-- the contact: a pale core star for 2-4 frames (never a screen flash), a thin ray star (uneven spikes), 2 thin broken
-- shock rings at uneven times, spark streaks along their velocity, a few forks. o.big: the finisher / ability size.
function Storm.impact(pos: Vector3, r: number, o)
	if not on("L5") then
		return nil
	end
	o = o or {}
	local big = o.big
	puff(CFrame.new(pos), 1, {
		sprite = "hitspark_sheet",
		random = false,
		lifetime = nr(if big then 0.07 else 0.05),
		size = snapSize(r * 1.3, 0.3),
		color = WHITE,
		emit = 1,
		bright = if big then 4 else 3.1,
		z = 3,
	}, 1)
	puff(CFrame.new(pos), if big then 2 else 1, {
		sprite = "impact_stars",
		lifetime = nr(0.05, if big then 0.1 else 0.07),
		size = snapSize(r * 2.2, 0.2),
		color = ARC,
		emit = 1,
		bright = if big then 4 else 2.7,
		z = 3,
		rotation = nr(-10, 10),
	}, 1)
	-- the ray star: thin needles thrown out, uneven lengths, each with its dark twin (Storm.streak)
	local n = if big then 12 else 7
	for i = 1, n do
		local yaw = rng:NextNumber(0, TAU)
		local pitch = (i / n) * TAU + rng:NextNumber(-0.25, 0.25)
		local dirv = (CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)).LookVector
		local len = r * rng:NextNumber(1.1, if big then 3.4 else 2.1)
		Storm.streak(pos, pos + dirv * len, {
			layer = "L5",
			width = if big then 0.16 else 0.09,
			color = Storm.BLUE,
			life = if big then 0.22 else 0.14,
			bright = if big then 4 else 3.1,
		})
	end
	-- spark streaks along their velocity, falling
	puff(CFrame.new(pos), if big then 34 else 12, {
		sprite = "spark_streaks",
		speed = nr(30, if big then 90 else 55),
		drag = 4,
		spread = Vector2.new(80, 80),
		accel = v(0, -50, 0),
		lifetime = nr(0.18, 0.4),
		orient = Enum.ParticleOrientation.VelocityParallel,
		size = seq({ { 0, 1.2 }, { 1, 0.3 } }),
		color = ARC,
		emit = 1,
		bright = 3.1,
		rotation = nr(0),
		rotSpeed = nr(0),
	}, 1.2)
	puff(CFrame.new(pos), if big then 6 else 3, {
		sprite = "bolt_forks",
		speed = nr(10, 30),
		spread = Vector2.new(180, 180),
		lifetime = nr(0.06, 0.1),
		size = seq({ { 0, r * 0.7 }, { 1, r * 0.9 } }),
		color = LIVE,
		emit = 1,
		bright = 3.1,
		rotSpeed = nr(0),
	}, 0.5)
	-- two thin broken shock rings, standing to face the hit, at uneven times
	local faceCam = workspace.CurrentCamera
	local function ring(delay: number, size: number)
		task.delay(delay, function()
			local cf = if faceCam
				then CFrame.lookAt(pos, faceCam.CFrame.Position) * CFrame.Angles(math.pi / 2, 0, 0)
				else CFrame.new(pos)
			puff(cf, 1, {
				sprite = "shock_rings",
				speed = nr(0.01),
				orient = Enum.ParticleOrientation.VelocityPerpendicular,
				lifetime = nr(0.16),
				size = snapSize(size, 0.25, size * 0.3),
				color = ARC,
				emit = 1,
				bright = 2.7,
				rotSpeed = nr(0),
				transparency = seq({ { 0, 0 }, { 0.5, 0.2 }, { 1, 1 } }),
			}, 0.6)
		end)
	end
	ring(0, r * (if big then 2.6 else 1.6))
	ring(if big then 0.07 else 0.05, r * (if big then 3.4 else 2.2))
	Storm.light(pos, {
		peak = if big then 5 else 3,
		range = r * (if big then 6 else 4),
		hold = 0.04,
		fall = if big then 0.5 else 0.3,
	})
end

-- the ground answers: a flat shockwave, cracks that glow cyan and cool dark, dust kicked out low
function Storm.ground(pos: Vector3, r: number, o)
	if not on("L5") then
		return nil
	end
	o = o or {}
	local at = pos + v(0, 0.08, 0)
	flat(at + v(0, 0.12, 0), 1, {
		sprite = "shockwave_sheet",
		lifetime = nr(0.42),
		size = snapSize(r * 5, 0.3, r * 0.8),
		color = ARC,
		emit = 0.6,
		bright = 1.4,
		rotSpeed = nr(0),
		transparency = seq({ { 0, 0.05 }, { 0.5, 0.3 }, { 1, 1 } }),
	}, 1)
	flat(at, 1, {
		sprite = "ground_cracks",
		ramp = "smoke",
		lifetime = nr(o.life or 2.4),
		size = snapSize(r * 2.6, 0.04),
		color = cseq({
			{ 0, rgb(170, 235, 255) },
			{ 0.06, rgb(60, 180, 240) },
			{ 0.3, rgb(24, 60, 90) },
			{ 0.6, rgb(14, 18, 24) },
			{ 1, rgb(10, 12, 14) },
		}),
		bright = 1.4,
		transparency = seq({ { 0, 0 }, { 0.85, 0.15 }, { 1, 1 } }),
		rotSpeed = nr(0),
	}, (o.life or 2.4) + 0.5)
	flat(at - v(0, 0.03, 0), 1, {
		sprite = "crater",
		ramp = "smoke",
		lifetime = nr(o.life or 2.4),
		size = snapSize(r * 1.6, 0.04),
		color = INK,
		transparency = seq({ { 0, 0.2 }, { 0.85, 0.3 }, { 1, 1 } }),
		rotSpeed = nr(0),
	}, (o.life or 2.4) + 0.5)
	-- a little dust kicked out LOW along the floor (never a smoke column)
	puff(CFrame.new(pos + v(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2), math.ceil((o.dust or 6) * 0.5), {
		sprite = "dust_burst_sheet",
		ramp = "smoke",
		speed = nr(8, 16),
		drag = 4,
		spread = Vector2.new(10, 180),
		accel = v(0, -4, 0),
		lifetime = nr(0.4, 0.6),
		size = seq({ { 0, r * 0.3 }, { 1, r * 0.8 } }),
		color = cseq({ { 0, rgb(70, 80, 92) }, { 1, rgb(30, 34, 40) } }),
		transparency = seq({ { 0, 0.6 }, { 0.2, 0.55 }, { 1, 1 } }),
		z = -1,
	}, 1.2)
end

-- ------------------------------------------------------------------ L5 3D debris: stone / steel chips
-- the Blender chips thrown up and out in closed-form arcs, tumbling, landing, lying a moment, sinking away
function Storm.chips(pos: Vector3, n: number, power: number, forward: Vector3?)
	if not on("L5") then
		return nil
	end
	for i = 1, n do
		local tpl = Mesh.template("chip" .. (((i - 1) % 8) + 1), nil, "storm_chip" .. (((i - 1) % 8) + 1))
		local part
		if tpl then
			part = tpl:Clone()
			part.Material = Enum.Material.Slate
			part.Color = if rng:NextNumber() < 0.35 then rgb(52, 60, 72) else rgb(34, 38, 44)
		else
			part = Instance.new("Part")
			part.Size = v(0.3, 0.2, 0.25)
			part.Color = rgb(34, 38, 44)
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		end
		local s = rng:NextNumber(1.6, 3.2) * (0.7 + power * 0.3)
		part.Size = part.Size * s
		part.Parent = Fx.folder()
		local ang = rng:NextNumber(0, TAU)
		local out = v(math.cos(ang), 0, math.sin(ang))
		if forward then
			out = (out + forward * 0.8).Unit
		end
		local vel = out * rng:NextNumber(10, 22) * power + v(0, rng:NextNumber(18, 32) * power, 0)
		local spin = v(rng:NextNumber(-14, 14), rng:NextNumber(-14, 14), rng:NextNumber(-14, 14))
		local g = 90
		local land = (vel.Y + math.sqrt(vel.Y * vel.Y + 2 * g * 0.4)) / g
		local p0 = pos + v(0, 0.4, 0)
		local rest = nil
		run(land + 1.4, function(t)
			if t < land then
				local p = p0 + vel * t + v(0, -0.5 * g * t * t, 0)
				part.CFrame = CFrame.new(p) * CFrame.fromEulerAnglesXYZ(spin.X * t, spin.Y * t, spin.Z * t)
			else
				if rest == nil then
					rest = part.CFrame
				end
				local k = math.clamp((t - land - 0.6) / 0.8, 0, 1)
				part.CFrame = rest - v(0, k * part.Size.Y, 0)
			end
		end, function()
			part:Destroy()
		end)
	end
end

-- ------------------------------------------------------------------ the blade field (Whirlwind, pick 6A)
-- standing swords of light (Blender) erupt from the ground in a band round `centre` between radii r0..r1, staggered
-- over `spread` seconds; each snaps up with an overshoot, a glint at its star guard; at `launch` (seconds from now)
-- every blade shoots up as a streak and is gone.
function Storm.field(
	centre: Vector3,
	r0: number,
	r1: number,
	n: number,
	spread: number,
	launch: number,
	height: number?
)
	if not on("L3") then
		return nil
	end
	height = height or 4.2
	local tpl = Mesh.template("fieldblade", nil, "storm_fieldblade")
	for i = 1, n do
		local delay = (i / n) * spread * rng:NextNumber(0.8, 1.1)
		local ang = rng:NextNumber(0, TAU)
		local rr = rng:NextNumber(r0, r1)
		local at = centre + v(math.cos(ang) * rr, 0, math.sin(ang) * rr)
		local h = height * rng:NextNumber(0.75, 1.15)
		local lean = CFrame.Angles(rng:NextNumber(-0.12, 0.12), rng:NextNumber(0, TAU), rng:NextNumber(-0.12, 0.12))
		task.delay(delay, function()
			local part
			if tpl then
				part = tpl:Clone()
				part.Material = Enum.Material.Neon
				part.Color = rgb(20, 135, 225)
				part.Transparency = 0.2
			else
				part = Instance.new("Part")
				part.Material = Enum.Material.Neon
				part.Color = rgb(120, 220, 255)
				part.Size = v(0.08, 1, 0.04)
				part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
			end
			local rest = part.Size
			part.Parent = Fx.folder()
			-- the glint and the little fork burst where it breaks the ground
			puff(CFrame.new(at + v(0, 0.3, 0)), 1, {
				sprite = "glints",
				lifetime = nr(0.1),
				size = snapSize(0.8, 0.2),
				color = LIVE,
				emit = 1,
				bright = 1.8,
				z = 2,
			}, 0.5)
			puff(CFrame.new(at + v(0, 0.2, 0)), 2, {
				sprite = "bolt_forks",
				speed = nr(4, 10),
				spread = Vector2.new(70, 70),
				lifetime = nr(0.06, 0.1),
				size = seq({ { 0, 1 }, { 1, 1.4 } }),
				color = LIVE,
				emit = 1,
				bright = 2.7,
				rotSpeed = nr(0),
			}, 0.4)
			local born = os.clock()
			local up = launch - delay
			run(up + 0.5, function(t)
				if t < up then
					local k = math.min(1, outExpo(t / 0.08) * (1 + 0.12 * math.sin(math.min(t / 0.22, 1) * math.pi)))
					part.Size = rest * v(1, 1, 1) * h * math.max(k, 0.02)
					part.CFrame = CFrame.new(at) * lean * CFrame.new(0, part.Size.Y * 0.5 - h * 0.12, 0)
					part.Transparency = 0.2 + 0.15 * math.noise(t * 9, i)
				else
					-- launch: up as a streak, stretched, cooling and thinning
					local x = (t - up) / 0.5
					local lift = 60 * x * x + 12 * x
					part.Size = rest * h * v(1 - 0.6 * x, 1 + 2.2 * x, 1 - 0.6 * x)
					part.CFrame = CFrame.new(at + v(0, lift, 0)) * lean * CFrame.new(0, part.Size.Y * 0.5, 0)
					part.Transparency = 0.2 + 0.8 * x
					part.Color = rgb(20, 135, 225):Lerp(rgb(30, 70, 110), x)
				end
			end, function()
				part:Destroy()
			end)
			local _ = born
		end)
	end
end

-- ------------------------------------------------------------------ standing rings (Battle Cry)
-- thin rings of light lying level round the hero, rising and widening (VelocityPerpendicular with velocity up)
function Storm.risingRings(pos: Vector3, r: number, count: number)
	if not on("L5") then
		return nil
	end
	for i = 1, count do
		task.delay((i - 1) * 0.09, function()
			puff(CFrame.new(pos + v(0, 0.3, 0)), 1, {
				sprite = "halo",
				speed = nr(9 + i * 2),
				drag = 3,
				lifetime = nr(0.5),
				orient = Enum.ParticleOrientation.VelocityPerpendicular,
				size = seq({ { 0, r * 1.2 }, { 1, r * (2.2 + i * 0.5) } }),
				color = ARC,
				emit = 1,
				bright = 2.2,
				rotSpeed = nr(0),
				transparency = seq({ { 0, 0.1 }, { 0.6, 0.35 }, { 1, 1 } }),
			}, 1)
		end)
	end
end

-- forks crawling up a body (the roar charging the armour): along a column from the feet to the head
function Storm.bodyForks(root: BasePart, dur: number, h: number)
	if not on("L1") then
		return nil
	end
	local p = Instance.new("Part")
	p.Transparency, p.CanCollide, p.CanQuery, p.CanTouch, p.Anchored = 1, false, false, false, true
	p.Size = v(2.4, h, 1.6)
	p.CFrame = root.CFrame
	p.Parent = Fx.folder()
	local e = emitter(p, {
		sprite = "bolt_forks",
		shape = Enum.ParticleEmitterShape.Box,
		speed = nr(4, 8),
		lifetime = nr(0.06, 0.1),
		size = seq({ { 0, 1 }, { 1, 1.5 } }),
		color = LIVE,
		emit = 1,
		bright = 2.7,
		rotSpeed = nr(0),
	})
	run(dur, function(t)
		p.CFrame = root.CFrame
		e.Rate = 70 * (1 - t / dur)
	end, function()
		e.Rate = 0
		task.delay(0.3, function()
			p:Destroy()
		end)
	end)
end

-- ------------------------------------------------------------------ the sky-fall (Skyfall, pick 6A)
-- a thin cue pillar of light on the target
function Storm.pillar(pos: Vector3, h: number, life: number)
	if not on("L1") then
		return nil
	end
	local p0 = holder(CFrame.new(pos), life + 0.2)
	local a0 = Instance.new("Attachment")
	a0.Parent = p0
	local a1 = Instance.new("Attachment")
	a1.Position = v(0, h, 0)
	a1.Parent = p0
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	local content = tex("light_pillar")
	b.TextureContent = content
	b.TextureMode = Enum.TextureMode.Stretch
	b.Segments = 12
	b.FaceCamera = true
	b.LightEmission, b.LightInfluence, b.Brightness = 1, 0, 4
	b.Color = ColorSequence.new(rgb(140, 225, 255))
	b.Parent = p0
	run(life, function(t)
		local x = t / life
		local w = 0.55 * (if x < 0.1 then outExpo(x / 0.1) else 1 - 0.7 * x)
		b.Width0, b.Width1 = w, w * 0.6
		b.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2 + 0.8 * x * x),
			NumberSequenceKeypoint.new(0.8, 0.5 + 0.5 * x),
			NumberSequenceKeypoint.new(1, 1),
		})
	end)
end

-- the world dims (this client): the dark beat before the biggest hit; eased back slowly after `life`
function Storm.dim(inTime: number, life: number, outTime: number?)
	if not on("L7") then
		return nil
	end
	local Lighting = game:GetService("Lighting")
	local cc = Lighting:FindFirstChild("StormDim") or Instance.new("ColorCorrectionEffect")
	cc.Name = "StormDim"
	cc.Parent = Lighting
	cc.Enabled = true
	local function set(k)
		cc.Brightness, cc.Contrast, cc.Saturation = -0.22 * k, 0.25 * k, -0.2 * k
		cc.TintColor = Color3.new(1, 1, 1):Lerp(rgb(190, 214, 235), k)
	end
	run(inTime, function(t)
		set(outCubic(t / inTime))
	end)
	task.delay(life, function()
		local o = outTime or 2.4
		run(o, function(t)
			local x = t / o
			set(1 - x * x * (3 - 2 * x))
		end, function()
			cc.Enabled = false
		end)
	end)
end

-- the sky ring tearing open high over the target: a big level ring written in, god rays falling from it
function Storm.skyRing(pos: Vector3, r: number, life: number)
	if not on("L4") then
		return nil
	end
	flat(pos, 1, {
		sprite = "circle_runes",
		lifetime = nr(life),
		size = seq({ { 0, r * 1.2 }, { 0.08, r * 2.1 }, { 1, r * 2.2 } }),
		color = MARK,
		emit = 1,
		bright = 1.8,
		rotSpeed = nr(30),
		transparency = seq({ { 0, 0.6 }, { 0.06, 0.05 }, { 0.7, 0.2 }, { 1, 1 } }),
	}, life + 0.4)
	flat(pos + v(0, 0.3, 0), 1, {
		sprite = "halo",
		lifetime = nr(life),
		size = seq({ { 0, r * 2 }, { 0.1, r * 2.9 }, { 1, r * 3 } }),
		color = ARC,
		emit = 1,
		bright = 2.2,
		rotSpeed = nr(0),
		transparency = seq({ { 0, 0.5 }, { 0.08, 0.1 }, { 1, 1 } }),
	}, life + 0.4)
end

-- the giant sword of light (Blender, the Greatsword's silhouette) falls from `from` to `to` over `dur`, accelerating,
-- streaks shed behind it. Returns the part (gone on landing: Storm.shatter takes over).
function Storm.lightSword(from: Vector3, to: Vector3, dur: number, scale: number)
	if not on("L3") then
		return nil
	end
	local tpl = Mesh.template("lightsword", nil, "storm_lightsword")
	local part
	if tpl then
		part = tpl:Clone()
	else
		part = Instance.new("Part")
		part.Size = v(0.95, 4.56, 0.12)
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	end
	part.Material = Enum.Material.Neon
	part.Color = rgb(30, 150, 235)
	part.Transparency = 0.12
	part.Size = part.Size * scale
	part.Parent = Fx.folder()
	-- the sword points down: its tip (top of the mesh, +Y) turned to face the ground
	local turn = CFrame.Angles(math.pi, 0, 0)
	local forks = emitter(part, {
		sprite = "bolt_forks",
		lifetime = nr(0.05, 0.08),
		shape = Enum.ParticleEmitterShape.Box,
		size = seq({ { 0, 2 }, { 1, 3 } }),
		color = LIVE,
		emit = 1,
		bright = 2.7,
		rotSpeed = nr(0),
	})
	forks.Rate = 50
	-- the trail of light it leaves down from the sky ring
	Storm.streak(from, to + v(0, part.Size.Y, 0), { width = 0.9 * scale / 4, life = dur + 0.15, bright = 2.7 })
	local half = part.Size.Y * 0.5
	run(dur, function(t)
		local x = math.clamp(t / dur, 0, 1)
		local k = x * x * (0.35 + 0.65 * x)
		local p = from:Lerp(to, k)
		part.CFrame = CFrame.new(p + v(0, half, 0)) * turn
	end, function()
		forks.Rate = 0
		forks:Clear()
		part:Destroy()
	end)
	return part
end

-- the sword shatters on the ground into the Blender glass shards (they fly, spin, cool and fall)
function Storm.shatter(pos: Vector3, scale: number)
	if not on("L5") then
		return nil
	end
	for i = 1, 6 do
		local tpl = Mesh.template("shard" .. i, nil, "storm_shard" .. i)
		if tpl then
			local part = tpl:Clone()
			part.Material = Enum.Material.Neon
			part.Color = rgb(40, 160, 240)
			part.Transparency = 0.1
			part.Size = part.Size * scale * rng:NextNumber(0.8, 1.2)
			part.Parent = Fx.folder()
			local ang = (i / 6) * TAU + rng:NextNumber(-0.3, 0.3)
			local vel = v(math.cos(ang), 0, math.sin(ang)) * rng:NextNumber(14, 26) + v(0, rng:NextNumber(16, 28), 0)
			local spin = v(rng:NextNumber(-9, 9), rng:NextNumber(-9, 9), rng:NextNumber(-9, 9))
			local p0 = pos + v(0, scale * 1.5, 0)
			run(1.1, function(t)
				local p = p0 + vel * t + v(0, -45 * t * t, 0)
				part.CFrame = CFrame.new(p) * CFrame.fromEulerAnglesXYZ(spin.X * t, spin.Y * t, spin.Z * t)
				part.Transparency = 0.1 + 0.9 * math.clamp((t - 0.5) / 0.6, 0, 1)
				part.Color = rgb(140, 226, 255):Lerp(rgb(30, 60, 90), math.clamp(t / 1.1, 0, 1))
			end, function()
				part:Destroy()
			end)
		end
	end
end

-- the cooling: blue motes rising off the mark, a little crackle dying out
function Storm.cool(pos: Vector3, r: number, life: number)
	if not on("L7") then
		return nil
	end
	local p = holder(CFrame.new(pos + v(0, 0.4, 0)), life + 1.5, v(r * 2, 0.4, r * 2))
	local motes = emitter(p, {
		sprite = "motes",
		shape = Enum.ParticleEmitterShape.Box,
		speed = nr(2, 6),
		accel = v(0, 3, 0),
		lifetime = nr(0.8, 1.4),
		size = seq({ { 0, 0.5 }, { 1, 0.1 } }),
		color = LIVE,
		emit = 1,
		bright = 2.2,
	})
	local forks = emitter(p, {
		sprite = "bolt_forks",
		shape = Enum.ParticleEmitterShape.Box,
		lifetime = nr(0.05, 0.08),
		size = seq({ { 0, 1.4 }, { 1, 1.8 } }),
		color = LIVE,
		emit = 1,
		bright = 2.2,
		rotSpeed = nr(0),
		orient = Enum.ParticleOrientation.VelocityPerpendicular,
	})
	run(life, function(t)
		local k = 1 - t / life
		motes.Rate = 24 * k
		forks.Rate = 18 * k * k * (0.6 + 0.4 * math.noise(t * 8, 2))
	end, function()
		motes.Rate, forks.Rate = 0, 0
	end)
end

return Storm
