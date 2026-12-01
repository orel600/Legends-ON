--!strict
-- Attack / charge / guard arm poses for plain R15 characters (no rigged visual, so no AnimationConfig
-- clips): without it a class's attacks show no movement at all. Every client, purely visual.
-- Driven by the server's AttackStarted events and the replicated ActionState. Each frame (after the
-- Animator) it overrides the shoulder joint's Transform while a pose is active; at rest it leaves the
-- joint to the stock animations. Works for Motor6D and AnimationConstraint shoulders (both have
-- Transform; attachment / C0 edits do not move an AnimationConstraint joint). Config: R15PoseConfig.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local R15PoseConfig = require(ReplicatedStorage.Shared.Config.R15PoseConfig)

local R15AttackPose = {}

-- One arm's pose: eases from `from` to `to` (degrees, nil = rest) over [startAt, endAt].
type ArmPose = { from: Vector3, to: Vector3?, startAt: number, endAt: number }
type Posed = { token: number, arms: { [string]: ArmPose } }

local posed: { [Model]: Posed } = {}

local function rigged(character: Model): boolean
	local visual = character:FindFirstChild(ModelSwapConfig.VisualName)
	return visual ~= nil and visual:GetAttribute(ModelSwapConfig.RiggedAttribute) == true
end

local function shoulder(character: Model, side: string): (Motor6D | AnimationConstraint)?
	local arm = character:FindFirstChild(side .. "UpperArm")
	local joint = if arm then arm:FindFirstChild(side .. "Shoulder") else nil
	if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
		return joint
	end
	return nil
end

local function poseFor(character: Model): R15PoseConfig.KitPose?
	local kit = character:GetAttribute("Kit")
	if type(kit) ~= "string" or rigged(character) then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return nil
	end
	return R15PoseConfig.Kits[kit]
end

local function ease(t: number): number
	return 1 - (1 - t) * (1 - t) -- quad out
end

-- The arm's angles right now (degrees), Vector3.zero = rest.
local function current(pose: ArmPose?, now: number): Vector3
	if not pose then
		return Vector3.zero
	end
	local target = pose.to or Vector3.zero
	local span = pose.endAt - pose.startAt
	local t = if span <= 0 then 1 else math.clamp((now - pose.startAt) / span, 0, 1)
	return pose.from:Lerp(target, ease(t))
end

local function state(character: Model): Posed
	local entry = posed[character]
	if not entry then
		entry = { token = 0, arms = {} }
		posed[character] = entry
	end
	return entry
end

-- Moves `arms` toward `angles` (nil = rest) over `seconds`, from wherever they are now.
local function moveArms(character: Model, arms: { string }, angles: Vector3?, seconds: number)
	local entry = state(character)
	local now = os.clock()
	for _, side in arms do
		entry.arms[side] = {
			from = current(entry.arms[side], now),
			to = angles,
			startAt = now,
			endAt = now + math.max(seconds, R15PoseConfig.MinPhaseSeconds),
		}
	end
end

local function nextToken(character: Model): number
	local entry = state(character)
	entry.token += 1
	return entry.token
end

local function onAttack(character: Model, actionId: string)
	local pose = poseFor(character)
	local action = Actions.get(actionId)
	if not pose or not action then
		return
	end
	local kit = Kits.get(character:GetAttribute("Kit") :: string)
	if kit and kit.Bindings.Escape == actionId then
		return -- dashes / blinks move the body, not the arms
	end
	local token = nextToken(character)
	moveArms(character, pose.Arms, pose.Windup, action.Windup)
	task.delay(action.Windup, function()
		if state(character).token ~= token then
			return
		end
		moveArms(character, pose.Arms, pose.Strike, action.Active)
		task.delay(action.Active, function()
			if state(character).token ~= token then
				return
			end
			moveArms(character, pose.Arms, nil, action.Recovery)
		end)
	end)
end

local function onState(character: Model)
	local pose = poseFor(character)
	if not pose then
		return
	end
	local actionState = character:GetAttribute(CombatConfig.ActionStateAttribute)
	if actionState == "Charging" then
		nextToken(character)
		moveArms(character, pose.Arms, pose.Windup, R15PoseConfig.ReturnSeconds)
	elseif actionState == "Guarding" then
		nextToken(character)
		moveArms(character, { "Right", "Left" }, R15PoseConfig.Guard, R15PoseConfig.ReturnSeconds)
	elseif actionState == "Idle" then
		nextToken(character)
		local held = {}
		for side in state(character).arms do
			table.insert(held, side)
		end
		moveArms(character, held, nil, R15PoseConfig.ReturnSeconds)
	end
end

-- After the Animator wrote this frame's Transforms: replace the posed shoulders'.
local function step()
	local now = os.clock()
	for character, entry in posed do
		if character.Parent == nil then
			posed[character] = nil
			continue
		end
		for side, pose in entry.arms do
			local angles = current(pose, now)
			if pose.to == nil and now >= pose.endAt then
				entry.arms[side] = nil -- back at rest: the stock animation has the arm again
				continue
			end
			local joint = shoulder(character, side)
			if joint then
				joint.Transform = CFrame.Angles(math.rad(angles.X), math.rad(angles.Y), math.rad(angles.Z))
			end
		end
	end
end

local function watch(character: Model)
	character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
		onState(character)
	end)
end

function R15AttackPose.start()
	if not R15PoseConfig.Enabled then
		return
	end
	local function onPlayer(player: Player)
		if player.Character then
			watch(player.Character)
		end
		player.CharacterAdded:Connect(watch)
	end
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	RunService.Stepped:Connect(step)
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

return R15AttackPose
