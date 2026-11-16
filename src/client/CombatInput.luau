--!strict
-- Placeholder test input: sends INTENTS only (action id, unit aim, chosen lock-on target, start/stop).
-- The server times, validates and decides everything. Real controls are an open design question;
-- the bindings live in CombatConfig.Client.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Net = require(ReplicatedStorage.Shared.Net)

local ClientConfig = CombatConfig.Client
local localPlayer = Players.LocalPlayer

local CombatInput = {}

local function aim(): Vector3?
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.LookVector else nil
end

local function ownRoot(): BasePart?
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

-- Nearest other combatant within `range` that matches `accept`, roughly in front of the camera.
local function pickTarget(range: number, needFacing: boolean, accept: (Model) -> boolean): Model?
	local root = ownRoot()
	local look = aim()
	if not root or not look then
		return nil
	end
	local best: Model? = nil
	local bestDistance = range
	for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
		if instance:IsA("Model") and instance ~= localPlayer.Character and accept(instance) then
			local offset = instance:GetPivot().Position - root.Position
			local distance = offset.Magnitude
			local facing = distance < 0.01 or offset.Unit:Dot(look) >= ClientConfig.LockOnMinFacingDot
			if distance <= bestDistance and (facing or not needFacing) then
				best, bestDistance = instance, distance
			end
		end
	end
	return best
end

local function isAlive(model: Model): boolean
	local state = model:GetAttribute(CombatConfig.ActionStateAttribute)
	return state ~= "Dead" and state ~= "Downed"
end

local function isDowned(model: Model): boolean
	return model:GetAttribute(CombatConfig.ActionStateAttribute) == "Downed"
end

function CombatInput.start()
	local attackRequest = Net.getEvent("AttackRequest")
	local chargeRequest = Net.getEvent("ChargeRequest")
	local guardRequest = Net.getEvent("GuardRequest")
	local reviveRequest = Net.getEvent("ReviveRequest")

	local bindings: { [Enum.KeyCode]: { Action: string, Mode: string } } = {}
	for _, binding in ClientConfig.TestBindings do
		bindings[binding.Key] = { Action = binding.Action, Mode = binding.Mode }
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		local direction = aim()
		if not direction then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			attackRequest:FireServer(ClientConfig.TestMouseAction, direction)
			return
		end
		if input.KeyCode == ClientConfig.GuardKey then
			guardRequest:FireServer("Start")
			return
		end
		if input.KeyCode == ClientConfig.ReviveKey then
			local target = pickTarget(CombatConfig.Downed.ReviveRange, false, isDowned)
			if target then
				reviveRequest:FireServer("Start", target)
			end
			return
		end
		local binding = bindings[input.KeyCode]
		if not binding then
			return
		end
		if binding.Mode == "Charge" then
			chargeRequest:FireServer("Start", binding.Action, direction)
		elseif binding.Mode == "LockOn" then
			local action = CombatConfig.Actions[binding.Action]
			local target = pickTarget(action.Range, true, isAlive)
			attackRequest:FireServer(binding.Action, direction, target)
		else
			attackRequest:FireServer(binding.Action, direction)
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == ClientConfig.GuardKey then
			guardRequest:FireServer("Stop")
		elseif input.KeyCode == ClientConfig.ReviveKey then
			reviveRequest:FireServer("Stop")
		else
			local binding = bindings[input.KeyCode]
			local direction = aim()
			if binding and binding.Mode == "Charge" and direction then
				chargeRequest:FireServer("Release", direction)
			end
		end
	end)
end

return CombatInput
