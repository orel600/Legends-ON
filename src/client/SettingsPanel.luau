--!strict
-- Settings panel (Gauche): music and effects volume steppers, camera shake on/off, UI size, and a
-- button that shows the controls card. Opened from the Menu button (top-left, always there) or the
-- title screen. Big buttons for phones. On phones (UiKit.compact) Menu opens a small sheet instead:
-- Class / Skills / Party / Quests / Hero (stat points) / Gear / Map / Book / Settings, so one button replaces the row of three. Values live in Settings (this session only).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local StatsConfig = require(ReplicatedStorage.Shared.Config.StatsConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local CharacterSelect = require(script.Parent.CharacterSelect)
local ControlsHints = require(script.Parent.ControlsHints)
local LegendsBook = require(script.Parent.LegendsBook)
local GearBag = require(script.Parent.GearBag)
local MusicDirector = require(script.Parent.MusicDirector)
local PartyHud = require(script.Parent.PartyHud)
local QuestTracker = require(script.Parent.QuestTracker)
local Settings = require(script.Parent.Settings)
local SkillLoadout = require(script.Parent.SkillLoadout)
local StartOver = require(script.Parent.StartOver)
local StatsPanel = require(script.Parent.StatsPanel)
local UiKit = require(script.Parent.UiKit)
local WorldMap = require(script.Parent.WorldMap)

local Theme = UiConfig.Theme
local WIDTH = 340
local ROW = 46 -- PC row; phones get taller rows (UiKit.minTap) and the rows scroll
local SIZES = { "Small", "Normal", "Large" }

local SettingsPanel = {}

local panel: Frame? = nil

local function button(parent: Instance, text: string, size: UDim2, position: UDim2): TextButton
	return UiKit.button(parent, text, size, position)
end

-- 5.12 go-live audit (npa-48): unspent stat points were only a small "+N" on the XP bar. The Menu
-- button and its Hero tile now carry the same gold "+N" while points wait.
local function pointsBadge(parent: GuiObject)
	local badge = Instance.new("TextLabel")
	badge.Name = "StatPointsBadge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(1, -2, 0, 2)
	badge.Size = UDim2.fromOffset(28, 20)
	badge.BackgroundColor3 = StatsConfig.BadgeColor
	badge.BorderSizePixel = 0
	badge.Font = Theme.Font
	badge.TextSize = 14
	badge.TextColor3 = Theme.PanelColor
	badge.ZIndex = parent.ZIndex + 5
	badge.Visible = false
	UiKit.corner(badge, 10)
	badge.Parent = parent
	-- go-live run 5.12 (ngl-11): the "spend your hero points" step has no world arrow, so the badge
	-- breathes while points wait (the story line points at Menu > Hero).
	local scale = Instance.new("UIScale")
	scale.Parent = badge
	local pulse = TweenService:Create(
		scale,
		TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Scale = 1.3 }
	)
	local function refresh()
		local points = StatsPanel.points()
		badge.Visible = points > 0
		badge.Text = `+{points}`
		if points > 0 then
			pulse:Play()
		else
			pulse:Cancel()
			scale.Scale = 1
		end
	end
	Players.LocalPlayer:GetAttributeChangedSignal("StatPoints"):Connect(refresh)
	refresh()
end

function SettingsPanel.open()
	if panel then
		panel.Visible = true
		MusicDirector.playUi("Whoosh")
	end
end

function SettingsPanel.close()
	if panel then
		UiKit.hide(panel)
	end
end

function SettingsPanel.toggle()
	if panel and panel.Visible then
		SettingsPanel.close()
	else
		SettingsPanel.open()
	end
end

function SettingsPanel.start()
	local gui = UiKit.screen("SettingsPanel", 25) -- above the title screen (20)

	-- Menu button, top-left under Roblox's own buttons (the Class button sits right of it).
	local gear = button(gui, "Menu", UDim2.fromOffset(70, 44), UDim2.fromOffset(12, 60))
	gear.Name = "SettingsButton"
	pointsBadge(gear)

	-- Phones: Menu opens a sheet under it.
	if UiKit.compact() then
		-- Looked up on tap: these modules set their toggles when they start (some after this one).
		local entries: { { text: string, run: () -> () } } = {
			{
				text = "Class",
				run = function()
					CharacterSelect.toggle()
				end,
			},
			{
				text = "Skills", -- Gauche 4: what goes on the 2 skill buttons
				run = function()
					SkillLoadout.open()
				end,
			},
			{
				text = "Party",
				run = function()
					PartyHud.toggle()
				end,
			},
			{
				text = "Quests",
				run = function()
					QuestTracker.toggle()
				end,
			},
			{
				text = "Hero",
				run = function()
					StatsPanel.open()
				end,
			},
			{
				text = "Gear", -- Gauche 5: the gear bag
				run = function()
					GearBag.toggle()
				end,
			},
			{
				text = "Map", -- the full world map
				run = function()
					WorldMap.open()
				end,
			},
			{
				text = "Book",
				run = function()
					LegendsBook.toggle()
				end,
			},
			{ text = "Settings", run = SettingsPanel.open },
		}
		-- Zora 2 (2.12, Nir: "a plain grid of brown buttons"): a framed sheet of icon tiles, a painted
		-- icon over a short name, 3 columns so 9 still fit a landscape phone under the Menu button.
		-- Icons come from one uploaded sheet (UiConfig.MenuSheet), cut with ImageRect; no id = names only.
		local M = UiConfig.MenuSheet
		local hasIcons = M.Image ~= ""
		local columns = 3
		local rows = math.ceil(#entries / columns)
		local tileW, tileH = M.TileWidth, if hasIcons then M.TileHeight else 48
		local pad, gap = M.Padding, M.Gap
		local sheet = UiKit.panel(
			gui,
			UDim2.fromOffset(pad * 2 + columns * tileW + (columns - 1) * gap, pad * 2 + rows * tileH + (rows - 1) * gap),
			UDim2.fromOffset(12, 112),
			Vector2.zero
		)
		sheet.Name = "MenuSheet"
		sheet.BackgroundTransparency = 0.04
		sheet.Visible = false
		-- corner gems, like the windows (UiKit.window)
		for _, at in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
			UiKit.gem(sheet, UDim2.fromScale(at.X, at.Y), Theme.Ruby, 10)
		end
		local sheetPop = UiKit.scaler(sheet)
		-- Zora 2 (667x375 check): the bottom row ran off the screen. Short screens shrink the tiles.
		local fullH = sheet.Size.Y.Offset
		local tiles: { { item: GuiButton, icon: ImageLabel?, name: TextLabel?, column: number, row: number } } = {}
		local function layout(k: number)
			local w, h = math.floor(tileW * k), math.floor(tileH * k)
			local p, g = math.floor(pad * k), math.max(2, math.floor(gap * k))
			sheet.Size = UDim2.fromOffset(p * 2 + columns * w + (columns - 1) * g, p * 2 + rows * h + (rows - 1) * g)
			for _, t in tiles do
				t.item.Size = UDim2.fromOffset(w, h)
				t.item.Position = UDim2.fromOffset(p + t.column * (w + g), p + t.row * (h + g))
				if t.icon then
					local size = math.floor(M.IconSize * k)
					t.icon.Size = UDim2.fromOffset(size, size)
				end
				if t.name then
					local text = math.max(11, math.floor(M.TextSize * k))
					t.name.TextSize = text
					t.name.Size = UDim2.new(1, -4, 0, text + 2)
				end
			end
		end
		local function fitToScreen()
			local fitScale = sheet:FindFirstChildOfClass("UIScale")
			local scale = if fitScale then fitScale.Scale else 1
			local room = gui.AbsoluteSize.Y - sheet.AbsolutePosition.Y + gui.AbsolutePosition.Y - 6
			local k = if room > 0 then math.clamp(room / (fullH * scale), 0.6, 1) else 1
			layout(k)
		end
		for index, entry in entries do
			local column = (index - 1) % columns
			local row = (index - 1) // columns
			local item = button(
				sheet,
				if hasIcons then "" else entry.text,
				UDim2.fromOffset(tileW, tileH),
				UDim2.fromOffset(pad + column * (tileW + gap), pad + row * (tileH + gap))
			)
			item.Name = entry.text
			item.TextSize = 16
			if entry.text == "Hero" then
				pointsBadge(item)
			end
			local icon: ImageLabel?, name: TextLabel? = nil, nil
			if hasIcons then
				local cell = M.Cell
				local image = Instance.new("ImageLabel")
				icon = image
				image.Name = "Icon"
				image.BackgroundTransparency = 1
				image.Image = M.Image
				image.ImageRectOffset =
					Vector2.new(math.round(column * cell + M.Inset), math.round(row * cell + M.Inset))
				image.ImageRectSize = Vector2.new(cell - M.Inset * 2, cell - M.Inset * 2)
				image.Size = UDim2.fromOffset(M.IconSize, M.IconSize)
				image.AnchorPoint = Vector2.new(0.5, 0)
				image.Position = UDim2.new(0.5, 0, 0, 4)
				image.ScaleType = Enum.ScaleType.Fit
				image.Parent = item
				local caption = UiKit.label(item, entry.text, M.TextSize, Theme.Font)
				name = caption
				caption.Size = UDim2.new(1, -4, 0, M.TextSize + 2)
				caption.AnchorPoint = Vector2.new(0.5, 1)
				caption.Position = UDim2.new(0.5, 0, 1, -3)
				caption.TextColor3 = Theme.TextColor
				caption.TextStrokeTransparency = 0.4
			end
			item.Activated:Connect(function()
				sheet.Visible = false
				entry.run()
			end)
			table.insert(tiles, {
				item = item,
				icon = icon,
				name = name,
				column = column,
				row = row,
			})
		end
		gear.Activated:Connect(function()
			if panel and panel.Visible then
				SettingsPanel.close()
				return
			end
			sheet.Visible = not sheet.Visible
			if sheet.Visible then
				fitToScreen() -- before the pop: the Fit scale is at rest now
				sheetPop:pop(0.85, 0.2)
				MusicDirector.playUi("Whoosh")
			end
		end)
	else
		gear.Activated:Connect(SettingsPanel.toggle)
	end

	-- Phones (phone audit 4.12): row buttons at least MinTapPx real px, so rows grow; the rows sit
	-- in a scroll box and the panel never grows taller than the screen. Sizes depend on the screen fit
	-- and the text-size setting, so layout() runs on every open and when either changes (they were
	-- measured once at start, before the viewport was known: Asta 3, 5.12).
	local TOP = 52
	local rows = 5
	local placers: { (m: { buttonH: number, row: number, stepW: number }) -> () } = {}

	-- Named "Panel": HudVisibility looks for it.
	local p = UiKit.window(
		gui,
		UDim2.fromOffset(WIDTH, TOP + ROW * rows + 62),
		UDim2.fromScale(0.5, 0.5),
		Vector2.new(0.5, 0.5),
		{ title = "Settings", onClose = SettingsPanel.close, gem = Theme.Sapphire, blur = true }
	)
	p.Visible = false
	panel = p

	local rowsBox = Instance.new("ScrollingFrame")
	rowsBox.Name = "Rows"
	rowsBox.BackgroundTransparency = 1
	rowsBox.BorderSizePixel = 0
	rowsBox.Position = UDim2.fromOffset(0, TOP)
	rowsBox.ScrollBarThickness = 8
	rowsBox.ScrollBarImageColor3 = Theme.Gold
	rowsBox.ScrollingDirection = Enum.ScrollingDirection.Y
	rowsBox.Parent = p

	local function rowLabel(index: number, text: string): TextLabel
		local label = UiKit.label(rowsBox, text, 18, Theme.BodyFont)
		label.TextXAlignment = Enum.TextXAlignment.Left
		table.insert(placers, function(m)
			label.Size = UDim2.new(0.45, -16, 0, m.buttonH)
			label.Position = UDim2.fromOffset(16, 4 + (index - 1) * m.row)
		end)
		return label
	end

	-- A right-aligned button in row `index`, `width` design px wide (nil = the stepper width).
	local function rowButton(index: number, text: string, width: number?, fromRight: number?): TextButton
		local b = button(rowsBox, text, UDim2.new(), UDim2.new())
		table.insert(placers, function(m)
			local w = width or m.stepW
			local right = fromRight or 0
			b.Size = UDim2.fromOffset(w, m.buttonH)
			b.Position = UDim2.new(1, -16 - right - w, 0, 4 + (index - 1) * m.row)
		end)
		return b
	end

	-- A 0-10 stepper: [-] value [+]
	local function stepper(index: number, text: string, key: string)
		rowLabel(index, text)
		local value = UiKit.label(rowsBox, "", 20)
		local minus = button(rowsBox, "-", UDim2.new(), UDim2.new())
		local plus = button(rowsBox, "+", UDim2.new(), UDim2.new())
		table.insert(placers, function(m)
			local y = 4 + (index - 1) * m.row
			value.Size = UDim2.fromOffset(60, m.buttonH)
			value.Position = UDim2.new(1, -16 - m.stepW - 60, 0, y)
			minus.Size = UDim2.fromOffset(m.stepW, m.buttonH)
			minus.Position = UDim2.new(1, -16 - m.stepW - 60 - m.stepW, 0, y)
			plus.Size = UDim2.fromOffset(m.stepW, m.buttonH)
			plus.Position = UDim2.new(1, -16 - m.stepW, 0, y)
		end)
		local function show()
			local level = (Settings.get() :: any)[key]
			value.Text = if level == 0 then "Off" else tostring(level)
		end
		minus.Activated:Connect(function()
			Settings.set(key, math.max(0, (Settings.get() :: any)[key] - 1))
			MusicDirector.playUi("Coins")
		end)
		plus.Activated:Connect(function()
			Settings.set(key, math.min(10, (Settings.get() :: any)[key] + 1))
			MusicDirector.playUi("Coins")
		end)
		Settings.changed:Connect(show)
		show()
	end

	stepper(1, "Music", "Music")
	stepper(2, "Effects", "Effects")

	-- Camera shake: one toggle button.
	do
		rowLabel(3, "Camera shake")
		local toggle = rowButton(3, "", 140)
		local function show()
			local on = Settings.get().Shake
			toggle.Text = if on then "On" else "Off"
			UiKit.style(toggle, if on then "Good" else "Danger")
		end
		toggle.Activated:Connect(function()
			Settings.set("Shake", not Settings.get().Shake)
		end)
		Settings.changed:Connect(show)
		show()
	end

	-- UI size: cycles Small / Normal / Large.
	do
		rowLabel(4, "Screen text size")
		local cycle = rowButton(4, "", 140)
		local function show()
			cycle.Text = Settings.get().UiSize
		end
		cycle.Activated:Connect(function()
			local index = table.find(SIZES, Settings.get().UiSize) or 2
			Settings.set("UiSize", SIZES[index % #SIZES + 1])
		end)
		Settings.changed:Connect(show)
		show()
	end

	do
		rowLabel(5, "Controls")
		local show = rowButton(5, "Show", 140)
		show.Activated:Connect(function()
			SettingsPanel.close()
			ControlsHints.show()
		end)
	end

	local done = button(p, "Done", UDim2.new(), UDim2.new())
	UiKit.style(done, "Gold")
	done.Activated:Connect(SettingsPanel.close)

	local function layout()
		local m = { buttonH = UiKit.minTap(ROW - 8), row = 0, stepW = UiKit.minTap(40) }
		m.row = m.buttonH + 8
		local doneH = UiKit.minTap(42)
		local bottom = doneH + 20
		for _, place in placers do
			place(m)
		end
		done.Size = UDim2.fromOffset(160, doneH)
		done.Position = UDim2.new(0.5, -80, 1, -12 - doneH)
		local canvas = 4 + m.row * rows
		local want = TOP + canvas + bottom
		local camera = workspace.CurrentCamera
		local scale = Settings.uiScale()
		local height = want
		if camera and scale > 0 and camera.ViewportSize.Y > 100 then
			local room = (camera.ViewportSize.Y - 70) / scale -- top bar + a margin
			height = math.min(want, math.max(TOP + m.row * 2 + bottom, room))
		end
		p.Size = UDim2.fromOffset(WIDTH, height)
		rowsBox.Size = UDim2.new(1, 0, 1, -(TOP + bottom))
		rowsBox.CanvasSize = UDim2.fromOffset(0, canvas)
	end

	-- A sixth row that exists only where the server allows it (StartOverConfig: Studio, or the
	-- owner's own game): it erases this player's save, for the weekly fresh-eyes session. Hidden
	-- for everyone else, and the server refuses the remote anyway.
	do
		local label = rowLabel(6, "Fresh save")
		label.Visible = false
		local reset = rowButton(6, "Start over", 140)
		UiKit.style(reset, "Danger") -- Nir's button styles (UiKit.style), not a hand-set colour
		reset.TextSize = 16
		reset.Visible = false
		reset.Activated:Connect(function()
			SettingsPanel.close()
			StartOver.ask()
		end)
		StartOver.onAvailable(function(allowed: boolean)
			label.Visible = allowed
			reset.Visible = allowed
			rows = if allowed then 6 else 5
			layout()
		end)
	end

	layout()
	p:GetPropertyChangedSignal("Visible"):Connect(function()
		if p.Visible then
			layout()
			rowsBox.CanvasPosition = Vector2.zero -- always open at the top
		end
	end)
	-- Only when the fit really changed (a volume tap also fires `changed`, mid-press: moving the
	-- buttons then would fight ButtonFeel's squish).
	local lastScale = Settings.uiScale()
	Settings.changed:Connect(function()
		local scale = Settings.uiScale()
		if scale ~= lastScale then
			lastScale = scale
			layout()
		end
	end)
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
	end
end

return SettingsPanel
