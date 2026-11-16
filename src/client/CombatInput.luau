--!strict
-- Placeholder test input: sends INTENTS only (action id, unit aim, chosen lock-on target, start/stop).
-- The server times, validates and decides everything. Real controls are an open design question;
-- the bindings live in CombatConfig.Client.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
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

-- The kit the server gave this character (read from its Kit attribute), or nil.
local function currentKit(): CombatConfig.KitDef?
	local character = localPlayer.Character
	local name = if character then character:GetAttribute("Kit") else nil
	return if type(name) == "string" then Kits.get(name) else nil
end

local function ownState(): string?
	local character = localPlayer.Character
	local state = if character then character:GetAttribute(CombatConfig.ActionStateAttribute) else nil
	return if type(state) == "string" then state else nil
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
		local kit = currentKit()
		local keys = ClientConfig.KitKeys
		if kit then
			local bindings = kit.Bindings
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == keys.Basic then
				attackRequest:FireServer(bindings.Basic, direction)
				return
			elseif input.KeyCode == keys.Charge then
				chargeRequest:FireServer("Start", bindings.Charge, direction)
				return
			elseif input.KeyCode == keys.Special then
				if bindings.Throw and ownState() == "Grabbing" then
					attackRequest:FireServer(bindings.Throw, direction)
				else
					local action = Actions.get(bindings.Special)
					local target = if action and action.LockOn then pickTarget(action.Range, true, isAlive) else nil
					attackRequest:FireServer(bindings.Special, direction, target)
				end
				return
			elseif bindings.Escape and input.KeyCode == keys.Escape then
				-- Escape: the server uses its own facing for "Back"; "AnyDirection" goes where you move.
				local character = localPlayer.Character
				local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
				local move = if humanoid then humanoid.MoveDirection else Vector3.zero
				local escapeAim = if move.Magnitude > 0.1 then move.Unit else direction
				attackRequest:FireServer(bindings.Escape, escapeAim)
				return
			end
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
			local action = Actions.get(binding.Action)
			local target = if action then pickTarget(action.Range, true, isAlive) else nil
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
			local direction = aim()
			if not direction then
				return
			end
			if currentKit() and input.KeyCode == ClientConfig.KitKeys.Charge then
				chargeRequest:FireServer("Release", direction)
				return
			end
			local binding = bindings[input.KeyCode]
			if binding and binding.Mode == "Charge" then
				chargeRequest:FireServer("Release", direction)
			end
		end
	end)
end

return CombatInput
