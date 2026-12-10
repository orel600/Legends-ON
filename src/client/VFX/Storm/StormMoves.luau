--!nocheck
-- StormMoves: the Warrior's seven moves, one identity each (creative-work/warrior-aaa/vfx2/move_sheets.md).
-- Shared by the game (WarriorStorm.luau, on the WAAA clips the game plays) and the vfx-designer Baseplate kit
-- (KitWarrior), so the take that is filmed is the code that ships. Presentation only: nothing here deals damage,
-- sends anything or changes timing.
--
--   Z  a crescent along each swing's own path; the finisher cleaves the ground (crack line, shard spikes, dust)
--   X  a spear of light: one line through the target, a cone at the tip, speed lines along the body
--   C  helix arcs crawl up the blade while charging; the release is one flat ring cut at sword height
--   V  a blade field: orbiting crescent blades and spirals, a low tornado in two waves
--   B  the shout: a vertical flare up the body and air-pressure shells rising and widening
--   G  the sky sword falls on the mark: impact pillar, one controlled sigil, radial cracks, debris
--   F  a clash star on the blade, a flat spark fan, a brief ring of light round the blade
--
-- StormMoves.new(H) takes the host's helpers:
--   H.frame(model) -> CFrame (level, facing)      H.feet(model) -> Vector3 (floor under the hero)
--   H.root(model) -> BasePart?                    H.tip(model) -> Vector3     H.ends(model) -> hilt, tip
--   H.target(model, reach) -> Vector3             H.ground(p) -> Vector3 (the floor under p)
--   H.charge(model, k, secs)  the blade crackle   H.kick(model, at, strength, heavy)   H.hitstop(model, frames)
--   H.isLocal(model) -> boolean (the dark beat is the caster's own screen only)
-- and returns M: M.make(name, step?, final?) -> a fresh recipe { Marker = { fn, fn ... } } for one play (the n-th
-- firing of a marker calls the n-th fn), and M.charge(model) -> stop() for the held charge of C.

local Storm = require(script.Parent.Storm)
local V6 = require(script.Parent.V6)

local StormMoves = {}
local v = Vector3.new
local TAU = math.pi * 2
local rng = Random.new()
local function rr(a: number, b: number): number
	return rng:NextNumber(a, b)
end

-- the hero spins this way in WAAA_Whirlwind / WAAA_Spin_Release (+1 / -1: the rings and orbits follow it)
local SPIN = -1

-- per combo step: the swing plane's roll (degrees) and the sweep (from -> to, degrees round the plane; 0 = right,
-- 90 = straight ahead, 180 = left)
local SWINGS = {
	{ roll = 35, from = 12, to = 168 }, -- forehand: right-high -> left-low
	{ roll = -35, from = 168, to = 12 }, -- backhand: left-high -> right-low
	{ roll = 8, from = 10, to = 172 }, -- flat (the 4-hit combo's third)
}

local function yaw(cf: CFrame): number
	local _, y = cf:ToEulerAnglesYXZ()
	return y
end

function StormMoves.new(H)
	local M = {}
	V6.prepare()

	-- ---------------------------------------------------------------- Z
	local function combo(step: number, final: boolean)
		local arc -- the swing's arc (from Swing), to find its direction at contact
		local sw = SWINGS[((step - 1) % 3) + 1]
		return {
			Windup = {
				function(model)
					H.charge(model, 1, 0.25)
				end,
			},
			Swing = {
				function(model)
					local f = H.frame(model)
					if final then
						-- the overhead cleave: a vertical plane, from overhead down into the ground ahead
						arc = Storm.slash(
							f * CFrame.new(0.25, 0.9, -0.9) * CFrame.Angles(0, 0, math.rad(90)),
							4.4,
							-18,
							160,
							{ life = 0.34, width = 0.55, bright = 4.6, draw = 0.08, sparks = 5 }
						)
					else
						arc = Storm.slash(
							f * CFrame.new(0.2, 0.9, -0.4) * CFrame.Angles(0, 0, math.rad(sw.roll)),
							4.1,
							sw.from,
							sw.to,
							{ life = 0.24, width = 0.38, bright = 4 }
						)
					end
				end,
			},
			Hit = {
				function(model)
					local f = H.frame(model)
					local look = f.LookVector
					if final then
						local g = H.ground(f.Position + look * 2.6)
						Storm.star(g + v(0, 0.7, 0), 1.7)
						local pts = Storm.crack(g, look, 6.5, { width = 0.24, life = 1.9 })
						Storm.spikes({ pts[2], pts[3], pts[4], pts[5], pts[6] }, { delay = 0.02, h0 = 0.9, h1 = 2.1 })
						Storm.chips(g, 9, 1, look)
						Storm.dustRing(g, 1, 3.6, { life = 0.65, puffs = 5 })
						Storm.fan(g + v(0, 0.5, 0), look + v(0, 1.1, 0), 14, { spread = Vector2.new(55, 25) })
						Storm.light(g + v(0, 1.5, 0), { peak = 2.5, range = 7, hold = 0.05, fall = 0.35 })
						Storm.cool(g, 2, 1.3, 2.5)
						-- V6: the ice crown erupts at the tip, a rune band rings the strike, a burst + shards
						local crownAt = CFrame.new(g) * CFrame.Angles(0, rr(0, TAU), 0)
						V6.solid("IceCrown", 0.95, {
							layer = "ground",
							at = function()
								return crownAt
							end,
							scale = function(t)
								local k = Storm.outExpo(math.min(t / 0.07, 1))
								return v(0.9 + 0.1 * k, 0.15 + 0.95 * k - 0.1 * math.max(t - 0.5, 0), 0.9 + 0.1 * k)
							end,
							alpha = function(t)
								return if t < 0.55 then 1 else math.max(1 - (t - 0.55) / 0.4, 0)
							end,
						})
						V6.band(
							CFrame.new(g + v(0, 0.3, 0)),
							1.9,
							{ life = 0.55, height = 0.55, spin = 70, rise = 1.2 }
						)
						V6.burst(g + v(0, 1.2, 0), 3.4)
						V6.shards(g + v(0, 0.6, 0), Vector3.yAxis + look * 0.6, 7, { spread = Vector2.new(50, 50) })
						H.hitstop(model, 4)
						H.kick(model, g, 1, true)
					else
						local at = H.target(model, 12)
						local contact = at - look * 0.9 + v(0, 0.3, 0)
						local dir = if arc then (arc(0.62) - arc(0.42)) else f.RightVector * -1
						Storm.star(contact, 0.9)
						Storm.fan(contact, dir.Unit + look * 0.5, 9, { spread = Vector2.new(30, 10), size = 0.85 })
						Storm.cool(contact - v(0, 0.4, 0), 0.7, 0.55, 2)
						-- V6: the crystal crescent carried on along the swing, the diamond burst, a few shards
						local fly = (dir.Unit + look * 0.4).Unit
						local up = look:Cross(fly)
						up = if up.Magnitude > 0.1 then up.Unit else Vector3.yAxis
						local c0 = CFrame.fromMatrix(contact, -fly, up)
						V6.solid("Crescent", 0.3, {
							layer = "blade",
							glow = true,
							at = function(t)
								return c0 * CFrame.new(-6 * Storm.outCubic(math.min(t / 0.3, 1)), 0, 0)
							end,
							scale = function(t)
								return 0.9 + 0.45 * Storm.outExpo(math.min(t / 0.05, 1))
							end,
						})
						V6.burst(contact, 1.6)
						V6.shards(contact, fly, 3, { size = 0.55 })
						H.kick(model, contact, 0.3, false)
					end
				end,
			},
		}
	end

	-- ---------------------------------------------------------------- X
	local function lunge()
		return {
			Windup = {
				function(model)
					H.charge(model, 0.7, 0.3)
					Storm.gather(function()
						return CFrame.new(H.tip(model))
					end, 0.2, 4, 2.5, "blade")
				end,
			},
			Swing = {
				function(model)
					local f = H.frame(model)
					local look = f.LookVector
					local tip = H.tip(model)
					local from = tip - look * 1.5
					-- the spear itself: one long line at chest height from behind his back to past the target
					local flat = Vector3.new(look.X, 0, look.Z).Unit
					local chestLine = f.Position + v(0, 0.7, 0)
					Storm.spear(
						chestLine - flat * 2.5,
						chestLine + flat * 12,
						{ width = 0.6, life = 0.32, smear = 1.8 }
					)
					Storm.streak(from, tip + look * 6, { width = 0.3, life = 0.2, bright = 3.6 })
					for _, sgn in { -1, 1 } do
						local off = f.RightVector * 0.35 * sgn + f.UpVector * 0.12
						Storm.streak(
							from + off,
							tip + look * 7 + off * 2.5,
							{ width = 0.11, color = Storm.BLUE, life = 0.2, bright = 3.4 }
						)
					end
					-- speed lines along the body (rushing back past him)
					local chest = f.Position + v(0, 0.6, 0)
					for _ = 1, 6 do
						task.delay(rr(0, 0.06), function()
							local a = rr(0, TAU)
							local off = f.RightVector * math.cos(a) * rr(0.9, 1.8)
								+ Vector3.yAxis * math.sin(a) * rr(0.8, 1.6)
							local p0 = chest + off - look * rr(2.5, 4)
							Storm.streak(p0, p0 + look * rr(3.5, 6), {
								layer = "body",
								width = rr(0.05, 0.09),
								color = Storm.BLUE,
								life = rr(0.12, 0.18),
								bright = 3,
							})
						end)
					end
					-- the push-off: dust kicked low behind the back foot
					Storm.dustRing(H.feet(model) - look * 0.8, 0.6, 1.8, { life = 0.45, puffs = 3, faint = 0.2 })
					-- V6: three chevron waves running out along the reach, point first
					for i = 1, 3 do
						task.delay((i - 1) * 0.04, function()
							local p0 = chestLine + flat * (1.5 + i * 2.6)
							local cfc = CFrame.lookAt(p0, p0 + flat) * CFrame.Angles(0, math.pi / 2, 0)
							V6.solid("Chevron", 0.2, {
								layer = "body",
								at = function(t)
									return cfc * CFrame.new(-3 * t / 0.2, 0, 0)
								end,
								scale = function(t)
									local k = Storm.outExpo(math.min(t / 0.04, 1))
									return (0.6 + 0.08 * i) * (0.5 + 0.5 * k)
								end,
							})
						end)
					end
				end,
			},
			Hit = {
				function(model)
					local f = H.frame(model)
					local look = f.LookVector
					local apex = H.tip(model) + look * 0.8
					-- the cone of shock at the tip: thin lines swept back from the apex, a thin mouth ring
					for i = 1, 8 do
						local a = (i / 8) * TAU + rr(-0.2, 0.2)
						local radial = f.RightVector * math.cos(a) + f.UpVector * math.sin(a)
						local len = rr(1.8, 2.6)
						Storm.streak(apex, apex - look * len + radial * len * 0.5, {
							layer = "air",
							width = 0.07,
							color = Storm.BLUE,
							life = 0.13,
							bright = 3.4,
						})
					end
					Storm.ring(
						CFrame.lookAt(apex - look * 1.9, apex) * CFrame.Angles(math.pi / 2, 0, 0),
						0.7,
						1.5,
						{ life = 0.16, width = 0.08, ink = false }
					)
					-- the pierce: a long line through the target along the lunge, a short upright, sparks out the back
					local at = H.target(model, 14)
					Storm.streak(
						at - look * 1.5,
						at + look * 4.5,
						{ layer = "air", width = 0.22, life = 0.12, bright = 4.5 }
					)
					Storm.streak(
						at - v(0, 0.9, 0),
						at + v(0, 1.1, 0),
						{ layer = "air", width = 0.1, life = 0.08, bright = 4.5 }
					)
					Storm.star(at, 1.2)
					Storm.fan(at + look * 0.8, look, 14, { spread = Vector2.new(22, 22), speed0 = 35, speed1 = 75 })
					Storm.cool(at - v(0, 0.4, 0), 1, 0.9, 2.5)
					V6.burst(at, 2.2)
					V6.shards(at + look * 0.5, look, 6, { spread = Vector2.new(25, 25) })
					H.hitstop(model, 3)
					H.kick(model, at, 0.8, true)
				end,
			},
		}
	end

	-- ---------------------------------------------------------------- C (release; the hold is M.charge)
	local function release()
		return {
			Hit = {
				function(model)
					local f = H.frame(model)
					local c = H.feet(model) + v(0, 2.3, 0)
					local cf = CFrame.new(c) * CFrame.Angles(0, yaw(f), 0)
					local R = 5
					local th0 = math.rad(90)
					-- the cut line: its head runs once round in 0.09 s, the tail chases it
					Storm.ribbon({
						layer = "blade",
						life = 0.34,
						width = 0.42,
						bright = 4.6,
						segs = 12,
						smear = 2.6,
						path = function(s)
							return Storm.onCircle(cf, R, th0 + SPIN * s * TAU)
						end,
						window = function(t, x)
							local head = Storm.outExpo(math.min(t / 0.09, 1))
							local tail = math.clamp((x - 0.3) / 0.7, 0, 1) ^ 1.3
							return tail * head, head
						end,
						profile = function(u)
							return math.sin(math.pi * math.clamp(u, 0, 1) ^ 1.7) ^ 0.6
						end,
					})
					-- the flat smear (the Blender crescent sheet) chasing it
					Storm.crescent(cf, R * 0.92, { dir = 1, life = 0.3, spin = 200 * -SPIN, meshOnly = true, k = 0.6 })
					task.delay(0.04, function()
						Storm.crescent(
							cf * CFrame.Angles(0, math.pi, 0),
							R * 0.98,
							{ dir = 1, life = 0.3, spin = 200 * -SPIN, meshOnly = true, k = 0.5 }
						)
					end)
					-- V6: two crystal crescents ride the cut round, their outer edge inside the hit radius
					for j = 0, 1 do
						V6.solid("Crescent", 0.3, {
							layer = "blade",
							glow = true,
							at = function(t)
								local th = th0 + j * math.pi + SPIN * Storm.outExpo(math.min(t / 0.2, 1)) * TAU
								local p = Storm.onCircle(cf, R * 0.92, th)
								local tn = Storm.onCircle(cf, R * 0.92, th + SPIN * 0.05) - p
								return CFrame.fromMatrix(p, -tn.Unit, cf.UpVector:Cross(-tn.Unit))
							end,
							scale = function(t)
								return 0.7 + 0.15 * Storm.outExpo(math.min(t / 0.05, 1))
							end,
						})
					end
					-- sparks thrown off the ring along its tangent as the head passes
					for i = 1, 10 do
						local th = th0 + SPIN * (i / 10) * TAU
						task.delay(0.09 * i / 10, function()
							local p = Storm.onCircle(cf, R, th)
							local tn = Storm.onCircle(cf, R, th + SPIN * 0.05) - p
							local out = (p - c).Unit
							Storm.fan(
								p,
								tn.Unit + out * 0.6,
								2,
								{ spread = Vector2.new(10, 10), size = 0.8, life = 0.26 }
							)
						end)
					end
					Storm.dustRing(H.feet(model), 1.5, 4.5, { life = 0.6, puffs = 4 })
					Storm.light(c, { peak = 2.2, range = 7, hold = 0.05, fall = 0.3 })
					Storm.cool(H.feet(model), 3, 1.1, 2.5)
					H.hitstop(model, 4)
					H.kick(model, c, 0.9, true)
				end,
			},
		}
	end

	-- the held charge of C: helix arcs crawl up the blade, sparks pulled in, a faint dust stir; stop() ends it
	function M.charge(model)
		local alive = true
		H.charge(model, 1, 3)
		Storm.gather(function()
			local h, t = H.ends(model)
			return CFrame.new((h + t) / 2)
		end, 0.8, 2.6, 0.6, "air")
		Storm.dustRing(H.feet(model), 0.8, 2.2, { life = 0.9, faint = 0.3, spin = 80 })
		task.spawn(function()
			local n = 0
			local t0 = os.clock()
			while alive and os.clock() - t0 < 4 do
				n += 1
				local k = math.min((os.clock() - t0) / 0.8, 1)
				Storm.helix(function()
					return H.ends(model)
				end, { phase = n * 2.1, width = 0.1 + 0.08 * k, bright = 3.4 + 1.6 * k, r = 0.45 })
				task.wait(0.07)
			end
		end)
		return function()
			alive = false
		end
	end

	-- ---------------------------------------------------------------- V
	local function whirl()
		local centre
		return {
			Windup = {
				function(model)
					centre = H.feet(model)
					H.charge(model, 1, 1.2)
					Storm.scorch(centre, 1.6, 1.5)
					Storm.dustRing(centre, 1, 2.6, { life = 0.8, faint = 0.15, spin = 140 * SPIN })
				end,
			},
			Swing = {
				function(model)
					local cf = CFrame.new(H.feet(model) + v(0, 2.2, 0)) * CFrame.Angles(0, yaw(H.frame(model)), 0)
					Storm.slash(cf, 4, 90, 90 + SPIN * 200, { life = 0.28, width = 0.45, sparks = 3 })
				end,
				function(model)
					local cf = CFrame.new(H.feet(model) + v(0, 1.9, 0)) * CFrame.Angles(0, yaw(H.frame(model)), 0)
					Storm.slash(cf, 4.6, 270, 270 + SPIN * 210, { life = 0.3, width = 0.5, sparks = 3 })
				end,
			},
			Hit = {
				function(model)
					local c = centre or H.feet(model)
					for i = 1, 3 do
						Storm.orbit(c, {
							r = rr(2.6, 3.6),
							h = rr(0.4, 2.0),
							arc = rr(65, 85),
							speed = 900,
							dir = -SPIN,
							phase = (i / 3) * TAU + rr(-0.3, 0.3),
							life = rr(0.42, 0.55),
							width = 0.3,
							rise = 0.4,
						})
					end
					Storm.spiral(
						c,
						{ r0 = 1.6, r1 = 3.1, h0 = 0.1, h1 = 3.4, turns = 1.2, life = 0.5, width = 0.14, dir = -SPIN }
					)
					-- V6: the saw ring turning with him at the waist, the Orbit sigil counter-turning on the floor
					V6.solid("SawRing", 0.5, {
						at = function(t)
							return CFrame.new(c + v(0, 1.6, 0)) * CFrame.Angles(0, -SPIN * t * 14, 0)
						end,
						scale = function(t)
							return 0.65 + 0.15 * Storm.outExpo(math.min(t / 0.06, 1))
						end,
					})
					V6.sigil("orbit", c, 3.2, { life = 0.9, spin = 90 * SPIN, bright = 1.8 })
					H.kick(model, c, 0.35, false)
				end,
			},
			Pulse = {
				function(model)
					local c = centre or H.feet(model)
					for i = 1, 5 do
						Storm.orbit(c, {
							r = rr(3, 4.8),
							h = rr(0.3, 2.8),
							arc = rr(70, 95),
							speed = 1050,
							dir = -SPIN,
							phase = (i / 5) * TAU + rr(-0.3, 0.3),
							life = rr(0.5, 0.65),
							width = 0.42,
							bright = 4.4,
							rise = 0.7,
							out = 1.3,
						})
					end
					for i = 1, 2 do
						Storm.spiral(c, {
							r0 = 2.2,
							r1 = 4.2,
							h0 = 0.1,
							h1 = 4,
							turns = 1.3,
							life = 0.55,
							width = 0.18,
							phase = i * math.pi,
							dir = -SPIN,
						})
					end
					for i = 1, 8 do
						local a = (i / 8) * TAU + rr(-0.25, 0.25)
						local out = v(math.cos(a), 0, math.sin(a))
						local tn = v(-math.sin(a), 0, math.cos(a)) * -SPIN
						Storm.fan(
							c + out * 3.6 + v(0, rr(1, 2.6), 0),
							out + tn * 0.8,
							2,
							{ spread = Vector2.new(12, 12), size = 0.9 }
						)
					end
					Storm.light(c + v(0, 2, 0), { peak = 2.2, range = 7, hold = 0.05, fall = 0.35 })
					-- V6: the second wave: the saw ring opens wider and lifts, the sigil writes again bigger
					V6.solid("SawRing", 0.6, {
						at = function(t)
							return CFrame.new(c + v(0, 1.2 + t * 2, 0)) * CFrame.Angles(0, -SPIN * t * 16, 0)
						end,
						scale = function(t)
							return 0.8 + 0.3 * Storm.outExpo(math.min(t / 0.08, 1))
						end,
					})
					V6.sigil("orbit", c, 4.4, { life = 1, spin = 120 * SPIN, bright = 2.2 })
					V6.band(
						CFrame.new(c + v(0, 0.4, 0)),
						3.4,
						{ life = 0.5, height = 0.7, spin = -SPIN * 160, rise = 2 }
					)
					H.hitstop(model, 4)
					H.kick(model, c, 1, true)
					task.delay(0.5, function()
						Storm.cool(c, 3, 1.2, 2.5)
					end)
				end,
			},
		}
	end

	-- ---------------------------------------------------------------- B
	local function cry()
		return {
			Windup = {
				function(model)
					local r = H.root(model)
					if r == nil then
						return
					end
					Storm.bodyForks(r, 0.22, 5.5)
					Storm.gather(function()
						return r.CFrame * CFrame.new(0, 0.8, 0)
					end, 0.17, 4, 1, "body")
				end,
			},
			Hit = {
				function(model)
					local r = H.root(model)
					if r == nil then
						return
					end
					local feet = H.feet(model)
					local chest = feet + v(0, 3.4, 0)
					-- the flare: thin vertical strokes rising from the feet up the body
					for i = 1, 7 do
						task.delay(rr(0, 0.1), function()
							local a = (i / 7) * TAU + rr(-0.3, 0.3)
							local d = rr(0.8, 1.4)
							local p0 = feet + v(math.cos(a) * d, 0.2, math.sin(a) * d)
							Storm.streak(
								p0,
								p0 + v(0, rr(4.5, 7.5), 0),
								{ layer = "body", width = rr(0.12, 0.22), life = rr(0.3, 0.42), bright = 3.6 }
							)
						end)
					end
					-- the pressure shells: thin rings out of the chest, rising and widening
					Storm.ring(CFrame.new(chest), 1.2, 6.5, { life = 0.45, rise = 2.5, width = 0.16, bright = 3.4 })
					task.delay(0.08, function()
						Storm.ring(
							CFrame.new(chest - v(0, 0.6, 0)),
							1.6,
							8,
							{ life = 0.5, rise = 3.2, width = 0.12, bright = 2.8, ink = false }
						)
					end)
					Storm.risingRings(feet, 2, 1, { faint = 0.6, y = 3 })
					-- V6: the Crown sigil written under him and the spike ring erupting round it
					V6.sigil("crown", feet, 4.6, { life = 1.1, spin = 25, bright = 2.4 })
					V6.solid("SpikeRing", 0.9, {
						layer = "ground",
						at = function(t)
							return CFrame.new(feet + v(0, -0.6 + 0.6 * Storm.outExpo(math.min(t / 0.08, 1)), 0))
						end,
						scale = function(t)
							local k = Storm.outExpo(math.min(t / 0.08, 1))
							return v(0.62 + 0.1 * k, 0.2 + 0.8 * k, 0.62 + 0.1 * k)
						end,
						alpha = function(t)
							return if t < 0.5 then 1 else math.max(1 - (t - 0.5) / 0.4, 0)
						end,
					})
					Storm.upBolts(chest + v(0, 1.4, 0), 6, { w = 2.6 })
					Storm.dustRing(feet, 1, 3.4, { life = 0.6, puffs = 4 })
					Storm.bodyForks(r, 1.5, 5.5)
					H.charge(model, 0.8, 1.5)
					Storm.light(chest, { peak = 2, range = 7, hold = 0.05, fall = 0.4 })
					Storm.cool(feet, 1.4, 1.1, 2.5)
					H.hitstop(model, 3)
					H.kick(model, feet, 0.8, true)
				end,
			},
		}
	end

	-- ---------------------------------------------------------------- G
	local function skyfall()
		local at
		return {
			Windup = {
				function(model)
					at = H.ground(H.target(model, 26))
					H.charge(model, 1, 0.8)
					Storm.pillar(at, 60, 0.7)
					Storm.rune(at, 1.4, { life = 0.7 })
					V6.sigil("judgement", at, 3.2, { life = 0.75, spin = 30, bright = 1.6 })
					if H.isLocal(model) then -- the dark beat before the biggest hit: the caster's own screen only
						task.delay(0.12, function()
							Storm.dim(0.18, 0.75, 2.2)
						end)
					end
					task.delay(0.17, function()
						Storm.skyRing(at + v(0, 26, 0), 4.5, 0.9)
					end)
					-- the falling sword lands on the Hit marker (0.60 s; this marker is at 0.033 s)
					task.delay(0.22, function()
						Storm.lightSword(at + v(0, 25, 0), at, 0.35, 4)
					end)
				end,
			},
			Hit = {
				function(model)
					at = at or H.ground(H.target(model, 26))
					Storm.star(at + v(0, 1.4, 0), 2.6)
					Storm.column(at, 16, 0.4, 3.6)
					-- V6: the crystal pillar bursts up through the bands; the peak burns red for 5 frames, then cyan
					local peak = 5 / 60
					V6.solid("Pillar", 1.2, {
						layer = "ground",
						flash = 0.45,
						at = function()
							return CFrame.new(at)
						end,
						scale = function(t)
							local k = Storm.outExpo(math.min(t / 0.09, 1))
							return v(1.05 + 0.25 * k, 0.15 + 1.15 * k, 1.05 + 0.25 * k)
						end,
						alpha = function(t)
							return if t < 0.75 then 1 else math.max(1 - (t - 0.75) / 0.45, 0)
						end,
						red = function(t)
							return t < peak
						end,
					})
					V6.sigil("judgementRed", at, 5.4, { life = peak + 0.04, spin = 0, bright = 3, grow = 1.02 })
					task.delay(peak, function()
						V6.sigil("judgement", at, 5.4, { life = 1.2, spin = 15, bright = 2.4 })
					end)
					V6.burst(at + v(0, 2.5, 0), 6, { red = true, life = peak + 0.03 })
					V6.band(CFrame.new(at + v(0, 3, 0)), 2.6, { life = 0.9, height = 0.9, spin = 120, rise = 3 })
					V6.shards(
						at + v(0, 1, 0),
						Vector3.yAxis,
						12,
						{ spread = Vector2.new(60, 60), speed0 = 20, speed1 = 40 }
					)
					Storm.rune(at, 5, { big = true, dial = false, crackle = 1.8, life = 1.3, spin = 20, bright = 2.6 })
					for i = 1, 7 do
						local a = (i / 7) * TAU + rr(-0.35, 0.35)
						Storm.crack(at, v(math.cos(a), 0, math.sin(a)), rr(6, 9), {
							width = 0.26,
							life = 2.2,
							branches = 1,
							run = 0.1,
						})
					end
					local pts = {}
					for i = 1, 6 do
						local a = (i / 6) * TAU + rr(-0.4, 0.4)
						local d = rr(3.2, 5.2)
						table.insert(pts, at + v(math.cos(a) * d, 0, math.sin(a) * d))
					end
					Storm.spikes(pts, { h0 = 1.6, h1 = 3.2, delay = 0.03, step = 0.02, thick = 0.2 })
					Storm.chips(at, 14, 1.3)
					Storm.shatter(at, 3)
					Storm.dustRing(at, 2, 7.5, { life = 0.8, puffs = 8 })
					Storm.fan(
						at + v(0, 0.5, 0),
						Vector3.yAxis,
						22,
						{ spread = Vector2.new(70, 70), speed0 = 40, speed1 = 90 }
					)
					Storm.light(at + v(0, 2, 0), { peak = 4, range = 12, hold = 0.05, fall = 0.5 })
					H.hitstop(model, 6)
					H.kick(model, at, 1.4, true)
					task.delay(0.4, function()
						Storm.cool(at, 4, 1.6)
					end)
				end,
			},
		}
	end

	-- ---------------------------------------------------------------- F
	local function parry()
		return {
			Start = {
				function(model)
					-- (no charge surge here: the clash star must be the brightest thing, the idle crackle stays on)
					Storm.gather(function()
						return CFrame.new(H.tip(model))
					end, 0.1, 1.6, 1.2, "blade")
					-- V6: the hex crystal barrier raised in front of the blade (cyan while guarding)
					V6.solid("HexBarrier", 0.3, {
						layer = "blade",
						glow = true,
						at = function()
							local f = H.frame(model)
							return CFrame.fromMatrix(
								f.Position + f.LookVector * 1.6 + v(0, 0.6, 0),
								f.LookVector,
								Vector3.yAxis
							)
						end,
						scale = function(t)
							return 0.7 + 0.15 * Storm.outExpo(math.min(t / 0.05, 1))
						end,
						alpha = function(t)
							return math.max(1 - t / 0.3, 0) ^ 0.7 * 0.8
						end,
					})
				end,
			},
			Hit = {
				function(model)
					local hilt, tip = H.ends(model)
					local p = hilt:Lerp(tip, 0.62)
					local f = H.frame(model)
					local ax = (tip - hilt).Unit
					local side = ax:Cross(f.LookVector)
					side = if side.Magnitude > 0.1 then side.Unit else f.RightVector
					Storm.star(p, 1.3, { life = 0.06 })
					Storm.streak(
						p - side * 1.2,
						p + side * 1.2,
						{ layer = "air", width = 0.09, life = 0.08, bright = 4.5 }
					)
					Storm.streak(p - ax * 0.8, p + ax * 0.8, { layer = "air", width = 0.07, life = 0.07, bright = 4.5 })
					Storm.fan(
						p,
						f.LookVector,
						14,
						{ spread = Vector2.new(55, 12), up = ax, speed0 = 30, speed1 = 70, life = 0.22, size = 0.9 }
					)
					Storm.ring(
						CFrame.lookAt(p, p + ax) * CFrame.Angles(math.pi / 2, 0, 0),
						0.35,
						1.4,
						{ layer = "blade", life = 0.14, width = 0.09, lumps = 2 }
					)
					Storm.cool(p, 0.6, 0.5, 2)
					-- V6: the parry shatter, the one red beat of the guard: barrier flashes red, red burst + red shards
					local fr = H.frame(model)
					local bcf = CFrame.fromMatrix(
						fr.Position + fr.LookVector * 1.6 + v(0, 0.6, 0),
						fr.LookVector,
						Vector3.yAxis
					)
					V6.solid("HexBarrier", 0.12, {
						layer = "blade",
						at = function()
							return bcf
						end,
						scale = function(t)
							return 0.85 + 0.25 * t / 0.12
						end,
						red = function()
							return true
						end,
					})
					V6.burst(p, 2.4, { red = true, life = 0.12 })
					V6.shards(p, fr.LookVector, 8, { red = true, spread = Vector2.new(60, 40) })
					H.hitstop(model, 3)
					H.kick(model, p, 0.4, false)
				end,
			},
		}
	end

	local makers = {
		Lunge = lunge,
		Release = release,
		Whirl = whirl,
		Cry = cry,
		Skyfall = skyfall,
		Parry = parry,
	}
	function M.make(name: string, step: number?, final: boolean?)
		if name == "Combo" then
			return combo(step or 1, final == true)
		end
		local mk = makers[name]
		return if mk then mk() else nil
	end

	return M
end

return StormMoves
