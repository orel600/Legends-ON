--!strict
-- Placeholder stage HUD: reads the server's Stage_* attributes (never decides anything) and shows
-- the wave, creatures left, the pause countdown and short banners. During the pause the ready key
-- sends a "ready" intent; the server skips the pause only when everyone is ready.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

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
	screenGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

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
			showBanner(`Wave {payload.wave} cleared`)
		elseif kind == "RoomUnlocked" then
			showBanner("A new room is open!")
		elseif kind == "RunLost" then
			showBanner("Everyone is down")
		elseif kind == "RunWon" then
			showBanner("Stage 1 cleared!")
		end
	end)

	local readyRequest = Net.getEvent("ReadyRequest")
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == WaveConfig.Run.ReadyKey and attr("Stage_State") == "Pause" then
			readyRequest:FireServer()
		end
	end)

	RunService.RenderStepped:Connect(function()
		local state = attr("Stage_State")
		local wave = attr("Stage_Wave") or 0
		local count = attr("Stage_WaveCount") or 0
		if state == "Pause" then
			local left = math.max(0, math.ceil((attr("Stage_PauseEndsAt") or 0) - workspace:GetServerTimeNow()))
			status.Text = `Wave {wave}/{count} in {left}s  (press {WaveConfig.Run.ReadyKey.Name} when ready)`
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
				status.Text = `Stage 1 starts in {left}s  ({attr("Stage_PadCount") or 0} on the pad)`
			else
				status.Text = ""
			end
		end
		if os.clock() > bannerUntil then
			banner.Text = ""
		end
	end)
end

return StageHud
