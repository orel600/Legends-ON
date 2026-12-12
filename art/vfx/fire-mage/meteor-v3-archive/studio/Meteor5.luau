--!nocheck
-- Meteor5: ONE volcanic meteor, entry and impact (Fire Mage Meteor Barrage benchmark, vfx-designer layers).
-- The rock is the Blender model FM_Meteor (MeshPart + SurfaceAppearance: basalt crust, molten seams in the
-- emissive mask). Layers, by system:
--   mesh+tween   the rock (spins, heats up as it falls), 7 flung fragments, 9 crater-rim shards, crater decal plate
--   particles    flame envelope, sparks, embers, smoke trail, impact flash/explosion/fireball, debris, dust ring,
--                residual ground fire, smoke column
--   trail/beam   the long directional fire trail (two ribbons: hot core + wide red outer)
--   flat sprites ground shockwave + heat ring (VelocityPerpendicular on the ground plane)
--   post/light   moving PointLight, impact light pool, ColorCorrection punch, camera kick (client)
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")

local M = {}

local MESH = "rbxassetid://71615538973323"
local MAPS = {
	color = "rbxassetid://118810730604974",
	emit = "rbxassetid://93985496671354",
	normal = "rbxassetid://102058717879651",
	rough = "rbxassetid://113005084992620",
}
local S = { -- uploaded LegendsOn group sprites (InfernoAssets) : { id, grid }
	flame_roar = { "rbxassetid://75034581237869", 4 },
	fireball_violent = { "rbxassetid://92393003933295", 4 },
	flame = { "rbxassetid://77642407187446", 4 },
	flame_wisp = { "rbxassetid://78652210160762", 4 },
	explosion = { "rbxassetid://129230771771595", 4 },
	smoke = { "rbxassetid://81731267547091", 4 },
	smoke_puff = { "rbxassetid://133935141595770", 4 },
	dust = { "rbxassetid://91078774940701", 4 },
	sparks = { "rbxassetid://111545314082257", 4 },
	embers = { "rbxassetid://96041113169922", 4 },
	flash = { "rbxassetid://85229344929159", 1 },
	streak = { "rbxassetid://114997436099016", 1 },
	shockwave = { "rbxassetid://84730147277649", 4 },
	shock_rings = { "rbxassetid://136998372671316", 2 },
	rubble = { "rbxassetid://130304046879350", 4 },
	crater = { "rbxassetid://83511412204970", 1 },
	cracks = { "rbxassetid://120270705626905", 2 },
	scorch = { "rbxassetid://118844863658658", 1 },
	hitspark = { "rbxassetid://97971789467438", 4 },
	whip = { "rbxassetid://113487631306900", 1 },
	column = { "rbxassetid://91285809470725", 1 },
	eruption = { "rbxassetid://95562977163501", 1 },
}

local WHITE = Color3.fromRGB(255, 246, 214)
local GOLD = Color3.fromRGB(255, 196, 92)
local ORANGE = Color3.fromRGB(255, 118, 32)
local RED = Color3.fromRGB(196, 38, 10)
local EMBER = Color3.fromRGB(110, 18, 6)
local SOOT = Color3.fromRGB(38, 30, 28)

local function cs(list)
	local k = {}
	for _, p in list do
		table.insert(k, ColorSequenceKeypoint.new(p[1], p[2]))
	end
	return ColorSequence.new(k)
end
local function ns(list)
	local k = {}
	for _, p in list do
		table.insert(k, NumberSequenceKeypoint.new(p[1], p[2], p[3] or 0))
	end
	return NumberSequence.new(k)
end
local HOT = cs({ { 0, WHITE }, { 0.18, GOLD }, { 0.5, ORANGE }, { 0.8, RED }, { 1, EMBER } })
local FLAME = cs({ { 0, GOLD }, { 0.35, ORANGE }, { 0.75, RED }, { 1, EMBER } })

local fx -- folder for everything in this cast
local template

local function folder()
	if fx == nil or fx.Parent == nil then
		fx = Instance.new("Folder")
		fx.Name = "Meteor5Fx"
		fx.Parent = workspace
	end
	return fx
end

function M.prepare()
	if template then
		return template
	end
	-- the rock is a prebuilt MeshPart + SurfaceAppearance (scripts cannot set SurfaceAppearance maps at runtime):
	-- ReplicatedStorage.Meteor5Assets.FM_Meteor (in the game: an .rbxmx next to this module)
	local assets = game:GetService("ReplicatedStorage"):WaitForChild("Meteor5Assets")
	local p = assets:WaitForChild("FM_Meteor"):Clone()
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	template = p
	local pre = {}
	for _, v in S do
		local d = Instance.new("Decal")
		d.Texture = v[1]
		table.insert(pre, d)
	end
	for _, v in MAPS do
		local d = Instance.new("Decal")
		d.Texture = v
		table.insert(pre, d)
	end
	pcall(function()
		game:GetService("ContentProvider"):PreloadAsync(pre)
	end)
	return p
end

local function rock(size: number, cf: CFrame)
	local p = M.prepare():Clone()
	p.Size = template.Size * (size / template.Size.X)
	p.CFrame = cf
	p.Parent = folder()
	return p
end

local function holder(cf: CFrame, life: number)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	p.CFrame = cf
	p.Parent = folder()
	local a = Instance.new("Attachment")
	a.Parent = p
	Debris:AddItem(p, life)
	return p, a
end

-- a ParticleEmitter from a table; `sprite` names an entry of S (flipbook grid set from it)
local function emitter(parent: Instance, o)
	local e = Instance.new("ParticleEmitter")
	local s = S[o.sprite]
	e.Texture = s[1]
	if s[2] == 4 then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	elseif s[2] == 2 then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
	end
	if s[2] > 1 then
		e.FlipbookMode = o.flip or Enum.ParticleFlipbookMode.OneShot
		e.FlipbookStartRandom = o.flipRandom or false
	end
	e.Rate = o.rate or 0
	e.Lifetime = o.life or NumberRange.new(0.5)
	e.Speed = o.speed or NumberRange.new(0)
	e.SpreadAngle = o.spread or Vector2.new(0, 0)
	e.Size = o.size or ns({ { 0, 1 }, { 1, 1 } })
	e.Transparency = o.transp or ns({ { 0, 0 }, { 1, 1 } })
	e.Color = o.color or FLAME
	e.LightEmission = o.light or 0
	e.LightInfluence = o.influence or 0
	e.Brightness = o.bright or 1
	e.Rotation = o.rot or NumberRange.new(0, 360)
	e.RotSpeed = o.rotSpeed or NumberRange.new(0)
	e.Drag = o.drag or 0
	e.Acceleration = o.acc or Vector3.zero
	e.ZOffset = o.z or 0
	e.Orientation = o.orient or Enum.ParticleOrientation.FacingCamera
	e.EmissionDirection = o.dir or Enum.NormalId.Top
	e.LockedToPart = o.locked or false
	e.Squash = o.squash or ns({ { 0, 0 }, { 1, 0 } })
	if o.shape then
		e.Shape = o.shape
		e.ShapeStyle = o.shapeStyle or Enum.ParticleEmitterShapeStyle.Volume
		e.ShapeInOut = o.shapeInOut or Enum.ParticleEmitterShapeInOut.Outward
	end
	e.Parent = parent
	return e
end

local function tween(t: number, fn)
	local t0 = os.clock()
	local c
	c = RunService.Heartbeat:Connect(function()
		local x = math.clamp((os.clock() - t0) / t, 0, 1)
		fn(x)
		if x >= 1 then
			c:Disconnect()
		end
	end)
end

local function floorY(pos: Vector3): number
	local rp = RaycastParams.new()
	rp.FilterDescendantsInstances = { folder() }
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local r = workspace:Raycast(pos + Vector3.new(0, 30, 0), Vector3.new(0, -120, 0), rp)
	return if r then r.Position.Y else pos.Y
end

-- camera kick: a decaying directional push (not noise), bound after the game's camera
local kickN = 0
local function kick(power: number, life: number)
	if not RunService:IsClient() then
		return
	end
	kickN += 1
	local name = "Meteor5Kick" .. kickN
	local t0 = os.clock()
	local seed = math.random() * 100
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 5, function()
		local x = (os.clock() - t0) / life
		if x >= 1 then
			RunService:UnbindFromRenderStep(name)
			return
		end
		local k = power * (1 - x) ^ 2
		local cam = workspace.CurrentCamera
		local w = math.sin(x * 38 + seed)
		cam.CFrame = cam.CFrame * CFrame.new(0, -k * 0.35 * w, 0) * CFrame.Angles(k * 0.018 * w, 0, k * 0.012 * math.cos(x * 31))
	end)
end

local function grade(peak: number, life: number)
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "Meteor5Grade"
	cc.Parent = Lighting
	tween(life, function(x)
		local k = if x < 0.08 then x / 0.08 else (1 - (x - 0.08) / 0.92) ^ 1.5
		cc.Brightness = 0.22 * peak * k
		cc.Contrast = 0.25 * peak * k
		cc.Saturation = 0.15 * peak * k
		cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 240, 225), k)
		if x >= 1 then
			cc:Destroy()
		end
	end)
end

-- the light pool, decaying
local function light(pos: Vector3, peak: number, range: number, life: number, color: Color3?)
	local p, a = holder(CFrame.new(pos), life + 0.1)
	local l = Instance.new("PointLight")
	l.Color = color or ORANGE
	l.Range = range
	l.Shadows = true
	l.Parent = a
	tween(life, function(x)
		l.Brightness = peak * (1 - x) ^ 1.6
	end)
	return p
end

-- ---------------------------------------------------------------- the fall
-- from `a` to `b` in `dur` seconds, accelerating (x^2): size in studs; calls onImpact(b, dir) on contact
function M.fall(a: Vector3, b: Vector3, dur: number, size: number, onImpact)
	local dir = (b - a).Unit
	local spinAxis = dir:Cross(Vector3.yAxis).Unit
	local r = rock(size, CFrame.new(a))
	local sa = r:FindFirstChildOfClass("SurfaceAppearance")
	local base = CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.random() * 6.28, 0, 0) -- long axis (+X) on the path, a random face leads
	-- carrier: the effects ride an invisible part so they keep emitting a moment after the rock is gone
	local car, at = holder(CFrame.lookAt(a, b), dur + 3)
	local back = Instance.new("Attachment")
	back.Parent = car
	back.CFrame = CFrame.new(0, 0, size * 0.25) * CFrame.Angles(math.pi / 2, 0, 0) -- emits backward along the path
	local half = size * 0.5
	local l = Instance.new("PointLight")
	l.Color = ORANGE
	l.Range = size * 3
	l.Brightness = 1
	l.Shadows = true
	l.Parent = at
	-- envelope: torn flame tongues born on the rock's surface, left behind in world space: they wrap the rock and
	-- stream off it (the faster it falls the longer the envelope)
	local env = emitter(at, {
		sprite = "flame_roar",
		rate = 110,
		life = NumberRange.new(0.12, 0.22),
		speed = NumberRange.new(0.5, 2),
		size = ns({ { 0, size * 0.24 }, { 0.35, size * 0.42 }, { 1, size * 0.2 } }),
		transp = ns({ { 0, 0.45 }, { 0.3, 0.3 }, { 0.7, 0.5 }, { 1, 1 } }),
		color = cs({ { 0, GOLD }, { 0.3, ORANGE }, { 0.7, RED }, { 1, EMBER } }),
		light = 1,
		bright = 1.3,
		rotSpeed = NumberRange.new(-120, 120),
		shape = Enum.ParticleEmitterShape.Sphere,
		shapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		z = -1.5,
		flipRandom = true,
	})
	-- bow shock: hot flattened flame on the leading face, squashed along the path
	local bow = emitter(at, {
		sprite = "fireball_violent",
		rate = 30,
		life = NumberRange.new(0.08, 0.12),
		size = ns({ { 0, size * 0.75 }, { 1, size * 0.95 } }),
		transp = ns({ { 0, 0.55 }, { 1, 1 } }),
		color = cs({ { 0, GOLD }, { 0.5, ORANGE }, { 1, RED } }),
		light = 1,
		bright = 1.2,
		z = -1,
		flipRandom = true,
	})
	-- smoke: dark, long, slow to clear (the trail reads as mass pushed through air)
	local smoke = emitter(back, {
		sprite = "smoke",
		rate = 18,
		life = NumberRange.new(0.9, 1.4),
		speed = NumberRange.new(4, 9),
		spread = Vector2.new(12, 12),
		size = ns({ { 0, size * 0.5 }, { 0.3, size * 1.0 }, { 1, size * 1.9 } }),
		transp = ns({ { 0, 0.6 }, { 0.2, 0.42 }, { 1, 1 } }),
		color = cs({ { 0, Color3.fromRGB(120, 50, 22) }, { 0.15, SOOT }, { 1, Color3.fromRGB(70, 64, 60) } }),
		influence = 0.6,
		drag = 1.6,
		acc = Vector3.new(0, 3, 0),
		rotSpeed = NumberRange.new(-25, 25),
		z = -0.5,
		flipRandom = true,
	})
	-- sparks and embers shed off the crust
	local sparks = emitter(at, {
		sprite = "sparks",
		rate = 55,
		life = NumberRange.new(0.25, 0.55),
		speed = NumberRange.new(8, 22),
		spread = Vector2.new(180, 180),
		size = ns({ { 0, 0.5 }, { 1, 0.15 } }),
		color = cs({ { 0, WHITE }, { 0.4, GOLD }, { 1, ORANGE } }),
		light = 1,
		bright = 3,
		drag = 2,
		orient = Enum.ParticleOrientation.VelocityParallel,
		shape = Enum.ParticleEmitterShape.Sphere,
		shapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
	})
	local embers = emitter(back, {
		sprite = "embers",
		rate = 40,
		life = NumberRange.new(0.7, 1.3),
		speed = NumberRange.new(3, 10),
		spread = Vector2.new(35, 35),
		size = ns({ { 0, 0.45 }, { 1, 0.1 } }),
		color = FLAME,
		light = 1,
		bright = 2,
		drag = 1.2,
		flip = Enum.ParticleFlipbookMode.Loop,
	})
	-- long directional trail: two ribbons from attachments on either side of the rock
	local t0a, t0b, t1a, t1b = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Attachment")
	for _, x in { t0a, t0b, t1a, t1b } do
		x.Parent = car
	end
	t0a.Position, t0b.Position = Vector3.new(-half * 0.55, 0, 0), Vector3.new(half * 0.55, 0, 0)
	t1a.Position, t1b.Position = Vector3.new(-half * 1.05, 0, 0), Vector3.new(half * 1.05, 0, 0)
	local function ribbon(a0, a1, life, color, transp, light)
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Texture = S.streak[1]
		tr.TextureMode = Enum.TextureMode.Stretch
		tr.Lifetime = life
		tr.FaceCamera = true
		tr.LightEmission = light
		tr.LightInfluence = 0
		tr.Color = color
		tr.Transparency = transp
		tr.WidthScale = ns({ { 0, 1 }, { 0.35, 0.7 }, { 1, 0.05 } })
		tr.MinLength = 0.05
		tr.Parent = car
		return tr
	end
	-- a short hot wake hugging the rock (no long straight line), the length of the trail is turbulent fire below
	local core = ribbon(t0a, t0b, 0.12, cs({ { 0, GOLD }, { 0.4, ORANGE }, { 1, RED } }), ns({ { 0, 0.35 }, { 0.6, 0.7 }, { 1, 1 } }), 1)
	local outer = ribbon(t1a, t1b, 0.16, cs({ { 0, ORANGE }, { 0.5, RED }, { 1, EMBER } }), ns({ { 0, 0.5 }, { 0.6, 0.8 }, { 1, 1 } }), 0.7)
	-- the fire trail: torn flame tongues left in world space behind the rock, wide at the rock and tapering as they
	-- cool from gold to red to soot, then the smoke above takes over (fire wraps the body and turns into smoke)
	local wake = emitter(back, {
		sprite = "flame_wisp",
		rate = 120,
		life = NumberRange.new(0.3, 0.55),
		speed = NumberRange.new(2, 6),
		spread = Vector2.new(28, 28),
		size = ns({ { 0, size * 0.55 }, { 0.3, size * 0.5 }, { 1, size * 0.12 } }),
		transp = ns({ { 0, 0.3 }, { 0.5, 0.45 }, { 1, 1 } }),
		color = cs({ { 0, GOLD }, { 0.25, ORANGE }, { 0.6, RED }, { 0.85, EMBER }, { 1, SOOT } }),
		light = 0.85,
		bright = 1.15,
		drag = 2.5,
		rotSpeed = NumberRange.new(-160, 160),
		shape = Enum.ParticleEmitterShape.Sphere,
		shapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		z = -1.2,
		flipRandom = true,
	})
	-- the flight
	local t0 = os.clock()
	local spin = math.random() * 6
	local c
	c = RunService.Heartbeat:Connect(function()
		local x = math.clamp((os.clock() - t0) / dur, 0, 1)
		local e = x * (0.55 + 0.45 * x) -- accelerating: falling from the first frame, a blur at the end
		local pos = a:Lerp(b, e)
		car.CFrame = CFrame.lookAt(pos, pos + dir)
		r.CFrame = CFrame.new(pos) * CFrame.fromAxisAngle(spinAxis, spin + x * 2.4) * base
		sa.EmissiveStrength = 7 + 8 * x -- heats up as it falls
		l.Brightness = 1 + 2.5 * x
		env.Rate = 90 + 50 * x
		smoke.Rate = 12 + 30 * x
		wake.Rate = 90 + 80 * x
		if x >= 1 then
			c:Disconnect()
			r:Destroy()
			for _, em in { env, bow, sparks, embers, smoke, wake } do
				em.Enabled = false
			end
			l.Enabled = false
			core.Enabled = false
			outer.Enabled = false
			if onImpact then
				onImpact(b, dir)
			end
		end
	end)
end

-- ---------------------------------------------------------------- the impact
function M.impact(pos: Vector3, dir: Vector3, size: number, lite: boolean?, final: boolean?)
	local pk = if final then 1.7 else 1 -- the barrage's last rock: everything harder and longer
	-- lite: a barrage's smaller rocks keep a third of the smoke, so seven impacts never bury the field
	local sk = if lite then 0.35 else 1
	local g = Vector3.new(pos.X, floorY(pos), pos.Z)
	local up = CFrame.new(g) -- attachments: +Y up
	local k = size / 7
	-- 1 flash + light pool + grade + camera kick (frame 0)
	local p, a = holder(up * CFrame.new(0, size * 0.4, 0), 6)
	emitter(a, { sprite = "flash", life = NumberRange.new(0.06, 0.09), size = ns({ { 0, 6 * k }, { 1, 9 * k } }), transp = ns({ { 0, 0.3 }, { 1, 1 } }), color = cs({ { 0, WHITE }, { 1, GOLD } }), light = 1, bright = 1.2, z = 3 }):Emit(1)
	light(g + Vector3.new(0, 4, 0), 3, 26 * k, 0.6, Color3.fromRGB(255, 190, 120))
	light(g + Vector3.new(0, 1.5, 0), 2, 12 * k, 4.5, ORANGE) -- the burning crater's own glow
	grade(0.3, 0.25)
	kick(1.0, 0.45)
	-- 2 explosion: violent fire ball, a hemisphere up and out
	emitter(a, {
		sprite = "explosion",
		life = NumberRange.new(0.4, 0.6),
		speed = NumberRange.new(10, 20),
		spread = Vector2.new(60, 60),
		size = ns({ { 0, 3 * k }, { 0.4, 6 * k }, { 1, 7 * k } }),
		transp = ns({ { 0, 0.2 }, { 0.5, 0.55 }, { 1, 1 } }),
		color = cs({ { 0, GOLD }, { 0.25, ORANGE }, { 0.6, RED }, { 1, EMBER } }),
		light = 1,
		bright = 1.4,
		drag = 4,
		rotSpeed = NumberRange.new(-60, 60),
		z = 1,
	}):Emit(3)
	emitter(a, {
		sprite = "fireball_violent",
		life = NumberRange.new(0.45, 0.8),
		speed = NumberRange.new(18, 34),
		spread = Vector2.new(40, 40),
		size = ns({ { 0, 3 * k }, { 0.5, 7 * k }, { 1, 5 * k } }),
		transp = ns({ { 0, 0.1 }, { 0.6, 0.4 }, { 1, 1 } }),
		color = FLAME,
		light = 1,
		bright = 1.4,
		drag = 3,
		acc = Vector3.new(0, 10, 0),
		flipRandom = true,
	}):Emit(6)
	emitter(a, {
		sprite = "flame_wisp",
		life = NumberRange.new(0.3, 0.5),
		speed = NumberRange.new(28, 44),
		spread = Vector2.new(22, 22),
		size = ns({ { 0, 2.5 * k }, { 0.5, 4.5 * k }, { 1, 1.5 * k } }),
		transp = ns({ { 0, 0.2 }, { 1, 1 } }),
		color = cs({ { 0, GOLD }, { 0.4, ORANGE }, { 1, RED } }),
		light = 1,
		bright = 1.4,
		drag = 3,
		flipRandom = true,
	}):Emit(12)
	-- 2b eruption column (ref 068): a tall narrow jet of fire straight up out of the crater, fed for 0.2 s so it
	-- stacks into a column, a white-gold core inside it, dark smoke boiling off its top
	local col = emitter(a, {
		sprite = "flame_wisp",
		rate = 230 * pk,
		life = NumberRange.new(0.45, 0.7),
		speed = NumberRange.new(70 * k, 105 * k),
		spread = Vector2.new(8, 8),
		size = ns({ { 0, 3.5 * k }, { 0.4, 7 * k }, { 1, 2.5 * k } }),
		transp = ns({ { 0, 0.1 }, { 0.6, 0.35 }, { 1, 1 } }),
		color = cs({ { 0, GOLD }, { 0.3, ORANGE }, { 0.7, RED }, { 1, EMBER } }),
		light = 0.9,
		bright = 1.2,
		drag = 3.5,
		flipRandom = true,
	})
	local core = emitter(a, {
		sprite = "fireball_violent",
		rate = 60 * pk,
		life = NumberRange.new(0.35, 0.5),
		speed = NumberRange.new(40 * k, 60 * k),
		spread = Vector2.new(4, 4),
		size = ns({ { 0, 2 * k }, { 0.5, 3.5 * k }, { 1, 1.5 * k } }),
		transp = ns({ { 0, 0.05 }, { 1, 1 } }),
		color = cs({ { 0, WHITE }, { 0.2, GOLD }, { 1, ORANGE } }),
		light = 1,
		bright = 1.3,
		drag = 3,
		z = 0.5,
		flipRandom = true,
	})
	task.delay(if final then 0.55 else 0.32, function()
		col.Enabled = false
		core.Enabled = false
	end)
	if final then
		-- a second, bigger pulse of the column and a flash that lights the whole field
		light(g + Vector3.new(0, 10, 0), 5, 60, 1.2, Color3.fromRGB(255, 180, 110))
	end
	task.delay(0.45, function() -- smoke cap only after the eruption has been seen
		local tp, ta = holder(up * CFrame.new(0, 18 * k, 0), 5)
		emitter(ta, {
			sprite = "smoke",
			life = NumberRange.new(2, 3),
			speed = NumberRange.new(6, 12),
			spread = Vector2.new(70, 70),
			size = ns({ { 0, 7 * k }, { 0.4, 12 * k }, { 1, 16 * k } }),
			transp = ns({ { 0, 0.6 }, { 1, 1 } }),
			color = cs({ { 0, Color3.fromRGB(120, 52, 22) }, { 0.15, SOOT }, { 1, Color3.fromRGB(70, 64, 60) } }),
			influence = 0.5,
			drag = 2,
			acc = Vector3.new(0, 4, 0),
			rotSpeed = NumberRange.new(-20, 20),
			z = -1,
			flipRandom = true,
		}):Emit(math.max(1, math.round(5 * sk)))
	end)
	-- rocks thrown up through the column: small dark crust chunks on steep ballistic arcs, still hot at the seams
	for i = 1, if final then 22 else 12 do
		local ang = math.random() * math.pi * 2
		local v = Vector3.new(math.cos(ang), 0, math.sin(ang)) * (5 + math.random() * 12) + Vector3.new(0, 36 + math.random() * 18, 0) * k ^ 0.5
		local rs = size * (0.13 + math.random() * 0.13)
		local r = rock(rs, CFrame.new(g + Vector3.new(0, 2, 0)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0))
		local rsa = r:FindFirstChildOfClass("SurfaceAppearance")
		rsa.EmissiveStrength = 1
		local axis = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit
		local t0, p0 = os.clock() - math.random() * 0.05, r.Position
		local rc
		rc = RunService.Heartbeat:Connect(function()
			local t = os.clock() - t0
			local pos = p0 + v * t + Vector3.new(0, -110, 0) * (0.5 * t * t)
			if pos.Y < g.Y - rs or t > 3 then
				rc:Disconnect()
				r:Destroy()
				return
			end
			r.CFrame = CFrame.new(pos) * CFrame.fromAxisAngle(axis, t * 12) * (r.CFrame - r.Position)
		end)
	end
	-- 3 dark smoke mushroom right behind the fire (dark masses against the light)
	task.delay(0.42, function()
		emitter(a, {
			sprite = "smoke",
			life = NumberRange.new(2.2, 3.2),
			speed = NumberRange.new(6, 14),
			spread = Vector2.new(50, 50),
			size = ns({ { 0, 6 * k }, { 0.4, 11 * k }, { 1, 15 * k } }),
			transp = ns({ { 0, 1 }, { 0.15, 0.6 }, { 1, 1 } }),
			color = cs({ { 0, Color3.fromRGB(140, 60, 24) }, { 0.12, SOOT }, { 1, Color3.fromRGB(70, 64, 60) } }),
			influence = 0.5,
			drag = 2.2,
			acc = Vector3.new(0, 5, 0),
			rotSpeed = NumberRange.new(-20, 20),
			z = -1,
			flipRandom = true,
		}):Emit(math.max(1, math.round(6 * sk)))
	end)
	-- 4 ground shockwave: flat on the ground plane, a hot fast ring and a dust ring after it
	local sp, sa_ = holder(up * CFrame.new(0, 0.3, 0), 3)
	emitter(sa_, {
		sprite = "shockwave",
		life = NumberRange.new(0.42),
		speed = NumberRange.new(0.01),
		size = ns({ { 0, 4 * k }, { 1, 46 * k } }),
		transp = ns({ { 0, 0 }, { 0.5, 0.35 }, { 1, 1 } }),
		color = cs({ { 0, Color3.fromRGB(255, 200, 140) }, { 0.3, Color3.fromRGB(200, 150, 110) }, { 1, Color3.fromRGB(120, 100, 90) } }),
		light = 0.4,
		bright = 1.2,
		orient = Enum.ParticleOrientation.VelocityPerpendicular,
		rot = NumberRange.new(0, 360),
	}):Emit(1)
	-- dust ring: 20 low puffs pushed out radially along the ground
	for i = 1, 32 do
		local ang = (i / 32) * math.pi * 2 + math.random() * 0.15
		local d = Vector3.new(math.cos(ang), 0.06, math.sin(ang))
		local hp, ha = holder(CFrame.lookAt(g + d * 2 * k + Vector3.new(0, 0.8, 0), g + d * 10) * CFrame.Angles(-math.pi / 2, 0, 0), 3)
		emitter(ha, {
			sprite = "dust",
			life = NumberRange.new(0.9, 1.5),
			speed = NumberRange.new(42 * k, 58 * k),
			spread = Vector2.new(6, 6),
			size = ns({ { 0, 3.5 * k }, { 0.5, 8 * k }, { 1, 12 * k } }),
			transp = ns({ { 0, 0.15 }, { 0.5, 0.45 }, { 1, 1 } }),
			color = cs({ { 0, Color3.fromRGB(150, 136, 120) }, { 0.4, Color3.fromRGB(118, 108, 98) }, { 1, Color3.fromRGB(90, 85, 80) } }),
			influence = 0.3,
			drag = 5,
			rotSpeed = NumberRange.new(-40, 40),
			flipRandom = true,
		}):Emit(3)
		-- the hot front of the wave: a low flame tongue racing ahead of the dust
		emitter(ha, {
			sprite = "flame_wisp",
			life = NumberRange.new(0.22, 0.32),
			speed = NumberRange.new(70 * k, 90 * k),
			spread = Vector2.new(3, 3),
			size = ns({ { 0, 2 * k }, { 1, 3.5 * k } }),
			transp = ns({ { 0, 0.15 }, { 1, 1 } }),
			color = cs({ { 0, GOLD }, { 0.5, ORANGE }, { 1, RED } }),
			light = 1,
			bright = 1.3,
			drag = 2,
			flipRandom = true,
		}):Emit(1)
	end
	-- 5 sparks and rubble: fast streaks, then small rock bits on gravity
	emitter(a, {
		sprite = "sparks",
		life = NumberRange.new(0.35, 0.8),
		speed = NumberRange.new(40, 75),
		spread = Vector2.new(75, 75),
		size = ns({ { 0, 0.9 }, { 1, 0.2 } }),
		color = cs({ { 0, WHITE }, { 0.5, GOLD }, { 1, ORANGE } }),
		light = 1,
		bright = 3,
		drag = 2.5,
		acc = Vector3.new(0, -40, 0),
		orient = Enum.ParticleOrientation.VelocityParallel,
	}):Emit(70)
	emitter(a, {
		sprite = "rubble",
		life = NumberRange.new(0.9, 1.5),
		speed = NumberRange.new(22, 40),
		spread = Vector2.new(60, 60),
		size = ns({ { 0, 1.5 * k }, { 1, 1.1 * k } }),
		transp = ns({ { 0, 0 }, { 0.85, 0 }, { 1, 1 } }),
		color = cs({ { 0, Color3.fromRGB(60, 50, 46) }, { 1, Color3.fromRGB(40, 34, 32) } }),
		influence = 1,
		acc = Vector3.new(0, -80, 0),
		rotSpeed = NumberRange.new(-300, 300),
		flipRandom = true,
	}):Emit(60)
	-- 6 molten fragments: pieces of the meteor itself, flung on ballistic arcs, each still burning
	for i = 1, 11 do
		local ang = math.random() * math.pi * 2
		local out = Vector3.new(math.cos(ang), 0, math.sin(ang)) - dir * 0.0
		local v = out * (14 + math.random() * 18) + Vector3.new(0, 22 + math.random() * 18, 0)
		local fs = size * (0.16 + math.random() * 0.12)
		local fr = rock(fs, CFrame.new(g + Vector3.new(0, 1.5, 0)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0))
		local fsa = fr:FindFirstChildOfClass("SurfaceAppearance")
		fsa.EmissiveStrength = 10
		local fa = Instance.new("Attachment")
		fa.Parent = fr
		local ft = emitter(fa, {
			sprite = "flame_wisp",
			rate = 40,
			life = NumberRange.new(0.18, 0.3),
			size = ns({ { 0, fs * 1.1 }, { 1, fs * 0.3 } }),
			transp = ns({ { 0, 0.35 }, { 1, 1 } }),
			color = FLAME,
			light = 1,
			bright = 2,
			flipRandom = true,
		})
		local fsm = emitter(fa, {
			sprite = "smoke_puff",
			rate = 22,
			life = NumberRange.new(0.6, 1.0),
			size = ns({ { 0, fs * 1.2 }, { 1, fs * 3.5 } }),
			transp = ns({ { 0, 0.4 }, { 1, 1 } }),
			color = cs({ { 0, SOOT }, { 1, Color3.fromRGB(70, 64, 60) } }),
			influence = 0.6,
			flipRandom = true,
		})
		local axis = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit
		local t0 = os.clock()
		local p0 = fr.Position
		local landed = false
		local c
		c = RunService.Heartbeat:Connect(function()
			local t = os.clock() - t0
			if not landed then
				local pos = p0 + v * t + Vector3.new(0, -70, 0) * (0.5 * t * t)
				local fy = g.Y + fs * 0.25
				if pos.Y <= fy and t > 0.1 then
					pos = Vector3.new(pos.X, fy, pos.Z)
					landed = true
					ft.Rate = 14
					fsm.Rate = 6
				end
				fr.CFrame = CFrame.new(pos) * CFrame.fromAxisAngle(axis, t * 9) * (fr.CFrame - fr.Position)
			end
			fsa.EmissiveStrength = 10 * math.clamp(1 - (t - 1.2) / 2.6, 0, 1) -- cools on the ground
			if t > 3.4 then
				ft.Enabled = false
				fsm.Enabled = false
				fr.Transparency = math.clamp((t - 3.4) / 0.6, 0, 1)
			end
			if t > 4.2 then
				c:Disconnect()
				fr:Destroy()
			end
		end)
	end
	-- 7 crater illusion: a scorched decal plate with glowing cracks, the rim made of upturned crust shards that
	-- punch up out of the ground in 0.12 s and settle
	local plate = Instance.new("Part")
	plate.Anchored = true
	plate.CanCollide = false
	plate.CanQuery = false
	plate.CanTouch = false
	plate.Transparency = 1
	plate.Size = Vector3.new(20 * k, 0.05, 20 * k)
	plate.CFrame = CFrame.new(g + Vector3.new(0, 0.04, 0))
	plate.Parent = folder()
	local decals = {}
	for i, spec in { { S.crater[1], Color3.new(1, 1, 1), 0.05 }, { S.scorch[1], Color3.fromRGB(255, 140, 60), 0.25 }, { S.cracks[1], Color3.fromRGB(255, 120, 40), 0 } } do
		local d = Instance.new("Decal")
		d.Face = Enum.NormalId.Top
		d.Texture = spec[1]
		d.Color3 = spec[2]
		d.Transparency = spec[3]
		d.ZIndex = i
		d.Parent = plate
		table.insert(decals, d)
	end
	local rim = {}
	for i = 1, 9 do
		local ang = (i / 9) * math.pi * 2 + math.random() * 0.4
		local rr = (4.6 + math.random() * 1.4) * k
		local fs = size * (0.34 + math.random() * 0.18)
		local spot = g + Vector3.new(math.cos(ang) * rr, 0, math.sin(ang) * rr)
		local tilt = CFrame.lookAt(spot, spot + Vector3.new(math.cos(ang), 1.1, math.sin(ang))) * CFrame.Angles(math.random() * 0.6, 0, math.random() * 6)
		local sh = rock(fs, tilt - Vector3.new(0, fs, 0))
		sh:FindFirstChildOfClass("SurfaceAppearance").EmissiveStrength = 5
		table.insert(rim, { sh, tilt, fs })
	end
	tween(0.14, function(x)
		local e = 1 - (1 - x) ^ 3
		for _, s in rim do
			s[1].CFrame = s[2] - Vector3.new(0, s[3] * (0.9 - e * 0.8), 0)
		end
	end)
	-- 8 residual: ground fire licking out of the crater, then a smoke column that thins
	local rp, ra = holder(up * CFrame.new(0, 0.4, 0), 6.5)
	local gf = emitter(ra, {
		sprite = "flame",
		rate = 34,
		life = NumberRange.new(0.5, 0.9),
		speed = NumberRange.new(2, 5),
		size = ns({ { 0, 1.5 * k }, { 0.4, 3.2 * k }, { 1, 0.8 * k } }),
		transp = ns({ { 0, 0.15 }, { 1, 1 } }),
		color = FLAME,
		light = 1,
		bright = 2,
		shape = Enum.ParticleEmitterShape.Cylinder,
		shapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		flipRandom = true,
	})
	ra.CFrame = CFrame.new()
	gf.ShapePartial = 1
	local col = emitter(ra, {
		sprite = "smoke",
		rate = 6 * sk,
		life = NumberRange.new(2.2, 3.0),
		speed = NumberRange.new(5, 9),
		spread = Vector2.new(10, 10),
		size = ns({ { 0, 2 * k }, { 1, 6 * k } }),
		transp = ns({ { 0, 0.75 }, { 0.25, 0.6 }, { 1, 1 } }),
		color = cs({ { 0, Color3.fromRGB(90, 46, 26) }, { 0.2, SOOT }, { 1, Color3.fromRGB(72, 66, 62) } }),
		influence = 0.6,
		drag = 0.6,
		acc = Vector3.new(1.5, 2, 0),
		rotSpeed = NumberRange.new(-15, 15),
		z = -1,
		flipRandom = true,
	})
	rp.Size = Vector3.new(9 * k, 0.2, 9 * k)
	-- the burn-out: fire then the glow fade, the crater and rim sink away
	task.delay(2.8, function()
		gf.Rate = 10
	end)
	task.delay(3.8, function()
		gf.Enabled = false
		col.Rate = 5
	end)
	task.delay(4.6, function()
		col.Enabled = false
		tween(1.2, function(x)
			for i, d in decals do
				d.Transparency = (if i == 2 then 0.25 elseif i == 3 then 0 else 0.05) + x
			end
			for _, s in rim do
				s[1].Transparency = x
				s[1].CFrame = s[2] - Vector3.new(0, s[3] * (0.1 + 0.6 * x), 0)
			end
			if x >= 1 then
				plate:Destroy()
				for _, s in rim do
					s[1]:Destroy()
				end
			end
		end)
	end)
	tween(4.5, function(x)
		for _, s in rim do
			s[1]:FindFirstChildOfClass("SurfaceAppearance").EmissiveStrength = 5 * (1 - x)
		end
		decals[3].Transparency = x * 0.9
	end)
end

-- the sky darkens while the barrage is summoned (ref 207-214: a red-black sky over a lit battlefield): a
-- ColorCorrection held for `life`, in and out over 0.5 s; the meteors and fire then carry all the light
function M.sky(_life: number)
	-- intentionally empty: no global colour grading (Orel 2026-12-12); light comes from the meteor and impact
end

-- the summon (ref 209 charge -> cast): the crystal flares, then the staff throws a fire bolt up into the sky; it
-- travels for `travel` s (flame + embers + a thin tapered trail, a real moving body, never a static beam) and
-- bursts where the meteor is born
function M.summon(crystal: Attachment, sky: Vector3, travel: number)
	local flare = emitter(crystal, {
		sprite = "flame_wisp",
		rate = 50,
		life = NumberRange.new(0.18, 0.3),
		speed = NumberRange.new(4, 9),
		spread = Vector2.new(25, 25),
		size = ns({ { 0, 1.3 }, { 1, 0.3 } }),
		transp = ns({ { 0, 0.2 }, { 1, 1 } }),
		color = cs({ { 0, GOLD }, { 0.5, ORANGE }, { 1, RED } }),
		light = 1,
		bright = 2,
		acc = Vector3.new(0, 10, 0),
		flipRandom = true,
	})
	local emb = emitter(crystal, {
		sprite = "embers",
		rate = 50,
		life = NumberRange.new(0.5, 0.9),
		speed = NumberRange.new(6, 12),
		spread = Vector2.new(30, 30),
		size = ns({ { 0, 0.35 }, { 1, 0.08 } }),
		color = FLAME,
		light = 1,
		bright = 2,
		acc = Vector3.new(0, 14, 0),
		flip = Enum.ParticleFlipbookMode.Loop,
	})
	local l = Instance.new("PointLight")
	l.Color = ORANGE
	l.Range = 12
	l.Brightness = 4
	l.Parent = crystal
	local a0 = crystal.WorldPosition
	local bp, ba = holder(CFrame.new(a0), travel + 2)
	local t0a, t1a = Instance.new("Attachment"), Instance.new("Attachment")
	t0a.Position, t1a.Position = Vector3.new(0.3, 0, 0), Vector3.new(-0.3, 0, 0)
	t0a.Parent, t1a.Parent = bp, bp
	local tr = Instance.new("Trail")
	tr.Attachment0, tr.Attachment1 = t0a, t1a
	tr.Texture = S.streak[1]
	tr.FaceCamera = true
	tr.LightEmission = 1
	tr.Lifetime = 0.035
	tr.WidthScale = ns({ { 0, 1 }, { 1, 0 } })
	tr.Color = cs({ { 0, ORANGE }, { 0.5, RED }, { 1, EMBER } })
	tr.Transparency = ns({ { 0, 0.35 }, { 1, 1 } })
	tr.Parent = bp
	local bf = emitter(ba, {
		sprite = "flame_wisp",
		rate = 220,
		life = NumberRange.new(0.16, 0.28),
		speed = NumberRange.new(1, 3),
		spread = Vector2.new(180, 180),
		size = ns({ { 0, 4 }, { 1, 0.6 } }),
		transp = ns({ { 0, 0.15 }, { 1, 1 } }),
		color = cs({ { 0, WHITE }, { 0.3, GOLD }, { 0.7, ORANGE }, { 1, RED } }),
		light = 1,
		bright = 1.8,
		flipRandom = true,
	})
	local be = emitter(ba, {
		sprite = "embers",
		rate = 90,
		life = NumberRange.new(0.3, 0.6),
		speed = NumberRange.new(2, 6),
		spread = Vector2.new(180, 180),
		size = ns({ { 0, 0.4 }, { 1, 0.1 } }),
		color = FLAME,
		light = 1,
		bright = 2,
		flip = Enum.ParticleFlipbookMode.Loop,
	})
	local side = (sky - a0):Cross(Vector3.yAxis).Unit
	tween(travel, function(x)
		local e = 1 - (1 - x) ^ 2 -- leaves the staff fast, eases into the sky
		local pos = a0:Lerp(sky, e) + side * math.sin(x * math.pi) * 4 + Vector3.yAxis * math.sin(x * math.pi) * 6
		bp.CFrame = CFrame.lookAt(pos, sky)
		l.Brightness = 4 * (1 - x)
		if x >= 1 then
			bf.Enabled, be.Enabled, flare.Enabled, emb.Enabled = false, false, false, false
			l:Destroy()
			-- ignition where the meteor is born
			emitter(ba, {
				sprite = "fireball_violent",
				life = NumberRange.new(0.35, 0.5),
				speed = NumberRange.new(6, 14),
				spread = Vector2.new(180, 180),
				size = ns({ { 0, 3 }, { 0.5, 7 }, { 1, 5 } }),
				transp = ns({ { 0, 0.15 }, { 1, 1 } }),
				color = FLAME,
				light = 1,
				bright = 1.6,
				drag = 3,
				flipRandom = true,
			}):Emit(4)
			light(sky, 3, 40, 0.5)
			task.delay(1.2, function()
				flare:Destroy()
				emb:Destroy()
			end)
		end
	end)
end

-- one meteor from the sky onto `target`
function M.one(target: Vector3, o)
	o = o or {}
	local size = o.size or 7
	local from = target + (o.from or Vector3.new(72, 58, -26))
	local dur = o.dur or 1.1
	local g = Vector3.new(target.X, floorY(target), target.Z)
	M.fall(from, g + Vector3.new(0, size * 0.2, 0), dur, size, function(b, dir)
		M.impact(b, dir, size, o.lite, o.final)
		if o.onImpact then
			o.onImpact(b)
		end
	end)
end

-- The barrage: seven meteors that walk in across the field, then the big one in the middle. Every rock differs in
-- size, roll, approach and impact strength; the schedule is fixed so the camera kicks and the damage land on it.
-- stage: CFrame on the ground under the caster, -Z at the target. Offsets are (right, toward the caster) studs.
M.BARRAGE = {
	{ t = 0.55, dur = 1.0, size = 6, off = Vector2.new(-7, 3), yaw = -14, rise = 6 },
	{ t = 0.75, dur = 1.0, size = 5, off = Vector2.new(6, -4), yaw = 12, rise = -4 },
	{ t = 0.95, dur = 0.95, size = 7, off = Vector2.new(-3, -8), yaw = -4, rise = 10 },
	{ t = 1.1, dur = 1.0, size = 5.5, off = Vector2.new(9, 4), yaw = 18, rise = 0 },
	{ t = 1.3, dur = 0.95, size = 6.5, off = Vector2.new(-10, -3), yaw = -20, rise = 4 },
	{ t = 1.5, dur = 1.0, size = 5, off = Vector2.new(3, 6), yaw = 8, rise = -6 },
	{ t = 1.75, dur = 1.2, size = 17, off = Vector2.new(0, -2), yaw = 0, rise = 14 },
}

function M.barrage(stage: CFrame, dist: number, onImpact)
	local fromBase = Vector3.new(72, 58, -26)
	for i, m in M.BARRAGE do
		task.delay(m.t, function()
			local spot = stage:PointToWorldSpace(Vector3.new(m.off.X, 0, -dist + m.off.Y))
			local from = CFrame.Angles(0, math.rad(m.yaw), 0):VectorToWorldSpace(fromBase) + Vector3.new(0, m.rise, 0)
			M.one(spot, {
				size = m.size,
				dur = m.dur,
				from = from,
				lite = i < #M.BARRAGE,
				final = i == #M.BARRAGE,
				onImpact = function(b)
					if onImpact then
						onImpact(b, m.size, i == #M.BARRAGE)
					end
				end,
			})
		end)
	end
end

return M
