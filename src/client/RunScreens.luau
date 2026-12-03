--!strict
-- Victory and defeat panels (Gauche). Driven by the server's StageEvent "RunWon" / "RunLost" and
-- the Stage_* attributes; never decides anything.
--   Victory: run time, waves, your kills / damage / best combo, the server's run summary (the
--            RewardService "Notice" that arrives with the win: coins, best time) and a countdown
--            back to the lobby.
--   Defeat:  "DEFEATED", the wave you retry from, a short tip.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local ComboCounter = require(script.Parent.ComboCounter)
local UiKit = require(script.Parent.UiKit)
local RunView = require(script.Parent.RunView)

local Config = UiConfig.RunScreens
local Theme = UiConfig.Theme

local DEFEAT_TIPS = {
	"Guard (hold) blocks hits from the front.",
	"Charged attacks break armor and guards.",
	"Downed friends can be revived: hold Revive near them.",
	"Watch for the glow on the ground: step out of it.",
	"Stay together: creatures split up when you do.",
}

local RunScreens = {}

local function attr(name: string): any
	if name == "Stage_State" then
		return RunView.state() -- a run only shows for its own players (audit 2.12)
	end
	return ReplicatedStorage:GetAttribute(name)
end

local function formatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- The wave a lost run restarts from (WaveDirector's RetryMode): the first wave of its room.
local function retryWave(wave: number): number
	local waves = WaveConfig.Waves :: { any }
	if WaveConfig.Run.RetryMode ~= "Milestone" or not waves[wave] then
		return 1
	end
	local room = waves[wave].Room
	for index, def in waves do
		if def.Room == room then
			return index
		end
	end
	return 1
end

function RunScreens.start()
	local gui = UiKit.screen("RunScreens", 6)
	local dim = Instance.new("Frame")
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 1
	dim.BorderSizePixel = 0
	dim.Visible = false
	dim.Parent = gui
	gui.IgnoreGuiInset = true

	local panel, pop = UiKit.window(
		dim,
		UDim2.fromOffset(420, 300),
		UDim2.fromScale(0.5, 0.45),
		Vector2.new(0.5, 0.5),
		{ name = "Card" }
	)
	local fit = Instance.new("UISizeConstraint")
	fit.MaxSize = Vector2.new(420, 300)
	fit.Parent = panel
	panel.Size = UDim2.new(0.92, 0, 0, 300)

	local title = UiKit.label(panel, "", 44)
	title.Size = UDim2.new(1, 0, 0, 60)
	title.Position = UDim2.fromOffset(0, 14)
	local subtitle = UiKit.label(panel, "", 18, Theme.BodyFont)
	subtitle.Size = UDim2.new(1, 0, 0, 24)
	subtitle.Position = UDim2.fromOffset(0, 72)
	local body = UiKit.label(panel, "", 20, Theme.BodyFont)
	body.Size = UDim2.new(1, -40, 0, 150)
	body.Position = UDim2.fromOffset(20, 104)
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.TextWrapped = true
	body.LineHeight = 1.15
	local footer = UiKit.label(panel, "", 16, Theme.BodyFont)
	footer.Size = UDim2.new(1, 0, 0, 24)
	footer.Position = UDim2.new(0, 0, 1, -34)
	footer.TextColor3 = Theme.MutedText

	local shownKind: string? = nil
	local hideAt = math.huge
	local wonAt = 0
	local runStartedAt = os.clock()
	local summary: { text: string, at: number }? = nil

	local function show(kind: string, color: Color3)
		shownKind = kind
		title.TextColor3 = color
		local stroke = panel:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = color
		end
		dim.Visible = true
		dim.BackgroundTransparency = 1
		TweenService:Create(dim, TweenInfo.new(Config.FadeSeconds), { BackgroundTransparency = 0.55 }):Play()
		pop:pop(0.6, 0.35)
	end

	local function hide()
		shownKind = nil
		hideAt = math.huge
		dim.Visible = false
	end

	-- Waves in this stage: Stage_FirstWave..Stage_LastWave when the server sets them (multi-stage),
	-- else the whole run.
	local function stageWaves(): number
		local first, last = attr("Stage_FirstWave"), attr("Stage_LastWave")
		if type(first) == "number" and type(last) == "number" and last >= first then
			return last - first + 1
		end
		return attr("Stage_WaveCount") or 0
	end

	local function victoryBody()
		local stats = ComboCounter.stats
		local lines = {
			`Time  {formatTime(os.clock() - runStartedAt)}     Waves  {stageWaves()}`,
			`Kills  {stats.kills}     Damage  {UiKit.thousands(stats.damage)}     Best combo  {stats.bestCombo}`,
		}
		if summary and math.abs(summary.at - wonAt) <= Config.SummaryWindowSeconds then
			table.insert(lines, "")
			for piece in string.gmatch(summary.text, "[^|]+") do
				local trimmed = string.match(piece, "^%s*(.-)%s*$")
				if trimmed and trimmed ~= "" and not string.find(trimmed, "^Run time") then
					table.insert(lines, trimmed)
				end
			end
		end
		body.Text = table.concat(lines, "\n")
	end

	Net.getEvent("StageEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if
			kind == "Notice"
			and type(payload) == "table"
			and type(payload.text) == "string"
			and payload.summary == true
		then
			summary = { text = payload.text, at = os.clock() }
			if shownKind == "Won" then
				victoryBody() -- the summary came just after the win
			end
		elseif kind == "RunWon" then
			wonAt = os.clock()
			title.Text = "VICTORY!"
			local name = if type(payload) == "table" and type(payload.name) == "string"
				then payload.name
				else attr("Stage_Name")
			local stageName = if type(name) == "string" and name ~= "" then name else "Stage"
			subtitle.Text = if attr("Stage_Difficulty") == "Nightmare"
				then `{stageName} cleared on Nightmare`
				else `{stageName} cleared`
			victoryBody()
			show("Won", Config.VictoryColor)
			hideAt = os.clock() + WaveConfig.Run.WinReturnSeconds
		elseif kind == "RunLost" then
			local wave = attr("Stage_Wave") or 1
			title.Text = "DEFEATED"
			subtitle.Text = `Everyone is down on wave {wave}`
			body.Text = `Back to wave {retryWave(wave)}...\n\nTip: {DEFEAT_TIPS[math.random(#DEFEAT_TIPS)]}`
			footer.Text = ""
			show("Lost", Config.DefeatColor)
			hideAt = os.clock() + Config.LoseHoldSeconds
		end
	end)

	-- A new run (state leaves the lobby): reset the clock and the stats.
	local lastState = attr("Stage_State")
	RunView.onChanged(function()
		local state = attr("Stage_State")
		if (lastState == "Idle" or lastState == "Won" or lastState == nil) and state ~= "Idle" and state ~= "Won" then
			runStartedAt = os.clock()
			ComboCounter.resetStats()
		end
		if state == "Idle" and shownKind == "Won" then
			hide()
		end
		lastState = state
	end)

	RunService.Heartbeat:Connect(function()
		if not shownKind then
			return
		end
		if shownKind == "Won" then
			local left = math.max(0, math.ceil(hideAt - os.clock()))
			footer.Text = `Back to the lobby in {left}s`
		end
		if os.clock() >= hideAt then
			hide()
		end
	end)

	-- Your own character respawning in the lobby also closes a leftover panel.
	Players.LocalPlayer.CharacterAdded:Connect(function()
		if shownKind == "Won" and attr("Stage_State") == "Idle" then
			hide()
		end
	end)
end

return RunScreens
