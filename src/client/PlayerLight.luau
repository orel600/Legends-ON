--!strict
-- A soft light on the LOCAL player's character only (QUINN Stage 1: night readability). Created by
-- this client, so nobody else sees it and the server never knows. Ambient is unchanged.
-- Numbers: ArenaConfig.Readability.PlayerLight.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaConfig = require(ReplicatedStorage.Shared.Config.ArenaConfig)

local PlayerLight = {}

local function attach(character: Model)
	local look = ArenaConfig.Readability.PlayerLight
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root or not root:IsA("BasePart") or root:FindFirstChild("PlayerLight") then
		return
	end
	local light = Instance.new("PointLight")
	light.Name = "PlayerLight"
	light.Range = look.Range
	light.Brightness = look.Brightness
	light.Color = look.Color
	light.Shadows = look.Shadows
	light.Parent = root
end

function PlayerLight.start()
	if not ArenaConfig.Readability.PlayerLight.Enabled then
		return
	end
	local player = Players.LocalPlayer
	if player.Character then
		task.spawn(attach, player.Character)
	end
	player.CharacterAdded:Connect(attach)
end

return PlayerLight
