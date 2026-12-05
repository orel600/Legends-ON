--!strict
-- Hero level HUD (Nir 29.11). Reads ONLY attributes the server's LevelService sets:
-- Level, Xp, XpNext on each player. Hidden until Level exists.
--   * XP bar above the coin counter: "Lv 12" badge, smooth fill, "+N XP" float on gains.
--   * "LEVEL UP" card with the unlock lines (StageEvent "LevelUp" { level, unlocks }).
--   * Level-up burst at ANY hero whose Level rises (ring + sparks + light), so friends see it too.
--   * Tap / click the bar to open the hero stats screen (StatsPanel); "+N" shows unspent points.
-- Numbers in LevelConfig.Bar / LevelConfig.Burst.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LevelConfig = require(ReplicatedStorage.Shared.Config.LevelConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local MusicDirector = require(script.Parent.MusicDirector)
local StatsPanel = require(script.Parent.StatsPanel)
local StatsConfig = require(ReplicatedStorage.Shared.Config.StatsConfig)
local UiKit = require(script.Parent.UiKit)

local Bar = LevelConfig.Bar
local Burst = LevelConfig.Burst
local Theme = UiConfig.Theme
local localPlayer = Players.LocalPlayer

local XpBar = {}

-- ===== World burst (every client, every hero) =====

local function playBurst(player: Player)
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local camera = workspace.CurrentCamera
	if not root or not root:IsA("BasePart") or not camera then
		return
	end
	if (camera.CFrame.Position - root.Position).Magnitude > Burst.MaxDistance then
		return
	end
	local base = root.CFrame * CFrame.new(0, -2.6, 0)

	-- A flat glowing ring that grows and fades.
	local ring = Instance.new("Part")
	ring.Name = "LevelUpRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch = true, false, false, false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = Burst.Color
	ring.Transparency = 0.15
	ring.Size = Vector3.new(0.2, 2, 2)
	ring.CFrame = CFrame.new(base.Position) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = workspace

	local info = TweenInfo.new(Burst.Seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ring, info, {
		Size = Vector3.new(0.2, Burst.RingSize, Burst.RingSize),
		Transparency = 1,
	}):Play()

	local attachment = Instance.new("Attachment")
	attachment.Parent = ring
	local light = Instance.new("PointLight")
	light.Color = Burst.Color
	light.Range = Burst.LightRange
	light.Brightness = 4
	light.Parent = attachment
	TweenService:Create(light, info, { Brightness = 0 }):Play()

	-- Sparks rising around the hero.
	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(Burst.Color)
	sparks.LightEmission = 1
	sparks.Lifetime = NumberRange.new(0.6, 1.1)
	sparks.Speed = NumberRange.new(10, 18)
	sparks.SpreadAngle = Vector2.new(35, 35)
	sparks.EmissionDirection = Enum.NormalId.Right -- the ring's axis points up
	sparks.Acceleration = Vector3.new(0, -12, 0)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Rate = 0
	sparks.Parent = attachment
	sparks:Emit(Burst.Particles)

	Debris:AddItem(ring, Burst.Seconds + 1.2)
end

local function watchBursts(player: Player)
	local last = player:GetAttribute("Level")
	player:GetAttributeChangedSignal("Level"):Connect(function()
		local level = player:GetAttribute("Level")
		if type(level) == "number" and type(last) == "number" and level > last then
			playBurst(player)
		end
		last = level
	end)
end

-- ===== Own HUD =====

function XpBar.start()
	local gui = UiKit.screen("XpBar")
	local compact = UiKit.compact()
	local barSize = if compact then Bar.CompactSize else Bar.Size
	local barPosition = if compact then Bar.CompactPosition else Bar.Position
	local panel = UiKit.panel(gui, barSize, barPosition, Bar.Anchor)
	panel.Visible = false
	local pop = UiKit.scaler(panel)

	local badge = Instance.new("Frame")
	badge.Size = UDim2.new(0, 64, 1, 0)
	badge.BackgroundColor3 = Theme.Gold
	badge.BorderSizePixel = 0
	UiKit.corner(badge)
	badge.Parent = panel
	local levelText = UiKit.label(badge, "Lv 1", 18)
	levelText.TextColor3 = Theme.PanelColor
	levelText.TextStrokeTransparency = 1

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -76, 0, 10)
	track.Position = UDim2.new(0, 70, 0.5, 0)
	track.AnchorPoint = Vector2.new(0, 0.5)
	track.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	track.BackgroundTransparency = 0.4
	track.BorderSizePixel = 0
	UiKit.corner(track, 5)
	track.Parent = panel
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Bar.FillColor
	fill.BorderSizePixel = 0
	UiKit.corner(fill, 5)
	fill.Parent = track

	local xpText = UiKit.label(panel, "", 12, Theme.BodyFont)
	xpText.Size = UDim2.new(1, -76, 0, 12)
	xpText.Position = UDim2.fromOffset(70, -2)
	xpText.TextXAlignment = Enum.TextXAlignment.Right
	xpText.Visible = false -- shown briefly after a gain, so the bar stays small on phones

	-- The whole bar is a button for the stats screen (no extra HUD button, Nir 30.11).
	local open = Instance.new("TextButton")
	open.Name = "OpenStats"
	open.BackgroundTransparency = 1
	open.Text = ""
	open.Size = UDim2.new(1, 22, 1, 12) -- taller than the bar and covers the "+N" badge: easier on phones
	open.Position = UDim2.fromOffset(0, -6)
	open.ZIndex = 5
	open.Parent = panel
	open.Activated:Connect(StatsPanel.toggle)
	UiKit.tapPad(open, StatsPanel.toggle, panel) -- still ~22 px high on phones: an easier hit area

	-- "+N" on the bar's right end while stat points wait to be spent.
	local pointsBadge = Instance.new("TextLabel")
	pointsBadge.Name = "StatPointsBadge"
	pointsBadge.AnchorPoint = Vector2.new(0.5, 0.5)
	pointsBadge.Position = UDim2.new(1, 2, 0, 0)
	pointsBadge.Size = UDim2.fromOffset(34, 22)
	pointsBadge.BackgroundColor3 = StatsConfig.BadgeColor
	pointsBadge.BorderSizePixel = 0
	pointsBadge.Font = Theme.Font
	pointsBadge.TextSize = 15
	pointsBadge.TextColor3 = Theme.PanelColor
	pointsBadge.ZIndex = 4
	pointsBadge.Visible = false
	UiKit.corner(pointsBadge, 11)
	pointsBadge.Parent = panel
	local badgeScale = Instance.new("UIScale") -- own pop only: the bar's Fit scale already applies
	badgeScale.Parent = pointsBadge
	local shownPoints = 0
	local function refreshBadge()
		local points = StatsPanel.points()
		pointsBadge.Visible = points > 0
		pointsBadge.Text = `+{points}`
		-- pops on every new point (a quick second level up shows here, not as a second card)
		local grew = points > shownPoints
		shownPoints = points
		if grew then
			badgeScale.Scale = 1.6
			TweenService:Create(badgeScale, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
	end
	localPlayer:GetAttributeChangedSignal("StatPoints"):Connect(refreshBadge)
	refreshBadge()

	local function floatGain(gain: number)
		local text = UiKit.label(gui, `+{UiKit.thousands(gain)} XP`, 20)
		text.AnchorPoint = Vector2.new(0, 1)
		text.Size = UDim2.fromOffset(120, 24)
		text.Position = barPosition + UDim2.fromOffset(barSize.X.Offset / 2 + 6, 0)
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.TextColor3 = Bar.FillColor
		local info = TweenInfo.new(Bar.GainSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(text, info, {
			Position = text.Position + UDim2.fromOffset(0, -34),
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		}):Play()
		task.delay(Bar.GainSeconds, function()
			text:Destroy()
		end)
	end

	local hideTextAt = 0
	local shownNext = 0
	local shownXp = Instance.new("NumberValue")
	local function showXp(value: number)
		if shownNext > 0 then
			xpText.Text = `{UiKit.thousands(math.round(value))} / {UiKit.thousands(shownNext)} XP`
		end
	end
	shownXp.Changed:Connect(showXp)
	local function countInfo(delta: number): TweenInfo
		return TweenInfo.new(UiKit.countSeconds(delta), Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	end
	local xpCount: Tween = TweenService:Create(shownXp, countInfo(1), { Value = 0 })
	local lastLevel: number?, lastXp: number? = nil, nil
	local waitedForLevel = false
	local function refresh()
		local level = localPlayer:GetAttribute("Level")
		local xp = localPlayer:GetAttribute("Xp")
		local nextXp = localPlayer:GetAttribute("XpNext")
		if type(level) ~= "number" or type(xp) ~= "number" or type(nextXp) ~= "number" then
			panel.Visible = false
			return
		end
		-- XP went DOWN on the same level: almost always a level-up whose Level / XpNext have not
		-- arrived yet (Asta 3, 5.12: one frame of "32 / 113 XP"). Wait a moment for them, once.
		if lastLevel == level and lastXp ~= nil and xp < lastXp and not waitedForLevel then
			waitedForLevel = true
			task.delay(0.15, refresh)
			return
		end
		waitedForLevel = false
		panel.Visible = true
		local maxed = nextXp <= 0
		levelText.Text = `Lv {level}`
		fill.BackgroundColor3 = if maxed then Bar.MaxColor else Bar.FillColor
		local share = if maxed then 1 else math.clamp(xp / nextXp, 0, 1)
		-- Feel pass 5.12: the XP number rolls up like the coin counter (a new level starts from 0).
		shownNext = nextXp
		if maxed then
			xpCount:Cancel()
			shownXp.Value = xp
			xpText.Text = "MAX"
		elseif lastLevel == nil or level ~= lastLevel or xp < lastXp :: number then
			xpCount:Cancel()
			shownXp.Value = if lastLevel ~= nil and level > lastLevel then 0 else xp
			showXp(shownXp.Value)
			if shownXp.Value ~= xp then
				xpCount = TweenService:Create(shownXp, countInfo(xp - shownXp.Value), { Value = xp })
				xpCount:Play()
			end
		else
			xpCount:Cancel()
			xpCount = TweenService:Create(shownXp, countInfo(xp - shownXp.Value), { Value = xp })
			xpCount:Play()
		end

		if lastLevel ~= nil and lastXp ~= nil then
			-- XP gained since the last update, across any level-ups in between.
			local gain = 0
			if level == lastLevel then
				gain = xp - lastXp
			elseif level > lastLevel then
				gain = LevelConfig.need(lastLevel) - lastXp + xp
				for between = lastLevel + 1, level - 1 do
					gain += LevelConfig.need(between)
				end
			end
			if gain > 0 then
				floatGain(gain)
				xpText.Visible = true
				hideTextAt = os.clock() + 2.5
				task.delay(2.6, function()
					if os.clock() >= hideTextAt then
						xpText.Visible = false
					end
				end)
			end
		end
		local info = TweenInfo.new(Bar.FillSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		if lastLevel ~= nil and level > lastLevel then
			fill.Size = UDim2.fromScale(0, 1) -- a new level starts the bar from empty
			pop:pop(1.25, 0.3)
		end
		TweenService:Create(fill, info, { Size = UDim2.fromScale(share, 1) }):Play()
		lastLevel, lastXp = level, xp
	end

	-- "LEVEL UP" card, top centre, with what the level unlocked.
	local card = UiKit.panel(gui, UDim2.fromOffset(320, 0), UDim2.fromScale(0.5, 0.22), Vector2.new(0.5, 0))
	card.Name = "LevelUpCard" -- StageHud holds its notices back while this shows
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.Visible = false
	local cardPop = UiKit.scaler(card)
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 2)
	list.Parent = card
	local padding = Instance.new("UIPadding")
	padding.PaddingTop, padding.PaddingBottom = UDim.new(0, 8), UDim.new(0, 10)
	padding.Parent = card
	local title = UiKit.label(card, "LEVEL UP!", 34)
	title.Size = UDim2.new(1, 0, 0, 38)
	title.TextColor3 = Theme.Gold
	local subtitle = UiKit.label(card, "", 20, Theme.BodyFont)
	subtitle.Size = UDim2.new(1, 0, 0, 24)
	local lines: { TextLabel } = {}
	local cardShownAt = -math.huge

	local lastUnlocks: { any } = {}
	local cardFrom = 0 -- the level before this card's first level up
	local function showCard(level: number, unlocks: { any }, from: number)
		-- #153 run: two level ups 5 s apart gave two full cards. One soon after the last one updates
		-- it quietly instead: same card, the newest level, all unlocks, no new pop or fanfare.
		-- Asta's #160 run: the card had gone (4 s) when the next level came 5 s later, so the merge
		-- still showed a second card. Now: card up = update it in place; card just gone = no new card,
		-- the "+N" badge on the bar pops instead.
		local quiet = os.clock() - cardShownAt < Bar.MergeSeconds
		local news = false -- an unlock worth its own card (a chapter, an armory tier), not just a point
		for _, text in unlocks do
			if type(text) == "string" and not string.find(text, "stat point", 1, true) then
				news = true
			end
		end
		if quiet and not card.Visible and not news then
			return
		end
		if quiet then
			local all = table.clone(lastUnlocks)
			for _, text in unlocks do
				table.insert(all, text)
			end
			unlocks = all
			from = math.min(from, cardFrom)
		end
		cardFrom = from
		lastUnlocks = table.clone(unlocks)
		for _, line in lines do
			line:Destroy()
		end
		table.clear(lines)
		subtitle.Text = `You are now level {level}`
		for _, text in unlocks do
			-- the server's "+1 stat point" unlock: the points line below counts them all (#160 run)
			if type(text) == "string" and not string.find(text, "stat point", 1, true) then
				local line = UiKit.label(card, `Unlocked: {text}`, 16, Theme.BodyFont)
				line.Size = UDim2.new(1, -16, 0, 20)
				line.TextColor3 = Bar.FillColor
				table.insert(lines, line)
			end
		end
		if StatsConfig.PointsPerLevel > 0 then -- every level gives points
			-- Asta's #153 run: two level ups read "+1" twice. One line counts them all.
			local points = math.max(1, level - from) * StatsConfig.PointsPerLevel
			local hint = UiKit.label(
				card,
				`+{points} stat point{if points == 1 then "" else "s"}: {if UserInputService.TouchEnabled
					then "tap"
					else "click"} the XP bar to spend`,
				14,
				Theme.BodyFont
			)
			hint.Size = UDim2.new(1, -16, 0, 18)
			hint.TextColor3 = StatsConfig.BadgeColor
			table.insert(lines, hint)
		end
		card.Visible = true
		if not quiet then
			cardPop:pop(1.4, 0.35)
			MusicDirector.playUi("LevelUp")
			if #lines > 0 then
				task.delay(0.6, MusicDirector.playUi, "Unlock")
			end
		end
		local shownAt = os.clock()
		cardShownAt = shownAt
		-- a merged card stays up the full time again from now (one card, kept up while it merges)
		task.delay(Bar.PopupSeconds, function()
			if cardShownAt == shownAt then
				card.Visible = false
			end
		end)
	end

	-- Zora 2 (Asta's run 2.12): LEVEL UP covered Hunter Rowan's lines every time. While a story line
	-- is on screen the card waits for it (at most 30 s); the XP bar itself still fills at once.
	-- Asta R4: also the "CHAPTER 1 COMPLETE" banner (any story card on screen, or queued: Busy).
	local function storyLineShown(): boolean
		-- 5.12 go-live audit (npa-21): a lore / waystone card hid LEVEL UP. Wait for it to close too.
		local discovery = gui.Parent and gui.Parent:FindFirstChild("DiscoveryCard")
		local open = discovery and discovery:FindFirstChild("Card", true)
		if open and open:IsA("GuiObject") and open.Visible then
			return true
		end
		local storyGui = gui.Parent and gui.Parent:FindFirstChild("StoryCard")
		if not storyGui then
			return false
		end
		if storyGui:GetAttribute("Busy") == true then
			return true
		end
		for _, child in storyGui:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				return true
			end
		end
		return false
	end
	local pendingLevel: { level: number, from: number, unlocks: { any } }? = nil
	Net.getEvent("StageEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if kind ~= "LevelUp" or type(payload) ~= "table" or type(payload.level) ~= "number" then
			return
		end
		local unlocks = if type(payload.unlocks) == "table" then payload.unlocks else {}
		-- Asta 3.12: two level ups in the first fight showed two cards, the second up to 25 s late.
		-- A level up that arrives while one is still waiting joins it: one card, the newest level.
		if pendingLevel then
			pendingLevel.level = math.max(pendingLevel.level, payload.level)
			pendingLevel.from = math.min(pendingLevel.from, payload.level - 1)
			for _, text in unlocks do
				table.insert(pendingLevel.unlocks, text)
			end
			return
		end
		local pending = { level = payload.level, from = payload.level - 1, unlocks = table.clone(unlocks) }
		pendingLevel = pending
		task.spawn(function()
			-- a chapter reward's level up arrives with its banner: give the story cards a moment to start
			task.wait(0.4)
			-- a chapter's banners and lines run ~16 s (coordinator 2.12); Asta 3.12: 30 s read as broken
			local waitUntil = os.clock() + Bar.StoryWaitSeconds
			-- free for 1.5 s in a row: the next chapter's lines can follow a short gap after its banner
			local freeSince: number? = nil
			local sawBusy = false -- nothing on screen: show at once
			while os.clock() < waitUntil do
				if storyLineShown() then
					sawBusy = true
					freeSince = nil
				else
					freeSince = freeSince or os.clock()
					if os.clock() - (freeSince :: number) >= (if sawBusy then 1.5 else 0) then
						break
					end
				end
				task.wait(0.25)
			end
			pendingLevel = nil
			showCard(pending.level, pending.unlocks, pending.from)
		end)
	end)

	-- Level, Xp and XpNext change together on the server: refresh once, after all of them arrived.
	local queued = false
	local function queueRefresh()
		if not queued then
			queued = true
			task.defer(function()
				queued = false
				refresh()
			end)
		end
	end
	for _, name in { "Level", "Xp", "XpNext" } do
		localPlayer:GetAttributeChangedSignal(name):Connect(queueRefresh)
	end
	refresh()

	Players.PlayerAdded:Connect(watchBursts)
	for _, player in Players:GetPlayers() do
		watchBursts(player)
	end
end

return XpBar
