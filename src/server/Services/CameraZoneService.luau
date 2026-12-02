--!strict
-- Camera vs trees / walls by zone (Asta 6, phone test 2.12). Chopping a tree, the camera got pulled
-- in next to the trunk and the hero vanished behind it. Out in the open world, obstacles between
-- you and the camera fade (Invisicam); in town and the arena the camera zooms in front of walls.
-- Player.DevCameraOcclusionMode only works when the server sets it (a LocalScript can't).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)

local CameraZoneService = {}

local function apply(player: Player)
	local zone = player:GetAttribute("Zone")
	local outside = zone ~= "Town" and WorldZones.isOverworld(zone)
	local mode = if outside then CameraConfig.OverworldOcclusion else CameraConfig.TownOcclusion
	if player.DevCameraOcclusionMode ~= mode then
		player.DevCameraOcclusionMode = mode
	end
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("Zone"):Connect(function()
		apply(player)
	end)
	apply(player)
end

function CameraZoneService.start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return CameraZoneService
