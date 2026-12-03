--!strict
-- The arena run's dark lighting, drawn only on the run players' own screens (audit 2.12 #1).
-- The server used to write it into the shared Lighting, which turned the whole server to midnight
-- and paused the open world's day/night. Now the server only sets ReplicatedStorage attributes
-- Arena_Dark / Arena_Room (ArenaService); this applies ArenaConfig.Lighting + the room's
-- RoomLookConfig look locally every frame (the server's clock keeps replicating underneath) and
-- puts the town light back when the run ends. ZoneLook stays hands-off meanwhile (RunView).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ArenaConfig = require(ReplicatedStorage.Shared.Config.ArenaConfig)
local RoomLookConfig = require(ReplicatedStorage.Shared.Config.RoomLookConfig)
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local RunView = require(script.Parent.RunView)

local ArenaLook = {}

local mist: Atmosphere? = nil
local hidden: { Instance } = {} -- the server's Atmospheres, taken out on this screen only
local disabledGrades: { ColorCorrectionEffect } = {}
local colorShiftBottom: Color3? = nil

local function wanted(): boolean
	return RunView.inRun() and ReplicatedStorage:GetAttribute("Arena_Dark") == true
end

local function enter()
	colorShiftBottom = Lighting.ColorShift_Bottom
	for _, child in Lighting:GetChildren() do
		if child:IsA("Atmosphere") then
			table.insert(hidden, child)
			child.Parent = nil
		elseif child:IsA("ColorCorrectionEffect") and child.Name == "TownGrade" and child.Enabled then
			table.insert(disabledGrades, child)
			child.Enabled = false
		end
	end
	local settings = ArenaConfig.Lighting
	local a = Instance.new("Atmosphere")
	a.Name = "ArenaMist"
	a.Density = settings.AtmosphereDensity
	a.Color = settings.AtmosphereColor
	a.Parent = Lighting
	mist = a
end

local function leave()
	if mist then
		mist:Destroy()
		mist = nil
	end
	for _, atmosphere in hidden do
		pcall(function() -- the server may have removed it meanwhile
			atmosphere.Parent = Lighting
		end)
	end
	table.clear(hidden)
	for _, grade in disabledGrades do
		grade.Enabled = true
	end
	table.clear(disabledGrades)
	-- the server's own town light (TownService.applyLook); ZoneLook re-reads it after
	local L = TownConfig.Lighting
	Lighting.Brightness = L.Brightness
	Lighting.Ambient = L.Ambient
	Lighting.OutdoorAmbient = L.OutdoorAmbient
	Lighting.ColorShift_Top = L.ColorShift_Top
	Lighting.ExposureCompensation = L.ExposureCompensation
	Lighting.FogColor = L.FogColor
	Lighting.FogStart = L.FogStart
	Lighting.FogEnd = L.FogEnd
	-- the open world's clock right away: the server's ticking clock would overwrite our midnight on its
	-- next change anyway, but this does not wait for it (and holds when the clock is pinned in Studio)
	Lighting.ClockTime = TownClock.clockTime(workspace:GetServerTimeNow())
	if colorShiftBottom then
		Lighting.ColorShift_Bottom = colorShiftBottom
	end
end

-- ArenaConfig's dark base, then the room's own look (same numbers ArenaService used to write).
local function draw()
	local settings = ArenaConfig.Lighting
	Lighting.ClockTime = settings.ClockTime
	Lighting.FogStart = settings.FogStart
	local room = ReplicatedStorage:GetAttribute("Arena_Room")
	local look = if type(room) == "number" then RoomLookConfig.Rooms[room] else nil
	if not look then
		Lighting.Brightness = settings.Brightness
		Lighting.Ambient = settings.Ambient
		Lighting.OutdoorAmbient = settings.OutdoorAmbient
		Lighting.FogColor = settings.FogColor
		Lighting.FogEnd = settings.FogEnd
		return
	end
	local l = look.Lighting
	local moon = RoomLookConfig.Moon
	Lighting.Brightness = moon.Brightness * l.MoonScale -- the moon key (ClockTime 0)
	Lighting.ColorShift_Top = moon.ColorShiftTop
	Lighting.ColorShift_Bottom = moon.ColorShiftBottom
	Lighting.ExposureCompensation = l.Exposure or moon.ExposureCompensation
	Lighting.Ambient = l.Ambient
	Lighting.OutdoorAmbient = l.OutdoorAmbient
	Lighting.FogColor = l.FogColor
	Lighting.FogEnd = math.max(l.FogEnd, RoomLookConfig.FogEndMin)
	local a = mist
	if a then
		a.Density = l.AtmosphereDensity
		a.Color = l.AtmosphereColor
		a.Haze = l.Horizon.Haze
		a.Glare = l.Horizon.Glare
		a.Decay = l.Horizon.Decay
		a.Offset = l.Horizon.Offset
	end
end

function ArenaLook.start()
	RunService:BindToRenderStep("ArenaLook", Enum.RenderPriority.First.Value, function()
		local want = wanted()
		if want and not mist then
			enter()
		elseif not want and mist then
			leave()
		end
		if mist then
			-- every frame: the server's replicated clock / any server Atmosphere would win otherwise
			for _, child in Lighting:GetChildren() do
				if child:IsA("Atmosphere") and child ~= mist then
					table.insert(hidden, child)
					child.Parent = nil
				end
			end
			draw()
		end
	end)
end

return ArenaLook
