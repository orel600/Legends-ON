--!strict
-- Every button in the game reacts to a tap (Kat's UI research 4.12, Nir: "invest in the small
-- details"). Pressed: it squishes to 0.92 in 0.05 s and plays a tap; released: it springs back with
-- a tiny overshoot. An "Off" button (UiKit.style "Off") shakes "no" instead. PC mouse over: grows a
-- touch. Numbers: UiConfig.ButtonFeel. Sounds: AudioConfig.Ui Tap / Close / Refuse.
-- Skipped: buttons with attribute NoFeel = true (combat buttons, their own pressed look), buttons
-- that already own a UIScale (their code sizes them), and screen-sized backdrops (checked per tap).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)

local Feel = UiConfig.ButtonFeel

local ButtonFeel = {}

local attached: { [GuiButton]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function isPress(input: InputObject): boolean
	local kind = input.UserInputType
	return (kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1)
		and input.UserInputState == Enum.UserInputState.Begin
end

-- A full-screen tap catcher (dim backdrop that closes a card) would squish the whole card on it.
local function isBackdrop(button: GuiButton): boolean
	local camera = workspace.CurrentCamera
	if not camera then
		return false
	end
	local view = camera.ViewportSize
	local size = button.AbsoluteSize
	return size.X > view.X * Feel.MaxScreenShare or size.Y > view.Y * Feel.MaxScreenShare
end

local function attach(button: GuiButton)
	if attached[button] or button:GetAttribute("NoFeel") then
		return
	end
	if button:FindFirstChildOfClass("UIScale") then
		return -- its own code owns its scale (UiKit.scaler pops, fits)
	end
	attached[button] = true

	local scale = Instance.new("UIScale")
	scale.Name = "FeelScale"
	scale.Parent = button

	local held: InputObject? = nil
	local hovered = false
	local shaking = false
	local current: Tween? = nil

	local function to(target: number, seconds: number, style: Enum.EasingStyle)
		if current then
			current:Cancel()
		end
		local tween = TweenService:Create(scale, TweenInfo.new(seconds, style, Enum.EasingDirection.Out), {
			Scale = target,
		})
		current = tween
		tween:Play()
	end

	local function rest(): number
		return if hovered then Feel.HoverScale else 1
	end

	local function shake()
		if shaking then
			return
		end
		shaking = true
		MusicDirector.playUi("Refuse")
		local base = button.Rotation
		task.spawn(function()
			for _, degrees in Feel.ShakeDegrees do
				button.Rotation = base + degrees
				task.wait(Feel.ShakeStepSeconds)
			end
			button.Rotation = base
			shaking = false
		end)
	end

	button.InputBegan:Connect(function(input: InputObject)
		if not isPress(input) then
			return
		end
		if button:GetAttribute("UiOff") then
			shake()
			return
		end
		if isBackdrop(button) then
			return
		end
		held = input
		to(Feel.PressScale, Feel.PressSeconds, Enum.EasingStyle.Quad)
		MusicDirector.playUi("Tap")
		-- Release when THIS press ends, wherever the finger is by then.
		local connection: RBXScriptConnection
		connection = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
			local state = input.UserInputState
			if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				connection:Disconnect()
				if held == input then
					held = nil
					to(rest(), Feel.ReleaseSeconds, Enum.EasingStyle.Back)
				end
			end
		end)
	end)

	-- A press whose End never arrives must not leave the button small the next time it shows.
	button:GetPropertyChangedSignal("Visible"):Connect(function()
		if not button.Visible then
			held = nil
			hovered = false
			if current then
				current:Cancel()
			end
			scale.Scale = 1
		end
	end)

	if UserInputService.MouseEnabled and not UserInputService.TouchEnabled then
		button.MouseEnter:Connect(function()
			hovered = true
			if not held then
				to(Feel.HoverScale, Feel.HoverSeconds, Enum.EasingStyle.Quad)
			end
		end)
		button.MouseLeave:Connect(function()
			hovered = false
			if not held then
				to(1, Feel.HoverSeconds, Enum.EasingStyle.Quad)
			end
		end)
	end
end

local function consider(object: Instance)
	if object:IsA("GuiButton") then
		-- Deferred: the code that made it may still be adding its own UIScale or NoFeel this frame.
		task.defer(attach, object)
	end
end

function ButtonFeel.start()
	UiKit.setSoundHook(MusicDirector.playUi)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	playerGui.DescendantAdded:Connect(consider)
	for _, object in playerGui:GetDescendants() do
		consider(object)
	end
end

return ButtonFeel
