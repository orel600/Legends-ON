--!strict
-- The Legends Book screen (BookConfig, server BookService): one tab per page, a card per entry
-- (found = name + count, not yet = "???" + a hint), the page's title reward and a Wear button.
-- Reads player attributes BookFound / BookDone / Title; the only thing it sends is BookTitle.
-- Desktop: a "Book" button top-left, second row (under the Invite button). Phones: the Menu sheet has a Book entry.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BookConfig = require(ReplicatedStorage.Shared.Config.BookConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)

local Theme = UiConfig.Theme
local WIDTH, HEIGHT = 640, 380
local TAB_W = 176
local CARD = Vector2.new(206, 70)
local DIM = Color3.fromRGB(50, 50, 64)
local FOUND = Color3.fromRGB(46, 74, 52)
local DONE = Color3.fromRGB(120, 92, 24)

local LegendsBook = {}

-- Opens / closes the book (the phone Menu sheet calls this; set in start).
function LegendsBook.toggle() end

local function parseFound(text: any): { [string]: number }
	local out = {}
	if type(text) == "string" then
		for id, n in string.gmatch(text, "([%w_]+)=(%d+)") do
			out[id] = tonumber(n) or 1
		end
	end
	return out
end

local function parseDone(text: any): { [string]: boolean }
	local out = {}
	if type(text) == "string" then
		for id in string.gmatch(text, "[%w_]+") do
			out[id] = true
		end
	end
	return out
end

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

local function countLine(kind: string, n: number): string
	if kind == "Creature" or kind == "Elite" then
		return `Defeated x{n}`
	elseif kind == "Zone" or kind == "Camp" then
		return "Visited"
	end
	return "Found"
end

function LegendsBook.start()
	local player = Players.LocalPlayer
	local titleRemote = Net.getEvent("BookTitle")
	local gui = UiKit.screen("LegendsBook", 22) -- above the HUD, under Settings (25)
	local compact = UiKit.compact()

	local open = button(gui, "Book", UDim2.fromOffset(90, 44), UDim2.fromOffset(326, 112)) -- under Invite (FriendInvite), right of the Party panel
	open.Name = "OpenBook"
	open.BackgroundColor3 = Theme.PanelColor
	open.BackgroundTransparency = 0.2
	open.Visible = not compact -- phones: Book lives in the Menu sheet
	UiKit.stroke(open)

	local panel = UiKit.panel(gui, UDim2.fromOffset(WIDTH, HEIGHT), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	panel.Name = "Panel" -- HudVisibility looks for it
	panel.BackgroundTransparency = 0.08
	panel.Visible = false
	local pop = UiKit.scaler(panel)

	local heading = text(panel, "LEGENDS BOOK", 26)
	heading.Size = UDim2.fromOffset(260, 36)
	heading.Position = UDim2.fromOffset(16, 8)
	local total = text(panel, "", 18, Theme.BodyFont)
	total.Size = UDim2.fromOffset(220, 36)
	total.Position = UDim2.fromOffset(280, 8)
	total.TextColor3 = Theme.Gold

	local close = button(panel, "X", UDim2.fromOffset(44, 40), UDim2.new(1, -52, 0, 6))
	close.Name = "Close"
	close.BackgroundColor3 = Theme.Red

	-- Page tabs (left)
	local tabs = Instance.new("ScrollingFrame")
	tabs.Name = "Tabs"
	tabs.BackgroundTransparency = 1
	tabs.BorderSizePixel = 0
	tabs.Position = UDim2.fromOffset(10, 52)
	tabs.Size = UDim2.new(0, TAB_W, 1, -62)
	tabs.ScrollBarThickness = 4
	tabs.AutomaticCanvasSize = Enum.AutomaticSize.Y
	tabs.CanvasSize = UDim2.new()
	tabs.Parent = panel
	local tabList = Instance.new("UIListLayout")
	tabList.Padding = UDim.new(0, 6)
	tabList.SortOrder = Enum.SortOrder.LayoutOrder
	tabList.Parent = tabs

	-- Page (right)
	local right = Instance.new("Frame")
	right.Name = "Page"
	right.BackgroundTransparency = 1
	right.Position = UDim2.fromOffset(TAB_W + 20, 52)
	right.Size = UDim2.new(1, -(TAB_W + 30), 1, -62)
	right.Parent = panel

	local reward = text(right, "", 16, Theme.BodyFont)
	reward.Size = UDim2.new(1, -110, 0, 40)
	reward.TextWrapped = true
	reward.TextTruncate = Enum.TextTruncate.None
	reward.TextColor3 = Theme.Gold
	local wear = button(right, "Wear", UDim2.fromOffset(100, 40), UDim2.new(1, -100, 0, 0))
	wear.Name = "Wear"
	wear.TextSize = 16

	local grid = Instance.new("ScrollingFrame")
	grid.Name = "Entries"
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Position = UDim2.fromOffset(0, 48)
	grid.Size = UDim2.new(1, 0, 1, -48)
	grid.ScrollBarThickness = 4
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	grid.Parent = right
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(CARD.X, CARD.Y)
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	local current = 1
	local tabButtons: { TextButton } = {}
	local render: () -> ()

	for index, page in BookConfig.Pages do
		local tab = button(tabs, page.Name, UDim2.new(1, -6, 0, 48), UDim2.new())
		tab.LayoutOrder = index
		tab.TextSize = 16
		tab.TextWrapped = true
		tab.Activated:Connect(function()
			current = index
			render()
		end)
		tabButtons[index] = tab
	end

	render = function()
		local found = parseFound(player:GetAttribute(BookConfig.Attribute))
		local done = parseDone(player:GetAttribute(BookConfig.DoneAttribute))
		local all, have = 0, 0
		for index, page in BookConfig.Pages do
			local n = 0
			for _, entry in page.Entries do
				if found[entry.Id] then
					n += 1
				end
			end
			all += #page.Entries
			have += n
			local tab = tabButtons[index]
			tab.Text = `{page.Name}  {n}/{#page.Entries}`
			tab.BackgroundColor3 = if done[page.Id] then DONE elseif index == current then Theme.PanelColor else DIM
			tab.BorderSizePixel = 0
		end
		total.Text = `{have} / {all} found`

		local page = BookConfig.Pages[current]
		local title = BookConfig.Titles[page.Title]
		local titleText = if title then title.Text else ""
		if done[page.Id] then
			reward.Text = `Complete! Title: "{titleText}"`
			wear.Visible = true
			local wearing = player:GetAttribute("Title") == titleText
			wear.Text = if wearing then "Take off" else "Wear"
			wear:SetAttribute("TitleId", if wearing then "" else page.Title)
		else
			reward.Text = `Fill this page: title "{titleText}" + {page.Coins} coins`
			wear.Visible = false
		end

		for _, child in grid:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		for index, entry in page.Entries do
			local n = found[entry.Id]
			local card = Instance.new("Frame")
			card.LayoutOrder = index
			card.BackgroundColor3 = if n then FOUND else DIM
			card.BorderSizePixel = 0
			UiKit.corner(card, 8)
			card.Parent = grid
			local name = text(card, if n then entry.Name else "???", 18)
			name.Size = UDim2.new(1, -16, 0, 30)
			name.Position = UDim2.fromOffset(8, 6)
			local line = text(card, if n then countLine(entry.Kind, n) else entry.Hint, 14, Theme.BodyFont)
			line.Size = UDim2.new(1, -16, 0, 28)
			line.Position = UDim2.fromOffset(8, 36)
			line.TextWrapped = true
			line.TextTruncate = Enum.TextTruncate.None
			line.TextTransparency = if n then 0 else 0.3
		end
	end

	wear.Activated:Connect(function()
		local id = wear:GetAttribute("TitleId")
		if type(id) == "string" then
			titleRemote:FireServer(id)
		end
	end)

	local function setOpen(on: boolean)
		panel.Visible = on
		if on then
			render()
			pop:pop(0.85, 0.2)
			MusicDirector.playUi("Whoosh")
		end
	end
	LegendsBook.toggle = function()
		setOpen(not panel.Visible)
	end
	open.Activated:Connect(LegendsBook.toggle)
	close.Activated:Connect(function()
		setOpen(false)
	end)

	for _, attribute in { BookConfig.Attribute, BookConfig.DoneAttribute, "Title" } do
		player:GetAttributeChangedSignal(attribute):Connect(function()
			if panel.Visible then
				render()
			end
		end)
	end
end

return LegendsBook
