--!nocheck
-- V6: the Warrior V6 signature layers on top of the Storm kit (creative-work/warrior-v6/vfx/move_sheets.md).
-- Seven solids modelled in Blender (blender-3d-modeler; LegendsOn group meshes): each is a dark forged-steel body and a
-- cyan crystal body, built from the move's clock. Drawn rune art (vfx-designer, drawn in code): three ground sigils,
-- a rune band, a 4-frame diamond burst, crystal shards. Cyan for everything; red only on the parry shatter and the
-- Skyfall peak. Presentation only: nothing here deals damage, sends anything or changes timing.

local AssetService = game:GetService("AssetService")
local RunService = game:GetService("RunService")
local Storm = require(script.Parent.Storm)

local V6 = {}
local v = Vector3.new
local TAU = math.pi * 2

-- the palette by time: born ice-white, cyan at the peak, ice blue, cooling to steel. Red: the parry and Skyfall peak.
V6.WHITE = Color3.fromRGB(235, 250, 255)
V6.CYAN = Color3.fromRGB(110, 210, 250)
V6.ICE = Color3.fromRGB(150, 225, 255)
V6.STEEL = Color3.fromRGB(20, 26, 34)
V6.RED = Color3.fromRGB(255, 26, 46)

-- per solid, per body: the mesh, its size and its offset from the solid's origin, in studs (as imported)
local S = {
	Crescent = { -- horns +-Y, flies toward -X (the belly)
		Steel = { 122215910502575, v(1.25668, 3.71348, 0.14), v(-1.37166, 0, 0) },
		Crystal = { 86861999517681, v(1.05088, 3.71348, 0.2), v(-1.26876, 0, 0) },
		Gem = { 99170600590084, v(0.6, 1.1, 0.6), v(-1.62, 0, 0) },
	},
	IceCrown = { -- grows up +Y from the origin
		Crystal = { 80944125071948, v(2.00898, 2.99602, 2.87638), v(0.0655, 1.40199, 0.0219) },
		Steel = { 98371313512885, v(2.42736, 0.35625, 2.33672), v(-0.05781, 0.05, -0.02562) },
	},
	SpikeRing = { -- flat ring radius 4.25, crystal spikes rising off its rim
		Steel = { 114664474926204, v(8.5, 0.18, 8.5), v(0, 0.09, 0) },
		Crystal = { 95169658187777, v(9.23638, 2.78689, 9.21389), v(0.05872, 1.41238, -0.07285) },
	},
	Chevron = { -- flat in XZ, the point toward -X
		Steel = { 74844028410916, v(1.9, 0.14, 2.7), v(-0.05, 0, 0) },
		Crystal = { 112950670380553, v(1.17, 0.28, 1.96), v(-0.035, 0, 0) },
	},
	SawRing = { -- flat in XZ, outer teeth to ~3.9
		Steel = { 105710170497967, v(7.89842, 0.18, 7.56067), v(0, 0, 0) },
		Crystal = { 104141845614193, v(5.68177, 0.26, 5.69406), v(0, 0, 0) },
	},
	HexBarrier = { -- in the YZ plane, facing +-X
		Steel = { 93807713856113, v(0.28, 4.4, 3.81051), v(0, 0, 0) },
		Crystal = { 122000490466785, v(0.27, 2.7, 2.33827), v(-0.085, 0, 0) },
	},
	Pillar = { -- 9 tall from the origin, two crossed bands at 4.2
		Crystal = { 95478165759146, v(4.12934, 9.12704, 4.55421), v(-0.10855, 4.43648, 0.09219) },
		Steel = { 139770072044698, v(4.1, 5.36701, 3.90677), v(0, 2.53502, 0) },
	},
}

-- the drawn art (LegendsOn group images)
local IMG = {
	band = "rbxassetid://137905857924451",
	bandRed = "rbxassetid://138790583175632",
	crown = "rbxassetid://121110804046356",
	orbit = "rbxassetid://138431968237388",
	judgement = "rbxassetid://105647930189958",
	judgementRed = "rbxassetid://84392713013944",
	burst = "rbxassetid://73997841096942",
	burstRed = "rbxassetid://86492897215135",
	shards = "rbxassetid://136487330444226",
}
V6.IMG = IMG

-- ------------------------------------------------------------------ templates (MeshId cannot be set on a new part)
local templates = {}
local loading = false
function V6.prepare()
	if loading then
		return
	end
	loading = true
	for solid, bodies in S do
		for body, d in bodies do
			task.spawn(function()
				local ok, made = pcall(function()
					return AssetService:CreateMeshPartAsync(
						Content.fromUri("rbxassetid://" .. d[1]),
						{ RenderFidelity = Enum.RenderFidelity.Precise, CollisionFidelity = Enum.CollisionFidelity.Box }
					)
				end)
				if ok and made then
					made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch = true, false, false, false
					made.CastShadow = false
					made.Name = "V6_" .. solid .. "_" .. body
					templates[solid .. "_" .. body] = made
				elseif RunService:IsStudio() then
					warn("[V6] mesh " .. solid .. "_" .. body .. " not made: " .. tostring(made))
				end
			end)
		end
	end
end

local function look(p: BasePart, body: string, col: Color3, alpha: number, hot: boolean?)
	if body == "Steel" then
		p.Material = Enum.Material.Metal
		p.Color = V6.STEEL
		p.Reflectance = 0.15
		p.Transparency = 1 - alpha
	elseif body == "Gem" or hot then
		-- only small hot things glow: the gem always, the crystal only on its birth flash and its red beat
		p.Material = Enum.Material.Neon
		p.Color = col
		p.Transparency = 1 - alpha * (if body == "Gem" then 1 else 0.85)
	else
		-- the crystal body reads as faceted ice, not a glowing blob: glass tinted by the colour path
		p.Material = Enum.Material.Glass
		p.Color = col
		p.Reflectance = 0.05
		p.Transparency = 1 - alpha * 0.72
	end
end

local function lerpColor(x: number, red: boolean?): Color3
	if red then
		return V6.RED
	end
	if x < 0.12 then
		return V6.WHITE:Lerp(V6.CYAN, x / 0.12)
	elseif x < 0.6 then
		return V6.CYAN:Lerp(V6.ICE, (x - 0.12) / 0.48)
	end
	return V6.ICE:Lerp(V6.STEEL, (x - 0.6) / 0.4 * 0.7)
end
V6.color = lerpColor

-- A solid played for `life` seconds. o.at(t, x) -> CFrame, o.scale(t, x) -> number or Vector3 (per axis),
-- o.alpha(t, x) -> 0..1, o.red(t, x) -> true while it burns red, o.steel = false to drop the steel body.
function V6.solid(name: string, life: number, o)
	if not Storm.on(o.layer or "air") then
		return nil
	end
	local parts = {}
	for body, d in S[name] do
		local tpl = templates[name .. "_" .. body]
		if tpl and not (body == "Steel" and o.steel == false) then
			local p = tpl:Clone()
			look(p, body, V6.WHITE, 0)
			p.Parent = workspace.Terrain
			table.insert(parts, { p = p, body = body, size = d[2], off = d[3] })
		end
	end
	if #parts == 0 then
		return nil
	end
	local t0 = os.clock()
	local conn
	local function step()
		local t = os.clock() - t0
		local x = math.clamp(t / life, 0, 1)
		local cf = o.at(t, x)
		local sc = if o.scale then o.scale(t, x) else 1
		local scv = if typeof(sc) == "Vector3" then sc else v(sc, sc, sc)
		local a = if o.alpha then o.alpha(t, x) else (1 - x) ^ 1.5
		local red = o.red and o.red(t, x)
		local col = lerpColor(x, red)
		local hot = red or o.glow or t < (o.flash or 0.05)
		for _, e in parts do
			local s = e.size * scv
			if s.X < 0.01 or s.Y < 0.01 or s.Z < 0.01 then
				e.p.Transparency = 1
			else
				e.p.Size = s
				e.p.CFrame = cf * CFrame.new(e.off * scv)
				look(e.p, e.body, col, a, hot)
			end
		end
		if t >= life then
			conn:Disconnect()
			for _, e in parts do
				e.p:Destroy()
			end
		end
	end
	conn = RunService.RenderStepped:Connect(step)
	step()
	return parts
end

-- ------------------------------------------------------------------ drawn art
local function holder(cf: CFrame, life: number)
	local p, a = Storm.holder(cf, life + 0.6)
	return p, a
end

local function emit(a: Attachment, spec)
	local e = Instance.new("ParticleEmitter")
	e.Texture = spec.tex
	e.Enabled = false
	e.LightEmission = spec.emit or 1
	e.Brightness = spec.bright or 2
	e.LightInfluence = 0
	e.Lifetime = if typeof(spec.life) == "NumberRange" then spec.life else NumberRange.new(spec.life)
	e.Speed = spec.speed or NumberRange.new(0)
	e.SpreadAngle = spec.spread or Vector2.zero
	e.Size = spec.size
	e.Transparency = spec.transparency
		or NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.6, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
	e.Color = spec.color or ColorSequence.new(V6.CYAN)
	e.Rotation = spec.rotation or NumberRange.new(0)
	e.RotSpeed = spec.rotSpeed or NumberRange.new(0)
	e.Orientation = spec.orient or Enum.ParticleOrientation.FacingCamera
	e.EmissionDirection = spec.dir or Enum.NormalId.Top
	e.ZOffset = spec.z or 0
	if spec.flip then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	if spec.drag then
		e.Drag = spec.drag
	end
	if spec.accel then
		e.Acceleration = spec.accel
	end
	e.Parent = a
	e:Emit(spec.n or 1)
	return e
end

local function seq(t)
	local k = {}
	for _, p in t do
		table.insert(k, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(k)
end
V6.seq = seq

-- a ground sigil: writes itself in (snap past its size, settle), turns slowly, cools out. o.red for the red one.
function V6.sigil(kind: string, pos: Vector3, r: number, o)
	o = o or {}
	if not Storm.on(o.layer or "ground") then
		return
	end
	local life = o.life or 1
	local _, a = holder(CFrame.new(pos + v(0, 0.08, 0)), life)
	local d = r * 2
	emit(a, {
		tex = IMG[kind],
		life = NumberRange.new(life),
		speed = NumberRange.new(0.01),
		orient = Enum.ParticleOrientation.VelocityPerpendicular,
		size = seq({ { 0, d * 0.55 }, { 0.05, d * 1.06 }, { 0.12, d }, { 1, d * (o.grow or 1.04) } }),
		color = ColorSequence.new(o.color or Color3.new(1, 1, 1)),
		bright = o.bright or 2.2,
		rotation = NumberRange.new(o.rot or 0),
		rotSpeed = NumberRange.new(o.spin or 18),
		transparency = o.transparency or seq({ { 0, 0.6 }, { 0.04, 0 }, { 0.5, 0.12 }, { 1, 1 } }),
	})
end

-- the diamond burst (4 frames) at a contact, facing the camera; o.red for the parry / Skyfall peak
function V6.burst(pos: Vector3, size: number, o)
	o = o or {}
	if not Storm.on(o.layer or "air") then
		return
	end
	local life = o.life or 0.16
	local _, a = holder(CFrame.new(pos), life)
	emit(a, {
		tex = if o.red then IMG.burstRed else IMG.burst,
		flip = true,
		life = NumberRange.new(life),
		size = seq({ { 0, size * 0.6 }, { 0.25, size }, { 1, size * 1.15 } }),
		color = ColorSequence.new(Color3.new(1, 1, 1)),
		bright = o.bright or 3,
		rotation = NumberRange.new(o.rot or 0),
		transparency = seq({ { 0, 0 }, { 0.7, 0.05 }, { 1, 1 } }),
		z = 0.5,
	})
end

-- crystal shards thrown off a contact, tumbling, falling
function V6.shards(pos: Vector3, dir: Vector3, n: number, o)
	o = o or {}
	if not Storm.on(o.layer or "air") then
		return
	end
	local cf = CFrame.lookAt(pos, pos + (if dir.Magnitude > 0.01 then dir.Unit else Vector3.yAxis))
	local _, a = holder(cf * CFrame.Angles(-math.pi / 2, 0, 0), 0.9)
	emit(a, {
		tex = IMG.shards,
		n = n,
		life = NumberRange.new(0.35, 0.6),
		speed = NumberRange.new(o.speed0 or 14, o.speed1 or 26),
		spread = o.spread or Vector2.new(35, 35),
		size = seq({ { 0, o.size or 0.7 }, { 1, (o.size or 0.7) * 0.6 } }),
		color = ColorSequence.new(if o.red then V6.RED else V6.ICE),
		bright = 2.4,
		rotation = NumberRange.new(0, 360),
		rotSpeed = NumberRange.new(-420, 420),
		drag = 4,
		accel = v(0, -30, 0),
		transparency = seq({ { 0, 0 }, { 0.75, 0.15 }, { 1, 1 } }),
	})
end

-- a rune band ring: the band texture round a circle of radius r in cf's XZ plane, standing up along cf's Y
-- (o.height studs tall), turning o.spin deg/s, written on in o.draw seconds, cooling out.
function V6.band(cf: CFrame, r: number, o)
	o = o or {}
	if not Storm.on(o.layer or "air") then
		return
	end
	local life = o.life or 0.6
	local segs = o.segs or 10
	local base = Storm.holder(cf, life + 0.1)
	local atts, beams = {}, {}
	for i = 1, segs + 1 do
		local at = Instance.new("Attachment")
		at.Parent = base
		atts[i] = at
	end
	for i = 1, segs do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = atts[i], atts[i + 1]
		b.FaceCamera = false
		b.Segments = 6
		b.Texture = if o.red then IMG.bandRed else IMG.band
		b.TextureMode = Enum.TextureMode.Static
		b.TextureLength = 1
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Brightness = o.bright or 2.4
		b.Color = ColorSequence.new(Color3.new(1, 1, 1))
		b.Width0, b.Width1 = o.height or 0.8, o.height or 0.8
		b.Transparency = NumberSequence.new(1)
		b.Parent = base
		beams[i] = b
	end
	local t0 = os.clock()
	local conn
	local spin = math.rad(o.spin or 90)
	local draw = o.draw or 0.08
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local x = math.clamp(t / life, 0, 1)
		if t >= life then
			conn:Disconnect()
			return
		end
		local wcf = if o.follow then o.follow() else cf
		local k = Storm.outExpo(math.min(t / draw, 1))
		local R = r * (0.85 + 0.15 * k) * (1 + (o.grow or 0) * x)
		local th0 = spin * t
		local arc = TAU / segs
		local h = (4 / 3) * math.tan(arc / 4) * R
		for i = 1, segs + 1 do
			local th = th0 + arc * (i - 1)
			local p = v(math.cos(th) * R, (o.rise or 0) * x, math.sin(th) * R)
			local tan = v(-math.sin(th), 0, math.cos(th))
			atts[i].WorldCFrame = wcf * CFrame.fromMatrix(p, tan, Vector3.yAxis)
		end
		local alpha = math.clamp(1 - x, 0, 1) ^ 1.2
		for i, b in beams do
			b.CurveSize0, b.CurveSize1 = h, -h
			local shown = (i - 1) / segs <= k
			b.Transparency = NumberSequence.new(if shown then 1 - alpha * 0.95 else 1)
		end
	end)
	return base
end

return V6
