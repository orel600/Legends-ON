--!strict
-- Player-chosen view: free 3rd-person orbit + zoom (default) or optional first person (toggle key).
-- Only touches Player.CameraMode and zoom limits, and only while the camera is the normal Custom
-- camera, so scripted/cinematic cameras are never fought. In first person the kit weapon models on
-- your own character are hidden for you, so they never block the view. Aiming already uses the
-- camera's look direction, which in first person is the centre of the screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)

local localPlayer = Players.LocalPlayer

local CameraOptions = {}

local firstPerson = false

local function isNormalCamera(): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and camera.CameraType == Enum.CameraType.Custom
end

local function applyThirdPerson()
	localPlayer.CameraMode = Enum.CameraMode.Classic
	localPlayer.CameraMinZoomDistance = CameraConfig.ThirdPersonMinZoom
	localPlayer.CameraMaxZoomDistance = CameraConfig.ThirdPersonMaxZoom
end

local function applyFirstPerson()
	localPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
end

-- Hides (or shows) the configured weapon models on the own character, for this client only.
local function setWeaponsHidden(hidden: boolean)
	local character = localPlayer.Character
	if not character then
		return
	end
	for _, name in CameraConfig.HiddenInFirstPerson do
		local model = character:FindFirstChild(name)
		if model then
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					part.LocalTransparencyModifier = if hidden then 1 else 0
				end
			end
		end
	end
end

function CameraOptions.isFirstPerson(): boolean
	return firstPerson
end

function CameraOptions.setFirstPerson(on: boolean)
	if not isNormalCamera() then
		return
	end
	firstPerson = on
	if on then
		applyFirstPerson()
	else
		applyThirdPerson()
		-- Start the orbit at a comfortable distance again.
		localPlayer.CameraMinZoomDistance = CameraConfig.ThirdPersonStartZoom
		task.defer(function()
			if not firstPerson then
				localPlayer.CameraMinZoomDistance = CameraConfig.ThirdPersonMinZoom
			end
		end)
	end
	setWeaponsHidden(on)
end

local function buildHint()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "CameraHint"
	screenGui.ResetOnSpawn = false
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0, 1)
	label.Position = UDim2.new(0, 12, 1, -12)
	label.Size = UDim2.fromOffset(220, 20)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Gotham
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextTransparency = 0.3
	label.TextStrokeTransparency = 0.6
	label.Text = CameraConfig.HintText
	label.Parent = screenGui
	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")
end

function CameraOptions.start()
	applyThirdPerson()

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == CameraConfig.ToggleKey then
			CameraOptions.setFirstPerson(not firstPerson)
		end
	end)

	-- New character (respawn, kit change): CameraMode stays on the Player; re-hide its weapons.
	-- Weapons may be welded on a moment after spawn, so keep them hidden while in first person.
	RunService.RenderStepped:Connect(function()
		if firstPerson then
			setWeaponsHidden(true)
		end
	end)

	if CameraConfig.ShowHint then
		buildHint()
	end
end

return CameraOptions
