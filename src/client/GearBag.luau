--!strict
-- The gear bag (thread "Gauche 5"): every piece of gear you own, one tab per slot, a card per item
-- with its tier colour, name and power. Tap a card = wear it (tap the worn one = take it off).
-- Reads only the attributes GearService sets: GearOwned ("id,id,..."), Gear_<Slot>. Sends only
-- GearEquip (the server checks you own it). Desktop: a "Gear" button next to Book; phones: the
-- Menu sheet's Gear entry. The button shows +N for new items since you last opened the bag.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GearConfig = require(ReplicatedStorage.Shared.Config.GearConfig)
local GearLootConfig = require(ReplicatedStorage.Shared.Config.GearLootConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)

local Theme = UiConfig.Theme
local WIDTH, HEIGHT = 660, 380
local CARD = Vector2.new(200, 92)
local DIM = Color3.fromRGB(46, 46, 58)
local WORN = Color3.fromRGB(40, 70, 52)
local TABS = { "Weapon", "Shield", "Helmet", "Armor", "Cape", "Amulet", "Ring", "Skin" }

local GearBag = {}

function GearBag.toggle() end

local function button(parent: Instance, text: string, size: UDim2, position: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = position
	b.BackgroundColor3 = DIM
	b.AutoButtonColor = true
	b.Font = Theme.Font
	b.TextSize = 18
	b.TextColor3 = Theme.TextColor
	b.Text = text
	UiKit.corner(b, 8)
	b.Parent = parent
	return b
end

local function text(parent: Instance, value: string, size: number, font: Enum.Font?): TextLabel
	local label = UiKit.label(parent, value, size, font)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	return label
end

local function owned(player: Player): { string }
	local out: { string } = {}
	local value = player:GetAttribute("GearOwned")
	if type(value) == "string" then
		for id in string.gmatch(value, "[%w_]+") do
			if GearConfig.Items[id] then
				table.insert(out, id)
			end
		end
	end
	return out
end

local function rank(rarity: string): number
	local look = GearLootConfig.TierLooks[rarity]
	return if look then look.Rank else 0
end

local function rarityColor(rarity: string): Color3
	local r = GearConfig.Rarities[rarity]
	return if r then r.Color else Theme.TextColor
end

function GearBag.start()
	local player = Players.LocalPlayer
	local remote = Net.getEvent("GearEquip")
	local gui = UiKit.screen("GearBag", 22)
	local compact = UiKit.compact()

	local open = button(gui, "Gear", UDim2.fromOffset(90, 44), UDim2.fromOffset(422, 112)) -- right of Book
	open.Name = "OpenGear"
	open.BackgroundColor3 = Theme.PanelColor
	open.BackgroundTransparency = 0.2
	open.Visible = not compact -- phones: Gear lives in the Menu sheet
	UiKit.stroke(open)

	local panel = UiKit.panel(gui, UDim2.fromOffset(WIDTH, HEIGHT), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	panel.Name = "Panel" -- HudVisibility looks for it
	panel.BackgroundTransparency = 0.08
	panel.Visible = false
	local pop = UiKit.scaler(panel)

	local heading = text(panel, "GEAR", 26)
	heading.Size = UDim2.fromOffset(120, 36)
	heading.Position = UDim2.fromOffset(16, 8)
	local total = text(panel, "", 16, Theme.BodyFont)
	total.Size = UDim2.fromOffset(300, 36)
	total.Position = UDim2.fromOffset(130, 8)
	local close = button(panel, "X", UDim2.fromOffset(44, 40), UDim2.new(1, -52, 0, 6))
	close.Name = "Close"

	local tabs = Instance.new("Frame")
	tabs.BackgroundTransparency = 1
	tabs.Position = UDim2.fromOffset(10, 50)
	tabs.Size = UDim2.new(1, -20, 0, 40)
	tabs.Parent = panel
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 4)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabs

	local grid = Instance.new("ScrollingFrame")
	grid.Name = "Items"
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Position = UDim2.fromOffset(10, 98)
	grid.Size = UDim2.new(1, -20, 1, -106)
	grid.ScrollBarThickness = 6
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	grid.Parent = panel
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(CARD.X, CARD.Y)
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	local empty = text(grid, "", 16, Theme.BodyFont)
	empty.Size = UDim2.fromOffset(600, 60)
	empty.TextWrapped = true

	local current = "Weapon"
	-- items owned when you last looked; nil until the saved bag has arrived (no +N for old gear)
	local seen: number? = if player:GetAttribute("GearOwned") ~= nil then #owned(player) else nil
	local tabButtons: { [string]: TextButton } = {}
	local render: () -> ()

	for index, slot in TABS do
		local tab = button(tabs, GearLootConfig.SlotNames[slot] or slot, UDim2.fromOffset(76, 38), UDim2.new())
		tab.LayoutOrder = index
		tab.TextSize = 13
		tab.LineHeight = 0.9
		tab.Activated:Connect(function()
			current = slot
			render()
		end)
		tabButtons[slot] = tab
	end

	local function badge()
		if seen == nil then
			seen = #owned(player)
		end
		local n = #owned(player) - (seen :: number)
		open.Text = if n > 0 then `Gear +{n}` else "Gear"
	end

	render = function()
		local ids = owned(player)
		local counts: { [string]: number } = {}
		for _, id in ids do
			local slot = GearConfig.Items[id].Slot
			counts[slot] = (counts[slot] or 0) + 1
		end
		for slot, tab in tabButtons do
			local n = counts[slot] or 0
			tab.Text = `{GearLootConfig.SlotNames[slot] or slot}\n{n}` -- count on a 2nd line: fits 76 px
			tab.BackgroundColor3 = if slot == current then Theme.PanelColor else DIM
		end
		total.Text = `{#ids} pieces found`

		for _, child in grid:GetChildren() do
			if child:IsA("GuiObject") and child ~= empty then
				child:Destroy()
			end
		end
		local worn = player:GetAttribute(`Gear_{current}`)
		local list: { string } = {}
		for _, id in ids do
			if GearConfig.Items[id].Slot == current then
				table.insert(list, id)
			end
		end
		table.sort(list, function(a: string, b: string): boolean
			local ia, ib = GearConfig.Items[a], GearConfig.Items[b]
			if (a == worn) ~= (b == worn) then
				return a == worn
			end
			if rank(ia.Rarity) ~= rank(ib.Rarity) then
				return rank(ia.Rarity) > rank(ib.Rarity)
			end
			return ia.Name < ib.Name
		end)
		empty.Visible = #list == 0
		empty.Text = if current == "Skin"
			then "Skins are made at the Armory in town."
			else "Nothing yet. Monsters in the wild drop gear: stronger monsters drop rarer gear."
		for index, id in list do
			local item = GearConfig.Items[id]
			local isWorn = id == worn
			local card = Instance.new("TextButton")
			card.Text = ""
			card.AutoButtonColor = true
			card.LayoutOrder = index
			card.BackgroundColor3 = if isWorn then WORN else DIM
			card.BorderSizePixel = 0
			UiKit.corner(card, 8)
			UiKit.stroke(card, rarityColor(item.Rarity), 0, if isWorn then 3 else 2)
			card.Parent = grid
			local name = text(card, item.Name, 17)
			name.Size = UDim2.new(1, -14, 0, 24)
			name.Position = UDim2.fromOffset(8, 4)
			name.TextColor3 = rarityColor(item.Rarity)
			local tier = text(card, if isWorn then `{item.Rarity}  -  WEARING` else item.Rarity, 13, Theme.BodyFont)
			tier.Size = UDim2.new(1, -14, 0, 16)
			tier.Position = UDim2.fromOffset(8, 28)
			tier.TextTransparency = 0.25
			local line = text(card, item.Text, 13, Theme.BodyFont)
			line.Size = UDim2.new(1, -14, 0, 44)
			line.Position = UDim2.fromOffset(8, 45)
			line.TextWrapped = true
			line.TextTruncate = Enum.TextTruncate.AtEnd
			line.TextYAlignment = Enum.TextYAlignment.Top
			card.Activated:Connect(function()
				remote:FireServer(id)
				MusicDirector.playUi("Click")
			end)
		end
	end

	local function setOpen(on: boolean)
		panel.Visible = on
		if on then
			seen = #owned(player)
			badge()
			render()
			pop:pop(0.85, 0.2)
			MusicDirector.playUi("Whoosh")
		end
	end
	GearBag.toggle = function()
		setOpen(not panel.Visible)
	end
	open.Activated:Connect(GearBag.toggle)
	close.Activated:Connect(function()
		setOpen(false)
	end)

	local function changed()
		if panel.Visible then
			seen = #owned(player)
			render()
		end
		badge()
	end
	player:GetAttributeChangedSignal("GearOwned"):Connect(changed)
	for _, slot in TABS do
		player:GetAttributeChangedSignal(`Gear_{slot}`):Connect(changed)
	end
end

return GearBag
