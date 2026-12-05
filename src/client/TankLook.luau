--!strict
-- The Tank look sample (TankLookConfig): in the arena (the rims are HeroRim's now) a darker violet ambient, a light grade and a high-threshold bloom. Everything is created
-- on this client only; other players and the server never see it. Runs after ArenaLook each frame.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TankLookConfig = require(ReplicatedStorage.Shared.Config.TankLookConfig)
local RunView = require(script.Parent.RunView)

local Cfg = TankLookConfig
local localPlayer = Players.LocalPlayer

local TankLook = {}

local bloom: BloomEffect? = nil
local grade: ColorCorrectionEffect? = nil

local function isTank(): boolean
	local class = localPlayer:GetAttribute("Class")
	return type(class) == "string" and table.find(Cfg.Classes, class) ~= nil
end

local function ensurePost()
	if not (bloom and bloom.Parent) then
		local b = Instance.new("BloomEffect")
		b.Name = "TankBloom"
		b.Intensity = Cfg.Bloom.Intensity
		b.Size = Cfg.Bloom.Size
		b.Threshold = Cfg.Bloom.Threshold
		b.Enabled = false
		b.Parent = Lighting
		bloom = b
	end
	if not (grade and grade.Parent) then
		local g = Instance.new("ColorCorrectionEffect")
		g.Name = "TankGrade"
		g.Contrast = Cfg.Arena.Contrast
		g.Saturation = Cfg.Arena.Saturation
		g.Enabled = false
		g.Parent = Lighting
		grade = g
	end
end

local function inArena(): boolean
	return RunView.inRun() and ReplicatedStorage:GetAttribute("Arena_Dark") == true
end

function TankLook.start()
	if not Cfg.Enabled then
		return
	end
	-- after ArenaLook (RenderPriority.First), so the arena override wins over the room's own light
	RunService:BindToRenderStep("TankLook", Enum.RenderPriority.First.Value + 1, function()
		local on = isTank() and inArena()
		ensurePost()
		if bloom and bloom.Enabled ~= on then
			bloom.Enabled = on
		end
		if grade and grade.Enabled ~= on then
			grade.Enabled = on
		end
		if on then
			local a = Cfg.Arena
			Lighting.Ambient = a.Ambient
			Lighting.OutdoorAmbient = a.OutdoorAmbient
			Lighting.Brightness = a.Brightness
		end
	end)
end

return TankLook
