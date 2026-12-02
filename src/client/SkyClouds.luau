--!strict
-- Sky clouds (client only, cosmetic; WorldSceneryConfig.Clouds, Noelle 5): Roblox dynamic clouds with
-- a mood per area - white fair-weather clouds over the meadow and town, a heavy pale sky over
-- Frostfang Peaks, dark smoky clouds over the Ember Wastes. The look blends slowly when the player's
-- Zone attribute changes. Hidden outside the open world (stage runs own their sky).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WorldSceneryConfig = require(ReplicatedStorage.Shared.Config.WorldSceneryConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)

local Cfg = WorldSceneryConfig.Clouds
local localPlayer = Players.LocalPlayer

local SkyClouds = {}

function SkyClouds.start()
	local terrain = workspace.Terrain
	local clouds = terrain:FindFirstChildOfClass("Clouds")
	if not clouds then
		local made = Instance.new("Clouds")
		made.Parent = terrain
		clouds = made
	end
	local c = clouds :: Clouds
	local cover, density, color = Cfg.Default.Cover, Cfg.Default.Density, Cfg.Default.Color
	c.Cover, c.Density, c.Color = cover, density, color
	local checkIn = 0
	local goal = Cfg.Default
	RunService.Heartbeat:Connect(function(dt: number)
		checkIn -= dt
		if checkIn <= 0 then
			checkIn = 0.25
			local zone = localPlayer:GetAttribute("Zone")
			local on = WorldZones.isOverworld(zone)
			if c.Enabled ~= on then
				c.Enabled = on
			end
			goal = if type(zone) == "string" and Cfg.Zones[zone] then Cfg.Zones[zone] else Cfg.Default
		end
		if not c.Enabled then
			return
		end
		local t = math.min(dt / Cfg.BlendSeconds, 1)
		if math.abs(cover - goal.Cover) + math.abs(density - goal.Density) < 0.002 and color == goal.Color then
			return
		end
		cover += (goal.Cover - cover) * t * 3
		density += (goal.Density - density) * t * 3
		color = color:Lerp(goal.Color, math.min(t * 3, 1))
		if math.abs(cover - goal.Cover) < 0.002 then
			cover = goal.Cover
		end
		if math.abs(density - goal.Density) < 0.002 then
			density = goal.Density
		end
		local dc = color :: Color3
		if math.abs(dc.R - goal.Color.R) + math.abs(dc.G - goal.Color.G) + math.abs(dc.B - goal.Color.B) < 0.004 then
			color = goal.Color
		end
		c.Cover, c.Density, c.Color = cover, density, color
	end)
end

return SkyClouds
