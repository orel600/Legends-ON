--!nocheck
-- Inferno Tsunami V4 (vfx-designer v2.2 move sheet: creative-work/fire-mage/3d-fx/v4/vfx/tsunami_v4_move_sheet.md).
-- One idea: the Mage rips a breaking wave of fire out of the ground and it rolls over everything in front of her,
-- then falls to embers and a scorched road.
--
-- The wave's motion is the RIG from blender-3d-modeler (WaveRig4: FM4_Crest, Gate B, 12 life stages, 13 lanes across
-- an 18-stud width). The rig itself is never drawn (no shell): the fire is LINE WORK laid on it every frame:
--   flow sheets   streaked flame ribbons on every lane's back profile, the texture flowing up the back, over the
--                 crest and into the curl (red at the foot -> amber -> gold crest -> cream lip), plus darker sheets on
--                 the inner face (the pocket under the lip)
--   mass          painted flame flipbooks boiling off the back slope and the crest
--   crest         torn flame flicks and spikes thrown forward off the lip
--   leading edge  one hot ribbon along the lip tips across the width
--   spray         embers and flicks blown back over the crest toward the camera (the read from behind)
--   surge         low roaring flame at both ends and under the toe, running with the front
--   ground        cracks written ahead of the toe, rubble, Blender rock chunks thrown with gravity and a bounce,
--                 a scorched road that cools
--   light         a light riding the crest; flashes on the release and the break
-- ONE clock: t = 0 is the clip's Hit marker (= the server's Active start, Windup 0.62). The lip runs at the server's
-- WaveSpeed; each body in the path reacts on the same clock at along / speed, when the server strikes it.
-- Presentation only: nothing here deals damage or changes timing.

local Tsunami4 = {}

local RIG = require(script.Parent.WaveRig4)

local v = Vector3.new
local rng = Random.new()
local function rr(a: number, b: number): number
	return rng:NextNumber(a, b)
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
local NP = 24 -- per lane: 1..12 back side base -> tip, 13..24 inner face base -> tip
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

-- the rig at life x (0..1): F[l][i] (rig space: forward = -X, up = +Y, width = Z), the lip's lead and the crest top
local F = table.create(NL)
for l = 1, NL do
	F[l] = table.create(NP, Vector3.zero)
end
local function sample(x: number): (number, number)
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
	return RIG.lead[k + 1] + (RIG.lead[k + 2] - RIG.lead[k + 1]) * w,
		RIG.top[k + 1] + (RIG.top[k + 2] - RIG.top[k + 1]) * w
end

-- heat along the profile (u: 0 at the foot .. 1 at the lip tip): what each colour means is in the move sheet
local C_FOOT = rgb(120, 24, 10)
local C_RED = rgb(196, 48, 14)
local C_AMBER = rgb(255, 128, 34)
local C_GOLD = rgb(255, 196, 92)
local C_CREAM = rgb(255, 236, 190)
local C_ASH = rgb(40, 16, 10)
local function heat(u: number): Color3
	if u < 0.35 then
		return C_FOOT:Lerp(C_RED, u / 0.35)
	elseif u < 0.62 then
		return C_RED:Lerp(C_AMBER, (u - 0.35) / 0.27)
	elseif u < 0.88 then
		return C_AMBER:Lerp(C_GOLD, (u - 0.62) / 0.26)
	end
	return C_GOLD:Lerp(C_CREAM, (u - 0.88) / 0.12)
end

-- the flames' own ramp (saturated, as the references measure: saturation 0.62-0.71, hue 31-41): the library's shared
-- ramps are paled for small spells and read as cream puffs on a wall this big
local FLAME = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(255, 196, 96)),
	ColorSequenceKeypoint.new(0.3, rgb(255, 128, 34)),
	ColorSequenceKeypoint.new(0.65, rgb(206, 58, 16)),
	ColorSequenceKeypoint.new(1, rgb(96, 26, 12)),
})

function Tsunami4.new(H, ctx)
	local Inferno, Fx, N, sfx = ctx.Inferno, ctx.Fx, ctx.N, ctx.sfx
	local run, floorY = Fx.run, Fx.floorY
	local seq, cseq = Fx.seq, Fx.cseq
	local function ground(p: Vector3): Vector3
		return v(p.X, floorY(p), p.Z)
	end
	local streak = Inferno.tex("fire_streak")

	-- a chain of FaceCamera Beams through a moving list of points (smooth joints: each attachment's X on the tangent)
	local function chain(parent: Instance, n: number, o)
		local atts, beams = table.create(n), table.create(n - 1)
		for i = 1, n do
			local a = Instance.new("Attachment")
			a.Parent = parent
			atts[i] = a
		end
		for i = 1, n - 1 do
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1 = atts[i], atts[i + 1]
			b.FaceCamera = true
			b.Segments = 10
			b.LightInfluence = 0
			b.LightEmission = o.emit or 0.4
			b.Brightness = o.bright or 2
			b.ZOffset = o.z or 0
			b.Transparency = NumberSequence.new(1)
			if o.texture then
				-- uploaded images (the game) and frozen sprite data (the kit's Baseplate) both go through TextureContent
				if typeof(o.texture) == "Content" then
					b.TextureContent = o.texture
				else
					b.Texture = tostring(o.texture)
				end
				b.TextureMode = Enum.TextureMode.Wrap
				b.TextureLength = o.texLen or 5
				b.TextureSpeed = o.texSpeed or 1.4
			end
			b.Parent = parent
			beams[i] = b
		end
		local self = { atts = atts, beams = beams }
		-- pts: world points; w(i) width at point i; col(i) colour; alpha(i) opacity 0..1
		function self:set(pts, w, col, alpha)
			for i = 1, n do
				local p = pts[i]
				local a = pts[math.max(i - 1, 1)]
				local c = pts[math.min(i + 1, n)]
				local t = c - a
				local x = if t.Magnitude > 1e-4 then t.Unit else Vector3.xAxis
				local ref = if math.abs(x.Y) > 0.9 then Vector3.zAxis else Vector3.yAxis
				local y = (ref - x * ref:Dot(x)).Unit
				atts[i].WorldCFrame = CFrame.fromMatrix(p, x, y)
			end
			for i = 1, n - 1 do
				local b = beams[i]
				local hh = (pts[i + 1] - pts[i]).Magnitude / 3
				b.CurveSize0, b.CurveSize1 = hh, hh
				b.Width0, b.Width1 = math.max(w(i), 0.01), math.max(w(i + 1), 0.01)
				b.Color = ColorSequence.new(col(i), col(i + 1))
				b.Transparency = NumberSequence.new(1 - clamp01(alpha(i)), 1 - clamp01(alpha(i + 1)))
			end
		end
		function self:hide()
			for _, b in beams do
				b.Transparency = NumberSequence.new(1)
			end
		end
		return self
	end

	local state = setmetatable({}, { __mode = "k" })

	return {
		-- ---------------------------------------------------------------- gather (clip 0.00)
		Windup = {
			function(model)
				state[model] = { t0 = os.clock() }
				local feet = H.feet(model)
				Inferno.dim(0.5, 1.3, 1.0, 0.4)
				-- heat drawn up out of the ground into the crystal
				if Inferno.on("L4") then
					local p = Inferno.holder(CFrame.new(feet + v(0, 0.2, 0)), 1.2, v(6, 0.2, 6))
					local up = Inferno.emitter(p, {
						sprite = "embers",
						shape = Enum.ParticleEmitterShape.Box,
						speed = NumberRange.new(1, 3),
						lifetime = NumberRange.new(0.35, 0.6),
						size = seq({ { 0, 0.12 }, { 0.4, 0.4 }, { 1, 0.08 } }),
						color = FLAME,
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
		-- ---------------------------------------------------------------- charge (clip 0.34)
		Charge = {
			function(model)
				Inferno.crystal(H.crystal(model), 1.5)
				Inferno.light(H.crystal(model), { peak = 2.6, range = 12, rise = 0.25, hold = 0.05, fall = 0.25 })
				-- the ground under the coil cracks and glows: the place the wave will be torn from
				local f = H.frame(model)
				local look = v(f.LookVector.X, 0, f.LookVector.Z).Unit
				local feet = H.feet(model)
				local cr = Inferno.cracks(ground(feet + look * 1.5), look, 5, { life = 2.2 })
				run(0.26, function(t)
					cr:set(t / 0.26)
				end)
			end,
		},
		-- ---------------------------------------------------------------- release, travel, break (clip 0.62 = t 0)
		Hit = {
			function(model)
				local f = H.frame(model)
				local feet = H.feet(model)
				local look = v(f.LookVector.X, 0, f.LookVector.Z).Unit
				local side = look:Cross(Vector3.yAxis)
				local base = CFrame.lookAt(feet, feet + look)
				local L, speed = N.tsunamiLen, N.tsunamiSpeed
				-- the lip IS the server's front (2 + 30 t): each body is struck as the lip reaches it. Near the caster the
				-- wave's back (about 10 studs behind the lip) is pressed short so the crest never stands behind her
				local LIP0 = 2
				local travel = (L - LIP0) / speed
				local FORM = 0.16 -- out of the ground
				local BREAK = 0.42 -- the crest pitches and collapses after the end of the path
				local life = travel + BREAK
				local FADE = 1.4 -- the sheets erode and the road cools after the break
				local W = 1.0 -- width scale (rig 18 studs)

				-- the wave's life x and its pose on the clock
				local function lifeX(t: number): number
					if t < FORM then
						return 0.27 * Fx.outCubic(clamp01(t / FORM))
					elseif t < travel then
						return 0.27 + 0.46 * (t - FORM) / (travel - FORM)
					end
					return 0.73 + 0.27 * clamp01((t - travel) / BREAK)
				end
				local function lip(t: number): number
					return LIP0 + speed * math.min(t, travel) + 2.5 * Fx.outCubic(clamp01((t - travel) / BREAK))
				end
				local function sy(t: number): number
					local x = clamp01(t / FORM)
					return Fx.outExpo(x) * (1 + 0.06 * math.sin(math.pi * clamp01((t - FORM * 0.7) / 0.18)))
				end
				local function sx(t: number): number
					return 0.45 + 0.55 * Fx.outCubic(clamp01(t / (FORM * 1.3)))
				end
				-- a rig point to the world at the current pose
				local cur = { lead = -5, lip = LIP0, sx = 0.45, sy = 0 }
				-- The crest line runs at an angle to the path (YAW about the lip's centre, which stays on the server's
				-- front): from the caster's camera, behind her, the curl turns a shoulder to the lens instead of a flat
				-- back (Gate B finding: straight on, only the wave's back is seen). The path and hit box stay straight.
				local YAW = math.rad(26)
				local cy, syaw = math.cos(YAW), math.sin(YAW)
				local function world(p: Vector3): Vector3
					local back = (p.X - cur.lead) * cur.sx -- studs behind the lip
					local x = -p.Z * W
					local x2, back2 = x * cy - back * syaw, x * syaw + back * cy
					return base:PointToWorldSpace(v(x2, p.Y * cur.sy, -(cur.lip - back2)))
				end

				sfx("FM_Tsunami_Rise", feet + look * 6, model)
				if H.cineTsunami then
					H.cineTsunami(model, feet + look * L, travel, L)
				end

				-- RELEASE: a white-gold line along the scrape for 3 frames, a flash light, the cracks flare
				local lineHolder = Fx.anchor(CFrame.new(), "TsunamiRelease")
				local line = chain(lineHolder, 7, { emit = 1, bright = 6, z = 2 })
				local linePts = table.create(7)
				for i = 1, 7 do
					local s = (i - 4) / 3
					linePts[i] = ground(feet + look * LIP0 + side * s * 8.5) + v(0, 0.3, 0)
				end
				run(0.12, function(t)
					local k = 1 - Fx.outCubic(t / 0.12)
					line:set(linePts, function(i)
						return (0.5 + 0.9 * math.sin(math.pi * (i - 1) / 6)) * (0.4 + k)
					end, function()
						return C_CREAM
					end, function(i)
						return k * math.sin(math.pi * (i - 1) / 6) ^ 0.5
					end)
				end, function()
					lineHolder:Destroy()
				end)
				Inferno.light(feet + look * LIP0 + v(0, 2, 0), { peak = 3.2, range = 24, hold = 0.06, fall = 0.4 })
				Inferno.grade(3, 0.7, 0.25)

				-- the flow sheets: back profiles (13 lanes) and the inner face (7 lanes, darker: the pocket)
				local sheetHolder = Fx.anchor(CFrame.new(), "TsunamiSheets")
				local SEG = { 1, 3, 5, 7, 9, 11, 12 } -- profile samples a sheet runs through (foot -> tip)
				local back, inner = {}, {}
				local lanePhase = {}
				if Inferno.on("L2", "beams") then
					for l = 1, NL do
						back[l] = chain(sheetHolder, #SEG, {
							texture = streak,
							texLen = rr(4.2, 5.6),
							texSpeed = rr(1.5, 2.1),
							emit = 0.6,
							bright = 2.4,
							z = 0,
						})
						lanePhase[l] = rr(0, 10)
					end
				end
				-- the flame mass rides the curl itself: painted flames boil off every other lane's back (mid slope) and
				-- off its crest, so the mass has the wave's shape instead of a box's
				local laneFire = {}
				if Inferno.on("L2") and back[1] then
					for l = 1, NL, 2 do
						local c = back[l]
						table.insert(laneFire, {
							slope = Inferno.emitter(c.atts[4], {
								sprite = "flame_roar_sheet",
								speed = NumberRange.new(1, 3),
								spread = Vector2.new(40, 40),
								lifetime = NumberRange.new(0.26, 0.4),
								size = seq({ { 0, 0.7 }, { 0.3, 1.4, 0.3 }, { 1, 0.5 } }),
								color = FLAME,
								bright = 2.2,
								emit = 0.35,
								accel = v(0, 7, 0),
								z = 0.4,
								orient = Enum.ParticleOrientation.FacingCameraWorldUp,
								rotation = NumberRange.new(-15, 15),
								rotSpeed = NumberRange.new(0),
							}),
							crest = Inferno.emitter(c.atts[6], {
								sprite = "flame_sheet",
								speed = NumberRange.new(2, 4),
								spread = Vector2.new(35, 35),
								lifetime = NumberRange.new(0.2, 0.32),
								size = seq({ { 0, 0.6 }, { 0.3, 1.2, 0.3 }, { 1, 0.35 } }),
								color = FLAME,
								bright = 2.4,
								emit = 0.5,
								accel = v(0, 6, 0),
								z = 0.7,
								orient = Enum.ParticleOrientation.FacingCameraWorldUp,
								rotation = NumberRange.new(-20, 20),
								rotSpeed = NumberRange.new(0),
							}),
						})
					end
				end
				if back[1] then
					for j = 1, 7 do
						local l = 1 + (j - 1) * 2
						inner[j] = {
							lane = l,
							c = chain(sheetHolder, #SEG, {
								texture = streak,
								texLen = rr(3.5, 4.5),
								texSpeed = rr(1.2, 1.6),
								emit = 0.2,
								bright = 1.4,
								z = -0.5,
							}),
						}
					end
				end
				-- the hot leading edge: one ribbon through every lane's lip tip, a cream core over a gold glow
				local edgeOn = Inferno.on("L2", "beams")
				local edgeGlow = chain(
					sheetHolder,
					NL,
					{ emit = 0.8, bright = 3, z = 1, texture = streak, texLen = 3, texSpeed = 3 }
				)
				local edgeCore = chain(sheetHolder, NL, { emit = 1, bright = 5, z = 1.5 })

				-- mass, crest, spray, surge: box emitters riding the centre profile
				local function boxEmitter(size: Vector3, spec)
					local p = Inferno.holder(base, life + FADE + 1.5, size)
					return p, Inferno.emitter(p, spec)
				end
				local massLo, massLoE, massHi, massHiE, crestP, crestE, sprayP, sprayE, smokeP, smokeE
				local surgeL, surgeLE, surgeR, surgeRE, toeP, toeE
				if Inferno.on("L2") then
					massLo, massLoE = boxEmitter(v(15, 1, 1.5), {
						sprite = "flame_roar_sheet",
						shape = Enum.ParticleEmitterShape.Box,
						speed = NumberRange.new(2, 5),
						lifetime = NumberRange.new(0.28, 0.42),
						size = seq({ { 0, 1.2 }, { 0.3, 2.4, 0.5 }, { 1, 0.9 } }),
						color = FLAME,
						bright = 2.6,
						emit = 0.65,
						accel = v(0, 10, 0),
						z = 0.4,
						orient = Enum.ParticleOrientation.FacingCameraWorldUp,
						rotation = NumberRange.new(-12, 12),
						rotSpeed = NumberRange.new(0),
					})
					massHi, massHiE = boxEmitter(v(14, 1, 1.2), {
						sprite = "flames_variety",
						shape = Enum.ParticleEmitterShape.Box,
						speed = NumberRange.new(3, 6),
						lifetime = NumberRange.new(0.22, 0.36),
						size = seq({ { 0, 1.0 }, { 0.3, 2.0, 0.4 }, { 1, 0.6 } }),
						color = FLAME,
						bright = 2.6,
						emit = 0.45,
						accel = v(0, 8, 0),
						z = 0.6,
						orient = Enum.ParticleOrientation.FacingCameraWorldUp,
						rotation = NumberRange.new(-20, 20),
						rotSpeed = NumberRange.new(0),
					})
				end
				if Inferno.on("L4") then
					crestP, crestE = boxEmitter(v(15, 0.6, 0.6), {
						sprite = "fire_flicks",
						shape = Enum.ParticleEmitterShape.Box,
						speed = NumberRange.new(10, 16),
						spread = Vector2.new(25, 25),
						lifetime = NumberRange.new(0.2, 0.34),
						size = seq({ { 0, 0.9 }, { 0.3, 1.6 }, { 1, 0.3 } }),
						color = FLAME,
						bright = 4,
						emit = 0.6,
						accel = v(0, -12, 0),
						drag = 2,
						orient = Enum.ParticleOrientation.VelocityParallel,
						rotation = NumberRange.new(0),
						rotSpeed = NumberRange.new(0),
						z = 1,
					})
					-- blown back over the crest toward the caster and her camera
					sprayP, sprayE = boxEmitter(v(16, 0.6, 1), {
						sprite = "embers",
						shape = Enum.ParticleEmitterShape.Box,
						speed = NumberRange.new(6, 12),
						spread = Vector2.new(30, 30),
						lifetime = NumberRange.new(0.6, 1.1),
						size = seq({ { 0, 0.5 }, { 0.5, 0.35 }, { 1, 0.05 } }),
						color = FLAME,
						bright = 5,
						emit = 1,
						drag = 1.2,
						accel = v(0, 3, 0),
						z = 1.2,
					})
					smokeP, smokeE = boxEmitter(v(15, 1, 1), {
						sprite = "dark_smoke_sheet",
						ramp = "smoke",
						shape = Enum.ParticleEmitterShape.Box,
						speed = NumberRange.new(2, 5),
						lifetime = NumberRange.new(0.9, 1.5),
						size = seq({ { 0, 2.4 }, { 1, 5.5 } }),
						color = Inferno.SMOKE,
						drag = 1,
						accel = v(0, 4, 0),
						transparency = seq({ { 0, 1 }, { 0.1, 0.45 }, { 0.7, 0.65 }, { 1, 1 } }),
						rotSpeed = NumberRange.new(-12, 12),
						z = -1,
					})
				end
				if Inferno.on("L2") then
					local surgeSpec = {
						sprite = "flame_roar_sheet",
						shape = Enum.ParticleEmitterShape.Box,
						speed = NumberRange.new(1, 3),
						lifetime = NumberRange.new(0.3, 0.45),
						size = seq({ { 0, 0.9 }, { 0.3, 1.7, 0.4 }, { 1, 0.6 } }),
						color = FLAME,
						bright = 2.4,
						emit = 0.3,
						accel = v(0, 6, 0),
						orient = Enum.ParticleOrientation.FacingCameraWorldUp,
						rotation = NumberRange.new(-10, 10),
						rotSpeed = NumberRange.new(0),
						z = 0.3,
					}
					surgeL, surgeLE = boxEmitter(v(1.2, 0.4, 4), surgeSpec)
					surgeR, surgeRE = boxEmitter(v(1.2, 0.4, 4), table.clone(surgeSpec))
					toeP, toeE = boxEmitter(v(16, 0.3, 1.2), {
						sprite = "flame_sheet",
						shape = Enum.ParticleEmitterShape.Box,
						speed = NumberRange.new(2, 4),
						lifetime = NumberRange.new(0.22, 0.34),
						size = seq({ { 0, 1.0 }, { 0.3, 2.0, 0.4 }, { 1, 0.6 } }),
						color = FLAME,
						bright = 3,
						emit = 0.4,
						accel = v(0, 5, 0),
						orient = Enum.ParticleOrientation.FacingCameraWorldUp,
						rotation = NumberRange.new(-10, 10),
						rotSpeed = NumberRange.new(0),
						z = 0.5,
					})
				end
				-- a light riding the crest
				local crestLight
				if Inferno.on("L5") then
					local lp = Inferno.holder(base, life + FADE + 1)
					crestLight = Instance.new("PointLight")
					crestLight.Color, crestLight.Range, crestLight.Shadows, crestLight.Brightness =
						rgb(255, 150, 70), 22, false, 0
					crestLight.Parent = lp
					crestLight:SetAttribute("Holder", true)
				end
				-- the ground ahead of the toe fractures as the front passes; a scorched road is left behind
				local cracks = Inferno.cracks(ground(feet + look * LIP0), look, L - LIP0 + 2, { life = 3.2 })
				local scorched = 4 -- the road starts ahead of her feet

				-- bodies in the path react when the server strikes them (along / speed on this same clock)
				local box = base * CFrame.new(0, 3, -L / 2 - 1)
				local params = OverlapParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { model, Fx.folder() }
				local victims, seen = {}, {}
				for _, part in workspace:GetPartBoundsInBox(box, v(N.tsunamiWidth or 12, 8, L + 2), params) do
					local m = part:FindFirstAncestorOfClass("Model")
					while m and m.Parent and not m:FindFirstChildOfClass("Humanoid") do
						m = m.Parent:FindFirstAncestorOfClass("Model")
					end
					if m and not seen[m] and m ~= model then
						seen[m] = true
						local along = math.max(0, (m:GetPivot().Position - feet):Dot(look))
						table.insert(victims, { m = m, at = along / speed })
					end
				end
				local function react(m)
					if not m.Parent then
						return
					end
					local at = m:GetPivot().Position
					Inferno.burst(at + v(0, 1, 0), 2.2, { life = 0.3, n = 2 })
					Inferno.contact(at + v(0, 1.2, 0), 0.8)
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
							size = seq({ { 0, 0.8 }, { 0.3, 1.5 }, { 1, 0.5 } }),
							color = FLAME,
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
				end

				-- Blender rock chunks (fm_chunk / fm_plate) kicked out by the toe: gravity and one bounce
				local function chunk(at: Vector3)
					local name = if rng:NextNumber() < 0.5
						then "fm_chunk" .. rng:NextInteger(1, 3)
						else "fm_plate" .. rng:NextInteger(1, 3)
					local v0 = look * rr(6, 12) + side * rr(-5, 5) + v(0, rr(9, 15), 0)
					local g = 40
					local p0 = at + v(0, 0.4, 0)
					local y0 = at.Y
					local tHit = (v0.Y + math.sqrt(v0.Y * v0.Y + 2 * g * (p0.Y - y0 - 0.2))) / g
					local lifeC = tHit + 0.45
					Inferno.thrown(name, function(t)
						if t < tHit then
							return p0 + v0 * t + v(0, -g * 0.5 * t * t, 0)
						end
						-- one low bounce, then it settles
						local q = p0 + v0 * tHit + v(0, -g * 0.5 * tHit * tHit, 0)
						local s = t - tHit
						local vb = v(v0.X, 0, v0.Z) * 0.35 + v(0, v0.Y * 0.25, 0)
						local pos = q + vb * s + v(0, -g * 0.5 * s * s, 0)
						return v(pos.X, math.max(pos.Y, y0 + 0.2), pos.Z)
					end, lifeC, { scale = rr(0.35, 0.6), cool0 = 0.05, cool = 0.7, spin = 0.8 })
				end

				local nextChip, nextChunk, broke = 0.05, 0.1, false
				local tipPts = table.create(NL)
				local pts = table.create(#SEG)
				local endAt = life + FADE
				run(endAt, function(t)
					-- inspection only (Studio): the Inferno folder's Freeze attribute pins the wave's clock to that second
					local pin = script.Parent:GetAttribute("Freeze")
					if type(pin) == "number" then
						t = pin
					end
					local x = lifeX(t)
					local lead = sample(x)
					cur.lead, cur.lip, cur.sy = lead, lip(t), sy(t)
					cur.sx = math.min(sx(t), (cur.lip - 0.5) / (4.9 - lead))
					local after = clamp01((t - life) / FADE) -- 0 until the break ends, then the dissipation
					local breakK = clamp01((t - travel) / BREAK)
					-- erosion: the sheets burn away from the foot up after the break
					local erode = after
					local flick = 0.85 + 0.15 * math.noise(t * 7, 1.3)

					-- the flow sheets
					for l = 1, NL do
						local c = back[l]
						if c then
							local P = F[l]
							local e = math.abs((l - 1) / (NL - 1) * 2 - 1) -- 0 centre .. 1 the ends
							for j, i in SEG do
								pts[j] = world(P[i])
							end
							local ph = lanePhase[l]
							c:set(pts, function(j)
								local u = (SEG[j] - 1) / 11
								return (1.7 - 0.95 * u ^ 1.4) * (1 - 0.3 * e) * (0.8 + 0.4 * math.noise(ph, t * 3))
							end, function(j)
								local u = (SEG[j] - 1) / 11
								local h = heat(u * (1 - 0.25 * e))
								return h:Lerp(C_ASH, clamp01(erode * 1.2 + breakK * 0.25 * (1 - u)))
							end, function(j)
								local u = (SEG[j] - 1) / 11
								local foot = clamp01(u / 0.12)
								local tip = 1 - clamp01((u - 0.92) / 0.08) * 0.6
								local torn = 0.55 + 0.45 * math.noise(ph + u * 3, t * 4)
								local gone = clamp01((u - erode * 1.3 + 0.15) / 0.15)
								return foot * tip * torn * gone * flick * (1 - 0.3 * e)
							end)
						end
					end
					for _, it in inner do
						local P = F[it.lane]
						for j, i in SEG do
							pts[j] = world(P[12 + i])
						end
						it.c:set(pts, function(j)
							local u = (SEG[j] - 1) / 11
							return 1.1 - 0.5 * u
						end, function(j)
							local u = (SEG[j] - 1) / 11
							return heat(0.25 + 0.6 * u):Lerp(C_ASH, clamp01(erode * 1.2))
						end, function(j)
							local u = (SEG[j] - 1) / 11
							return clamp01(u / 0.15)
								* 0.75
								* (1 - erode)
								* (0.6 + 0.4 * math.noise(it.lane, u * 3 + t * 3))
						end)
					end
					-- the leading edge (fades as the lip plunges, gone in the dissipation)
					for l = 1, NL do
						tipPts[l] = world(F[l][12])
					end
					local edgeA = if edgeOn then (1 - breakK * 0.7) * (1 - after) * clamp01(t / 0.08) else 0
					edgeGlow:set(tipPts, function(l)
						return 0.9 * math.sin(math.pi * (l - 0.5) / NL) ^ 0.5
					end, function()
						return C_GOLD
					end, function(l)
						return edgeA
							* 0.7
							* math.sin(math.pi * (l - 0.5) / NL) ^ 0.6
							* (0.6 + 0.4 * math.noise(l * 0.7, t * 6))
					end)
					edgeCore:set(tipPts, function(l)
						return 0.2 * math.sin(math.pi * (l - 0.5) / NL) ^ 0.5
					end, function()
						return C_CREAM
					end, function(l)
						return edgeA
							* 0.85
							* math.sin(math.pi * (l - 0.5) / NL) ^ 0.8
							* (0.5 + 0.5 * math.noise(l * 1.3, t * 8))
					end)

					-- emitters ride the centre lane's profile
					local mid = F[(NL + 1) // 2]
					-- the crest line's own axes: x along the width (lane 1 -> last), fwd the way the crest faces
					local w0, w1 = world(F[1][6]), world(F[NL][6])
					local xw = v(w1.X - w0.X, 0, w1.Z - w0.Z).Unit
					local fwd = v(0, 1, 0):Cross(xw)
					if fwd:Dot(look) < 0 then
						fwd = -fwd
					end
					local function frame(o: Vector3, dir: Vector3): CFrame
						-- a box emitter's width on x, emitting along dir (dir lies in the fwd/up plane)
						return CFrame.fromMatrix(o, xw, dir.Unit)
					end
					local function at(i: number, up: number?): CFrame
						local p = world(mid[i])
						return frame(p + Vector3.yAxis * (up or 0), Vector3.yAxis)
					end
					local live = (1 - after) * (if t < travel + BREAK * 0.6 then 1 else 0.4)
					if massLoE then
						massLo.CFrame = at(3)
						massLoE.Rate = 14 * live
						massHi.CFrame = at(10)
						massHiE.Rate = 0 -- the crest's mass now rides the lanes (laneFire)
					end
					for _, lf in laneFire do
						lf.slope.Rate = 16 * live
						lf.crest.Rate = 20 * live * (1 - breakK * 0.6)
					end
					if crestE then
						crestP.CFrame = frame(world(mid[11]), fwd + v(0, 0.4, 0))
						crestE.Rate = 60 * live * clamp01((t - 0.06) / 0.1)
						sprayP.CFrame = frame(world(mid[9]) + v(0, 0.5, 0), -fwd + v(0, 0.9, 0))
						sprayE.Rate = 90 * live * clamp01((t - 0.1) / 0.1)
						smokeP.CFrame = at(5, 1.5)
						smokeE.Rate = 10 * (1 - after * 0.6)
					end
					if surgeLE then
						local foot0 = world(F[1][1])
						local foot1 = world(F[NL][1])
						local lipG0 = world(F[1][12])
						local lipG1 = world(F[NL][12])
						surgeL.CFrame = CFrame.lookAt(
							ground((foot0 + lipG0) / 2) + v(0, 0.3, 0),
							ground((foot0 + lipG0) / 2) + v(0, 0.3, 0) + look
						)
						surgeR.CFrame = CFrame.lookAt(
							ground((foot1 + lipG1) / 2) + v(0, 0.3, 0),
							ground((foot1 + lipG1) / 2) + v(0, 0.3, 0) + look
						)
						surgeLE.Rate = 22 * live
						surgeRE.Rate = 22 * live
						local toe = ground(world(mid[1]):Lerp(world(mid[12]), 0.85))
						toeP.CFrame = frame(toe + v(0, 0.2, 0), Vector3.yAxis)
						toeE.Rate = 70 * live * clamp01(t / 0.1)
					end
					if crestLight and crestLight.Parent then
						crestLight.Parent.CFrame = CFrame.new(world(mid[9]) + v(0, 1, 0))
						crestLight.Brightness = 3.2 * flick * clamp01(t / 0.1) * (1 - after)
					end

					-- the ground: cracks written ahead of the toe, rubble, chunks, the scorched road behind
					if t < travel + 0.1 then
						cracks:set((cur.lip + 1.5 - LIP0) / (L - LIP0 + 2))
						if t >= nextChip then
							nextChip += 0.07
							local toe = ground(base:PointToWorldSpace(v(rr(-6, 6), 0, -(cur.lip - 0.5))))
							Inferno.chips(toe + v(0, 0.4, 0), 3, { s0 = 8, s1 = 18, size = 0.5 })
						end
						if t >= nextChunk then
							nextChunk += rr(0.12, 0.2)
							chunk(ground(base:PointToWorldSpace(v(rr(-6, 6), 0, -(cur.lip - 1)))))
						end
					end
					local back0 = math.max(cur.lip - 8 * cur.sx, LIP0)
					while scorched < back0 - 2 and scorched < L do
						scorched += 3
						if Inferno.on("L1") then
							Inferno.flat(
								"L1",
								ground(base:PointToWorldSpace(v(rr(-1, 1), 0, -scorched))) + v(0, 0.05, 0),
								1,
								{
									sprite = "scorch_soot",
									lifetime = NumberRange.new(2.6),
									size = Inferno.snap(rr(5, 6.5), 0.05),
									color = cseq({
										{ 0, rgb(255, 150, 60) },
										{ 0.08, rgb(150, 60, 22) },
										{ 0.3, rgb(46, 28, 20) },
										{ 1, rgb(22, 18, 16) },
									}),
									bright = 1.8,
									transparency = seq({ { 0, 0.45 }, { 0.7, 0.62 }, { 1, 1 } }),
									rotSpeed = NumberRange.new(0),
								},
								3
							)
						end
					end

					-- bodies react on the shared clock
					for _, vi in victims do
						if not vi.done and t >= vi.at then
							vi.done = true
							react(vi.m)
						end
					end

					-- the break: the crest pitches forward and collapses
					if not broke and t >= travel then
						broke = true
						local endp = base * CFrame.new(0, 0, -(L + 1))
						local eg = ground(endp.Position)
						sfx("FM_Tsunami_Crash", endp.Position, model)
						H.kick(model, eg, 0.4, false)
						Inferno.light(eg + v(0, 4, 0), { peak = 3, range = 24, fall = 0.6 })
						Inferno.droplets(eg + v(0, 3, 0), 14, { s0 = 12, s1 = 26, cone = 55 })
						Inferno.smoke(eg + v(0, 2, 0), 6, 3, { s0 = 4, s1 = 9, accel = v(0, 4, 0), box = v(14, 2, 3) })
						Inferno.embers(eg + v(0, 2, 0), 30, { s0 = 6, s1 = 16, box = v(14, 2, 3) })
						for i = -1, 1 do
							Inferno.solid(
								"fm_splash",
								ground((endp * CFrame.new(i * 4.5, 0, rr(-0.5, 0.5))).Position),
								{
									scale = rr(1.2, 1.6) * (if i == 0 then 1.15 else 0.9),
									rise = 0.05,
									hold = 0.18,
									sink = 0.45,
								}
							)
						end
						-- tongues thrown forward and up off the collapsing crest
						if Inferno.on("L2") then
							Inferno.puff(
								"L2",
								CFrame.lookAt(eg + v(0, 2, 0), eg + v(0, 2, 0) + look + v(0, 1.2, 0))
									* CFrame.Angles(-math.pi / 2, 0, 0),
								14,
								{
									sprite = "flames_variety",
									box = v(14, 2, 1),
									shape = Enum.ParticleEmitterShape.Box,
									speed = NumberRange.new(8, 16),
									spread = Vector2.new(30, 30),
									lifetime = NumberRange.new(0.3, 0.5),
									size = seq({ { 0, 1.6 }, { 0.3, 3.2 }, { 1, 1.2 } }),
									color = FLAME,
									bright = 3,
									emit = 0.35,
									accel = v(0, -10, 0),
									orient = Enum.ParticleOrientation.FacingCameraWorldUp,
									rotation = NumberRange.new(-20, 20),
									rotSpeed = NumberRange.new(0),
								},
								1.5
							)
						end
						cracks:flash()
					end
					-- the last image: embers drifting off the road, then nothing
					if after > 0 and after < 0.05 and not state.embers then
						state.embers = true
						for k = 1, 3 do
							local p = ground(base:PointToWorldSpace(v(0, 0, -(LIP0 + (L - LIP0) * k / 3))))
							Inferno.embers(p + v(0, 0.8, 0), 12, { s0 = 1, s1 = 4, rise = 4, box = v(10, 0.5, 6) })
						end
					end
				end, function()
					sheetHolder:Destroy()
				end)
			end,
		},
	}
end

return Tsunami4
