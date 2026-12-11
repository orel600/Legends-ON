--!strict
-- The mage's spell looks (MageSpellFXConfig): the basic attack's arcane bolts flying from the staff
-- crystal to each monster hit, and the Cold Burst (frost orb -> shockwave, ice spikes, frosted
-- ground). Every client, purely visual, driven by the server's existing CombatEvents (AttackStarted,
-- Hit, AreaMarker with fx = "ColdBurst"); nothing is sent. Anchored, non-colliding, non-queried parts
-- moved by CFrame, cleaned up with Debris. Outside Orel's arena only (ArenaToo).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local MageSpellFXConfig = require(ReplicatedStorage.Shared.Config.MageSpellFXConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local SkillSlots = require(ReplicatedStorage.Shared.Combat.SkillSlots)
local MageFX = require(script.Parent.VFX.MageFX)
local MageInferno = require(script.Parent.VFX.MageInferno)

local MageSpellFX = {}

local Bolt = MageSpellFXConfig.Bolt
local Cold = MageSpellFXConfig.ColdBurst
local SPARKS = "rbxasset://textures/particles/sparkles_main.dds"

local function allowedAt(position: Vector3): boolean
	return MageSpellFXConfig.ArenaToo or not SkillSlots.inArena(position)
end

local function fxPart(name: string, shape: Enum.PartType, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function sparks(parent: Instance, color: Color3, speed: NumberRange, size: number, life: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARKS
	e.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	e.LightEmission = 1
	e.Rate = 0
	e.Speed = speed
	e.SpreadAngle = Vector2.new(180, 180)
	e.Lifetime = NumberRange.new(life * 0.6, life)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new(0, 1)
	e.Drag = 4
	e.Parent = parent
	return e
end

-- The staff crystal (VFX_CrystalCore on the Crystal Staff), else the right hand, else the chest.
local function crystalOf(character: Model): Vector3?
	local folder = character:FindFirstChild("KitWeapon")
	local core = if folder then folder:FindFirstChild("VFX_CrystalCore", true) else nil
	if core and core:IsA("Attachment") then
		return core.WorldPosition
	end
	local hand = character:FindFirstChild("RightHand")
	if hand and hand:IsA("BasePart") then
		return hand.Position
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position + Vector3.yAxis else nil
end

local function chestOf(model: Model): Vector3
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if root and root:IsA("BasePart") then
		return root.Position + Vector3.yAxis * 0.5
	end
	return model:GetPivot().Position
end

-- ── the arcane bolt ──────────────────────────────────────────────────────

local function burst(at: Vector3, color: Color3, size: number, seconds: number, count: number)
	local ball = fxPart("ArcaneBurst", Enum.PartType.Ball, Vector3.one * 0.4, Bolt.CoreColor)
	ball.CFrame = CFrame.new(at)
	ball.Transparency = 0.05
	ball.Parent = workspace
	local holder = Instance.new("Attachment")
	holder.Parent = ball
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = Bolt.LightRange
	light.Brightness = Bolt.LightBrightness * 1.5
	light.Parent = ball
	sparks(holder, color, NumberRange.new(10, 22), 0.5, 0.4):Emit(count)
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ball, info, { Size = Vector3.one * size, Transparency = 1, Color = color }):Play()
	TweenService:Create(light, info, { Brightness = 0 }):Play()
	Debris:AddItem(ball, 0.6)
end

local boltSide = 1

local function flyBolt(from: Vector3, getTarget: () -> Vector3, fizzle: boolean)
	local color = Bolt.Color
	local core = fxPart("ArcaneBolt", Enum.PartType.Ball, Vector3.one * Bolt.Size, Bolt.CoreColor)
	core.CFrame = CFrame.new(from)
	local glow = fxPart("Glow", Enum.PartType.Ball, Vector3.one * Bolt.Size * 1.8, color)
	glow.Transparency = 0.55
	glow.CFrame = core.CFrame
	glow.Parent = core
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, Bolt.Size * 0.45, 0)
	a0.Parent = core
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -Bolt.Size * 0.45, 0)
	a1.Parent = core
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = Bolt.TrailSeconds
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Color = ColorSequence.new(Bolt.CoreColor, color)
	trail.Transparency = NumberSequence.new(0, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Parent = core
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = Bolt.LightRange
	light.Brightness = Bolt.LightBrightness
	light.Parent = core
	core.Parent = workspace
	burst(from, color, Bolt.MuzzleSize, 0.15, 6) -- the release flash at the crystal

	boltSide = -boltSide
	local side = boltSide
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local target = getTarget()
		local distance = (target - from).Magnitude
		-- point blank (wolves touching the hero): the bolt loops up and over instead of a 2 stud hop
		local close = math.clamp((Bolt.CloseRange - distance) / Bolt.CloseRange, 0, 1)
		local seconds = math.max(distance / Bolt.Speed, Bolt.MinSeconds + close * Bolt.CloseExtraSeconds)
		local t = math.clamp((os.clock() - started) / seconds, 0, 1)
		local direction = if distance > 1e-3 then (target - from).Unit else Vector3.zAxis
		local sideways = direction:Cross(Vector3.yAxis)
		if sideways.Magnitude < 1e-3 then
			sideways = Vector3.xAxis
		end
		local arc = math.sin(math.pi * t)
		local bend = sideways.Unit * side * (Bolt.Arc + close * Bolt.CloseSide) * arc
			+ Vector3.yAxis * close * Bolt.CloseLift * arc
		local position = from:Lerp(target, t) + bend
		core.CFrame = CFrame.new(position)
		glow.CFrame = core.CFrame
		if t >= 1 then
			connection:Disconnect()
			if fizzle then
				burst(position, color, Bolt.ImpactSize * 0.5, Bolt.ImpactSeconds, math.floor(Bolt.ImpactSparks / 3))
			else
				burst(position, color, Bolt.ImpactSize, Bolt.ImpactSeconds, Bolt.ImpactSparks)
			end
			core.Transparency = 1
			glow.Transparency = 1
			light.Enabled = false
			Debris:AddItem(core, Bolt.TrailSeconds + 0.05) -- let the trail fade out
		end
	end)
end

-- caster -> the cast waiting for its hits
type Cast = { hit: boolean, at: number }
local casts: { [Model]: Cast } = {}

local function onAttack(caster: Model, actionId: string)
	if
		not string.match(actionId, Bolt.Actions)
		or not Players:GetPlayerFromCharacter(caster)
		or MageFX.owns(caster, actionId) -- MageFX plays the picked MG1
		or MageInferno.owns(caster, actionId)
	then
		return
	end
	local action = Actions.get(actionId)
	local root = caster:FindFirstChild("HumanoidRootPart")
	if not action or not root or not root:IsA("BasePart") or not allowedAt(root.Position) then
		casts[caster] = nil -- an arena cast must not reuse an older open-world one
		return
	end
	local cast: Cast = { hit = false, at = os.clock() }
	casts[caster] = cast
	task.delay(action.Windup + action.Active + 1, function()
		if casts[caster] == cast then
			casts[caster] = nil -- no stale entries (and no kept characters)
		end
	end)
	task.delay(action.Windup + Bolt.WaitForHitSeconds, function()
		if cast.hit or casts[caster] ~= cast or not caster.Parent then
			return
		end
		local from = crystalOf(caster)
		if not from then
			return
		end
		local look = root.CFrame.LookVector
		local target = from + Vector3.new(look.X, 0, look.Z).Unit * Bolt.FizzleDistance
		flyBolt(from, function()
			return target
		end, true)
	end)
end

local function onHit(payload: { [string]: any })
	local caster, target, actionId = payload.attacker, payload.target, payload.actionId
	if
		type(actionId) ~= "string"
		or not string.match(actionId, Bolt.Actions)
		or typeof(caster) ~= "Instance"
		or not caster:IsA("Model")
		or typeof(target) ~= "Instance"
		or not target:IsA("Model")
		or MageFX.owns(caster, actionId)
		or MageInferno.owns(caster, actionId)
	then
		return
	end
	local cast = casts[caster]
	if not cast then
		return -- an arena cast (or one this client never saw start)
	end
	cast.hit = true
	local from = crystalOf(caster)
	if not from then
		return
	end
	local last = chestOf(target)
	flyBolt(from, function()
		if target.Parent then
			last = chestOf(target) -- follows the monster as it moves
		end
		return last
	end, false)
end

-- ── the Cold Burst ───────────────────────────────────────────────────────

local function spike(centre: Vector3, angle: number, distance: number, height: number, delay: number)
	local base = centre + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
	local outward = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local tilt = if distance > 0.5 then 0.35 else 0.1
	local up = (Vector3.yAxis + outward * tilt).Unit
	local part = Instance.new("CornerWedgePart") -- a leaning pyramid: reads as a sharp ice shard
	part.Name = "IceSpike"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon -- glowing ice: reads blue in daylight too
	part.Color = Cold.IceColor
	part.Transparency = 0.2
	local width = Cold.SpikeWidth * (0.8 + math.random() * 0.5)
	part.Size = Vector3.new(width, height, width)
	local spin = math.random() * math.pi * 2
	local function at(rise: number): CFrame
		local mid = base + up * (height / 2 - height * (1 - rise))
		return CFrame.lookAt(mid, mid + up) * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.Angles(0, spin, 0)
	end
	part.CFrame = at(0)
	part.Parent = workspace
	task.delay(delay, function()
		TweenService
			:Create(part, TweenInfo.new(Cold.SpikeRiseSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				CFrame = at(1),
			})
			:Play()
		task.delay(Cold.SpikeRiseSeconds + Cold.SpikeHoldSeconds, function()
			TweenService
				:Create(part, TweenInfo.new(Cold.SpikeSinkSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					CFrame = at(0),
					Transparency = 0.8,
				})
				:Play()
		end)
	end)
	Debris:AddItem(part, delay + Cold.SpikeRiseSeconds + Cold.SpikeHoldSeconds + Cold.SpikeSinkSeconds + 0.1)
end

local function coldBurstAt(centre: Vector3, radius: number)
	-- frosted ground: scattered ice patches (not one flat disc: Nir called the old disc "a weird
	-- circle"), so the slowed area reads as frozen ground; they spread out with the shockwave
	for _ = 1, Cold.FrostPatches do
		local angle = math.random() * math.pi * 2
		local distance = radius * math.sqrt(math.random()) * 0.95
		local spot = centre + Vector3.new(math.cos(angle) * distance, 0.05, math.sin(angle) * distance)
		local size = Cold.FrostPatchSize[1] + math.random() * (Cold.FrostPatchSize[2] - Cold.FrostPatchSize[1])
		local patch = fxPart("ColdFrost", Enum.PartType.Block, Vector3.new(size, 0.08, size * 0.6), Cold.IceColor)
		patch.Transparency = 1
		patch.CFrame = CFrame.new(spot) * CFrame.Angles(0, math.random() * math.pi, 0)
		patch.Parent = workspace
		local delay = Cold.RingSeconds * distance / radius
		task.delay(delay, function()
			TweenService:Create(patch, TweenInfo.new(0.08), { Transparency = Cold.FrostTransparency }):Play()
			task.delay(Cold.FrostSeconds, function()
				TweenService:Create(patch, TweenInfo.new(0.5), { Transparency = 1 }):Play()
			end)
		end)
		Debris:AddItem(patch, delay + Cold.FrostSeconds + 0.6)
	end

	-- the shockwave: a bright thin ring racing out to the edge
	local ring = fxPart("ColdRing", Enum.PartType.Cylinder, Vector3.new(Cold.RingThickness, 1, 1), Cold.Color)
	ring.Transparency = 0.1
	ring.CFrame = CFrame.new(centre + Vector3.yAxis * 0.25) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = workspace
	TweenService:Create(ring, TweenInfo.new(Cold.RingSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(Cold.RingThickness, radius * 2, radius * 2),
		Transparency = 0.85,
	}):Play()
	Debris:AddItem(ring, Cold.RingSeconds + 0.05)

	-- the flash + snow sparks
	local flashPart = fxPart("ColdFlash", Enum.PartType.Ball, Vector3.one * 1.5, Color3.new(1, 1, 1))
	flashPart.Transparency = 0.2
	flashPart.CFrame = CFrame.new(centre + Vector3.yAxis)
	flashPart.Parent = workspace
	local light = Instance.new("PointLight")
	light.Color = Cold.Color
	light.Range = radius * 1.6
	light.Brightness = Cold.FlashBrightness
	light.Parent = flashPart
	local holder = Instance.new("Attachment")
	holder.Parent = flashPart
	local snow = sparks(holder, Cold.Color, NumberRange.new(14, 26), 0.6, 0.9)
	snow.SpreadAngle = Vector2.new(70, 70)
	snow.Acceleration = Vector3.new(0, -12, 0)
	snow.EmissionDirection = Enum.NormalId.Top
	snow:Emit(Cold.Sparks)
	local flashInfo = TweenInfo.new(Cold.FlashSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService
		:Create(flashPart, flashInfo, { Size = Vector3.one * radius * 0.9, Transparency = 1, Color = Cold.Color })
		:Play()
	TweenService:Create(light, flashInfo, { Brightness = 0 }):Play()
	Debris:AddItem(flashPart, 1.2)

	-- ice spikes: a ring at the edge erupting outward, a few in the middle
	for i = 1, Cold.Spikes do
		local angle = (i / Cold.Spikes) * math.pi * 2 + (math.random() - 0.5) * 0.25
		local distance = radius * (0.72 + math.random() * 0.2)
		local height = Cold.SpikeHeight[1] + math.random() * (Cold.SpikeHeight[2] - Cold.SpikeHeight[1])
		spike(centre, angle, distance, height, Cold.RingSeconds * distance / radius)
	end
	for _ = 1, Cold.InnerSpikes do
		local angle = math.random() * math.pi * 2
		local distance = radius * math.random() * 0.4
		spike(centre, angle, distance, Cold.SpikeHeight[2] * 0.8, 0.02)
	end
end

local function onColdBurst(payload: { [string]: any })
	local centre, radius = payload.position, payload.radius
	if typeof(centre) ~= "Vector3" or type(radius) ~= "number" then
		return
	end
	local caster = payload.caster
	local from = if typeof(caster) == "Instance" and caster:IsA("Model") then crystalOf(caster) else nil
	if not from then
		coldBurstAt(centre, radius)
		return
	end
	-- the frost orb arcs from the crystal to the spot
	local orb = fxPart("FrostOrb", Enum.PartType.Ball, Vector3.one * Cold.OrbSize, Cold.IceColor)
	orb.Parent = workspace
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, Cold.OrbSize * 0.45, 0)
	a0.Parent = orb
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -Cold.OrbSize * 0.45, 0)
	a1.Parent = orb
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.2
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1), Cold.Color)
	trail.Transparency = NumberSequence.new(0, 1)
	trail.Parent = orb
	local light = Instance.new("PointLight")
	light.Color = Cold.Color
	light.Range = 10
	light.Brightness = 3
	light.Parent = orb
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - started) / Cold.OrbSeconds, 0, 1)
		local position = from:Lerp(centre, t) + Vector3.yAxis * Cold.OrbArcHeight * math.sin(math.pi * t)
		orb.CFrame = CFrame.new(position)
		if t >= 1 then
			connection:Disconnect()
			orb.Transparency = 1
			light.Enabled = false
			Debris:AddItem(orb, 0.25)
			coldBurstAt(centre, radius)
		end
	end)
end

-- True when this AreaMarker is drawn here (CombatFeedback then skips its flat disc).
function MageSpellFX.drawsArea(payload: { [string]: any }): boolean
	if MageFX.drawsArea(payload) then
		return true -- the picked MG3 (MageFX) draws it
	end
	return payload.fx == "ColdBurst" and typeof(payload.position) == "Vector3" and allowedAt(payload.position)
end

function MageSpellFX.start()
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "AttackStarted" then
			local caster, actionId = payload.attacker, payload.actionId
			if typeof(caster) == "Instance" and caster:IsA("Model") and type(actionId) == "string" then
				onAttack(caster, actionId)
			end
		elseif kind == "Hit" then
			onHit(payload)
		elseif kind == "AreaMarker" and MageSpellFX.drawsArea(payload) and not MageFX.drawsArea(payload) then
			onColdBurst(payload)
		end
	end)
end

return MageSpellFX
