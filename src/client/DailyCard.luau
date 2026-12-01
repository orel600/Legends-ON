--!strict
-- Daily login reward card (Asta 4, Nir 30.11). Numbers and text: DailyConfig; the server
-- (DailyService) decides and pays. Shows once a day when a reward waits (player attribute
-- DailyClaimable), only after the first-time tutorial, out of arena runs and with no title /
-- class select open. One big Claim button (phone-friendly), a row of the 7 days, then it closes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DailyConfig = require(ReplicatedStorage.Shared.Config.DailyConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)

local Theme = UiConfig.Theme
local Text = DailyConfig.Text
local Rewards = DailyConfig.Rewards

local DailyCard = {}

local function fill(template: string, values: { [string]: string }): string
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		return values[key] or `\{{key}\}`
	end))
end

-- Title screen, class select or a tutorial card open, or an arena run going: wait.
local function busy(): boolean
	local gui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not gui or gui:FindFirstChild("TitleScreen") then
		return true
	end
	-- The tutorial's "You're ready" card (or any of its cards) first, then this one.
	local tutorial = gui:FindFirstChild("Tutorial")
	if tutorial then
		for _, child in tutorial:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				return true
			end
		end
	end
	local selectGui = gui:FindFirstChild("CharacterSelect")
	local panel = if selectGui then selectGui:FindFirstChild("Panel") else nil
	if panel and panel:IsA("GuiObject") and panel.Visible then
		return true
	end
	local state = ReplicatedStorage:GetAttribute("Stage_State")
	return state ~= nil and state ~= "Idle"
end

-- Asta 5 (Studio 1.12): a tutorial finished THIS session holds the card back a while, so the
-- "You're ready" card and the Elder's story lines (they follow it) are seen first.
local finishedAt: number? = nil
local function tutorialDone(): boolean
	local step = Players.LocalPlayer:GetAttribute("TutorialStep")
	if type(step) ~= "number" or step < UiConfig.Tutorial.DoneStep then
		return false
	end
	return finishedAt == nil or os.clock() - finishedAt >= UiConfig.Tutorial.DailyAfterSeconds
end

function DailyCard.start()
	local player = Players.LocalPlayer
	local claimRemote = Net.getEvent("DailyClaim")
	local gui = UiKit.screen("DailyCard", 9)

	local card = UiKit.panel(gui, UDim2.fromOffset(440, 230), UDim2.fromScale(0.5, 0.45), Vector2.new(0.5, 0.5))
	card.Visible = false
	card.BackgroundTransparency = 0.05
	local stroke = card:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = Theme.Gold
		stroke.Transparency = 0.2
	end
	local pop = UiKit.scaler(card)

	local title = UiKit.label(card, Text.Title, 26)
	title.Size = UDim2.new(1, 0, 0, 36)
	title.Position = UDim2.fromOffset(0, 10)
	title.TextColor3 = Theme.Gold

	local streakLine = UiKit.label(card, "", 15, Theme.BodyFont)
	streakLine.Size = UDim2.new(1, -30, 0, 22)
	streakLine.Position = UDim2.fromOffset(15, 44)

	-- The row of days: today's tile is gold, claimed ones dim.
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, -24, 0, 66)
	row.Position = UDim2.fromOffset(12, 72)
	row.Parent = card
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = row
	local tiles: { Frame } = {}
	local tileWidth = math.floor((440 - 24 - 6 * (#Rewards - 1)) / #Rewards)
	for i, reward in Rewards do
		local tile = Instance.new("Frame")
		tile.Size = UDim2.fromOffset(tileWidth, 66)
		tile.BackgroundColor3 = Color3.fromRGB(50, 50, 62)
		tile.BorderSizePixel = 0
		tile.LayoutOrder = i
		UiKit.corner(tile, 8)
		local dayLabel = UiKit.label(tile, fill(Text.Day, { day = tostring(i) }), 12, Theme.BodyFont)
		dayLabel.Size = UDim2.new(1, 0, 0, 20)
		dayLabel.Position = UDim2.fromOffset(0, 4)
		local coins = UiKit.label(tile, tostring(reward.Coins), 18)
		coins.Size = UDim2.new(1, 0, 0, 24)
		coins.Position = UDim2.fromOffset(0, 26)
		coins.TextColor3 = Theme.Gold
		tile.Parent = row
		tiles[i] = tile
	end

	local claim = Instance.new("TextButton")
	claim.AnchorPoint = Vector2.new(0.5, 1)
	claim.Position = UDim2.new(0.5, 0, 1, -14)
	claim.Size = UDim2.fromOffset(190, 50)
	claim.BackgroundColor3 = Color3.fromRGB(200, 140, 30)
	claim.Font = Theme.Font
	claim.TextSize = 22
	claim.TextColor3 = Theme.TextColor
	claim.Text = Text.Claim
	UiKit.corner(claim, 10)
	claim.Parent = card

	local open = false
	local claimedOnce = false
	local freeSince: number? = nil

	local function paint()
		local day = player:GetAttribute("DailyDay")
		local streak = player:GetAttribute("DailyStreak")
		local today = if type(day) == "number" then day else 1
		for i, tile in tiles do
			if i == today then
				tile.BackgroundColor3 = Color3.fromRGB(200, 140, 30)
				tile.BackgroundTransparency = 0
			elseif i < today then
				tile.BackgroundColor3 = Color3.fromRGB(50, 50, 62)
				tile.BackgroundTransparency = 0.5
			else
				tile.BackgroundColor3 = Color3.fromRGB(50, 50, 62)
				tile.BackgroundTransparency = 0
			end
		end
		streakLine.Text = fill(Text.Streak, { days = tostring(if type(streak) == "number" then streak else 1) })
	end

	local function close()
		open = false
		card.Visible = false
	end

	claim.Activated:Connect(function()
		if not open or claimedOnce then
			return
		end
		claimedOnce = true
		local day = player:GetAttribute("DailyDay")
		local reward = Rewards[if type(day) == "number" then day else 1]
		pcall(function()
			claimRemote:FireServer()
		end)
		MusicDirector.playUi("Coins")
		claim.Text = fill(Text.Claimed, { coins = tostring(reward and reward.Coins or 0) })
		claim.AutoButtonColor = false
		pop:pop(1.08, 0.25)
		task.delay(1.6, close)
	end)

	local function watchTutorial()
		local step = player:GetAttribute("TutorialStep")
		if type(step) == "number" and step < UiConfig.Tutorial.DoneStep then
			finishedAt = -1 -- learning now: the finish below sets the real time
		elseif type(step) == "number" and step == UiConfig.Tutorial.DoneStep and finishedAt == -1 then
			finishedAt = os.clock()
		elseif finishedAt == -1 then
			finishedAt = nil -- skipped: no story lines follow, so no wait
		end
	end
	player:GetAttributeChangedSignal("TutorialStep"):Connect(watchTutorial)
	watchTutorial()

	-- A new day while online: allow the card again.
	player:GetAttributeChangedSignal("DailyClaimable"):Connect(function()
		if player:GetAttribute("DailyClaimable") == true and not open then
			claimedOnce = false
			claim.Text = Text.Claim
			claim.AutoButtonColor = true
		end
	end)

	RunService.Heartbeat:Connect(function()
		if open then
			if busy() then
				card.Visible = false -- comes back when the run / menu is gone
			elseif not card.Visible then
				card.Visible = true
			end
			return
		end
		if claimedOnce or player:GetAttribute("DailyClaimable") ~= true or not tutorialDone() or busy() then
			freeSince = nil
			return
		end
		local now = os.clock()
		freeSince = freeSince or now
		if now - (freeSince :: number) < DailyConfig.ShowDelay then
			return
		end
		open = true
		paint()
		card.Visible = true
		pop:pop(0.7, 0.35)
		MusicDirector.playUi("Whoosh")
	end)
end

return DailyCard
