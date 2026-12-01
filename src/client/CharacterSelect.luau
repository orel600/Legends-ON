--!strict
-- Placeholder class select screen (docs/concept/character-select-v1.md §6). Sends a "choose class"
-- intent only; the server decides and answers { ok, reason }. Big buttons (works on phones), no
-- hover info. The last class is pre-marked (when remembering is on); the party's classes are shown,
-- with a soft warning on duplicates (never blocking). English text.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CharacterSelectConfig = require(ReplicatedStorage.Shared.Config.CharacterSelectConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local SelectChoices = require(ReplicatedStorage.Shared.SelectChoices)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local UiKit = require(script.Parent.UiKit) -- Gauche: rounded panels, class colours, gold selection

local localPlayer = Players.LocalPlayer

local CharacterSelect = {}

local BUTTON_SIZE = Vector2.new(150, 110)
local MIN_CARD = 96 -- narrowest card on small phones (px)
local SELECTED = Color3.fromRGB(48, 44, 30)
local NORMAL = Color3.fromRGB(35, 35, 42)
local DISABLED = Color3.fromRGB(25, 25, 28)

local function text(parent: Instance, value: string, size: UDim2, position: UDim2, textSize: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = size
	label.Position = position
	label.Font = Enum.Font.GothamBold
	label.TextSize = textSize
	label.TextWrapped = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = value
	label.Parent = parent
	return label
end

-- May the panel be opened now? (start area, or the room-transition pause when Q3 = BetweenRooms)
local function canOpen(): boolean
	local state = ReplicatedStorage:GetAttribute("Stage_State")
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

	local openButton = Instance.new("TextButton")
	openButton.Name = "OpenClass"
	openButton.AnchorPoint = Vector2.new(0, 0)
	openButton.Position = UDim2.fromOffset(90, 60) -- right of the Menu button (SettingsPanel)
	openButton.Size = UDim2.fromOffset(120, 44)
	openButton.BackgroundColor3 = NORMAL
	openButton.TextColor3 = Color3.new(1, 1, 1)
	openButton.Font = Enum.Font.GothamBold
	openButton.TextSize = 18
	openButton.Text = "Class"
	UiKit.corner(openButton, 8)
	UiKit.stroke(openButton)
	openButton.Parent = screenGui

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(5 * (BUTTON_SIZE.X + 10) + 20, BUTTON_SIZE.Y + 184)
	panel.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
	panel.BackgroundTransparency = 0.15
	panel.Visible = false
	UiKit.corner(panel, 14)
	UiKit.stroke(panel, UiConfig.Theme.Gold, 0.4, 2)
	panel.Parent = screenGui
	-- Narrow (phone) screens: the panel narrows and the cards scroll sideways at full size, so the
	-- text stays readable (no shrinking).
	local strip = Instance.new("ScrollingFrame")
	strip.Name = "Cards"
	strip.BackgroundTransparency = 1
	strip.BorderSizePixel = 0
	strip.Position = UDim2.fromOffset(0, 52)
	strip.Size = UDim2.new(1, 0, 0, BUTTON_SIZE.Y + 8)
	strip.CanvasSize = UDim2.fromOffset(5 * (BUTTON_SIZE.X + 10) + 20, BUTTON_SIZE.Y)
	strip.ScrollingDirection = Enum.ScrollingDirection.X
	strip.ScrollBarThickness = 6
	strip.Parent = panel

	local heading = text(panel, "CHOOSE YOUR CLASS", UDim2.new(1, 0, 0, 36), UDim2.fromOffset(0, 8), 26)
	heading.Font = UiConfig.Theme.Font
	heading.TextColor3 = UiConfig.Theme.Gold
	-- The party line can get long: it wraps and shrinks to fit its box (never cut off).
	local party = text(panel, "", UDim2.new(1, -20, 0, 40), UDim2.fromOffset(10, BUTTON_SIZE.Y + 58), 16)
	party.TextScaled = true
	local partyLimit = Instance.new("UITextSizeConstraint")
	partyLimit.MaxTextSize = 16
	partyLimit.MinTextSize = 9
	partyLimit.Parent = party
	local message = text(panel, "", UDim2.new(1, -20, 0, 24), UDim2.fromOffset(10, BUTTON_SIZE.Y + 100), 18)
	message.TextColor3 = Color3.fromRGB(255, 200, 120)

	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(0.5, 1)
	close.Position = UDim2.new(0.5, 0, 1, -10)
	close.Size = UDim2.fromOffset(160, 40)
	close.BackgroundColor3 = NORMAL
	close.TextColor3 = Color3.new(1, 1, 1)
	close.Font = Enum.Font.GothamBold
	close.TextSize = 18
	close.Text = "Done"
	close.BackgroundColor3 = Color3.fromRGB(150, 110, 30)
	UiKit.corner(close, 8)
	close.Parent = panel

	local buttons: { [string]: TextButton } = {}
	-- Asta 5: the picker that opens on a NEW player's arrival closes itself after the first pick, so
	-- one tap starts the game (no extra "Done"). Opened later from the Menu, it stays open as before.
	local arrivalPick = false
	local openCount = 0 -- bumped on every open/close, so a late auto-close never hides a newer open
	local cardOrder: { TextButton } = {}
	local cardStrokes: { [string]: UIStroke } = {}
	local busy = false
	for index, info in CharacterSelectConfig.Classes do
		local button = Instance.new("TextButton")
		button.Name = info.Id
		button.Position = UDim2.fromOffset(10 + (index - 1) * (BUTTON_SIZE.X + 10), 0)
		button.Size = UDim2.fromOffset(BUTTON_SIZE.X, BUTTON_SIZE.Y)
		button.BackgroundColor3 = if info.Available then NORMAL else DISABLED
		button.AutoButtonColor = info.Available
		button.Text = ""
		button.Parent = strip
		UiKit.corner(button, 10)
		cardStrokes[info.Id] = UiKit.stroke(button)
		-- A band in the class colour along the top of the card.
		local band = Instance.new("Frame")
		band.BorderSizePixel = 0
		band.Size = UDim2.new(1, 0, 0, 6)
		band.BackgroundColor3 = UiConfig.ClassColors[info.Id] or UiConfig.Theme.Gold
		UiKit.corner(band, 3)
		band.Parent = button
		local nameLabel = text(button, info.Name, UDim2.new(1, -8, 0, 30), UDim2.fromOffset(4, 10), 20)
		nameLabel.Font = UiConfig.Theme.Font
		nameLabel.TextColor3 = UiConfig.ClassColors[info.Id] or Color3.new(1, 1, 1)
		local blurb = text(
			button,
			if info.Available then info.Blurb else "Coming soon",
			UDim2.new(1, -8, 0, 56),
			UDim2.fromOffset(4, 44),
			15
		)
		blurb.Font = Enum.Font.Gotham
		blurb.TextScaled = true -- wraps and fits its box, never below a readable size
		local limit = Instance.new("UITextSizeConstraint")
		limit.MinTextSize = 13
		limit.MaxTextSize = 16
		limit.Parent = blurb
		buttons[info.Id] = button
		table.insert(cardOrder, button)
		button.Activated:Connect(function()
			if busy or not info.Available then
				if not info.Available then
					message.Text = `{info.Name} is coming soon`
				end
				return
			end
			busy = true
			message.Text = "..."
			local ok, answer = pcall(function(): any
				return selectRemote:InvokeServer(info.Id)
			end)
			busy = false
			if ok and type(answer) == "table" and answer.ok then
				message.Text = `You are now: {info.Name}`
				if arrivalPick then
					arrivalPick = false
					local token = openCount
					task.delay(UiConfig.Tutorial.PickCloseSeconds, function()
						if token == openCount then
							panel.Visible = false
						end
					end)
				end
			elseif ok and type(answer) == "table" and type(answer.reason) == "string" then
				message.Text = answer.reason
			else
				message.Text = "Try again"
			end
		end)
	end

	-- Panel width follows the screen: on every open, on every viewport resize, and on a camera swap.
	local fullWidth = 5 * (BUTTON_SIZE.X + 10) + 20
	local function fitWidth()
		local camera = workspace.CurrentCamera
		if camera then
			-- Narrow screens: the cards shrink (never below MIN_CARD) so all five fit without scrolling.
			local width = math.min(fullWidth, camera.ViewportSize.X - 20)
			panel.Size = UDim2.fromOffset(width, panel.Size.Y.Offset)
			local count = math.max(1, #cardOrder)
			local cardWidth = math.max(MIN_CARD, math.floor((width - 20) / count) - 10)
			for index, card in cardOrder do
				card.Size = UDim2.fromOffset(cardWidth, BUTTON_SIZE.Y)
				card.Position = UDim2.fromOffset(10 + (index - 1) * (cardWidth + 10), 0)
			end
			strip.CanvasSize = UDim2.fromOffset(count * (cardWidth + 10) + 10, BUTTON_SIZE.Y)
		end
	end
	local viewportConnection: RBXScriptConnection? = nil
	local function watchCamera()
		if viewportConnection then
			viewportConnection:Disconnect()
		end
		local camera = workspace.CurrentCamera
		if camera then
			viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(fitWidth)
		end
		fitWidth()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	watchCamera()

	local function toggle()
		arrivalPick = false
		openCount += 1
		close.Visible = true
		panel.Visible = not panel.Visible and canOpen()
		message.Text = ""
		fitWidth()
	end
	CharacterSelect.toggle = toggle
	openButton.Activated:Connect(toggle)
	close.Activated:Connect(function()
		arrivalPick = false
		openCount += 1
		close.Visible = true
		panel.Visible = false
	end)

	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")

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
			arrivalPick = true
			close.Visible = false -- the first pick closes it (Studio 1.12: Done was redundant here)
			message.Text = "Tap one to start. You can switch later."
			panel.Visible = true
		end
	end)

	-- Studio test hook (server StudioTestHooks): open / close the picker without a tap.
	if RunService:IsStudio() then
		localPlayer:GetAttributeChangedSignal("Test_ClassPicker"):Connect(function()
			arrivalPick = false
			openCount += 1
			close.Visible = true
			panel.Visible = localPlayer:GetAttribute("Test_ClassPicker") == true and canOpen()
		end)
	end

	local compact = UiKit.compact()
	RunService.RenderStepped:Connect(function()
		local allowed = canOpen()
		openButton.Visible = allowed and not compact -- phones: Class lives in the Menu sheet
		if not allowed then
			panel.Visible = false
		end
		if not panel.Visible then
			return
		end
		-- Highlight: the current class, else the remembered one.
		local current = localPlayer:GetAttribute("Class")
		local last = localPlayer:GetAttribute("LastClass")
		local marked = if type(current) == "string" and current ~= "" then current else last
		for id, button in buttons do
			local info = nil
			for _, entry in CharacterSelectConfig.Classes do
				if entry.Id == id then
					info = entry
				end
			end
			if info and info.Available then
				button.BackgroundColor3 = if id == marked then SELECTED else NORMAL
				local stroke = cardStrokes[id]
				if stroke then
					stroke.Color = if id == marked then UiConfig.Theme.Gold else UiConfig.Theme.StrokeColor
					stroke.Transparency = if id == marked then 0 else UiConfig.Theme.StrokeTransparency
					stroke.Thickness = if id == marked then 3 else 2
				end
			end
		end
		-- Party: who plays what; soft warning on duplicates (never blocks).
		local names = {}
		local seen: { [string]: boolean } = {}
		local duplicate = false
		for _, player in Players:GetPlayers() do
			local class = player:GetAttribute("Class")
			if type(class) == "string" and class ~= "" then
				table.insert(names, `{player.DisplayName}: {class}`)
				if seen[class] then
					duplicate = true
				end
				seen[class] = true
			end
		end
		local warning = if duplicate and SelectChoices.get().Duplicates == "AllowedWithWarning"
			then "   (same class twice: your party may lack an answer to some creatures)"
			else ""
		party.Text = `Party - {table.concat(names, ", ")}{warning}`
	end)
end

return CharacterSelect
