--!strict
-- The Tank look sample (TankLookConfig): purple + red rim SpotLights behind the LOCAL Tank hero, and in
-- the arena a darker violet ambient, a light grade and a high-threshold bloom. Everything is created
-- on this client only; other players and the server never see it. Runs after ArenaLook each frame.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local TankLookConfig = require(ReplicatedStorage.Shared.Config.TankLookConfig)
local RunView = require(script.Parent.RunView)

local Cfg = TankLookConfig
local localPlayer = Players.LocalPlayer

local TankLook = {}

local RIM_NAME = "TankRim"

local bloom: BloomEffect? = nil
local grade: ColorCorrectionEffect? = nil

local function isTank(): boolean
	local class = localPlayer:GetAttribute("Class")
	return type(class) == "string" and table.find(Cfg.Classes, class) ~= nil
end

local function lowGraphics(): boolean
	local ok, level = pcall(function(): number
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	if not ok or type(level) ~= "number" then
		return false
	end
	if level >= 1 and level <= Cfg.Rims.LowQuality then
		return true
	end
	-- a touch-only device keeps the red rim at a chosen level 4+ (Orel wants the page look); on
	-- Automatic (0) it drops it
	return level == 0 and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function clearRims(root: Instance)
	for _, child in root:GetChildren() do
		if child.Name == RIM_NAME then
			child:Destroy()
		end
	end
end

local function addRim(root: BasePart, look: { Color: Color3, Brightness: number, Side: number })
	local r = Cfg.Rims
	local at = Vector3.new(r.Side * look.Side, r.Up, r.Back)
	local attachment = Instance.new("Attachment")
	attachment.Name = RIM_NAME
	attachment.CFrame = CFrame.lookAt(at, Vector3.new(0, r.AimUp, 0))
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Color = look.Color
	light.Brightness = look.Brightness
	light.Range = r.Range
	light.Angle = r.Angle
	light.Shadows = false
	light.Parent = attachment
	attachment.Parent = root
end

local function refreshRims()
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	clearRims(root)
	if not (Cfg.Enabled and isTank()) then
		return
	end
	addRim(root, Cfg.Rims.Purple)
	if not lowGraphics() then
		addRim(root, Cfg.Rims.Red)
	end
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
	localPlayer.CharacterAdded:Connect(function(character: Model)
		character:WaitForChild("HumanoidRootPart", 10)
		refreshRims()
	end)
	localPlayer:GetAttributeChangedSignal("Class"):Connect(refreshRims)
	task.spawn(refreshRims)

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
