--!strict
-- Cutscene Designer, client: what a scene puts on the screen. Letterbox bars, fades, spoken lines, the name card and
-- the skip prompt. Plain on purpose: bars, hairlines and real type, no panels. A game restyles it with a theme
-- (fonts, colours, sizes) or replaces a piece by handling the scene's events itself.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Screen = {}
Screen.__index = Screen

export type Theme = {
	lineFont: Font,
	nameFont: Font,
	lineSize: number, -- share of the screen height
	nameSize: number,
	ink: Color3,
	dim: Color3,
	skipText: string,
}

local DEFAULT: Theme = {
	lineFont = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular),
	nameFont = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Light),
	lineSize = 0.034,
	nameSize = 0.1,
	ink = Color3.fromRGB(232, 235, 242),
	dim = Color3.fromRGB(176, 184, 200),
	skipText = "Hold to skip",
}

local function label(parent: Instance, name: string, font: Font, colour: Color3): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.BackgroundTransparency = 1
	text.FontFace = font
	text.TextColor3 = colour
	text.TextScaled = false
	text.TextWrapped = true
	text.RichText = true
	text.Text = ""
	text.TextTransparency = 1
	text.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.5
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Transparency = 1
	stroke.Parent = text
	return text
end

function Screen.new(theme: { [string]: any }?)
	local t = table.clone(DEFAULT) :: any
	for key, value in theme or {} do
		t[key] = value
	end
	local self = setmetatable({}, Screen)
	self.theme = t :: Theme

	-- Bars and fades must reach under the notch and the top bar; text must stay clear of them. Hence two layers.
	local edge = Instance.new("ScreenGui")
	edge.Name = "CutsceneEdge"
	edge.ResetOnSpawn = false
	edge.IgnoreGuiInset = true
	edge.ScreenInsets = Enum.ScreenInsets.None
	edge.ClipToDeviceSafeArea = false
	edge.DisplayOrder = 900
	self.edge = edge

	local function bar(name: string, anchorY: number): Frame
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.BackgroundColor3 = Color3.new(0, 0, 0)
		frame.BorderSizePixel = 0
		frame.AnchorPoint = Vector2.new(0, anchorY)
		frame.Position = UDim2.fromScale(0, anchorY)
		frame.Size = UDim2.fromScale(1, 0)
		frame.Parent = edge
		return frame
	end
	self.top, self.bottom = bar("Top", 0), bar("Bottom", 1)

	local fade = Instance.new("Frame")
	fade.Name = "Fade"
	fade.BackgroundColor3 = Color3.new(0, 0, 0)
	fade.BackgroundTransparency = 1
	fade.BorderSizePixel = 0
	fade.Size = UDim2.fromScale(1, 1)
	fade.ZIndex = 5
	fade.Parent = edge
	self.fadeFrame = fade

	local safe = Instance.new("ScreenGui")
	safe.Name = "CutsceneText"
	safe.ResetOnSpawn = false
	safe.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	safe.DisplayOrder = 901
	self.safe = safe

	local line = label(safe, "Line", t.lineFont, t.ink)
	line.AnchorPoint = Vector2.new(0.5, 1)
	line.Position = UDim2.fromScale(0.5, 0.86)
	line.Size = UDim2.fromScale(0.7, 0.14)
	line.TextYAlignment = Enum.TextYAlignment.Bottom
	self.line = line

	local name = label(safe, "Name", t.nameFont, t.ink)
	name.AnchorPoint = Vector2.new(0.5, 0)
	name.Position = UDim2.fromScale(0.5, 0.24)
	name.Size = UDim2.fromScale(0.9, t.nameSize * 1.3)
	self.name = name

	local sub = label(safe, "NameLine", t.lineFont, t.dim)
	sub.AnchorPoint = Vector2.new(0.5, 0)
	sub.Position = UDim2.fromScale(0.5, 0.24 + t.nameSize * 1.35)
	sub.Size = UDim2.fromScale(0.8, 0.05)
	self.sub = sub

	local skip = label(safe, "Skip", t.lineFont, t.dim)
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Position = UDim2.new(1, -28, 1, -22)
	skip.Size = UDim2.fromOffset(240, 44) -- a 44 px tall touch target
	skip.TextXAlignment = Enum.TextXAlignment.Right
	skip.Text = t.skipText
	skip.Active = true
	self.skip = skip
	local rule = Instance.new("Frame")
	rule.Name = "Progress"
	rule.BackgroundColor3 = t.ink
	rule.BorderSizePixel = 0
	rule.AnchorPoint = Vector2.new(1, 1)
	rule.Position = UDim2.fromScale(1, 1)
	rule.Size = UDim2.fromOffset(0, 1)
	rule.Parent = skip
	self.skipRule = rule

	self.current = nil :: any
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	edge.Parent = playerGui
	safe.Parent = playerGui
	self:resize()
	self.sized = safe:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:resize()
	end)
	return self
end

-- Text is sized from the screen height so a phone and a TV both read; never under 14 px.
function Screen:resize()
	local h = math.max(self.safe.AbsoluteSize.Y, 240)
	self.line.TextSize = math.max(14, math.floor(h * self.theme.lineSize))
	self.sub.TextSize = math.max(14, math.floor(h * self.theme.lineSize * 0.8))
	self.name.TextSize = math.max(24, math.floor(h * self.theme.nameSize))
	self.skip.TextSize = math.max(14, math.floor(h * 0.022))
end

local function tween(object: Instance, time: number, goal: { [string]: any })
	TweenService:Create(object, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

local function show(text: TextLabel, on: boolean, time: number)
	tween(text, time, { TextTransparency = if on then 0 else 1 })
	local stroke = text:FindFirstChildOfClass("UIStroke")
	if stroke then
		tween(stroke, time, { Transparency = if on then 0.35 else 1 })
	end
end

-- share = how much of the screen height each bar covers (0.12 is the usual cinema crop on a 16:9 screen).
function Screen:bars(share: number, time: number?)
	local goal = { Size = UDim2.fromScale(1, share) }
	tween(self.top, time or 0.6, goal)
	tween(self.bottom, time or 0.6, goal)
end

function Screen:fade(to: number, time: number?, colour: Color3?)
	if colour then
		self.fadeFrame.BackgroundColor3 = colour
	end
	tween(self.fadeFrame, time or 0.4, { BackgroundTransparency = 1 - to })
end

-- A spoken line. The words appear by graphemes of the text as displayed, so translated text and rich text tags
-- are never cut in half. `who` is the speaker, shown in the dim colour in front of the line.
function Screen:say(text: string, who: string?, hold: number, started: number)
	self.line.Text = if who and who ~= "" then `<font transparency="0.35">{who}</font>  {text}` else text
	self.line.MaxVisibleGraphemes = 0
	show(self.line, true, 0.15)
	local count = 0
	for _ in utf8.graphemes(self.line.ContentText) do
		count += 1
	end
	self.current = { started = started, hold = hold, count = count, rate = 42 }
end

function Screen:card(name: string, line: string?, time: number?)
	self.name.Text = name
	self.sub.Text = line or ""
	show(self.name, true, time or 0.8)
	show(self.sub, true, (time or 0.8) * 1.4)
end

function Screen:clearCard(time: number?)
	show(self.name, false, time or 0.6)
	show(self.sub, false, time or 0.6)
end

function Screen:skipPrompt(on: boolean)
	show(self.skip, on, 0.2)
end

function Screen:skipProgress(share: number)
	self.skipRule.Size = UDim2.new(math.clamp(share, 0, 1), 0, 0, 1)
end

-- Called every frame with the scene's time.
function Screen:step(t: number)
	local c = self.current
	if not c then
		return
	end
	local age = t - c.started
	self.line.MaxVisibleGraphemes = math.clamp(math.floor(age * c.rate), 0, c.count)
	if age > c.hold then
		show(self.line, false, 0.25)
		self.current = nil
	end
end

function Screen:destroy(time: number?)
	local wait = time or 0
	self.sized:Disconnect()
	if wait > 0 then
		self:bars(0, wait)
		self:fade(0, wait)
		self:clearCard(wait)
		show(self.line, false, wait)
		show(self.skip, false, wait)
	end
	task.delay(wait, function()
		self.edge:Destroy()
		self.safe:Destroy()
	end)
end

return Screen
