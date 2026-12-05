--!strict
-- Daily login reward card (Asta 4, Nir 30.11). Numbers and text: DailyConfig; the server
-- (DailyService) decides and pays. Shows once a day when a reward waits (player attribute
-- DailyClaimable), only after the first-time tutorial, out of arena runs and with no title /
-- class select open. One big Claim button (phone-friendly), a row of the 7 days, then it closes.
-- Nir 3.12 ("too plain, not special"): claimed days get a green tick, today's tile glows and
-- breathes under a TODAY ribbon, day 7 is wider, purple and shines; the Claim button shines too.
-- Claiming bursts gold rays behind today's tile, stamps the tick, and springs coins out that fly
-- into the coin counter (chime + coin clinks), then says what tomorrow brings. Look and juice
-- numbers: DailyConfig.Look / DailyConfig.Juice. Cosmetic only: the server still decides and pays.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HapticService = game:GetService("HapticService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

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
local Look = DailyConfig.Look
local Juice = DailyConfig.Juice
local rng = Random.new()

local DailyCard = {}

local function fill(template: string, values: { [string]: string }): string
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		return values[key] or `\{{key}\}`
	end))
end

local lastHealth: number? = nil
-- go-live run 2 (5.12): on the story's "spend your hero points" step the card sat over the Menu
-- button's "+N" badge. Wait while that step is active, but only this long, so the reward still shows.
local POINTS_STEP_WAIT = 90
local pointsStepSince: number? = nil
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
	if Players.LocalPlayer:GetAttribute("StoryKind") == "Points" then
		pointsStepSince = pointsStepSince or os.clock()
		if os.clock() - pointsStepSince < POINTS_STEP_WAIT then
			return true
		end
	else
		pointsStepSince = nil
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
	-- New-player recheck 5.12 (Asta, phone): it opened twice over the Menu in the middle of a story
	-- walk. Wait until you stop walking (it then opens the moment you stand still).
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.MoveDirection.Magnitude > 0.1 then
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

local function tween(
	instance: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?
): Tween
	local t = TweenService:Create(
		instance,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
		goal
	)
	t:Play()
	return t
end

-- A white band that sweeps across `frame` now and then (day 7, the Claim button).
local function addShine(frame: GuiObject): UIGradient
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.55
	shine.BorderSizePixel = 0
	shine.Size = UDim2.fromScale(1, 1)
	shine.Active = false
	shine.ZIndex = (frame.ZIndex or 1) + 1
	local corner = frame:FindFirstChildOfClass("UICorner")
	if corner then
		corner:Clone().Parent = shine
	end
	local band = Instance.new("UIGradient")
	band.Rotation = 20
	band.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.5, 0.2),
		NumberSequenceKeypoint.new(0.58, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	band.Offset = Vector2.new(-1, 0)
	band.Parent = shine
	shine.Parent = frame
	return band
end

-- A green round badge with a white tick, bottom-right of a tile. Drawn with frames (no font glyph).
local function addTick(tile: Frame): Frame
	local badge = Instance.new("Frame")
	badge.Name = "Tick"
	badge.Size = UDim2.fromOffset(24, 24)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(1, -8, 1, -8)
	badge.BackgroundColor3 = Theme.Emerald
	badge.BorderSizePixel = 0
	badge.ZIndex = 4
	UiKit.corner(badge, 12)
	UiKit.stroke(badge, Theme.StrokeColor, 0, 1.5)
	local function bar(size: Vector2, position: UDim2, rotation: number)
		local b = Instance.new("Frame")
		b.BackgroundColor3 = Color3.new(1, 1, 1)
		b.BorderSizePixel = 0
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Size = UDim2.fromOffset(size.X, size.Y)
		b.Position = position
		b.Rotation = rotation
		b.ZIndex = 5
		UiKit.corner(b, 1)
		b.Parent = badge
	end
	bar(Vector2.new(3, 8), UDim2.fromScale(0.36, 0.56), -45)
	bar(Vector2.new(3, 14), UDim2.fromScale(0.58, 0.47), 40)
	local scale = Instance.new("UIScale")
	scale.Parent = badge
	badge.Parent = tile
	return badge
end

-- A small plaque across the top edge of a tile ("TODAY", "BIG").
local function addRibbon(tile: Frame, text: string, color: Color3): Frame
	local ribbon = Instance.new("Frame")
	ribbon.Name = "Ribbon"
	ribbon.AnchorPoint = Vector2.new(0.5, 0.5)
	ribbon.Position = UDim2.fromScale(0.5, 0)
	ribbon.Size = UDim2.new(1, 6, 0, 20)
	ribbon.BackgroundColor3 = color
	ribbon.BorderSizePixel = 0
	ribbon.ZIndex = 6
	UiKit.corner(ribbon, 3)
	UiKit.shade(ribbon, 0.6)
	UiKit.stroke(ribbon, Theme.StrokeColor, 0, 1)
	local label = UiKit.label(ribbon, text, 14)
	label.ZIndex = 7
	label.TextColor3 = if color == Theme.Gold then Theme.Ink else Theme.TextColor
	label.TextStrokeTransparency = if color == Theme.Gold then 1 else 0.4
	ribbon.Parent = tile
	return ribbon
end

-- A gold coin like the counter's (a rotated square with a darker rim).
local function makeCoin(parent: Instance, size: number): Frame
	local coin = Instance.new("Frame")
	coin.Size = UDim2.fromOffset(size, size)
	coin.AnchorPoint = Vector2.new(0.5, 0.5)
	coin.Rotation = 45
	coin.BackgroundColor3 = Theme.Gold
	coin.BorderSizePixel = 0
	UiKit.corner(coin, 3)
	UiKit.stroke(coin, Color3.fromRGB(150, 100, 20), 0, 2)
	coin.Parent = parent
	return coin
end

-- A short buzz on pads / phones that can vibrate.
local function buzz(strength: number)
	pcall(function()
		if HapticService:IsVibrationSupported(Enum.UserInputType.Gamepad1) then
			HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small, strength)
			task.delay(0.2, function()
				HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small, 0)
			end)
		end
	end)
end

function DailyCard.start()
	local player = Players.LocalPlayer
	local claimRemote = Net.getEvent("DailyClaim")
	local gui = UiKit.screen("DailyCard", 9)
	local cardSize = Look.Size

	-- Not named "Panel": it is not a modal (HudVisibility).
	local card, pop = UiKit.window(
		gui,
		UDim2.fromOffset(cardSize.X, cardSize.Y),
		UDim2.fromScale(0.5, 0.52), -- clear of the chapter quest line above
		Vector2.new(0.5, 0.5),
		{ title = Text.Title, gem = Theme.Gold, name = "Card" }
	)
	card.Visible = false

	local streakLine = UiKit.label(card, "", 15, Theme.BodyFont)
	streakLine.Size = UDim2.new(1, -30, 0, 22)
	streakLine.Position = UDim2.fromOffset(15, 26)

	-- The claim burst sits under the row (ZIndex), centred on today's tile when it plays.
	local rays = Instance.new("Frame")
	rays.Name = "Rays"
	rays.BackgroundTransparency = 1
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Size = UDim2.fromOffset(Juice.RaysSize, Juice.RaysSize)
	rays.Visible = false
	rays.ZIndex = 1
	for i = 0, 5 do
		local ray = Instance.new("Frame")
		ray.BackgroundColor3 = Theme.Gold
		ray.BorderSizePixel = 0
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.new(0, 14, 1, 0)
		ray.Rotation = i * 30
		ray.ZIndex = 1
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = ray
		ray.Parent = rays
	end
	local raysScale = Instance.new("UIScale")
	raysScale.Parent = rays
	rays.Parent = card

	-- The row of days: claimed ones ticked and dim, today's gold and breathing, day 7 wide and purple.
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, -24, 0, Look.TileHeight)
	row.Position = UDim2.fromOffset(12, 58)
	row.ZIndex = 2
	row.Parent = card
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, Look.TileGap)
	layout.Parent = row

	type Tile = {
		frame: Frame,
		scale: UIScale,
		icon: ImageLabel?,
		labels: { TextLabel },
		tick: Frame,
		todayRibbon: Frame,
		big: boolean,
	}
	local tiles: { Tile } = {}
	local count = #Rewards
	local rowWidth = cardSize.X - 24
	local normalWidth = math.floor((rowWidth - Look.TileGap * (count - 1)) / (count - 1 + Look.BigTileShare))
	local shines: { UIGradient } = {}
	for i, reward in Rewards do
		local big = i == count
		local tile = Instance.new("Frame")
		tile.Name = `Day{i}`
		tile.Size = UDim2.fromOffset(
			if big then rowWidth - (normalWidth + Look.TileGap) * (count - 1) else normalWidth,
			Look.TileHeight
		)
		tile.LayoutOrder = i
		UiKit.inset(tile)
		local scale = Instance.new("UIScale")
		scale.Parent = tile
		local labels: { TextLabel } = {}
		local dayLabel = UiKit.label(tile, fill(Text.Day, { day = tostring(i) }), 12, Theme.BodyFont)
		dayLabel.Size = UDim2.new(1, 0, 0, 18)
		dayLabel.Position = UDim2.fromOffset(0, 12)
		table.insert(labels, dayLabel)
		-- The day's icon (ARI): day 7 the wide one when it is set, else the square one.
		local icons = DailyConfig.Icons
		local wide = big and icons.Day7Wide ~= ""
		local iconId = if wide then icons.Day7Wide else icons.Days[i]
		local icon: ImageLabel? = nil
		if iconId and iconId ~= "" then
			local image = Instance.new("ImageLabel")
			image.Name = "DayIcon"
			image.BackgroundTransparency = 1
			image.Image = iconId
			image.ScaleType = Enum.ScaleType.Fit
			image.Size = if wide
				then UDim2.fromOffset(icons.WideSize.X, icons.WideSize.Y)
				else UDim2.fromOffset(icons.Size, icons.Size)
			image.AnchorPoint = Vector2.new(0.5, 0)
			image.Position = UDim2.new(0.5, 0, 0, 31)
			image.ZIndex = 2
			image.Parent = tile
			icon = image
		end
		local coins = UiKit.label(tile, tostring(reward.Coins), if big then 22 else 18)
		coins.Size = UDim2.new(1, 0, 0, 24)
		coins.Position = UDim2.fromOffset(0, 63)
		coins.TextColor3 = Theme.Gold
		coins.ZIndex = 2
		table.insert(labels, coins)
		if reward.Xp then
			local xp = UiKit.label(tile, fill(Text.Xp, { xp = tostring(reward.Xp) }), 13, Theme.BodyFont)
			xp.Size = UDim2.new(1, 0, 0, 16)
			xp.Position = UDim2.fromOffset(0, 87)
			xp.TextColor3 = Color3.fromRGB(170, 228, 255)
			xp.TextStrokeTransparency = 0.2
			xp.ZIndex = 2
			table.insert(labels, xp)
		end
		if big then
			tile.BackgroundColor3 = Look.BigColor
			addRibbon(tile, Text.Big, Theme.Ruby)
			table.insert(shines, addShine(tile))
		end
		local todayRibbon = addRibbon(tile, Text.Today, Theme.Gold)
		todayRibbon.Visible = false
		local tick = addTick(tile)
		tick.Visible = false
		tile.Parent = row
		tiles[i] = {
			frame = tile,
			scale = scale,
			icon = icon,
			labels = labels,
			tick = tick,
			todayRibbon = todayRibbon,
			big = big,
		}
	end

	local claim = UiKit.button(card, "", UDim2.fromOffset(210, 50), UDim2.new(0.5, 0, 1, -14), "Gold")
	claim.AnchorPoint = Vector2.new(0.5, 1)
	claim.TextSize = 22
	table.insert(shines, addShine(claim))

	-- Coins fly above everything, in screen space, to the coin counter.
	local flyLayer = UiKit.screen("DailyCoins", 40)

	local open = false
	local claimedOnce = false
	local freeSince: number? = nil
	local loops: { Tween } = {}
	local shineToken = 0

	local function todayIndex(): number
		local day = player:GetAttribute("DailyDay")
		return if type(day) == "number" then day else 1
	end

	local function stopLoops()
		for _, t in loops do
			t:Cancel()
		end
		table.clear(loops)
		shineToken += 1
		for _, tile in tiles do
			tile.scale.Scale = 1
		end
	end

	-- Today's tile breathes and the shines sweep while the card is open.
	local function startLoops(today: number)
		stopLoops()
		local tile = tiles[today]
		if tile then
			local breathe = TweenService:Create(
				tile.scale,
				TweenInfo.new(Look.PulseSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ Scale = Look.PulseScale }
			)
			breathe:Play()
			table.insert(loops, breathe)
		end
		shineToken += 1
		local token = shineToken
		task.spawn(function()
			while shineToken == token do
				for _, band in shines do
					band.Offset = Vector2.new(-1, 0)
					tween(band, Look.ShineSeconds, { Offset = Vector2.new(1, 0) }, Enum.EasingStyle.Sine)
				end
				task.wait(Look.ShineEvery)
			end
		end)
	end

	local function paintTile(tile: Tile, state: "claimed" | "today" | "later")
		local frame = tile.frame
		local edge = frame:FindFirstChildOfClass("UIStroke")
		local claimed = state == "claimed"
		if state == "today" then
			frame.BackgroundColor3 = if tile.big then Look.BigColor else Look.TodayColor
			frame.BackgroundTransparency = 0
		else
			frame.BackgroundColor3 = if tile.big then Look.BigColor else Theme.RowColor
			frame.BackgroundTransparency = if claimed then Look.ClaimedTint elseif tile.big then 0.05 else 0.25
		end
		if edge then
			local gold = state == "today" or tile.big
			edge.Color = if gold then Theme.Gold else Theme.Bronze
			edge.Thickness = if state == "today" then 3 elseif tile.big then 2 else 1
			edge.Transparency = if gold then 0 else 0.35
		end
		for _, label in tile.labels do
			label.TextTransparency = if claimed then 0.45 else 0
		end
		if tile.icon then
			tile.icon.ImageTransparency = if claimed then 0.5 else 0
		end
		tile.tick.Visible = claimed
		tile.todayRibbon.Visible = state == "today"
	end

	local function paint()
		local today = todayIndex()
		local streak = player:GetAttribute("DailyStreak")
		for i, tile in tiles do
			paintTile(tile, if i < today then "claimed" elseif i == today then "today" else "later")
		end
		streakLine.Text = fill(Text.Streak, { days = tostring(if type(streak) == "number" then streak else 1) })
		local reward = Rewards[today]
		claim.Text = fill(Text.Claim, { coins = tostring(reward and reward.Coins or 0) })
		claim.Visible = true
	end

	local function close()
		open = false
		stopLoops()
		UiKit.hide(card)
	end

	local function counterGui(): ScreenGui?
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		local found = playerGui and playerGui:FindFirstChild("CoinCounter")
		return if found and found:IsA("ScreenGui") then found else nil
	end

	-- Asta 3.12 (#163): the card covers the coin counter, so the coins seemed to land on the
	-- button. The counter steps above the card while the coins fly in, then goes back under.
	local liftToken = 0
	local function liftCounter(seconds: number)
		local screen = counterGui()
		if not screen then
			return
		end
		liftToken += 1
		local token = liftToken
		local restore = screen:GetAttribute("DailyRestoreOrder")
		if type(restore) ~= "number" then
			screen:SetAttribute("DailyRestoreOrder", screen.DisplayOrder)
		end
		screen.DisplayOrder = Juice.CounterOrder
		task.delay(seconds, function()
			if liftToken ~= token then
				return
			end
			local order = screen:GetAttribute("DailyRestoreOrder")
			if type(order) == "number" then
				screen.DisplayOrder = order
			end
			screen:SetAttribute("DailyRestoreOrder", nil)
		end)
	end

	-- Where the coins land: the coin counter's panel, else the bottom middle of the screen.
	local function counterSpot(): Vector2
		local screen = counterGui()
		local panel = screen and screen:FindFirstChildOfClass("Frame")
		if panel and panel.Visible then
			return panel.AbsolutePosition + Vector2.new(22, panel.AbsoluteSize.Y / 2)
		end
		local size = flyLayer.AbsoluteSize
		return Vector2.new(size.X / 2, size.Y - 80)
	end

	-- Gold rays behind today's tile, the tile pops and its tick stamps in, coins spring and fly.
	local function celebrate(today: number)
		local tile = tiles[today]
		if not tile then
			return
		end
		local frame = tile.frame
		local big = tile.big
		stopLoops()

		-- Rays: centred on the tile, in the card's own (unscaled) pixels.
		local fit = card:FindFirstChildOfClass("UIScale")
		local s = if fit and fit.Scale > 0 then fit.Scale else 1
		local centre = frame.AbsolutePosition + frame.AbsoluteSize / 2 - card.AbsolutePosition
		rays.Position = UDim2.fromOffset(centre.X / s, centre.Y / s)
		local raySize = if big then Juice.BigRaysSize else Juice.RaysSize
		rays.Size = UDim2.fromOffset(raySize, raySize)
		rays.Rotation = 0
		raysScale.Scale = 0.2
		for _, ray in rays:GetChildren() do
			if ray:IsA("Frame") then
				ray.BackgroundTransparency = 0
			end
		end
		rays.Visible = true
		tween(raysScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		tween(rays, Juice.RaysSeconds, { Rotation = 60 }, Enum.EasingStyle.Linear)
		task.delay(Juice.RaysSeconds * 0.5, function()
			for _, ray in rays:GetChildren() do
				if ray:IsA("Frame") then
					tween(ray, Juice.RaysSeconds * 0.5, { BackgroundTransparency = 1 })
				end
			end
		end)
		task.delay(Juice.RaysSeconds, function()
			rays.Visible = false
		end)

		-- The tile jumps, turns "claimed", and the tick stamps down.
		tile.scale.Scale = 1.3
		tween(tile.scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		task.delay(0.25, function()
			paintTile(tile, "claimed")
			frame.BackgroundTransparency = 0.25 -- still lit for this moment
			local tickScale = tile.tick:FindFirstChildOfClass("UIScale")
			if tickScale then
				tickScale.Scale = Juice.StampFrom
				tween(tickScale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
			end
			buzz(if big then 1 else 0.6)
		end)

		-- Coins: spring out of the tile, then fly into the counter one after another.
		local from = frame.AbsolutePosition + frame.AbsoluteSize / 2
		local to = counterSpot()
		local coinCount = if big then Juice.BigCoins else Juice.Coins
		liftCounter(Juice.BurstSeconds + 0.1 + coinCount * Juice.Stagger + Juice.FlySeconds + 1.2)
		for i = 1, coinCount do
			local coin = makeCoin(flyLayer, Juice.CoinSize)
			coin.Position = UDim2.fromOffset(from.X, from.Y)
			local angle = rng:NextNumber(0, math.pi * 2)
			local radius = rng:NextNumber(Juice.BurstRadius.X, Juice.BurstRadius.Y)
			local burst = from + Vector2.new(math.cos(angle), math.sin(angle)) * radius
			tween(coin, Juice.BurstSeconds, {
				Position = UDim2.fromOffset(burst.X, burst.Y),
				Rotation = 45 + rng:NextNumber(-180, 180),
			}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			task.delay(Juice.BurstSeconds + 0.1 + i * Juice.Stagger, function()
				local fly = tween(coin, Juice.FlySeconds, {
					Position = UDim2.fromOffset(to.X, to.Y),
					Size = UDim2.fromOffset(Juice.CoinSize * 0.6, Juice.CoinSize * 0.6),
					Rotation = 45,
				}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				fly.Completed:Once(function()
					coin:Destroy()
					MusicDirector.playUi("CoinPickup")
				end)
			end)
		end
	end

	claim.Activated:Connect(function()
		if not open or claimedOnce then
			return
		end
		claimedOnce = true
		local today = todayIndex()
		local reward = Rewards[today]
		pcall(function()
			claimRemote:FireServer()
		end)
		MusicDirector.playUi(if today == count then "LevelUp" else "QuestDone")
		claim.Text = fill(Text.Claimed, { coins = tostring(reward and reward.Coins or 0) })
		UiKit.style(claim, "Good")
		claim.AutoButtonColor = false
		-- Asta 3.12 (#163): on phones the raised coin counter sits right over the button, so the
		-- button steps aside once the coins start to fly; the counter's own "+N" says the amount.
		task.delay(Juice.BurstSeconds, function()
			if claimedOnce then
				claim.Visible = false
			end
		end)
		celebrate(today)
		local nextReward = Rewards[today % count + 1]
		streakLine.Text = fill(Text.Tomorrow, { coins = tostring(nextReward and nextReward.Coins or 0) })
		streakLine.TextColor3 = Theme.Gold
		pop:pop(1.05, 0.25)
		task.delay(Juice.CloseAfter, close)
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
			streakLine.TextColor3 = Theme.TextColor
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
		startLoops(todayIndex())
		MusicDirector.playUi("Whoosh")
	end)
end

return DailyCard
