--!nocheck
-- EclipseDescentLayer v2 (ours, 2026-12-13; NOT part of the vfx-designer package). A separate, reversible layer over the
-- UNMODIFIED Eclipse V: the eclipsed sun tears down through a column of its own darkness.
-- v2 (after the independent review of v1): the column lies ON the meteor's actual trajectory (sun start A -> landing
-- point G), not over the landing point; it is a torn dark mass that descends WITH the sun and is tied to G.
--   sky      above the path's start: a dark gathering with crimson veins, visible at gameplay scale
--   pillar   torn black/crimson strands from the sky end of the path down to the falling sun (thick at the sun,
--            tapering upward, gaps between strands and along them), a dark ink wake left on the path, strokes along it
--   bolts    thick, turbulent, branching lightning: native Fx.crackle (tapered, crimson/ember core over a black twin,
--            forks hung on the main bolt's own joints) + bundled bolt / bolt_forks art flashed on the bolts themselves;
--            white-hot only on the last leader for a few frames. No small scattered sprites.
--   collapse the column's sky end rushes down the path into G; a brief crimson outward discharge on the ground.
--            Everything the layer made is gone by contact + 0.35 s (v1's sky smoke lived to contact + 1.0 s: the stray
--            crimson shape in cooling).
-- It only ADDS instances (in workspace.CrimsonFx); it never calls or changes Eclipse.impact / aftershock / cool, never
-- touches the sun, and does nothing when ReplicatedStorage.EclipseDescent.Enabled is false.
-- Native functions (unmodified): Fx.crackle, Fx.run, Fx.anchor, Fx.seq/cseq, Fx.outExpo/outCubic, Fx.folder,
-- Eclipse.emitter, Sprites.get / Sprites.layout (bundled library art imported by scripts/sprites.py, SpriteDataLibDescent).

local Layer = {}

local rng = Random.new()
local v = Vector3.new
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local function nr(a, b) return NumberRange.new(a, b or a) end

-- Dark Fire palette (primary): soot black, dark crimson, crimson, ember; white-hot only for a frame or two
local INK = rgb(6, 4, 4)
local SOOT = rgb(20, 6, 7)
local DCRIM = rgb(64, 8, 12)
local CRIM = rgb(176, 22, 32)
local EMBER = rgb(255, 98, 42)
local HOT = rgb(255, 160, 96)
local WHITEHOT = rgb(255, 236, 214)
Layer.PAL = { INK = INK, DCRIM = DCRIM, CRIM = CRIM, EMBER = EMBER, HOT = HOT }

-- Fx.crackle palettes (core at the start -> hot at the end of each segment); graded crimson/ember
local CR_MAIN = { core = EMBER, hot = CRIM }
local CR_DEEP = { core = CRIM, hot = DCRIM }
local CR_WHITE = { core = WHITEHOT, hot = EMBER }

-- the beats, seconds from the V cue (KitEclipse T: eclipse 1.45, hold 1.95, fall 2.05, hit 2.35)
Layer.T = { sky = 1.42, pillar = 1.95, fall = 2.05, hit = 2.35, collapseLead = 0.12 }
Layer.SKY_UP = 14      -- the sky end of the column: this far straight up over the sun's start (leaning 15 % to G)

local stats = { emitters = 0, beams = 0, lights = 0, crackles = 0, bursts = 0, parts = 0, peakLive = 0 }
Layer.stats = stats
local live = {}       -- {emitter, mean lifetime} for the live-particle estimate
local made = {}       -- every anchor the layer made (for the contact + 0.35 s cleanup check)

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

function Layer.bind(kit)
	Layer.kit = kit
	Layer.Fx = require(kit.Fx)
	Layer.Eclipse = require(kit.Eclipse)
	Layer.Sprites = require(kit.Sprites)
end

-- ------------------------------------------------------------------ small builders
local function anchor(cf, name)
	stats.parts += 1
	local p = Layer.Fx.anchor(cf, name or "Descent")
	table.insert(made, p)
	return p
end
function Layer.alive(): number   -- how many of the layer's anchors still exist (cleanup check)
	local n = 0
	for _, p in made do
		if p.Parent ~= nil then n += 1 end
	end
	return n
end
local function light(pos, peak, range, life, color)
	local p = anchor(CFrame.new(pos), "DescentLight")
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color or CRIM, range, peak, false
	l.Parent = p
	stats.lights += 1
	Layer.Fx.run(life, function(a) l.Brightness = peak * (1 - a / life) ^ 2 end, function() p:Destroy() end)
end
-- a ParticleEmitter wearing one of our imported library sprites (descent_<name>, coloured through the ink ramp)
local function demitter(parent, spec)
	local e = Instance.new("ParticleEmitter")
	local content, grid = Layer.Sprites.get("descent_" .. spec.sprite, "ink", spec.ramp or "ramp")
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
-- a random unit vector perpendicular to d
local function perp(d)
	local s = d:Cross(Vector3.yAxis)
	if s.Magnitude < 1e-3 then s = d:Cross(Vector3.xAxis) end
	s = s.Unit
	local u = d:Cross(s).Unit
	local a = rng:NextNumber(0, math.pi * 2)
	return s * math.cos(a) + u * math.sin(a)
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

-- ------------------------------------------------------------------ lightning: native Fx.crackle, graded and tapered
-- Fx.crackle builds one anchor "Crackle" with n attachments and n-1 solid beams (LightEmission 1, Brightness 4, one
-- width). We call it unmodified, then grade what it made: taper the widths along the bolt, lower the additive
-- brightness so crimson stays crimson in daylight, and hang a wider black twin on the same attachments (it follows the
-- crackle's own jitter and flicker) so the bolt reads as crimson on black on any sky.
local function newest(name)
	local kids = Layer.Fx.folder():GetChildren()
	for i = #kids, 1, -1 do
		local p = kids[i]
		if p.Name == name and not p:GetAttribute("EDGraded") then return p end
	end
	return nil
end
local function bolt(p0: Vector3, p1: Vector3, o)
	stats.crackles += 1
	Layer.Fx.crackle(p0, p1, { pal = o.pal or CR_MAIN, life = o.life or 0.12, width = o.w0 or 0.6,
		points = o.points or 12, amp = o.amp or 0.12 })
	local base = newest("Crackle")
	if base == nil then return nil end
	base:SetAttribute("EDGraded", true)
	base.Name = "DescentBolt"
	table.insert(made, base)
	local atts, cores = {}, {}
	for _, c in base:GetChildren() do
		if c:IsA("Attachment") then table.insert(atts, c) elseif c:IsA("Beam") then table.insert(cores, c) end
	end
	local n = #cores
	local w0, w1 = o.w0 or 0.6, o.w1 or (o.w0 or 0.6) * 0.35
	local twins = {}
	local pal = o.pal or CR_MAIN
	for i, b in cores do
		local u0, u1 = (i - 1) / n, i / n
		b.Width0, b.Width1 = w0 + (w1 - w0) * u0, w0 + (w1 - w0) * u1
		-- one gradient along the WHOLE bolt (Fx.crackle repeats core -> hot on every segment, which bands)
		b.Color = ColorSequence.new(pal.core:Lerp(pal.hot, u0 ^ 0.7), pal.core:Lerp(pal.hot, u1 ^ 0.7))
		b.LightEmission = o.emit or 0.2   -- mostly normal blend: additive crimson over a blue sky turns pink
		b.Brightness = o.bright or 1.8
		local t = Instance.new("Beam")
		t.Attachment0, t.Attachment1 = b.Attachment0, b.Attachment1
		t.Texture = ""
		t.FaceCamera = true
		t.LightEmission, t.LightInfluence, t.Brightness = 0, 0, 1
		t.Color = ColorSequence.new(DCRIM, SOOT)
		t.Width0, t.Width1 = b.Width0 * (o.twin or 1.7), b.Width1 * (o.twin or 1.7)
		t.ZOffset = 0.6
		t:SetAttribute("Alpha", 0.3)
		t.Parent = base
		twins[i] = t
		stats.beams += 2
	end
	Layer.Fx.run((o.life or 0.12) + 0.05, function()
		if base.Parent == nil then return true end
		for i, b in cores do
			twins[i].Transparency = if b.Transparency.Keypoints[1].Value >= 1 then b.Transparency else NumberSequence.new(0.55)
		end
	end)
	return { base = base, atts = atts }
end
-- a branching bolt: a main bolt, 2-4 forks hung on the main bolt's own joints (the fork's first beam starts ON the
-- main bolt's attachment, so it stays joined while the main one jitters), each fork with a chance of a sub-fork;
-- bundled bolt art flashed on the bolt (bolts at the middle, bolt_forks at fork roots), crimson-graded.
local function branching(p0: Vector3, p1: Vector3, o, nForks)
	local main = bolt(p0, p1, o)
	if main == nil then return end
	local d = p1 - p0
	local len = d.Magnitude
	local n = #main.atts
	local forks = nForks or rng:NextInteger(2, 4)
	for _ = 1, forks do
		local j = rng:NextInteger(math.max(2, math.floor(n * 0.2)), math.max(2, n - 2))
		local root = main.atts[j]
		local a = root.WorldPosition
		local dir = (d.Unit * rng:NextNumber(0.35, 0.8) + perp(d) * rng:NextNumber(0.6, 1)).Unit
		local b = a + dir * len * rng:NextNumber(0.22, 0.42)
		local f = bolt(a, b, { pal = o.forkPal or o.pal, life = (o.life or 0.12) * rng:NextNumber(0.7, 0.95),
			w0 = (o.w0 or 0.6) * 0.6, w1 = (o.w0 or 0.6) * 0.15, points = 7, amp = 0.22, emit = o.emit, bright = o.bright, twin = o.twin })
		if f then
			for _, c in f.base:GetChildren() do
				if c:IsA("Beam") and c.Attachment0 == f.atts[1] then c.Attachment0 = root end
			end
			if rng:NextNumber() < 0.55 then
				local k = f.atts[math.clamp(rng:NextInteger(3, 5), 2, #f.atts)]
				local q = k.WorldPosition
				local e = q + (dir + perp(dir) * 0.8).Unit * len * rng:NextNumber(0.1, 0.18)
				local s = bolt(q, e, { pal = o.forkPal or o.pal, life = (o.life or 0.12) * 0.6, w0 = (o.w0 or 0.6) * 0.35,
					w1 = 0.05, points = 5, amp = 0.25, emit = o.emit, bright = o.bright, twin = o.twin })
				if s then
					for _, c in s.base:GetChildren() do
						if c:IsA("Beam") and c.Attachment0 == s.atts[1] then c.Attachment0 = k end
					end
				end
			end
		end
	end
	-- bundled art on the bolt itself (one flash each, no scatter)
	if o.art ~= false and len > 6 then
		local mid = anchor(CFrame.lookAt((p0 + p1) / 2, p1) * CFrame.Angles(math.pi / 2, 0, 0), "DescentBoltArt")
		local at = Instance.new("Attachment")
		at.Parent = mid
		demitter(at, { sprite = "bolts", lifetime = nr(0.06, 0.08), size = NumberSequence.new(math.min(len * 0.45, 14)),
			color = Layer.Fx.cseq({ { 0, EMBER }, { 0.35, CRIM }, { 1, DCRIM } }), emit = 0.15, bright = 1.4,
			rotation = nr(-12, 12), z = 0.9, transparency = NumberSequence.new(0.1) }):Emit(1)
		demitter(at, { sprite = "bolt_forks", lifetime = nr(0.05, 0.07), size = NumberSequence.new(math.min(len * 0.3, 9)),
			color = ColorSequence.new(DCRIM, CRIM), emit = 0.1, bright = 1.2, rotation = nr(0, 360), z = 0.85,
			transparency = NumberSequence.new(0.15) }):Emit(1)
		stats.bursts += 2
		task.delay(0.15, function() mid:Destroy() end)
	end
end

-- ------------------------------------------------------------------ the path
-- A = where the sun starts falling, G = the landing point. down = A -> G; S = the sky end of the column
local function path(A: Vector3, G: Vector3)
	local d = G - A
	local down = d.Unit
	local flat = d * v(1, 0, 1)
	local lean = if flat.Magnitude > 0.1 then flat.Unit * flat.Magnitude * 0.15 else Vector3.zero
	return { A = A, G = G, down = down, len = d.Magnitude, S = A + v(0, Layer.SKY_UP, 0) + lean }
end
Layer.path = path

-- ------------------------------------------------------------------ 1. sky activation above the path's start
function Layer.sky(A: Vector3, G: Vector3, dur: number)
	local Fx = Layer.Fx
	local P = path(A, G)
	local K = P.S - v(0, 2, 0)   -- the cloud hangs round the column's sky end, its lower half in the gameplay view
	local p = anchor(CFrame.new(K), "DescentSky")
	p.Size = v(24, 9, 24)
	Layer._sky = { part = p, emitters = {} }
	if on("sky") then
		-- the dark gathering: ink smoke drawn into the path's start (box contracts 24 -> 10)
		local smoke = iemitter(p, { sprite = "dark_smoke_sheet", ramp = "smoke", shape = Enum.ParticleEmitterShape.Box,
			shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lifetime = nr(0.45, 0.65), speed = nr(0.5, 2),
			size = Fx.seq({ { 0, 3 }, { 0.4, 6.5 }, { 1, 4 } }), rotSpeed = nr(-60, 60),
			color = Fx.cseq({ { 0, SOOT }, { 0.3, rgb(12, 5, 5) }, { 1, INK } }),
			transparency = Fx.seq({ { 0, 1 }, { 0.15, 0.25 }, { 0.7, 0.4 }, { 1, 1 } }), z = -1 })
		smoke.Rate = 32
		table.insert(live, { smoke, 0.55 })
		-- ink tendrils curling into the middle, with crimson ones a frame behind (veins in the cloud)
		local tend = demitter(p, { sprite = "tendrils", shape = Enum.ParticleEmitterShape.Box, lifetime = nr(0.22, 0.32),
			size = Fx.seq({ { 0, 0 }, { 0.15, 8 }, { 1, 9.5 } }), color = ColorSequence.new(INK),
			transparency = Fx.seq({ { 0, 0.15 }, { 0.6, 0.3 }, { 1, 1 } }), rotation = nr(0, 360), rotSpeed = nr(-90, 90), z = 0.2 })
		tend.Rate = 12
		table.insert(live, { tend, 0.27 })
		local tendHot = demitter(p, { sprite = "tendrils", shape = Enum.ParticleEmitterShape.Box, lifetime = nr(0.12, 0.18),
			size = Fx.seq({ { 0, 0 }, { 0.15, 7.5 }, { 1, 8.5 } }), color = Fx.cseq({ { 0, EMBER }, { 0.4, CRIM }, { 1, DCRIM } }),
			emit = 0.35, bright = 2, transparency = Fx.seq({ { 0, 0.1 }, { 1, 1 } }), rotSpeed = nr(-120, 120), z = 0.4 })
		tendHot.Rate = 8
		table.insert(live, { tendHot, 0.15 })
		Layer._sky.emitters = { smoke, tend, tendHot }
		Fx.run(dur, function(a)
			if p.Parent == nil then return true end
			local k = 1 - 0.58 * Fx.outCubic(a / dur)
			p.Size = v(24 * k, 9, 24 * k)
		end)
	end
	-- lightning in the cloud: branching crimson bolts at uneven times, each with a crimson light blink
	if on("bolts") then
		for i, t in { 0.1, 0.24, 0.37, 0.45, 0.58 } do
			task.delay(t, function()
				if p.Parent == nil then return end
				local a = K + v(rng:NextNumber(-8, 8), rng:NextNumber(-2, 3), rng:NextNumber(-8, 8))
				local b = a + perp(Vector3.yAxis) * rng:NextNumber(9, 15) + v(0, rng:NextNumber(-5, -1), 0)
				branching(a, b, { pal = if i % 2 == 0 then CR_MAIN else CR_DEEP, life = 0.11, w0 = 0.4, points = 10, amp = 0.16 }, 2)
				light((a + b) / 2, 2, 34, 0.09, CRIM)
			end)
		end
	end
end

-- ------------------------------------------------------------------ 2. the column on the trajectory
-- getSun() -> the falling sun's position (nil once gone); dur = pillar start -> contact; fallAt = seconds from the
-- pillar start to the start of the fall (the strands strike from the sky end into the waiting sun first)
function Layer.pillar(A: Vector3, G: Vector3, getSun, dur: number, fallAt: number, R: number?)
	local Fx = Layer.Fx
	local P = path(A, G)
	local S, down = P.S, P.down
	R = R or 5.2
	local base = anchor(CFrame.new(S), "DescentPillar")
	local strands = {}
	local function att()
		local a = Instance.new("Attachment")
		a.Parent = base
		return a
	end
	-- offsets perpendicular to the path: small at the sky end, wide at the sun (the column tapers upward)
	local function offset(r)
		return perp(down) * r
	end
	local function strand(spec)
		local a0, a1 = att(), att()
		local bm = Instance.new("Beam")
		-- the texture's dense head (fire_whip_torn's solid end fills its width) sits at the SUN end (Attachment0 = a1,
		-- hidden in the sun's own fire), its torn tail runs up to the sky end: no straight edges at the top
		bm.Attachment0, bm.Attachment1 = a1, a0
		if spec.sprite then
			bm.TextureContent = Layer.Sprites.get("descent_" .. spec.sprite, "ink", "ramp")
		end
		bm.TextureMode = Enum.TextureMode.Stretch
		bm.TextureLength = 1
		bm.TextureSpeed = spec.speed or 0
		bm.LightEmission, bm.LightInfluence, bm.Brightness = spec.emit or 0, 0, spec.bright or 1
		bm.Color = spec.color
		bm.FaceCamera = true
		bm.Segments = 16
		bm.ZOffset = spec.z or 0
		bm.Width0, bm.Width1 = spec.w1, spec.w0   -- Width0 = sun end (wide), Width1 = sky end (thin)
		bm.CurveSize0, bm.CurveSize1 = 0, 0
		bm.Transparency = NumberSequence.new(1)
		bm.Parent = base
		stats.beams += 1
		local s = { bm = bm, a0 = a0, a1 = a1, o0 = spec.o0, o1 = spec.o1, holes = spec.holes or 4, w0 = spec.w0,
			w1 = spec.w1, phase = rng:NextNumber(0, 10), flick = spec.flick, curve = rng:NextNumber(-1, 1), lag = spec.lag or 0 }
		table.insert(strands, s)
		return s
	end
	if on("pillar") then
		-- the body: 5 torn strands, each a crimson seam over a much wider black twin; widths in studs scaled to the
		-- sun's radius so the column has real thickness at gameplay distance; 3 bare black wisps around them
		for i = 1, 7 do
			local tex = "fire_whip_torn"   -- torn edges along the length (smoke_trail fills its width: straight edges)
			local o0, o1 = offset(rng:NextNumber(0.5, 2.2)), offset(R * rng:NextNumber(0.45, 1.25))
			local w0, w1 = rng:NextNumber(1.0, 1.8), R * rng:NextNumber(0.5, 0.72)
			local sp = rng:NextNumber(3, 5)
			local tw = strand({ sprite = tex, w0 = w0 * 1.5, w1 = w1 * 1.3, speed = sp, o0 = o0, o1 = o1,
				color = Fx.cseq({ { 0, SOOT }, { 0.3, INK }, { 1, INK } }), z = 0.3, holes = 4 })
			local seam = strand({ sprite = tex, w0 = w0 * 0.75, w1 = w1 * 0.7, speed = sp, emit = 0.3, bright = 2.2,
				o0 = o0, o1 = o1, color = Fx.cseq({ { 0, EMBER }, { 0.15, CRIM }, { 0.6, CRIM }, { 1, DCRIM } }), z = 0.45, holes = 4 })
			seam.twin = tw
			tw.isTwin = true
		end
		for _ = 1, 4 do
			strand({ sprite = "fire_whip_torn", w0 = rng:NextNumber(1.2, 2), w1 = R * rng:NextNumber(0.5, 0.8),
				speed = rng:NextNumber(2, 3.5), o0 = offset(rng:NextNumber(1, 3)), o1 = offset(R * rng:NextNumber(0.9, 1.5)),
				color = Fx.cseq({ { 0, SOOT }, { 1, INK } }), z = 0.2, holes = 3, lag = rng:NextNumber(0.03, 0.08) })
		end
	end
	-- the dark wake: ink smoke shed along the column, left on the path as the sun passes (the column's volume)
	local span = anchor(CFrame.new(S), "DescentSpan")
	local wake
	if on("pillar") then
		wake = iemitter(span, { sprite = "dark_smoke_sheet", ramp = "smoke", shape = Enum.ParticleEmitterShape.Box,
			shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lifetime = nr(0.3, 0.45), speed = nr(0.2, 1),
			size = Fx.seq({ { 0, R * 0.6 }, { 0.5, R * 1.05 }, { 1, R * 0.8 } }), rotSpeed = nr(-50, 50),
			color = Fx.cseq({ { 0, DCRIM }, { 0.2, SOOT }, { 1, INK } }),
			transparency = Fx.seq({ { 0, 1 }, { 0.12, 0.2 }, { 0.75, 0.45 }, { 1, 1 } }), z = -1.2 })
		wake.Rate = 0
		table.insert(live, { wake, 0.38 })
		-- (v2 dev note: torn-stroke particles along the path were tried and dropped: a strip sprite squeezed into a
		-- square particle keeps its solid head against the particle's edge, and VelocityParallel lined those edges up
		-- into one long straight edge down the column)
	end
	-- the landing point answers: a crimson crackle mark spreading on the ground under the column
	if on("bolts") then
		local g = anchor(CFrame.new(G + v(0, 0.12, 0)), "DescentMark")
		local a = Instance.new("Attachment")
		a.Parent = g
		demitter(a, { sprite = "crackle", lifetime = nr(dur + 0.04), orient = Enum.ParticleOrientation.VelocityPerpendicular,
			speed = nr(0.01), size = Fx.seq({ { 0, 3 }, { 0.8, 14 }, { 1, 15 } }),
			color = Fx.cseq({ { 0, DCRIM }, { 0.7, CRIM }, { 1, EMBER } }), emit = 0.5, bright = 1.3,
			transparency = Fx.seq({ { 0, 0.75 }, { 0.6, 0.35 }, { 0.92, 0.2 }, { 1, 1 } }), rotation = nr(0, 360) }):Emit(1)
		stats.bursts += 1
		task.delay(dur + 0.1, function() g:Destroy() end)
	end
	local function holes(s, age)
		-- negative space: each strand is torn into 3-4 opaque pieces (about 60 % of its length) that slide down the
		-- path and re-tear every few frames; each piece fades in/out over its own ends (tapered, never a cut edge)
		local seed = math.floor(age * 20 + s.phase * 13)
		local r = Random.new(seed * 7919 + s.holes)
		local kp = { NumberSequenceKeypoint.new(0, 1) }
		local u = r:NextNumber(0.0, 0.06)
		local n = 0
		while u < 0.9 and n < math.min(s.holes, 4) do   -- NumberSequence: 20 keypoints at most
			local len = r:NextNumber(0.14, 0.3)
			local b = math.min(0.985, u + len)
			local e = (b - u) * 0.38   -- long soft ends: every piece tapers in and out
			local tv = 0
			if s.flick and r:NextNumber() < 0.3 then tv = 1 end
			table.insert(kp, NumberSequenceKeypoint.new(u + 0.001, 1))
			table.insert(kp, NumberSequenceKeypoint.new(u + e, tv))
			table.insert(kp, NumberSequenceKeypoint.new(b - e, tv))
			table.insert(kp, NumberSequenceKeypoint.new(b, 1))
			n += 1
			u = b + r:NextNumber(0.03, 0.1)
		end
		table.insert(kp, NumberSequenceKeypoint.new(1, 1))
		return NumberSequence.new(kp)
	end
	local st = { side = perp(down), base = base, strands = strands, span = span, wake = wake, P = P, R = R, top = S, tip = A,
		collapsing = false }
	Layer._pillar = st
	local lastSun = A
	local lastHoles = -1
	local nextBolt = fallAt * 0.5
	local reach = 0
	Fx.run(dur + 0.3, function(age)
		if base.Parent == nil then return true end
		if st.collapsing then return end
		local sun = getSun() or lastSun
		lastSun = sun
		-- the strands strike from the sky end into the sun in the first 0.1 s, then their lower end rides the sun
		reach = math.max(reach, Fx.outCubic(math.clamp(age / 0.1, 0, 1)))
		local tip = S:Lerp(sun - down * R * 1.0, reach)   -- strands end at the sun's back rim (the sun stays clear)
		st.tip = tip
		local frame = math.floor(age * 60)
		local axis = tip - S
		local side = st.side
		for _, s in strands do
			if not s.isTwin then
				local lagTip = if s.lag > 0 then S:Lerp(tip, math.clamp(reach - s.lag, 0, 1)) else tip
				local wob = math.noise(age * 2.5, s.phase) * 1.2
				s.a0.WorldPosition = S + s.o0 + side * wob * 0.3
				s.a1.WorldPosition = lagTip + s.o1
				-- each strand is one Bezier ON the trajectory: it leaves the sky end straight down (sky end axis up),
				-- bends into the path and reaches the sun along it (sun end axis pointing back up the path), so the
				-- column is the meteor's own track tied to a root in the sky above where it started
				s.a1.Axis = -down
				s.a0.Axis = Vector3.yAxis
				local run = (lagTip - A):Dot(down)
				s.bm.CurveSize0 = math.max(0.5, run * 0.75 + R * 0.6) + math.noise(age * 3, s.phase) * 1.5
				s.bm.CurveSize1 = (S.Y - A.Y) * 0.6 + s.curve * 2 + math.noise(age * 3, s.phase + 5) * 1.5
				if frame ~= lastHoles then s.bm.Transparency = holes(s, age) end
				if s.twin then
					local t = s.twin
					t.a0.WorldPosition, t.a1.WorldPosition = s.a0.WorldPosition, s.a1.WorldPosition
					t.a0.Axis, t.a1.Axis = s.a0.Axis, s.a1.Axis
					t.bm.CurveSize0, t.bm.CurveSize1 = s.bm.CurveSize0, s.bm.CurveSize1
					t.bm.Transparency = s.bm.Transparency
				end
			end
		end
		lastHoles = frame
		-- the wake box spans the track already travelled (A -> the sun), shedding while the sun moves
		if wake and axis.Magnitude > 1 and (tip - A).Magnitude > 1 then
			local lo = A
			span.CFrame = CFrame.lookAt((lo + tip) / 2, tip) * CFrame.Angles(math.pi / 2, 0, 0)
			span.Size = v(R * 0.9, (tip - lo).Magnitude, R * 0.9)
			wake.Rate = if age >= fallAt then 60 else 0
		end
		-- lightning crawling down the column into the sun (thick, branching, graded), at uneven gaps
		if on("bolts") and age >= nextBolt and axis.Magnitude > 4 then
			nextBolt = age + rng:NextNumber(0.06, 0.11)
			-- alternate: down the sky root into the start of the track, and along the track into the sun
			local from, to
			if rng:NextNumber() < 0.45 then
				from, to = S + perp(Vector3.yAxis) * rng:NextNumber(0, 2), A:Lerp(tip, rng:NextNumber(0, 0.3))
			else
				from, to = S:Lerp(A, rng:NextNumber(0.4, 1)), tip
			end
			branching(from, to + perp(down) * rng:NextNumber(0, R * 0.4),
				{ pal = CR_MAIN, forkPal = CR_DEEP, life = 0.12, w0 = 0.38, w1 = 0.14, points = 14, amp = 0.1 }, rng:NextInteger(2, 4))
		end
	end)
	-- the leaders: the sun tied to the landing point (the last one with a brief white-hot core, ~3 frames)
	if on("bolts") then
		task.delay(fallAt + (dur - fallAt) * 0.3, function()
			local s = getSun()
			if s and base.Parent then
				branching(s, G + v(0, 0.3, 0), { pal = CR_DEEP, life = 0.1, w0 = 0.5, w1 = 0.2, points = 16, amp = 0.08 }, 3)
			end
		end)
		task.delay(fallAt + (dur - fallAt) * 0.78, function()
			local s = getSun()
			if s and base.Parent then
				branching(s, G + v(0, 0.3, 0), { pal = CR_WHITE, forkPal = CR_MAIN, life = 0.05, w0 = 0.55, w1 = 0.22,
					points = 14, amp = 0.07, emit = 0.5, bright = 2.2 }, 3)
			end
		end)
	end
end

-- ------------------------------------------------------------------ 3. collapse into the landing point + discharge
-- called collapseLead seconds before contact: the column's sky end rushes down the path into G (outExpo), widths to
-- 0, the gathering is pulled after it, and every emitter is cleared; then a brief outward crimson discharge on the
-- ground (no light of its own: the Eclipse impact keeps the light and the white). Nothing of the layer survives
-- contact + 0.35 s.
function Layer.collapse(A: Vector3, G: Vector3)
	local Fx = Layer.Fx
	local st = Layer._pillar
	local life = 0.18   -- from contact - 0.12 to contact + 0.06: the sky end lands on G just after the contact frame
	if st then
		st.collapsing = true
		if st.wake then
			st.wake.Rate = 0
			fadeOut(st.wake, life * 0.8)
		end
		local from0, from1 = {}, {}
		local c0, c1 = {}, {}
		for i, s in st.strands do
			from0[i], from1[i] = s.a0.WorldPosition, s.a1.WorldPosition
			c0[i], c1[i] = s.bm.CurveSize0, s.bm.CurveSize1
		end
		Fx.run(life, function(age)
			if st.base.Parent == nil then return true end
			local k = Fx.outExpo(age / life)
			local k1 = Fx.outCubic(age / life)
			for i, s in st.strands do
				s.a0.WorldPosition = from0[i]:Lerp(G + s.o1 * 0.15, k)
				s.a1.WorldPosition = from1[i]:Lerp(G + v(0, 0.3, 0), k1)
				s.bm.CurveSize0, s.bm.CurveSize1 = c0[i] * (1 - k1), c1[i] * (1 - k)
				s.bm.Width1 = s.w0 * (1 - k * 0.85)
				s.bm.Width0 = s.w1 * (1 - k1 * 0.9)
			end
		end, function()
			if st.wake then st.wake:Clear() end
			st.base:Destroy()
			st.span:Destroy()
		end)
		Layer._pillar = nil
	end
	local sky = Layer._sky
	if sky then
		for _, e in sky.emitters do
			e.Rate = 0
			fadeOut(e, life * 0.8)
		end
		local p = sky.part
		local c0 = p.CFrame
		Fx.run(life, function(age)
			if p.Parent == nil then return true end
			local k = Fx.outExpo(age / life)
			p.CFrame = c0.Rotation + c0.Position:Lerp(G + v(0, 1, 0), k)
			p.Size = v(10 * (1 - k) + 0.5, 8 * (1 - k) + 0.5, 10 * (1 - k) + 0.5)
		end, function()
			for _, e in sky.emitters do e:Clear() end
			p:Destroy()
		end)
		Layer._sky = nil
	end
	if on("collapse") then
		local lead = Layer.T.collapseLead
		-- the column is pulled into the landing point: thick crimson bolts from the column's sky root and upper
		-- track down into G, one after another, as the strands sweep down (they read over the sun's own trail fire)
		local P = path(A, G)
		for i, t in { 0.0, 0.035, 0.075 } do
			task.delay(t, function()
				local from = P.S:Lerp(P.A, (i - 1) * 0.35) + perp(Vector3.yAxis) * rng:NextNumber(0, 2)
				branching(from, G + v(0, 0.4, 0) + perp(Vector3.yAxis) * rng:NextNumber(0, 1.5),
					{ pal = CR_MAIN, forkPal = CR_DEEP, life = 0.09, w0 = 0.5, w1 = 0.18, points = 16, amp = 0.08 }, 3)
			end)
		end
		-- the brief outward discharge (after the contact frame): thick crimson bolts running out along the ground
		for i = 1, 7 do
			task.delay(lead + 0.03 + (i - 1) * 0.014 + rng:NextNumber(0, 0.02), function()
				local a = rng:NextNumber(0, math.pi * 2)
				local dir = v(math.cos(a), 0, math.sin(a))
				local p0 = G + v(0, 0.5, 0) + dir * rng:NextNumber(1.5, 3)
				local p1 = p0 + dir * rng:NextNumber(13, 21) + v(0, rng:NextNumber(-0.2, 1.2), 0)
				branching(p0, p1, { pal = CR_MAIN, forkPal = CR_DEEP, life = 0.17, w0 = 0.4, w1 = 0.12, points = 10,
					amp = 0.2, art = false, twin = 1.5 }, 2)
			end)
		end
		-- the crackle mark flashes outward once (bundled crackle art on the ground)
		task.delay(lead + 0.03, function()
			local g = anchor(CFrame.new(G + v(0, 0.15, 0)), "DescentDischarge")
			local a = Instance.new("Attachment")
			a.Parent = g
			demitter(a, { sprite = "crackle", lifetime = nr(0.24), orient = Enum.ParticleOrientation.VelocityPerpendicular,
				speed = nr(0.01), size = Fx.seq({ { 0, 6 }, { 0.35, 26 }, { 1, 30 } }),
				color = Fx.cseq({ { 0, EMBER }, { 0.3, CRIM }, { 1, DCRIM } }), emit = 0.5, bright = 1.6,
				transparency = Fx.seq({ { 0, 0.1 }, { 0.5, 0.35 }, { 1, 1 } }), rotation = nr(0, 360) }):Emit(1)
			stats.bursts += 1
			task.delay(0.28, function() g:Destroy() end)
		end)
	end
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
end

return Layer
