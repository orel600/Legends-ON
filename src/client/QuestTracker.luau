--!strict
-- Daily quest tracker (Gauche): a small panel on the right from the player's "Quests" attribute
-- (QuestService: one line per quest, "text|progress|goal|done"). A bar per quest; done quests turn
-- green with a tick; a quest finishing pops the panel. Hidden while the attribute is missing/empty.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)

local Theme = UiConfig.Theme
local WIDTH = 240
local DONE_COLOR = Color3.fromRGB(110, 220, 120)

local QuestTracker = {}

-- The attribute carries only the quest's text, so the icon is found by the same text QuestService
-- writes: the pool entry's Text with {goal} filled in.
local iconByText: { [string]: string } = {}
for _, quest in QuestConfig.Pool do
	local icon = QuestConfig.Icons[quest.Kind]
	if icon and icon ~= "" then
		iconByText[(string.gsub(quest.Text, "{goal}", tostring(quest.Goal)))] = icon
	end
end

-- Nir 3.12 (effects pass): a quest finishing gets a small celebration. Its row flashes gold and
-- gold confetti bursts from your hero (phones: fewer pieces). The "Quest done +N coins" notice and
-- sound already exist; this only adds the look.
local CONFETTI = { Pieces = 14, PiecesPhone = 8, Speed = 18, Seconds = 1.1, Size = 0.45 }
local CONFETTI_COLORS = {
	Color3.fromRGB(255, 210, 70),
	Color3.fromRGB(255, 240, 160),
	Color3.fromRGB(110, 220, 120),
	Color3.fromRGB(255, 170, 50),
}

local function confetti(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local count = if UiKit.isTouch() then CONFETTI.PiecesPhone else CONFETTI.Pieces
	local origin = root.Position + Vector3.new(0, 2.5, 0)
	for i = 1, count do
		local piece = Instance.new("Part")
		piece.Name = "QuestConfetti"
		piece.Anchored, piece.CanCollide, piece.CanQuery, piece.CanTouch = true, false, false, false
		piece.CastShadow = false
		piece.Material = Enum.Material.Neon
		piece.Color = CONFETTI_COLORS[(i - 1) % #CONFETTI_COLORS + 1]
		piece.Size = Vector3.new(CONFETTI.Size, CONFETTI.Size * 0.15, CONFETTI.Size * 0.7)
		local angle = (i / count) * math.pi * 2 + math.random() * 0.4
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local rise = 0.6 + math.random() * 0.6
		piece.CFrame = CFrame.new(origin) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		piece.Parent = workspace
		-- Up and out first, then drift down a little while it fades.
		local peak = origin + out * CONFETTI.Speed * 0.25 + Vector3.new(0, CONFETTI.Speed * 0.25 * rise, 0)
		local up = TweenInfo.new(CONFETTI.Seconds * 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local burst = TweenService:Create(piece, up, {
			CFrame = CFrame.new(peak) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
		})
		-- Asta 3.12: a delayed second CFrame tween started at once CANCELS the first (the burst never
		-- showed), so the fall starts only when the burst has finished.
		burst.Completed:Connect(function()
			if not piece.Parent then
				return
			end
			local fall = TweenInfo.new(CONFETTI.Seconds * 0.65, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
			TweenService:Create(piece, fall, {
				CFrame = CFrame.new(peak + out * 1.5 - Vector3.new(0, 3, 0))
					* CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
				Transparency = 1,
			}):Play()
		end)
		burst:Play()
		Debris:AddItem(piece, CONFETTI.Seconds + 0.2)
	end
end

-- A gold sheet over the row that fades out.
local function flashRow(row: Frame)
	local flash = Instance.new("Frame")
	flash.Name = "DoneFlash"
	flash.BorderSizePixel = 0
	flash.BackgroundColor3 = Color3.fromRGB(255, 215, 90)
	flash.BackgroundTransparency = 0.25
	flash.Size = UDim2.new(1, 8, 1, 4)
	flash.Position = UDim2.fromOffset(-4, -2)
	flash.ZIndex = 5
	UiKit.corner(flash, 6)
	flash.Parent = row
	TweenService:Create(flash, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
	Debris:AddItem(flash, 0.9)
end

type Quest = { text: string, progress: number, goal: number, done: boolean }

local function parse(raw: any): { Quest }
	local quests: { Quest } = {}
	if type(raw) ~= "string" then
		return quests
	end
	for line in string.gmatch(raw, "[^\n]+") do
		local text, progress, goal, done = string.match(line, "^(.*)|(%d+)|(%d+)|([01])$")
		if text then
			table.insert(quests, {
				text = text,
				progress = tonumber(progress) or 0,
				goal = math.max(1, tonumber(goal) or 1),
				done = done == "1",
			})
		end
	end
	return quests
end

-- Phones: the panel stays closed until opened from the Menu sheet or the small "Quests" chip
-- top-left (set in start).
function QuestTracker.toggle() end

function QuestTracker.start()
	local player = Players.LocalPlayer
	local gui = UiKit.screen("QuestTracker")
	-- Phones: top-left under the Menu button, clear of the touch buttons on the right.
	local compact = UiKit.compact()
	local openOnPhone = false
	local panel = UiKit.panel(
		gui,
		UDim2.fromOffset(WIDTH, 30),
		if compact then UDim2.fromOffset(16, 148) else UDim2.new(1, -16, 0.2, 0),
		if compact then Vector2.zero else Vector2.new(1, 0)
	)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.Visible = false
	local pop = UiKit.scaler(panel)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 10)
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = panel

	local header = UiKit.label(panel, "DAILY QUESTS", 16)
	header.Size = UDim2.new(1, 0, 0, 20)
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.TextColor3 = Theme.Gold
	header.LayoutOrder = 0

	-- Phones: a small tappable chip ("Quests 1/3") so the daily quests are never invisible
	-- (Asta 4 audit 30.11). It sits where the panel used to start; the panel opens under it.
	local chip = Instance.new("TextButton")
	chip.Name = "QuestChip"
	chip.Position = UDim2.fromOffset(16, 112)
	chip.Size = UDim2.fromOffset(120, 30)
	chip.BackgroundColor3 = Theme.PanelColor
	chip.BackgroundTransparency = Theme.PanelTransparency
	chip.Font = Theme.BodyFont
	chip.TextSize = 15
	chip.TextColor3 = Theme.Gold
	chip.Visible = false
	UiKit.corner(chip, 8)
	UiKit.stroke(chip, Theme.Gold, 0.5, 1)
	UiKit.scaler(chip)
	chip.Parent = gui

	local rows: { Frame } = {}
	local lastDone: { [string]: boolean } = {}

	local function refresh()
		local quests = parse(player:GetAttribute("Quests"))
		for _, row in rows do
			row:Destroy()
		end
		table.clear(rows)
		panel.Visible = #quests > 0 and (not compact or openOnPhone)
		local doneCount = 0
		for _, quest in quests do
			if quest.done then
				doneCount += 1
			end
		end
		chip.Visible = compact and #quests > 0
		chip.Text = `Quests {doneCount}/{#quests} {if openOnPhone then "▲" else "▼"}`
		local newlyDone = false
		for index, quest in quests do
			local row = Instance.new("Frame")
			row.BackgroundTransparency = 1
			row.Size = UDim2.new(1, 0, 0, 30)
			row.LayoutOrder = index
			row.Parent = panel
			table.insert(rows, row)

			local iconId = iconByText[quest.text]
			local inset = 0
			if iconId then
				local size = QuestConfig.IconSize
				local icon = Instance.new("ImageLabel")
				icon.Name = "Icon"
				icon.BackgroundTransparency = 1
				icon.Image = iconId
				icon.ScaleType = Enum.ScaleType.Fit
				icon.Size = UDim2.fromOffset(size, size)
				icon.Position = UDim2.fromOffset(0, -2)
				icon.ImageTransparency = if quest.done then 0.35 else 0
				icon.Parent = row
				inset = size + 6
			end
			local text = UiKit.label(row, if quest.done then `✓ {quest.text}` else quest.text, 13, Theme.BodyFont)
			text.Size = UDim2.new(0.75, -inset, 0, 16)
			text.Position = UDim2.fromOffset(inset, 0)
			text.TextXAlignment = Enum.TextXAlignment.Left
			text.TextTruncate = Enum.TextTruncate.AtEnd
			text.TextColor3 = if quest.done then DONE_COLOR else Theme.TextColor
			local count = UiKit.label(row, `{quest.progress}/{quest.goal}`, 13, Theme.BodyFont)
			count.Size = UDim2.new(0.25, 0, 0, 16)
			count.Position = UDim2.fromScale(0.75, 0)
			count.TextXAlignment = Enum.TextXAlignment.Right

			local back = Instance.new("Frame")
			back.BorderSizePixel = 0
			back.BackgroundColor3 = Theme.Buttons.Plain
			back.Size = UDim2.new(1, -inset, 0, 6)
			back.Position = UDim2.fromOffset(inset, 20)
			UiKit.corner(back, 3)
			back.Parent = row
			local fill = Instance.new("Frame")
			fill.BorderSizePixel = 0
			fill.BackgroundColor3 = if quest.done then DONE_COLOR else Theme.Gold
			fill.Size = UDim2.fromScale(math.clamp(quest.progress / quest.goal, 0, 1), 1)
			UiKit.corner(fill, 3)
			fill.Parent = back

			if quest.done and lastDone[quest.text] == false then
				newlyDone = true
				flashRow(row)
			end
			lastDone[quest.text] = quest.done
		end
		if newlyDone then
			pop:pop(1.15, 0.3)
			MusicDirector.playUi("QuestDone")
			confetti(player)
			if compact and not openOnPhone then
				-- Closed on a phone: show it for a few seconds so the completed quest is seen.
				panel.Visible = true
				task.delay(4, function()
					if not openOnPhone then
						panel.Visible = false
					end
				end)
			end
		end
	end

	QuestTracker.toggle = function()
		openOnPhone = not openOnPhone
		refresh()
	end

	chip.Activated:Connect(function()
		QuestTracker.toggle()
	end)
	UiKit.tapPad(chip, QuestTracker.toggle) -- 22 px high on phones: an easier hit area

	player:GetAttributeChangedSignal("Quests"):Connect(refresh)
	refresh()
end

return QuestTracker
