--!strict
-- The hourly world boss on screen (server WorldBossService, numbers WorldBossConfig):
--   * a slim line under the bounty / errand line: "☠ World boss in 4:32 · Frostfang Peaks" while it
--     is coming, "☠ <name> is awake · <place>" while it is up. Open world only.
--   * a big banner in the middle of the screen for a few seconds when it wakes.
-- Reads only workspace attributes the server sets. Cosmetic only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local WorldBossConfig = require(ReplicatedStorage.Shared.Config.WorldBossConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)

local Theme = UiConfig.Theme
local Attr = WorldBossConfig.Attributes
local Text = WorldBossConfig.Text

local LINE_TOP = 54 -- under the bounty / errand line (y 32, 18 tall); above the boss bar (y 78)
local LINE_HEIGHT = 20
local BANNER_SECONDS = 4.5

local WorldBossHud = {}

local function fill(template: string, values: { [string]: string }): string
	return (string.gsub(template, "{(%w+)}", function(key: string)
		return values[key] or `{key}`
	end))
end

local function clockText(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

function WorldBossHud.start()
	local player = Players.LocalPlayer

	-- the line
	local lineGui = UiKit.screen("WorldBossLine")
	local panel =
		UiKit.panel(lineGui, UDim2.fromOffset(0, LINE_HEIGHT), UDim2.new(0.5, 0, 0, LINE_TOP), Vector2.new(0.5, 0))
	panel.AutomaticSize = Enum.AutomaticSize.X
	panel.Visible = false
	local pop = UiKit.scaler(panel)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = panel
	local label = UiKit.label(panel, "", 14, Theme.BodyFont)
	label.Size = UDim2.fromScale(0, 1)
	UiKit.fitWidth(label) -- Asta 6: measured width (AutomaticSize ran words together on phones)

	-- the banner
	local bannerGui = UiKit.screen("WorldBossBanner")
	local banner = Instance.new("Frame")
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	-- phones: narrower and higher, clear of the skill buttons on the right (Studio 1.12)
	local touch = UiKit.isTouch()
	banner.Position = UDim2.fromScale(0.5, if touch then 0.26 else 0.32)
	banner.Size = if touch then UDim2.new(0.5, 0, 0, 96) else UDim2.fromOffset(560, 110)
	banner.BackgroundTransparency = 1
	banner.Visible = false
	banner.Parent = bannerGui
	local bannerScale = UiKit.scaler(banner)
	local title = UiKit.label(banner, Text.BannerTitle, 22, Theme.Font)
	title.Size = UDim2.new(1, 0, 0, 28)
	local nameText = UiKit.label(banner, "", 40, Theme.Font)
	nameText.Position = UDim2.fromOffset(0, 28)
	nameText.Size = UDim2.new(1, 0, 0, 48)
	nameText.TextScaled = true
	nameText.TextStrokeTransparency = 0.2
	local placeText = UiKit.label(banner, "", 18, Theme.BodyFont)
	placeText.Position = UDim2.fromOffset(0, 80)
	placeText.Size = UDim2.new(1, 0, 0, 24)
	local bannerToken = 0

	local function showBanner(name: string, place: string, color: Color3)
		bannerToken += 1
		local token = bannerToken
		title.TextColor3 = color
		nameText.Text = name
		nameText.TextColor3 = color
		placeText.Text = place
		for _, l in { title, nameText, placeText } do
			l.TextTransparency = 0
			l.TextStrokeTransparency = if l == nameText then 0.2 else 0.5
		end
		banner.Visible = true
		bannerScale:pop(1.4, 0.45)
		MusicDirector.playUi("LevelUp")
		task.delay(BANNER_SECONDS, function()
			if token ~= bannerToken then
				return
			end
			local info = TweenInfo.new(0.6)
			for _, l in { title, nameText, placeText } do
				TweenService:Create(l, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
			task.wait(0.6)
			if token == bannerToken then
				banner.Visible = false
			end
		end)
	end

	local lastState: string? = workspace:GetAttribute(Attr.State) :: string?

	local function bossBarShown(): boolean
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		local bar = if playerGui then playerGui:FindFirstChild("BossBar") else nil
		if bar then
			for _, child in bar:GetChildren() do
				if child:IsA("GuiObject") and child.Visible then
					return true
				end
			end
		end
		return false
	end

	local function refresh()
		local state = workspace:GetAttribute(Attr.State)
		local name = workspace:GetAttribute(Attr.Name)
		local place = workspace:GetAttribute(Attr.Place)
		local at = workspace:GetAttribute(Attr.At)
		local color = workspace:GetAttribute(Attr.Color)
		local zone = player:GetAttribute("Zone")
		local ok = type(name) == "string" and type(place) == "string" and type(at) == "number"
		if not ok or not WorldZones.isOverworld(zone) or (state ~= "Coming" and state ~= "Awake") then
			panel.Visible = false
			return
		end
		-- Asta 6 (phone test 2.12): next to the boss, three rows stacked under the compass. While the
		-- boss bar shows (it names the boss), this line steps aside.
		if state == "Awake" and bossBarShown() then
			panel.Visible = false
			return
		end
		local tint = if typeof(color) == "Color3" then color else Theme.TextColor
		label.TextColor3 = tint
		if state == "Coming" then
			local left = (at :: number) - workspace:GetServerTimeNow()
			label.Text = fill(Text.CountdownLine, { time = clockText(left), place = place :: string })
		else
			label.Text = fill(Text.AwakeLine, { name = name :: string, place = place :: string })
		end
		if not panel.Visible then
			panel.Visible = true
			pop:pop(1.25, 0.3)
		end
	end

	workspace:GetAttributeChangedSignal(Attr.State):Connect(function()
		local state = workspace:GetAttribute(Attr.State)
		if state == "Awake" and lastState ~= "Awake" then
			local name = workspace:GetAttribute(Attr.Name)
			local place = workspace:GetAttribute(Attr.Place)
			local color = workspace:GetAttribute(Attr.Color)
			if type(name) == "string" and type(place) == "string" then
				showBanner(name, place, if typeof(color) == "Color3" then color else Theme.TextColor)
			end
		end
		lastState = state :: string?
		refresh()
	end)
	player:GetAttributeChangedSignal("Zone"):Connect(refresh)
	task.spawn(function()
		while true do
			task.wait(0.5) -- the countdown; cheap (one label)
			if workspace:GetAttribute(Attr.State) ~= nil or panel.Visible then
				refresh()
			end
		end
	end)
	refresh()
end

return WorldBossHud
