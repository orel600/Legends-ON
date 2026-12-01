--!strict
-- Hero stats screen (Nir 30.11). Spend stat points earned on level up, or reset them for coins.
-- No HUD button of its own (the HUD stays clean): opened by tapping the XP bar, from the phone
-- Menu ("Hero"), or with StatsConfig.OpenKey on PC. While points wait, the XP bar shows "+N".
-- Reads ONLY attributes the server's HeroStatsService sets: StatPoints, Stat_<Id>, StatRespecCost,
-- plus Level and Coins. Asks through the "StatRequest" remote function; the server decides.
-- Numbers and stats in StatsConfig.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local StatsConfig = require(ReplicatedStorage.Shared.Config.StatsConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local HudVisibility = require(script.Parent.HudVisibility)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)

local Theme = UiConfig.Theme
local localPlayer = Players.LocalPlayer
local WIDTH = 360
local ROW = 64
local TOP = 92

local StatsPanel = {}

local panel: Frame? = nil
local refreshFn: (() -> ())? = nil

local function number(name: string): number
	local value = localPlayer:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function percent(share: number): string
	local value = math.round(share * 1000) / 10
	return if value == math.floor(value) then `+{value // 1}%` else `+{value}%`
end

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

-- Unspent points (0 until the server has sent them).
function StatsPanel.points(): number
	return number("StatPoints")
end

function StatsPanel.open()
	-- Not over the title screen, class picker or settings (they own the screen while up).
	if panel and not panel.Visible and HudVisibility.modalOpen() then
		return
	end
	if panel and localPlayer:GetAttribute("StatPoints") ~= nil then
		panel.Visible = true
		if refreshFn then
			refreshFn()
		end
		MusicDirector.playUi("Whoosh")
	end
end

function StatsPanel.close()
	if panel then
		panel.Visible = false
	end
end

function StatsPanel.toggle()
	if panel and panel.Visible then
		StatsPanel.close()
	else
		StatsPanel.open()
	end
end

function StatsPanel.start()
	local gui = UiKit.screen("StatsPanel", 24)
	local rows = #StatsConfig.Stats
	local p = UiKit.panel(
		gui,
		UDim2.fromOffset(WIDTH, TOP + ROW * rows + 104),
		UDim2.fromScale(0.5, 0.5),
		Vector2.new(0.5, 0.5)
	)
	p.Name = "Panel" -- HudVisibility hides the HUD while it shows
	p.BackgroundTransparency = 0.05
	p.Visible = false
	UiKit.scaler(p)
	panel = p

	local title = UiKit.label(p, "HERO STATS", 26)
	title.Size = UDim2.new(1, 0, 0, 36)
	title.Position = UDim2.fromOffset(0, 8)
	title.TextColor3 = Theme.Gold

	local pointsText = UiKit.label(p, "", 18, Theme.BodyFont)
	pointsText.Size = UDim2.new(1, -24, 0, 24)
	pointsText.Position = UDim2.fromOffset(12, 46)

	local closeX = button(p, "X", UDim2.fromOffset(40, 40), UDim2.new(1, -48, 0, 8))
	closeX.Activated:Connect(StatsPanel.close)

	type Row = { stat: StatsConfig.Stat, value: TextLabel, effect: TextLabel, plus: TextButton, fill: Frame }
	local rowList: { Row } = {}
	local busy = false
	local message = UiKit.label(p, "", 15, Theme.BodyFont)

	local function say(text: string, good: boolean)
		message.Text = text
		message.TextColor3 = if good then Color3.fromRGB(150, 230, 150) else Theme.Red
		local shown = text
		task.delay(2.5, function()
			if message.Text == shown then
				message.Text = ""
			end
		end)
	end

	local function ask(kind: string, id: string?): boolean
		if busy then
			return false
		end
		busy = true
		local ok, answer = pcall(function(): any
			return Net.getFunction("StatRequest"):InvokeServer(kind, id)
		end)
		busy = false
		if ok and type(answer) == "table" and type(answer[2]) == "string" then
			say(answer[2], answer[1] == true)
			return answer[1] == true
		end
		say("Try again", false)
		return false
	end

	for index, stat in StatsConfig.Stats do
		local y = TOP + (index - 1) * ROW
		local holder = Instance.new("Frame")
		holder.Size = UDim2.new(1, -24, 0, ROW - 8)
		holder.Position = UDim2.fromOffset(12, y)
		holder.BackgroundColor3 = Color3.fromRGB(40, 40, 52)
		holder.BorderSizePixel = 0
		UiKit.corner(holder, 8)
		holder.Parent = p

		local stripe = Instance.new("Frame")
		stripe.Size = UDim2.new(0, 6, 1, -12)
		stripe.Position = UDim2.fromOffset(6, 6)
		stripe.BackgroundColor3 = stat.Color
		stripe.BorderSizePixel = 0
		UiKit.corner(stripe, 3)
		stripe.Parent = holder

		local name = UiKit.label(holder, stat.Name, 20)
		name.Size = UDim2.fromOffset(150, 24)
		name.Position = UDim2.fromOffset(20, 4)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextColor3 = stat.Color

		local effect = UiKit.label(holder, "", 14, Theme.BodyFont)
		effect.Size = UDim2.fromOffset(190, 18)
		effect.Position = UDim2.fromOffset(20, 28)
		effect.TextXAlignment = Enum.TextXAlignment.Left

		-- Thin progress line toward the cap.
		local track = Instance.new("Frame")
		track.Size = UDim2.fromOffset(190, 4)
		track.Position = UDim2.fromOffset(20, 48)
		track.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		track.BackgroundTransparency = 0.4
		track.BorderSizePixel = 0
		track.Parent = holder
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = stat.Color
		fill.BorderSizePixel = 0
		fill.Parent = track

		local value = UiKit.label(holder, "", 18)
		value.Size = UDim2.fromOffset(60, 24)
		value.Position = UDim2.new(1, -120, 0.5, 0)
		value.AnchorPoint = Vector2.new(0, 0.5)

		local plus = button(holder, "+", UDim2.fromOffset(48, 48), UDim2.new(1, -54, 0.5, 0))
		plus.AnchorPoint = Vector2.new(0, 0.5)
		plus.TextSize = 30
		plus.Activated:Connect(function()
			if ask("Add", stat.Id) then
				MusicDirector.playUi("Coins")
			end
		end)

		table.insert(rowList, { stat = stat, value = value, effect = effect, plus = plus, fill = fill })
	end

	local bottom = TOP + ROW * rows
	message.Size = UDim2.new(1, -24, 0, 20)
	message.Position = UDim2.fromOffset(12, bottom)

	-- Reset: the first tap asks to confirm (it may cost coins), the second does it.
	local resetButton = button(p, "", UDim2.new(1, -24, 0, 48), UDim2.fromOffset(12, bottom + 26))
	resetButton.TextSize = 17
	local confirming = false
	local function resetLabel()
		local cost = number("StatRespecCost")
		local price = if cost > 0 then `{UiKit.thousands(cost)} coins` else "free"
		resetButton.Text = if confirming then `Tap again to reset ({price})` else `Reset points ({price})`
		resetButton.BackgroundColor3 = if confirming then Color3.fromRGB(150, 60, 50) else Color3.fromRGB(50, 50, 64)
	end
	resetButton.Activated:Connect(function()
		if not confirming then
			confirming = true
			resetLabel()
			task.delay(3, function()
				if confirming then
					confirming = false
					resetLabel()
				end
			end)
			return
		end
		confirming = false
		resetLabel()
		ask("Reset")
	end)

	local hint = UiKit.label(p, "", 13, Theme.BodyFont)
	hint.Size = UDim2.new(1, -24, 0, 18)
	hint.Position = UDim2.fromOffset(12, bottom + 80)
	hint.TextTransparency = 0.35
	hint.Text = if UiKit.isTouch()
		then "Level up to earn points. Open this by tapping the XP bar."
		else `Level up to earn points. Open: click the XP bar or press {StatsConfig.OpenKey.Name}.`

	local function refresh()
		local points = StatsPanel.points()
		pointsText.Text = if points > 0
			then `{points} point{if points == 1 then "" else "s"} to spend`
			else "No points to spend"
		pointsText.TextColor3 = if points > 0 then Theme.Gold else Theme.TextColor
		for _, row in rowList do
			local spent = number(StatsConfig.attribute(row.stat.Id))
			local maxed = spent >= row.stat.MaxPoints
			row.value.Text = `{spent}/{row.stat.MaxPoints}`
			row.effect.Text = `{row.stat.Blurb} {percent(spent * row.stat.PerPoint)}`
			row.fill.Size = UDim2.fromScale(math.clamp(spent / row.stat.MaxPoints, 0, 1), 1)
			local canAdd = points > 0 and not maxed
			row.plus.Text = if maxed then "MAX" else "+"
			row.plus.TextSize = if maxed then 14 else 30
			row.plus.AutoButtonColor = canAdd
			row.plus.BackgroundColor3 = if canAdd then Color3.fromRGB(70, 140, 80) else Color3.fromRGB(50, 50, 64)
		end
		resetLabel()
	end
	refreshFn = refresh

	local names = { "StatPoints", "StatRespecCost" }
	for _, stat in StatsConfig.Stats do
		table.insert(names, StatsConfig.attribute(stat.Id))
	end
	local queued = false
	for _, name in names do
		localPlayer:GetAttributeChangedSignal(name):Connect(function()
			if not queued then
				queued = true
				task.defer(function()
					queued = false
					refresh()
				end)
			end
		end)
	end
	refresh()

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == StatsConfig.OpenKey then
			StatsPanel.toggle()
		end
	end)

	-- Studio test hook (StudioTestHooks): the server sets Test_StatsPanel on the player.
	localPlayer:GetAttributeChangedSignal("Test_StatsPanel"):Connect(function()
		if localPlayer:GetAttribute("Test_StatsPanel") == true then
			StatsPanel.open()
		else
			StatsPanel.close()
		end
	end)

	-- Points given back after a change to the stat system (StatsConfig.Version). An attribute, not
	-- an event, so the note is not lost if it arrives before this client starts.
	local function refundNote()
		if localPlayer:GetAttribute("StatsRefunded") == true then
			StatsPanel.open()
			say("The stat system changed: all your points are back. Spend them again!", true)
		end
	end
	localPlayer:GetAttributeChangedSignal("StatsRefunded"):Connect(refundNote)
	refundNote()
end

return StatsPanel
