--!strict
-- Big portal countdown (Gauche): while the start pad counts down (Stage_CountdownEndsAt, server
-- time), a large number pops in the middle of the screen each second, with who is on the pad, and
-- "GO!" at zero. Reads only the server's attributes; StageHud keeps its own status line.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)

local Theme = UiConfig.Theme

local PortalCountdown = {}

function PortalCountdown.start()
	local gui = UiKit.screen("PortalCountdown", 7)
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.38)
	holder.Size = UDim2.fromOffset(300, 160)
	holder.BackgroundTransparency = 1
	holder.Visible = false
	holder.Parent = gui
	local pop = UiKit.scaler(holder)

	local number = UiKit.label(holder, "", 110)
	number.Size = UDim2.new(1, 0, 0, 120)
	number.TextColor3 = Theme.Gold
	UiKit.stroke(number, Color3.fromRGB(60, 30, 10), 0, 5).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	local sub = UiKit.label(holder, "", 20, Theme.BodyFont)
	sub.Size = UDim2.new(1, 0, 0, 26)
	sub.Position = UDim2.fromOffset(0, 124)

	local shown = -1
	local goUntil = 0
	RunService.Heartbeat:Connect(function()
		local endsAt = ReplicatedStorage:GetAttribute("Stage_CountdownEndsAt")
		local state = ReplicatedStorage:GetAttribute("Stage_State")
		local now = workspace:GetServerTimeNow()
		if os.clock() < goUntil then
			return
		end
		local character = Players.LocalPlayer.Character
		local here = if character then character:GetPivot().Position else nil
		local near = here ~= nil
			and (here - WaveConfig.Run.StartPadPosition).Magnitude <= UiConfig.PortalCountdown.NearPadStuds
		if not near and shown <= 0 then
			holder.Visible = false
			shown = -1
			return
		end
		if type(endsAt) ~= "number" or endsAt <= 0 or (state ~= nil and state ~= "Idle") then
			if shown > 0 and state ~= nil and state ~= "Idle" then
				-- The run started: a short GO!
				number.Text = "GO!"
				sub.Text = ""
				pop:pop(1.6, 0.3)
				MusicDirector.playUi("Wave")
				goUntil = os.clock() + 1
				shown = 0
				return
			end
			holder.Visible = false
			shown = -1
			return
		end
		local left = math.max(0, math.ceil(endsAt - now))
		holder.Visible = true
		if left ~= shown then
			shown = left
			number.Text = tostring(left)
			pop:pop(1.4, 0.25)
			MusicDirector.playUi("Coins")
		end
		local count = ReplicatedStorage:GetAttribute("Stage_PadCount") or 0
		sub.Text = `{count} on the portal - get in!`
	end)
end

return PortalCountdown
