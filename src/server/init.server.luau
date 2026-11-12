local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Hello = require(ReplicatedStorage.Shared.Hello)

print("Hello world, from server!")
Hello()

Players.PlayerAdded:Connect(function(player: Player)
	print(`{player.Name} joined the game`)
end)
