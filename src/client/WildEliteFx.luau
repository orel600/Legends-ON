--!strict
-- Client look for the special monsters (server WildEliteService). Cosmetic only.
--   * "WildTell" discs: an inner disc grows to the edge over the disc's TellSeconds, so you can see
--     exactly when the power lands.
--   * "WildLoot" gems: spin and bob in place; a sparkle burst when one disappears near you.
-- Only gems within Range are animated (phones: few parts move at once).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local RANGE = 120
local SPIN = 1.6 -- radians per second
local BOB = 0.35 -- studs up and down
local BOB_SPEED = 2.4

local WildEliteFx = {}

local gems: { [BasePart]: CFrame } = {}

local function onTell(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	local seconds = instance:GetAttribute("TellSeconds")
	if type(seconds) ~= "number" or seconds <= 0 then
		return
	end
	local inner = Instance.new("Part")
	inner.Name = "TellFill"
	inner.Shape = Enum.PartType.Cylinder
	inner.Anchored = true
	inner.CanCollide = false
	inner.CanQuery = false
	inner.CanTouch = false
	inner.CastShadow = false
	inner.Material = Enum.Material.Neon
	inner.Color = instance.Color
	inner.Transparency = 0.3
	inner.Size = Vector3.new(instance.Size.X + 0.04, 0.2, 0.2)
	inner.CFrame = instance.CFrame
	inner.Parent = workspace
	TweenService:Create(inner, TweenInfo.new(seconds, Enum.EasingStyle.Linear), {
		Size = Vector3.new(instance.Size.X + 0.04, instance.Size.Y, instance.Size.Z),
	}):Play()
	instance.AncestryChanged:Connect(function()
		if not instance:IsDescendantOf(game) then
			inner:Destroy()
		end
	end)
	task.delay(seconds + 1, function()
		if inner.Parent then
			inner:Destroy()
		end
	end)
end

local function burst(at: Vector3, color: Color3)
	local p = Instance.new("Part")
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = Vector3.one
	p.Position = at
	p.Parent = workspace
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(0.5, 0)
	emitter.Lifetime = NumberRange.new(0.4, 0.7)
	emitter.Speed = NumberRange.new(8, 14)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rate = 0
	emitter.Parent = p
	emitter:Emit(24)
	task.delay(1, function()
		p:Destroy()
	end)
end

local function onGem(instance: Instance)
	if instance:IsA("BasePart") then
		gems[instance] = instance.CFrame
	end
end

local function onGemRemoved(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	local base = gems[instance]
	gems[instance] = nil
	local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if base and root and root:IsA("BasePart") and (root.Position - base.Position).Magnitude <= RANGE then
		burst(base.Position, instance.Color)
	end
end

function WildEliteFx.start()
	for _, instance in CollectionService:GetTagged("WildTell") do
		onTell(instance)
	end
	CollectionService:GetInstanceAddedSignal("WildTell"):Connect(onTell)

	for _, instance in CollectionService:GetTagged("WildLoot") do
		onGem(instance)
	end
	CollectionService:GetInstanceAddedSignal("WildLoot"):Connect(onGem)
	CollectionService:GetInstanceRemovedSignal("WildLoot"):Connect(onGemRemoved)

	RunService.RenderStepped:Connect(function()
		if next(gems) == nil then
			return
		end
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		local t = os.clock()
		for gem, base in gems do
			if gem.Parent and (base.Position - eye).Magnitude <= RANGE then
				local tilt = if gem:GetAttribute("NoTilt") == true -- gear loot drops (thread "Gauche 5")
					then CFrame.identity
					else CFrame.Angles(math.rad(45), 0, math.rad(45))
				gem.CFrame = CFrame.new(base.Position + Vector3.new(0, math.sin(t * BOB_SPEED) * BOB, 0))
					* CFrame.Angles(0, t * SPIN, 0)
					* tilt
			end
		end
	end)
end

return WildEliteFx
