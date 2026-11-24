--!strict
-- Small shared builders for the HUD widgets (Gauche): one ScreenGui per widget, rounded panels,
-- bold labels. Look numbers live in Shared.Config.UiConfig.Theme.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local Settings = require(script.Parent.Settings)

local Theme = UiConfig.Theme

local UiKit = {}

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
function UiKit.compact(): boolean
	local camera = workspace.CurrentCamera
	if not camera then
		return false
	end
	local size = camera.ViewportSize
	return UiKit.isTouch() or math.min(size.X, size.Y) < UiConfig.Scaling.CompactShortSide
end

-- A ScreenGui for one widget. Size it with UiKit.scaler on the widget's top frame.
function UiKit.screen(name: string, displayOrder: number?): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = displayOrder or Theme.DisplayOrder
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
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
	UiKit.stroke(frame)
	frame.Parent = parent
	return frame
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

export type Scaler = { pop: (self: Scaler, from: number, seconds: number?) -> () }

-- Fits a widget's top frame to the screen (it scales around its AnchorPoint) and lets it "pop":
-- scaler:pop(1.3) jumps to 1.3x and springs back.
function UiKit.scaler(parent: GuiObject): Scaler
	local ui = Instance.new("UIScale")
	ui.Name = "Fit"
	ui.Parent = parent
	local popValue = Instance.new("NumberValue")
	popValue.Value = 1
	local entry: Scaled = { ui = ui, pop = popValue }
	table.insert(scaled, entry)
	ui.Scale = fit
	popValue.Changed:Connect(function(value: number)
		ui.Scale = fit * value
	end)
	local scaler = {}
	function scaler.pop(_self: Scaler, from: number, seconds: number?)
		popValue.Value = from
		TweenService:Create(popValue, TweenInfo.new(seconds or 0.25, Enum.EasingStyle.Back), { Value = 1 }):Play()
	end
	return scaler :: any
end

-- "12,345"
function UiKit.thousands(n: number): string
	local s = tostring(math.floor(n))
	local formatted, count = s, 1
	while count > 0 do
		formatted, count = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
	end
	return formatted
end

return UiKit
