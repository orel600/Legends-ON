--!strict
-- Placeholder test input: sends an attack INTENT (action id + unit aim). The server decides everything.
-- Real controls are an open design question; keys live in CombatConfig.Client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Net = require(ReplicatedStorage.Shared.Net)

local ClientConfig = CombatConfig.Client

local CombatInput = {}

function CombatInput.start()
	local attackRequest = Net.getEvent("AttackRequest")
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		local pressed = table.find(ClientConfig.TestAttackKeys, input.KeyCode) ~= nil
			or table.find(ClientConfig.TestAttackInputTypes, input.UserInputType) ~= nil
		local camera = workspace.CurrentCamera
		if pressed and camera then
			attackRequest:FireServer(ClientConfig.TestActionId, camera.CFrame.LookVector)
		end
	end)
end

return CombatInput
