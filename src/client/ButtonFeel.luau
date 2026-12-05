--!strict
-- Every button in the game reacts to a tap (Kat's UI research 4.12, Nir: "invest in the small
-- details"). Pressed: it squishes to 0.92 in 0.05 s and plays a tap; released: it springs back with
-- a tiny overshoot. An "Off" button (UiKit.style "Off") shakes "no" instead. PC mouse over: grows a
-- touch. Numbers: UiConfig.ButtonFeel. Sounds: AudioConfig.Ui Tap / Close / Refuse.
-- Skipped: buttons with attribute NoFeel = true (combat buttons, their own pressed look), buttons
-- that own a UIScale other than a UiKit scaler (their code sizes them), and screen-sized backdrops
-- (checked per tap). A UiKit.tapPad squishes the button it stands for.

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
local function isBackdrop(button: GuiObject): boolean
	local camera = workspace.CurrentCamera
	if not camera then
		return false
	end
	local view = camera.ViewportSize
	local size = button.AbsoluteSize
	return size.X > view.X * Feel.MaxScreenShare or size.Y > view.Y * Feel.MaxScreenShare
end

-- What a press squishes: our own FeelScale on the button (or on the button a TapPad stands for),
-- or, when that already owns a UiKit scaler, the scaler's PopValue. nil = leave it alone.
local function scaleHandle(target: GuiObject): Instance?
	local own = target:FindFirstChildOfClass("UIScale")
	if own then
		if own.Name == "FeelScale" then
			return own
		end
		return own:FindFirstChild("PopValue") -- a UiKit scaler; any other UIScale belongs to its code
	end
	local scale = Instance.new("UIScale")
	scale.Name = "FeelScale"
	scale.Parent = target
	return scale
end

-- A button only fires when the finger lifts INSIDE it, and a squish pulls its edges in (towards
-- its AnchorPoint, usually the top-left), so a tap near the far edges squished and sounded but did
-- nothing (Asta 3, 4.12, Menu button). Fix: for the length of a press the button squishes around
-- the finger itself (AnchorPoint moved there, Position moved to match, so nothing jumps); the spot
-- under the finger never moves. Buttons placed by a UI layout (tabs, lists) can't move their anchor
-- (the layout owns it), so they don't squish at all: tap sound + their usual darken only.
local function placedByLayout(target: GuiObject): boolean
	local parent = target.Parent
	return parent ~= nil and parent:FindFirstChildWhichIsA("UIGridStyleLayout") ~= nil
end

local function ancestorScale(target: GuiObject): number
	local scale = 1
	local node = target.Parent
	while node and not node:IsA("LayerCollector") do
		local ui = node:FindFirstChildOfClass("UIScale")
		if ui then
			scale *= ui.Scale
		end
		node = node.Parent
	end
	return scale
end

-- Moves target's pivot to `screen` (InputObject.Position); returns how to put it back.
local function pivotAt(target: GuiObject, screen: Vector3): (() -> ())?
	if placedByLayout(target) then
		return nil
	end
	local size = target.AbsoluteSize
	local outer = ancestorScale(target)
	if size.X <= 0 or size.Y <= 0 or outer <= 0 then
		return nil
	end
	local point = Vector2.new(screen.X, screen.Y)
	-- (InputObject.Position and AbsolutePosition share one space, IgnoreGuiInset or not: Asta 3 saw
	-- a GetGuiInset correction put the pivot 58 px low.)
	local rel = (point - target.AbsolutePosition) / size
	rel = Vector2.new(math.clamp(rel.X, 0, 1), math.clamp(rel.Y, 0, 1))
	local anchor, position = target.AnchorPoint, target.Position
	local delta = rel - anchor
	target.AnchorPoint = rel
	local pivoted = position + UDim2.fromOffset(size.X * delta.X / outer, size.Y * delta.Y / outer)
	target.Position = pivoted
	return function()
		target.AnchorPoint = anchor
		-- Its own code may have moved it mid-press (Settings re-lays its rows after a text-size tap:
		-- Asta 3, 5.12). That new Position is already a plain one; keep it.
		if target.Position == pivoted then
			target.Position = position
		end
	end
end

local function attach(button: GuiButton)
	if attached[button] then
		return
	end
	local link = button:FindFirstChild("FeelTarget")
	local target: GuiObject = if link
			and link:IsA("ObjectValue")
			and link.Value
			and link.Value:IsA("GuiObject")
		then link.Value
		else button
	if target == button and button:GetAttribute("NoFeel") then
		return
	end
	local handle = scaleHandle(target)
	if not handle then
		return
	end
	attached[button] = true
	local prop = if handle:IsA("UIScale") then "Scale" else "Value"

	-- A TapPad inside the button it squishes would shrink with it and slide out from under the
	-- finger, so the tap opened nothing (Asta 3, 4.12). The pad counter-scales to stay put.
	if target ~= button and button:IsDescendantOf(target) then
		local counter = Instance.new("UIScale")
		counter.Name = "Counter"
		counter.Parent = button
		local source: any = handle
		handle:GetPropertyChangedSignal(prop):Connect(function()
			local value = source[prop]
			counter.Scale = if value > 0 then 1 / value else 1
		end)
	end

	local held: InputObject? = nil
	local unpivot: (() -> ())? = nil
	local function putBack()
		local undo = unpivot
		unpivot = nil
		if undo then
			undo()
		end
	end
	local hovered = false
	local shaking = false
	local current: Tween? = nil

	local function to(goal: number, seconds: number, style: Enum.EasingStyle)
		if current then
			current:Cancel()
		end
		local tween = TweenService:Create(handle, TweenInfo.new(seconds, style, Enum.EasingDirection.Out), {
			[prop] = goal,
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
		local base = target.Rotation
		task.spawn(function()
			for _, degrees in Feel.ShakeDegrees do
				target.Rotation = base + degrees
				task.wait(Feel.ShakeStepSeconds)
			end
			target.Rotation = base
			shaking = false
		end)
	end

	button.InputBegan:Connect(function(input: InputObject)
		if not isPress(input) then
			return
		end
		if target:GetAttribute("UiOff") then
			shake()
			return
		end
		if isBackdrop(target) then
			return
		end
		if placedByLayout(target) then
			MusicDirector.playUi("Tap") -- a squish here would cost the far edges ~10 px (Asta 3, Book tabs)
			return
		end
		if not held then
			-- a new tap while the last one still springs back: pivot at THIS finger
			putBack()
			unpivot = pivotAt(target, input.Position)
		end
		held = input -- a second finger takes over; the release of the last finger springs it back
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
					local release = current
					if release then
						release.Completed:Once(function(state: Enum.PlaybackState)
							if state == Enum.PlaybackState.Completed and not held and not hovered then
								putBack()
							end
						end)
					end
				end
			end
		end)
	end)

	-- A press whose End never arrives must not leave the button small the next time it shows.
	target:GetPropertyChangedSignal("Visible"):Connect(function()
		if not target.Visible then
			held = nil
			hovered = false
			if current then
				current:Cancel()
			end
			local reset: any = handle
			reset[prop] = 1
			putBack()
		end
	end)

	if UserInputService.MouseEnabled and not UserInputService.TouchEnabled then
		button.MouseEnter:Connect(function()
			hovered = true
			if not held and not placedByLayout(target) then
				to(Feel.HoverScale, Feel.HoverSeconds, Enum.EasingStyle.Quad)
			end
		end)
		button.MouseLeave:Connect(function()
			hovered = false
			if not held then
				to(1, Feel.HoverSeconds, Enum.EasingStyle.Quad)
				local back = current
				if back and unpivot then
					back.Completed:Once(function(state: Enum.PlaybackState)
						if state == Enum.PlaybackState.Completed and not held and not hovered then
							putBack()
						end
					end)
				end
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
