--!strict
-- Placeholder stage HUD: reads the server's Stage_* attributes (never decides anything) and shows
-- the wave, creatures left, the pause countdown and short banners. During the pause the ready key
-- sends a "ready" intent; the server skips the pause only when everyone is ready.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LevelConfig = require(ReplicatedStorage.Shared.Config.LevelConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local UiKit = require(script.Parent.UiKit)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local RunView = require(script.Parent.RunView)
local HudVisibility = require(script.Parent.HudVisibility)

local Notices = UiConfig.Notices
local BANNER_SECONDS = 3

local StageHud = {}

local function attr(name: string): any
	if name == "Stage_State" then
		return RunView.state() -- a run only shows for its own players (audit 2.12)
	end
	return ReplicatedStorage:GetAttribute(name)
end

-- A "calm" notice (payload.calm, e.g. Welcome back) is not one to read through a card: it waits until
-- no menu, Daily Reward card or story line has been up for CalmClearSeconds (Asta, PR 238 check 4.12:
-- the daily card covered it, and in another run it sat right under Elder Maren's line).
local function cardsUp(): boolean
	local gui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return false
	end
	if HudVisibility.modalOpen() then
		return true
	end
	local daily = gui:FindFirstChild("DailyCard")
	local card = if daily then daily:FindFirstChild("Card") else nil
	if card and card:IsA("GuiObject") and card.Visible then
		return true
	end
	local story = gui:FindFirstChild("StoryCard")
	if story then
		if story:GetAttribute("Busy") == true then
			return true
		end
		for _, child in story:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				return true
			end
		end
	end
	return false
end

local function waitForCalm()
	local clearSince = os.clock()
	local giveUpAt = os.clock() + Notices.CalmMaxWaitSeconds
	while os.clock() < giveUpAt do
		if cardsUp() then
			clearSince = os.clock()
		elseif os.clock() - clearSince >= Notices.CalmClearSeconds then
			return
		end
		task.wait(0.2)
	end
end

local function label(parent: Instance, size: UDim2, position: UDim2, textSize: number): TextLabel
	local text = Instance.new("TextLabel")
	text.AnchorPoint = Vector2.new(0.5, 0)
	text.Position = position
	text.Size = size
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.TextSize = textSize
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.4
	text.Text = ""
	text.Parent = parent
	return text
end

function StageHud.start()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "StageHud"
	screenGui.ResetOnSpawn = false
	local status = label(screenGui, UDim2.fromOffset(520, 30), UDim2.new(0.5, 0, 0, 50), 24)
	local banner = label(screenGui, UDim2.fromOffset(600, 50), UDim2.new(0.5, 0, 0, 110), 36)
	-- First-sighting hint under the banner (a TextLabel: never takes input).
	local hint = label(screenGui, UDim2.new(0.9, 0, 0, 52), UDim2.new(0.5, 0, 0, 162), 22)
	hint.TextColor3 = Color3.fromRGB(255, 230, 150)
	hint.TextWrapped = true -- two lines on a phone
	hint.TextYAlignment = Enum.TextYAlignment.Top
	local hintWidth = Instance.new("UISizeConstraint")
	hintWidth.MaxSize = Vector2.new(760, 52)
	hintWidth.Parent = hint
	-- Touch screens have no Y key: a "Ready" button under the status line during the pause (Gauche).
	-- Bug hunt 6.12: a phone read "press Y when ready" and got no Ready button (Studio's phone view, and
	-- some phones, report a keyboard too). Any touch screen counts: the button also works with a mouse.
	local touch = UserInputService.TouchEnabled
	if touch then
		status.TextSize = 18
		-- The Ready button (y 82-122) takes the banner's old spot: banner and hint move down under it.
		banner.Position = UDim2.new(0.5, 0, 0, 126)
	end
	-- Small screens, also touch + keyboard ones (Asta 6, 2.12): notices at y 200, under the phone
	-- tutorial card (y 112-196 at the left) instead of beside it, in a narrow column clear of the
	-- right-side buttons (gear drops, world boss, Legends Book).
	local compactNotices = touch or UiKit.compact()
	if compactNotices then
		local notices = UiConfig.Notices
		hint.Position = UDim2.new(0.5, notices.CompactShiftX, 0, notices.CompactTop)
		hint.TextSize = notices.CompactTextSize
		hint.Size = UDim2.new(0.9, 0, 0, notices.CompactHeight)
		hintWidth.MaxSize = Vector2.new(notices.CompactMaxWidth, notices.CompactHeight)
	end
	-- Magna 8 (Asta 2.12: a long "Achievement: ...!" notice ran off both screen edges on a phone):
	-- long lines shrink to fit the box instead, never above the chosen size.
	local hintFit = Instance.new("UITextSizeConstraint")
	hintFit.MaxTextSize = hint.TextSize
	hintFit.MinTextSize = 11
	hintFit.Parent = hint
	hint.TextScaled = true
	local readyButton = Instance.new("TextButton")
	readyButton.AnchorPoint = Vector2.new(0.5, 0)
	readyButton.Position = UDim2.new(0.5, 0, 0, 82)
	readyButton.Size = UDim2.fromOffset(120, 40)
	readyButton.BackgroundColor3 = Color3.fromRGB(200, 140, 30)
	readyButton.Font = Enum.Font.GothamBlack
	readyButton.TextSize = 18
	readyButton.TextColor3 = Color3.new(1, 1, 1)
	readyButton.Text = "Ready"
	readyButton.Visible = false
	local readyCorner = Instance.new("UICorner")
	readyCorner.CornerRadius = UDim.new(0, 10)
	readyCorner.Parent = readyButton
	readyButton.Parent = screenGui
	-- Bug hunt 6.12: a way out of the arena run (two taps, so a thumb slip does not quit by accident).
	local leaveButton = Instance.new("TextButton")
	leaveButton.AnchorPoint = Vector2.new(0.5, 0)
	leaveButton.Position = UDim2.new(0.5, 0, 0, 128)
	leaveButton.Size = UDim2.fromOffset(120, 32)
	-- Bug hunt 6.12: on a phone y 128 is mid-screen, right over the hero. Small screens put it in the
	-- top-right corner instead (nothing else sits there on a phone; Roblox's player list is a top-bar
	-- button there).
	local function placeLeave()
		local corner = touch or UiKit.compact()
		local anchor = if corner then Vector2.new(1, 0) else Vector2.new(0.5, 0)
		if leaveButton.AnchorPoint ~= anchor then
			leaveButton.AnchorPoint = anchor
			leaveButton.Position = if corner then UDim2.new(1, -12, 0, 8) else UDim2.new(0.5, 0, 0, 128)
			leaveButton.Size = if corner then UDim2.fromOffset(120, 36) else UDim2.fromOffset(120, 32)
		end
	end
	leaveButton.BackgroundColor3 = Color3.fromRGB(110, 40, 40)
	leaveButton.Font = Enum.Font.GothamBold
	leaveButton.TextSize = 14
	leaveButton.TextColor3 = Color3.new(1, 1, 1)
	leaveButton.Text = "Leave arena"
	leaveButton.Visible = false
	local leaveCorner = Instance.new("UICorner")
	leaveCorner.CornerRadius = UDim.new(0, 8)
	leaveCorner.Parent = leaveButton
	leaveButton.Parent = screenGui
	screenGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Once per creature type per run, for this player; several at once queue up.
	local hinted: { [string]: boolean } = {}
	local hintQueue: { string } = {}
	local hintUntil = 0
	local function onCreature(instance: Instance)
		local typeId = instance:GetAttribute("Creature")
		local text = if type(typeId) == "string" then WaveConfig.CreatureHints[typeId] else nil
		if not text then
			return
		end
		local key = `{tostring(instance:GetAttribute("RunId"))}:{typeId}`
		if hinted[key] then
			return
		end
		hinted[key] = true
		table.insert(hintQueue, text)
	end
	for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
		onCreature(instance)
	end
	CollectionService:GetInstanceAddedSignal(CombatConfig.Tag):Connect(onCreature)

	-- Wave numbers are shown per stage (stage 2's wave 11 = "Wave 1/10").
	local function stageWave(n: any): number
		local first = attr("Stage_FirstWave")
		return if type(n) == "number" and type(first) == "number" then n - first + 1 else (n or 0)
	end
	local function stageName(): string
		local name = attr("Stage_Name")
		return if type(name) == "string" then name else "Stage 1"
	end

	local bannerUntil = 0
	local function showBanner(text: string)
		banner.Text = text
		bannerUntil = os.clock() + BANNER_SECONDS
	end

	local function onEvent(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "WaveStarted" then
			showBanner(`{stageName()} - Wave {stageWave(payload.wave)}`)
		elseif kind == "WaveCleared" then
			local coins = if type(payload.coins) == "number" and payload.coins > 0 then payload.coins else 0
			showBanner(
				if coins > 0
					then `Wave {stageWave(payload.wave)} cleared  +{coins} coins`
					else `Wave {stageWave(payload.wave)} cleared`
			)
		elseif kind == "RoomUnlocked" then
			showBanner("A new room is open!")
		elseif kind == "RunLost" then
			showBanner(if #Players:GetPlayers() <= 1 then "You are down" else "Everyone is down")
		elseif kind == "RunWon" then
			local name = if type(payload.name) == "string" then payload.name else "Stage 1"
			showBanner(`{name} cleared!`)
			if type(payload.nextLocked) == "string" then
				table.insert(hintQueue, payload.nextLocked) -- why the run did not go on
			end
		elseif kind == "StageCleared" then
			showBanner(`{payload.name} cleared! {payload.nextName} is next`)
		elseif kind == "Notice" and type(payload.text) == "string" and payload.calm == true and not payload.calmed then
			task.spawn(function()
				waitForCalm()
				payload.calmed = true
				onEvent(kind, payload)
			end)
		elseif kind == "Notice" and type(payload.text) == "string" then
			-- server message for this player only (forge, run summary): shown at once on the hint line,
			-- so a banner sent at the same moment (e.g. "Stage 1 cleared!") does not hide it
			-- A notice sent with a level up (e.g. a "reach level N" feat) waits until the LEVEL UP card
			-- is gone, so it never covers the card's "+1 stat point" line (Asta test 30.11).
			local xpGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
			local xpBar = if xpGui then xpGui:FindFirstChild("XpBar") else nil
			local card = if xpBar then xpBar:FindFirstChild("LevelUpCard", true) else nil
			local text = payload.text
			-- Magna 7: right after YOUR kill it also waits for the death burst (KillJuice).
			local juice = if xpGui then xpGui:FindFirstChild("KillJuice") else nil
			local holdUntil = if juice then juice:GetAttribute("HoldNoticesUntil") else nil
			local burstWait = if type(holdUntil) == "number" then math.max(0, holdUntil - os.clock()) else 0
			task.delay(
				math.max(
					if card and card:IsA("GuiObject") and card.Visible then LevelConfig.Bar.PopupSeconds + 0.1 else 0,
					burstWait
				),
				function()
					-- Asta 3.12: ~20 notices in the first 24 s of fighting, each one pushing the last off
					-- the screen at once. Now they queue in order (no repeats), a backlog shows each one
					-- for less time, and the oldest waiting ones drop past the cap.
					if text == hint.Text or table.find(hintQueue, text) then
						return
					end
					table.insert(hintQueue, text)
					while #hintQueue > Notices.MaxQueued do
						table.remove(hintQueue, 1)
					end
				end
			)
		end
	end
	Net.getEvent("StageEvent").OnClientEvent:Connect(onEvent)

	local readyRequest = Net.getEvent("ReadyRequest")
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == WaveConfig.Run.ReadyKey and attr("Stage_State") == "Pause" then
			readyRequest:FireServer()
		end
	end)
	local leaveArmedUntil = 0
	leaveButton.Activated:Connect(function()
		if os.clock() < leaveArmedUntil then
			leaveArmedUntil = 0
			Net.getEvent("LeaveRunRequest"):FireServer()
			leaveButton.Text = "Leave arena"
			return
		end
		leaveArmedUntil = os.clock() + 3
		leaveButton.Text = "Tap again to leave"
		task.delay(3, function()
			if os.clock() >= leaveArmedUntil then
				leaveButton.Text = "Leave arena"
			end
		end)
	end)
	readyButton.Activated:Connect(function()
		if attr("Stage_State") == "Pause" then
			readyRequest:FireServer()
			readyButton.Text = "Ready ✓"
		end
	end)

	-- Playtest 3.12: a notice already on screen (e.g. "Bounty paid") was covered by a LEVEL UP card that
	-- popped a moment later. While the card shows, the notice hides and its clock stands still.
	local levelCard: GuiObject? = nil
	local function levelCardUp(): boolean
		if not levelCard or not levelCard.Parent then
			local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
			local xpBar = if playerGui then playerGui:FindFirstChild("XpBar") else nil
			local found = if xpBar then xpBar:FindFirstChild("LevelUpCard", true) else nil
			levelCard = if found and found:IsA("GuiObject") then found else nil
		end
		return levelCard ~= nil and levelCard.Visible
	end

	-- Bug hunt 4 recheck: the open Menu sheet (x 12-233) covered the left of a notice, cutting words.
	-- Treated like the LEVEL UP card: the notice waits, then gets a fair look.
	local menuSheet: GuiObject? = nil
	local function menuUp(): boolean
		if not menuSheet or not menuSheet.Parent then
			local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
			local found = if playerGui then playerGui:FindFirstChild("MenuSheet", true) else nil
			menuSheet = if found and found:IsA("GuiObject") then found else nil
		end
		return menuSheet ~= nil and menuSheet.Visible
	end

	local wasCardUp = false
	RunService.RenderStepped:Connect(function(dt: number)
		-- Asta 3.12: phone notices sat under the tutorial card (left, y 112-196): lower while it shows
		if compactNotices then
			local step = Players.LocalPlayer:GetAttribute("TutorialStep")
			local tutorial = type(step) == "number" and step < UiConfig.Tutorial.DoneStep
			-- #153 run: under the card, a two-line notice ran into the coin counter on a short phone. While
			-- the card shows, the notice sits beside it instead, in the gap right of the card.
			local x = if tutorial then Notices.TutorialShiftX else Notices.CompactShiftX
			if hint.Position.X.Offset ~= x then
				hint.Position = UDim2.new(0.5, x, 0, Notices.CompactTop)
				hintWidth.MaxSize = Vector2.new(
					if tutorial then Notices.TutorialMaxWidth else Notices.CompactMaxWidth,
					Notices.CompactHeight
				)
			end
		end
		local cardUp = levelCardUp() or menuUp()
		hint.Visible = not cardUp
		-- #153 run: a notice the LEVEL UP card covered came back for 0.1 s. It gets a fair look after.
		if wasCardUp and not cardUp and hint.Text ~= "" then
			hintUntil = math.max(hintUntil, os.clock() + Notices.BusySeconds)
		end
		wasCardUp = cardUp
		if cardUp and hint.Text ~= "" then
			hintUntil += dt
		end
		local state = attr("Stage_State")
		local paused = touch and state == "Pause"
		if paused and not readyButton.Visible then
			readyButton.Text = "Ready"
		end
		readyButton.Visible = paused
		leaveButton.Visible = state ~= "Idle" and Players.LocalPlayer:GetAttribute("InRun") == true
		if leaveButton.Visible then
			placeLeave()
		end
		local wave = attr("Stage_Wave") or 0
		local first = attr("Stage_FirstWave") or 1
		local count = (attr("Stage_LastWave") or attr("Stage_WaveCount") or 0) - first + 1
		wave = stageWave(wave)
		if state == "Pause" then
			local left = math.max(0, math.ceil((attr("Stage_PauseEndsAt") or 0) - workspace:GetServerTimeNow()))
			status.Text = if touch
				then `{stageName()} - Wave {wave}/{count} in {left}s`
				else `{stageName()} - Wave {wave}/{count} in {left}s  (press {WaveConfig.Run.ReadyKey.Name} when ready)`
		elseif state == "Wave" then
			status.Text = `{stageName()} - Wave {wave}/{count}  -  {attr("Stage_Alive") or 0} left`
		elseif state == "Lost" then
			status.Text = "Retrying..."
		elseif state == "Won" then
			status.Text = `{stageName()} cleared!`
		else
			local countdownEndsAt = attr("Stage_CountdownEndsAt") or 0
			local blocked = Players.LocalPlayer:GetAttribute("PadBlocked")
			if type(blocked) == "string" then
				status.Text = blocked
			elseif countdownEndsAt > 0 then
				local left = math.max(0, math.ceil(countdownEndsAt - workspace:GetServerTimeNow()))
				local mode = if attr("Stage_Difficulty") == "Nightmare" then "NIGHTMARE " else ""
				status.Text = `{mode}{stageName()} starts in {left}s  ({attr("Stage_PadCount") or 0} on the pad)`
			else
				status.Text = ""
			end
		end
		if os.clock() > bannerUntil then
			banner.Text = ""
		end
		if os.clock() > hintUntil then
			local nextHint = table.remove(hintQueue, 1)
			if nextHint then
				hint.Text = nextHint
				hintUntil = os.clock()
					+ (if #hintQueue > 0 then Notices.BusySeconds else WaveConfig.CreatureHintSeconds)
			else
				hint.Text = ""
			end
		end
	end)
end

return StageHud
