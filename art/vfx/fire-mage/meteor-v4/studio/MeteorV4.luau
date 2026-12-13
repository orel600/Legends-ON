-- MeteorV4 (test place only; representative prototype, one meteor, no barrage, no sound).
-- Client-side look of the Fire Mage meteor, driven from one cast clock:
--   0.00 gather on the staff crystal -> 0.42 launch fireball from the crystal skyward (the FM5_Meteors "Cast")
--   -> 0.95 the meteor enters high on a steep slant -> CONTACT (accelerating fall) -> staged impact per ref 068
--   -> fire, smoke and debris dissipate -> crater cools and fades by recovery.
-- Art: rock = Blender bake (shell SurfaceAppearance over a Neon core); flame and smoke = Mantaflow atlases rendered
-- offline (Cycles) and packed 4x4 @ 1024; support sprites from the vfx-designer library; one code-drawn glow card.
-- No gameplay: damage, hitbox, cooldown and timing stay in the game's own systems.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local M = {}

local IMG = {
	cometFire = "rbxassetid://79264087072385", -- 4x4 @1024 (256 px cells), Mantaflow comet flame, head up
	cometFire8 = "rbxassetid://103419366475630", -- 8x8 @1024 (128 px cells), same frames: sharpness A/B only
	cometSmoke = "rbxassetid://109101308421105",
	boomFire = "rbxassetid://107116766192247", -- eruption column, one-shot (v2: starts at sim frame 9, past the dome)
	boomSmoke = "rbxassetid://108436633041196", -- smoke cap, one-shot (v2: lifted greys, faded cut base)
	glow = "rbxassetid://118017412808299",
	crater = "rbxassetid://70645337302237",
	scorch = "rbxassetid://108342422445529",
	shock = "rbxassetid://86819384644750",
	dust = "rbxassetid://85845312348579",
	embers = "rbxassetid://116391176531731",
	flash = "rbxassetid://71512258659190",
	sparks = "rbxassetid://98059581375332",
	puff = "rbxassetid://140470566964091",
}
M.IMG = IMG

-- numbers (one table, top of file)
local T = {
	launchAt = 0.42, -- FM5_Meteors Cast marker
	launchDur = 0.4,
	launchRise = 62,
	enterAt = 0.85,
	fallDur = 1.05,
	meteorSize = 8.4, -- 1.45 x Mage height (5.8)
	startOffset = Vector3.new(-26, 78, 20), -- right, up, forward of the target (character frame)
	recovery = 5.2, -- seconds after contact until the crater is gone
}
M.T = T

local HOT = Color3.fromRGB(255, 236, 190)
local AMBER = Color3.fromRGB(255, 150, 55)
local EMBER = Color3.fromRGB(255, 95, 25)

local fxFolder: Folder? = nil
local layer = ""
local stats = { emitters = {}, peak = 0, peakAt = 0, maxDt = 0, lightsPeak = 0, t0 = 0 }

local function on(name: string): boolean
	return layer == "" or layer == name
end

local function folder(): Folder
	if fxFolder == nil or fxFolder.Parent == nil then
		local f = Instance.new("Folder")
		f.Name = "MeteorV4_FX"
		f.Parent = workspace
		fxFolder = f
	end
	return fxFolder :: Folder
end

local function seq(...): NumberSequence
	local a = { ... }
	local ks = {}
	for i = 1, #a, 2 do
		table.insert(ks, NumberSequenceKeypoint.new(a[i], a[i + 1]))
	end
	return NumberSequence.new(ks)
end

local function cseq(...): ColorSequence
	local a = { ... }
	local ks = {}
	for i = 1, #a, 2 do
		table.insert(ks, ColorSequenceKeypoint.new(a[i], a[i + 1]))
	end
	return ColorSequence.new(ks)
end

local function carrier(name: string, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = cf
	p.Parent = folder()
	return p
end

local function att(parent: Instance, cf: CFrame?): Attachment
	local a = Instance.new("Attachment")
	a.CFrame = cf or CFrame.new()
	a.Parent = parent
	return a
end

-- every emitter is registered so the live particle count can be estimated each frame (rate x min(on time, life) +
-- bursts still alive); Roblox exposes no live particle counter to scripts
local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Rate = 0
	e.LightEmission = 1
	e.LightInfluence = 0
	e.ZOffset = 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	table.insert(stats.emitters, { e = e, on = nil :: number?, off = nil :: number?, bursts = {} })
	return e
end

local function rec(e: ParticleEmitter)
	for _, r in stats.emitters do
		if r.e == e then
			return r
		end
	end
	return nil
end

local function start(e: ParticleEmitter)
	e.Enabled = true
	local r = rec(e)
	if r then
		r.on = os.clock()
		r.off = nil
	end
end

local function stop(e: ParticleEmitter)
	e.Enabled = false
	local r = rec(e)
	if r and r.on and not r.off then
		r.off = os.clock()
	end
end

local function burst(e: ParticleEmitter, n: number)
	e:Emit(n)
	local r = rec(e)
	if r then
		table.insert(r.bursts, { t = os.clock(), n = n })
	end
end

local function liveEstimate(now: number): number
	local total = 0
	for _, r in stats.emitters do
		local life = r.e.Lifetime.Max
		if r.on then
			local onFor = (r.off or now) - r.on
			local since = if r.off then now - r.off else 0
			total += r.e.Rate * math.max(0, math.min(onFor, life) - since)
		end
		for _, b in r.bursts do
			if now - b.t < life then
				total += b.n
			end
		end
	end
	return total
end

local function countLights(): number
	local n = 0
	for _, d in folder():GetDescendants() do
		if d:IsA("Light") and d.Enabled and d.Brightness > 0.05 then
			n += 1
		end
	end
	return n
end

local function tween(dur: number, fn: (number) -> ()): ()
	task.spawn(function()
		local t0 = os.clock()
		while true do
			local x = (os.clock() - t0) / dur
			if x >= 1 then
				fn(1)
				return
			end
			fn(x)
			RunService.RenderStepped:Wait()
		end
	end)
end

local function groundY(p: Vector3, ignore: { Instance }): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(p + Vector3.new(0, 40, 0), Vector3.new(0, -120, 0), params)
	return if hit then hit.Position.Y else p.Y
end

local function alongY(pos: Vector3, dir: Vector3): CFrame
	local d = dir.Unit
	local ref = if math.abs(d.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
	local right = ref:Cross(d).Unit
	return CFrame.fromMatrix(pos, right, d)
end

local function ease3(x: number): number
	return 1 - (1 - x) ^ 3
end

---------------------------------------------------------------------------------------------------- the meteor body
local function meteorModel(size: number): Model?
	local assets = ReplicatedStorage:FindFirstChild("MeteorV4Assets")
	local src = assets and assets:FindFirstChild("MeteorA_ShellCore")
	if src == nil then
		return nil
	end
	local m = src:Clone() :: Model
	m:ScaleTo(m:GetScale() * size / m:GetExtentsSize().Magnitude * math.sqrt(3))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = true
		end
	end
	return m
end

local function rockPiece(size: number): BasePart?
	local assets = ReplicatedStorage:FindFirstChild("MeteorV4Assets")
	local src = assets and assets:FindFirstChild("MeteorB_Overlay")
	local shell = src and src:FindFirstChildWhichIsA("MeshPart", true)
	if shell == nil then
		return nil
	end
	local p = shell:Clone() :: MeshPart
	local s = p.Size
	p.Size = s * (size / math.max(s.X, s.Y, s.Z))
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Color = Color3.fromRGB(255, 110, 35) -- the Neon under the Overlay map = glowing cracks on each chunk
	return p
end

-------------------------------------------------------------------------------------------------------- gather
local function gather(crystal: Attachment)
	local host = carrier("Gather", crystal.WorldCFrame)
	local a = att(host)
	local glow = emitter(a, {
		Texture = IMG.glow,
		Orientation = Enum.ParticleOrientation.FacingCamera,
		Lifetime = NumberRange.new(10),
		Speed = NumberRange.new(0),
		LockedToPart = true,
		Size = seq(0, 3.2, 1, 3.2),
		Color = cseq(0, AMBER, 1, AMBER),
		Transparency = seq(0, 0.25, 1, 0.25),
	})
	local motes = emitter(a, {
		Texture = IMG.embers,
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.Random,
		Shape = Enum.ParticleEmitterShape.Sphere,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		Lifetime = NumberRange.new(0.3, 0.42),
		Speed = NumberRange.new(5, 8),
		Rate = 22,
		LockedToPart = true,
		Size = seq(0, 0.35, 1, 0.1),
		Color = cseq(0, AMBER, 1, HOT),
		Transparency = seq(0, 1, 0.3, 0, 1, 0.2),
	})
	local light = Instance.new("PointLight")
	light.Color = AMBER
	light.Range = 10
	light.Brightness = 0
	light.Shadows = false
	light.Parent = host
	if on("launch") then
		burst(glow, 1)
		start(motes)
	end
	local alive = true
	task.spawn(function()
		while alive do
			host.CFrame = crystal.WorldCFrame
			RunService.RenderStepped:Wait()
		end
	end)
	tween(T.launchAt, function(x)
		glow.Size = seq(0, 0.6 + 2.6 * x * x, 1, 0.6 + 2.6 * x * x)
		light.Brightness = if on("launch") or layer == "" then 2.4 * x else 0
	end)
	task.delay(T.launchAt, function()
		stop(motes)
		alive = false
		tween(0.12, function(x)
			light.Brightness = 2.4 * (1 - x)
			glow.Transparency = seq(0, 0.25 + 0.75 * x, 1, 0.25 + 0.75 * x)
		end)
		task.delay(0.5, function()
			host:Destroy()
		end)
	end)
end

-- a fire head that flies along a path: VelocityParallel flame flipbook (texture up = travel, head forward), a
-- camera-facing shroud of the same flame so the head keeps its volume end-on, the head-on glow card and embers
local function fireHead(host: Part, size: number, opts: { [string]: any })
	local flameLen = size * 2.6
	local a = att(host)
	local flame = emitter(att(host, CFrame.new(0, -(0.33 * flameLen + size * 0.12), 0)), {
		Texture = opts.atlas or IMG.cometFire,
		FlipbookLayout = if opts.grid8
			then Enum.ParticleFlipbookLayout.Grid8x8
			else Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.Loop,
		FlipbookFramerate = NumberRange.new(if opts.grid8 then 60 else 18),
		FlipbookStartRandom = true,
		Orientation = if opts.upright
			then Enum.ParticleOrientation.FacingCameraWorldUp
			else Enum.ParticleOrientation.VelocityParallel,
		EmissionDirection = Enum.NormalId.Top,
		Lifetime = NumberRange.new(0.42, 0.5),
		Speed = NumberRange.new(0.05),
		Rate = 9,
		LockedToPart = true,
		Size = seq(0, flameLen * 0.92, 1, flameLen),
		Color = cseq(0, Color3.fromRGB(255, 150, 72), 1, Color3.fromRGB(240, 96, 34)),
		Transparency = seq(0, 1, 0.18, 0.2, 0.75, 0.28, 1, 1),
		LightEmission = 0.55,
		ZOffset = -0.5,
	})
	local shroud = emitter(a, {
		Texture = opts.atlas or IMG.cometFire,
		FlipbookLayout = if opts.grid8
			then Enum.ParticleFlipbookLayout.Grid8x8
			else Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.Loop,
		FlipbookFramerate = NumberRange.new(if opts.grid8 then 60 else 18),
		FlipbookStartRandom = true,
		Orientation = Enum.ParticleOrientation.FacingCamera,
		Lifetime = NumberRange.new(0.3, 0.4),
		Speed = NumberRange.new(0),
		Rate = 10,
		LockedToPart = true,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-60, 60),
		Size = seq(0, size * 1.05, 1, size * 1.35),
		Color = cseq(0, Color3.fromRGB(255, 175, 105), 1, Color3.fromRGB(255, 115, 45)),
		Transparency = seq(0, 1, 0.25, 0.42, 1, 1),
		LightEmission = 0.7,
		ZOffset = -0.3,
	})
	local glow = emitter(a, {
		Texture = IMG.glow,
		Orientation = Enum.ParticleOrientation.FacingCamera,
		Lifetime = NumberRange.new(20),
		Speed = NumberRange.new(0),
		LockedToPart = true,
		Size = seq(0, size * 2.4, 1, size * 2.4),
		Color = cseq(0, AMBER, 1, AMBER),
		Transparency = seq(0, 0.55, 1, 0.55),
		ZOffset = -1,
	})
	local embers = emitter(att(host, CFrame.new(0, -size * 0.3, 0)), {
		Texture = IMG.embers,
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.Random,
		EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(35, 35),
		Lifetime = NumberRange.new(0.45, 0.8),
		Speed = NumberRange.new(6, 16),
		Drag = 2.5,
		Rate = opts.emberRate or 10,
		Rotation = NumberRange.new(0, 360),
		Size = seq(0, size * 0.07, 1, size * 0.02),
		Color = cseq(0, HOT, 0.4, AMBER, 1, EMBER),
		Transparency = seq(0, 0, 0.7, 0.2, 1, 1),
	})
	-- seen down the path the VelocityParallel flame turns edge-on: a radial flame burst takes over there
	local headOn = emitter(a, {
		Texture = IMG.flash,
		Orientation = Enum.ParticleOrientation.FacingCamera,
		Lifetime = NumberRange.new(0.22, 0.3),
		Speed = NumberRange.new(0),
		Rate = 14,
		LockedToPart = true,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-90, 90),
		Size = seq(0, size * 1.6, 1, size * 2.3),
		Color = cseq(0, Color3.fromRGB(255, 190, 120), 1, Color3.fromRGB(255, 120, 50)),
		Transparency = seq(0, 1, 1, 1),
		LightEmission = 0.75,
		ZOffset = -0.4,
	})
	local fT = { 0, 1, 0.18, 0.2, 0.75, 0.28, 1, 1 }
	local function blend(dir: Vector3)
		-- 0 = path seen side-on, 1 = straight down the path
		local cam = workspace.CurrentCamera
		local k = math.abs(cam.CFrame.LookVector:Dot(dir.Unit))
		local w = math.clamp((k - 0.6) / 0.3, 0, 1)
		w = w * w * (3 - 2 * w)
		flame.Transparency =
			seq(fT[1], fT[2], fT[3], fT[4] + (1 - fT[4]) * w, fT[5], fT[6] + (1 - fT[6]) * w, fT[7], fT[8])
		headOn.Transparency = seq(0, 1, 0.2, 1 - 0.85 * w, 1, 1)
	end
	return { flame = flame, shroud = shroud, glow = glow, embers = embers, headOn = headOn, blend = blend }
end

-------------------------------------------------------------------------------------------------------- launch
local function launch(crystal: Attachment, toward: Vector3)
	local p0 = crystal.WorldPosition
	local up = (Vector3.new(0, 1, 0) * 0.93 + (toward - p0) * Vector3.new(1, 0, 1).Unit * 0.07).Unit
	local p1 = p0 + up * T.launchRise
	local host = carrier("Launch", alongY(p0, up))
	local h = fireHead(host, 2.6, { emberRate = 10, upright = true })
	local light = Instance.new("PointLight")
	light.Color = AMBER
	light.Range = 16
	light.Brightness = 2.6
	light.Shadows = false
	light.Enabled = on("launch") or layer == ""
	light.Parent = host
	if on("launch") then
		start(h.flame)
		start(h.shroud)
		burst(h.glow, 1)
		start(h.embers)
	end
	tween(T.launchDur, function(x)
		local k = x * x * (3 - 2 * x) * 0.35 + x * 0.65
		host.CFrame = alongY(p0:Lerp(p1, k), up)
		light.Brightness = 2.6 * (1 - x * x)
		if x > 0.75 then
			local f = (x - 0.75) / 0.25
			h.glow.Transparency = seq(0, 0.45 + 0.55 * f, 1, 0.45 + 0.55 * f)
		end
		if x >= 1 then
			stop(h.flame)
			stop(h.shroud)
			stop(h.embers)
			task.delay(1, function()
				host:Destroy()
			end)
		end
	end)
end

-------------------------------------------------------------------------------------------------------- impact
local function impact(at: Vector3, dir: Vector3, ignore: { Instance }, light: PointLight?)
	local gy = groundY(at, ignore)
	local g = Vector3.new(at.X, gy, at.Z)
	local flat = (dir * Vector3.new(1, 0, 1))
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	local host = carrier("Impact", CFrame.new(g))
	local up = att(host) -- +Y up: VelocityPerpendicular particles with an upward velocity lie flat on the ground

	-- 1. white-hot flash sphere (0.08 s) + the local light spike + a ground flash ring
	if on("flash") then
		local s = Instance.new("Part")
		s.Shape = Enum.PartType.Ball
		s.Material = Enum.Material.Neon
		s.Color = HOT
		s.Anchored = true
		s.CanCollide = false
		s.CanQuery = false
		s.CastShadow = false
		s.Size = Vector3.one * 2
		s.CFrame = CFrame.new(g + Vector3.new(0, 1.5, 0))
		s.Parent = folder()
		tween(0.09, function(x)
			s.Size = Vector3.one * (2 + 12 * ease3(math.min(x / 0.45, 1)))
			s.Transparency = if x < 0.45 then 0 else (x - 0.45) / 0.55
			s.Color = HOT:Lerp(AMBER, x)
			if x >= 1 then
				s:Destroy()
			end
		end)
		local ring = emitter(up, {
			Texture = IMG.flash,
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			EmissionDirection = Enum.NormalId.Top,
			Lifetime = NumberRange.new(0.28),
			Speed = NumberRange.new(0.01),
			LockedToPart = true,
			Rotation = NumberRange.new(0, 360),
			Size = seq(0, 6, 0.3, 22, 1, 26),
			Color = cseq(0, HOT, 0.4, AMBER, 1, EMBER),
			Transparency = seq(0, 0, 0.35, 0.2, 1, 1),
			ZOffset = 0.4,
		})
		burst(ring, 1)
	end
	if light then
		light.Parent = host
		light.Enabled = on("flash") or layer == ""
		tween(1.4, function(x)
			light.Range = 22 + 10 * (1 - x)
			light.Brightness = if x < 0.06 then 5.5 else 5.5 * (1 - (x - 0.06) / 0.94) ^ 2
			light.Color = HOT:Lerp(EMBER, math.min(x * 1.6, 1))
		end)
	end

	-- 2. eruption column: the Mantaflow burst atlas, white-hot to amber, upright (one-shot flipbook)
	if on("column") then
		local colSize = 30
		local col = emitter(att(host, CFrame.new(0, colSize * 0.5 - 1.6, 0)), {
			Texture = IMG.boomFire,
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
			FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Orientation = Enum.ParticleOrientation.FacingCameraWorldUp,
			Lifetime = NumberRange.new(1.05),
			Speed = NumberRange.new(0),
			LockedToPart = true,
			Size = seq(0, colSize, 1, colSize * 1.08),
			Color = cseq(
				0,
				Color3.fromRGB(255, 200, 140),
				0.25,
				Color3.fromRGB(255, 150, 78),
				1,
				Color3.fromRGB(235, 105, 40)
			),
			Transparency = seq(0, 0, 0.8, 0.15, 1, 1),
			LightEmission = 0.6,
		})
		burst(col, 1)
		task.delay(0.05, function()
			burst(col, 1)
		end)
	end

	-- 3. 6 rock chunks of the meteor's own material on ballistic arcs (one bounce, settle, cool, fade)
	if on("debris") then
		for i = 1, 6 do
			local p = rockPiece(1.3 + math.random() * 1.2)
			if p then
				local ang = (i / 6) * math.pi * 2 + math.random() * 0.6
				local out = Vector3.new(math.cos(ang), 0, math.sin(ang))
				local v = out * (16 + math.random() * 14) + Vector3.new(0, 30 + math.random() * 16, 0)
				local pos = g + Vector3.new(0, 1.5, 0) + out * 1.5
				local spin = CFrame.Angles(math.random() * 0.4, math.random() * 0.4, math.random() * 0.4)
				p.CFrame = CFrame.new(pos)
				p.Parent = folder()
				local trail
				if i % 2 == 0 then
					trail = emitter(p, {
						Texture = IMG.puff,
						FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
						FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
						Lifetime = NumberRange.new(0.5, 0.7),
						Speed = NumberRange.new(0),
						Rate = 14,
						LightEmission = 0,
						LightInfluence = 0.8,
						Rotation = NumberRange.new(0, 360),
						Size = seq(0, 0.8, 1, 2.2),
						Color = cseq(0, Color3.fromRGB(255, 190, 140), 1, Color3.fromRGB(150, 145, 140)),
						Transparency = seq(0, 0.3, 1, 1),
					})
					start(trail)
				end
				task.spawn(function()
					local bounced = false
					local cf = p.CFrame
					local last = os.clock()
					local t0 = last
					while os.clock() - t0 < 2.4 do
						local now = os.clock()
						local dt = math.min(now - last, 1 / 20)
						last = now
						v += Vector3.new(0, -95, 0) * dt
						local np = cf.Position + v * dt
						local floor = gy + p.Size.Y * 0.35
						if np.Y < floor then
							np = Vector3.new(np.X, floor, np.Z)
							if not bounced then
								bounced = true
								v = Vector3.new(v.X * 0.35, -v.Y * 0.22, v.Z * 0.35)
							else
								v = Vector3.zero
								spin = CFrame.new()
								if trail then
									stop(trail)
								end
							end
						end
						cf = CFrame.new(np) * (cf - cf.Position) * spin
						p.CFrame = cf
						RunService.RenderStepped:Wait()
					end
					if trail then
						stop(trail)
					end
					p.Color = Color3.fromRGB(120, 45, 20)
					task.wait(T.recovery - 3.4)
					tween(0.8, function(x)
						p.Transparency = x
						if x >= 1 then
							p:Destroy()
						end
					end)
				end)
			end
		end
	end

	-- 4. small molten sparks (native)
	if on("sparks") then
		local sp = emitter(att(host, CFrame.new(0, 1, 0)), {
			Texture = IMG.sparks,
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2,
			FlipbookMode = Enum.ParticleFlipbookMode.Random,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(65, 65),
			Lifetime = NumberRange.new(0.5, 0.95),
			Speed = NumberRange.new(28, 55),
			Acceleration = Vector3.new(0, -70, 0),
			Drag = 1.2,
			Size = seq(0, 1.1, 1, 0.3),
			Color = cseq(0, HOT, 0.5, AMBER, 1, EMBER),
			Transparency = seq(0, 0, 0.8, 0.2, 1, 1),
		})
		burst(sp, 9) -- 12 -> 9: room for the 4-puff smoke cap inside the 60-particle budget
	end

	-- 5. fast flat ground shockwave ring + grey-brown dust puffs rolling out
	if on("shock") then
		local sw = emitter(up, {
			Texture = IMG.shock,
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
			FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			EmissionDirection = Enum.NormalId.Top,
			Lifetime = NumberRange.new(0.42),
			Speed = NumberRange.new(0.01),
			LockedToPart = true,
			Rotation = NumberRange.new(0, 360),
			Size = seq(0, 10, 0.4, 38, 1, 48),
			Color = cseq(0, Color3.fromRGB(255, 225, 180), 1, Color3.fromRGB(230, 200, 170)),
			Transparency = seq(0, 0.05, 1, 1),
			LightEmission = 0.6,
			ZOffset = 0.5,
		})
		burst(sw, 1)
	end
	if on("dust") then
		local dust = emitter(att(host, CFrame.new(0, 1.2, 0)), {
			Texture = IMG.dust,
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
			FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Shape = Enum.ParticleEmitterShape.Cylinder,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
			Lifetime = NumberRange.new(1.1, 1.5),
			Speed = NumberRange.new(20, 30),
			Drag = 3,
			LightEmission = 0,
			LightInfluence = 1,
			Rotation = NumberRange.new(0, 360),
			Size = seq(0, 5, 1, 13),
			Color = cseq(0, Color3.fromRGB(205, 180, 155), 1, Color3.fromRGB(175, 165, 155)),
			Transparency = seq(0, 0.15, 1, 1),
		})
		dust.Parent.CFrame = CFrame.new(0, 1.2, 0)
		burst(dust, 5)
	end

	-- 6. smoke cap: starts 0.38 s after contact, rises behind the column (away from the caster), cools to grey.
	-- Art-review fix (one component): soft-edged smoke puffs (no atlas cell edge, no flat bottom on the ground),
	-- spawned 6 studs off the floor in a narrow upward cone, warm grey-brown at the base cooling to mid grey (never black).
	if on("cap") then
		task.delay(0.38, function()
			local capSize = 22
			local cap = emitter(att(host, CFrame.new(flat * 2.5 + Vector3.new(0, 6, 0))), {
				Texture = IMG.puff,
				FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
				FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
				Orientation = Enum.ParticleOrientation.FacingCamera,
				Lifetime = NumberRange.new(2.6, 3.4),
				Speed = NumberRange.new(5, 9),
				SpreadAngle = Vector2.new(25, 25),
				EmissionDirection = Enum.NormalId.Top,
				Acceleration = Vector3.new(0, 1.5, 0),
				Drag = 0.8,
				Rotation = NumberRange.new(0, 360),
				RotSpeed = NumberRange.new(-12, 12),
				LightEmission = 0,
				LightInfluence = 0.6,
				Size = seq(0, capSize * 0.55, 1, capSize * 1.2),
				Color = cseq(
					0,
					Color3.fromRGB(150, 112, 84),
					0.35,
					Color3.fromRGB(118, 106, 96),
					1,
					Color3.fromRGB(104, 100, 97)
				),
				Transparency = seq(0, 1, 0.1, 0.25, 0.6, 0.45, 1, 1),
				ZOffset = -2,
			})
			burst(cap, 4)
		end)
	end

	-- 7. crater scar: soot decal + cooling emissive cracks + 3 small lingering flames, all gone by recovery
	if on("crater") then
		local scar = Instance.new("Part")
		scar.Anchored = true
		scar.CanCollide = false
		scar.CanQuery = false
		scar.CastShadow = false
		scar.Transparency = 1
		scar.Size = Vector3.new(20, 0.05, 20)
		scar.CFrame = CFrame.new(g + Vector3.new(0, 0.04, 0)) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
		scar.Parent = folder()
		local d = Instance.new("Decal")
		d.Texture = IMG.crater
		d.Face = Enum.NormalId.Top
		d.Transparency = 0.1
		d.Parent = scar
		local cracks = emitter(up, {
			Texture = IMG.scorch,
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			EmissionDirection = Enum.NormalId.Top,
			Lifetime = NumberRange.new(T.recovery - 0.6),
			Speed = NumberRange.new(0.01),
			LockedToPart = true,
			Rotation = NumberRange.new(0, 360),
			Size = seq(0, 15, 0.05, 17, 1, 17),
			Color = cseq(0, HOT, 0.1, AMBER, 0.5, EMBER, 1, Color3.fromRGB(120, 20, 5)),
			Transparency = seq(0, 0, 0.5, 0.25, 1, 1),
			ZOffset = 0.3,
		})
		burst(cracks, 1)
		local flames = {}
		for i = 1, 3 do
			local ang = i * 2.1 + math.random()
			local r = 2 + math.random() * 3
			local f = emitter(att(host, CFrame.new(math.cos(ang) * r, 1.1, math.sin(ang) * r)), {
				Texture = IMG.cometFire,
				FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
				FlipbookMode = Enum.ParticleFlipbookMode.Loop,
				FlipbookFramerate = NumberRange.new(16),
				FlipbookStartRandom = true,
				Orientation = Enum.ParticleOrientation.FacingCameraWorldUp,
				Rotation = NumberRange.new(180), -- the comet flame upside down = a tongue licking up
				Lifetime = NumberRange.new(0.45, 0.6),
				Speed = NumberRange.new(1.5),
				Rate = 4,
				Size = seq(0, 2.4, 1, 3.4),
				Color = cseq(0, Color3.fromRGB(255, 200, 140), 1, Color3.fromRGB(255, 120, 50)),
				Transparency = seq(0, 1, 0.2, 0.15, 1, 1),
			})
			table.insert(flames, f)
		end
		task.delay(0.5, function()
			for _, f in flames do
				start(f)
			end
		end)
		task.delay(T.recovery - 2.2, function()
			for _, f in flames do
				stop(f)
			end
		end)
		task.delay(T.recovery - 1.6, function()
			tween(1.5, function(x)
				d.Transparency = 0.1 + 0.9 * x
				if x >= 1 then
					scar:Destroy()
				end
			end)
		end)
	end
	task.delay(T.recovery + 0.5, function()
		host:Destroy()
	end)
end

-------------------------------------------------------------------------------------------------------- the fall
local function fall(target: Vector3, frame: CFrame, ignore: { Instance }, opts: { [string]: any })
	local s = T.meteorSize
	local off = T.startOffset
	local p0 = target + frame.RightVector * off.X + Vector3.new(0, off.Y, 0) + frame.LookVector * off.Z
	local dir = (target - p0).Unit
	M.lastPath = { from = p0, to = target, dir = dir }
	local host = carrier("Meteor", alongY(p0, dir))
	local h = fireHead(host, s, opts)
	local smoke = emitter(att(host, CFrame.new(0, -s * 0.55, 0)), {
		Texture = IMG.puff,
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Lifetime = NumberRange.new(1.2, 1.6),
		Speed = NumberRange.new(0.5, 2),
		SpreadAngle = Vector2.new(180, 180),
		Rate = 11,
		LightEmission = 0,
		LightInfluence = 0.7,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-25, 25),
		Size = seq(0, s * 0.55, 1, s * 1.5),
		Color = cseq(
			0,
			Color3.fromRGB(255, 195, 140),
			0.3,
			Color3.fromRGB(215, 200, 185),
			1,
			Color3.fromRGB(185, 182, 178)
		),
		Transparency = seq(0, 0.35, 0.5, 0.55, 1, 1),
		ZOffset = -1.5,
	})
	local light = Instance.new("PointLight")
	light.Color = AMBER
	light.Range = 24
	light.Brightness = 3
	light.Shadows = false
	light.Enabled = on("rock") or on("flame") or layer == ""
	light.Parent = host
	local body = if on("rock") then meteorModel(s) else nil
	if body then
		body.Parent = folder()
	end
	if on("flame") then
		start(h.flame)
		start(h.shroud)
		start(h.headOn)
	end
	if on("glow") then
		burst(h.glow, 1)
	end
	if on("embers") then
		start(h.embers)
	end
	if on("smoke") then
		start(smoke)
	end
	local spinAxis = dir:Cross(Vector3.new(0, 1, 0))
	spinAxis = if spinAxis.Magnitude > 0.01 then spinAxis.Unit else Vector3.xAxis
	local t0 = os.clock()
	local done = false
	while not done do
		local x = (os.clock() - t0) / T.fallDur
		if x >= 1 then
			x = 1
			done = true
		end
		local k = x ^ 1.65
		local p = p0:Lerp(target, k)
		host.CFrame = alongY(p, dir)
		h.blend(dir)
		if body then
			body:PivotTo(CFrame.new(p) * CFrame.fromAxisAngle(spinAxis, -x * 2.2) * CFrame.Angles(0.4, 0.9, 0))
		end
		RunService.RenderStepped:Wait()
	end
	if body then
		body:Destroy()
	end
	for _, e in { h.flame, h.shroud, h.headOn, h.embers, smoke } do
		stop(e)
	end
	h.glow.Enabled = false
	for _, e in { h.glow, h.flame, h.shroud, h.headOn } do
		local r = rec(e)
		if r then
			r.on = nil
			r.bursts = {}
		end
	end
	h.glow:Clear()
	h.flame:Clear()
	h.shroud:Clear()
	h.headOn:Clear()
	light.Parent = nil
	impact(target, dir, ignore, light)
	task.delay(2, function()
		host:Destroy()
	end)
end

-------------------------------------------------------------------------------------------------------- public
-- M.cast(character, opts): opts.layer = "" (all) or one layer name for an isolated pass; opts.grid8 = the 8x8 atlas
-- for the sharpness A/B; opts.target = world point (default 24 studs in front of the caster)
function M.cast(char: Model, opts: { [string]: any }?)
	local o = opts or {}
	layer = o.layer or ""
	stats.emitters = {}
	stats.peak = 0
	stats.maxDt = 0
	stats.lightsPeak = 0
	stats.t0 = os.clock()
	local root = (
		char:FindFirstChild("HumanoidRootPart")
		or char.PrimaryPart
		or char:FindFirstChild("RootPart")
	) :: BasePart?
	if root == nil then
		return
	end
	local frame = root.CFrame
	local target = o.target or (frame.Position + frame.LookVector * 24)
	local ignore = { char, folder() }
	target = Vector3.new(target.X, groundY(target, ignore), target.Z)
	local crystal = char:FindFirstChild("VFX_CrystalCore", true) :: Attachment?
	if o.grid8 then
		o.atlas = IMG.cometFire8
	end
	-- stats sampler (runs for the whole cast)
	task.spawn(function()
		local last = os.clock()
		while os.clock() - stats.t0 < T.enterAt + T.fallDur + T.recovery + 0.6 do
			RunService.RenderStepped:Wait()
			local now = os.clock()
			stats.maxDt = math.max(stats.maxDt, now - last)
			last = now
			local live = liveEstimate(now)
			if live > stats.peak then
				stats.peak = live
				stats.peakAt = now - stats.t0
			end
			stats.lightsPeak = math.max(stats.lightsPeak, countLights())
		end
		workspace:SetAttribute("MeteorV4_PeakParticles", math.floor(stats.peak + 0.5))
		workspace:SetAttribute("MeteorV4_PeakAt", math.floor(stats.peakAt * 100) / 100)
		workspace:SetAttribute("MeteorV4_MaxFrameMs", math.floor(stats.maxDt * 10000) / 10)
		workspace:SetAttribute("MeteorV4_PeakLights", stats.lightsPeak)
	end)
	if crystal then
		gather(crystal)
		task.delay(T.launchAt, launch, crystal, target)
	end
	task.delay(T.enterAt, fall, target, frame, ignore, o)
end

return M
