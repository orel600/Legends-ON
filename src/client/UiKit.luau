--!strict
-- Small shared builders for the HUD widgets (Gauche): one ScreenGui per widget, rounded panels,
-- bold labels. Look numbers live in Shared.Config.UiConfig.Theme.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)

local Theme = UiConfig.Theme

local UiKit = {}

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

-- A UIScale on the object, for "pop" tweens without moving the layout.
function UiKit.scaler(parent: Instance): UIScale
	local scale = Instance.new("UIScale")
	scale.Parent = parent
	return scale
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
