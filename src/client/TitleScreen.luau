--!strict
-- Title screen (Gauche): once per session on join. The camera slowly circles the town (or the
-- start area) behind the "LEGENDS ON" logo, with PLAY and SETTINGS. The HUD and the class
-- select wait behind it; PLAY hands the camera back and shows the class select. Only skipped if a run is already going.
-- Client only; the camera is set back to Custom on your character.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local HudVisibility = require(script.Parent.HudVisibility)
local MusicDirector = require(script.Parent.MusicDirector)
local SettingsPanel = require(script.Parent.SettingsPanel)
local UiKit = require(script.Parent.UiKit)

local Config = UiConfig.Title
local Theme = UiConfig.Theme

local TitleScreen = {}

-- The point the camera circles: the town's middle if it exists, else the hub, else the origin.
local function orbitCentre(): Vector3
	for _, name in Config.FocusNames do
		local target = workspace:FindFirstChild(name)
		if target and target:IsA("Model") then
			return (target:GetBoundingBox()).Position
		elseif target then
			local sum, count = Vector3.zero, 0
			for _, item in target:GetDescendants() do
				if item:IsA("BasePart") then
					sum += item.Position
					count += 1
					if count >= 400 then
						break
					end
				end
			end
			if count > 0 then
				return sum / count
			end
		end
	end
	return Vector3.zero
end

local function logo(parent: Instance)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.32)
	holder.Size = UDim2.fromOffset(640, 190)
	holder.Parent = parent
	UiKit.scaler(holder)

	local word = UiKit.label(holder, "LEGENDS", 104)
	word.Size = UDim2.new(1, 0, 0, 110)
	word.TextStrokeTransparency = 1
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 244, 205)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(240, 186, 74)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(176, 110, 34)),
	})
	gradient.Parent = word
	UiKit.stroke(word, Color3.fromRGB(46, 22, 8), 0, 5).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual

	-- "ON" on a ruby plaque with gold trim, a gold rule and a gem on each side (heraldic banner).
	for _, side in { -1, 1 } do
		local rule = Instance.new("Frame")
		rule.AnchorPoint = Vector2.new(if side < 0 then 1 else 0, 0.5)
		rule.Position = UDim2.new(0.5, side * 92, 0, 143)
		rule.Size = UDim2.fromOffset(150, 4)
		rule.BackgroundColor3 = Theme.Gold
		rule.BorderSizePixel = 0
		local ruleFade = Instance.new("UIGradient")
		ruleFade.Transparency = if side < 0 then NumberSequence.new(1, 0) else NumberSequence.new(0, 1)
		ruleFade.Parent = rule
		rule.Parent = holder
		UiKit.gem(holder, UDim2.new(0.5, side * 112, 0, 143), Theme.Ruby, 24)
	end
	local plate = Instance.new("Frame")
	plate.AnchorPoint = Vector2.new(0.5, 0)
	plate.Position = UDim2.new(0.5, 0, 0, 112)
	plate.Size = UDim2.fromOffset(150, 62)
	plate.BackgroundColor3 = Theme.Window.PlaqueColor
	plate.BorderSizePixel = 0
	UiKit.corner(plate, 6)
	UiKit.shade(plate, 0.55)
	UiKit.sheen(UiKit.stroke(plate, Theme.StrokeColor, 0, 4))
	plate.Parent = holder
	local on = UiKit.label(plate, "ON", 52)
	on.TextColor3 = Theme.Gold
	on.TextStrokeTransparency = 0.4
	local onShine = Instance.new("UIGradient")
	onShine.Rotation = 90
	onShine.Color = ColorSequence.new(Color3.new(1, 1, 0.9), Color3.new(0.82, 0.66, 0.4))
	onShine.Parent = on
	return holder
end

local function bigButton(parent: Instance, text: string, y: number, primary: boolean): TextButton
	local b = UiKit.button(
		parent,
		text,
		UDim2.fromOffset(260, 62),
		UDim2.new(0.5, 0, 0.62, y),
		if primary then "Gold" else "Plain"
	)
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.TextSize = 28
	local stroke = b:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Thickness = 3
	end
	UiKit.gem(b, UDim2.fromScale(0, 0.5), if primary then Theme.Ruby else Theme.Sapphire, 16)
	UiKit.gem(b, UDim2.fromScale(1, 0.5), if primary then Theme.Ruby else Theme.Sapphire, 16)
	UiKit.scaler(b)
	return b
end

function TitleScreen.start()
	local state = ReplicatedStorage:GetAttribute("Stage_State")
	if state ~= nil and state ~= "Idle" then
		return -- joined mid-run: straight into the action
	end

	local gui = UiKit.screen("TitleScreen", 20)
	gui.IgnoreGuiInset = true
	HudVisibility.start() -- hide the HUD (camera toggle, touch buttons...) from the first frame
	local shade = Instance.new("Frame")
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Color3.fromRGB(16, 10, 6)
	shade.BackgroundTransparency = 0.35
	shade.BorderSizePixel = 0
	shade.Parent = gui
	local fade = Instance.new("UIGradient") -- darker at the bottom, so the buttons read
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new(0.6, 0)
	fade.Parent = shade

	-- Asta 6 (phone test 2.12): the tagline sat at a screen share of its own and was squeezed between
	-- the red rules on phones. It now rides inside the logo, right under the ON plate, so both scale together.
	local holder = logo(gui)
	local tagline = UiKit.label(holder, Config.Tagline, 17, Theme.BodyFont)
	tagline.AnchorPoint = Vector2.new(0.5, 0)
	tagline.Size = UDim2.fromOffset(600, 18)
	tagline.Position = UDim2.new(0.5, 0, 0, 176)
	tagline.TextColor3 = Theme.Parchment

	local play = bigButton(gui, "PLAY", 0, true)
	local settings = bigButton(gui, "SETTINGS", 76, false)

	-- The class select (opened on arrival by CharacterSelect), the HUD and the Menu button wait
	-- behind the title; PLAY brings them back, so the class select comes right after the title.
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local function setOthersVisible(visible: boolean)
		for _, name in Config.HiddenGuis do
			local other = playerGui:FindFirstChild(name)
			if other and other:IsA("ScreenGui") then
				other.Enabled = visible
			end
		end
		local settingsGui = playerGui:FindFirstChild("SettingsPanel")
		local menu = if settingsGui then settingsGui:FindFirstChild("SettingsButton") else nil
		if menu and menu:IsA("GuiObject") then
			menu.Visible = visible
		end
	end

	-- Camera: a slow circle around the town while the title is up.
	local camera = workspace.CurrentCamera
	local centre = orbitCentre()
	local started = os.clock()
	local orbiting = true
	local orbit = RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if not orbiting or not cam then
			return
		end
		cam.CameraType = Enum.CameraType.Scriptable
		setOthersVisible(false)
		local angle = (os.clock() - started) * Config.OrbitSpeed
		local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * Config.OrbitRadius
		local eye = centre + offset + Vector3.new(0, Config.OrbitHeight, 0)
		cam.CFrame = CFrame.lookAt(eye, centre + Vector3.new(0, Config.LookHeight, 0))
	end)

	local function finish()
		if not orbiting then
			return
		end
		orbiting = false
		orbit:Disconnect()
		setOthersVisible(true)
		MusicDirector.playUi("Whoosh")
		local cam = workspace.CurrentCamera or camera
		if cam then
			cam.CameraType = Enum.CameraType.Custom
			local character = Players.LocalPlayer.Character
			local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
			if humanoid then
				cam.CameraSubject = humanoid
			end
		end
		local info = TweenInfo.new(0.4)
		for _, item in gui:GetDescendants() do
			if item:IsA("TextLabel") or item:IsA("TextButton") then
				TweenService:Create(item, info, { TextTransparency = 1 }):Play()
			end
			if item:IsA("GuiObject") then
				TweenService:Create(item, info, { BackgroundTransparency = 1 }):Play()
			end
			if item:IsA("UIStroke") then
				TweenService:Create(item, info, { Transparency = 1 }):Play()
			end
		end
		task.delay(0.45, function()
			gui:Destroy()
		end)
	end

	play.Activated:Connect(finish)
	settings.Activated:Connect(SettingsPanel.open)
	-- If a run starts while the title is still up (someone else started it), get out of the way.
	ReplicatedStorage:GetAttributeChangedSignal("Stage_State"):Connect(function()
		local now = ReplicatedStorage:GetAttribute("Stage_State")
		if now ~= nil and now ~= "Idle" then
			finish()
		end
	end)
end

return TitleScreen
