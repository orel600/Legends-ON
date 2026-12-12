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
					-- the C (life ~0.5) is held longest: it is the read; the plunge and collapse come fast after it
					if t < 1.05 then
						return 0.27 + 0.29 * smooth((t - RISE) / (1.05 - RISE)) ^ 0.8
					end
					return math.min(0.56 + 0.44 * ((t - 1.05) / (LIFE - 1.05)), 1)
				end
				local along = O0
				-- the ends of the wave roll lower and trail behind the centre (a crescent seen from above), so the C
				-- profile shows at both ends from a gameplay camera behind and above the caster
				local laneH, laneLag = table.create(NL), table.create(NL)
				for l = 1, NL do
					local e = math.abs((l - 1) / (NL - 1) * 2 - 1)
					laneH[l] = 1 - 0.18 * e ^ 2.6
					laneLag[l] = 1.6 * e ^ 2.2
				end

				-- ---------------------------------------------------------- V6: the wave is made of painted fire
				-- (Orel 12-12 on V5: the beams read as glowing hair / parallel fibres / a burning curtain). Every piece is
				-- now a painted flame or fireball sprite (camera-facing, so it reads the same from the side and from the
				-- gameplay camera behind her), emitted from RANDOM points on the rig's two surfaces each frame, flowing
				-- along the surface the way the fire rolls (up the back, over the crest, into the lip). The emitters ride
				-- one part that travels with the wave (LockedToPart), so the fire rolls forward with it. Layers back to
				-- front: a deep fireball body with dark pockets, the bright tongues on it, the dark red pocket under the
				-- lip, white-hot boil inside the curl, and the crest tearing off into wisps and sparks.
				local mover = Fx.anchor(base * CFrame.new(0, 0, -along), "TsunamiWave")
				local function loc(p: Vector3, l: number): Vector3
					local h = laneH[l]
					return v(p.Z, p.Y * h, p.X * (0.7 + 0.3 * h) + laneLag[l])
				end
				-- a point on a surface: lane lf in [1, NL] (fractional), u in [0, 1] (ground .. lip tip); returns the local
				-- position and the unit flow direction (towards the lip) in the mover's space
				local function surf(lf: number, u: number, inner: boolean): (Vector3, Vector3)
					local l0 = math.clamp(math.floor(lf), 1, NL - 1)
					local wl = math.clamp(lf - l0, 0, 1)
					local fi = 1 + clamp01(u) * (NH - 1.001)
					local i0 = math.floor(fi)
					local wi = fi - i0
					local o = if inner then NH else 0
					local A, B = F[l0], F[l0 + 1]
					local a0 = loc(A[o + i0], l0):Lerp(loc(A[o + i0 + 1], l0), wi)
					local b0 = loc(B[o + i0], l0 + 1):Lerp(loc(B[o + i0 + 1], l0 + 1), wi)
					local pos = a0:Lerp(b0, wl)
					local j = math.min(i0 + 1, NH)
					local t = loc(A[o + j], l0) - loc(A[o + j - 1], l0)
					t = v(0, t.Y, t.Z)
					return pos, if t.Magnitude > 1e-3 then t.Unit else Vector3.yAxis
				end

				local function cs(k)
					local out = {}
					for i, c in k do
						out[i] = ColorSequenceKeypoint.new(c[1], c[2])
					end
					return ColorSequence.new(out)
				end
				local families = {}
				local function family(o)
					o.atts = table.create(o.n)
					o.ems = table.create(o.n)
					for i = 1, o.n do
						local a = Instance.new("Attachment")
						a.Parent = mover
						o.spec.locked = true
						o.ems[i] = Inferno.emitter(a, o.spec)
						o.atts[i] = a
					end
					table.insert(families, o)
				end
				-- the body: flame tongues laid along the flow (stretched by their velocity), deep red at the foot cooling
				-- out of amber; many small ones so the C's outline holds
				family({
					n = 30,
					rate = 18,
					inner = false,
					u0 = 0.0,
					u1 = 0.9,
					spec = {
						sprite = "flame_sheet",
						lifetime = NumberRange.new(0.3, 0.5),
						size = seq({ { 0, 0.8 }, { 0.4, 1.5 }, { 1, 1.1 } }),
						transparency = seq({ { 0, 0.6 }, { 0.12, 0.1 }, { 0.75, 0.3 }, { 1, 1 } }),
						color = cs({ { 0, rgb(255, 196, 130) }, { 0.5, rgb(226, 96, 46) }, { 1, rgb(110, 32, 18) } }),
						speed = NumberRange.new(2, 4),
						spread = Vector2.new(6, 6),
						accel = v(0, 1.5, 0),
						rotation = NumberRange.new(-35, 35),
						rotSpeed = NumberRange.new(-20, 20),
						emit = 0.1,
						bright = 1.3,
						z = 0.2,
					},
				})
				-- bright tongues over the upper back and the crest (several scales: small, curling)
				family({
					n = 20,
					rate = 14,
					inner = false,
					u0 = 0.3,
					u1 = 1.0,
					spec = {
						sprite = "flames_variety",
						lifetime = NumberRange.new(0.25, 0.42),
						size = seq({ { 0, 0.7 }, { 0.4, 1.7 }, { 1, 1.1 } }),
						transparency = seq({ { 0, 0.5 }, { 0.12, 0.05 }, { 0.75, 0.25 }, { 1, 1 } }),
						color = cs({ { 0, rgb(255, 240, 206) }, { 0.5, rgb(255, 176, 96) }, { 1, rgb(220, 90, 46) } }),
						speed = NumberRange.new(6, 11),
						spread = Vector2.new(18, 18),
						accel = v(0, 3, 0),
						orient = Enum.ParticleOrientation.VelocityParallel,
						rotation = NumberRange.new(0),
						rotSpeed = NumberRange.new(0),
						emit = 0.3,
						bright = 1.8,
						z = 0.5,
					},
				})
				-- depth: a few dark-pocketed fireballs deep in the lower back (behind the tongues)
				family({
					n = 6,
					rate = 6,
					inner = false,
					u0 = 0.1,
					u1 = 0.75,
					spec = {
						sprite = "fireball_sheet",
						lifetime = NumberRange.new(0.35, 0.5),
						size = seq({ { 0, 1.6 }, { 0.4, 2.4 }, { 1, 2.6 } }),
						transparency = seq({ { 0, 0.8 }, { 0.15, 0.5 }, { 0.7, 0.6 }, { 1, 1 } }),
						color = cs({ { 0, rgb(170, 62, 32) }, { 1, rgb(60, 18, 12) } }),
						speed = NumberRange.new(2, 4),
						spread = Vector2.new(10, 10),
						emit = 0,
						bright = 1,
						rotSpeed = NumberRange.new(-30, 30),
						z = -0.4,
					},
				})
				-- white-hot boil on the underside of the lip (the hottest read of ref 188); the hollow below stays dark
				family({
					n = 8,
					rate = 12,
					inner = true,
					u0 = 0.75,
					u1 = 1.0,
					spec = {
						sprite = "flame_sheet",
						lifetime = NumberRange.new(0.25, 0.4),
						size = seq({ { 0, 0.7 }, { 0.3, 1.6 }, { 1, 1.1 } }),
						transparency = seq({ { 0, 0.4 }, { 0.12, 0 }, { 0.7, 0.3 }, { 1, 1 } }),
						color = cs({ { 0, rgb(255, 250, 236) }, { 0.5, rgb(255, 210, 140) }, { 1, rgb(240, 120, 56) } }),
						speed = NumberRange.new(1.5, 3.5),
						spread = Vector2.new(10, 10),
						orient = Enum.ParticleOrientation.VelocityParallel,
						rotation = NumberRange.new(0),
						rotSpeed = NumberRange.new(0),
						emit = 0.5,
						bright = 2.2,
						z = 0.6,
					},
				})
				-- the front toe: a low red skin of flame on the inner face's foot
				family({
					n = 6,
					rate = 8,
					inner = true,
					u0 = 0.0,
					u1 = 0.3,
					spec = {
						sprite = "flame_sheet",
						lifetime = NumberRange.new(0.25, 0.4),
						size = seq({ { 0, 0.7 }, { 0.4, 1.4 }, { 1, 1 } }),
						transparency = seq({ { 0, 0.6 }, { 0.15, 0.25 }, { 0.75, 0.45 }, { 1, 1 } }),
						color = cs({ { 0, rgb(236, 120, 60) }, { 1, rgb(96, 28, 16) } }),
						speed = NumberRange.new(3, 5),
						spread = Vector2.new(12, 12),
						orient = Enum.ParticleOrientation.VelocityParallel,
						rotation = NumberRange.new(0),
						rotSpeed = NumberRange.new(0),
						emit = 0,
						bright = 1.1,
						z = -0.2,
					},
				})
				-- the mass: tongues INSIDE the body (between the back and the inner face), so the wave is thick, not a tube
				family({
					n = 10,
					rate = 9,
					fill = true,
					u0 = 0.12,
					u1 = 0.7,
					spec = {
						sprite = "flame_sheet",
						lifetime = NumberRange.new(0.3, 0.5),
						size = seq({ { 0, 0.9 }, { 0.4, 1.7 }, { 1, 1.3 } }),
						transparency = seq({ { 0, 0.6 }, { 0.12, 0.15 }, { 0.75, 0.35 }, { 1, 1 } }),
						color = cs({ { 0, rgb(250, 170, 100) }, { 0.5, rgb(214, 82, 40) }, { 1, rgb(96, 28, 16) } }),
						speed = NumberRange.new(1.5, 3.5),
						spread = Vector2.new(18, 18),
						accel = v(0, 2, 0),
						rotation = NumberRange.new(-35, 35),
						rotSpeed = NumberRange.new(-20, 20),
						emit = 0.05,
						bright = 1.2,
						z = 0,
					},
				})
				-- the base: a carpet of low flame on the ground under the whole wave and a little ahead of the toe
				family({
					n = 8,
					rate = 10,
					ground = true,
					u0 = 0,
					u1 = 0,
					spec = {
						sprite = "flame_sheet",
						lifetime = NumberRange.new(0.3, 0.5),
						size = seq({ { 0, 0.7 }, { 0.4, 1.4 }, { 1, 0.9 } }),
						transparency = seq({ { 0, 0.6 }, { 0.15, 0.15 }, { 0.75, 0.35 }, { 1, 1 } }),
						color = cs({ { 0, rgb(255, 200, 130) }, { 0.5, rgb(226, 96, 46) }, { 1, rgb(100, 30, 16) } }),
						speed = NumberRange.new(2, 4),
						spread = Vector2.new(15, 15),
						accel = v(0, 4, 0),
						rotation = NumberRange.new(-15, 15),
						rotSpeed = NumberRange.new(-10, 10),
						emit = 0.1,
						bright = 1.3,
						z = 0.1,
					},
				})
				-- the crest tearing off: wisps flung forward off the lip, rising and dying
				family({
					n = 6,
					rate = 10,
					inner = false,
					u0 = 0.88,
					u1 = 1.0,
					spray = true,
					spec = {
						sprite = "flame_wisp_sheet",
						lifetime = NumberRange.new(0.5, 0.85),
						size = seq({ { 0, 0.9 }, { 0.3, 2 }, { 1, 0.8 } }),
						transparency = seq({ { 0, 0.5 }, { 0.15, 0.1 }, { 0.6, 0.4 }, { 1, 1 } }),
						color = cs({ { 0, rgb(255, 230, 180) }, { 0.5, rgb(250, 140, 70) }, { 1, rgb(150, 50, 30) } }),
						speed = NumberRange.new(10, 18),
						spread = Vector2.new(35, 35),
						accel = v(0, 10, 0),
						drag = 1.5,
						orient = Enum.ParticleOrientation.VelocityParallel,
						rotation = NumberRange.new(0),
						rotSpeed = NumberRange.new(0),
						emit = 0.3,
						bright = 1.8,
						z = 0.6,
					},
				})
				family({
					n = 3,
					rate = 14,
					inner = false,
					u0 = 0.75,
					u1 = 1.0,
					spray = true,
					spec = {
						sprite = "embers",
						lifetime = NumberRange.new(0.6, 1.1),
						size = seq({ { 0, 0.3 }, { 1, 0.05 } }),
						transparency = seq({ { 0, 0 }, { 1, 0.5 } }),
						speed = NumberRange.new(8, 16),
						spread = Vector2.new(40, 40),
						accel = v(0, 6, 0),
						drag = 1.5,
						emit = 1,
						bright = 4,
						z = 1,
					},
				})

				local freeze = script.Parent:GetAttribute("Freeze")
				local X = Vector3.xAxis
				run(LIFE + FADE, function(t)
					if type(freeze) == "number" then
						t = freeze
					end
					local x = lifeX(t)
					sample(x)
					along = O0 + DRIFT * math.min(t, LIFE)
					mover.CFrame = base * CFrame.new(0, 0, -along)
					local grow = clamp01(t / 0.12)
					local die = 1 - smooth((t - (LIFE - 0.3)) / 0.4)
					local breakK = smooth((x - 0.35) / 0.25)
					for _, fam in families do
						local k = grow * die * (if fam.spray then 0.25 + 0.75 * breakK else 1)
						for i = 1, fam.n do
							-- a fresh random point every frame: no rows, no repeats
							local lf = 1 + (NL - 1) * rng:NextNumber()
							local u = fam.u0 + (fam.u1 - fam.u0) * rng:NextNumber()
							local pos, tan
							if fam.fill then
								local pb, tb = surf(lf, u, false)
								local pi = surf(lf, u, true)
								pos, tan = pb:Lerp(pi, rng:NextNumber() * 0.55), tb
							elseif fam.ground then
								local pb = surf(lf, 0, false)
								local pi = surf(lf, 0, true)
								pos, tan = pb:Lerp(pi, rr(0, 1.1)), Vector3.yAxis
							else
								pos, tan = surf(lf, u, fam.inner)
							end
							if fam.up then
								tan = Vector3.yAxis
							elseif fam.spray then
								tan = (tan + v(0, 0.6, 0)).Unit
							end
							fam.atts[i].CFrame = CFrame.fromMatrix(pos, X, tan)
							fam.ems[i].Rate = fam.rate * k
						end
					end
				end, function()
					for _, fam in families do
						for _, e in fam.ems do
							e.Rate = 0
						end
					end
					task.delay(1.2, function()
						mover:Destroy()
					end)
				end)
			end,
		},
	}
end

return Tsunami5
