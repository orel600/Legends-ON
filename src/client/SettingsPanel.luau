--!strict
-- Settings panel (Gauche): music and effects volume steppers, camera shake on/off, UI size, and a
-- button that shows the controls card. Opened from the Menu button (top-left, always there) or the
-- title screen. Big buttons for phones. On phones (UiKit.compact) Menu opens a small sheet instead:
-- Class / Skills / Party / Quests / Hero (stat points) / Book / Settings, so one button replaces the row of three. Values live in Settings (this session only).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

local Theme = UiConfig.Theme
local WIDTH = 340
local ROW = 46
local SIZES = { "Small", "Normal", "Large" }

local SettingsPanel = {}

local panel: Frame? = nil

local function button(parent: Instance, text: string, size: UDim2, position: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = position
	b.BackgroundColor3 = Color3.fromRGB(50, 50, 64)
	b.AutoButtonColor = true
	b.Font = Theme.Font
	b.TextSize = 18
	b.TextColor3 = Theme.TextColor
	b.Text = text
	UiKit.corner(b, 8)
	b.Parent = parent
	return b
end

function SettingsPanel.open()
	if panel then
		panel.Visible = true
		MusicDirector.playUi("Whoosh")
	end
end

function SettingsPanel.close()
	if panel then
		panel.Visible = false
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
	gear.BackgroundColor3 = Theme.PanelColor
	gear.BackgroundTransparency = 0.2
	UiKit.stroke(gear)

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
				text = "Book",
				run = function()
					LegendsBook.toggle()
				end,
			},
			{ text = "Settings", run = SettingsPanel.open },
		}
		-- Two columns so 8 entries still fit a landscape phone (375 tall) under the Menu button.
		local rows = math.ceil(#entries / 2)
		local sheet = UiKit.panel(gui, UDim2.fromOffset(328, rows * 56 + 12), UDim2.fromOffset(12, 112), Vector2.zero)
		sheet.Name = "MenuSheet"
		sheet.BackgroundTransparency = 0.08
		sheet.Visible = false
		local sheetPop = UiKit.scaler(sheet)
		for index, entry in entries do
			local column = (index - 1) % 2
			local row = (index - 1) // 2
			local item =
				button(sheet, entry.text, UDim2.fromOffset(152, 48), UDim2.fromOffset(8 + column * 160, 8 + row * 56))
			item.TextSize = 22
			item.Activated:Connect(function()
				sheet.Visible = false
				entry.run()
			end)
		end
		gear.Activated:Connect(function()
			if panel and panel.Visible then
				SettingsPanel.close()
				return
			end
			sheet.Visible = not sheet.Visible
			if sheet.Visible then
				sheetPop:pop(0.85, 0.2)
				MusicDirector.playUi("Whoosh")
			end
		end)
	else
		gear.Activated:Connect(SettingsPanel.toggle)
	end

	local p =
		UiKit.panel(gui, UDim2.fromOffset(WIDTH, 60 + ROW * 5 + 60), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	p.Name = "Panel" -- HudVisibility looks for it
	p.BackgroundTransparency = 0.05
	p.Visible = false
	UiKit.scaler(p)
	panel = p

	local title = UiKit.label(p, "SETTINGS", 26)
	title.Size = UDim2.new(1, 0, 0, 40)
	title.Position = UDim2.fromOffset(0, 10)
	title.TextColor3 = Theme.Gold

	local function rowLabel(index: number, text: string): number
		local y = 56 + (index - 1) * ROW
		local label = UiKit.label(p, text, 18, Theme.BodyFont)
		label.Size = UDim2.new(0.45, -16, 0, ROW - 8)
		label.Position = UDim2.fromOffset(16, y)
		label.TextXAlignment = Enum.TextXAlignment.Left
		return y
	end

	-- A 0-10 stepper: [-] value [+]
	local function stepper(index: number, text: string, key: string)
		local y = rowLabel(index, text)
		local value = UiKit.label(p, "", 20)
		value.Size = UDim2.fromOffset(60, ROW - 8)
		value.Position = UDim2.new(1, -16 - 40 - 60, 0, y)
		local minus = button(p, "-", UDim2.fromOffset(40, ROW - 8), UDim2.new(1, -16 - 40 - 60 - 40, 0, y))
		local plus = button(p, "+", UDim2.fromOffset(40, ROW - 8), UDim2.new(1, -16 - 40, 0, y))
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
		local y = rowLabel(3, "Camera shake")
		local toggle = button(p, "", UDim2.fromOffset(140, ROW - 8), UDim2.new(1, -16 - 140, 0, y))
		local function show()
			local on = Settings.get().Shake
			toggle.Text = if on then "On" else "Off"
			toggle.BackgroundColor3 = if on then Color3.fromRGB(60, 120, 70) else Color3.fromRGB(110, 50, 50)
		end
		toggle.Activated:Connect(function()
			Settings.set("Shake", not Settings.get().Shake)
		end)
		Settings.changed:Connect(show)
		show()
	end

	-- UI size: cycles Small / Normal / Large.
	do
		local y = rowLabel(4, "Screen text size")
		local cycle = button(p, "", UDim2.fromOffset(140, ROW - 8), UDim2.new(1, -16 - 140, 0, y))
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
		local y = rowLabel(5, "Controls")
		local show = button(p, "Show", UDim2.fromOffset(140, ROW - 8), UDim2.new(1, -16 - 140, 0, y))
		show.Activated:Connect(function()
			SettingsPanel.close()
			ControlsHints.show()
		end)
	end

	-- A sixth row that exists only where the server allows it (StartOverConfig: Studio, or the
	-- owner's own game): it erases this player's save, for the weekly fresh-eyes session. Hidden
	-- for everyone else, and the server refuses the remote anyway.
	do
		local y = 56 + 5 * ROW
		local label = UiKit.label(p, "Fresh save", 18, Theme.BodyFont)
		label.Size = UDim2.new(0.45, -16, 0, ROW - 8)
		label.Position = UDim2.fromOffset(16, y)
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Visible = false
		local reset = button(p, "Start over", UDim2.fromOffset(140, ROW - 8), UDim2.new(1, -16 - 140, 0, y))
		reset.BackgroundColor3 = Color3.fromRGB(110, 50, 50)
		reset.TextSize = 16
		reset.Visible = false
		reset.Activated:Connect(function()
			SettingsPanel.close()
			StartOver.ask()
		end)
		StartOver.onAvailable(function(allowed: boolean)
			label.Visible = allowed
			reset.Visible = allowed
			-- The panel grows by one row, so the Done button (anchored to the bottom) moves with it.
			p.Size = UDim2.fromOffset(WIDTH, 60 + ROW * (if allowed then 6 else 5) + 60)
		end)
	end

	local close = button(p, "Done", UDim2.fromOffset(160, 42), UDim2.new(0.5, -80, 1, -54))
	close.BackgroundColor3 = Color3.fromRGB(150, 110, 30)
	close.Activated:Connect(SettingsPanel.close)
end

return SettingsPanel
