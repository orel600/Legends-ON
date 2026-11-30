--!strict
-- The hunter's bounty on screen (wild lands): one slim line at the top centre, from the player
-- attribute "Bounty" = "text|progress|goal" (server WildBountyService). Hidden with no bounty.
-- When the goal is reached it turns green, says to return to the hunter, and pops once.
-- Top centre under the compass, clear of the touch buttons and joystick. Only in the lobby (Zone
-- Town / Meadow): in a run StageHud's status line uses the space below.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)

local Theme = UiConfig.Theme
local DONE_COLOR = Color3.fromRGB(110, 220, 120)
local HEIGHT = 18
local TOP = 32 -- under the compass strip (TownMap, top centre); Asta 25.11: at 4 it sat on top of it

local BountyLine = {}

function BountyLine.start()
	local player = Players.LocalPlayer
	local gui = UiKit.screen("BountyLine")
	local panel = UiKit.panel(gui, UDim2.fromOffset(0, HEIGHT), UDim2.new(0.5, 0, 0, TOP), Vector2.new(0.5, 0))
	panel.AutomaticSize = Enum.AutomaticSize.X
	panel.Visible = false
	local pop = UiKit.scaler(panel)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = panel
	local label = UiKit.label(panel, "", 14, Theme.BodyFont)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	local sizeCap = Instance.new("UITextSizeConstraint")
	sizeCap.MaxTextSize = 13
	sizeCap.Parent = label

	local wasDone: boolean? = nil
	local function refresh()
		local raw = player:GetAttribute("Bounty")
		local text, progress, goal
		if type(raw) == "string" then
			text, progress, goal = string.match(raw, "^(.*)|(%d+)|(%d+)$")
		end
		local zone = player:GetAttribute("Zone")
		if not text or not WorldZones.isOverworld(zone) then
			panel.Visible = false
			wasDone = nil
			return
		end
		local p, g = tonumber(progress) or 0, math.max(1, tonumber(goal) or 1)
		local done = p >= g
		panel.Visible = true
		if done then
			label.Text = `✓ {text}: return to the hunter`
			label.TextColor3 = DONE_COLOR
		else
			label.Text = `Bounty: {text}  {p}/{g}`
			label.TextColor3 = Theme.TextColor
		end
		if done and wasDone == false then
			pop:pop(1.2, 0.3)
			MusicDirector.playUi("LevelUp")
		end
		wasDone = done
	end

	player:GetAttributeChangedSignal("Bounty"):Connect(refresh)
	player:GetAttributeChangedSignal("Zone"):Connect(refresh)
	refresh()
end

return BountyLine
