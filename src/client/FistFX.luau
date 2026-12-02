--!strict
-- The tank's punches (it fights with its fists; the maces stay crossed on its back): every punch
-- throws a shockwave ring off the striking fist, so a punch reads even on air (Asta 2.12: no effect).
-- Client only, every client, purely visual, driven by AttackStarted. Outside Orel's arena only.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local HeroPose = require(script.Parent.HeroPose)
local Net = require(ReplicatedStorage.Shared.Net)
local SkillSlots = require(ReplicatedStorage.Shared.Combat.SkillSlots)

local FistFX = {}

local PATTERN = "^TankCombo(%d+)$"
local COLOR = Color3.fromRGB(255, 214, 150)
local RING_FROM, RING_TO = 0.8, 4.2 -- studs across
local RING_SECONDS = 0.2
local AHEAD = 1.6 -- studs in front of the fist
local SPARKS = "rbxasset://textures/particles/sparkles_main.dds"

local function ring(at: CFrame)
	local part = Instance.new("Part")
	part.Name = "PunchWave"
	part.Shape = Enum.PartType.Cylinder -- its axis (X) points along the punch
	part.Size = Vector3.new(0.15, RING_FROM, RING_FROM)
	part.CFrame = at
	part.Material = Enum.Material.Neon
	part.Color = COLOR
	part.Transparency = 0.15
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = workspace
	local holder = Instance.new("Attachment")
	holder.Parent = part
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARKS
	e.Color = ColorSequence.new(Color3.new(1, 1, 1), COLOR)
	e.LightEmission = 1
	e.Rate = 0
	e.Speed = NumberRange.new(8, 16)
	e.SpreadAngle = Vector2.new(35, 35)
	e.EmissionDirection = Enum.NormalId.Right -- along the punch
	e.Lifetime = NumberRange.new(0.15, 0.3)
	e.Size = NumberSequence.new(0.35, 0)
	e.Drag = 6
	e.Parent = holder
	e:Emit(10)
	TweenService:Create(part, TweenInfo.new(RING_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.05, RING_TO, RING_TO),
		Transparency = 1,
		CFrame = at * CFrame.new(1.2, 0, 0),
	}):Play()
	Debris:AddItem(part, 0.5)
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
