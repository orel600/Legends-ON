--!strict
-- Rim SpotLights behind the LOCAL hero, by class (HeroRimConfig.ByClass). Client only: created on this
-- client for its own character, rebuilt on respawn and on a class change.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Bench = require(ReplicatedStorage.Shared.Config.BenchmarkLookConfig)
local Cfg = require(ReplicatedStorage.Shared.Config.HeroRimConfig)
local RunView = require(script.Parent.RunView)

local localPlayer = Players.LocalPlayer

local HeroRim = {}

local RIM_NAME = "HeroRim"

local function lowGraphics(): boolean
	local ok, level = pcall(function(): number
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	if not ok or type(level) ~= "number" then
		return false
	end
	if level >= 1 and level <= Cfg.LowQuality then
		return true
	end
	-- a touch-only device keeps every rim at a chosen level 4+; on Automatic (0) it drops LowDrop rims
	return level == 0 and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function addRim(root: BasePart, rim: Cfg.Rim, town: Cfg.Town?)
	local at = Vector3.new(Cfg.Side * rim.Side, if town then town.Up else Cfg.Up, if town then town.Back else Cfg.Back)
	local attachment = Instance.new("Attachment")
	attachment.Name = RIM_NAME
	attachment.CFrame = CFrame.lookAt(at, Vector3.new(0, Cfg.AimUp, 0))
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Color = rim.Color
	light.Brightness = rim.Brightness
	light.Range = if town then town.Range else Cfg.Range
	light.Angle = if town then town.Angle else Cfg.Angle
	light.Shadows = false
	light.Parent = attachment
	attachment.Parent = root
end

local function refresh()
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	for _, child in root:GetChildren() do
		if child.Name == RIM_NAME then
			child:Destroy()
		end
	end
	local class = localPlayer:GetAttribute("Class")
	local rims = if Cfg.Enabled and type(class) == "string" then Cfg.ByClass[class] else nil
	if not rims or (Cfg.BenchmarkOnly[class :: string] and not Bench.onFor(class)) then
		return
	end
	local town = if RunView.inRun() then nil else Cfg.Town[class :: string]
	local low = lowGraphics()
	for _, rim in (if town then town.Rims else rims) do
		if not (low and rim.LowDrop) then
			addRim(root, rim, town)
		end
	end
end

function HeroRim.start()
	if not Cfg.Enabled then
		return
	end
	localPlayer.CharacterAdded:Connect(function(character: Model)
		character:WaitForChild("HumanoidRootPart", 10)
		refresh()
	end)
	localPlayer:GetAttributeChangedSignal("Class"):Connect(refresh)
	workspace:GetAttributeChangedSignal(Bench.Attribute):Connect(refresh) -- (live A/B, no respawn)
	RunView.onChanged(refresh) -- (town <-> arena run rims)
	task.spawn(refresh)
end

return HeroRim
