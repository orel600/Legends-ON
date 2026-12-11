--!nocheck
-- InfernoMoves: the Fire Mage's eight spells, one identity each (creative-work/fire-mage/vfx/kit/work/inferno/
-- move_sheets.md). Shared by the game (the Mage's client host, on the FM_* clips the game plays) and the vfx-designer
-- Baseplate kit (KitInferno), so the take that is filmed is the code that ships. Presentation only: nothing here deals
-- damage, sends anything or changes timing; every beat sits on the clip's own markers, which sit on the server's times
-- (docs/concept/fire-mage-kit.md).
--
--   Combo     three bolts from the staff ring (light, light, heavy with a splash)          markers Windup / Hit
--   Eruption  cracks creep while held; three waves of basalt spikes and lava jets           Charge, then Windup / Hit
--   Tsunami   a breaking wave of fire torn from the ground rolls 26 studs  Windup / Charge / Swing / Hit / Release
--   Solar     a sun grows over the raised staff, is hurled, collapses and detonates         Charge / Pulse, Release / Hit
--   Step      a burst of petals, a low streak, a column at the landing, a burning path      Windup / Hit
--   Vortex    a fire tornado at the aim, five pulses pulling debris in                      Windup / Hit
--   Barrier   crossed rings of fire round the Mage, three pulses on the floor               Windup / Hit
--   Meteors   a rift in the sky, five crusted meteors on the server's five pulses           Windup / Release / Hit
--
-- InfernoMoves.new(H) takes the host's helpers:
--   H.frame(model) -> CFrame (level, facing)        H.feet(model) -> Vector3 (the floor under the Mage)
--   H.crystal(model) -> Vector3 (the staff crystal)  H.aim(model, reach) -> Vector3 (a floor point: the target or ahead)
--   H.kick(model, at, strength, heavy)              H.hitstop(model, frames)   H.isLocal(model) -> boolean
--   H.cine(model, name, aim) (optional)             the cut-in of a signature cast (InfernoCine)
--   H.dash(model, distance, seconds) (the Baseplate moves the rig; the game's server moves the character: no-op)
--   H.sound(name, at, model, opts) -> handle? (optional) an sfx-designer cue (InfernoAssets.Sounds) on its beat;
--     opts { speed, volume, from, loop }; a loop's handle has :stop(fade)
-- and returns M: M.make(name, step?) -> a fresh recipe { Marker = { fn, fn ... } } (the n-th firing of a marker calls
-- the n-th fn), M.charge(name, model) -> handle (h:set(k 0..1) each frame while held, h:stop(released)).

local Inferno = require(script.Parent.Inferno)

local InfernoMoves = {}
local v = Vector3.new
local TAU = math.pi * 2
local rng = Random.new()
local function rr(a: number, b: number): number
	return rng:NextNumber(a, b)
end
local function clamp01(x)
	return math.clamp(x, 0, 1)
end
local Fx = require(script.Parent.Fx)
local run, floorY = Fx.run, Fx.floorY
local Fx_seq = Fx.seq
local function Fx_outCubic(x)
	return Fx.outCubic(math.clamp(x, 0, 1))
end
local function Fx_outExpo(x)
	return Fx.outExpo(math.clamp(x, 0, 1))
end

-- server numbers these visuals follow (docs/concept/fire-mage-kit.md); the game host may pass its own config
local N = {
	boltSpeed = 110,
	heavySpeed = 95,
	boltRange = 45,
	splash = 4,
	eruptionLen = 20,
	eruptionWaves = { { 0, 6, 0 }, { 6, 13, 0.07 }, { 13, 20, 0.17 } },
	tsunamiLen = 26, -- MageKitConfig.Fire.Tsunami.Length
	tsunamiSpeed = 30, -- .WaveSpeed
	tsunamiWidth = 12, -- .Width
	solarFlight = 0.42,
	solarLand = 0.55,
	solarRadius = 12,
	solarReach = 22,
	stepDistance = 14,
	stepTime = 0.15,
	stepBurn = 2,
	vortexReach = 16,
	vortexRadius = 8,
	vortexPulses = 5,
	vortexInterval = 0.35,
	barrierRadius = 9,
	barrierShield = 4,
	barrierPulses = { 1.3, 2.3, 3.3 },
	meteorReach = 22,
	meteorRadius = 8,
	meteorDelay = 0.9,
	meteorPulses = 5,
	meteorInterval = 0.35,
}
-- the tsunami's own ramp: a wall this big drawn in the shared body orange reads garish (qa.py picture 0.50), so it burns
-- white-gold at the core and peach at the edges, cooling to ash
-- the Tsunami's flame body: saturated fire (gold tips cooling through orange to blood red); the pale WAVE ramp under
-- the daylight boost read as cream cloud over the wave from the follow camera (12-11 take)
local TSU_FIRE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 120)),
	ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 140, 40)),
	ColorSequenceKeypoint.new(0.7, Color3.fromRGB(214, 52, 18)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 14, 8)),
})
local WAVE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 244, 228)),
	ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 218, 172)),
	ColorSequenceKeypoint.new(0.7, Color3.fromRGB(224, 150, 104)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 34, 20)),
})

InfernoMoves.N = N

function InfernoMoves.new(H)
	local M = {}

	-- sound on the beat it voices (the Baseplate kit passes no H.sound: silent)
	local function sfx(name: string, at: Vector3?, model, opts)
		if H.sound then
			return H.sound(name, at, model, opts)
		end
		return nil
	end

	-- ---------------------------------------------------------------- the bolt
	-- a white-hot needle core, a torn gold head, a tapered ribbon tail cooling to amber, embers shed; arrive(pos, dir)
	local function bolt(from: Vector3, to: Vector3, speed: number, heavy: boolean, arrive)
		local d = to - from
		local dist = math.max(d.Magnitude, 0.5)
		local dir = d / dist
		local dur = dist / speed
		local k = if heavy then 2 else 1
		local function at(t)
			return from + dir * speed * math.min(t, dur)
		end
		if Inferno.on("L2") then
			local p, a = Inferno.holder(CFrame.new(from), dur + 0.8)
			local head = Inferno.emitter(a, {
				sprite = "fireball_sheet",
				lifetime = NumberRange.new(0.12, 0.16),
				size = Inferno.snap(1.8 * k, 0.2),
				color = Inferno.LICK,
				bright = 3.4,
				rotSpeed = NumberRange.new(-200, 200),
				locked = true,
			})
			local core = Inferno.emitter(a, {
				sprite = "fire_flash",
				lifetime = NumberRange.new(0.06, 0.08),
				size = Inferno.snap(0.55 * k, 0.2),
				color = ColorSequence.new(Inferno.WHITE_HOT),
				emit = 1,
				bright = 6,
				locked = true,
				z = 1,
			})
			local flicks = Inferno.emitter(a, {
				sprite = "fire_flicks",
				lifetime = NumberRange.new(0.15, 0.25),
				speed = NumberRange.new(2, 6),
				spread = Vector2.new(180, 180),
				size = Fx_seq({ { 0, 0.7 * k }, { 1, 0.2 } }),
				color = Inferno.LICK,
				bright = 2.6,
				orient = Enum.ParticleOrientation.VelocityParallel,
				rotation = NumberRange.new(0),
				rotSpeed = NumberRange.new(0),
			})
			head.Rate, core.Rate, flicks.Rate = 60, 60, 40 * k
			run(dur, function(t)
				p.CFrame = CFrame.lookAt(at(t), at(t) + dir)
			end, function()
				head.Rate, core.Rate, flicks.Rate = 0, 0, 0
				head:Clear()
				core:Clear()
			end)
		end
		-- the tail: a ribbon whose head rides the bolt (6 studs long), drawing itself in when it arrives
		local tailLen = 6 * k
		Inferno.ribbon({
			life = dur + 0.12,
			width = 0.42 * k,
			bright = 3,
			segs = 7,
			path = function(s, t)
				local back = (1 - s) * tailLen / speed
				return at(math.max(0, t - back))
			end,
			window = function(t)
				if t <= dur then
					return 0, 1
				end
				return clamp01((t - dur) / 0.12), 1
			end,
		})
		if heavy then
			-- the fan of 161: three companion strokes trailing beside the heavy bolt
			for i = 1, 3 do
				local side = dir:Cross(Vector3.yAxis)
				side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
				local off = (side * math.cos(i * 2.1) + Vector3.yAxis * math.sin(i * 2.1)) * 0.7
				Inferno.ribbon({
					life = dur + 0.1,
					width = 0.16,
					bright = 2.6,
					segs = 6,
					core = false,
					path = function(s, t)
						local back = (1 - s) * 3.5 / speed
						local w = math.sin((t - back) * 20 + i) * 0.25
						return at(math.max(0, t - back)) + off * (1 + w)
					end,
					window = function(t)
						return if t <= dur then 0 else clamp01((t - dur) / 0.1), 1
					end,
				})
			end
		end
		task.delay(dur, function()
			arrive(at(dur), dir)
		end)
	end

	-- ---------------------------------------------------------------- Combo (Firebolt)
	local function combo(step: number)
		local heavy = step == 3
		return {
			Windup = {
				function(model)
					local turns = if heavy then 3 else 2
					local cr = function()
						return H.crystal(model)
					end
					local f = H.frame(model)
					Inferno.spiral(
						cr,
						f.LookVector + v(0, 0.6, 0),
						if heavy then 0.75 else 0.5,
						if heavy then 1.6 else 1.1,
						turns,
						{
							life = if heavy then 0.3 else 0.16,
							width = if heavy then 0.24 else 0.18,
							dir = if step == 2 then -1 else 1,
						}
					)
					-- the staff ring (blender-3d-modeler): a broken circle facing the aim, growing
					local rings = if heavy then 2 else 1
					for i = 1, rings do
						Inferno.sheet(
							"fm_ring",
							function(t)
								local c = H.crystal(model)
								return CFrame.lookAt(c, c + H.frame(model).LookVector)
									* CFrame.Angles(math.pi / 2, t * (i == 1 and 5 or -7), 0)
							end,
							if heavy then 0.42 else 0.26,
							{
								delay = (i - 1) * 0.05,
								color = Inferno.GOLD,
								scale = function(_, x)
									return (0.35 + 0.65 * Fx_outCubic(x / 0.5))
										* (if heavy then 1.4 + 0.35 * i else 1.1)
								end,
							}
						)
					end
					task.delay(if heavy then 0.24 else 0.12, function()
						Inferno.crystal(H.crystal(model), if heavy then 2 else 1.4)
					end)
				end,
			},
			Hit = {
				function(model)
					local from = H.crystal(model)
					local to = H.aim(model, N.boltRange) + v(0, 2.2, 0)
					if (to - from).Magnitude > N.boltRange then
						to = from + (to - from).Unit * N.boltRange
					end
					-- the ring snaps outward and breaks as the bolt leaves through it
					Inferno.crescent(
						CFrame.lookAt(from, to) * CFrame.Angles(math.pi / 2, 0, 0),
						if heavy then 1.2 else 0.8,
						{ life = 0.16, sprite = "fire_slashes_thin" }
					)
					Inferno.light(from, { peak = if heavy then 2.2 else 1.3, range = 8, fall = 0.2 })
					sfx("FM_Bolt_Cast", from, model, { speed = if heavy then 0.9 else 1 })
					bolt(from, to, if heavy then N.heavySpeed else N.boltSpeed, heavy, function(pos, dir)
						sfx(
							"FM_Bolt_Hit",
							pos,
							model,
							{ speed = if heavy then 0.85 else 1, volume = if heavy then 1.2 else 1 }
						)
						if heavy then
							Inferno.hitHeavy(pos, N.splash)
							Inferno.cool(v(pos.X, floorY(pos), pos.Z), v(N.splash, 0.5, N.splash), 1.5, { flame = 0.9 })
							H.kick(model, pos, 0.35, false)
						else
							Inferno.hitLight(pos, dir)
						end
					end)
					if heavy then
						Inferno.grade(2, 0.6, 0.12)
					end
				end,
			},
		}
	end

	-- ---------------------------------------------------------------- Eruption (held)
	local eruptionCracks = setmetatable({}, { __mode = "k" })
	local function eruptionCharge(model)
		local f = H.frame(model)
		local feet = H.feet(model)
		Inferno.seal(feet, 2.6, { kind = "geo", life = 1.4, spin = 30 })
		local cr = Inferno.cracks(feet + f.LookVector * 1.2, f.LookVector, N.eruptionLen, { life = 3.2 })
		eruptionCracks[model] = cr
		local h = {}
		local rumble = sfx("FM_Eruption_Charge", feet, model, { loop = true })
		local stones = 0
		-- the charge never sits still: heat shimmering up out of the opening line (embers on a box along it, faster as
		-- it charges) and a low glow under it, both growing with k
		local line, glow
		if Inferno.on("L4") then
			local mid = feet + f.LookVector * (1.2 + N.eruptionLen * 0.5) + v(0, 0.3, 0)
			local p = Inferno.holder(CFrame.lookAt(mid, mid + f.LookVector), 6, v(1.2, 0.3, N.eruptionLen))
			line = Inferno.emitter(p, {
				sprite = "embers",
				shape = Enum.ParticleEmitterShape.Box,
				speed = NumberRange.new(2, 5),
				accel = v(0, 5, 0),
				lifetime = NumberRange.new(0.6, 1.1),
				size = Fx_seq({ { 0, 0.45 }, { 1, 0.1 } }),
				color = Inferno.LICK,
				emit = 1,
				bright = 4,
				spread = Vector2.new(20, 20),
			})
		end
		if Inferno.on("L5") then
			local p = Inferno.holder(CFrame.new(feet + f.LookVector * 4 + v(0, 1, 0)), 6)
			glow = Instance.new("PointLight")
			glow.Color, glow.Range, glow.Brightness, glow.Shadows = Color3.fromRGB(255, 150, 80), 10, 0, false
			glow.Parent = p
		end
		function h:set(k)
			cr:set(k)
			if line then
				line.Rate = 10 + 50 * k
			end
			if glow then
				glow.Brightness = 0.4 + 1.6 * k * (0.85 + 0.15 * math.sin(os.clock() * 30))
				glow.Range = 8 + 10 * k
			end
			if k > stones + 0.25 and Inferno.on("L4") then
				stones = k
				local p = feet + f.LookVector * (1.2 + k * N.eruptionLen)
				Inferno.chips(p + v(0, 0.3, 0), 3, { s0 = 3, s1 = 6, size = 0.35 })
				Inferno.embers(p + v(0, 0.3, 0), 4, { s0 = 2, s1 = 5, rise = 3 })
			end
			if k >= 1 and not h.full then
				h.full = true
				Inferno.crystal(H.crystal(model), 1.8)
			end
		end
		function h:stop()
			if rumble then
				rumble:stop(0.1)
			end
			if line then
				line.Rate = 0
			end
			if glow then
				glow.Brightness = 0
			end
		end
		return h
	end

	local function eruption()
		return {
			Windup = {
				function(model)
					local cr = eruptionCracks[model]
					if cr then
						cr:flash()
					end
				end,
			},
			Hit = {
				function(model)
					local f = H.frame(model)
					local feet = H.feet(model)
					local look, side = f.LookVector, f.RightVector
					H.kick(model, feet + look * 6, 0.5, true)
					sfx("FM_Eruption_Blast", feet + look * 6, model)
					Inferno.grade(3, 0.9, 0.2)
					for w, wave in N.eruptionWaves do
						task.delay(wave[3], function()
							local d0, d1 = wave[1], wave[2]
							local n = if w == 1 then 4 else 3 + w - 1
							for i = 1, n do
								local d = d0 + (d1 - d0) * ((i - 0.5) / n) + rr(-0.6, 0.6)
								local p = feet + look * (1.4 + d) + side * rr(-1.6, 1.6)
								p = v(p.X, floorY(p), p.Z)
								local spike = "fm_spike"
									.. math.clamp(w + (if rng:NextNumber() < 0.35 then 1 else 0) - 1, 1, 3)
								Inferno.solid(spike, p, {
									scale = rr(0.85, 1.1) * (0.8 + 0.2 * w),
									delay = rr(0, 0.035),
									rise = 0.05,
									hold = 0.55 - 0.05 * w,
									sink = 0.6,
									turn = CFrame.Angles(rr(-0.25, 0.25), rr(0, TAU), rr(-0.25, 0.25))
										* CFrame.Angles(-0.12, 0, 0),
								})
								Inferno.jet(p + side * rr(0.6, 1.0), 3.5 + w)
								Inferno.chips(p + v(0, 0.6, 0), 3, { s0 = 12, s1 = 24, size = 0.5 })
							end
							-- the fissure: a molten line tearing along the ground ahead of the wave, cooling behind it (beam)
							do
								local fa = feet + look * (1.4 + d0) + v(0, 0.15, 0)
								local fb = feet + look * (1.4 + d1) + v(0, 0.15, 0)
								local wob = rr(0, TAU)
								Inferno.ribbon({
									life = 0.75,
									width = 0.3 + 0.06 * w,
									bright = 3.2,
									segs = 8,
									path = function(s2, t)
										local q = fa:Lerp(fb, s2 * clamp01(t / 0.12))
										return q + side * (0.35 * math.sin(s2 * 9 + wob))
									end,
									window = function(t)
										return clamp01((t - 0.3) / 0.45), 1
									end,
								})
							end
							-- the wave's lava burst: a row of roaring flame bodies along the segment, its black twin behind
							local mid = feet + look * (1.4 + (d0 + d1) / 2)
							mid = v(mid.X, floorY(mid), mid.Z)
							Inferno.puff("L2", CFrame.lookAt(mid, mid + look) * CFrame.new(0, 0.8, 0), 3 + w, {
								sprite = "flame_roar_sheet",
								box = v(2.6, 0.6, d1 - d0),
								shape = Enum.ParticleEmitterShape.Box,
								speed = NumberRange.new(14, 22),
								drag = 2.5,
								spread = Vector2.new(8, 8),
								accel = v(0, 14, 0),
								lifetime = NumberRange.new(0.3, 0.45),
								size = Fx_seq({ { 0, 2.2 }, { 0.3, 3.6 + 0.4 * w }, { 1, 2.4 } }),
								color = Inferno.BURN,
								bright = 3.4,
								orient = Enum.ParticleOrientation.FacingCameraWorldUp,
								rotation = NumberRange.new(-8, 8),
								rotSpeed = NumberRange.new(0),
							}, 1.5)
							Inferno.droplets(
								feet + look * (1.4 + (d0 + d1) / 2) + v(0, 1, 0),
								6 + 2 * w,
								{ s0 = 14, s1 = 28, cone = 25, size = 0.6 }
							)
							Inferno.light(
								feet + look * (1.4 + (d0 + d1) / 2) + v(0, 2, 0),
								{ peak = 2.5 + w * 0.5, range = 12, hold = 0.06, fall = 0.5 }
							)
							if w == 3 then
								H.hitstop(model, 6)
							end
						end)
					end
					-- aftermath: pyroclastic smoke rolling along the line, the fissure cooling, embers
					task.delay(0.35, function()
						local mid = feet + look * (1.4 + N.eruptionLen / 2)
						Inferno.cool(
							v(mid.X, floorY(mid), mid.Z),
							v(3, 0.6, N.eruptionLen),
							2.1,
							{ flame = 1.1, turn = CFrame.lookAt(Vector3.zero, v(look.X, 0, look.Z)) - Vector3.zero }
						)
						Inferno.smoke(mid + v(0, 1, 0), 6, 2.2, {
							box = v(2, 1, N.eruptionLen * 0.6),
							s0 = 2,
							s1 = 5,
							accel = v(look.X * 3, 1.5, look.Z * 3),
						})
					end)
				end,
			},
		}
	end

	-- ---------------------------------------------------------------- Tsunami (V2 benchmark, 12-11)
	-- One idea: the Mage tears a breaking wave of fire out of the ground with her staff and it rolls over everything.
	-- Move sheet (vfx/kit/work/inferno/tsunami_v2.md), on the FM2_Tsunami clip's markers:
	--   Windup 0.00  heat gathers: embers drawn up out of the ground into the crystal, the world dims a little
	--   Charge 0.10  the crystal swells with light; the ground under the coil starts to glow
	--   Swing  0.48  the crystal scrapes the ground beside her: a fissure opens and sparks spray off the scrape
	--   Hit    0.62  RELEASE: the wave forms out of the scrape in 0.14 s (2 x her height, 12 studs wide) and rolls 26
	--               studs at the server's WaveSpeed; each enemy is struck as the front reaches it (AttackService Wave)
	--   travel       layered body: the curl mesh (fm_wave, flow bands, white-hot inside the barrel), the torn crest
	--               (fm_crest), a darker rolling mass behind; volumetric flame sprites along the curl profile, a black
	--               smoke column, ember spray; at the toe the ground fractures (heaved fm_plate flagstones, cracks,
	--               dust); a moving light rides the crest; glass heat-haze behind the lip
	--   break        the crest collapses forward: the splash crown (fm_splash), lava droplets, flung rock, a smoke
	--               burst, a heavy kick
	--   aftermath    a burning trail cooling, molten formations (fm_molten) left on the path, scorch; all cleans up
	-- Camera (cutscene-designer, feel "quick cut-in" without taking the camera): a slow pull back and a wider lens
	-- over the travel (InfernoCine.drift), a directional kick at the release and a heavy one at the break.
	local function tsunami()
		local state = setmetatable({}, { __mode = "k" })
		local function ground(p: Vector3): Vector3
			return v(p.X, floorY(p), p.Z)
		end
		return {
			Windup = {
				function(model)
					local feet = H.feet(model)
					state[model] = { t0 = os.clock() }
					Inferno.dim(0.5, 1.1, 0.9, 0.45)
					-- embers sucked up out of the ground at her feet toward the crystal
					if Inferno.on("L4") then
						local p, a = Inferno.holder(CFrame.new(feet + v(0, 0.2, 0)), 1.4, v(5, 0.2, 5))
						local up = Inferno.emitter(p, {
							sprite = "embers",
							shape = Enum.ParticleEmitterShape.Box,
							speed = NumberRange.new(1, 3),
							accel = v(0, 9, 0),
							lifetime = NumberRange.new(0.5, 0.8),
							size = Fx_seq({ { 0, 0.15 }, { 0.4, 0.45 }, { 1, 0.1 } }),
							color = Inferno.LICK,
							emit = 1,
							bright = 5,
						})
						_ = a
						run(0.6, function(t)
							up.Rate = 70 * clamp01(t / 0.2)
							local c = H.crystal(model)
							up.Acceleration = (c - p.Position).Unit * 16 + v(0, 4, 0)
						end, function()
							up.Rate = 0
						end)
					end
				end,
			},
			Charge = {
				function(model)
					-- the crystal swells with light; a ground glow spreads under the coil
					Inferno.crystal(H.crystal(model), 1.6)
					if Inferno.on("L5") then
						local p = Inferno.holder(CFrame.new(H.crystal(model)), 0.7)
						local l = Instance.new("PointLight")
						l.Color, l.Range, l.Shadows, l.Brightness = Color3.fromRGB(255, 170, 100), 12, false, 0
						l.Parent = p
						run(0.5, function(t)
							p.CFrame = CFrame.new(H.crystal(model))
							l.Brightness = 2.4 * clamp01(t / 0.38) * (0.85 + 0.15 * math.noise(t * 11, 0.3))
						end)
					end
					local feet = H.feet(model)
					local back = (H.frame(model) * CFrame.new(1.4, 0, 0.8)).Position
					Inferno.flat("L1", ground(back) + v(0, 0.06, 0), 1, {
						sprite = "ground_cracks",
						ramp = "smoke",
						lifetime = NumberRange.new(1.6),
						size = Inferno.snap(4.2, 0.4, 1),
						color = Fx.cseq({
							{ 0, Color3.fromRGB(255, 170, 90) },
							{ 0.5, Color3.fromRGB(200, 70, 26) },
							{ 1, Color3.fromRGB(30, 14, 10) },
						}),
						bright = 2.2,
						transparency = Fx_seq({ { 0, 1 }, { 0.2, 0.15 }, { 0.75, 0.35 }, { 1, 1 } }),
						rotSpeed = NumberRange.new(0),
					}, 2)
					_ = feet
				end,
			},
			Swing = {
				function(model)
					-- the scrape: the crystal drags along the ground, a fissure opens forward and sparks spray off it
					local f = H.frame(model)
					local look = v(f.LookVector.X, 0, f.LookVector.Z).Unit
					local c0 = ground(H.crystal(model))
					Inferno.cracks(c0, look, 5, { life = 1.6 }):set(1)
					if Inferno.on("L4") then
						local p = Inferno.holder(CFrame.new(c0 + v(0, 0.2, 0)), 0.8)
						local sp = Inferno.emitter(p, {
							sprite = "spark_streaks",
							speed = NumberRange.new(14, 26),
							spread = Vector2.new(35, 35),
							accel = v(0, -30, 0),
							lifetime = NumberRange.new(0.18, 0.32),
							orient = Enum.ParticleOrientation.VelocityParallel,
							size = Fx_seq({ { 0, 0.9 }, { 1, 0.2 } }),
							color = WAVE,
							emit = 1,
							bright = 5,
							rotation = NumberRange.new(0),
							rotSpeed = NumberRange.new(0),
						})
						run(0.16, function()
							local c = H.crystal(model)
							local g = ground(c)
							p.CFrame = CFrame.lookAt(g + v(0, 0.2, 0), g + v(0, 0.2, 0) + look + v(0, 0.8, 0))
							sp.Rate = 160
						end, function()
							sp.Rate = 0
						end)
					end
					Inferno.droplets(c0 + v(0, 0.4, 0), 6, { s0 = 8, s1 = 16, cone = 40 })
				end,
			},
			Hit = {
				function(model)
					local f = H.frame(model)
					local feet = H.feet(model)
					local look = v(f.LookVector.X, 0, f.LookVector.Z).Unit
					local base = CFrame.lookAt(feet, feet + look)
					local L, speed, W = N.tsunamiLen, N.tsunamiSpeed, N.tsunamiWidth
					local travel = (L - 2) / speed
					local FORM = 0.14
					-- V3: the wave is FM3_Wave (blender-3d-modeler, 9 deformation stages) baked as a flipbook of shapes
					-- (Inferno.tsunamiWave): it swells out of the scrape, steepens, throws its lip, curls over a hollow
					-- pocket, plunges and collapses, all inside the mesh; the move only carries it along the path.
					-- Mesh axes: forward = -X, up = +Y, width = Z. 8.6 x 1.2 = about 10.3 studs at the curl (twice her
					-- height), 15 x 0.86 = 12.9 wide (the hit is 12).
					local SX, SY, SZ = 1.0, 1.2, 0.86
					local TURN = CFrame.Angles(0, -math.pi / 2, 0) -- the mesh's -X onto the cast's forward
					local TS = Inferno.tsunamiWave
					local life = travel + 0.35
					local function front(t: number): number
						-- the lip runs at the server's speed to the end of the path, then pitches a little further as
						-- it breaks
						return 2 + speed * math.clamp(t, 0, travel) + 3 * Fx_outCubic(clamp01((t - travel) / 0.35))
					end
					local function rise(t: number): number
						-- out of the ground in FORM s with a small overshoot (the shape keys do the rest)
						local x = clamp01(t / FORM)
						return Fx_outCubic(x) * (1 + 0.08 * math.sin(math.pi * clamp01((t - FORM * 0.6) / 0.2)))
					end
					local function phase(t: number): number
						return clamp01(t / life)
					end
					-- the wave's own frame at t: the mesh origin placed so its lip sits on the gameplay front
					local function waveCF(t: number): CFrame
						local lead = TS.at(phase(t))
						return base * CFrame.new(0, 0, -(front(t) + lead * SX)) * TURN
					end
					-- a point on the wave in its own terms: u = along the profile toward the lip (1 = the lip's
					-- front, 0 = the origin, negative = up the back), zf = fraction of the crest height
					local function onWave(t: number, u: number, zf: number, w: number?): CFrame
						local lead, top = TS.at(phase(t))
						return waveCF(t) * CFrame.new(lead * u * SX, top * zf * SY * rise(t), (w or 0) * SZ)
					end
					-- the camera (cutscene-designer scene fm_tsunami, InfernoCine.tsunami): one continuous swing to the
					-- open side so the curl reads in profile; its own light kicks; no grade
					if H.cineTsunami then
						H.cineTsunami(model, feet + look * L, travel, L)
					end

					-- the three shape layers: the molten core (dense flame: one stage at a time, opaque by nature),
					-- the translucent flame skin over it and the burning surge on the ground
					local function layer(name: string, solid: boolean)
						local flip = Inferno.flip(name)
						if flip == nil or not Inferno.on("L3") then
							return false
						end
						local pl = flip:spawn()
						pl.solid = solid
						run(life, function(t)
							local h = rise(t)
							local fade = 1 - clamp01((t - life + 0.12) / 0.12)
							pl:frame(phase(t), waveCF(t), v(SX, SY * math.max(h, 0.02), SZ), fade)
						end, function()
							pl:free()
						end)
						return true
					end
					local built = layer("fm3_core", true)
					layer("fm3_skin", false)
					layer("fm3_foam", false)
					if not built then
						-- no editable meshes here (published game without Mesh / Image APIs): the sprites carry it
						warn("[Inferno] Tsunami V3 wave meshes unavailable: sprites only")
					end

					-- volumetric fire riding the shape (each row follows the wave's own lead and crest height): the
					-- dark roiling back, the crest, the thrown lip, the white-hot pocket under it, the spill at its foot
					-- { u, zf, width share, sprite, size, rate, dark }
					local PROF = {
						{ -0.9, 0.3, 0.9, "flame_roar_sheet", 2.6, 22, true },
						{ -0.35, 0.72, 0.9, "flame_roar_sheet", 2.8, 22, true },
						{ 0.2, 0.98, 0.95, "flame_roar_sheet", 2.6, 26, false },
						{ 0.7, 0.95, 0.95, "flames_variety", 2.2, 30, false },
						{ 1.0, 0.62, 0.9, "flames_variety", 1.8, 30, false },
						{ 0.72, 0.42, 0.8, "fireball_sheet", 1.6, 20, false },
						{ 1.05, 0.08, 0.8, "flame_sheet", 1.8, 22, false },
					}
					if Inferno.on("L2") then
						for i, pr in PROF do
							local u, zf, wk, sprite, size, rate, dark = pr[1], pr[2], pr[3], pr[4], pr[5], pr[6], pr[7]
							local barrel = sprite == "fireball_sheet"
							size *= 1.45
							rate *= 1.2
							local p = Inferno.holder(base * TURN, life + 1.2, v(0.6, 0.5, W * wk))
							local spec = {
								sprite = sprite,
								shape = Enum.ParticleEmitterShape.Box,
								speed = NumberRange.new(2, 5),
								accel = v(0, if barrel then 2 else 9, 0) + look * (if dark then 0 else 6),
								lifetime = NumberRange.new(0.26, 0.42),
								size = Fx_seq({ { 0, size * 0.6 }, { 0.3, size, size * 0.25 }, { 1, size * 0.5 } }),
								color = TSU_FIRE,
								bright = if barrel then 4.5 else 2.4,
								orient = Enum.ParticleOrientation.FacingCameraWorldUp,
								rotation = NumberRange.new(-16, 16),
								rotSpeed = NumberRange.new(-20, 20),
							}
							if barrel then
								spec.color = ColorSequence.new(Inferno.WHITE_HOT, Inferno.GOLD)
								spec.emit = 0.6
							end
							local e = Inferno.emitter(p, spec)
							local twin = dark
								and Inferno.emitter(p, {
									sprite = "flame_roar_sheet",
									shape = Enum.ParticleEmitterShape.Box,
									speed = NumberRange.new(1, 3),
									accel = v(0, 7, 0),
									lifetime = NumberRange.new(0.4, 0.55),
									size = Fx_seq({ { 0, size * 0.8 }, { 0.4, size * 1.3 }, { 1, size } }),
									color = Inferno.INK,
									z = -0.6,
									transparency = Fx_seq({ { 0, 0.45 }, { 0.6, 0.55 }, { 1, 1 } }),
									orient = Enum.ParticleOrientation.FacingCameraWorldUp,
									rotation = NumberRange.new(-16, 16),
									rotSpeed = NumberRange.new(0),
								})
							run(travel + 0.12, function(t)
								local h = rise(t)
								p.CFrame = onWave(t, u, zf)
								local k = clamp01(h) * (0.8 + 0.2 * math.noise(t * 7, i))
								e.Rate = rate * k * wk
								if twin then
									twin.Rate = 10 * k
								end
							end, function()
								e.Rate = 0
								if twin then
									twin.Rate = 0
								end
							end)
						end
					end

					-- smoke rising off the back of the crest, embers and ash thrown off the lip
					if Inferno.on("L4") then
						local p = Inferno.holder(base, life + 2.5, v(W * 0.8, 0.6, 1))
						local smoke = Inferno.emitter(p, {
							sprite = "dark_smoke_sheet",
							ramp = "smoke",
							shape = Enum.ParticleEmitterShape.Box,
							speed = NumberRange.new(2, 5),
							accel = v(0, 6, 0) - look * 2,
							lifetime = NumberRange.new(1.2, 1.9),
							size = Fx_seq({ { 0, 3 }, { 1, 7 } }),
							color = Inferno.SMOKE,
							transparency = Fx_seq({ { 0, 1 }, { 0.1, 0.35 }, { 0.7, 0.55 }, { 1, 1 } }),
							rotSpeed = NumberRange.new(-15, 15),
							z = -1.2,
						})
						local q = Inferno.holder(base, life + 2.5, v(W * 0.9, 0.4, 0.4))
						local ash = Inferno.emitter(q, {
							sprite = "embers",
							shape = Enum.ParticleEmitterShape.Box,
							speed = NumberRange.new(6, 14),
							spread = Vector2.new(30, 30),
							accel = v(0, 3, 0),
							drag = 1,
							lifetime = NumberRange.new(0.8, 1.5),
							size = Fx_seq({ { 0, 0.45 }, { 1, 0.1 } }),
							color = Inferno.LICK,
							emit = 1,
							bright = 5,
						})
						run(travel, function(t)
							local h = rise(t)
							p.CFrame = onWave(t, -0.6, 0.85)
							local lip = onWave(t, 0.95, 0.75).Position
							q.CFrame = CFrame.lookAt(lip, lip + look + v(0, 0.8, 0))
							smoke.Rate = 18 * clamp01(h)
							ash.Rate = 60 * clamp01(h)
						end, function()
							smoke.Rate, ash.Rate = 0, 0
						end)
					end

					-- the ground at the toe: fissures, heaved flagstones, dust, and the scorch it leaves
					local done = 0
					run(travel, function(t)
						local d = front(t)
						while done + 2.4 < d and done < L do
							done += 2.4
							local at = base * CFrame.new(rr(-W * 0.35, W * 0.35), 0, -done)
							local g = ground(at.Position)
							if Inferno.on("L3") and rng:NextNumber() < 0.8 then
								local to = (at * CFrame.new(rr(-1.5, 1.5), 0, -rr(1, 3))).Position
								to = ground(to) + v(0, 0.2, 0)
								local up = rr(1.5, 3.5)
								Inferno.thrown("fm_plate" .. rng:NextInteger(1, 3), function(tt)
									local x = clamp01(tt / 0.7)
									return g:Lerp(to, x) + v(0, up * 4 * x * (1 - x), 0)
								end, 0.7, { scale = rr(0.9, 1.4), cool = 0.6, spin = 0.5 })
							end
							Inferno.flat("L1", g + v(0, 0.05, 0), 1, {
								sprite = "scorch_soot",
								ramp = "smoke",
								lifetime = NumberRange.new(2.6),
								size = Inferno.snap(rr(3, 4.5), 0.1),
								color = Fx.cseq({
									{ 0, Color3.fromRGB(255, 140, 60) },
									{ 0.15, Color3.fromRGB(90, 28, 12) },
									{ 1, Color3.fromRGB(16, 11, 10) },
								}),
								bright = 1.6,
								transparency = Fx_seq({ { 0, 0.05 }, { 0.85, 0.3 }, { 1, 1 } }),
								rotSpeed = NumberRange.new(0),
							}, 3)
							Inferno.puff("L4", CFrame.new(g + v(0, 0.4, 0)), 3, {
								sprite = "ground_dust_sheet",
								ramp = "smoke",
								speed = NumberRange.new(4, 9),
								spread = Vector2.new(70, 20),
								drag = 2,
								lifetime = NumberRange.new(0.6, 1),
								size = Fx_seq({ { 0, 1.5 }, { 1, 3.5 } }),
								color = Inferno.SMOKE,
								transparency = Fx_seq({ { 0, 1 }, { 0.1, 0.4 }, { 1, 1 } }),
							}, 2)
						end
					end)
					task.delay(0.05, function()
						for i = -1, 1 do
							local from = feet + look * 2 + f.RightVector * i * 3.5
							Inferno.cracks(from, (look + f.RightVector * i * 0.12).Unit, L - 3, { life = 2.4 }):set(1)
						end
					end)

					-- the light rides the crest and lights the ground ahead; heat haze behind the lip (glass refracts)
					if Inferno.on("L5") then
						local p = Inferno.holder(base, life + 0.2)
						local l = Instance.new("PointLight")
						l.Color, l.Range, l.Shadows = Color3.fromRGB(255, 160, 90), 26, false
						l.Parent = p
						local s = Instance.new("SpotLight")
						s.Color, s.Range, s.Angle, s.Face, s.Shadows =
							Color3.fromRGB(255, 150, 80), 24, 80, Enum.NormalId.Front, false
						s.Parent = p
						run(life, function(t)
							local h = rise(t)
							p.CFrame = CFrame.lookAt(
								onWave(t, 0.6, 0.55).Position,
								onWave(t, 0.6, 0.55).Position + look - v(0, 0.5, 0)
							)
							local k = clamp01(h)
								* (1 - clamp01((t - travel) / 0.35))
								* (0.85 + 0.15 * math.noise(t * 9, 4.2))
							l.Brightness, s.Brightness = 3.2 * k, 2.4 * k
						end)
					end
					-- (no glass heat-haze sheet: in daylight a Glass part reads as a pale pane over the wave, 12-11 take)

					-- every body in the wave's path is struck when the front reaches it (the server's Wave delay):
					-- a burst on the body, flames clinging to it for a moment, sparks thrown with the push
					local box = base * CFrame.new(0, 3, -L / 2 - 1)
					local params = OverlapParams.new()
					params.FilterType = Enum.RaycastFilterType.Exclude
					params.FilterDescendantsInstances = { model, Fx.folder() }
					local seen = {}
					for _, part in workspace:GetPartBoundsInBox(box, v(W, 8, L + 2), params) do
						local m = part:FindFirstAncestorOfClass("Model")
						while m and m.Parent and not m:FindFirstChildOfClass("Humanoid") do
							m = m.Parent:FindFirstAncestorOfClass("Model")
						end
						if m and not seen[m] and m ~= model then
							seen[m] = true
							local along = (m:GetPivot().Position - feet):Dot(look)
							task.delay(math.clamp((along - 2) / speed, 0, travel), function()
								if not m.Parent then
									return
								end
								local at = m:GetPivot().Position
								Inferno.burst(at + v(0, 1, 0), 2.2, { life = 0.32, n = 2 })
								Inferno.sparks(at + v(0, 1, 0), look + v(0, 0.6, 0), 10, { s0 = 20, s1 = 45 })
								Inferno.embers(at + v(0, 1, 0), 10, { s0 = 4, s1 = 12 })
								H.kick(model, at, 0.25, false)
								if Inferno.on("L2") then
									local hp = Inferno.holder(CFrame.new(at), 1.4, v(1.6, 3, 1.6))
									local cling = Inferno.emitter(hp, {
										sprite = "flame_sheet",
										shape = Enum.ParticleEmitterShape.Box,
										speed = NumberRange.new(1, 3),
										accel = v(0, 8, 0),
										lifetime = NumberRange.new(0.3, 0.45),
										size = Fx_seq({ { 0, 0.8 }, { 0.3, 1.5 }, { 1, 0.5 } }),
										color = Inferno.BODY,
										bright = 3,
										orient = Enum.ParticleOrientation.FacingCameraWorldUp,
										rotation = NumberRange.new(-10, 10),
										rotSpeed = NumberRange.new(0),
									})
									run(1.1, function(t)
										if m.Parent then
											hp.CFrame = m:GetPivot()
										end
										cling.Rate = 40 * (1 - t / 1.1)
									end, function()
										cling.Rate = 0
									end)
								end
							end)
						end
					end

					-- the break: the crest collapses forward, a crown of lava, rock flung, a rolling smoke burst
					task.delay(travel, function()
						local endp = base * CFrame.new(0, 0, -L)
						local eg = ground(endp.Position)
						sfx("FM_Tsunami_Crash", endp.Position, model)
						H.kick(model, eg, 0.4, false)
						Inferno.light(eg + v(0, 4, 0), { peak = 3, range = 22, fall = 0.6 })
						for i = -1, 1 do
							Inferno.solid(
								"fm_splash",
								ground((endp * CFrame.new(i * 3.6, 0, rr(-0.5, 0.5))).Position),
								{
									scale = rr(1.3, 1.8) * (if i == 0 then 1.2 else 0.9),
									rise = 0.08,
									hold = 0.25,
									sink = 0.45,
								}
							)
						end
						Inferno.droplets(eg + v(0, 3, 0), 16, { s0 = 14, s1 = 28, cone = 55 })
						for _ = 1, 3 do
							Inferno.burst(
								(endp * CFrame.new(rr(-4, 4), rr(2, 5), rr(-1, 1))).Position,
								rr(2, 3),
								{ life = 0.3 }
							)
						end
						for i = 1, 6 do
							local from = (endp * CFrame.new(rr(-4, 4), 1.5, 0)).Position
							local to = (endp * CFrame.new(rr(-7, 7), 0, -rr(2, 7))).Position
							to = ground(to) + v(0, 0.3, 0)
							local up = rr(4, 8)
							Inferno.thrown("fm_chunk" .. (1 + i % 3), function(t)
								local x = clamp01(t / 0.65)
								return from:Lerp(to, x) + v(0, up * 4 * x * (1 - x), 0)
							end, 0.65, { scale = rr(0.9, 1.4), cool = 0.7, spin = 0.8 })
						end
						Inferno.smoke(eg + v(0, 2, 0), 8, 3, { s0 = 6, s1 = 12, accel = look * 4 + v(0, 3, 0) })
						-- aftermath: the path burns down and cools; molten formations left where the wave dragged
						local mid = base * CFrame.new(0, 0, -L / 2)
						Inferno.cool(mid.Position, v(W * 0.7, 0.5, L - 4), 2.6, { flame = 1.1, turn = base.Rotation })
						for i = 1, 3 do
							local at = base * CFrame.new(rr(-W * 0.3, W * 0.3), 0, -(L * i / 4 + rr(-2, 2)))
							Inferno.solid("fm_molten", ground(at.Position), {
								scale = rr(0.8, 1.2),
								rise = 0.2,
								hold = 2.2,
								sink = 0.8,
								turn = base.Rotation * CFrame.Angles(0, rr(-0.6, 0.6), 0),
							})
						end
					end)
				end,
			},
			Release = {
				function(model)
					-- the follow-through: the staff held high at the wave, the crystal flares once
					Inferno.crystal(H.crystal(model), 1.1)
					state[model] = nil
				end,
			},
		}
	end

	-- ---------------------------------------------------------------- Solar Cataclysm (held signature)
	local suns = setmetatable({}, { __mode = "k" })
	local function solarCharge(model)
		local feet = H.feet(model)
		Inferno.seal(feet, 3.2, { kind = "runes", life = 2.0, spin = 25, bright = 2.6 })
		Inferno.dim(1.4, 2.4, 1.4, 0.45)
		-- a spiral of flame at the feet tightening
		Inferno.spiral(feet + v(0, 0.3, 0), Vector3.yAxis, 3.2, 0.4, 2.5, { life = 1.4, width = 0.26 })
		local function headPos()
			return H.crystal(model) + v(0, 1.4, 0)
		end
		local sun = nil
		local looped = false
		local h = {}
		local hum = sfx("FM_Solar_Charge", headPos(), model, { loop = true })
		function h:set(k)
			if k > 0.37 and sun == nil then
				sun = Inferno.sun(headPos(), 0.6)
				suns[model] = sun
			end
			if k > 0.37 and not looped then
				looped = true
				Inferno.loops(headPos, 1.6, 3, 1.4)
			end
			if sun then
				local r = 0.6 + 2.6 * clamp01((k - 0.37) / 0.63)
				sun:grow(r)
				sun.part.CFrame = CFrame.new(headPos() + v(0, r * 0.4, 0))
			end
			if k >= 1 and not h.full then
				h.full = true
				Inferno.crystal(H.crystal(model), 2.4)
				Inferno.light(headPos(), { peak = 3, range = 18, fall = 0.4 })
			end
		end
		function h:stop(released: boolean?)
			if hum then
				hum:stop(0.08)
			end
			-- a hold let go too early (the G tap that becomes the Tsunami): the sun goes out, never left burning
			if not released and sun then
				sun:stop(0.25, true)
				if suns[model] == sun then
					suns[model] = nil
				end
			end
		end
		return h
	end

	local function solar()
		return {
			Release = {
				function(model)
					Inferno.contact(H.crystal(model) + v(0, 1.4, 0), 1.3)
					if H.cine then
						H.cine(model, "Solar", H.aim(model, N.solarReach))
					end
				end,
			},
			Hit = {
				function(model)
					local sun = suns[model]
					suns[model] = nil
					local aim = H.aim(model, N.solarReach)
					local g = v(aim.X, floorY(aim), aim.Z)
					local from = if sun then sun.part.Position else H.crystal(model) + v(0, 2, 0)
					if sun == nil then
						sun = Inferno.sun(from, 2.4)
					end
					local r0 = sun.radius
					H.kick(model, g, 0.4, false)
					H.hitstop(model, 7) -- the 0.12 s hold on the sun leaving the staff (cutscene-designer move beat)
					local stop = g + v(0, 3 + r0, 0)
					local flight, land = N.solarFlight, N.solarLand
					local fall = sfx("FM_Solar_Release", from, model)
					-- a shadow growing on the ground under it (the threat)
					Inferno.flat("L1", g + v(0, 0.06, 0), 1, {
						sprite = "void_core",
						lifetime = NumberRange.new(land),
						size = Fx_seq({ { 0, 2 }, { 1, N.solarRadius * 1.6 } }),
						color = Inferno.INK,
						transparency = Fx_seq({ { 0, 1 }, { 0.5, 0.4 }, { 1, 0.2 } }),
						rotSpeed = NumberRange.new(0),
					}, land + 0.2)
					Inferno.ribbon({
						life = flight + 0.15,
						width = r0 * 0.28,
						bright = 3,
						segs = 8,
						path = function(s, t)
							local tt = math.max(0, t - (1 - s) * 0.18)
							local x = clamp01(tt / flight)
							local arc = math.sin(math.pi * x) * 4
							return from:Lerp(stop, Fx_outCubic(x)) + v(0, arc, 0)
						end,
						window = function(t)
							return if t < flight then 0 else clamp01((t - flight) / 0.15), 1
						end,
					})
					run(land, function(t)
						if sun.part.Parent == nil then
							return true
						end
						if t < flight then
							local x = clamp01(t / flight)
							sun.part.CFrame =
								CFrame.new(from:Lerp(stop, Fx_outCubic(x)) + v(0, math.sin(math.pi * x) * 4, 0))
						elseif t < flight + 0.05 then
							sun:grow(r0 * (1 + 0.5 * (t - flight) / 0.05)) -- swells (2-3 frames)
						else
							-- collapse: pulled inward, the screen dims for the dark beat
							local c = clamp01((t - flight - 0.05) / (land - flight - 0.05))
							sun:grow(r0 * 1.5 * (1 - 0.85 * c))
						end
					end)
					task.delay(flight + 0.05, function()
						Inferno.dim(0.04, 0.08, 0.1, 0.6)
						Inferno.loops(function()
							return sun.part.Position
						end, r0 * 1.4, 4, land - flight - 0.05)
					end)
					-- the detonation on the damage frame
					task.delay(land, function()
						sun:stop(0.05, true)
						Inferno.impactFrames(2)
						Inferno.grade(4, 1, 0.35)
						H.kick(model, g, 1, true)
						if fall then
							fall:stop(0.03)
						end
						sfx("FM_Solar_Impact", g, model)
						local R = N.solarRadius
						Inferno.contact(g + v(0, 2.5, 0), 3)
						-- the dome of thin arching strokes (blender-3d-modeler arches), never a globe
						for i = 1, 7 do
							local yaw = i / 7 * TAU + rr(-0.2, 0.2)
							local lean = rr(-0.25, 0.25)
							local function archScale(x)
								return R * (0.45 + 0.55 * Fx_outExpo(x / 0.3))
							end
							-- the arch lies in its XY plane, pivot at its bbox centre (0.625 of its radius up)
							Inferno.sheet(
								"fm_arch",
								function(_, x)
									return CFrame.new(g)
										* CFrame.Angles(0, yaw, 0)
										* CFrame.Angles(lean, 0, 0)
										* CFrame.new(0, 0.625 * archScale(x), 0)
								end,
								rr(0.45, 0.6),
								{
									delay = rr(0, 0.04),
									color = Inferno.GOLD,
									scale = function(_, x)
										return archScale(x)
									end,
									tint = function(_, x)
										return Inferno.GOLD:Lerp(Inferno.RED, x)
									end,
								}
							)
						end
						-- the tower and the violent body, black twin behind
						Inferno.burst(g + v(0, 3, 0), R * 0.45, { life = 0.45, n = 3, bright = 5 })
						Inferno.puff("L2", CFrame.new(g), 7, {
							sprite = "flame_roar_sheet",
							box = v(R * 0.6, 1, R * 0.6),
							shape = Enum.ParticleEmitterShape.Box,
							speed = NumberRange.new(50, 95),
							drag = 2.2,
							spread = Vector2.new(14, 14),
							accel = v(0, 28, 0),
							lifetime = NumberRange.new(0.45, 0.7),
							size = Fx_seq({ { 0, R * 0.4 }, { 0.3, R * 0.65 }, { 1, R * 0.7 } }),
							color = Inferno.BODY,
							bright = 3,
							orient = Enum.ParticleOrientation.FacingCameraWorldUp,
							rotation = NumberRange.new(-6, 6),
							rotSpeed = NumberRange.new(-10, 10),
						}, 2)
						-- 2-3 thin broken shock rings, a shockwave lying flat
						for i = 1, 3 do
							task.delay((i - 1) * 0.03, function()
								Inferno.flat("L4", g + v(0, 0.3 + i * 0.1, 0), 1, {
									sprite = "shock_rings",
									lifetime = NumberRange.new(0.16),
									size = Inferno.snap(R * (1.6 + 0.35 * i), 0.2, R * 0.6),
									color = Inferno.BURN,
									emit = 0.3,
									bright = 2,
									transparency = Fx_seq({ { 0, 0 }, { 0.5, 0.2 }, { 1, 1 } }),
								}, 0.6)
							end)
						end
						Inferno.crater(g, R * 0.45, { life = 4, chunks = 5, chips = 18, peak = 7 })
						-- the crater ring (blender-3d-modeler), glowing then cooling unevenly
						Inferno.solid("fm_crater", g + v(0, 0.02, 0), {
							scale = R / 10,
							rise = 0.05,
							hold = 3.0,
							sink = 0.6,
							turn = CFrame.Angles(0, rr(0, TAU), 0),
						})
						-- slab shards flung low, the mushroom plume, embers big enough to read from far
						Inferno.smoke(g + v(0, 3, 0), 6, R * 0.3, {
							s0 = 14,
							s1 = 24,
							spread = Vector2.new(15, 15),
							accel = v(2, 6, 0.6),
							l0 = 2.2,
							l1 = 3.2,
							alpha = 0.2,
						})
						Inferno.embers(g + v(0, 2, 0), 30, { s0 = 10, s1 = 30, size = 0.9, l0 = 1.4, l1 = 2.6 })
						Inferno.sparks(
							g + v(0, 1.5, 0),
							Vector3.yAxis,
							30,
							{ spread = Vector2.new(80, 80), s0 = 40, s1 = 110, size = 1.6 }
						)
						Inferno.cool(g, v(R * 1.1, 0.5, R * 1.1), 3.2, { flame = 1.6 })
						Inferno.light(
							g + v(0, 4, 0),
							{ peak = 5, range = 28, hold = 0.08, fall = 1.2, color = Color3.fromRGB(255, 182, 120) }
						)
					end)
				end,
			},
		}
	end

	-- ---------------------------------------------------------------- Flame Step
	local function step()
		local startPos, startLook
		return {
			Windup = {
				function(model)
					local f = H.frame(model)
					startPos, startLook = H.feet(model), v(f.LookVector.X, 0, f.LookVector.Z).Unit
					sfx("FM_Step", startPos, model)
					Inferno.crystal(H.crystal(model), 1.4)
					-- the burst of flame petals where she stood, with ink twins
					Inferno.puff("L2", CFrame.new(startPos + v(0, 2.2, 0)), 14, {
						sprite = "fire_flicks",
						box = v(1.4, 4, 1.4),
						shape = Enum.ParticleEmitterShape.Box,
						speed = NumberRange.new(8, 18),
						drag = 4,
						spread = Vector2.new(180, 180),
						lifetime = NumberRange.new(0.3, 0.45),
						size = Fx_seq({ { 0, 1.2 }, { 1, 0.3 } }),
						color = Inferno.LICK,
						bright = 3,
						orient = Enum.ParticleOrientation.VelocityParallel,
						rotation = NumberRange.new(0),
						rotSpeed = NumberRange.new(0),
					}, 1)
					Inferno.burst(startPos + v(0, 2, 0), 1.6, { life = 0.28 })
					-- sparks kicked back off the launch, embers left hanging where she stood
					Inferno.sparks(
						startPos + v(0, 1, 0),
						-startLook + v(0, 0.4, 0),
						16,
						{ s0 = 30, s1 = 60, size = 1.4 }
					)
					Inferno.embers(startPos + v(0, 1.5, 0), 16, { s0 = 3, s1 = 9, size = 0.7, box = v(1.4, 2.5, 1.4) })
					H.dash(model, N.stepDistance, N.stepTime)
					-- the low streak along the ground (white head cooling to amber) and the carpet laid on the path
					local a, b = startPos + v(0, 0.5, 0), startPos + startLook * N.stepDistance + v(0, 0.5, 0)
					Inferno.ribbon({
						life = N.stepTime + 0.25,
						width = 0.9,
						bright = 3.4,
						segs = 8,
						path = function(s, t)
							local head = clamp01(t / N.stepTime)
							return a:Lerp(b, head * s)
						end,
						window = function(t)
							return clamp01((t - N.stepTime) / 0.25), 1
						end,
					})
					task.delay(N.stepTime * 0.5, function()
						local mid = startPos + startLook * (N.stepDistance / 2)
						Inferno.cool(
							mid,
							v(1.6, 0.4, N.stepDistance),
							N.stepBurn,
							{ flame = 0.9, turn = CFrame.lookAt(Vector3.zero, startLook).Rotation }
						)
					end)
				end,
			},
			Hit = {
				function(model)
					local p = H.feet(model)
					-- she lands in a short flame column that drops
					Inferno.puff("L2", CFrame.new(p + v(0, 0.4, 0)), 4, {
						sprite = "flame_sheet",
						box = v(0.8, 0.3, 0.8),
						shape = Enum.ParticleEmitterShape.Box,
						speed = NumberRange.new(18, 26),
						drag = 3,
						accel = v(0, 4, 0),
						lifetime = NumberRange.new(0.25, 0.35),
						size = Fx_seq({ { 0, 1.6 }, { 0.3, 2.6 }, { 1, 1 } }),
						color = Inferno.BURN,
						bright = 3,
						orient = Enum.ParticleOrientation.FacingCameraWorldUp,
						rotation = NumberRange.new(-5, 5),
						rotSpeed = NumberRange.new(0),
					}, 1)
					Inferno.flat("L4", p + v(0, 0.2, 0), 1, {
						sprite = "shock_rings",
						lifetime = NumberRange.new(0.18),
						size = Inferno.snap(4.5, 0.2, 1),
						color = Inferno.BURN,
						emit = 0.6,
						bright = 3,
						transparency = Fx_seq({ { 0, 0.1 }, { 0.5, 0.3 }, { 1, 1 } }),
					}, 0.5)
					Inferno.embers(p + v(0, 0.5, 0), 18, { s0 = 5, s1 = 12, size = 0.7 })
					Inferno.sparks(
						p + v(0, 0.6, 0),
						Vector3.yAxis,
						12,
						{ s0 = 25, s1 = 50, spread = Vector2.new(70, 70) }
					)
					-- the landing ring (blender-3d-modeler fm_ring), flat on the ground, opening and thinning out
					Inferno.sheet(
						"fm_ring",
						function(t)
							return CFrame.new(p + v(0, 0.2, 0)) * CFrame.Angles(0, t * 4, 0)
						end,
						0.6,
						{
							color = Inferno.WHITE_HOT,
							scale = function(_, x)
								local r = 1 + 4 * Fx_outCubic(x)
								return v(r, 1.6, r)
							end,
							tint = function(_, x)
								return Inferno.WHITE_HOT:Lerp(Inferno.AMBER, x)
							end,
						}
					)
					Inferno.light(p + v(0, 2, 0), { peak = 1.8, range = 10, fall = 0.3 })
				end,
			},
		}
	end

	-- ---------------------------------------------------------------- Fire Vortex
	local function vortex()
		local centre
		return {
			Windup = {
				function(model)
					centre = H.aim(model, N.vortexReach)
					centre = v(centre.X, floorY(centre), centre.Z)
					Inferno.seal(centre, N.vortexRadius * 0.55, { kind = "minimal", life = 0.6, spin = 120 })
					sfx("FM_Vortex_Start", centre, model)
					Inferno.flat("L1", centre + v(0, 0.1, 0), 1, {
						sprite = "fire_swirl_light",
						lifetime = NumberRange.new(2.4),
						size = Inferno.snap(N.vortexRadius * 1.5, 0.15, 2),
						color = Inferno.MAGMA,
						emit = 0.3,
						bright = 2.2,
						rotSpeed = NumberRange.new(-260),
						transparency = Fx_seq({ { 0, 0.2 }, { 0.8, 0.35 }, { 1, 1 } }),
					}, 2.6)
				end,
			},
			Hit = {
				function(model)
					local c = centre or H.aim(model, N.vortexReach)
					local life = 0.3 + N.vortexInterval * N.vortexPulses + 0.6
					Inferno.crystal(H.crystal(model), 1.4)
					-- the funnel: thin torn strokes twisting (ribbons on a widening helix) and flame tongues on a cone
					for i = 1, 4 do
						local a0 = i / 4 * TAU
						Inferno.ribbon({
							life = life,
							width = 0.2,
							bright = 2.4,
							segs = 10,
							core = false,
							path = function(s, t)
								local ang = a0 - t * 9 - s * 5.5
								local r = 0.6 + s * 3.4 + 0.3 * math.sin(t * 7 + i)
								return c + v(math.cos(ang) * r, s * 9, math.sin(ang) * r)
							end,
							window = function(t, _x)
								local open = Fx_outExpo(clamp01(t / 0.06))
								local unwind = clamp01((t - (life - 0.7)) / 0.7)
								return 0, open * (1 - unwind * 0.9)
							end,
							color = function(_, x)
								return Inferno.GOLD:Lerp(Inferno.AMBER, x * 0.8)
							end,
						})
					end
					-- broken rings (blender-3d-modeler fm_ring) spinning at the funnel's foot, one climbing it
					for i = 1, 3 do
						Inferno.sheet(
							"fm_ring",
							function(t)
								local climb = if i == 3 then 8 * clamp01(t / life) else 0.3 + 0.5 * i
								return CFrame.new(c + v(0, climb, 0))
									* CFrame.Angles(0, t * (if i % 2 == 0 then -6 else 7), 0)
							end,
							life,
							{
								delay = 0.05 * i,
								color = Inferno.AMBER,
								scale = function(t, x)
									local r = if i == 3
										then 0.8 + 3.2 * x
										else (1.8 + 0.9 * i) * Fx_outCubic(clamp01(t / 0.2))
									return v(r, 1, r)
								end,
								fade = function(_, x)
									return if x < 0.8 then 0.85 else 0.85 * (1 - (x - 0.8) / 0.2)
								end,
							}
						)
					end
					if Inferno.on("L2") then
						local p = Inferno.holder(CFrame.new(c + v(0, 0.4, 0)), life + 1.2, v(2, 0.4, 2))
						local tongues = Inferno.emitter(p, {
							sprite = "flames_variety",
							shape = Enum.ParticleEmitterShape.Cylinder,
							speed = NumberRange.new(16, 24),
							accel = v(0, 6, 0),
							lifetime = NumberRange.new(0.35, 0.5),
							size = Fx_seq({ { 0, 1 }, { 0.4, 2.2 }, { 1, 0.6 } }),
							color = Inferno.LICK,
							bright = 3,
							orient = Enum.ParticleOrientation.FacingCameraWorldUp,
							rotation = NumberRange.new(-14, 14),
							rotSpeed = NumberRange.new(0),
							spread = Vector2.new(12, 12),
						})
						tongues.Rate = 70
						task.delay(life - 0.6, function()
							tongues.Rate = 0
						end)
					end
					-- pulses on the server's clock: a tighter twist, sparks at the base, debris pulled in on spirals
					for k = 1, N.vortexPulses do
						task.delay((k - 1) * N.vortexInterval, function()
							sfx("FM_Vortex_Pulse", c, model, { speed = 0.94 + 0.03 * k })
							Inferno.spiral(
								c + v(0, 4, 0),
								Vector3.yAxis,
								2.6,
								8,
								1.6,
								{ life = 0.3, width = 0.12, dir = -1 }
							)
							Inferno.sparks(
								c + v(0, 0.5, 0),
								Vector3.yAxis,
								10,
								{ spread = Vector2.new(80, 80), s0 = 20, s1 = 40 }
							)
							Inferno.puff("L4", CFrame.new(c + v(0, 1, 0)), 10, {
								sprite = "rubble",
								ramp = "char",
								box = v(N.vortexRadius * 2, 2, N.vortexRadius * 2),
								shape = Enum.ParticleEmitterShape.Cylinder,
								inOut = Enum.ParticleEmitterShapeInOut.Inward,
								speed = NumberRange.new(10, 18),
								lifetime = NumberRange.new(0.4, 0.55),
								accel = v(0, 14, 0),
								size = Fx_seq({ { 0, 0.6 }, { 1, 0.3 } }),
								color = Inferno.MAGMA,
								rotSpeed = NumberRange.new(-300, 300),
							}, 1.2)
							Inferno.light(c + v(0, 3, 0), { peak = 2.2, range = 14, fall = 0.25 })
						end)
					end
					task.delay(life - 0.6, function()
						sfx("FM_Vortex_End", c, model)
						Inferno.smoke(c + v(0, 3, 0), 5, 1.8, { s0 = 2, s1 = 5, accel = v(1.5, 3, 0.5) })
					end)
				end,
			},
		}
	end

	-- ---------------------------------------------------------------- Inferno Barrier
	local function barrier()
		return {
			Windup = {
				function(model)
					local feet = H.feet(model)
					Inferno.seal(feet, 3, { kind = "geo", life = 0.8, spin = 60 })
					Inferno.spiral(function()
						return H.feet(model) + v(0, 2.6, 0)
					end, Vector3.yAxis, 1.6, 5, 2.2, { life = 0.3, width = 0.22 })
				end,
			},
			Hit = {
				function(model)
					local shield = N.barrierShield
					Inferno.crystal(H.crystal(model), 1.6)
					-- three crossed rings (blender-3d-modeler ring sheets): snap open, turn slowly, flicker, break at the end
					local tilts =
						{ CFrame.Angles(0.35, 0, 0), CFrame.Angles(-0.35, 1.05, 0), CFrame.Angles(0.2, 2.1, 0.55) }
					for i, tilt in tilts do
						Inferno.sheet(
							"fm_ring",
							function(t)
								return CFrame.new(H.feet(model) + v(0, 2.8, 0))
									* CFrame.Angles(0, t * (1.6 + 0.5 * i) * (i % 2 == 0 and -1 or 1), 0)
									* tilt
							end,
							shield + 0.3,
							{
								color = Color3.fromRGB(250, 192, 132),
								scale = function(t)
									return 3.4 * (0.6 + 0.4 * Fx_outExpo(clamp01(t / 0.05)))
								end,
								fade = function(t)
									return 0.5 + 0.2 * math.noise(t * 8, i)
								end,
							}
						)
					end
					-- the outward burst ring and the pulses running out along the floor
					local function ringOut(scale, life)
						local p = H.feet(model)
						Inferno.flat("L2", p + v(0, 0.2, 0), 1, {
							sprite = "fire_ring",
							lifetime = NumberRange.new(life),
							size = Inferno.snap(N.barrierRadius * 2 * scale, 0.35, 2),
							color = Inferno.BODY,
							bright = 3,
							rotSpeed = NumberRange.new(40),
							transparency = Fx_seq({ { 0, 0 }, { 0.35, 0.15 }, { 0.6, 1 }, { 1, 1 } }),
						}, life + 0.3)
						Inferno.flat("L4", p + v(0, 0.3, 0), 1, {
							sprite = "shock_rings",
							lifetime = NumberRange.new(life * 0.6),
							size = Inferno.snap(N.barrierRadius * 2.1 * scale, 0.3, 2),
							color = Inferno.BURN,
							emit = 0.6,
							bright = 3.4,
						}, life)
						Inferno.light(p + v(0, 2, 0), { peak = 1.2, range = 10, fall = 0.3 })
					end
					ringOut(1, 0.45)
					sfx("FM_Barrier_Ignite", H.feet(model), model)
					local hold = sfx("FM_Barrier_Hum", H.feet(model), model, { loop = true })
					for _, at in N.barrierPulses do
						task.delay(at, function()
							ringOut(0.9, 0.4)
							sfx("FM_Barrier_Pulse", H.feet(model), model)
						end)
					end
					-- embers drifting while it holds, the floor ring cooling with smoke at the end
					Inferno.cool(H.feet(model), v(6, 0.4, 6), shield, { flame = 0.8 })
					-- flame licks running round the ring the whole time it holds (the shield is alive between pulses)
					for k = 1, 2 do
						local a0 = k * math.pi
						Inferno.ribbon({
							life = shield,
							width = 0.22,
							bright = 2,
							segs = 8,
							core = false,
							path = function(s, t)
								local ang = a0 + t * 3.2 + s * 1.6
								local p = H.feet(model)
								return p
									+ v(math.cos(ang) * 3.4, 0.4 + 0.5 * math.sin(s * math.pi), math.sin(ang) * 3.4)
							end,
							window = function(_, x)
								return 0, if x < 0.9 then 1 else 1 - (x - 0.9) / 0.1
							end,
						})
					end
					task.delay(shield, function()
						if hold then
							hold:stop(0.4)
						end
						local p = H.feet(model)
						for _ = 1, 6 do
							local a = rr(0, TAU)
							Inferno.crescent(
								CFrame.new(p + v(math.cos(a) * 3, rr(1.5, 4), math.sin(a) * 3))
									* CFrame.Angles(rr(-1, 1), a, rr(-1, 1)),
								rr(0.6, 1),
								{ life = rr(0.15, 0.22) }
							)
						end
						Inferno.smoke(p + v(0, 0.6, 0), 4, 1.4, { box = v(6, 0.5, 6), s0 = 1, s1 = 3 })
					end)
				end,
			},
		}
	end

	-- ---------------------------------------------------------------- Meteor Barrage
	local function meteors()
		local centre
		return {
			Windup = {
				function(model)
					centre = H.aim(model, N.meteorReach)
					centre = v(centre.X, floorY(centre), centre.Z)
					Inferno.seal(
						centre,
						N.meteorRadius * 0.5,
						{ kind = "minimal", life = 3.2, spin = 18, bright = 1.8 }
					)
				end,
			},
			Release = {
				function(model)
					local c = centre or H.aim(model, N.meteorReach)
					if H.cine then
						H.cine(model, "Meteors", c)
					end
					-- the rift: a spiral of torn flame opening 18 studs above, facing down
					local sky = c + v(0, 18, 0)
					sfx("FM_Meteor_Rift", sky, model)
					-- the sky darkens under the rift while it is open
					Inferno.dim(0.4, 2.6, 0.8, 0.4)
					Inferno.puff("L2", CFrame.new(sky) * CFrame.Angles(math.pi, 0, 0), 1, {
						sprite = "fire_swirl",
						speed = NumberRange.new(0.01),
						orient = Enum.ParticleOrientation.VelocityPerpendicular,
						lifetime = NumberRange.new(3.2),
						size = Fx_seq({ { 0, 2 }, { 0.08, 13 }, { 0.85, 14 }, { 1, 9 } }),
						color = Inferno.MAGMA,
						bright = 2.4,
						rotSpeed = NumberRange.new(-70),
						transparency = Fx_seq({ { 0, 0.3 }, { 0.1, 0.05 }, { 0.85, 0.2 }, { 1, 1 } }),
					}, 3.4)
					Inferno.puff("L2", CFrame.new(sky) * CFrame.Angles(math.pi, 0, 0), 1, {
						sprite = "void_core",
						speed = NumberRange.new(0.01),
						orient = Enum.ParticleOrientation.VelocityPerpendicular,
						lifetime = NumberRange.new(3.0),
						size = Fx_seq({ { 0, 1 }, { 0.1, 6 }, { 1, 5 } }),
						color = Inferno.INK,
						rotSpeed = NumberRange.new(40),
						z = 0.5,
					}, 3.2)
					Inferno.light(sky, { peak = 2.4, range = 30, hold = 2.6, fall = 0.6 })
				end,
			},
			Hit = {
				function(model)
					local c = centre or H.aim(model, N.meteorReach)
					local sky = c + v(0, 18, 0)
					Inferno.crystal(H.crystal(model), 1.6)
					for k = 1, N.meteorPulses do
						local landAt = N.meteorDelay + (k - 1) * N.meteorInterval
						local last = k == N.meteorPulses
						task.delay(math.max(0, landAt - 0.45), function()
							local a = rr(0, TAU)
							local rad = if last then 0.4 else rr(1.5, N.meteorRadius * 0.55)
							local g = c + v(math.cos(a) * rad, 0, math.sin(a) * rad)
							g = v(g.X, floorY(g), g.Z)
							local tilt = v(rr(-6, 6), 0, rr(-6, 6))
							local from = sky + tilt + v(rr(-2, 2), 0, rr(-2, 2))
							local scale = if last then 1.25 else rr(0.7, 0.95)
							sfx("FM_Meteor_Fall", g, model, { from = 0.1, volume = 0.8 })
							Inferno.meteor(from, g + v(0, scale * 0.8, 0), 0.45, scale, function()
								Inferno.crater(
									g,
									if last then 3.4 else rr(2.2, 2.8),
									{ life = 3, chunks = if last then 3 else 1 }
								)
								Inferno.cool(g, v(3, 0.4, 3), 2.6, { flame = 1 })
								H.kick(model, g, if last then 0.7 else 0.3, last)
								sfx("FM_Meteor_Impact", g, model, {
									speed = if last then 0.88 else rr(0.96, 1.06),
									volume = if last then 1.15 else 0.85,
								})
								if last then
									sfx("FM_Meteor_Tail", g, model)
								end
								if last then
									Inferno.grade(3, 0.9, 0.3)
								end
							end)
						end)
					end
				end,
			},
		}
	end

	-- ---------------------------------------------------------------- the table
	local makers = {
		Combo = combo,
		Eruption = eruption,
		Tsunami = tsunami,
		Solar = solar,
		Step = step,
		Vortex = vortex,
		Barrier = barrier,
		Meteors = meteors,
	}
	function M.make(name: string, s: number?)
		return makers[name](s or 1)
	end
	function M.charge(name: string, model)
		if name == "Eruption" then
			return eruptionCharge(model)
		elseif name == "Solar" then
			return solarCharge(model)
		end
		return nil
	end
	return M
end

return InfernoMoves
