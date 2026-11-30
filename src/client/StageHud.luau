--!strict
-- Placeholder stage HUD: reads the server's Stage_* attributes (never decides anything) and shows
-- the wave, creatures left, the pause countdown and short banners. During the pause the ready key
-- sends a "ready" intent; the server skips the pause only when everyone is ready.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)

local BANNER_SECONDS = 3

local StageHud = {}

local function attr(name: string): any
	return ReplicatedStorage:GetAttribute(name)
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
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	if touch then
		status.TextSize = 18
	end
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

	local bannerUntil = 0
	local function showBanner(text: string)
		banner.Text = text
		bannerUntil = os.clock() + BANNER_SECONDS
	end

	Net.getEvent("StageEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "WaveStarted" then
			showBanner(`Wave {payload.wave}`)
		elseif kind == "WaveCleared" then
			local coins = if type(payload.coins) == "number" and payload.coins > 0 then payload.coins else 0
			showBanner(
				if coins > 0 then `Wave {payload.wave} cleared  +{coins} coins` else `Wave {payload.wave} cleared`
			)
		elseif kind == "RoomUnlocked" then
			showBanner("A new room is open!")
		elseif kind == "RunLost" then
			showBanner("Everyone is down")
		elseif kind == "RunWon" then
			showBanner("Stage 1 cleared!")
		elseif kind == "Notice" and type(payload.text) == "string" then
			-- server message for this player only (forge, run summary): shown at once on the hint line,
			-- so a banner sent at the same moment (e.g. "Stage 1 cleared!") does not hide it
			table.insert(hintQueue, 1, payload.text)
			hintUntil = 0
		end
	end)

	local readyRequest = Net.getEvent("ReadyRequest")
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == WaveConfig.Run.ReadyKey and attr("Stage_State") == "Pause" then
			readyRequest:FireServer()
		end
	end)
	readyButton.Activated:Connect(function()
		if attr("Stage_State") == "Pause" then
			readyRequest:FireServer()
			readyButton.Text = "Ready ✓"
		end
	end)

	RunService.RenderStepped:Connect(function()
		local state = attr("Stage_State")
		local paused = touch and state == "Pause"
		if paused and not readyButton.Visible then
			readyButton.Text = "Ready"
		end
		readyButton.Visible = paused
		local wave = attr("Stage_Wave") or 0
		local count = attr("Stage_WaveCount") or 0
		if state == "Pause" then
			local left = math.max(0, math.ceil((attr("Stage_PauseEndsAt") or 0) - workspace:GetServerTimeNow()))
			status.Text = if touch
				then `Wave {wave}/{count} in {left}s`
				else `Wave {wave}/{count} in {left}s  (press {WaveConfig.Run.ReadyKey.Name} when ready)`
		elseif state == "Wave" then
			status.Text = `Wave {wave}/{count}  -  {attr("Stage_Alive") or 0} left`
		elseif state == "Lost" then
			status.Text = "Retrying..."
		elseif state == "Won" then
			status.Text = "Stage 1 cleared!"
		else
			local countdownEndsAt = attr("Stage_CountdownEndsAt") or 0
			local blocked = Players.LocalPlayer:GetAttribute("PadBlocked")
			if type(blocked) == "string" then
				status.Text = blocked
			elseif countdownEndsAt > 0 then
				local left = math.max(0, math.ceil(countdownEndsAt - workspace:GetServerTimeNow()))
				local mode = if attr("Stage_Difficulty") == "Nightmare" then "NIGHTMARE " else ""
				status.Text = `{mode}Stage 1 starts in {left}s  ({attr("Stage_PadCount") or 0} on the pad)`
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
				hintUntil = os.clock() + WaveConfig.CreatureHintSeconds
			else
				hint.Text = ""
			end
		end
	end)
end

return StageHud
