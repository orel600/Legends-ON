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
local CARD = Vector2.new(200, 70)
-- The page is parchment with ink lettering; found entries are bright vellum, unknown ones sepia.
local FOUND = Color3.fromRGB(250, 238, 206)
local UNKNOWN = Color3.fromRGB(196, 172, 128)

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
	return UiKit.button(parent, text, size, position)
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
	open.Visible = not compact -- phones: Book lives in the Menu sheet

	local setOpen: (boolean) -> ()
	-- Named "Panel": HudVisibility looks for it.
	local panel = UiKit.window(gui, UDim2.fromOffset(WIDTH, HEIGHT), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), {
		title = "Legends Book",
		onClose = function()
			setOpen(false)
		end,
		gem = Theme.Emerald,
		blur = true,
	})
	panel.Visible = false

	local total = text(panel, "", 16, Theme.BodyFont)
	total.Size = UDim2.fromOffset(TAB_W, 22)
	total.Position = UDim2.fromOffset(14, 22)
	total.TextColor3 = Theme.Gold

	-- Page tabs (left)
	local tabs = Instance.new("ScrollingFrame")
	tabs.Name = "Tabs"
	tabs.BackgroundTransparency = 1
	tabs.BorderSizePixel = 0
	tabs.Position = UDim2.fromOffset(12, 50)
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
	right.BackgroundColor3 = Theme.Parchment
	right.BorderSizePixel = 0
	right.Position = UDim2.fromOffset(TAB_W + 20, 26)
	right.Size = UDim2.new(1, -(TAB_W + 32), 1, -38)
	UiKit.corner(right, 4)
	UiKit.shade(right, 0.86)
	UiKit.stroke(right, Theme.Bronze, 0, 2)
	local pagePad = Instance.new("UIPadding")
	pagePad.PaddingTop = UDim.new(0, 10)
	pagePad.PaddingBottom = UDim.new(0, 8)
	pagePad.PaddingLeft = UDim.new(0, 10)
	pagePad.PaddingRight = UDim.new(0, 8)
	pagePad.Parent = right
	right.Parent = panel

	local reward = text(right, "", 16, Theme.BodyFont)
	reward.Size = UDim2.new(1, -110, 0, 40)
	reward.TextWrapped = true
	reward.TextTruncate = Enum.TextTruncate.None
	reward.TextColor3 = Color3.fromRGB(128, 30, 24) -- red ink
	reward.TextStrokeTransparency = 1
	local wear = UiKit.button(right, "Wear", UDim2.fromOffset(100, 40), UDim2.new(1, -100, 0, 0), "Gold")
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
	-- Phone-sized tabs (UiKit.minTap) depend on the screen fit: sized on every open, not at start.
	local function sizeTabs()
		local h = UiKit.minTap(48)
		for _, tab in tabButtons do
			tab.Size = UDim2.new(1, -6, 0, h)
		end
	end
	sizeTabs()
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if panel.Visible then
			sizeTabs()
		end
	end)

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
			UiKit.style(tab, if index == current then "Gold" elseif done[page.Id] then "Good" else "Plain")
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
			card.BackgroundColor3 = if n then FOUND else UNKNOWN
			card.BorderSizePixel = 0
			UiKit.corner(card, 4)
			UiKit.stroke(card, if n then Theme.Emerald else Theme.Bronze, if n then 0.2 else 0.5, if n then 2 else 1)
			card.Parent = grid
			local name = text(card, if n then entry.Name else "???", 18)
			name.Size = UDim2.new(1, -16, 0, 30)
			name.Position = UDim2.fromOffset(8, 6)
			name.TextColor3 = Theme.Ink
			name.TextStrokeTransparency = 1
			local line = text(card, if n then countLine(entry.Kind, n) else entry.Hint, 14, Theme.BodyFont)
			line.Size = UDim2.new(1, -16, 0, 28)
			line.Position = UDim2.fromOffset(8, 36)
			line.TextWrapped = true
			line.TextTruncate = Enum.TextTruncate.None
			line.TextColor3 = if n then Theme.Emerald:Lerp(Theme.Ink, 0.4) else Theme.Ink
			line.TextStrokeTransparency = 1
			line.TextTransparency = if n then 0 else 0.25
		end
	end

	wear.Activated:Connect(function()
		local id = wear:GetAttribute("TitleId")
		if type(id) == "string" then
			titleRemote:FireServer(id)
		end
	end)

	setOpen = function(on: boolean)
		if on then
			panel.Visible = true
			render()
			MusicDirector.playUi("Whoosh")
		else
			UiKit.hide(panel)
		end
	end
	LegendsBook.toggle = function()
		setOpen(not panel.Visible)
	end
	open.Activated:Connect(LegendsBook.toggle)

	for _, attribute in { BookConfig.Attribute, BookConfig.DoneAttribute, "Title" } do
		player:GetAttributeChangedSignal(attribute):Connect(function()
			if panel.Visible then
				render()
			end
		end)
	end
end

return LegendsBook
