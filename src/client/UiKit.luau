--!strict
-- Small shared builders for the HUD widgets (Gauche): one ScreenGui per widget, rounded panels,
-- bold labels. Look numbers live in Shared.Config.UiConfig.Theme.
-- Menus style (1.12): dark oak panels, gold trim, serif text, jewel buttons. New menus use
-- UiKit.window + UiKit.button + UiKit.inset; every UiKit.panel already gets the trim.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local Settings = require(script.Parent.Settings)

local Theme = UiConfig.Theme

local UiKit = {}

-- UI sounds come from MusicDirector, which UiKit must not require (it loads the whole audio side);
-- ButtonFeel.start plugs it in here. Until then the kit is silent.
local soundHook: ((name: string) -> ())? = nil
function UiKit.setSoundHook(hook: (name: string) -> ())
	soundHook = hook
end
local function playUi(name: string)
	local hook = soundHook
	if hook then
		hook(name)
	end
end

-- Every widget's top frame has one UIScale = fit (screen size x the UI size setting) x pop.
type Scaled = { ui: UIScale, pop: NumberValue }
local scaled: { Scaled } = {}
local fit = 1
local function rescale()
	fit = Settings.uiScale()
	for _, entry in scaled do
		entry.ui.Scale = fit * entry.pop.Value
	end
end
local viewportConnection: RBXScriptConnection? = nil
local function watchCamera()
	if viewportConnection then
		viewportConnection:Disconnect()
	end
	local camera = workspace.CurrentCamera
	if camera then
		viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end
	rescale()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()
Settings.changed:Connect(function(key: string)
	if key == "UiSize" then
		rescale()
	end
end)

-- Touch-only device (no keyboard): phone / tablet layout.
function UiKit.isTouch(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- A small screen (phone): widgets move away from the touch buttons.
-- A button height (or width) in design px that still comes out at least
-- UiConfig.ButtonFeel.MinTapPx real pixels after the screen fit (phones fit menus down to ~0.75,
-- so a 38 px row button drew 28 px: phone audit 4.12). PC keeps `designPx`.
function UiKit.minTap(designPx: number): number
	local scale = Settings.uiScale()
	if scale <= 0 then
		return designPx
	end
	return math.max(designPx, math.ceil(UiConfig.ButtonFeel.MinTapPx / scale))
end

function UiKit.compact(): boolean
	local camera = workspace.CurrentCamera
	if not camera then
		return false
	end
	local size = camera.ViewportSize
	return UiKit.isTouch() or math.min(size.X, size.Y) < UiConfig.Scaling.CompactShortSide
end

-- Widget code asks for Theme.Font / Theme.BodyFont (Gotham); inside a UiKit screen those become
-- the serif faces. A text object with attribute KeepFont = true is left alone.
local FONT_SWAP: { [Enum.Font]: Font } = {
	[Enum.Font.GothamBlack] = Theme.TitleFace,
	[Enum.Font.GothamBold] = Theme.BodyFace,
	[Enum.Font.GothamMedium] = Theme.BodyFace,
	[Enum.Font.Gotham] = Theme.BodyFace,
}
local function dress(object: Instance)
	if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
		local text = object :: TextLabel
		local face = FONT_SWAP[text.Font]
		if face and text:GetAttribute("KeepFont") ~= true then
			text.FontFace = face
		end
	end
end
local function watchText(object: Instance)
	if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
		dress(object)
		object:GetPropertyChangedSignal("FontFace"):Connect(function()
			dress(object)
		end)
	end
end
function UiKit.dressFonts(root: Instance)
	for _, object in root:GetDescendants() do
		watchText(object)
	end
	root.DescendantAdded:Connect(watchText)
end

-- A ScreenGui for one widget. Size it with UiKit.scaler on the widget's top frame.
function UiKit.screen(name: string, displayOrder: number?): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = displayOrder or Theme.DisplayOrder
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	UiKit.dressFonts(gui)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

-- Nir 3.12 (phone play): the compass and the lines under it hid too much of the world. These
-- top-centre HUD rows (compass, story / bounty / errand lines) sit in Roblox's own top bar row,
-- whose middle is empty (its buttons are in the corners), so their offsets count from the very top.
function UiKit.topEdge(gui: ScreenGui)
	gui.IgnoreGuiInset = true
end

function UiKit.corner(parent: Instance, radius: number?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or Theme.CornerRadius)
	corner.Parent = parent
end

function UiKit.stroke(parent: Instance, color: Color3?, transparency: number?, thickness: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color or Theme.StrokeColor
	stroke.Transparency = transparency or Theme.StrokeTransparency
	stroke.Thickness = thickness or 2
	stroke.Parent = parent
	return stroke
end

function UiKit.panel(parent: Instance, size: UDim2, position: UDim2, anchor: Vector2): Frame
	local frame = Instance.new("Frame")
	frame.Size = size
	frame.Position = position
	frame.AnchorPoint = anchor
	frame.BackgroundColor3 = Theme.PanelColor
	frame.BackgroundTransparency = Theme.PanelTransparency
	frame.BorderSizePixel = 0
	UiKit.corner(frame)
	UiKit.shade(frame, Theme.PanelShade)
	UiKit.sheen(UiKit.stroke(frame))
	frame.Parent = parent
	return frame
end

-- Top-to-bottom light on a frame: full colour at the top, x `bottom` at the bottom. It multiplies
-- the frame's own colour, so code that recolours the frame keeps working.
function UiKit.shade(parent: GuiObject, bottom: number?): UIGradient
	local b = bottom or Theme.PanelShade
	local gradient = Instance.new("UIGradient")
	gradient.Name = "Shade"
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(b, b, b))
	gradient.Parent = parent
	return gradient
end

-- Metal shine on a stroke (gold trim): bright, darker band, bright. Multiplies the stroke colour.
function UiKit.sheen(stroke: UIStroke): UIStroke
	local gradient = Instance.new("UIGradient")
	gradient.Name = "Sheen"
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.5, Color3.new(0.62, 0.62, 0.62)),
		ColorSequenceKeypoint.new(1, Color3.new(0.92, 0.92, 0.92)),
	})
	gradient.Parent = stroke
	return stroke
end

-- A dark inset well for one row inside a panel (thin bronze edge).
function UiKit.inset(frame: GuiObject, color: Color3?): GuiObject
	frame.BackgroundColor3 = color or Theme.RowColor
	frame.BackgroundTransparency = 0.25
	frame.BorderSizePixel = 0
	if not frame:FindFirstChildOfClass("UICorner") then
		UiKit.corner(frame, 4)
	end
	if not frame:FindFirstChildOfClass("UIStroke") then
		UiKit.stroke(frame, Theme.Bronze, 0.35, 1)
	end
	return frame
end

export type ButtonStyle = "Plain" | "Gold" | "Good" | "Danger" | "Off"

-- Paints a button in one of Theme.Buttons: jewel fill with a top light, gold rim, readable text.
function UiKit.style(b: GuiButton, style: ButtonStyle)
	b.BackgroundColor3 = Theme.Buttons[style] or Theme.Buttons.Plain
	b.BackgroundTransparency = 0
	b.AutoButtonColor = style ~= "Off"
	b:SetAttribute("UiOff", style == "Off") -- ButtonFeel: a tap on it shakes "no" instead of pressing
	if b:IsA("TextButton") then
		b.TextColor3 = if style == "Gold" then Theme.Ink elseif style == "Off" then Theme.MutedText else Theme.TextColor
		b.TextStrokeTransparency = if style == "Gold" then 1 else 0.6
	end
	local stroke = b:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if style == "Off" then Theme.Bronze else Theme.StrokeColor
		stroke.Transparency = if style == "Off" then 0.4 else 0.15
	end
end

-- A menu button. Style defaults to Plain; restyle later with UiKit.style.
function UiKit.button(parent: Instance, text: string, size: UDim2, position: UDim2, style: ButtonStyle?): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = position
	b.BorderSizePixel = 0
	b.Font = Theme.Font
	b.TextSize = 18
	b.Text = text
	UiKit.corner(b, 6)
	UiKit.shade(b, 0.7)
	UiKit.sheen(UiKit.stroke(b, Theme.StrokeColor, 0.15, 1.5))
	UiKit.style(b, style or "Plain")
	b.Parent = parent
	return b
end

-- A small diamond gem (rotated square, gold rim) centred on `position`.
function UiKit.gem(parent: Instance, position: UDim2, color: Color3?, size: number?): Frame
	local s = size or Theme.Window.GemSize
	local gem = Instance.new("Frame")
	gem.Name = "Gem"
	gem.Size = UDim2.fromOffset(s, s)
	gem.AnchorPoint = Vector2.new(0.5, 0.5)
	gem.Position = position
	gem.Rotation = 45
	gem.BackgroundColor3 = color or Theme.Ruby
	gem.BorderSizePixel = 0
	gem.ZIndex = 6
	UiKit.corner(gem, 2)
	UiKit.shade(gem, 0.55)
	UiKit.sheen(UiKit.stroke(gem, Theme.StrokeColor, 0, 1.5))
	gem.Parent = parent
	return gem
end

function UiKit.label(parent: Instance, text: string, textSize: number, font: Enum.Font?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = font or Theme.Font
	label.TextSize = textSize
	label.TextColor3 = Theme.TextColor
	label.TextStrokeTransparency = 0.5
	label.Text = text
	label.Parent = parent
	return label
end

-- Asta 6 (phone test 2.12): a one-line label sized with AutomaticSize X was measured too narrow
-- once the serif face swapped in, so words ran together on phones ("Bramoutside", "Worldboss").
-- This sizes the label's width to its text, measured for the real font, on every text / font change.
function UiKit.fitWidth(label: TextLabel, extra: number?)
	label.AutomaticSize = Enum.AutomaticSize.None
	label.TextWrapped = false
	local pad = extra or 6
	local measureId = 0
	local function fit()
		measureId += 1
		local id = measureId
		task.spawn(function()
			local params = Instance.new("GetTextBoundsParams")
			params.Text = label.Text
			params.Font = label.FontFace
			params.Size = label.TextSize
			params.Width = 4000
			local ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
			if id == measureId then
				local width = if ok then bounds.X else (utf8.len(label.Text) or #label.Text) * label.TextSize * 0.55
				label.Size = UDim2.new(0, math.ceil(width) + pad, label.Size.Y.Scale, label.Size.Y.Offset)
			end
		end)
	end
	label:GetPropertyChangedSignal("Text"):Connect(fit)
	label:GetPropertyChangedSignal("FontFace"):Connect(fit)
	label:GetPropertyChangedSignal("TextSize"):Connect(fit)
	fit()
end

-- True while the player's ScreenGui `name` is enabled and one of its top widgets is visible
-- (e.g. "BossBar"): lets widgets step aside for each other without requiring one another.
function UiKit.guiShown(name: string): boolean
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local screen = if playerGui then playerGui:FindFirstChild(name) else nil
	if not screen or not screen:IsA("ScreenGui") or not screen.Enabled then
		return false
	end
	for _, child in screen:GetChildren() do
		if child:IsA("GuiObject") and child.Visible then
			return true
		end
	end
	return false
end

export type Scaler = { pop: (self: Scaler, from: number, seconds: number?) -> () }

-- Fits a widget's top frame to the screen (it scales around its AnchorPoint) and lets it "pop":
-- scaler:pop(1.3) jumps to 1.3x and springs back.
function UiKit.scaler(parent: GuiObject): Scaler
	local scaler = UiKit.scalerWithValue(parent)
	return scaler
end

-- Same as UiKit.scaler, plus the pop NumberValue (1 = rest) for custom tweens. noFit: pop only,
-- no screen fit (for frames that size themselves).
function UiKit.scalerWithValue(parent: GuiObject, noFit: boolean?): (Scaler, NumberValue)
	local ui = Instance.new("UIScale")
	ui.Name = "Fit"
	ui.Parent = parent
	local popValue = Instance.new("NumberValue")
	popValue.Name = "PopValue" -- ButtonFeel squishes a button that owns a scaler through this
	popValue.Value = 1
	popValue.Parent = ui
	if noFit then
		ui.Name = "Pop"
		popValue.Changed:Connect(function(value: number)
			ui.Scale = value
		end)
	else
		local entry: Scaled = { ui = ui, pop = popValue }
		table.insert(scaled, entry)
		ui.Scale = fit
		popValue.Changed:Connect(function(value: number)
			ui.Scale = fit * value
		end)
	end
	local scaler = {}
	function scaler.pop(_self: Scaler, from: number, seconds: number?)
		popValue.Value = from
		TweenService:Create(popValue, TweenInfo.new(seconds or 0.25, Enum.EasingStyle.Back), { Value = 1 }):Play()
	end
	return scaler :: any, popValue
end

export type WindowOptions = {
	title: string?, -- shown on a gold plaque across the top edge
	onClose: (() -> ())?, -- adds the ruby close gem (top-right corner)
	gem: Color3?, -- corner gem colour (default ruby)
	name: string?, -- default "Panel" (HudVisibility looks for it)
	fit: boolean?, -- false: keep its pixel size (it sizes itself to the screen); still pops
	blur: boolean?, -- true: the world behind softly blurs while it is open (big menus only)
}
type WindowState = { pop: NumberValue, closing: number }
local windows: { [GuiObject]: WindowState } = {}

-- Menu blur (Kat's UI research 4.12: top games blur the world behind an open menu so the menu reads
-- first). One BlurEffect for all menus; a light check every few frames keeps it right however a
-- menu was closed (UiKit.hide, Visible = false, its ScreenGui disabled or destroyed).
local blurMenus: { [GuiObject]: boolean } = {}
local blurStarted = false
local function menuShowing(frame: GuiObject): boolean
	if not frame.Visible or not frame:IsDescendantOf(game) then
		return false
	end
	local gui = frame:FindFirstAncestorOfClass("ScreenGui")
	return gui ~= nil and gui.Enabled
end
local function startBlur()
	if blurStarted then
		return
	end
	blurStarted = true
	local look = UiConfig.MenuBlur
	local blur = Instance.new("BlurEffect")
	blur.Name = "MenuBlur"
	blur.Size = 0
	blur.Enabled = false
	blur.Parent = Lighting
	local on = false
	task.spawn(function()
		while true do
			task.wait(look.CheckSeconds)
			local want = false
			for frame in blurMenus do
				if frame.Parent == nil then -- destroyed
					blurMenus[frame] = nil
				elseif menuShowing(frame) then
					want = true
				end
			end
			if want ~= on then
				on = want
				if want then
					blur.Enabled = true
				end
				local tween = TweenService:Create(
					blur,
					TweenInfo.new(if want then look.InSeconds else look.OutSeconds, Enum.EasingStyle.Quad),
					{ Size = if want then look.Size else 0 }
				)
				tween.Completed:Connect(function()
					if not on then
						blur.Enabled = false
					end
				end)
				tween:Play()
			end
		end
	end)
end

-- A big menu: a panel with an inner bronze line, corner gems, an optional title plaque and close
-- gem, fitted to the screen, and a small pop each time it becomes Visible. Close it with
-- UiKit.hide(frame) to get the shrink-out (setting Visible = false directly still works).
-- Returns the frame and its scaler (for extra pops).
function UiKit.window(
	parent: Instance,
	size: UDim2,
	position: UDim2,
	anchor: Vector2,
	options: WindowOptions?
): (Frame, Scaler)
	local opts: WindowOptions = options or {}
	local look = Theme.Window
	local frame = UiKit.panel(parent, size, position, anchor)
	frame.Name = opts.name or "Panel"
	frame.BackgroundTransparency = 0.04
	local stroke = frame:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Thickness = 3
		stroke.Transparency = 0
	end

	local bevel = Instance.new("Frame")
	bevel.Name = "Bevel"
	bevel.BackgroundTransparency = 1
	bevel.Size = UDim2.new(1, -10, 1, -10)
	bevel.Position = UDim2.fromOffset(5, 5)
	bevel.Active = false
	UiKit.corner(bevel, 3)
	UiKit.stroke(bevel, Theme.Bronze, 0.1, 1)
	bevel.Parent = frame

	local gemColor = opts.gem or Theme.Ruby
	UiKit.gem(frame, UDim2.fromScale(0, 0), gemColor)
	UiKit.gem(frame, UDim2.fromScale(0, 1), gemColor)
	UiKit.gem(frame, UDim2.fromScale(1, 1), gemColor)
	if not opts.onClose then
		UiKit.gem(frame, UDim2.fromScale(1, 0), gemColor)
	end

	if opts.title then
		local plaque = Instance.new("Frame")
		plaque.Name = "Plaque"
		plaque.AnchorPoint = Vector2.new(0.5, 0.5)
		plaque.Position = UDim2.fromScale(0.5, 0)
		plaque.Size = UDim2.fromOffset(0, look.PlaqueHeight)
		plaque.AutomaticSize = Enum.AutomaticSize.X
		plaque.BackgroundColor3 = look.PlaqueColor
		plaque.BorderSizePixel = 0
		plaque.ZIndex = 5
		UiKit.corner(plaque, 4)
		UiKit.shade(plaque, 0.55)
		UiKit.sheen(UiKit.stroke(plaque, Theme.StrokeColor, 0, 2))
		if size.X.Offset > 0 and size.X.Scale == 0 then
			local cap = Instance.new("UISizeConstraint")
			cap.MaxSize = Vector2.new(math.max(120, size.X.Offset - 70), look.PlaqueHeight)
			cap.Parent = plaque
		end
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 26)
		pad.PaddingRight = UDim.new(0, 26)
		pad.Parent = plaque
		local text = UiKit.label(plaque, opts.title, 20)
		text.Name = "Title"
		text.Size = UDim2.fromScale(0, 1)
		-- measured width: AutomaticSize cut short titles on phones ("The Watcher's...", Asta Part B)
		UiKit.fitWidth(text)
		text.TextColor3 = Theme.Gold
		text.TextStrokeTransparency = 0.3
		text.TextTruncate = Enum.TextTruncate.AtEnd
		text.ZIndex = 5
		local shine = Instance.new("UIGradient")
		shine.Rotation = 90
		shine.Color = ColorSequence.new(Color3.new(1, 1, 0.92), Color3.new(0.8, 0.68, 0.45))
		shine.Parent = text
		UiKit.gem(plaque, UDim2.new(0, -26, 0.5, 0), Theme.Gold, 9).ZIndex = 6
		UiKit.gem(plaque, UDim2.new(1, 26, 0.5, 0), Theme.Gold, 9).ZIndex = 6
		plaque.Parent = frame
	end

	if opts.onClose then
		local onClose = opts.onClose
		local close = UiKit.button(frame, "X", UDim2.fromOffset(38, 38), UDim2.new(1, -2, 0, 2), "Danger")
		close.Name = "Close"
		close.AnchorPoint = Vector2.new(0.5, 0.5)
		close.TextSize = 18
		close.ZIndex = 7
		local corner = close:FindFirstChildOfClass("UICorner")
		if corner then
			corner.CornerRadius = UDim.new(1, 0)
		end
		local closeStroke = close:FindFirstChildOfClass("UIStroke")
		if closeStroke then
			closeStroke.Thickness = 2
			closeStroke.Transparency = 0
		end
		close.Activated:Connect(onClose)
		UiKit.tapPad(close, onClose) -- 28 px on phones (audit 4.12): a 44 px hit area, same look
	end

	local scaler, pop = UiKit.scalerWithValue(frame, opts.fit == false)
	local state: WindowState = { pop = pop, closing = 0 }
	windows[frame] = state
	if opts.blur then
		blurMenus[frame] = true
		startBlur()
	end
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if frame.Visible then
			state.closing += 1
			scaler:pop(look.OpenFrom, look.OpenSeconds)
		end
	end)
	return frame, scaler
end

-- Shrinks a UiKit.window away, then hides it. Anything else just hides.
function UiKit.hide(frame: GuiObject)
	local state = windows[frame]
	if not state or not frame.Visible then
		frame.Visible = false
		return
	end
	state.closing += 1
	local token = state.closing
	local look = Theme.Window
	playUi("Close")
	local tween = TweenService:Create(
		state.pop,
		TweenInfo.new(look.CloseSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Value = look.CloseTo }
	)
	tween.Completed:Connect(function()
		if state.closing == token then
			frame.Visible = false
			state.pop.Value = 1
		end
	end)
	tween:Play()
end

-- A small HUD button can stay small on screen and still be easy to hit (phone audit 4.12: the
-- quest chip, compass strip and XP bar were only 22 px high). Adds an invisible pad centred on
-- `target` that grows past it until its shorter side is at least UiConfig.ButtonFeel.MinTapPx
-- real pixels (every UIScale above it counted), and runs onTap when it is tapped. A tap squishes
-- feelOn (default: target), so an invisible button can squish the bar it covers.
function UiKit.tapPad(target: GuiObject, onTap: () -> (), feelOn: GuiObject?): TextButton
	local pad = Instance.new("TextButton")
	pad.Name = "TapPad"
	pad.BackgroundTransparency = 1
	pad.Text = ""
	pad.AnchorPoint = Vector2.new(0.5, 0.5)
	pad.Position = UDim2.fromScale(0.5, 0.5)
	pad.Size = UDim2.fromScale(1, 1)
	pad.ZIndex = target.ZIndex + 10
	-- ButtonFeel: a press on the pad squishes (and sounds) the target, not the invisible pad.
	local feelTarget = Instance.new("ObjectValue")
	feelTarget.Name = "FeelTarget"
	feelTarget.Value = feelOn or target
	feelTarget.Parent = pad
	pad.Parent = target
	local minPx = UiConfig.ButtonFeel.MinTapPx
	local margin = UiConfig.ButtonFeel.PadMarginPx
	local function fit()
		local scale = 1
		local node: Instance? = target
		while node and not node:IsA("ScreenGui") do
			local ui = node:FindFirstChildOfClass("UIScale")
			if ui then
				scale *= ui.Scale
			end
			node = node.Parent
		end
		if scale <= 0 then
			return
		end
		local size = target.AbsoluteSize
		local extraX = math.max(2 * margin, minPx - size.X)
		local extraY = math.max(2 * margin, minPx - size.Y)
		pad.Size = UDim2.new(1, extraX / scale, 1, extraY / scale)
	end
	target:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	pad.Activated:Connect(onTap)
	return pad
end

-- "12,345"
-- How long a number should roll when it changes by `delta` (Kat 5.12: count-ups scale with the gain,
-- short for a small one, capped for a big one, ease-out onto the final number). 1 -> 0.3 s, 10 -> 0.6 s,
-- 100 -> 0.9 s, 1000+ -> 1.2 s.
function UiKit.countSeconds(delta: number): number
	return math.clamp(0.3 + 0.3 * math.log10(math.max(math.abs(delta), 1)), 0.3, 1.2)
end

function UiKit.thousands(n: number): string
	local s = tostring(math.floor(n))
	local formatted, count = s, 1
	while count > 0 do
		formatted, count = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
	end
	return formatted
end

return UiKit
