--!strict
-- The tank's punches (it fights with its fists; the maces stay crossed on its back): every punch
-- throws a shockwave ring off the striking fist, so a punch reads even on air (Asta 2.12: no effect).
-- Client only, every client, purely visual, driven by AttackStarted. Outside Orel's arena only.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local HeroPose = require(script.Parent.HeroPose)
local Net = require(ReplicatedStorage.Shared.Net)
local SkillSlots = require(ReplicatedStorage.Shared.Combat.SkillSlots)

local FistFX = {}

local PATTERN = "^TankCombo(%d+)$"
local COLOR = Color3.fromRGB(255, 120, 30) -- warm orange (one colour: mixed white/yellow read as a dashed hoop)
local HOT = Color3.fromRGB(255, 235, 190) -- white-hot
local RING_SEGMENTS = 20
local RING_FROM, RING_TO = 1, 4.6 -- studs across
local RING_SECONDS = 0.2
local AHEAD = 1.6 -- studs in front of the fist
local SPARKS = "rbxasset://textures/particles/sparkles_main.dds"

-- A hollow shockwave ring (Asta 2.12: a Cylinder part read as a filled pale oval): RING_SEGMENTS
-- short neon bars on a circle around the punch axis, growing and fading, plus a white-hot flash
-- at the fist and warm sparks along the punch.
local function ring(at: CFrame)
	local bars: { Part } = {}
	for _ = 1, RING_SEGMENTS do
		local bar = Instance.new("Part")
		bar.Name = "PunchWave"
		bar.Material = Enum.Material.Neon
		bar.Color = COLOR
		bar.Anchored = true
		bar.CanCollide = false
		bar.CanQuery = false
		bar.CanTouch = false
		bar.CastShadow = false
		bar.Parent = workspace
		table.insert(bars, bar)
	end
	local flash = Instance.new("Part")
	flash.Name = "PunchFlash"
	flash.Shape = Enum.PartType.Ball
	flash.Material = Enum.Material.Neon
	flash.Color = HOT
	flash.Size = Vector3.one * 0.6
	flash.CFrame = at * CFrame.new(-0.6, 0, 0)
	flash.Anchored = true
	flash.CanCollide = false
	flash.CanQuery = false
	flash.CanTouch = false
	flash.CastShadow = false
	flash.Parent = workspace
	local holder = Instance.new("Attachment")
	holder.Parent = flash
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARKS
	e.Color = ColorSequence.new(HOT, COLOR)
	e.LightEmission = 1
	e.Rate = 0
	e.Speed = NumberRange.new(8, 16)
	e.SpreadAngle = Vector2.new(35, 35)
	e.EmissionDirection = Enum.NormalId.Right -- along the punch
	e.Lifetime = NumberRange.new(0.15, 0.3)
	e.Size = NumberSequence.new(0.35, 0)
	e.Drag = 6
	e.Parent = holder
	e:Emit(12)
	TweenService:Create(flash, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * 1.4,
		Transparency = 1,
	}):Play()
	Debris:AddItem(flash, 0.5)
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local t = math.clamp((os.clock() - started) / RING_SECONDS, 0, 1)
		local ease = 1 - (1 - t) * (1 - t) -- quad out
		local radius = (RING_FROM + (RING_TO - RING_FROM) * ease) / 2
		local centre = at * CFrame.new(1.2 * ease, 0, 0)
		local length = 2 * math.pi * radius / RING_SEGMENTS * 1.15 -- overlap: one closed ring, no dashes
		for i, bar in bars do
			local angle = (i / RING_SEGMENTS) * math.pi * 2
			bar.Size = Vector3.new(0.14, 0.3 * (1 - 0.5 * t), length) -- X along the punch, Z along the ring
			bar.CFrame = centre * CFrame.Angles(angle, 0, 0) * CFrame.new(0, radius, 0)
			bar.Transparency = 0.05 + 0.95 * t
		end
		if t >= 1 then
			connection:Disconnect()
			for _, bar in bars do
				bar:Destroy()
			end
		end
	end)
end

local function onAttack(attacker: Model, actionId: string)
	local step = tonumber(string.match(actionId, PATTERN))
	if not step or not Players:GetPlayerFromCharacter(attacker) then
		return
	end
	local action = Actions.get(actionId)
	local root = attacker:FindFirstChild("HumanoidRootPart")
	if not action or not root or not root:IsA("BasePart") or SkillSlots.inArena(root.Position) then
		return
	end
	if not HeroPose.drives(attacker, actionId) then
		return -- a rigged tank: its clip moves other hands than the hidden R15 ones
	end
	-- odd steps punch with the right fist, even steps with the left (HeroPose mirrors them)
	local handName = if step % 2 == 0 then "LeftHand" else "RightHand"
	task.delay(action.Windup + HeroPose.midStrikeDelay(attacker, actionId) * 1.6, function()
		local hand = attacker:FindFirstChild(handName)
		if not hand or not hand:IsA("BasePart") or not root.Parent then
			return
		end
		local look = root.CFrame.LookVector
		local forward = Vector3.new(look.X, 0, look.Z).Unit
		local at = hand.Position + forward * AHEAD
		-- the cylinder's X axis along the punch
		ring(CFrame.lookAt(at, at + forward) * CFrame.Angles(0, math.rad(90), 0))
	end)
end

function FistFX.start()
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if kind ~= "AttackStarted" or type(payload) ~= "table" then
			return
		end
		local attacker, actionId = payload.attacker, payload.actionId
		if typeof(attacker) == "Instance" and attacker:IsA("Model") and type(actionId) == "string" then
			onAttack(attacker, actionId)
		end
	end)
end

return FistFX
