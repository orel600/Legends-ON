--!strict
-- Client entry point. The client only sends intents and shows results; the server decides.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local ok, serverTime = pcall(function(): any
	return Net.getFunction("Ping"):InvokeServer()
end)

if ok and type(serverTime) == "number" then
	print(`Connected to server (server time {string.format("%.2f", serverTime)})`)
else
	warn(`Ping to server failed: {serverTime}`)
end
