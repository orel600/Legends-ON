--!strict
-- Coin counter above your health bar (Gauche). Reads ONLY the player's "Coins" attribute that the server's
-- RewardService sets; hidden until it exists. Gains roll the number up, bump the panel and float a
-- "+N"; spending just rolls down.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local UiKit = require(script.Parent.UiKit)

local Config = UiConfig.Coins
local Theme = UiConfig.Theme
local localPlayer = Players.LocalPlayer

local CoinCounter = {}

function CoinCounter.start()
	local gui = UiKit.screen("CoinCounter")
	local compact = UiKit.compact()
	local panelSize = if compact then Config.CompactSize else Config.Size
	local panelPosition = if compact then Config.CompactPosition else Config.Position
	local panel = UiKit.panel(gui, panelSize, panelPosition, Config.Anchor)
	panel.Visible = false
	local pop = UiKit.scaler(panel)

	-- A low-poly "coin": a gold diamond (a rotated square) with a darker rim.
	local coin = Instance.new("Frame")
	coin.Size = UDim2.fromOffset(20, 20)
	coin.Position = UDim2.new(0, 22, 0.5, 0)
	coin.AnchorPoint = Vector2.new(0.5, 0.5)
	coin.Rotation = 45
	coin.BackgroundColor3 = Theme.Gold
	coin.BorderSizePixel = 0
	UiKit.corner(coin, 3)
	UiKit.stroke(coin, Color3.fromRGB(150, 100, 20), 0, 2)
	coin.Parent = panel

	local amount = UiKit.label(panel, "0", 24)
	amount.Size = UDim2.new(1, -46, 1, 0)
	amount.Position = UDim2.fromOffset(40, 0)
	amount.TextXAlignment = Enum.TextXAlignment.Left
	amount.TextColor3 = Theme.Gold

	-- The rolling number is a NumberValue, so a tween drives it.
	local shown = Instance.new("NumberValue")
	shown.Changed:Connect(function(value: number)
		amount.Text = UiKit.thousands(math.round(value))
	end)

	local function floatGain(gain: number)
		local text = UiKit.label(gui, `+{UiKit.thousands(gain)}`, 26)
		text.AnchorPoint = Vector2.new(0, 1)
		text.Size = UDim2.fromOffset(120, 30)
		text.Position = panelPosition + UDim2.fromOffset(panelSize.X.Offset / 2 + 6, 0)
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.TextColor3 = Theme.Gold
		local info = TweenInfo.new(Config.GainSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(text, info, {
			Position = text.Position + UDim2.fromOffset(0, -40),
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		}):Play()
		task.delay(Config.GainSeconds, function()
			text:Destroy()
		end)
	end

	local last: number? = nil
	local function refresh()
		local value = localPlayer:GetAttribute(Config.Attribute)
		if type(value) ~= "number" then
			panel.Visible = false
			return
		end
		panel.Visible = true
		if last == nil then
			shown.Value = value
			amount.Text = UiKit.thousands(value)
		else
			local info =
				TweenInfo.new(UiKit.countSeconds(value - last), Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			TweenService:Create(shown, info, { Value = value }):Play()
			if value > last then
				floatGain(value - last)
				pop:pop(Config.PopScale, 0.25)
			end
		end
		last = value
	end

	localPlayer:GetAttributeChangedSignal(Config.Attribute):Connect(refresh)
	refresh()
end

return CoinCounter
