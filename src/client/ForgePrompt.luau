--!strict
-- Shows THIS player's next forge cost on the forge prompt (local text only; the server decides
-- every upgrade). Reads the Coins / ForgeLevel attributes the server sets on the player.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HubConfig = require(ReplicatedStorage.Shared.Config.HubConfig)

local ForgePrompt = {}

function ForgePrompt.start()
	local player = Players.LocalPlayer
	local costs = HubConfig.Forge.LevelCosts
	local prompt: ProximityPrompt? = nil

	local function refresh()
		if not prompt then
			return
		end
		local level = player:GetAttribute("ForgeLevel")
		local coins = player:GetAttribute("Coins")
		level = if type(level) == "number" then level else 0
		coins = if type(coins) == "number" then coins else 0
		if level >= #costs then
			prompt.ObjectText = `Forge (weapon level {level}, max)`
			prompt.ActionText = "Max level"
		else
			prompt.ObjectText = `Forge (weapon level {level})`
			prompt.ActionText = `Upgrade: {costs[level + 1]} coins (you have {coins})`
		end
	end

	task.spawn(function()
		local hub = workspace:WaitForChild("Hub", 30)
		local forge = hub and hub:WaitForChild("Forge", 10)
		local anvil = forge and forge:WaitForChild("Anvil", 10)
		local found = anvil and anvil:WaitForChild("ForgePrompt", 10)
		if found and found:IsA("ProximityPrompt") then
			prompt = found
			refresh()
		end
	end)
	player:GetAttributeChangedSignal("Coins"):Connect(refresh)
	player:GetAttributeChangedSignal("ForgeLevel"):Connect(refresh)
end

return ForgePrompt
