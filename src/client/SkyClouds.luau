--!strict
-- Sky clouds (client only, cosmetic; WorldSceneryConfig.Clouds, Noelle 5): Roblox dynamic clouds with
-- a mood per area - white fair-weather clouds over the meadow and town, a heavy pale sky over
-- Frostfang Peaks, dark smoky clouds over the Ember Wastes. The look blends slowly when the player's
-- Zone attribute changes. Hidden outside the open world (stage runs own their sky).
-- Also darkens the horizon hills and peaks (WorldScenery) by night, locally (WorldSceneryConfig.HorizonNight).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WorldSceneryConfig = require(ReplicatedStorage.Shared.Config.WorldSceneryConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local TownClock = require(ReplicatedStorage.Shared.TownClock)

local Cfg = WorldSceneryConfig.Clouds
local localPlayer = Players.LocalPlayer

local SkyClouds = {}

-- Horizon night tint: each part's day colour, remembered once; glowing (Neon) craters stay as they are.
local Night = WorldSceneryConfig.HorizonNight
local dayColor: { [BasePart]: Color3 } = {}
local lastNight = -1

local function tintHorizon()
	local folder = workspace:FindFirstChild(WorldSceneryConfig.FolderName)
	local horizon = folder and folder:FindFirstChild("Horizon")
	if not horizon then
		return
	end
	if next(dayColor) == nil then
		for _, inst in horizon:GetDescendants() do
			if inst:IsA("BasePart") and inst.Material ~= Enum.Material.Neon then
				dayColor[inst] = inst.Color
			end
		end
	end
	local night = TownClock.nightAmount(Lighting.ClockTime)
	if math.abs(night - lastNight) < 0.02 then
		return
	end
	lastNight = night
	local t = night * Night.NightShare
	for p, color in dayColor do
		p.Color = color:Lerp(Night.NightColor, t)
	end
end

-- Night sky per area (WorldSceneryConfig.SkyLook): star count switches, moon and sun sizes glide.
local Look = WorldSceneryConfig.SkyLook
local sky: Sky? = nil
local moon, sun = 0, 0
local orig = { Stars = 3000, Moon = 11, Sun = 21 } -- the place's own sky, given back outside the open world

local function skyStep(zone: any, t: number, on: boolean)
	if sky == nil or sky.Parent ~= Lighting then
		local found = Lighting:FindFirstChildOfClass("Sky")
		if not found then
			local made = Instance.new("Sky") -- default textures; only the stars and sizes are ours
			made.Name = "WorldSky"
			made.Parent = Lighting
			found = made
		end
		sky = found
		orig = { Stars = found.StarCount, Moon = found.MoonAngularSize, Sun = found.SunAngularSize }
		moon, sun = found.MoonAngularSize, found.SunAngularSize
	end
	local s = sky :: Sky
	local goal = if not on
		then orig
		elseif type(zone) == "string" and Look.Zones[zone] then Look.Zones[zone]
		else Look.Default
	if s.StarCount ~= goal.Stars then
		s.StarCount = goal.Stars
	end
	if not on then
		t = 1 -- stage runs and the arena get their own sky back at once
	end
	if math.abs(moon - goal.Moon) + math.abs(sun - goal.Sun) > 0.05 then
		moon += (goal.Moon - moon) * t
		sun += (goal.Sun - sun) * t
		s.MoonAngularSize, s.SunAngularSize = moon, sun
	elseif s.MoonAngularSize ~= goal.Moon or s.SunAngularSize ~= goal.Sun then
		moon, sun = goal.Moon, goal.Sun
		s.MoonAngularSize, s.SunAngularSize = moon, sun
	end
end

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
	local tintIn = 0
	local goal: WorldSceneryConfig.CloudLook = Cfg.Default
	RunService.Heartbeat:Connect(function(dt: number)
		tintIn -= dt
		if tintIn <= 0 then
			tintIn = Night.CheckSeconds
			tintHorizon()
		end
		checkIn -= dt
		if checkIn <= 0 then
			checkIn = 0.25
			local zone = localPlayer:GetAttribute("Zone")
			local on = WorldZones.isOverworld(zone)
			if c.Enabled ~= on then
				c.Enabled = on
				if not on then
					-- Studio 2.12: the arena showed the open world's cover; clear it (it fades back in later)
					cover, density = 0, 0
					c.Cover, c.Density = 0, 0
				end
			end
			local look: WorldSceneryConfig.CloudLook = if type(zone) == "string" and Cfg.Zones[zone]
				then Cfg.Zones[zone]
				else Cfg.Default
			local nightLook = look.Night
			if nightLook then
				-- rounded, so the goal only moves in small steps as the night deepens
				local n = math.floor(TownClock.nightAmount(Lighting.ClockTime) * 20 + 0.5) / 20
				goal = {
					Cover = look.Cover + (nightLook.Cover - look.Cover) * n,
					Density = look.Density + (nightLook.Density - look.Density) * n,
					Color = look.Color,
				}
			else
				goal = look
			end
			skyStep(zone, 0.25, on)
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
