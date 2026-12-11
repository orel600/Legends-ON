--!strict
-- Class skill looks (Gauche 4). Client only, purely cosmetic; the server decides every hit.
-- Kat's phone rules: each skill reads differently (shape, not just colour), impacts are short and
-- small (no ground disc wider than ClassSkillConfig.Fx.MaxGroundStuds), statuses keep their own
-- colour (exposed orange, marked red, poison green, fury red; the shield is TankFX's), no screen flashes.
--   Casts: from "AttackStarted" (timed to the skill's windup) and "SkillFx" Class* events.
--   Marks on monsters / heroes: from server attributes (ExposedUntil, HunterMarked, PoisonStacks,
--   SkillShield, SkillBuffUntil, SkillAmbushUntil).
-- Numbers: ClassSkillConfig (each skill's Color, Action timing, Fx).

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ClassSkillConfig = require(ReplicatedStorage.Shared.Config.ClassSkillConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local SkillSlots = require(ReplicatedStorage.Shared.Combat.SkillSlots)
local Net = require(ReplicatedStorage.Shared.Net)
local WarriorFX = require(script.Parent.VFX.WarriorFX)
local TankFX = require(script.Parent.VFX.TankFX)
local AssassinFX = require(script.Parent.VFX.AssassinFX)
local ArcherFX = require(script.Parent.VFX.ArcherFX)
local MageFX = require(script.Parent.VFX.MageFX)
local MageInferno = require(script.Parent.VFX.MageInferno)

local Fx = ClassSkillConfig.Fx
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

local ClassSkillFX = {}

-- ===================================================================== small helpers

local fxFolder: Folder? = nil
local function folder(): Folder
	if fxFolder and fxFolder.Parent then
		return fxFolder
	end
	local f = Instance.new("Folder")
	f.Name = "ClassSkillFX"
	f.Parent = workspace
	fxFolder = f
	return f
end

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
end

local function part(size: Vector3, cframe: CFrame, color: Color3, transparency: number, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Transparency = transparency
	p.Parent = folder()
	return p
end

local function tween(instance: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService
		:Create(instance, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
		:Play()
end

local function fadeAway(p: BasePart, seconds: number, goal: { [string]: any }?)
	local g = goal or {}
	g.Transparency = 1
	tween(p, seconds, g)
	Debris:AddItem(p, seconds + 0.05)
end

-- Ground height under a point (falls back to the point).
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
local function ground(at: Vector3): Vector3
	groundParams.FilterDescendantsInstances = { folder(), table.unpack(CollectionService:GetTagged(CombatConfig.Tag)) }
	local hit = workspace:Raycast(at + Vector3.yAxis * 4, Vector3.new(0, -30, 0), groundParams)
	return if hit then hit.Position else at
end

type BurstOptions = {
	texture: string?,
	color: Color3,
	count: number,
	speed: NumberRange?,
	size: number?,
	life: number?,
	spread: number?,
	lift: number?,
}
local function burst(at: Vector3, o: BurstOptions)
	local holder = Instance.new("Attachment")
	holder.WorldPosition = at
	holder.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = o.texture or SPARK
	e.LightEmission = if o.texture == SMOKE then 0 else 1
	e.LightInfluence = if o.texture == SMOKE then 1 else 0
	e.Color = ColorSequence.new(o.color:Lerp(Color3.new(1, 1, 1), 0.35), o.color)
	e.Speed = o.speed or NumberRange.new(6, 14)
	e.SpreadAngle = Vector2.new(o.spread or 180, o.spread or 180)
	e.Lifetime = NumberRange.new((o.life or 0.5) * 0.6, o.life or 0.5)
	local size = o.size or 0.4
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Acceleration = Vector3.new(0, o.lift or 0, 0)
	e.Drag = 3
	e.Rotation = NumberRange.new(0, 360)
	e.Parent = holder
	e:Emit(o.count)
	Debris:AddItem(holder, (o.life or 0.5) + 0.6)
end

local function light(at: Vector3, color: Color3, brightness: number, range: number, seconds: number)
	local holder = Instance.new("Attachment")
	holder.WorldPosition = at
	holder.Parent = workspace.Terrain
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Shadows = false
	l.Parent = holder
	tween(l, seconds, { Brightness = 0 })
	Debris:AddItem(holder, seconds + 0.1)
end

-- A thin glowing line from a to b that fades (arrow / knife / bolt streaks).
local function streak(a: Vector3, b: Vector3, color: Color3, width: number, seconds: number)
	local length = (b - a).Magnitude
	if length < 0.1 then
		return
	end
	local p = part(Vector3.new(width, width, length), CFrame.lookAt((a + b) / 2, b), color, 0.15)
	fadeAway(p, seconds, { Size = Vector3.new(width * 0.2, width * 0.2, length) })
end

-- A streak that flies from a to b (a short bright dart) and leaves a faint line.
local function dart(a: Vector3, b: Vector3, color: Color3, seconds: number)
	local length = (b - a).Magnitude
	if length < 0.1 then
		return
	end
	local head = part(Vector3.new(0.25, 0.25, 2.2), CFrame.lookAt(a, b), color, 0)
	tween(head, seconds, { CFrame = CFrame.lookAt(b, b + (b - a).Unit) }, Enum.EasingStyle.Linear)
	task.delay(seconds, function()
		fadeAway(head, 0.12)
	end)
	streak(a, b, color, 0.12, seconds + 0.2)
end

-- Cracks: thin glowing lines radiating along the ground (reads as "impact here" without a disc).
local function cracks(centre: Vector3, rays: number, length: number, color: Color3, seconds: number)
	local base = ground(centre) + Vector3.yAxis * 0.08
	local spin = math.random() * math.pi * 2
	for i = 1, rays do
		local angle = spin + (i / rays) * math.pi * 2 + (math.random() - 0.5) * 0.35
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local len = length * (0.65 + math.random() * 0.35)
		local p = part(Vector3.new(0.35, 0.1, 0.2), CFrame.lookAt(base + dir * 0.6, base + dir * 2), color, 0.05)
		tween(p, 0.12, {
			Size = Vector3.new(0.35, 0.1, len),
			CFrame = CFrame.lookAt(base + dir * (len / 2 + 0.6), base + dir * (len + 1)),
		})
		task.delay(0.12, function()
			fadeAway(p, seconds)
		end)
	end
end

-- A hollow ring of short glowing dashes that grows to `radius` (never past MaxGroundStuds) and
-- fades. Dashes, not a disc: it never covers the fight (Asta pass 3).
local function ring(centre: Vector3, radius: number, color: Color3, seconds: number)
	local r = math.min(radius, Fx.MaxGroundStuds)
	local at = ground(centre) + Vector3.yAxis * 0.15
	local count = 18
	for i = 1, count do
		local angle = (i / count) * math.pi * 2
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local tangent = Vector3.new(-dir.Z, 0, dir.X)
		local p =
			part(Vector3.new(0.25, 0.12, 0.6), CFrame.lookAt(at + dir * 0.8, at + dir * 0.8 + tangent), color, 0.1)
		local dash = 2 * math.pi * r / count * 0.6
		fadeAway(p, seconds, {
			CFrame = CFrame.lookAt(at + dir * r, at + dir * r + tangent),
			Size = Vector3.new(0.25, 0.12, math.max(dash, 0.6)),
		})
	end
end

-- Rocks that pop out of the ground and sink back.
local function spikes(centre: Vector3, count: number, radius: number, color: Color3)
	local base = ground(centre)
	for i = 1, count do
		local angle = (i / count) * math.pi * 2 + math.random() * 0.4
		local at = base + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius * (0.6 + math.random() * 0.4)
		local height = 1.6 + math.random() * 1.4
		local p = part(
			Vector3.new(1, height, 1),
			CFrame.new(at - Vector3.yAxis * height) * CFrame.Angles(math.random() * 0.4, angle, math.random() * 0.4),
			color,
			0
		)
		p.Material = Enum.Material.Slate
		p.Shape = Enum.PartType.Block
		tween(p, 0.12, { CFrame = p.CFrame + Vector3.yAxis * height * 0.9 }, Enum.EasingStyle.Back)
		task.delay(0.6, function()
			if p.Parent then
				tween(p, 0.35, { CFrame = p.CFrame - Vector3.yAxis * height, Transparency = 1 })
				Debris:AddItem(p, 0.4)
			end
		end)
	end
end

local function flatAim(aim: Vector3?, model: Model): Vector3
	local root = rootOf(model)
	local v = aim or (if root then root.CFrame.LookVector else Vector3.zAxis)
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else Vector3.zAxis
end

-- Streaks in a fan around the aim (Fan Volley, Venom Fan).
local function fan(model: Model, aim: Vector3?, count: number, degrees: number, range: number, color: Color3)
	local root = rootOf(model)
	if not root then
		return
	end
	local forward = flatAim(aim, model)
	local from = root.Position + Vector3.yAxis * 0.5
	for i = 1, count do
		local t = if count == 1 then 0 else (i - 1) / (count - 1) - 0.5
		local dir = CFrame.Angles(0, math.rad(t * degrees), 0):VectorToWorldSpace(forward)
		dart(from + dir * 1.5, from + dir * range, color, 0.16)
	end
end

-- ===================================================================== skill casts

local function skillDef(id: string): ClassSkillConfig.SkillDef?
	return SkillSlots.get(id)
end

local castHandlers: { [string]: (model: Model, aim: Vector3?, target: Model?, def: ClassSkillConfig.SkillDef) -> () } =
	{}

castHandlers.ClassTankQuake = function(model, _aim, _target, def)
	task.delay(def.Action.Windup, function()
		local root = rootOf(model)
		if not root then
			return
		end
		cracks(root.Position, 9, 9, def.Color, 0.5)
		ring(root.Position, 6, def.Color, 0.35)
		burst(ground(root.Position) + Vector3.yAxis, {
			texture = SMOKE,
			color = Color3.fromRGB(150, 125, 95),
			count = 14,
			speed = NumberRange.new(8, 14),
			size = 2.2,
			life = 0.6,
			spread = 80,
		})
		light(root.Position, def.Color, 2, 14, 0.3)
	end)
end

castHandlers.ClassTankBulwark = function(model, _aim, _target, def)
	task.delay(def.Action.Windup, function()
		local root = rootOf(model)
		if root then
			spikes(root.Position, 6, 3.2, Color3.fromRGB(120, 130, 150))
			burst(root.Position, { color = def.Color, count = 18, speed = NumberRange.new(4, 9), life = 0.5 })
		end
	end)
end

castHandlers.ClassTankTitan = function(model, _aim, _target, def)
	task.delay(def.Action.Windup, function()
		local root = rootOf(model)
		if not root then
			return
		end
		cracks(root.Position, 12, 10, def.Color, 0.6)
		spikes(root.Position, 7, 6, Color3.fromRGB(95, 85, 80))
		local flash = part(Vector3.one * 2, CFrame.new(root.Position), def.Color, 0.2, Enum.PartType.Ball)
		fadeAway(flash, 0.25, { Size = Vector3.one * 5 })
		burst(ground(root.Position) + Vector3.yAxis, {
			texture = SMOKE,
			color = Color3.fromRGB(140, 115, 90),
			count = 20,
			speed = NumberRange.new(10, 18),
			size = 2.6,
			life = 0.7,
			spread = 85,
		})
		light(root.Position, def.Color, 3, 18, 0.4)
	end)
end

castHandlers.ClassWarriorWhirl = function(model, _aim, _target, def)
	-- Two blade arcs spin around the warrior for the whole spin.
	local seconds = def.Action.Windup + def.Action.Active + 0.15
	local pieces: { Part } = {}
	for arc = 0, 1 do
		for i = 1, 6 do
			local p = part(Vector3.new(0.18, 0.5, 1.6), CFrame.new(), def.Color, 0.15)
			pieces[arc * 6 + i] = p
		end
	end
	local start = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local root = rootOf(model)
		local t = os.clock() - start
		if not root or t > seconds then
			connection:Disconnect()
			for _, p in pieces do
				fadeAway(p, 0.15)
			end
			return
		end
		local spin = t * 16
		for arc = 0, 1 do
			for i = 1, 6 do
				local angle = spin + arc * math.pi + (i - 1) * 0.16
				local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * 4.5
				local at = root.Position + offset + Vector3.new(0, -0.3 + i * 0.05, 0)
				local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
				local p = pieces[arc * 6 + i]
				p.CFrame = CFrame.lookAt(at, at + tangent)
				p.Transparency = 0.1 + (i - 1) * 0.13
			end
		end
	end)
end

castHandlers.ClassWarriorSkyfall = function(model, _aim, target, def)
	local where = if target then rootOf(target) else nil
	local base = ground(if where then where.Position else model:GetPivot().Position)
	local blade = part(Vector3.new(0.5, 11, 1.6), CFrame.new(base + Vector3.yAxis * 26), def.Color, 0.1)
	local glow = part(Vector3.new(1.4, 12, 2.6), blade.CFrame, def.Color, 0.75)
	glow.Material = Enum.Material.ForceField
	local fall = math.max(def.Action.Windup - 0.05, 0.1)
	tween(blade, fall, { CFrame = CFrame.new(base + Vector3.yAxis * 5) }, Enum.EasingStyle.Quint)
	tween(glow, fall, { CFrame = CFrame.new(base + Vector3.yAxis * 5) }, Enum.EasingStyle.Quint)
	task.delay(fall, function()
		fadeAway(blade, 0.35)
		fadeAway(glow, 0.25)
		cracks(base, 8, 7, def.Color, 0.45)
		burst(
			base + Vector3.yAxis,
			{ color = def.Color, count = 26, speed = NumberRange.new(10, 20), life = 0.5, lift = -10 }
		)
		light(base, def.Color, 3, 16, 0.35)
	end)
end

castHandlers.ClassArcherFan = function(model, aim, _target, def)
	task.delay(def.Action.Windup, function()
		fan(model, aim, 5, 70, def.Action.Range, def.Color)
	end)
end

castHandlers.ClassArcherMark = function(model, aim, _target, def)
	task.delay(def.Action.Windup, function()
		local root = rootOf(model)
		if not root then
			return
		end
		local from = root.Position + Vector3.yAxis * 0.6
		local dir = (aim or root.CFrame.LookVector).Unit
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { model, folder() }
		local hit = workspace:Raycast(from, dir * def.Action.Range, params)
		local to = if hit then hit.Position else from + dir * def.Action.Range
		dart(from, to, def.Color, 0.14)
	end)
end

castHandlers.ClassMageMissiles = function(model, aim, _target, def)
	task.delay(def.Action.Windup, function()
		local root = rootOf(model)
		if not root then
			return
		end
		local forward = flatAim(aim, model)
		local from = root.Position + Vector3.yAxis * 1.2
		-- Aim each missile at a monster inside the hit box when there is one (cosmetic guess).
		local ends: { Vector3 } = {}
		for _, tagged in CollectionService:GetTagged(CombatConfig.Tag) do
			if #ends >= 3 then
				break
			end
			if
				tagged:IsA("Model")
				and tagged ~= model
				and tagged:GetAttribute(CombatConfig.TeamAttribute) ~= "Players"
			then
				local r = rootOf(tagged)
				if r then
					local offset = r.Position - root.Position
					local along = offset:Dot(forward)
					local side = (offset - forward * along).Magnitude
					if along > 0 and along <= def.Action.Range and side <= 3 then
						table.insert(ends, r.Position)
					end
				end
			end
		end
		for i = 1, 3 do
			local to = ends[i] or ends[1] or (from + forward * def.Action.Range)
			local bend = CFrame.lookAt(from, to).RightVector * (i - 2) * 4 + Vector3.yAxis * (2 + i)
			local orb = part(Vector3.one * 0.9, CFrame.new(from), def.Color, 0, Enum.PartType.Ball)
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(0, 0.3, 0)
			a0.Parent = orb
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(0, -0.3, 0)
			a1.Parent = orb
			local trail = Instance.new("Trail")
			trail.Attachment0 = a0
			trail.Attachment1 = a1
			trail.Color = ColorSequence.new(def.Color)
			trail.LightEmission = 1
			trail.Lifetime = 0.2
			trail.Transparency = NumberSequence.new(0.2, 1)
			trail.Parent = orb
			local start = os.clock()
			local seconds = 0.28 + i * 0.05
			local connection: RBXScriptConnection
			connection = RunService.Heartbeat:Connect(function()
				local t = math.min((os.clock() - start) / seconds, 1)
				local mid = (from + to) / 2 + bend
				local p = from:Lerp(mid, t):Lerp(mid:Lerp(to, t), t) -- quadratic curve
				orb.CFrame = CFrame.new(p)
				if t >= 1 then
					connection:Disconnect()
					burst(to, { color = def.Color, count = 10, speed = NumberRange.new(5, 10), life = 0.35 })
					fadeAway(orb, 0.1)
				end
			end)
		end
	end)
end

castHandlers.ClassAssassinStep = function(model, _aim, _target, def)
	local root = rootOf(model)
	if not root then
		return
	end
	local from = root.Position
	burst(from, {
		texture = SMOKE,
		color = Color3.fromRGB(60, 40, 90),
		count = 10,
		speed = NumberRange.new(2, 5),
		size = 2.4,
		life = 0.6,
	})
	task.delay(def.Action.Windup + 0.05, function()
		local now = rootOf(model)
		if not now then
			return
		end
		streak(from, now.Position, def.Color, 0.6, 0.35)
		burst(now.Position, {
			texture = SMOKE,
			color = Color3.fromRGB(60, 40, 90),
			count = 10,
			speed = NumberRange.new(2, 5),
			size = 2.4,
			life = 0.6,
		})
	end)
end

castHandlers.ClassAssassinVenom = function(model, aim, _target, def)
	task.delay(def.Action.Windup, function()
		fan(model, aim, 5, 100, def.Action.Range, def.Color)
	end)
end

castHandlers.ClassAssassinReaper = function(model, _aim, target, def)
	task.delay(def.Action.Windup, function()
		local where = if target then rootOf(target) else rootOf(model)
		if not where then
			return
		end
		local at = where.Position + Vector3.yAxis * 0.5
		local facing =
			CFrame.lookAt(at, workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position or at + Vector3.zAxis)
		for _, tilt in { 45, -45 } do
			local p = part(Vector3.new(0.3, 0.3, 0.3), facing * CFrame.Angles(0, 0, math.rad(tilt)), def.Color, 0)
			tween(p, 0.08, { Size = Vector3.new(0.35, 7, 0.35) })
			task.delay(0.1, function()
				fadeAway(p, 0.35)
			end)
		end
		burst(at, {
			color = Color3.fromRGB(40, 0, 10),
			texture = SMOKE,
			count = 8,
			speed = NumberRange.new(3, 6),
			size = 2,
			life = 0.5,
		})
		burst(at, { color = def.Color, count = 14, speed = NumberRange.new(6, 12), life = 0.35 })
	end)
end

-- Ground areas (the server tells where they landed).
local areaHandlers: { [string]: (at: Vector3, radius: number, delay: number, def: ClassSkillConfig.SkillDef) -> () } =
	{}

areaHandlers.ClassArcherStorm = function(at, radius, delay, def)
	local area = def.Action.AreaPulses
	if not area then
		return
	end
	local base = ground(at)
	for pulse = 0, area.Pulses - 1 do
		task.delay(delay + pulse * area.Interval - 0.18, function()
			for _ = 1, 7 do
				local angle = math.random() * math.pi * 2
				local spot = base + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius * math.sqrt(math.random())
				local top = spot + Vector3.new(-2, 18, -2)
				dart(top, spot, def.Color, 0.18)
				task.delay(0.18, function()
					burst(
						spot + Vector3.yAxis * 0.3,
						{ color = def.Color, count = 3, speed = NumberRange.new(3, 6), life = 0.25, size = 0.25 }
					)
				end)
			end
		end)
	end
end

areaHandlers.ClassMageWell = function(at, radius, delay, def)
	local area = def.Action.AreaPulses
	if not area then
		return
	end
	local seconds = delay + area.Interval * area.Pulses + 0.2
	local base = ground(at) + Vector3.yAxis * 0.4
	local orbs: { Part } = {}
	for arm = 0, 2 do
		for i = 1, 6 do
			local p = part(Vector3.one * (0.9 - i * 0.1), CFrame.new(base), def.Color, 0.15, Enum.PartType.Ball)
			orbs[arm * 6 + i] = p
		end
	end
	local core =
		part(Vector3.one * 1.6, CFrame.new(base + Vector3.yAxis), Color3.fromRGB(20, 10, 40), 0.1, Enum.PartType.Ball)
	-- particles sucked in from the edge: an invisible ball the size of the area emits inward
	local anchor = part(Vector3.one * radius * 2, CFrame.new(base + Vector3.yAxis), def.Color, 1, Enum.PartType.Ball)
	local inward = Instance.new("ParticleEmitter")
	inward.Shape = Enum.ParticleEmitterShape.Sphere
	inward.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	inward.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	inward.Texture = SPARK
	inward.LightEmission = 1
	inward.Color = ColorSequence.new(def.Color)
	inward.Size = NumberSequence.new(0.35, 0)
	inward.Speed = NumberRange.new(radius * 1.6)
	inward.Lifetime = NumberRange.new(0.55)
	inward.Rate = 50
	inward.Parent = anchor
	local start = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local t = os.clock() - start
		if t > seconds then
			connection:Disconnect()
			inward.Enabled = false
			for _, p in orbs do
				fadeAway(p, 0.2)
			end
			fadeAway(core, 0.3, { Size = Vector3.one * 0.2 })
			Debris:AddItem(anchor, 0.8)
			burst(base + Vector3.yAxis, { color = def.Color, count = 22, speed = NumberRange.new(8, 14), life = 0.4 })
			return
		end
		local r = math.min(radius, Fx.MaxGroundStuds) * 0.85
		for arm = 0, 2 do
			for i = 1, 6 do
				local k = i / 6
				local angle = -t * 5 + arm * (math.pi * 2 / 3) + k * 2.2
				local p = orbs[arm * 6 + i]
				p.CFrame =
					CFrame.new(base + Vector3.new(math.cos(angle) * r * k, 0.2 + k * 0.4, math.sin(angle) * r * k))
			end
		end
		core.CFrame = CFrame.new(base + Vector3.yAxis) * CFrame.Angles(0, t * 4, 0)
	end)
end

areaHandlers.ClassMageMeteor = function(at, radius, delay, def)
	local base = ground(at)
	ring(base, radius, def.Color, delay) -- slow-growing warning ring (capped small)
	local start = base + Vector3.new(-14, 42, -14)
	local rock = part(Vector3.one * 3.2, CFrame.new(start), Color3.fromRGB(60, 30, 20), 0, Enum.PartType.Ball)
	rock.Material = Enum.Material.Basalt
	local flames = Instance.new("ParticleEmitter")
	flames.Texture = FIRE
	flames.LightEmission = 1
	flames.Color = ColorSequence.new(Color3.fromRGB(255, 230, 150), def.Color)
	flames.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 0.5) })
	flames.Lifetime = NumberRange.new(0.25, 0.45)
	flames.Speed = NumberRange.new(2, 4)
	flames.Rate = 90
	flames.Parent = rock
	local fall = math.max(delay - 0.05, 0.15)
	tween(rock, fall, { CFrame = CFrame.new(base + Vector3.yAxis * 1.2) }, Enum.EasingStyle.Quad)
	task.delay(fall, function()
		flames.Enabled = false
		fadeAway(rock, 0.15)
		local flash = part(
			Vector3.one * 2,
			CFrame.new(base + Vector3.yAxis),
			Color3.fromRGB(255, 220, 140),
			0.2,
			Enum.PartType.Ball
		)
		fadeAway(flash, 0.22, { Size = Vector3.one * math.min(radius, Fx.MaxGroundStuds) })
		cracks(base, 10, radius, def.Color, 0.9)
		burst(base + Vector3.yAxis, {
			texture = FIRE,
			color = def.Color,
			count = 26,
			speed = NumberRange.new(10, 20),
			size = 2.4,
			life = 0.5,
			spread = 70,
		})
		burst(
			base + Vector3.yAxis,
			{ color = def.Color, count = 30, speed = NumberRange.new(12, 24), life = 0.9, lift = -20 }
		)
		burst(base + Vector3.yAxis, {
			texture = SMOKE,
			color = Color3.fromRGB(70, 60, 55),
			count = 10,
			speed = NumberRange.new(4, 8),
			size = 4,
			life = 1.1,
			lift = 4,
		})
		light(base, def.Color, 4, 22, 0.6)
	end)
end

-- ===================================================================== marks on monsters / heroes

type Marks = {
	exposed: ParticleEmitter?,
	poison: ParticleEmitter?,
	ring: Part?,
	fury: ParticleEmitter?,
	furyLight: PointLight?,
	ambush: ParticleEmitter?,
	holder: Attachment?,
	height: number,
	connections: { RBXScriptConnection },
}
local marks: { [Model]: Marks } = {}

local function holderFor(model: Model, m: Marks): Attachment?
	if m.holder and m.holder.Parent then
		return m.holder
	end
	local root = rootOf(model)
	if not root then
		return nil
	end
	local a = Instance.new("Attachment")
	a.Name = "ClassSkillMarks"
	a.Parent = root
	m.holder = a
	return a
end

local function emitter(
	parent: Instance,
	texture: string,
	color: Color3,
	rate: number,
	lift: number,
	size: number
): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.LightEmission = if texture == SMOKE then 0 else 1
	e.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.3), color)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.5, 0.9)
	e.Speed = NumberRange.new(1, 2.5)
	e.SpreadAngle = Vector2.new(35, 35)
	e.Acceleration = Vector3.new(0, lift, 0)
	e.Rate = rate
	e.Parent = parent
	return e
end

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function update(model: Model)
	local m = marks[model]
	if not m then
		return
	end
	-- Exposed: orange cracks of light rising off it.
	local exposedUntil = model:GetAttribute(ClassSkillConfig.ExposedStatus .. "Until")
	local exposed = type(exposedUntil) == "number" and exposedUntil > serverNow()
	if exposed and not m.exposed then
		local holder = holderFor(model, m)
		if holder then
			m.exposed = emitter(holder, SPARK, Fx.ExposedColor, 14, 3, 0.45)
		end
	elseif not exposed and m.exposed then
		m.exposed:Destroy()
		m.exposed = nil
	end
	-- Poison: the Assassin's crimson embers (AssassinFX, Venom AS6), else green bubbles; more per stack.
	local stacks = model:GetAttribute(ClassSkillConfig.PoisonAttribute)
	local poisoned = type(stacks) == "number" and stacks > 0
	local venomLook = AssassinFX.ownsPoison()
	if poisoned and not m.poison then
		local holder = holderFor(model, m)
		if holder then
			m.poison = if venomLook
				then AssassinFX.poisonEmitter(holder)
				else emitter(holder, SPARK, Fx.PoisonColor, 4, 2, 0.5)
		end
	elseif not poisoned and m.poison then
		m.poison:Destroy()
		m.poison = nil
	end
	if m.poison and poisoned then
		m.poison.Rate = if venomLook then AssassinFX.poisonRate(stacks :: number) else 4 * (stacks :: number)
	end
	-- Hunter's Mark: a red ring over its head (drawn every frame in start()).
	local marked = model:GetAttribute(ClassSkillConfig.MarkedAttribute) == true and not ArcherFX.drawsMarks()
	if marked and not m.ring then
		local r = part(Vector3.new(0.2, 3.2, 3.2), CFrame.new(), Fx.MarkColor, 0.15, Enum.PartType.Cylinder)
		r.Material = Enum.Material.Neon
		m.ring = r
	elseif not marked and m.ring then
		fadeAway(m.ring, 0.2)
		m.ring = nil
	end
	-- Shield (Iron Bulwark): no bubble here (Orel 12-04, no old VFX). TankFX holds the picked TN7 look
	-- (rune circle + pillars) around every shielded hero for as long as the shield lasts.
	-- Fury (Battle Cry) and Ambush (Shadow Step) on heroes.
	local furyUntil = model:GetAttribute(ClassSkillConfig.BuffAttribute)
	local fury = type(furyUntil) == "number" and furyUntil > serverNow()
	if fury and not m.fury then
		local holder = holderFor(model, m)
		if holder then
			m.fury = emitter(holder, FIRE, Fx.BuffColor, 18, 6, 1.1)
			local l = Instance.new("PointLight")
			l.Color = Fx.BuffColor
			l.Brightness = 1.2
			l.Range = 8
			l.Shadows = false
			l.Parent = holder
			m.furyLight = l
		end
	elseif not fury and m.fury then
		m.fury:Destroy()
		m.fury = nil
		if m.furyLight then
			m.furyLight:Destroy()
			m.furyLight = nil
		end
	end
	local ambushUntil = model:GetAttribute(ClassSkillConfig.AmbushAttribute)
	-- (an Assassin's waiting look is AS5's recorded afterimage, AssassinFX)
	local ambush = type(ambushUntil) == "number" and ambushUntil > serverNow() and not AssassinFX.ownsAmbush(model)
	if ambush and not m.ambush then
		local holder = holderFor(model, m)
		if holder then
			m.ambush = emitter(holder, SMOKE, Color3.fromRGB(80, 50, 120), 10, 1, 1.4)
		end
	elseif not ambush and m.ambush then
		m.ambush:Destroy()
		m.ambush = nil
	end
end

local function forget(model: Model)
	local m = marks[model]
	if not m then
		return
	end
	marks[model] = nil
	for _, connection in m.connections do
		connection:Disconnect()
	end
	for _, thing in { m.exposed, m.poison, m.fury, m.furyLight, m.ambush, m.holder } :: { Instance? } do
		if thing then
			thing:Destroy()
		end
	end
	if m.ring then
		m.ring:Destroy()
	end
end

local WATCHED = {
	ClassSkillConfig.ExposedStatus .. "Until",
	ClassSkillConfig.PoisonAttribute,
	ClassSkillConfig.MarkedAttribute,
	ClassSkillConfig.ShieldAttribute,
	ClassSkillConfig.BuffAttribute,
	ClassSkillConfig.AmbushAttribute,
}

local function watch(instance: Instance)
	if not instance:IsA("Model") or marks[instance] then
		return
	end
	local model = instance
	local size = model:GetExtentsSize()
	local connections: { RBXScriptConnection } = {}
	marks[model] = { height = math.clamp(size.Y / 2 + 1.6, 2.5, 14), connections = connections }
	for _, name in WATCHED do
		table.insert(
			connections,
			model:GetAttributeChangedSignal(name):Connect(function()
				update(model)
			end)
		)
	end
	table.insert(
		connections,
		model.AncestryChanged:Connect(function()
			if not model:IsDescendantOf(workspace) then
				forget(model)
			end
		end)
	)
	update(model)
end

-- ===================================================================== start

function ClassSkillFX.start()
	for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
		watch(instance)
	end
	CollectionService:GetInstanceAddedSignal(CombatConfig.Tag):Connect(watch)
	CollectionService:GetInstanceRemovedSignal(CombatConfig.Tag):Connect(function(instance: Instance)
		if instance:IsA("Model") then
			forget(instance)
		end
	end)

	-- Follow-the-model parts + timed marks running out (status attributes hold an end time).
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local t = os.clock()
		for model, m in marks do
			local root = if m.ring then rootOf(model) else nil
			if root then
				if m.ring then
					m.ring.CFrame = CFrame.new(root.Position + Vector3.yAxis * m.height)
						* CFrame.Angles(0, t * 2.5, math.rad(90))
				end
			end
		end
		elapsed += dt
		if elapsed >= 0.25 then
			elapsed = 0
			for model in marks do
				update(model)
			end
		end
	end)

	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "AttackStarted" and type(payload.actionId) == "string" then
			local handler = castHandlers[payload.actionId]
			local def = if handler then skillDef(payload.actionId) else nil
			local attacker = payload.attacker
			if
				handler
				and def
				and typeof(attacker) == "Instance"
				and attacker:IsA("Model")
				and not WarriorFX.owns(attacker, payload.actionId) -- the rebuilt Warrior skills (WarriorFX)
				and not TankFX.owns(attacker, payload.actionId) -- the Tank's style-C skills (TankFX)
				and not AssassinFX.owns(attacker, payload.actionId) -- the Assassin's AS5-AS7 (AssassinFX)
				and not ArcherFX.owns(attacker, payload.actionId) -- the Archer's starfall skills (ArcherFX)
				and not MageFX.owns(attacker, payload.actionId) -- the Mage's picked skills (MageFX)
				and not MageInferno.owns(attacker, payload.actionId) -- the Fire Mage's skills (MageInferno)
			then
				local aim = if typeof(payload.aim) == "Vector3" then payload.aim else nil
				local target = if typeof(payload.target) == "Instance" and payload.target:IsA("Model")
					then payload.target
					else nil
				handler(attacker, aim, target, def)
			end
			return
		end
		if kind ~= "SkillFx" or type(payload.kind) ~= "string" then
			return
		end
		local k = payload.kind
		if
			k == "ClassArea"
			and type(payload.id) == "string"
			and typeof(payload.at) == "Vector3"
			and not MageFX.owns(payload.attacker, payload.id) -- MageFX draws the Mage's areas
			and not MageInferno.owns(payload.attacker, payload.id) -- the Fire Mage draws its own
		then
			local handler = areaHandlers[payload.id]
			local def = skillDef(payload.id)
			if handler and def and not ArcherFX.owns(payload.attacker, payload.id) then
				handler(
					payload.at,
					if type(payload.radius) == "number" then payload.radius else 6,
					if type(payload.delay) == "number" then payload.delay else 0,
					def
				)
			end
		elseif
			k == "ClassRoar"
			and typeof(payload.at) == "Vector3"
			and not WarriorFX.owns(payload.attacker, "ClassWarriorCry") -- WarriorFX's CryRing instead
		then
			ring(payload.at, 6, Fx.BuffColor, 0.4)
			burst(
				payload.at + Vector3.yAxis,
				{ color = Fx.BuffColor, count = 24, speed = NumberRange.new(10, 18), life = 0.45 }
			)
		elseif ArcherFX.drawsMarks() and (k == "ClassMark" or k == "ClassMarkJump" or k == "ClassMarkDeath") then
			return -- ArcherFX draws the Hunter's Mark (AR7)
		elseif k == "ClassMark" and typeof(payload.target) == "Instance" and payload.target:IsA("Model") then
			local root = rootOf(payload.target)
			if root then
				burst(root.Position, { color = Fx.MarkColor, count = 12, speed = NumberRange.new(4, 8), life = 0.4 })
			end
		elseif k == "ClassMarkJump" and typeof(payload.from) == "Vector3" and typeof(payload.target) == "Instance" then
			local root = if payload.target:IsA("Model") then rootOf(payload.target) else nil
			if root then
				dart(payload.from + Vector3.yAxis * 2, root.Position + Vector3.yAxis * 2, Fx.MarkColor, 0.2)
			end
		elseif k == "ClassPoisonSpread" and typeof(payload.from) == "Vector3" and type(payload.targets) == "table" then
			if AssassinFX.ownsPoison() then
				local list: { Model } = {}
				for _, other in payload.targets do
					if typeof(other) == "Instance" and other:IsA("Model") then
						table.insert(list, other)
					end
				end
				AssassinFX.poisonSpread(payload.from, list)
				return
			end
			for _, other in payload.targets do
				local root = if typeof(other) == "Instance" and other:IsA("Model") then rootOf(other) else nil
				if root then
					dart(payload.from + Vector3.yAxis, root.Position + Vector3.yAxis, Fx.PoisonColor, 0.22)
				end
			end
			burst(payload.from, { color = Fx.PoisonColor, count = 16, speed = NumberRange.new(4, 9), life = 0.5 })
		elseif k == "ClassAmbush" and typeof(payload.at) == "Vector3" and not AssassinFX.ownsAmbush(nil) then
			burst(
				payload.at + Vector3.yAxis,
				{ color = Color3.fromRGB(190, 120, 255), count = 18, speed = NumberRange.new(8, 14), life = 0.35 }
			)
		elseif k == "ClassReset" and typeof(payload.at) == "Vector3" then
			burst(payload.at + Vector3.yAxis * 2, {
				color = Color3.fromRGB(255, 220, 120),
				count = 16,
				speed = NumberRange.new(4, 9),
				life = 0.6,
				lift = 3,
			})
		end
	end)
end

return ClassSkillFX
