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
local touchButton: TextButton? = nil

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

-- Eases the zoom between `from` and `to` over SwitchSeconds by pinning the zoom limits each frame.
-- A newer switch cancels an older one (switchToken).
local switchToken = 0
local FIRST_PERSON_ZOOM = 0.5

local function easeZoom(from: number, to: number, token: number)
	local seconds = CameraConfig.SwitchSeconds
	local elapsed = 0
	while elapsed < seconds and switchToken == token do
		elapsed += RunService.RenderStepped:Wait()
		local alpha = math.clamp(elapsed / seconds, 0, 1)
		local eased = 1 - (1 - alpha) * (1 - alpha) -- ease out
		local zoom = from + (to - from) * eased
		localPlayer.CameraMinZoomDistance = zoom
		localPlayer.CameraMaxZoomDistance = zoom
	end
end

local function currentZoom(): number
	local camera = workspace.CurrentCamera
	if not camera then
		return CameraConfig.ThirdPersonStartZoom
	end
	return (camera.CFrame.Position - camera.Focus.Position).Magnitude
end

function CameraOptions.setFirstPerson(on: boolean)
	if not isNormalCamera() then
		return
	end
	firstPerson = on
	switchToken += 1
	local token = switchToken
	if on then
		-- Zoom in smoothly, then lock first person.
		local from = currentZoom()
		task.spawn(function()
			easeZoom(from, FIRST_PERSON_ZOOM, token)
			if switchToken == token and firstPerson then
				applyFirstPerson()
			end
		end)
	else
		-- Leave first person, then zoom out smoothly to a comfortable orbit distance.
		localPlayer.CameraMode = Enum.CameraMode.Classic
		task.spawn(function()
			easeZoom(FIRST_PERSON_ZOOM, CameraConfig.ThirdPersonStartZoom, token)
			if switchToken == token and not firstPerson then
				applyThirdPerson()
			end
		end)
	end
	setWeaponsHidden(on)
	if touchButton then
		-- The button shows the view you switch TO.
		touchButton.Text = if on then CameraConfig.TouchButtonTextThird else CameraConfig.TouchButtonTextFirst
	end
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

-- On-screen toggle for touch devices (phones, tablets).
local function buildTouchButton()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "CameraToggle"
	screenGui.ResetOnSpawn = false
	local button = Instance.new("TextButton")
	button.Name = "ViewToggle"
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, CameraConfig.TouchButtonOffset.X, 0, CameraConfig.TouchButtonOffset.Y)
	button.Size = UDim2.fromOffset(CameraConfig.TouchButtonSize, CameraConfig.TouchButtonSize)
	button.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
	button.BackgroundTransparency = 0.35
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Font = Enum.Font.GothamBold
	button.TextScaled = true
	button.Text = CameraConfig.TouchButtonTextFirst
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = button
	button.Parent = screenGui
	button.Activated:Connect(function()
		CameraOptions.setFirstPerson(not firstPerson)
	end)
	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")
	touchButton = button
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
	-- Third person: fade your own model when the camera is right at your head (never inside it).
	local lastFade = 0
	local function setOwnFade(fade: number)
		local character = localPlayer.Character
		if not character then
			return
		end
		for _, name in CameraConfig.HiddenInFirstPerson do
			local model = character:FindFirstChild(name)
			if model then
				for _, part in model:GetDescendants() do
					if part:IsA("BasePart") then
						part.LocalTransparencyModifier = fade
					end
				end
			end
		end
	end
	RunService.RenderStepped:Connect(function()
		if firstPerson then
			setWeaponsHidden(true)
			lastFade = 1
			return
		end
		local camera = workspace.CurrentCamera
		local character = localPlayer.Character
		local head = if character then character:FindFirstChild("Head") else nil
		local fade = 0
		if camera and head and head:IsA("BasePart") then
			local distance = (camera.CFrame.Position - head.Position).Magnitude
			local span = CameraConfig.FadeStartDistance - CameraConfig.FadeFullDistance
			fade = math.clamp((CameraConfig.FadeStartDistance - distance) / span, 0, 1)
		end
		if math.abs(fade - lastFade) > 0.01 or (fade == 0 and lastFade ~= 0) then
			setOwnFade(fade)
			lastFade = fade
		end
	end)

	if UserInputService.TouchEnabled then
		buildTouchButton()
	elseif CameraConfig.ShowHint then
		buildHint()
	end
end

return CameraOptions
