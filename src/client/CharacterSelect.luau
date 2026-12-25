--!strict
-- Class select screen (docs/concept/character-select-v1.md §6; showcase redesign 3.12, Nir: "too
-- plain, not special"). Left: the five classes. Middle: the player's own avatar holding that class's
-- weapon in 3D (ClassPreview). Right: role, difficulty, stat pips, three strengths and a big
-- "Play as ..." button in the class colour. Tap a class to look, tap the button to pick.
-- Sends a "choose class" intent only; the server decides and answers { ok, reason }. The pick moment:
-- flash, ring, power pose, anvil sound, and a class-colour glow on the new character in the world.
-- Look numbers: CharacterSelectConfig.Look. English text.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CharacterSelectConfig = require(ReplicatedStorage.Shared.Config.CharacterSelectConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local SelectChoices = require(ReplicatedStorage.Shared.SelectChoices)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local UiKit = require(script.Parent.UiKit) -- Gauche: rounded panels, class colours, gold selection
local RunView = require(script.Parent.RunView)
local ClassPreview = require(script.Parent.ClassPreview)
local MusicDirector = require(script.Parent.MusicDirector)

local localPlayer = Players.LocalPlayer
local Theme = UiConfig.Theme
local Look = CharacterSelectConfig.Look

local CharacterSelect = {}

local SELECTED = Color3.fromRGB(70, 50, 28) -- warm gold-lit wood
local NORMAL = Theme.RowColor
local TOP = 30 -- content starts under the title plaque
local PAD = 12
local GLOW_TRANSPARENCY = { 0.9, 0.86, 0.82, 0.78 } -- outer to inner discs behind the hero

local function classColor(id: string): Color3
	return UiConfig.ClassColors[id] or Theme.Gold
end

local function infoFor(id: string?): CharacterSelectConfig.ClassInfo?
	for _, entry in CharacterSelectConfig.Classes do
		if entry.Id == id then
			return entry
		end
	end
	return nil
end

local function text(parent: Instance, value: string, size: UDim2, position: UDim2, textSize: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = size
	label.Position = position
	label.Font = Theme.BodyFont
	label.TextSize = textSize
	label.TextWrapped = true
	label.TextColor3 = Theme.TextColor
	label.TextStrokeTransparency = 0.5
	label.Text = value
	label.Parent = parent
	return label
end

local function circle(parent: Instance, color: Color3, transparency: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

local function tween(object: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
		:Play()
end

-- May the panel be opened now? (start area, or the room-transition pause when Q3 = BetweenRooms)
local function canOpen(): boolean
	local state = RunView.state() -- only the run's own players are held to the run's rules
	if state == nil or state == "Idle" then
		return true
	end
	-- Same rule as the server (WaveDirector.isRoomTransitionPause): only the pause before the first
	-- wave of a new room.
	if SelectChoices.get().WhereSwitch ~= "BetweenRooms" or state ~= "Pause" then
		return false
	end
	local wave = ReplicatedStorage:GetAttribute("Stage_Wave")
	if type(wave) ~= "number" or wave <= 1 or not WaveConfig.Waves[wave] then
		return false
	end
	return WaveConfig.Waves[wave].Room ~= WaveConfig.Waves[wave - 1].Room
end

-- Opens / closes the class panel (the phone Menu sheet calls this; set in start).
function CharacterSelect.toggle() end

function CharacterSelect.start()
	local selectRemote = Net.getFunction("KitSelect")

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "CharacterSelect"
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = 10 -- above the HUD (4) and the touch buttons (5) while open
	UiKit.dressFonts(screenGui)

	-- right of the Menu button (SettingsPanel)
	local openButton = UiKit.button(screenGui, "Class", UDim2.fromOffset(120, 44), UDim2.fromOffset(90, 60))
	openButton.Name = "OpenClass"

	local arrivalPick = false
	local openCount = 0 -- bumped on every open/close, so a late auto-close never hides a newer open
	local closePanel: () -> () = function() end

	-- Sizes itself to the screen (layout below), so no UiKit fit scale; it still pops open.
	local panel = UiKit.window(
		screenGui,
		UDim2.fromOffset(Look.MaxWidth, Look.MaxHeight),
		UDim2.fromScale(0.5, 0.5),
		Vector2.new(0.5, 0.5),
		{
			title = "Choose Your Class",
			fit = false,
			onClose = function()
				closePanel()
			end,
		}
	)
	panel.Visible = false
	local closeGem = panel:FindFirstChild("Close") :: GuiObject?

	-- ── left: the class list
	local list = Instance.new("Frame")
	list.Name = "Classes"
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(PAD, TOP)
	list.Parent = panel
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 6)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = list

	-- ── middle: the hero
	local heroBox = Instance.new("Frame")
	heroBox.Name = "Hero"
	heroBox.BackgroundColor3 = Theme.RowColor
	heroBox.BorderSizePixel = 0
	heroBox.ClipsDescendants = true
	heroBox.Parent = panel
	UiKit.corner(heroBox, 6)
	local heroStroke = UiKit.stroke(heroBox, Theme.Bronze, 0.1, 2)
	local glows: { Frame } = {}
	for index, transparency in GLOW_TRANSPARENCY do
		local glow = circle(heroBox, Theme.Gold, transparency)
		glow.Name = `Glow{index}`
		table.insert(glows, glow)
	end
	local floor = circle(heroBox, Color3.new(0, 0, 0), 0.45)
	floor.Name = "Floor"
	floor.Position = UDim2.fromScale(0.5, 0.9)
	floor.Size = UDim2.new(0.62, 0, 0, 16)
	local floorRing = Instance.new("UIStroke")
	floorRing.Thickness = 2
	floorRing.Transparency = 0.3
	floorRing.Parent = floor
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "View"
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.ZIndex = 2
	viewport.Parent = heroBox
	local preview = ClassPreview.new(viewport)
	local ring = circle(heroBox, Color3.new(1, 1, 1), 1)
	ring.Name = "Ring"
	ring.ZIndex = 3
	ring.Position = UDim2.fromScale(0.5, 0.5)
	local ringStroke = Instance.new("UIStroke")
	ringStroke.Thickness = 4
	ringStroke.Transparency = 1
	ringStroke.Parent = ring
	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.ZIndex = 4
	flash.Parent = heroBox
	local party = text(heroBox, "", UDim2.new(1, -12, 0, 24), UDim2.fromOffset(6, 38), 12) -- under Message
	party.Name = "Party"
	party.ZIndex = 5
	party.TextScaled = true
	party.TextColor3 = Theme.MutedText
	local partyLimit = Instance.new("UITextSizeConstraint")
	partyLimit.MaxTextSize = 12
	partyLimit.MinTextSize = 9
	partyLimit.Parent = party
	-- top of the hero box (Asta: at the bottom it sat on the hero's feet); ClassPreview leaves room
	local message = text(heroBox, "", UDim2.new(1, -12, 0, 34), UDim2.fromOffset(6, 4), 13)
	message.Name = "Message"
	message.ZIndex = 5
	message.TextColor3 = Theme.Gold
	message.TextStrokeTransparency = 0.2
	local banner = text(heroBox, "", UDim2.new(1, -16, 0, 34), UDim2.fromScale(0.5, 0.5), 24)
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0.5) -- the pop grows from the middle (was cut on the left)
	banner.ZIndex = 6
	banner.Font = Theme.Font
	banner.TextScaled = true
	banner.TextStrokeTransparency = 0
	banner.TextTransparency = 1
	banner.TextStrokeColor3 = Color3.new(0, 0, 0)
	local bannerScale = Instance.new("UIScale")
	bannerScale.Parent = banner

	-- ── right: the class card
	local info = Instance.new("Frame")
	info.Name = "Info"
	info.BackgroundTransparency = 1
	info.Parent = panel
	local nameLabel = text(info, "", UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 0), 28)
	nameLabel.Name = "ClassName"
	nameLabel.Font = Theme.Font
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.TextScaled = true
	nameLabel.TextStrokeTransparency = 0.2
	local nameLimit = Instance.new("UITextSizeConstraint")
	nameLimit.MaxTextSize = 28
	nameLimit.MinTextSize = 16
	nameLimit.Parent = nameLabel

	local function chip(name: string, x: number): (Frame, TextLabel)
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.Position = UDim2.fromOffset(x, 33)
		frame.Size = UDim2.fromOffset(0, 20)
		frame.AutomaticSize = Enum.AutomaticSize.X
		frame.BorderSizePixel = 0
		frame.Parent = info
		UiKit.corner(frame, 10)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 9)
		pad.PaddingRight = UDim.new(0, 9)
		pad.Parent = frame
		local label = UiKit.label(frame, "", 12, Theme.Font)
		label.Size = UDim2.fromScale(0, 1)
		label.AutomaticSize = Enum.AutomaticSize.X
		label.TextColor3 = Theme.Ink
		label.TextStrokeTransparency = 1
		return frame, label
	end
	local roleChip, roleText = chip("Role", 0)
	local chipRow = Instance.new("UIListLayout") -- not inside the window frame itself (UiKit rule)
	chipRow.FillDirection = Enum.FillDirection.Horizontal
	chipRow.Padding = UDim.new(0, 6)
	local chips = Instance.new("Frame")
	chips.Name = "Chips"
	chips.BackgroundTransparency = 1
	chips.Position = UDim2.fromOffset(0, 33)
	chips.Size = UDim2.new(1, 0, 0, 20)
	chips.Parent = info
	chipRow.Parent = chips
	roleChip.Parent = chips
	local diffChip, diffText = chip("Difficulty", 0)
	diffChip.Parent = chips

	-- stat rows: label + 5 pips
	type StatRow = { frame: Frame, pips: { Frame } }
	local statRows: { StatRow } = {}
	for index, label in Look.StatLabels do
		local row = Instance.new("Frame")
		row.Name = `Stat_{label}`
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 17)
		row.Position = UDim2.fromOffset(0, 58 + (index - 1) * 19)
		row.Parent = info
		local caption = text(row, label, UDim2.new(0, 66, 1, 0), UDim2.fromOffset(0, 0), 13)
		caption.TextXAlignment = Enum.TextXAlignment.Left
		caption.TextColor3 = Theme.MutedText
		local pips: { Frame } = {}
		for pip = 1, 5 do
			local box = Instance.new("Frame")
			box.Name = `Pip{pip}`
			box.AnchorPoint = Vector2.new(0, 0.5)
			box.Position = UDim2.new((pip - 1) / 5, 70 - (pip - 1) / 5 * 72, 0.5, 0)
			box.Size = UDim2.new(0.2, -72 / 5 - 4, 0, 10)
			box.BorderSizePixel = 0
			box.Parent = row
			UiKit.corner(box, 3)
			UiKit.stroke(box, Color3.new(0, 0, 0), 0.5, 1)
			table.insert(pips, box)
		end
		table.insert(statRows, { frame = row, pips = pips })
	end

	-- strengths: a small class-colour diamond + a line
	type Strength = { frame: Frame, gem: Frame, label: TextLabel }
	local strengths: { Strength } = {}
	for index = 1, 3 do
		local row = Instance.new("Frame")
		row.Name = `Strength{index}`
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 16)
		row.Parent = info
		local gem = Instance.new("Frame")
		gem.AnchorPoint = Vector2.new(0.5, 0.5)
		gem.Position = UDim2.new(0, 6, 0.5, 0)
		gem.Size = UDim2.fromOffset(7, 7)
		gem.Rotation = 45
		gem.BorderSizePixel = 0
		gem.Parent = row
		local line = text(row, "", UDim2.new(1, -18, 1, 0), UDim2.fromOffset(18, 0), 14)
		line.TextXAlignment = Enum.TextXAlignment.Left
		line.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 14
		limit.MinTextSize = 10
		limit.Parent = line
		table.insert(strengths, { frame = row, gem = gem, label = line })
	end

	local playButton = UiKit.button(info, "", UDim2.new(1, 0, 0, 42), UDim2.fromScale(0, 1), "Gold")
	playButton.Name = "Play"
	playButton.AnchorPoint = Vector2.new(0.5, 1) -- the pop grows from the middle, inside the panel
	playButton.Position = UDim2.fromScale(0.5, 1)
	playButton.TextScaled = true
	local playLimit = Instance.new("UITextSizeConstraint")
	playLimit.MaxTextSize = 20
	playLimit.MinTextSize = 12
	playLimit.Parent = playButton
	local playPad = Instance.new("UIPadding")
	playPad.PaddingLeft = UDim.new(0, 10)
	playPad.PaddingRight = UDim.new(0, 10)
	playPad.PaddingTop = UDim.new(0, 8)
	playPad.PaddingBottom = UDim.new(0, 8)
	playPad.Parent = playButton
	local playScale = Instance.new("UIScale")
	playScale.Parent = playButton

	-- ── state
	local previewId: string = Look.FirstPreview
	local busy = false
	type Row = { button: TextButton, stroke: UIStroke, tick: TextLabel, info: CharacterSelectConfig.ClassInfo }
	local rows: { Row } = {}

	local function currentClass(): string?
		-- Asta (PR #164): a new player already has the server's default class (Tank), so on the
		-- arrival pick nothing counts as played yet: every class shows "Play as ...", Tank too.
		if arrivalPick then
			return nil
		end
		local current = localPlayer:GetAttribute("Class")
		return if type(current) == "string" and current ~= "" then current else nil
	end

	local function refreshCard()
		local entry = infoFor(previewId)
		if not entry then
			return
		end
		local color = classColor(entry.Id)
		nameLabel.Text = entry.Name
		nameLabel.TextColor3 = color
		roleChip.BackgroundColor3 = color
		roleText.Text = string.upper(entry.Role)
		diffChip.BackgroundColor3 = Look.DifficultyColors[entry.Difficulty] or Theme.Gold
		diffText.Text = string.upper(entry.Difficulty)
		local ratings = entry.Ratings :: { [string]: number }
		for index, row in statRows do
			local value = ratings[Look.StatLabels[index]] or 0
			for pip, box in row.pips do
				box.BackgroundColor3 = if pip <= value then color else Color3.fromRGB(46, 36, 28)
			end
		end
		for index, strength in strengths do
			strength.label.Text = entry.Strengths[index] or ""
			strength.gem.BackgroundColor3 = color
		end
		local playing = currentClass() == entry.Id
		if playing then
			UiKit.style(playButton, "Off")
			playButton.Text = "✓  PLAYING"
		elseif not entry.Available then
			UiKit.style(playButton, "Off")
			playButton.Text = "COMING SOON"
		else
			UiKit.style(playButton, "Gold")
			playButton.BackgroundColor3 = color
			playButton.TextColor3 = Theme.Ink
			playButton.Text = `PLAY AS {string.upper(entry.Name)}`
		end
		heroStroke.Color = color
		floorRing.Color = color
		for _, glow in glows do
			glow.BackgroundColor3 = color
		end
		for _, row in rows do
			local selected = row.info.Id == previewId
			local mine = row.info.Id == currentClass()
			row.button.BackgroundColor3 = if selected then SELECTED else NORMAL
			row.stroke.Color = if selected then classColor(row.info.Id) else Theme.Bronze
			row.stroke.Thickness = if selected then 2.5 else 1.5
			row.stroke.Transparency = if selected then 0 else 0.3
			row.tick.Visible = mine
		end
	end

	local function showClass(id: string)
		previewId = id
		refreshCard()
		preview:show(id, classColor(id))
	end

	for index, entry in CharacterSelectConfig.Classes do
		local button = Instance.new("TextButton")
		button.Name = entry.Id
		button.LayoutOrder = index
		button.Text = ""
		button.AutoButtonColor = true
		button.BackgroundColor3 = NORMAL
		button.BorderSizePixel = 0
		button.Parent = list
		UiKit.corner(button, 6)
		UiKit.shade(button, 0.7)
		local stroke = UiKit.stroke(button, Theme.Bronze, 0.3, 1.5)
		local band = Instance.new("Frame")
		band.Name = "Band"
		band.BorderSizePixel = 0
		band.Size = UDim2.new(0, 5, 1, -10)
		band.Position = UDim2.fromOffset(5, 5)
		band.BackgroundColor3 = classColor(entry.Id)
		UiKit.corner(band, 2)
		band.Parent = button
		local nameText = text(button, entry.Name, UDim2.new(1, -36, 0.55, 0), UDim2.fromOffset(16, 2), 16)
		nameText.Font = Theme.Font
		nameText.TextXAlignment = Enum.TextXAlignment.Left
		nameText.TextYAlignment = Enum.TextYAlignment.Bottom
		nameText.TextColor3 = classColor(entry.Id)
		nameText.TextScaled = true
		local nameFit = Instance.new("UITextSizeConstraint")
		nameFit.MaxTextSize = 16
		nameFit.MinTextSize = 11
		nameFit.Parent = nameText
		local roleLabel = text(button, entry.Role, UDim2.new(1, -36, 0.4, 0), UDim2.new(0, 16, 0.55, 0), 12)
		roleLabel.TextXAlignment = Enum.TextXAlignment.Left
		roleLabel.TextYAlignment = Enum.TextYAlignment.Top
		roleLabel.TextColor3 = Theme.MutedText
		local tick = text(button, "✓", UDim2.fromOffset(20, 20), UDim2.new(1, -24, 0.5, -10), 16)
		tick.Name = "Tick"
		tick.TextColor3 = Theme.Gold
		tick.Visible = false
		table.insert(rows, { button = button, stroke = stroke, tick = tick, info = entry })
		button.Activated:Connect(function()
			if busy or previewId == entry.Id then
				return
			end
			message.Text = if arrivalPick then message.Text else ""
			showClass(entry.Id)
		end)
	end

	-- Panel and column sizes follow the screen: on every open and on every resize.
	local function layout()
		local screen = screenGui.AbsoluteSize
		if screen.X <= 0 then
			return
		end
		-- margins leave room for the corner gems and the X (Asta: X cut on iphone_17_pro)
		local width = math.min(Look.MaxWidth, screen.X - 48)
		local height = math.min(Look.MaxHeight, screen.Y - 44)
		panel.Size = UDim2.fromOffset(width, height)
		local compact = width < Look.CompactWidth
		local listWidth = if compact then Look.ListWidthCompact else Look.ListWidth
		local heroWidth = if compact then Look.HeroWidthCompact else Look.HeroWidth
		local inner = height - TOP - PAD
		list.Size = UDim2.fromOffset(listWidth, inner)
		local rowHeight = math.floor((inner - 4 * listLayout.Padding.Offset) / 5)
		for _, row in rows do
			row.button.Size = UDim2.new(1, 0, 0, rowHeight)
		end
		heroBox.Position = UDim2.fromOffset(PAD + listWidth + 10, TOP)
		heroBox.Size = UDim2.fromOffset(heroWidth, inner)
		local glowSizes = { 1.5, 1.15, 0.85, 0.6 }
		for index, glow in glows do
			local s = heroWidth * glowSizes[index]
			glow.Size = UDim2.fromOffset(s, s)
			glow.Position = UDim2.fromScale(0.5, 0.5)
		end
		local infoX = PAD + listWidth + 10 + heroWidth + 14
		info.Position = UDim2.fromOffset(infoX, TOP)
		info.Size = UDim2.fromOffset(width - infoX - PAD, inner)
		-- strengths go under the stats; on a short panel only as many as fit above the button
		local y = 58 + #statRows * 19 + 2 -- Asta recheck: all 3 strengths fit at phone height
		local room = inner - 42 - 6
		for _, strength in strengths do
			strength.frame.Position = UDim2.fromOffset(0, y)
			strength.frame.Visible = y + 16 <= room
			y += 17
		end
		preview:reframe()
	end
	screenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	local function refreshAvatar()
		preview:refreshAvatar()
		preview:show(previewId, classColor(previewId))
	end

	local function openWith(id: string?)
		showClass(id or currentClass() or (function(): string
			local last = localPlayer:GetAttribute("LastClass")
			return if type(last) == "string" and infoFor(last) then last else Look.FirstPreview
		end)())
		panel.Visible = true
		layout()
		refreshAvatar()
	end

	-- the pick moment
	local glowUntil = 0
	local glowColor = Theme.Gold
	local pickedAt, spawnedAt, respawnWanted = 0, 0, false
	local function celebrate(entry: CharacterSelectConfig.ClassInfo)
		local color = classColor(entry.Id)
		MusicDirector.playUi("ForgeUp")
		preview:powerPose()
		flash.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.6)
		flash.BackgroundTransparency = 0.15
		tween(flash, 0.45, { BackgroundTransparency = 1 })
		local start = math.max(heroBox.AbsoluteSize.X * 0.2, 20)
		ring.Size = UDim2.fromOffset(start, start)
		ringStroke.Color = color
		ringStroke.Transparency = 0
		local finish = heroBox.AbsoluteSize.Y * 1.4
		tween(ring, 0.55, { Size = UDim2.fromOffset(finish, finish) })
		tween(ringStroke, 0.55, { Transparency = 1 })
		banner.Text = `{string.upper(entry.Name)}!`
		banner.TextColor3 = color
		banner.TextTransparency = 0
		bannerScale.Scale = 1.25 -- a smaller pop: at 1.8 long names ran past the hero box
		tween(bannerScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		task.delay(Look.CelebrateSeconds - 0.3, function()
			tween(banner, 0.3, { TextTransparency = 1 })
		end)
		playScale.Scale = 1.08
		tween(playScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		-- the hero in the world glows in the class colour when the panel closes (glowOnClose)
		glowColor = color
		glowUntil = os.clock() + 8
	end

	-- Asta (PR #164): the glow used to start on respawn and was over before the panel closed. Now it
	-- starts as the panel goes, on the new hero (waits briefly for the server's respawn).
	local function glowOnClose()
		if os.clock() > glowUntil then
			return
		end
		glowUntil = 0
		local wanted = respawnWanted
		task.spawn(function()
			local waited = 0
			while wanted and spawnedAt < pickedAt and waited < 1.5 do
				waited += task.wait(0.1)
			end
			local character = localPlayer.Character
			if not character then
				return
			end
			local highlight = Instance.new("Highlight")
			highlight.Name = "ClassPickGlow"
			highlight.FillColor = glowColor
			highlight.OutlineColor = glowColor
			highlight.FillTransparency = 0.35
			highlight.OutlineTransparency = 0
			highlight.DepthMode = Enum.HighlightDepthMode.Occluded
			highlight.Adornee = character
			highlight.Parent = character
			task.wait(0.25)
			tween(highlight, Look.GlowFlashSeconds, { FillTransparency = 1, OutlineTransparency = 1 })
			task.delay(Look.GlowFlashSeconds + 0.1, function()
				highlight:Destroy()
			end)
		end)
	end

	localPlayer.CharacterAdded:Connect(function()
		spawnedAt = os.clock()
		-- a new avatar (respawn after a pick in the Menu picker): the preview follows
		if panel.Visible then
			task.wait(0.5)
			if panel.Visible then
				refreshAvatar()
			end
		end
	end)
	localPlayer.CharacterAppearanceLoaded:Connect(function()
		if panel.Visible then
			refreshAvatar()
		end
	end)

	playButton.Activated:Connect(function()
		local entry = infoFor(previewId)
		if busy or not entry or not entry.Available or currentClass() == entry.Id then
			if entry and not entry.Available then
				message.Text = `{entry.Name} is coming soon`
			end
			return
		end
		busy = true
		message.Text = "..."
		respawnWanted = localPlayer:GetAttribute("Class") ~= entry.Id -- the same class: no respawn
		pickedAt = os.clock()
		local ok, answer = pcall(function(): any
			return selectRemote:InvokeServer(entry.Id)
		end)
		busy = false
		if ok and type(answer) == "table" and answer.ok then
			message.Text = "You can switch any time from the Menu."
			celebrate(entry)
			refreshCard()
			-- Bug hunt 6.12: a pick made from the Menu left the window open on "PLAYING"; every pick closes it now.
			arrivalPick = false
			local token = openCount
			task.delay(math.max(Look.CelebrateSeconds, UiConfig.Tutorial.PickCloseSeconds), function()
				if token == openCount then
					UiKit.hide(panel)
					glowOnClose()
				end
			end)
		elseif ok and type(answer) == "table" and type(answer.reason) == "string" then
			message.Text = answer.reason
		else
			message.Text = "Try again"
		end
	end)

	local function setArrival(on: boolean)
		arrivalPick = on
		if closeGem then
			closeGem.Visible = not on -- the first pick closes it (Studio 1.12: Done was redundant here)
		end
	end

	local function toggle()
		setArrival(false)
		openCount += 1
		message.Text = ""
		if panel.Visible or not canOpen() then
			UiKit.hide(panel)
			glowOnClose()
		else
			MusicDirector.playUi("Whoosh")
			openWith(nil)
		end
	end
	CharacterSelect.toggle = toggle
	openButton.Activated:Connect(toggle)
	closePanel = function()
		setArrival(false)
		openCount += 1
		UiKit.hide(panel)
		glowOnClose()
	end

	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")
	layout()

	-- Open once on arrival, in the start area, for a NEW player only. A returning player keeps the
	-- class they played last (LastClass, set when their data loads) and opens this from the button.
	task.spawn(function()
		local waited = 0
		while localPlayer:GetAttribute("LastClass") == nil and waited < 6 do
			waited += task.wait(0.25)
		end
		local last = localPlayer:GetAttribute("LastClass")
		local returning = type(last) == "string" and last ~= ""
		if not returning and canOpen() then
			setArrival(true)
			openWith(Look.FirstPreview)
			message.Text = "Pick a hero to start. You can switch later."
		end
	end)

	-- Studio test hook (server StudioTestHooks): open / close the picker without a tap.
	if RunService:IsStudio() then
		localPlayer:GetAttributeChangedSignal("Test_ClassPicker"):Connect(function()
			setArrival(false)
			openCount += 1
			if localPlayer:GetAttribute("Test_ClassPicker") == true and canOpen() then
				openWith(nil)
			else
				panel.Visible = false
			end
		end)
	end

	local compact = UiKit.compact()
	local lastClass: string? = nil
	local pulse = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local allowed = canOpen()
		openButton.Visible = allowed and not compact -- phones: Class lives in the Menu sheet
		if not allowed then
			panel.Visible = false
		end
		if not panel.Visible then
			return
		end
		preview:step(dt)
		pulse += dt
		local breathe = math.sin(pulse * 2) * 0.025 -- the glow behind the hero breathes
		for index, glow in glows do
			glow.BackgroundTransparency = GLOW_TRANSPARENCY[index] - breathe
		end
		local now = currentClass()
		if now ~= lastClass then
			lastClass = now
			refreshCard()
		end
		-- Party: who plays what; soft warning on duplicates (never blocks). Only with others.
		local names = {}
		local seen: { [string]: boolean } = {}
		local duplicate = false
		for _, player in Players:GetPlayers() do
			local class = player:GetAttribute("Class")
			if type(class) == "string" and class ~= "" then
				local entry = infoFor(class)
				table.insert(names, `{player.DisplayName}: {if entry then entry.Name else class}`)
				if seen[class] then
					duplicate = true
				end
				seen[class] = true
			end
		end
		local warning = if duplicate and SelectChoices.get().Duplicates == "AllowedWithWarning"
			then "  (same class twice: your party may lack an answer to some creatures)"
			else ""
		party.Text = if #Players:GetPlayers() > 1 then `Party - {table.concat(names, ", ")}{warning}` else ""
	end)
end

return CharacterSelect
