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
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)

local localPlayer = Players.LocalPlayer

local CameraOptions = {}

-- Gauche 3 (full-game audit 30.11): phones start closer (CompactStartZoom / CompactMaxZoom); same
-- "phone" rule as UiKit.compact (touch-only, or a short screen side under UiConfig's limit).
local function compact(): boolean
	local camera = workspace.CurrentCamera
	local short = if camera then math.min(camera.ViewportSize.X, camera.ViewportSize.Y) else 1000
	return (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
		or short < UiConfig.Scaling.CompactShortSide
end
local function startZoom(): number
	return if compact() then CameraConfig.CompactStartZoom else CameraConfig.ThirdPersonStartZoom
end
local function maxZoom(): number
	return if compact() then CameraConfig.CompactMaxZoom else CameraConfig.ThirdPersonMaxZoom
end

local firstPerson = false
local touchButton: TextButton? = nil
local viewText: (which: string) -> string -- the touch toggle's face (defined below)

local function isNormalCamera(): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and camera.CameraType == Enum.CameraType.Custom
end

local function applyThirdPerson()
	localPlayer.CameraMode = Enum.CameraMode.Classic
	localPlayer.CameraMinZoomDistance = CameraConfig.ThirdPersonMinZoom
	localPlayer.CameraMaxZoomDistance = maxZoom()
end

local function applyFirstPerson()
	localPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
end

-- Particle effects ignore LocalTransparencyModifier: at a full fade they are switched off locally
-- (remembered here, switched back on when the fade ends).
local switchedOff: { [Instance]: boolean } = {}

-- Hidden on purpose by an Armory sword model (GearService / StormrendFX): never switch back on here.
local function hiddenByGear(effect: Instance): boolean
	if effect:GetAttribute("GearSavedOn") ~= nil then
		return true
	end
	local model = effect:FindFirstAncestorWhichIsA("Model")
	return model ~= nil and model:GetAttribute("GearLook") ~= nil
end

local function restoreEffects()
	for effect in switchedOff do
		if effect.Parent and not hiddenByGear(effect) then
			(effect :: any).Enabled = true
		end
	end
	table.clear(switchedOff)
end

-- Fades the configured models on the own character (swapped visual, EVERY KitWeapon folder) for this
-- client only: 0 = shown, 1 = fully hidden.
local function setOwnFade(fade: number)
	local character = localPlayer.Character
	if not character then
		restoreEffects()
		return
	end
	for _, child in character:GetChildren() do
		if table.find(CameraConfig.HiddenInFirstPerson, child.Name) then
			for _, item in child:GetDescendants() do
				if item:IsA("BasePart") then
					item.LocalTransparencyModifier = fade
				elseif
					fade >= 1
					and (item:IsA("ParticleEmitter") or item:IsA("Beam") or item:IsA("Trail"))
					and (item :: any).Enabled
				then
					(item :: any).Enabled = false
					switchedOff[item] = true
				end
			end
		end
	end
	if fade < 1 then
		restoreEffects()
	end
end

local function setWeaponsHidden(hidden: boolean)
	setOwnFade(if hidden then 1 else 0)
end

function CameraOptions.isFirstPerson(): boolean
	return firstPerson
end

-- Eases the zoom between `from` and `to` over SwitchSeconds by pinning the zoom limits each frame.
-- A newer switch cancels an older one (switchToken).
local switchToken = 0
local easing = false
local FIRST_PERSON_ZOOM = 0.5

local function easeZoom(from: number, to: number, token: number)
	local seconds = CameraConfig.SwitchSeconds
	local elapsed = 0
	easing = true
	while elapsed < seconds and switchToken == token do
		elapsed += RunService.RenderStepped:Wait()
		local alpha = math.clamp(elapsed / seconds, 0, 1)
		local eased = 1 - (1 - alpha) * (1 - alpha) -- ease out
		local zoom = from + (to - from) * eased
		localPlayer.CameraMinZoomDistance = zoom
		localPlayer.CameraMaxZoomDistance = zoom
	end
	if switchToken == token then
		easing = false -- a newer switch owns the flag otherwise
	end
end

local function currentZoom(): number
	local camera = workspace.CurrentCamera
	if not camera then
		return startZoom()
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
		-- Leave first person, then zoom out smoothly to StartZoom (from wherever the zoom is now, which
		-- may be mid-way if B was pressed during the zoom-in).
		localPlayer.CameraMode = Enum.CameraMode.Classic
		local from = math.min(currentZoom(), startZoom())
		task.spawn(function()
			easeZoom(from, startZoom(), token)
			if switchToken == token and not firstPerson then
				applyThirdPerson()
			end
		end)
	end
	setWeaponsHidden(on)
	if touchButton then
		-- The button shows the view you switch TO.
		touchButton.Text = viewText(if on then CameraConfig.TouchButtonTextThird else CameraConfig.TouchButtonTextFirst)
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

-- The toggle's face: an eye, and the view it switches to ("1ST" / "3RD") with "VIEW" under it.
function viewText(which: string): string
	return `<font size="22">👁</font>\n{string.upper(which)} VIEW`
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
	-- Asta 6 (2.12): a bare big "1st" read like a race rank. Now an eye over a small "1ST VIEW"
	-- label, in the Menu button's dark wood + gold rim.
	button.BackgroundColor3 = CameraConfig.TouchButtonColor
	button.BackgroundTransparency = 0.15
	button.TextColor3 = CameraConfig.TouchButtonTextColor
	button.Font = Enum.Font.GothamBold
	button.TextSize = 11
	button.RichText = true
	button.Text = viewText(CameraConfig.TouchButtonTextFirst)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = button
	local rim = Instance.new("UIStroke")
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Color = CameraConfig.TouchButtonRimColor
	rim.Thickness = 1.5
	rim.Parent = button
	button.Parent = screenGui
	button.Activated:Connect(function()
		CameraOptions.setFirstPerson(not firstPerson)
	end)
	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")
	touchButton = button
end

-- Each spawn: ease the third-person camera out to StartZoom (Roblox spawns it at ~12.5 studs).
local function startZoomOnSpawn()
	task.wait(0.3) -- let the default camera attach to the new character first
	if firstPerson or not isNormalCamera() then
		return
	end
	switchToken += 1
	easeZoom(currentZoom(), startZoom(), switchToken)
	applyThirdPerson()
end

function CameraOptions.start()
	applyThirdPerson()

	-- Asta 6 (phone test 2.12): chopping a tree, the camera got pulled in next to the trunk and the
	-- hero vanished behind it. Out in the open world, trees between you and the camera fade instead.
	local function applyOcclusion()
		local zone = localPlayer:GetAttribute("Zone")
		local outside = zone ~= "Town" and WorldZones.isOverworld(zone)
		local mode = if outside then CameraConfig.OverworldOcclusion else CameraConfig.TownOcclusion
		if localPlayer.DevCameraOcclusionMode ~= mode then
			pcall(function()
				localPlayer.DevCameraOcclusionMode = mode
			end)
		end
	end
	localPlayer:GetAttributeChangedSignal("Zone"):Connect(applyOcclusion)
	applyOcclusion()
	localPlayer.CharacterAdded:Connect(function()
		task.spawn(startZoomOnSpawn)
	end)
	if localPlayer.Character then
		task.spawn(startZoomOnSpawn)
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == CameraConfig.ToggleKey then
			CameraOptions.setFirstPerson(not firstPerson)
		end
	end)

	-- New character (respawn, kit change): CameraMode stays on the Player; re-hide its weapons.
	-- Weapons may be welded on a moment after spawn, so keep them hidden while in first person.
	-- Third person: fade your own model when the camera is right at your head (never inside it).
	-- Bound right AFTER the default camera (which runs its own transparency controller on character
	-- parts), and re-applied every frame while faded, so our value is the one that renders.
	local lastFade = 0
	RunService:BindToRenderStep("OwnModelFade", Enum.RenderPriority.Camera.Value + 1, function()
		if firstPerson then
			setWeaponsHidden(true)
			lastFade = 1
			return
		end
		-- Safety net: out of first person and not easing, the normal third-person limits always hold
		-- (whatever order B presses arrived in).
		if
			not easing
			and isNormalCamera()
			and (
				localPlayer.CameraMode ~= Enum.CameraMode.Classic
				or localPlayer.CameraMinZoomDistance ~= CameraConfig.ThirdPersonMinZoom
				or localPlayer.CameraMaxZoomDistance ~= maxZoom()
			)
		then
			applyThirdPerson()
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
		if fade > 0 or lastFade ~= 0 then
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
