--!nocheck
-- EclipseDescentLayer v3 (ours, 2026-12-13; NOT part of the vfx-designer package). A separate, reversible layer over the
-- UNMODIFIED Eclipse V: a dark pillar strikes from the sky to the ground along the eclipsed sun's track, crawling with
-- lightning, and the sun falls INSIDE it; the pillar's sky end chases the sun down into the landing point.
--
-- v3 = rebuilt from vfx-designer v2.2 NATIVE assets and implementations (owner order, 2026-12-13 17:00). The v2
-- Bezier strands, Fx.crackle bolts and every other procedural zigzag are retired. Nothing here draws lightning.
--   pillar   the skill's own Blender pillar mesh (MeshData "pillar", the mesh Fx3.pillar plays), baked with the skill's
--            own Mesh.bake / Mesh.flip (vertex-animation flipbook) and Fx3's own pillar streak + scroll terms, twice:
--            an ink tube (SmoothPlastic, charcoal -> black) and a crimson inner glow (Neon). Adapted, not used as
--            Fx3.pillar itself, because Fx3.pillar is vertical at the floor, baked once in the light-column palette
--            (core -> hot, Neon) and returns no handle (SOURCE.md "Fx3.pillar evaluation").
--            Inside it, library beams on native Beam ribbons (Fire.pillar / Fire.stroke pattern): fire_column
--            (stretched, the core), beam_flame (tiled, scrolling down), beam_helix (tiled, scrolling down).
--   bolts    library lightning only: beam_lightning ribbons re-struck around the pillar, bolts + bolt_forks particles
--            in the pillar's volume, arcs crawling round the falling sun.
--   sky      the dark gathering at the pillar's sky end (the kit's own ink dark_smoke_sheet via Eclipse.emitter) with
--            arcs in it.
--   collapse strike_sheet (one strike down the lower pillar just before contact), library bolts lying on the ground
--            after it; the pillar is swallowed into the landing point with the sun.
-- Colour = the Eclipse temperature progression in the Dark Fire palette: born white-hot for a frame or two (bolts
-- only), ember, deep crimson, black ink. It only ADDS instances (workspace.CrimsonFx); it never calls or changes
-- Eclipse.impact / aftershock / cool, never touches the sun, and does nothing when
-- ReplicatedStorage.EclipseDescent.Enabled is false.

local Layer = {}

local rng = Random.new()
local v = Vector3.new
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local function nr(a, b) return NumberRange.new(a, b or a) end
local function clamp01(x) return if x < 0 then 0 elseif x > 1 then 1 else x end
local function smooth(e0, e1, x)
	local t = clamp01((x - e0) / (e1 - e0))
	return t * t * (3 - 2 * t)
end

-- Dark Fire palette
local INK = rgb(5, 3, 3)
local CHAR = rgb(24, 19, 19)       -- charcoal
local DCRIM = rgb(72, 8, 12)       -- deep crimson
local CRIM = rgb(168, 20, 30)
local EMBER = rgb(255, 92, 34)
local WHITEHOT = rgb(255, 236, 214)
Layer.PAL = { INK = INK, CHAR = CHAR, DCRIM = DCRIM, CRIM = CRIM, EMBER = EMBER, WHITEHOT = WHITEHOT }

-- the beats, seconds from the V cue (KitEclipse T: eclipse 1.45, hold 1.95, fall 2.05, hit 2.35)
Layer.T = { sky = 1.42, pillar = 1.95, fall = 2.05, hit = 2.35, collapseLead = 0.12 }
Layer.SKY_EXT = 0.75   -- the pillar's sky end: the sun's track extended past its start by this share of the track
Layer.SKY_MIN = 22     -- ... and at least this many studs

local stats = { emitters = 0, beams = 0, lights = 0, flips = 0, bursts = 0, parts = 0, crackles = 0, peakLive = 0 }
Layer.stats = stats
local live = {}       -- {emitter, mean lifetime} for the live-particle estimate
local made = {}       -- every anchor the layer made (for the contact + 0.35 s cleanup check)
local plays = {}      -- every mesh flip copy the layer spawned

local function cfg()
	return game:GetService("ReplicatedStorage"):FindFirstChild("EclipseDescent")
end
function Layer.enabled(): boolean
	local c = cfg()
	return c ~= nil and c:GetAttribute("Enabled") == true
end
-- isolated-layer passes: attribute Only = "" (all) | "sky" | "pillar" | "bolts" | "collapse"
local function on(name: string): boolean
	local c = cfg()
	local only = c and c:GetAttribute("Only") or ""
	return only == "" or only == name
end
Layer.on = on

local SPR = "inkdescent_"   -- the stem our sprites.py import wrote (data identical to the ordered `ink` import)
local SPRITES = { "bolts", "bolt_forks", "arcs", "strike_sheet", "beam_lightning", "beam_helix", "beam_flame", "fire_column" }

function Layer.bind(kit)
	Layer.kit = kit
	Layer.Fx = require(kit.Fx)
	Layer.Eclipse = require(kit.Eclipse)
	Layer.Sprites = require(kit.Sprites)
	Layer.Mesh = if kit:FindFirstChild("Mesh") then require(kit.Mesh) else nil
end

-- ------------------------------------------------------------------ the pillar mesh (adapted from Fx3 B.pillar)
local PILLAR_STAGES = 6
-- Fx3.luau:218-226 B.pillar alpha: vertical streaks around u that scroll along v; six stages make a loop. The streak
-- and scroll terms are Fx3's, unchanged. Envelope adapted: Fx3 fades the column out with height ((1 - v)^0.8, a light
-- column standing on the floor); ours runs the whole track and only thins out into the sky at its far end.
local function pillarAlpha(phase)
	return function(m, x)
		m:alpha(function(_, u, vv)
			local s = math.sin((u * 9 + math.floor(u * 4) * 1.7 + phase) * math.pi * 2) * 0.5 + 0.5
			local scroll = math.sin((vv * 2.5 - x) * math.pi * 2) * 0.25 + 0.75
			local env = 1 - smooth(0.85, 1, vv)
			return math.clamp((0.35 + 0.65 * s) * scroll * env, 0, 1)
		end)
	end
end
local baked = nil
function Layer.prepare()
	local Sprites = Layer.Sprites
	for _, n in SPRITES do
		local ok, err = pcall(Sprites.get, SPR .. n, "ink", "ramp")
		if not ok then warn("[EclipseDescent] sprite " .. n .. ": " .. tostring(err)) end
	end
	local Mesh = Layer.Mesh
	if Mesh and Mesh.ok() and baked == nil then
		local ink = Mesh.bake("descent_pillar_ink", "pillar", PILLAR_STAGES, function(m)
			m:color(function(_, _, vv) return CHAR:Lerp(INK, smooth(0.0, 0.3, vv)) end)
		end, pillarAlpha(0), { material = Enum.Material.SmoothPlastic })
		local glow = Mesh.bake("descent_pillar_glow", "pillar", PILLAR_STAGES, function(m)
			m:color(function(_, _, vv) return CRIM:Lerp(DCRIM, smooth(0.0, 0.7, vv)) end)
		end, pillarAlpha(0.37))
		baked = { ink = ink, glow = glow }
	end
	return baked ~= nil and baked.ink ~= nil
end

-- ------------------------------------------------------------------ small builders
local function anchor(cf, name)
	stats.parts += 1
	local p = Layer.Fx.anchor(cf, name or "Descent")
	table.insert(made, p)
	return p
end
function Layer.alive(): number   -- how many of the layer's anchors and mesh copies still exist (cleanup check)
	local n = 0
	for _, p in made do
		if p.Parent ~= nil then n += 1 end
	end
	for _, p in plays do
		if not p.dead then n += 1 end
	end
	return n
end
local function tex(name)
	return Layer.Sprites.get(SPR .. name, "ink", "ramp")
end
local function light(parent, color, range)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, 0, false
	l.Parent = parent
	stats.lights += 1
	return l
end
-- a ParticleEmitter wearing one of our imported library sprites (coloured through the ink ramp, then by Color)
local function demitter(parent, spec)
	local e = Instance.new("ParticleEmitter")
	local content, grid = tex(spec.sprite)
	e.TextureContent = content
	e.FlipbookLayout = Layer.Sprites.layout(grid)
	if grid > 1 then
		e.FlipbookMode = if spec.oneshot then Enum.ParticleFlipbookMode.OneShot else Enum.ParticleFlipbookMode.Random
	end
	e.Rate = 0
	e.Lifetime = spec.lifetime or nr(0.08, 0.14)
	e.Size = spec.size or NumberSequence.new(4)
	e.Transparency = spec.transparency or NumberSequence.new(0)
	e.Color = spec.color or ColorSequence.new(CRIM)
	e.Speed = spec.speed or nr(0)
	e.SpreadAngle = spec.spread or Vector2.zero
	e.Rotation = spec.rotation or nr(0, 360)
	e.RotSpeed = spec.rotSpeed or nr(0)
	e.LightEmission = spec.emit or 0
	e.Brightness = spec.bright or 1
	e.LightInfluence = 0
	e.ZOffset = spec.z or 0
	e.Orientation = spec.orient or Enum.ParticleOrientation.FacingCamera
	e.EmissionDirection = spec.dir or Enum.NormalId.Top
	if spec.shape then
		e.Shape = spec.shape
		e.ShapeStyle = spec.shapeStyle or Enum.ParticleEmitterShapeStyle.Volume
	end
	e.Parent = parent
	stats.emitters += 1
	return e
end
local function iemitter(parent, spec)   -- an ink sprite already in the kit (Eclipse.emitter, unmodified)
	stats.emitters += 1
	return Layer.Eclipse.emitter(parent, spec)
end
-- a library beam on a native Beam ribbon (the Fire.pillar / Fire.stroke construction: FaceCamera, LightInfluence 0)
local function lbeam(parent, a0, a1, spec)
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	b.TextureContent = tex(spec.sprite)
	b.TextureMode = spec.mode or Enum.TextureMode.Stretch
	b.TextureLength = spec.length or 1
	b.TextureSpeed = spec.speed or 0
	b.FaceCamera = true
	b.LightEmission, b.LightInfluence, b.Brightness = spec.emit or 0, 0, spec.bright or 1
	b.Color = spec.color or ColorSequence.new(CRIM)
	b.Transparency = spec.transparency or NumberSequence.new(0)
	b.Width0, b.Width1 = spec.w0 or 2, spec.w1 or spec.w0 or 2
	b.Segments = spec.segments or 10
	b.ZOffset = spec.z or 0
	b.Parent = parent
	stats.beams += 1
	return b
end
-- fade an emitter's live particles out (a ParticleEmitter's Transparency applies to the particles already alive)
local function fadeOut(e, life)
	if e == nil or e.Parent == nil then return end
	local kp = e.Transparency.Keypoints
	Layer.Fx.run(life, function(a)
		if e.Parent == nil then return true end
		local k = math.clamp(a / life, 0, 1)
		local out = {}
		for i, p in kp do out[i] = NumberSequenceKeypoint.new(p.Time, p.Value + (1 - p.Value) * k) end
		e.Transparency = NumberSequence.new(out)
	end)
end
-- torn transparency along a beam (Fire.wipe's 16-keypoint construction, with uneven gaps instead of a wipe)
local function torn(base: number, gaps: number)
	local kps = table.create(16)
	local seed = rng:NextNumber(0, 100)
	for i = 0, 15 do
		local t = i / 15
		local n = math.noise(t * 5.3 + seed, seed * 0.7) * 0.5 + 0.5
		local tip = math.min(t / 0.04, (1 - t) / 0.04, 1)
		local op = (1 - base) * smooth(gaps, gaps + 0.18, n) * tip
		kps[i + 1] = NumberSequenceKeypoint.new(t, 1 - op)
	end
	return NumberSequence.new(kps)
end
-- the temperature progression as a colour sequence over a life: white-hot only for `hot` of it
local function temp(hot: number)
	if hot <= 0 then
		return Layer.Fx.cseq({ { 0, EMBER }, { 0.3, CRIM }, { 0.72, DCRIM }, { 1, INK } })
	end
	return Layer.Fx.cseq({ { 0, WHITEHOT }, { hot, EMBER }, { hot + 0.25, CRIM }, { 0.72, DCRIM }, { 1, INK } })
end
-- a frame whose UpVector is `up`, at p (the mesh's height axis is its local Y)
local function axisFrame(p: Vector3, up: Vector3, spin: number)
	local ref = if math.abs(up.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local x = ref:Cross(up).Unit
	local z = x:Cross(up).Unit
	return CFrame.fromMatrix(p, x, up, z) * CFrame.Angles(0, spin, 0)
end
-- a unit vector perpendicular to d at angle a
local function around(d: Vector3, a: number)
	local s = d:Cross(Vector3.yAxis)
	if s.Magnitude < 1e-3 then s = d:Cross(Vector3.xAxis) end
	s = s.Unit
	local u = d:Cross(s).Unit
	return s * math.cos(a) + u * math.sin(a)
end
-- the angle (degrees) the track makes on screen, for sprites drawn upright (a particle's Rotation)
local function screenAngle(p0: Vector3, p1: Vector3): number
	local cam = workspace.CurrentCamera
	if cam == nil then return 0 end
	local a, b = cam:WorldToViewportPoint(p0), cam:WorldToViewportPoint(p1)
	local dx, dy = b.X - a.X, b.Y - a.Y
	if dx * dx + dy * dy < 1 then return 0 end
	return math.deg(math.atan2(dx, -dy))
end

local function path(A: Vector3, G: Vector3)
	local d = A - G
	local len = d.Magnitude
	local up = d / len
	local ext = math.max(Layer.SKY_MIN, len * Layer.SKY_EXT)
	return { A = A, G = G, up = up, len = len, S = A + up * ext, L = len + ext }
end
Layer.path = path

-- ------------------------------------------------------------------ 1. the sky end gathers
function Layer.sky(A: Vector3, G: Vector3, dur: number)
	local Fx = Layer.Fx
	local P = path(A, G)
	local p = anchor(CFrame.new(P.S), "DescentSky")
	p.Size = v(22, 8, 22)
	local att = Instance.new("Attachment")
	att.Parent = p
	Layer._sky = { part = p, emitters = {} }
	if on("sky") then
		local smoke = iemitter(p, { sprite = "dark_smoke_sheet", ramp = "smoke", shape = Enum.ParticleEmitterShape.Box,
			shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lifetime = nr(0.45, 0.7), speed = nr(0.5, 2),
			size = Fx.seq({ { 0, 4 }, { 0.4, 9 }, { 1, 6 } }), rotSpeed = nr(-50, 50),
			color = Fx.cseq({ { 0, DCRIM }, { 0.25, CHAR }, { 1, INK } }),
			transparency = Fx.seq({ { 0, 1 }, { 0.15, 0.2 }, { 0.7, 0.35 }, { 1, 1 } }), z = -1 })
		smoke.Rate = 36
		table.insert(live, { smoke, 0.57 })
		table.insert(Layer._sky.emitters, smoke)
	end
	if on("bolts") then
		-- library arcs crawling in the cloud (white-hot for their first frame, then ember -> crimson -> ink)
		local arcs = demitter(p, { sprite = "arcs", shape = Enum.ParticleEmitterShape.Box, lifetime = nr(0.08, 0.13),
			size = Fx.seq({ { 0, 5 }, { 1, 8 } }), color = temp(0.06), emit = 0.25, bright = 1.4,
			transparency = Fx.seq({ { 0, 0 }, { 0.6, 0.2 }, { 1, 1 } }), z = 0.5 })
		arcs.Rate = 22
		table.insert(live, { arcs, 0.1 })
		table.insert(Layer._sky.emitters, arcs)
		local l = light(p, CRIM, 40)
		Fx.run(dur + 0.4, function(a)
			if p.Parent == nil then return true end
			l.Brightness = if math.noise(a * 23, 1.7) > 0.25 then 2 else 0.3
		end)
	end
	Fx.run(dur, function(a)
		if p.Parent == nil then return true end
		local k = 1 - 0.5 * Fx.outCubic(a / dur)
		p.Size = v(22 * k, 8, 22 * k)
	end)
end

-- ------------------------------------------------------------------ 2. the pillar on the track, with its lightning
-- getSun() -> the falling sun's position (nil once gone); dur = pillar start -> contact; fallAt = seconds from the
-- pillar start to the start of the fall (the pillar strikes down from the sky end to the ground in that time)
function Layer.pillar(A: Vector3, G: Vector3, getSun, dur: number, fallAt: number, R: number?)
	local Fx = Layer.Fx
	R = R or 5.2
	local P = path(A, G)
	local S, up, Lfull = P.S, P.up, P.L
	local RP = R * 1.5          -- the ink tube: the sun (radius R) falls inside it
	local RG = R * 1.12         -- the crimson glow inside the ink
	local lead = Layer.T.collapseLead
	local strike = math.max(0.06, fallAt * 0.9)
	local showPillar, showBolts = on("pillar"), on("bolts")

	-- one holder; its attachments are re-placed every frame on the live bottom / top of the pillar
	local base = anchor(CFrame.new(G), "DescentPillar")
	local aBot, aTop = Instance.new("Attachment"), Instance.new("Attachment")
	aBot.Parent, aTop.Parent = base, base
	local st = { base = base, emitters = {}, beams = {} }
	Layer._pillar = st

	-- the mesh tubes (adapted Fx3 pillar)
	local ink, glow = nil, nil
	if showPillar and baked and baked.ink then
		ink = baked.ink:spawn()
		table.insert(plays, ink)
		stats.flips += 1
		if baked.glow then
			glow = baked.glow:spawn()
			table.insert(plays, glow)
			stats.flips += 1
		end
	end
	-- the fire inside: fire_column (stretched core), beam_flame and beam_helix (tiled, scrolling toward the ground)
	local core, flame, helix
	if showPillar then
		core = lbeam(base, aBot, aTop, { sprite = "fire_column", w0 = R * 1.5, w1 = R * 1.1, emit = 0.2, bright = 1.4,
			color = Fx.cseq({ { 0, EMBER }, { 0.2, CRIM }, { 0.6, DCRIM }, { 1, INK } }), z = -0.2 })
		flame = lbeam(base, aBot, aTop, { sprite = "beam_flame", mode = Enum.TextureMode.Wrap, length = R * 4, speed = -1.6,
			w0 = R * 2.0, w1 = R * 1.6, emit = 0.15, bright = 1.3, color = Fx.cseq({ { 0, CRIM }, { 0.5, DCRIM }, { 1, CHAR } }), z = -0.1 })
		helix = lbeam(base, aBot, aTop, { sprite = "beam_helix", mode = Enum.TextureMode.Wrap, length = R * 6, speed = -2.4,
			w0 = RP * 2.1, w1 = RP * 2.0, emit = 0.1, bright = 1.2, color = Fx.cseq({ { 0, CRIM }, { 0.3, DCRIM }, { 1, INK } }), z = 0.1 })
		st.beams = { core, flame, helix }
	end
	-- the lightning: library bolts and forks in the pillar's volume, beam_lightning ribbons re-struck around it,
	-- library arcs crawling round the falling sun
	local vol, bolts, forks, sunHold, arcs, ribbons = nil, nil, nil, nil, nil, {}
	local footLight = nil
	if showBolts then
		vol = anchor(CFrame.new(G), "DescentVolume")
		bolts = demitter(vol, { sprite = "bolts", shape = Enum.ParticleEmitterShape.Box, lifetime = nr(0.06, 0.1),
			size = Fx.seq({ { 0, R * 1.2 }, { 0.2, R * 1.9 }, { 1, R * 1.7 } }), color = temp(0.08), emit = 0.25, bright = 1.4,
			transparency = Fx.seq({ { 0, 0 }, { 0.7, 0.15 }, { 1, 1 } }), orient = Enum.ParticleOrientation.FacingCameraWorldUp,
			rotation = nr(-28, 28), z = 0.6 })
		forks = demitter(vol, { sprite = "bolt_forks", shape = Enum.ParticleEmitterShape.Box, lifetime = nr(0.08, 0.14),
			size = Fx.seq({ { 0, R * 0.55 }, { 1, R * 0.8 } }), color = temp(0), emit = 0.2, bright = 1.3,
			transparency = Fx.seq({ { 0, 0 }, { 0.6, 0.2 }, { 1, 1 } }), z = 0.5 })
		table.insert(live, { bolts, 0.08 })
		table.insert(live, { forks, 0.11 })
		sunHold = anchor(CFrame.new(A), "DescentSunArcs")
		sunHold.Size = v(R * 1.6, R * 1.6, R * 1.6)
		arcs = demitter(sunHold, { sprite = "arcs", shape = Enum.ParticleEmitterShape.Sphere, lifetime = nr(0.07, 0.12),
			size = Fx.seq({ { 0, R * 1.7 }, { 1, R * 2.3 } }), color = temp(0.05), emit = 0.25, bright = 1.4,
			transparency = Fx.seq({ { 0, 0 }, { 0.6, 0.15 }, { 1, 1 } }), z = 0.8 })
		table.insert(live, { arcs, 0.1 })
		st.emitters = { bolts, forks, arcs }
		for i = 1, 3 do
			local h = anchor(CFrame.new(G), "DescentRibbon")
			local r0, r1 = Instance.new("Attachment"), Instance.new("Attachment")
			r0.Parent, r1.Parent = h, h
			local b = lbeam(h, r0, r1, { sprite = "beam_lightning", mode = Enum.TextureMode.Wrap, length = R * 5,
				w0 = R * 0.75, w1 = R * 0.6, emit = 0.25, bright = 1.5, color = ColorSequence.new(EMBER), z = 0.7 })
			b.Enabled = false
			table.insert(ribbons, { holder = h, a0 = r0, a1 = r1, beam = b, ang = rng:NextNumber(0, math.pi * 2), born = -1,
				next = (i - 1) * 0.03 })
		end
		footLight = light(base, CRIM, R * 6)
	end

	local function sunLen()   -- how far up the track (from G) the sun is now
		local s = getSun()
		if s == nil then return 0 end
		return math.max(0, (s - G):Dot(up))
	end
	local t0 = os.clock()
	local finished = false
	Layer._pillarCollapse = nil
	local function cleanup()
		if finished then return end
		finished = true
		for _, e in st.emitters do
			e.Rate = 0
		end
		if ink then ink:free() end
		if glow then glow:free() end
		for _, rb in ribbons do rb.holder:Destroy() end
		task.delay(0.16, function()
			if vol then vol:Destroy() end
			if sunHold then sunHold:Destroy() end
			base:Destroy()
		end)
	end
	Fx.run(dur + 0.25, function(a)
		if base.Parent == nil then return true end
		-- the pillar's live span along the track (lengths measured from G toward the sky end)
		local botLen, topLen = 0, Lfull
		if a < strike then
			botLen = Lfull * (1 - Fx.outExpo(a / strike))      -- struck down from the sky end to the ground
		end
		local c = 0                                            -- collapse progress (0 .. 1 over the lead)
		if a >= dur - lead then
			c = clamp01((a - (dur - lead)) / lead)
			-- the sky end chases the sun down; it never passes it (the sun stays inside until contact)
			topLen = math.min(Lfull, math.max(sunLen() + R * 1.6, Lfull * (1 - Fx.outExpo(c))))
		end
		if a >= dur then
			topLen = math.max(0, (R * 1.6 + 0.0) * (1 - (a - dur) / 0.08))
		end
		local bottom, top = G + up * botLen, G + up * topLen
		local h = math.max(topLen - botLen, 0.01)
		aBot.WorldPosition, aTop.WorldPosition = bottom, top
		local spin = a * 1.6
		local fade = if a >= dur then clamp01(1 - (a - dur) / 0.08) else 1
		local rk = 1 - 0.35 * c
		local loop = 1 - ((a * 2.4) % 1)                       -- Fx3's scroll, played toward the ground
		if ink then ink:frame(loop, axisFrame(bottom, up, spin), v(RP * rk, h, RP * rk), 0.92 * fade) end
		if glow then
			local pulse = 0.28 + 0.1 * math.sin(a * 31) + 0.3 * c   -- heats as the sun nears the ground
			glow:frame((loop + 0.5) % 1, axisFrame(bottom, up, -spin * 0.7), v(RG * rk, h, RG * rk), pulse * fade)
		end
		if showPillar then
			local k = fade * (if a < strike then 0.5 + 0.5 * a / strike else 1)
			core.Transparency = NumberSequence.new(1 - 0.75 * k)
			flame.Transparency = NumberSequence.new(1 - 0.7 * k)
			helix.Transparency = NumberSequence.new(1 - (0.4 + 0.3 * c) * k)
			core.Width0, core.Width1 = R * 1.5 * rk, R * 1.1 * rk
		end
		if showBolts then
			vol.CFrame = axisFrame((bottom + top) / 2, up, 0)
			vol.Size = v(RP * 1.6 * rk, h, RP * 1.6 * rk)
			local hot = a >= fallAt
			bolts.Rate = if a >= dur then 0 else (if hot then 34 + 40 * c else 16)
			forks.Rate = if a >= dur then 0 else (if hot then 70 else 40)
			local s = getSun()
			if s then sunHold.CFrame = CFrame.new(s) end
			arcs.Rate = if s and a < dur then 30 else 0
			footLight.Brightness = (1.2 + 1.6 * c) * fade * (if math.noise(a * 19, 3.1) > 0 then 1 else 0.4)
			-- the ribbons: each re-struck on a new side of the pillar every few frames, white-hot for one frame
			for i, rb in ribbons do
				if a >= dur then
					rb.beam.Enabled = false
				elseif a >= rb.next then
					rb.ang = rb.ang + rng:NextNumber(1.2, 2.6)
					rb.born = a
					rb.strikes = (rb.strikes or 0) + 1
					rb.next = a + rng:NextNumber(0.05, 0.09)
					local off = around(up, rb.ang) * RP * rng:NextNumber(0.55, 0.95)
					local sub = rng:NextNumber(0, 0.35)                -- not always the whole length
					rb.a0.WorldPosition = top - up * (h * sub * 0.5) + off
					rb.a1.WorldPosition = bottom + up * (h * sub * 0.5) + off * 0.8
					rb.beam.Transparency = torn(0.0, 0.32)
					rb.beam.Enabled = true
				end
				if rb.born >= 0 and rb.beam.Enabled then
					local age = a - rb.born
					local first = rb.strikes == 1
					local col = if first and age < 0.017 then WHITEHOT elseif age < 0.017 then EMBER elseif age < 0.04 then EMBER:Lerp(CRIM, (age - 0.017) / 0.023)
						else CRIM:Lerp(DCRIM, clamp01((age - 0.04) / 0.05))
					rb.beam.Color = ColorSequence.new(col)
				end
			end
		end
		if a >= dur + 0.08 then
			cleanup()
			return true
		end
	end, cleanup)
end

-- ------------------------------------------------------------------ 3. collapse into the landing point
function Layer.collapse(A: Vector3, G: Vector3)
	local Fx = Layer.Fx
	local lead = Layer.T.collapseLead
	local P = path(A, G)
	local sky = Layer._sky
	if sky then
		for _, e in sky.emitters do
			e.Rate = 0
			fadeOut(e, lead * 0.9)
		end
		local p = sky.part
		local c0 = p.CFrame.Position
		Fx.run(lead + 0.05, function(age)
			if p.Parent == nil then return true end
			local k = Fx.outExpo(age / lead)
			p.CFrame = CFrame.new(c0:Lerp(G + v(0, 2, 0), k))
			p.Size = v(11 * (1 - k) + 0.5, 4 * (1 - k) + 0.5, 11 * (1 - k) + 0.5)
		end, function()
			for _, e in sky.emitters do e:Clear() end
			p:Destroy()
		end)
		Layer._sky = nil
	end
	if not on("collapse") then return end
	-- one library strike down the lower pillar into G, just before contact, turned to the track as seen on screen
	task.delay(math.max(0, lead - 0.06), function()
		local size = math.min(P.len * 0.9, 38)
		local mid = G + P.up * (size * 0.42)
		local g = anchor(CFrame.new(mid), "DescentStrike")
		local att = Instance.new("Attachment")
		att.Parent = g
		local e = demitter(att, { sprite = "strike_sheet", oneshot = true, lifetime = nr(0.16), size = NumberSequence.new(size),
			color = temp(0.12), emit = 0.4, bright = 2.4, speed = nr(0.01),
			rotation = nr(screenAngle(G, G + P.up * 10)), transparency = Fx.seq({ { 0, 0 }, { 0.75, 0.1 }, { 1, 1 } }), z = 1 })
		e:Emit(1)
		stats.bursts += 1
		task.delay(0.2, function() g:Destroy() end)
	end)
	-- after contact: library bolts lying on the ground, out from G (under the kit's impact, which stays dominant)
	task.delay(lead + 0.02, function()
		local g = anchor(CFrame.new(G + v(0, 0.2, 0)), "DescentDischarge")
		local att = Instance.new("Attachment")
		att.Parent = g
		local e = demitter(att, { sprite = "bolts", lifetime = nr(0.12, 0.18), orient = Enum.ParticleOrientation.VelocityPerpendicular,
			speed = nr(0.01), size = Fx.seq({ { 0, 9 }, { 0.3, 17 }, { 1, 19 } }), color = temp(0.05), emit = 0.4, bright = 2,
			transparency = Fx.seq({ { 0, 0 }, { 0.6, 0.2 }, { 1, 1 } }), rotation = nr(0, 360) })
		e:Emit(6)
		local f = demitter(g, { sprite = "bolt_forks", lifetime = nr(0.1, 0.16), orient = Enum.ParticleOrientation.VelocityPerpendicular,
			speed = nr(0.01), size = Fx.seq({ { 0, 4 }, { 1, 7 } }), color = temp(0), emit = 0.3, bright = 1.8,
			transparency = Fx.seq({ { 0, 0 }, { 1, 1 } }), rotation = nr(0, 360), shape = Enum.ParticleEmitterShape.Box })
		g.Size = v(22, 0.2, 22)
		f:Emit(12)
		stats.bursts += 2
		task.delay(0.25, function() g:Destroy() end)
	end)
end

-- ------------------------------------------------------------------ live-particle estimate for the perf log
function Layer.liveEstimate(): number
	local n = 0
	for i = #live, 1, -1 do
		local e = live[i][1]
		if e.Parent == nil then
			table.remove(live, i)
		else
			n += e.Rate * live[i][2]
		end
	end
	return n
end
function Layer.resetStats()
	for k in stats do stats[k] = 0 end
	table.clear(live)
	table.clear(made)
	table.clear(plays)
end

return Layer
