--!strict
-- Client entry point. The client only sends intents and shows results; the server decides.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local CameraOptions = require(script.CameraOptions)
local CombatInput = require(script.CombatInput)
local CombatFeedback = require(script.CombatFeedback)
local HealthBars = require(script.HealthBars)

-- Camera needs nothing from the server, so it starts first.
CameraOptions.start()

local ok, serverTime = pcall(function(): any
	return Net.getFunction("Ping"):InvokeServer()
end)

if ok and type(serverTime) == "number" then
	print(`Connected to server (server time {string.format("%.2f", serverTime)})`)
else
	warn(`Ping to server failed: {serverTime}`)
end

-- Ping returning means the server published its remotes, so these find them right away.
HealthBars.start()
CombatFeedback.start()
CombatInput.start()
