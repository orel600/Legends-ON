--!strict
-- Wood and stone on screen: a small panel to the right of the coin counter (above it on phones), from the player attributes
-- "Wood" / "Stone" that the server's GatherService sets. Hidden until you own some, and only in the
-- lobby (Zone Town / Meadow). Each gain pops the panel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GatherConfig = require(ReplicatedStorage.Shared.Config.GatherConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local UiKit = require(script.Parent.UiKit)

local Coins = UiConfig.Coins
local HEIGHT = 38
local GAP = 8 -- pixels between the coin panel and this one

local GatherBag = {}

function GatherBag.start()
	local player = Players.LocalPlayer
	local gui = UiKit.screen("GatherBag")
	-- Same row as the coins (bottom centre), just right of them. On a phone that spot is under the
	-- attack buttons, so the bag sits centred just above the coins instead (Grey 2).
	local compact = UiKit.compact()
	local position = if compact
		then Coins.Position - UDim2.fromOffset(0, Coins.Size.Y.Offset + GAP)
		else Coins.Position + UDim2.fromOffset(Coins.Size.X.Offset / 2 + GAP, 0)
	local anchor = if compact then Vector2.new(0.5, 1) else Vector2.new(0, 1)
	local panel = UiKit.panel(gui, UDim2.fromOffset(0, HEIGHT), position, anchor)
	panel.AutomaticSize = Enum.AutomaticSize.X
	panel.Visible = false
	local pop = UiKit.scaler(panel)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = panel
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 12)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = panel

	local labels: { [string]: TextLabel } = {}
	local last: { [string]: number } = {}
	for index, item in GatherConfig.ItemOrder do
		local info = GatherConfig.Items[item]
		local label = UiKit.label(panel, "", 20)
		label.LayoutOrder = index
		label.AutomaticSize = Enum.AutomaticSize.X
		label.Size = UDim2.fromScale(0, 1)
		label.TextColor3 = info.Color
		labels[item] = label
	end

	local function refresh()
		local zone = player:GetAttribute("Zone")
		local any = false
		local gained = false
		for _, item in GatherConfig.ItemOrder do
			local raw = player:GetAttribute(item)
			local count = if type(raw) == "number" then raw else 0
			local label = labels[item]
			label.Visible = count > 0
			label.Text = `{GatherConfig.Items[item].Icon} {UiKit.thousands(count)}`
			if count > 0 then
				any = true
			end
			if last[item] and count > last[item] then
				gained = true
			end
			last[item] = count
		end
		panel.Visible = any and WorldZones.isOverworld(zone)
		if gained and panel.Visible then
			pop:pop(1.15, 0.2)
		end
	end

	for _, item in GatherConfig.ItemOrder do
		player:GetAttributeChangedSignal(item):Connect(refresh)
	end
	player:GetAttributeChangedSignal("Zone"):Connect(refresh)
	refresh()
end

return GatherBag
