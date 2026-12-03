--!strict
-- Daily login reward card (Asta 4, Nir 30.11). Numbers and text: DailyConfig; the server
-- (DailyService) decides and pays. Shows once a day when a reward waits (player attribute
-- DailyClaimable), only after the first-time tutorial, out of arena runs and with no title /
-- class select open. One big Claim button (phone-friendly), a row of the 7 days, then it closes.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local DailyConfig = require(ReplicatedStorage.Shared.Config.DailyConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)
local RunView = require(script.Parent.RunView)

local Theme = UiConfig.Theme
local Text = DailyConfig.Text
local Rewards = DailyConfig.Rewards

local DailyCard = {}

local function fill(template: string, values: { [string]: string }): string
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		return values[key] or `\{{key}\}`
	end))
end

local lastHealth: number? = nil
local hurtAt = -math.huge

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
	-- Asta 6 (phone test 2.12): the card covered Elder Maren's dialogue. Story lines first.
	local storyCard = gui:FindFirstChild("StoryCard")
	if storyCard and storyCard:GetAttribute("Busy") == true then
		return true
	end
	if storyCard then
		for _, child in storyCard:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				return true
			end
		end
	end
	-- Asta 6 (phone test 2.12): the card popped up over the world boss banner. Wait for it.
	local bossBanner = gui:FindFirstChild("WorldBossBanner")
	if bossBanner then
		for _, child in bossBanner:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				return true
			end
		end
	end
	if RunView.inRun() then
		return true
	end
	-- Zora 2 (Asta's run 2.12: the card opened in the middle of the Biter Den fight at night):
	-- never while a living creature is close
	local character = Players.LocalPlayer.Character
	-- Asta 3.12: it opened at 4 HP of 120 just after a night fight in the Spitter Bog. Not while you
	-- are hurt, nor for a while after any hit.
	if character then
		local health = character:GetAttribute(CombatConfig.HealthAttribute)
		local max = character:GetAttribute(CombatConfig.MaxHealthAttribute)
		if type(health) == "number" and type(max) == "number" and max > 0 then
			if health < max * DailyConfig.MinHealthShare then
				return true
			end
			if lastHealth and health < lastHealth then
				hurtAt = os.clock()
			end
			lastHealth = health
		end
	end
	if os.clock() - hurtAt < DailyConfig.CalmSeconds then
		return true
	end
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local here = root.Position
		local range = DailyConfig.FightRange
		for _, model in CollectionService:GetTagged(CombatConfig.Tag) do
			-- wild creatures only (they carry "Creature"; players and training dummies don't count)
			local body = if model:IsA("Model") then model.PrimaryPart else nil
			if body and math.abs(body.Position.X - here.X) < range and math.abs(body.Position.Z - here.Z) < range then
				local health = model:GetAttribute(CombatConfig.HealthAttribute)
				if
					model:GetAttribute("Creature") ~= nil
					and (type(health) ~= "number" or health > 0)
					and (body.Position - here).Magnitude < range
				then
					return true
				end
			end
		end
	end
	return false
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

	-- Not named "Panel": it is not a modal (HudVisibility).
	local card, pop = UiKit.window(
		gui,
		UDim2.fromOffset(440, 252), -- 220 + the 32 px day icons
		UDim2.fromScale(0.5, 0.52), -- clear of the chapter quest line above
		Vector2.new(0.5, 0.5),
		{ title = Text.Title, gem = Theme.Gold, name = "Card" }
	)
	card.Visible = false

	local streakLine = UiKit.label(card, "", 15, Theme.BodyFont)
	streakLine.Size = UDim2.new(1, -30, 0, 22)
	streakLine.Position = UDim2.fromOffset(15, 30)

	-- The row of days: today's tile is gold, claimed ones dim.
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, -24, 0, 98)
	row.Position = UDim2.fromOffset(12, 60)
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
		tile.Size = UDim2.fromOffset(tileWidth, 98)
		tile.LayoutOrder = i
		UiKit.inset(tile)
		local dayLabel = UiKit.label(tile, fill(Text.Day, { day = tostring(i) }), 12, Theme.BodyFont)
		dayLabel.Size = UDim2.new(1, 0, 0, 18)
		dayLabel.Position = UDim2.fromOffset(0, 4)
		-- The day's icon (ARI): day 7 the wide one when it is set, else the square one.
		local icons = DailyConfig.Icons
		local wide = i == #Rewards and icons.Day7Wide ~= ""
		local iconId = if wide then icons.Day7Wide else icons.Days[i]
		if iconId and iconId ~= "" then
			local icon = Instance.new("ImageLabel")
			icon.Name = "DayIcon"
			icon.BackgroundTransparency = 1
			icon.Image = iconId
			icon.ScaleType = Enum.ScaleType.Fit
			icon.Size = if wide
				then UDim2.fromOffset(icons.WideSize.X, icons.WideSize.Y)
				else UDim2.fromOffset(icons.Size, icons.Size)
			icon.AnchorPoint = Vector2.new(0.5, 0)
			icon.Position = UDim2.new(0.5, 0, 0, 23)
			icon.Parent = tile
		end
		local coins = UiKit.label(tile, tostring(reward.Coins), 18)
		coins.Size = UDim2.new(1, 0, 0, 24)
		coins.Position = UDim2.fromOffset(0, 60)
		coins.TextColor3 = Theme.Gold
		tile.Parent = row
		tiles[i] = tile
	end

	local claim = UiKit.button(card, Text.Claim, UDim2.fromOffset(190, 50), UDim2.new(0.5, 0, 1, -16), "Gold")
	claim.AnchorPoint = Vector2.new(0.5, 1)
	claim.TextSize = 22

	local open = false
	local claimedOnce = false
	local freeSince: number? = nil

	local function paint()
		local day = player:GetAttribute("DailyDay")
		local streak = player:GetAttribute("DailyStreak")
		local today = if type(day) == "number" then day else 1
		for i, tile in tiles do
			local edge = tile:FindFirstChildOfClass("UIStroke")
			if i == today then
				tile.BackgroundColor3 = Color3.fromRGB(110, 74, 28) -- lit by the gold edge
				tile.BackgroundTransparency = 0
			else
				tile.BackgroundColor3 = Theme.RowColor
				tile.BackgroundTransparency = if i < today then 0.6 else 0.25
			end
			if edge then
				edge.Color = if i == today then Theme.Gold else Theme.Bronze
				edge.Thickness = if i == today then 3 else 1
				edge.Transparency = if i == today then 0 else 0.35
			end
		end
		streakLine.Text = fill(Text.Streak, { days = tostring(if type(streak) == "number" then streak else 1) })
	end

	local function close()
		open = false
		UiKit.hide(card)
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
		UiKit.style(claim, "Off")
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
			UiKit.style(claim, "Gold")
		end
	end)

	-- Lucky 3 (Studio profile 2.12): busy() walks several GUIs; 20 checks a second is plenty.
	local checkIn = 0
	RunService.Heartbeat:Connect(function(dt: number)
		checkIn -= dt
		if checkIn > 0 then
			return
		end
		checkIn = 0.05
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
