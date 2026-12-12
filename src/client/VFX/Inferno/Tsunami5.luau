--!nocheck
-- Inferno Tsunami V5: the PRIMARY WAVE rebuilt (Orel 2026-12-12: V4 read as a bending sheet with disconnected
-- eruptions, glowing arcs and vertical streaks). One idea: one continuous rolling mass of fire with the C profile of
-- Flow ref 188 (183, 187, 190 supporting), rising out of the ground, curling forward, breaking and collapsing.
--
-- Shape: WaveRig5 from blender-3d-modeler (FM5_Wave, creative-work/fire-mage/3d-fx/v4/calls/w3_cwave.py): 12 life
-- stages, 17 lanes across a 22-stud width, each lane the BACK surface (ground behind -> over the crest -> lip tip) and
-- the INNER surface (front toe -> under the hollow -> lip tip). Side-on cross-section checked against ref 188.
--
-- Look (vfx-designer): the rig is covered by overlapping, NON-camera-facing textured Beams laid flat on its two
-- surfaces (attachment X on the profile's tangent, Y across the width), so the fire IS the wave's surface:
--   body   a dense, darker flame wall on the back (every other lane, wide overlap): continuous density across the width
--   flow   bright flame tongues on every lane of the back, the texture streaming up the back, over the crest and into
--          the lip (deep red at the foot -> amber -> gold crest), each lane at its own speed and offset
--   pocket the inner surface, darker and redder, so the hollow under the lip reads as a hollow
-- No particles as the body, no camera-facing strips, no edge ribbon, no circles.
-- ONE clock: t = 0 is the clip's Hit marker (= the server's Active start). The server strikes each body when the
-- breaking front reaches it: delay = (along - WaveLead) / WaveSpeed (MageKitConfig.Fire.Tsunami). Presentation only.

local Tsunami5 = {}

local RIG = require(script.Parent.WaveRig5)

local v = Vector3.new
local rng = Random.new()
local function rr(a: number, b: number): number
	return a + (b - a) * rng:NextNumber()
end
local function clamp01(x)
	return math.clamp(x, 0, 1)
end
local function smooth(x)
	x = clamp01(x)
	return x * x * (3 - 2 * x)
end
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- ------------------------------------------------------------------ the rig, decoded once
local NS = #RIG.stages
local NL = #RIG.stages[1]
local NH = 16 -- per lane: 1..16 back base -> tip, 17..32 inner base (toe) -> tip
local NP = 2 * NH
local STAGES = table.create(NS)
for k, st in RIG.stages do
	local s = table.create(NL)
	for l, arr in st do
		local pts = table.create(NP)
		for i = 1, NP do
			pts[i] = v(arr[3 * i - 2], arr[3 * i - 1], arr[3 * i]) / 100
		end
		s[l] = pts
	end
	STAGES[k] = s
end
local F = table.create(NL)
for l = 1, NL do
	F[l] = table.create(NP, Vector3.zero)
end
local function sample(x: number)
	local f = clamp01(x) * (NS - 1)
	local k = math.min(math.floor(f), NS - 2)
	local w = smooth(f - k)
	local A, B = STAGES[k + 1], STAGES[k + 2]
	for l = 1, NL do
		local a, b, o = A[l], B[l], F[l]
		for i = 1, NP do
			o[i] = a[i]:Lerp(b[i], w)
		end
	end
end

-- the stations a chain runs through (of 16 per surface): denser at the curl
local SEG = { 1, 3, 5, 7, 9, 11, 13, 14, 15, 16 }
local NSEG = #SEG

-- colour along the profile (u: 0 at the ground .. 1 at the lip tip). Measured off ref 188: saturated orange-gold
-- tongues, deep red at the foot and in the hollow, the brightest gold on the crest and the outer lip
local C_FOOT = rgb(150, 54, 30)
local C_RED = rgb(214, 88, 44)
local C_AMBER = rgb(250, 152, 74)
local C_GOLD = rgb(255, 216, 146)
local function heat(u: number): Color3
	if u < 0.3 then
		return C_FOOT:Lerp(C_RED, u / 0.3)
	elseif u < 0.6 then
		return C_RED:Lerp(C_AMBER, (u - 0.3) / 0.3)
	end
	return C_AMBER:Lerp(C_GOLD, clamp01((u - 0.6) / 0.3))
end
local P_FOOT = rgb(140, 52, 28)
local P_RED = rgb(200, 86, 42)
local P_AMBER = rgb(240, 146, 68)
local function pocket(u: number): Color3
	if u < 0.5 then
		return P_FOOT:Lerp(P_RED, u / 0.5)
	end
	return P_RED:Lerp(P_AMBER, (u - 0.5) / 0.5)
end
local B_DEEP = rgb(118, 42, 22)
local B_RED = rgb(194, 80, 40)
local B_AMB = rgb(230, 130, 62)
local function bodyCol(u: number): Color3
	if u < 0.5 then
		return B_DEEP:Lerp(B_RED, u / 0.5)
	end
	return B_RED:Lerp(B_AMB, (u - 0.5) / 0.5)
end

-- mechanics the look follows (MageKitConfig.Fire.Tsunami; the host may pass its own N)
local LIFE = 1.55 -- rise, curl, break, collapse
local RISE = 0.3 -- out of the ground to a standing wall (life 0 -> 0.27)
local FADE = 0.4 -- after the collapse the sheets burn down
local O0 = 8 -- the rig's origin starts this far ahead of her feet (the back's foot lands just in front of her)
local DRIFT = 13 -- and rolls forward at this speed (the lip runs ahead of it as the wave builds)

function Tsunami5.new(H, ctx)
	local Inferno, Fx, sfx = ctx.Inferno, ctx.Fx, ctx.sfx
	local run, floorY = Fx.run, Fx.floorY
	local seq = Fx.seq
	local streak = Inferno.tex("fire_streak")

	local function setTex(b: Beam, tex)
		if typeof(tex) == "Content" then
			b.TextureContent = tex
		else
			b.Texture = tostring(tex)
		end
	end

	-- a sheet chain: NSEG attachments on one lane's surface, NSEG - 1 flat Beams (width across the wave)
	local function chain(parent: Instance, o)
		local atts, beams = table.create(NSEG), table.create(NSEG - 1)
		for i = 1, NSEG do
			local a = Instance.new("Attachment")
			a.Parent = parent
			atts[i] = a
		end
		for i = 1, NSEG - 1 do
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1 = atts[i], atts[i + 1]
			b.FaceCamera = false
			b.Segments = 12
			b.LightInfluence = 0
			b.LightEmission = o.emit
			b.Brightness = o.bright
			b.ZOffset = o.z
			b.Transparency = NumberSequence.new(1)
			setTex(b, o.tex)
			b.TextureMode = Enum.TextureMode.Wrap
			b.TextureLength = o.texLen
			b.TextureSpeed = o.texSpeed
			b.Parent = parent
			beams[i] = b
		end
		return { atts = atts, beams = beams, w = o.w, alpha = o.alpha, col = o.col, off = o.off or 0 }
	end

	return {
		-- ---------------------------------------------------------------- gather (clip 0.00): her cast, kept from V4
		Windup = {
			function(model)
				if Inferno.on("L5") then
					Inferno.dim(0.5, 1.3, 1.0, 0.4)
				end
				if Inferno.on("L4") then
					local feet = H.feet(model)
					local p = Inferno.holder(CFrame.new(feet + v(0, 0.2, 0)), 1.2, v(6, 0.2, 6))
					local up = Inferno.emitter(p, {
						sprite = "embers",
						shape = Enum.ParticleEmitterShape.Box,
						speed = NumberRange.new(1, 3),
						lifetime = NumberRange.new(0.35, 0.6),
						size = seq({ { 0, 0.12 }, { 0.4, 0.4 }, { 1, 0.08 } }),
						emit = 1,
						bright = 5,
					})
					run(0.6, function(t)
						up.Rate = 80 * clamp01(t / 0.15)
						up.Acceleration = (H.crystal(model) - p.Position).Unit * 22 + v(0, 3, 0)
					end, function()
						up.Rate = 0
					end)
				end
			end,
		},
		Charge = {
			function(model)
				if Inferno.on("L1") then
					Inferno.crystal(H.crystal(model), 1.5)
				end
			end,
		},
		-- ---------------------------------------------------------------- the wave (clip 0.62 = t 0)
		Hit = {
			function(model)
				local f = H.frame(model)
				local feet = H.feet(model)
				local look = v(f.LookVector.X, 0, f.LookVector.Z).Unit
				local gy = floorY(feet + look * 6)
				local base = CFrame.lookAt(v(feet.X, gy, feet.Z), v(feet.X, gy, feet.Z) + look)
				local right = base.RightVector
				if sfx then
					sfx("FM_Tsunami_Rise", feet + look * 6, model)
				end
				-- kit attribute Layer = "wave" shows this primary wave alone (the isolated review take)
				if not (script.Parent:GetAttribute("Layer") == "wave" or Inferno.on("L2", "beams")) then
					return
				end

				-- life on the clock: out of the ground fast, then the curl and the break at the drift's pace
				local function lifeX(t: number): number
					if t < RISE then
						return 0.27 * Fx.outCubic(t / RISE)
					end
					return math.min(0.27 + 0.73 * (t - RISE) / (LIFE - RISE), 1)
				end
				local along = O0
				-- the ends of the wave roll lower and trail behind the centre (a crescent seen from above), so the C
				-- profile shows at both ends from a gameplay camera behind and above the caster
				local laneH, laneLag = table.create(NL), table.create(NL)
				for l = 1, NL do
					local e = math.abs((l - 1) / (NL - 1) * 2 - 1)
					laneH[l] = 1 - 0.3 * e ^ 2.6
					laneLag[l] = 4 * e ^ 2.2
				end
				local function world(p: Vector3, l: number): Vector3
					-- rig: forward = -X, up = +Y, width = Z; base: forward = -Z, right = +X
					local h = laneH[l]
					return base:PointToWorldSpace(v(p.Z, p.Y * h, p.X * (0.7 + 0.3 * h) - along + laneLag[l]))
				end

				local holder = Fx.anchor(CFrame.new(), "TsunamiWave")
				local sheets = {}
				local spacing = 22 / (NL - 1)
				-- body: every other lane, wide overlap, a dark dense wall under the tongues
				for l = 1, NL, 2 do
					local e = math.abs((l - 1) / (NL - 1) * 2 - 1)
					table.insert(sheets, {
						lane = l,
						inner = false,
						c = chain(holder, {
							tex = streak,
							texLen = rr(5.5, 7),
							texSpeed = rr(2.2, 2.8),
							emit = 0.35,
							bright = 1.6,
							z = 0,
							w = spacing * 2.6,
							alpha = 0.78 * (1 - 0.75 * e ^ 4),
							col = bodyCol,
						}),
					})
				end
				-- flow: every lane, bright tongues streaming over the crest
				for l = 1, NL do
					local e = math.abs((l - 1) / (NL - 1) * 2 - 1)
					table.insert(sheets, {
						lane = l,
						inner = false,
						c = chain(holder, {
							tex = streak,
							texLen = rr(4.5, 6.5),
							texSpeed = rr(3.2, 4.4),
							emit = 0.7,
							bright = 2.2,
							z = 0.5,
							w = spacing * 2.2,
							alpha = 0.62 * (1 - 0.8 * e ^ 4),
							col = heat,
						}),
					})
				end
				-- pocket: the inner surface, darker (the hollow under the lip)
				for l = 1, NL, 2 do
					local e = math.abs((l - 1) / (NL - 1) * 2 - 1)
					table.insert(sheets, {
						lane = l,
						inner = true,
						c = chain(holder, {
							tex = streak,
							texLen = rr(4, 5.5),
							texSpeed = rr(1.8, 2.4),
							emit = 0.25,
							bright = 1.3,
							z = -0.3,
							w = spacing * 2.6,
							alpha = 0.7 * (1 - 0.75 * e ^ 4),
							col = pocket,
						}),
					})
				end

				-- slabs: ribbons standing IN the profile plane (width along the profile's normal, into the body), so the
				-- C reads as a filled mass side-on, where the surface sheets are edge-on. Back slabs are thick at the foot
				-- and thin at the lip (the hollow stays open); inner slabs line the pocket
				for l = 1, NL, 2 do
					local e = math.abs((l - 1) / (NL - 1) * 2 - 1)
					table.insert(sheets, {
						lane = l,
						inner = false,
						slab = function(u)
							return 6.5 - 4.6 * u ^ 1.2
						end,
						c = chain(holder, {
							tex = streak,
							texLen = rr(5, 6.5),
							texSpeed = rr(2.8, 3.6),
							emit = 0.55,
							bright = 1.9,
							z = 0.2,
							w = 1,
							alpha = 0.5 * (1 - 0.6 * e ^ 4),
							col = heat,
						}),
					})
					table.insert(sheets, {
						lane = l,
						inner = true,
						slab = function(u)
							return 4.2 - 2.4 * u
						end,
						c = chain(holder, {
							tex = streak,
							texLen = rr(4, 5.5),
							texSpeed = rr(2.2, 3),
							emit = 0.55,
							bright = 1.9,
							z = -0.1,
							w = 1,
							alpha = 0.5 * (1 - 0.6 * e ^ 4),
							col = pocket,
						}),
					})
				end

				for l = 2, NL, 4 do
					table.insert(sheets, {
						lane = l,
						inner = false,
						off = function(u)
							return 5 - 3 * u
						end,
						slab = function(u)
							return math.max(6 - 7 * u, 0.2)
						end,
						c = chain(holder, {
							tex = streak,
							texLen = rr(5, 6.5),
							texSpeed = rr(2.4, 3.2),
							emit = 0.45,
							bright = 1.7,
							z = 0.1,
							w = 1,
							alpha = 0.5,
							col = bodyCol,
						}),
					})
				end

				local pts = table.create(NSEG)
				local nrm = table.create(NSEG)
				local function lay(s, fade: number)
					local c = s.c
					local P = F[s.lane]
					local o = if s.inner then NH else 0
					for i = 1, NSEG do
						pts[i] = world(P[o + SEG[i]], s.lane)
					end
					local slab = s.slab
					local prev = nil
					for i = 1, NSEG do
						local a = pts[math.max(i - 1, 1)]
						local b = pts[math.min(i + 1, NSEG)]
						local t = b - a
						local x = if t.Magnitude > 1e-4 then t.Unit else Vector3.yAxis
						local y = right - x * right:Dot(x)
						y = if y.Magnitude > 1e-4 then y.Unit else right
						if slab then
							-- the in-plane normal, kept continuous along the chain, pointing into the body at the foot
							local n = x:Cross(right)
							n = if n.Magnitude > 1e-4 then n.Unit else Vector3.yAxis
							if prev then
								if n:Dot(prev) < 0 then
									n = -n
								end
							else
								-- at the foot both surfaces run up off the ground with the body UNDER them: towards -Y
								if n.Y > 0 then
									n = -n
								end
							end
							prev = n
							nrm[i] = n
							local u = (i - 1) / (NSEG - 1)
							local half = slab(u) * 0.5 + (if s.off then s.off(u) else 0)
							c.atts[i].WorldCFrame = CFrame.fromMatrix(pts[i] + n * half, x, n)
						else
							c.atts[i].WorldCFrame = CFrame.fromMatrix(pts[i], x, y)
						end
					end
					local A = c.alpha * fade
					for i = 1, NSEG - 1 do
						local b = c.beams[i]
						local d = (pts[i + 1] - pts[i]).Magnitude / 3
						b.CurveSize0, b.CurveSize1 = d, d
						local u0, u1 = (i - 1) / (NSEG - 1), i / (NSEG - 1)
						-- the tip thins a little; the foot fades into the ground
						if slab then
							b.Width0, b.Width1 = slab(u0), slab(u1)
						else
							b.Width0 = c.w * (1 - 0.25 * u0 ^ 3)
							b.Width1 = c.w * (1 - 0.25 * u1 ^ 3)
						end
						b.Color = ColorSequence.new(c.col(u0), c.col(u1))
						local f0 = A * (0.55 + 0.45 * clamp01(u0 / 0.15))
						local f1 = A * (0.55 + 0.45 * clamp01(u1 / 0.15))
						b.Transparency = NumberSequence.new(1 - f0, 1 - f1)
					end
				end

				local freeze = script.Parent:GetAttribute("Freeze")
				run(LIFE + FADE, function(t)
					if type(freeze) == "number" then
						t = freeze
					end
					sample(lifeX(t))
					along = O0 + DRIFT * math.min(t, LIFE)
					local fade = clamp01(t / 0.08) * (1 - smooth((t - LIFE) / FADE))
					for _, s in sheets do
						lay(s, fade)
					end
				end, function()
					holder:Destroy()
				end)
			end,
		},
	}
end

return Tsunami5
