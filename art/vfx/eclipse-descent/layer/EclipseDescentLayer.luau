--!nocheck
-- EclipseDescentLayer (ours, 2026-12-13; NOT part of the vfx-designer package). A separate, reversible layer over the
-- UNMODIFIED Eclipse V: the eclipsed sun tears down through a column of its own darkness.
--   sky      over the landing point: dark gathering, torn black/crimson strokes, brief crackle flashes
--   pillar   torn strands from the sky point to the falling sun (tied to it, ending on the landing point), crimson /
--            ember lightning crawling and branching through it (native Fx.crackle + bundled bolt art)
--   collapse at contact the column is swallowed into the landing point; a short outward discharge
-- It only ADDS instances (in workspace.CrimsonFx); it never calls or changes Eclipse.impact / aftershock / cool,
-- never touches the sun, and does nothing when ReplicatedStorage.EclipseDescent.Enabled is false.
-- Reused native functions: Fx.crackle (lightning), Fx.run, Fx.anchor, Fx.seq/cseq, Eclipse.emitter (ink sprites),
-- Sprites.get / Sprites.layout (bundled library art imported by scripts/sprites.py under SpriteDataLibDescent).

local Layer = {}

local rng = Random.new()
local v = Vector3.new
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local function nr(a, b) return NumberRange.new(a, b or a) end

-- Dark Fire palette (primary): soot black, dark crimson, crimson, ember; white-hot only for a frame or two
local INK = rgb(6, 4, 4)
local DCRIM = rgb(64, 8, 12)
local CRIM = rgb(176, 22, 32)
local EMBER = rgb(255, 98, 42)
local HOT = rgb(255, 178, 128)
local WHITEHOT = rgb(255, 236, 214)
Layer.PAL = { INK = INK, DCRIM = DCRIM, CRIM = CRIM, EMBER = EMBER, HOT = HOT }

-- Fx.crackle palettes (core -> hot along each bolt)
local CR_EMBER = { core = HOT, hot = CRIM }
local CR_DARK = { core = EMBER, hot = DCRIM }
local CR_WHITE = { core = WHITEHOT, hot = EMBER }

-- the beats, seconds from the V cue (KitEclipse T: eclipse 1.45, hold 1.95, fall 2.05, hit 2.35)
Layer.T = { sky = 1.42, skyEnd = 2.08, pillar = 1.95, fall = 2.05, hit = 2.35 }
Layer.H = 24          -- sky point height over the landing point (the sun is born 18 over the caster)

-- counters for the perf log (what this layer made)
local stats = { emitters = 0, beams = 0, lights = 0, crackles = 0, bursts = 0, parts = 0, peakLive = 0 }
Layer.stats = stats
local live = {}       -- {emitter, rate fn} for the live-particle estimate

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
	return Layer.Fx.anchor(cf, name or "Descent")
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
local function crackle(p0, p1, o)
	stats.crackles += 1
	Layer.Fx.crackle(p0, p1, o)
end
-- a random unit vector roughly perpendicular to d
local function perp(d)
	local s = d:Cross(Vector3.yAxis)
	if s.Magnitude < 1e-3 then s = d:Cross(Vector3.xAxis) end
	s = s.Unit
	local u = d:Cross(s).Unit
	local a = rng:NextNumber(0, math.pi * 2)
	return s * math.cos(a) + u * math.sin(a)
end
-- a branching bolt: a main crackle and 1-2 forks off it (each fork a shorter native crackle)
local function forked(p0, p1, o, forks)
	crackle(p0, p1, o)
	local d = p1 - p0
	for _ = 1, forks or 1 do
		local u = rng:NextNumber(0.3, 0.75)
		local a = p0 + d * u
		local b = a + (d.Unit * rng:NextNumber(0.2, 0.5) + perp(d) * rng:NextNumber(0.5, 0.9)).Unit * d.Magnitude * rng:NextNumber(0.25, 0.45)
		task.delay(rng:NextNumber(0, 0.02), crackle, a, b,
			{ pal = o.pal, life = (o.life or 0.12) * 0.8, width = (o.width or 0.2) * 0.7, points = 5, amp = 0.3 })
	end
end

-- ------------------------------------------------------------------ 1. sky activation over the landing point
function Layer.sky(K: Vector3, dur: number)
	local Fx = Layer.Fx
	-- the dark gathering: ink smoke drawn in from a wide ring round the sky point (not a wall: thin, see-through edges)
	local p = anchor(CFrame.new(K), "DescentSky")
	p.Size = v(20, 6, 20)
	if on("sky") then
		local smoke = iemitter(p, { sprite = "dark_smoke_sheet", ramp = "smoke", shape = Enum.ParticleEmitterShape.Box,
			shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lifetime = nr(0.6, 0.9), speed = nr(0.5, 2),
			size = Fx.seq({ { 0, 2 }, { 0.4, 3.8 }, { 1, 1.8 } }), rotSpeed = nr(-60, 60),
			color = Fx.cseq({ { 0, DCRIM }, { 0.25, rgb(20, 6, 7) }, { 1, INK } }),
			transparency = Fx.seq({ { 0, 1 }, { 0.2, 0.5 }, { 0.7, 0.65 }, { 1, 1 } }), z = -1 })
		smoke.Rate = 18
		table.insert(live, { smoke, 0.75 })
		-- tendrils curling in toward the middle (ink with a crimson twin a frame behind)
		local tend = demitter(p, { sprite = "tendrils", shape = Enum.ParticleEmitterShape.Box, lifetime = nr(0.22, 0.32),
			size = Fx.seq({ { 0, 0 }, { 0.15, 5.5 }, { 1, 6.5 } }), color = ColorSequence.new(INK),
			transparency = Fx.seq({ { 0, 0.3 }, { 0.6, 0.45 }, { 1, 1 } }), rotation = nr(0, 360), rotSpeed = nr(-90, 90), z = 0.2 })
		tend.Rate = 9
		table.insert(live, { tend, 0.27 })
		local tendHot = demitter(p, { sprite = "tendrils", shape = Enum.ParticleEmitterShape.Box, lifetime = nr(0.12, 0.18),
			size = Fx.seq({ { 0, 0 }, { 0.15, 6 }, { 1, 7 } }), color = Fx.cseq({ { 0, EMBER }, { 0.4, CRIM }, { 1, DCRIM } }),
			emit = 0.4, bright = 2.2, transparency = Fx.seq({ { 0, 0.2 }, { 1, 1 } }), rotSpeed = nr(-120, 120), z = 0.4 })
		tendHot.Rate = 6
		table.insert(live, { tendHot, 0.15 })
		-- the gathering contracts toward the sky point as the fall nears
		Fx.run(dur, function(a)
			local k = 1 - 0.55 * Fx.outCubic(a / dur)
			p.Size = v(20 * k, 6, 20 * k)
		end, function()
			smoke.Rate, tend.Rate, tendHot.Rate = 0, 0, 0
			task.delay(1.2, function() p:Destroy() end)
		end)
		-- torn black/crimson strokes snapping round the sky point at uneven times (camera-facing, tilted)
		for _, t in { 0.06, 0.17, 0.33, 0.41, 0.53, 0.6 } do
			task.delay(t, function()
				local cam = workspace.CurrentCamera
				local c = K + v(rng:NextNumber(-6, 6), rng:NextNumber(-2.5, 2.5), rng:NextNumber(-6, 6))
				local face = CFrame.lookAt(c, cam.CFrame.Position) * CFrame.Angles(math.pi / 2, 0, 0)
				local cf = face * CFrame.Angles(rng:NextNumber(-0.9, 0.9), 0, rng:NextNumber(-0.9, 0.9))
				local h = anchor(cf, "DescentStroke")
				local a = Instance.new("Attachment")
				a.Parent = h
				local size = rng:NextNumber(7, 11)
				local spin = (if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(300, 480)
				local rot = rng:NextNumber(0, 360)
				iemitter(a, { sprite = "fire_slashes_thin", speed = nr(0.01), lifetime = nr(0.2),
					orient = Enum.ParticleOrientation.VelocityPerpendicular, size = Layer.Eclipse.snapSize(size, 0.14),
					color = ColorSequence.new(INK), rotation = nr(rot), rotSpeed = nr(spin), z = 1.6,
					transparency = Fx.seq({ { 0, 0 }, { 0.5, 0.05 }, { 1, 1 } }) }):Emit(1)
				iemitter(a, { sprite = "fire_slashes_thin", speed = nr(0.01), lifetime = nr(0.15),
					orient = Enum.ParticleOrientation.VelocityPerpendicular, size = Layer.Eclipse.snapSize(size * 0.82, 0.14),
					color = Fx.cseq({ { 0, EMBER }, { 0.3, CRIM }, { 1, DCRIM } }), emit = 0.3, bright = 3,
					rotation = nr(rot + 6), rotSpeed = nr(spin), z = 1.8 }):Emit(1)
				stats.bursts += 2
				task.delay(0.6, function() h:Destroy() end)
			end)
		end
	end
	-- brief flashes: short branching crackles inside the cloud, one crimson light blink each (uneven gaps)
	if on("bolts") then
		for i, t in { 0.12, 0.29, 0.36, 0.51, 0.59 } do
			task.delay(t, function()
				local a = K + v(rng:NextNumber(-7, 7), rng:NextNumber(-2, 2), rng:NextNumber(-7, 7))
				local b = a + perp(Vector3.yAxis) * rng:NextNumber(6, 10) + v(0, rng:NextNumber(-3, 1), 0)
				forked(a, b, { pal = if i == 4 then CR_EMBER else CR_DARK, life = 0.1, width = 0.22, points = 7, amp = 0.28 }, 1)
				light((a + b) / 2, 1.6, 22, 0.08, CRIM)
			end)
		end
	end
end

-- ------------------------------------------------------------------ 2. the pillar: tied to the sky point and the sun
-- getSun() -> the falling sun's position (or nil once it is gone); G = the landing point; dur = the fall time
function Layer.pillar(K: Vector3, G: Vector3, getSun, dur: number)
	local Fx = Layer.Fx
	local base = anchor(CFrame.new(K), "DescentPillar")
	local top = {}
	local bot = {}
	local strands = {}
	local reach = 0   -- 0..1: the strands strike down from the sky point into the sun in the first frames
	local function attach(name, off)
		local a = Instance.new("Attachment")
		a.Name = name
		a.Parent = base
		return a, off
	end
	local function strand(spec)
		local a0, o0 = attach("T", v(rng:NextNumber(-1.6, 1.6), rng:NextNumber(-1, 1), rng:NextNumber(-1.6, 1.6)))
		local a1, o1 = attach("B", v(rng:NextNumber(-3.4, 3.4), rng:NextNumber(-0.6, 0.6), rng:NextNumber(-3.4, 3.4)))
		local bm = Instance.new("Beam")
		bm.Attachment0, bm.Attachment1 = a0, a1
		if spec.sprite then
			local content = Layer.Sprites.get("descent_" .. spec.sprite, "ink", "ramp")
			bm.TextureContent = content
		end
		bm.TextureMode = Enum.TextureMode.Stretch
		bm.TextureLength = 1
		bm.TextureSpeed = spec.speed or 0
		bm.LightEmission, bm.LightInfluence, bm.Brightness = spec.emit or 0, 0, spec.bright or 1
		bm.Color = spec.color
		bm.FaceCamera = true
		bm.Segments = 12
		bm.ZOffset = spec.z or 0
		bm.Width0, bm.Width1 = spec.w0, spec.w1
		bm.CurveSize0 = rng:NextNumber(-3, 3)
		bm.CurveSize1 = rng:NextNumber(-2, 2)
		bm.Transparency = NumberSequence.new(1)
		bm.Parent = base
		stats.beams += 1
		local s = { bm = bm, a0 = a0, a1 = a1, o0 = o0, o1 = o1, k = spec.k or 1, holes = spec.holes or 3,
			w0 = spec.w0, w1 = spec.w1, phase = rng:NextNumber(0, 10), flick = spec.flick }
		table.insert(strands, s)
		return s
	end
	if on("pillar") then
		-- the column's body: torn strands, each a crimson/ember seam over a wider black twin (the ink edge reads on any
		-- sky: Eclipse's recipe of a black twin behind each bright stroke), dark at the sky end, hotter toward the sun
		for i = 1, 4 do
			local w0, w1 = rng:NextNumber(1.0, 1.6), rng:NextNumber(3.2, 4.6)
			local tex = if i % 2 == 0 then "fire_whip_torn" else "smoke_trail"
			local sp = -rng:NextNumber(2.5, 4)
			local tw = strand({ sprite = tex, w0 = w0 * 1.6, w1 = w1 * 1.45, speed = sp,
				color = Fx.cseq({ { 0, INK }, { 1, rgb(18, 5, 6) } }), z = -0.5, holes = 4, k = 0.92 })
			local seam = strand({ sprite = tex, w0 = w0, w1 = w1, speed = sp, emit = 0.25, bright = 2.4,
				color = Fx.cseq({ { 0, DCRIM }, { 0.45, CRIM }, { 1, EMBER } }), z = 0.1, holes = 4, k = 0.95 })
			seam.twin = tw
			tw.o0, tw.o1 = seam.o0, seam.o1
			tw.isTwin = true
		end
	end
	if on("bolts") then
		-- lightning strands crawling down the column (bundled beam_lightning, crimson -> ember, additive, flickering)
		for _ = 1, 2 do
			strand({ sprite = "beam_lightning", w0 = 0.9, w1 = 1.6, speed = -9, emit = 1, bright = 1.8,
				color = Fx.cseq({ { 0, CRIM }, { 0.7, EMBER }, { 1, HOT } }), z = 0.6, holes = 5, k = 1, flick = true })
		end
	end
	-- bolt sprites flashing along the column (bundled bolts / bolt_forks on a box spanning it)
	local span = anchor(CFrame.new(K), "DescentSpan")
	local boltE, forkE
	if on("bolts") then
		boltE = demitter(span, { sprite = "bolts", shape = Enum.ParticleEmitterShape.Box, lifetime = nr(0.05, 0.09),
			size = Fx.seq({ { 0, 5 }, { 1, 6.5 } }), color = Fx.cseq({ { 0, HOT }, { 0.3, CRIM }, { 1, DCRIM } }),
			emit = 1, bright = 1.6, rotation = nr(-40, 40), z = 0.8 })
		forkE = demitter(span, { sprite = "bolt_forks", shape = Enum.ParticleEmitterShape.Box, lifetime = nr(0.05, 0.1),
			size = Fx.seq({ { 0, 2.5 }, { 1, 3.5 } }), color = Fx.cseq({ { 0, EMBER }, { 0.5, CRIM }, { 1, DCRIM } }),
			emit = 1, bright = 1.6, rotation = nr(0, 360), z = 0.9 })
		boltE.Rate, forkE.Rate = 26, 60
		table.insert(live, { boltE, 0.07 })
		table.insert(live, { forkE, 0.075 })
	end
	-- the landing point answers: a crackle mark spreading on the ground under the column
	if on("bolts") then
		local g = anchor(CFrame.new(G + v(0, 0.12, 0)), "DescentMark")
		local a = Instance.new("Attachment")
		a.Parent = g
		demitter(a, { sprite = "crackle", lifetime = nr(dur + 0.08), orient = Enum.ParticleOrientation.VelocityPerpendicular,
			speed = nr(0.01), size = Fx.seq({ { 0, 3 }, { 0.8, 13 }, { 1, 14 } }),
			color = Fx.cseq({ { 0, DCRIM }, { 0.7, CRIM }, { 1, EMBER } }), emit = 0.6, bright = 1.4,
			transparency = Fx.seq({ { 0, 0.7 }, { 0.6, 0.35 }, { 0.92, 0.2 }, { 1, 1 } }), rotation = nr(0, 360) }):Emit(1)
		stats.bursts += 1
		task.delay(dur + 0.3, function() g:Destroy() end)
	end
	local lastHoles = -1
	local function holes(s, age)
		-- negative space: each strand is torn into 3-5 pieces (about half its length drawn) that slide down and
		-- re-tear every few frames; each piece fades in and out over its own ends (tapered, never a cut edge)
		local seed = math.floor(age * 24 + s.phase * 13)
		local r = Random.new(seed * 7919 + s.holes)
		local vis = 1 - s.k
		local kp = { NumberSequenceKeypoint.new(0, 1) }
		local u = r:NextNumber(0.0, 0.08)
		local n = 0
		while u < 0.9 and n < math.min(s.holes, 4) do   -- NumberSequence: 20 keypoints at most
			local len = r:NextNumber(0.1, 0.22)
			local b = math.min(0.985, u + len)
			local e = math.min(0.04, (b - u) * 0.3)
			local tv = vis
			if s.flick and r:NextNumber() < 0.3 then tv = 1 end
			table.insert(kp, NumberSequenceKeypoint.new(u + 0.001, 1))
			table.insert(kp, NumberSequenceKeypoint.new(u + e, tv))
			table.insert(kp, NumberSequenceKeypoint.new(b - e, tv))
			table.insert(kp, NumberSequenceKeypoint.new(b, 1))
			n += 1
			u = b + r:NextNumber(0.03, 0.12)
		end
		table.insert(kp, NumberSequenceKeypoint.new(1, 1))
		return NumberSequence.new(kp)
	end
	Layer._pillar = { base = base, strands = strands, span = span, boltE = boltE, forkE = forkE }
	local lastSun = K
	Layer._lastTether = -1
	local lastBolt = 0
	Fx.run(dur + 0.02, function(age)
		local sun = getSun() or lastSun
		lastSun = sun
		-- the column's front descends from the sky point to the landing point WITH the sun: a short drop to 20 %
		-- during the hold, then the front's height follows the falling sun's height (both arrive at contact)
		local hold = 0.2 * Fx.outCubic(math.clamp(age / 0.1, 0, 1))
		local byHeight = math.clamp((K.Y - sun.Y) / math.max(K.Y - G.Y, 1), 0, 1)
		reach = math.max(reach, hold, if age > 0.1 then byHeight else 0)
		local tip = K:Lerp(G, reach)
		local frame = math.floor(age * 60)
		for _, s in strands do
			s.a0.WorldPosition = K + s.o0
			s.a1.WorldPosition = tip + s.o1
			s.bm.CurveSize0 = s.bm.CurveSize0 * 0.9 + math.noise(age * 3, s.phase) * 3
			if frame ~= lastHoles and not s.isTwin then
				s.bm.Transparency = holes(s, age)
				if s.twin then
					s.twin.bm.Transparency = s.bm.Transparency
					s.twin.a0.WorldPosition, s.twin.a1.WorldPosition = s.a0.WorldPosition, s.a1.WorldPosition
					s.twin.bm.CurveSize0, s.twin.bm.CurveSize1 = s.bm.CurveSize0, s.bm.CurveSize1
				end
			end
		end
		lastHoles = frame
		-- the bolt box spans the column
		local d = tip - K
		if d.Magnitude > 0.5 then
			span.CFrame = CFrame.lookAt((K + tip) / 2, tip) * CFrame.Angles(math.pi / 2, 0, 0)
			span.Size = v(3, d.Magnitude, 3)
		end
		-- branching native crackles along the column and from the sun toward the landing point, at uneven gaps
		if on("bolts") and age > 0.1 and age - (Layer._lastTether or -1) > rng:NextNumber(0.05, 0.09) and (sun - tip).Magnitude > 2 then
			Layer._lastTether = age
			forked(sun, tip + perp(d) * rng:NextNumber(0, 1.5), { pal = CR_EMBER, life = 0.09, width = 0.18, points = 11, amp = 0.14 }, 1)
		end
		if on("bolts") and age - lastBolt > rng:NextNumber(0.035, 0.07) then
			lastBolt = age
			local u = rng:NextNumber(0.15, 0.9)
			local a = K:Lerp(tip, u)
			local b = a + (d.Unit * rng:NextNumber(0.3, 0.7) + perp(d) * rng:NextNumber(0.4, 1)).Unit * rng:NextNumber(4, 8)
			forked(a, b, { pal = CR_EMBER, life = 0.11, width = 0.2, points = 7, amp = 0.3 }, 1)
		end
	end)
	-- the leader: the sun tied to the landing point (two bolts, the last with a brief white-hot core)
	if on("bolts") then
		task.delay(dur * 0.35, function()
			local s = getSun()
			if s then forked(s, G + v(0, 0.3, 0), { pal = CR_DARK, life = 0.09, width = 0.17, points = 15, amp = 0.09 }, 2) end
		end)
		task.delay(dur * 0.82, function()
			local s = getSun()
			if s then forked(s, G + v(0, 0.3, 0), { pal = CR_WHITE, life = 0.05, width = 0.2, points = 14, amp = 0.08 }, 2) end
		end)
	end
end

-- ------------------------------------------------------------------ 3. collapse into the landing point + discharge
function Layer.collapse(K: Vector3, G: Vector3)
	local Fx = Layer.Fx
	local P = Layer._pillar
	if P then
		if P.boltE then P.boltE.Rate = 0 end
		if P.forkE then P.forkE.Rate = 0 end
		local life = 0.14
		local from = {}
		for i, s in P.strands do from[i] = s.a0.WorldPosition end
		Fx.run(life, function(age)
			local k = Fx.outExpo(age / life)
			for i, s in P.strands do
				s.a0.WorldPosition = from[i]:Lerp(G + s.o1 * 0.3, k)
				s.a1.WorldPosition = G + s.o1 * (1 - k)
				s.bm.Width0 = s.w0 * (1 - k * 0.8)
				s.bm.Width1 = s.w1 * (1 - k)
			end
		end, function()
			P.base:Destroy()
			task.delay(0.15, function() P.span:Destroy() end)
		end)
		Layer._pillar = nil
	end
	if on("collapse") then
		-- the brief outward discharge: thin crimson crackles running out along the ground (no light of its own: the
		-- Eclipse impact keeps the light and the white)
		for i = 1, 6 do
			task.delay(0.02 + (i - 1) * 0.012 + rng:NextNumber(0, 0.02), function()
				local a = rng:NextNumber(0, math.pi * 2)
				local dir = v(math.cos(a), 0, math.sin(a))
				local p0 = G + v(0, 0.4, 0) + dir * rng:NextNumber(1.5, 3)
				local p1 = p0 + dir * rng:NextNumber(8, 13) + v(0, rng:NextNumber(-0.2, 1.5), 0)
				forked(p0, p1, { pal = CR_DARK, life = 0.13, width = 0.22, points = 8, amp = 0.22 }, 1)
			end)
		end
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
end

return Layer
