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
local DIM = Theme.RowColor
local WORN = Color3.fromRGB(34, 66, 44) -- emerald-lit well
local TABS = { "Weapon", "Shield", "Helmet", "Armor", "Cape", "Amulet", "Ring", "Skin" }

local GearBag = {}

function GearBag.toggle() end

local function button(parent: Instance, text: string, size: UDim2, position: UDim2): TextButton
	return UiKit.button(parent, text, size, position)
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
	open.Visible = not compact -- phones: Gear lives in the Menu sheet

	local setOpen: (boolean) -> ()
	-- Named "Panel": HudVisibility looks for it.
	local panel = UiKit.window(gui, UDim2.fromOffset(WIDTH, HEIGHT), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), {
		title = "Gear",
		onClose = function()
			setOpen(false)
		end,
		gem = Theme.Ruby,
	})
	panel.Visible = false

	local total = text(panel, "", 15, Theme.BodyFont)
	total.Size = UDim2.fromOffset(220, 22)
	total.Position = UDim2.fromOffset(16, 20)
	total.TextColor3 = Theme.Gold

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
			UiKit.style(tab, if slot == current then "Gold" else "Plain")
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
			UiKit.corner(card, 4)
			UiKit.shade(card, 0.7)
			UiKit.sheen(UiKit.stroke(card, rarityColor(item.Rarity), 0, if isWorn then 3 else 2))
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

	setOpen = function(on: boolean)
		if on then
			panel.Visible = true
			-- Zora 2 (Nir's phone video 2.12): the bag opened on an empty Weapons tab ("Nothing yet")
			-- while his first find sat under Shields. Open on the newest find's tab when there is
			-- something new, else stay, unless the current tab is empty and another one isn't.
			local ids = owned(player)
			local newest = ids[#ids]
			local before = seen or #ids
			local function has(slot: string): boolean
				for _, id in ids do
					if GearConfig.Items[id].Slot == slot then
						return true
					end
				end
				return false
			end
			if newest and #ids > before then
				current = GearConfig.Items[newest].Slot
			elseif not has(current) then
				for _, slot in TABS do
					if has(slot) then
						current = slot
						break
					end
				end
			end
			seen = #ids
			badge()
			render()
			MusicDirector.playUi("Whoosh")
		else
			UiKit.hide(panel)
		end
	end
	GearBag.toggle = function()
		setOpen(not panel.Visible)
	end
	open.Activated:Connect(GearBag.toggle)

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
