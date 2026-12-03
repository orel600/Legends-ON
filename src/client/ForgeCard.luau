--!strict
-- Forge card (Gauche): while the forge's WeaponPrompt or ArmorPrompt is shown to you, a panel on
-- the right lists both tracks: level pips, what you have now, what the next level gives and its
-- cost (gold if you can pay, red if not). Upgrading still happens through the prompt (the server
-- decides). Reads HubConfig.Forge.Tracks and the player's Coins / <DataKey> attributes only.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GatherConfig = require(ReplicatedStorage.Shared.Config.GatherConfig)
local HubConfig = require(ReplicatedStorage.Shared.Config.HubConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)

local Theme = UiConfig.Theme
local PROMPTS = { WeaponPrompt = true, ArmorPrompt = true }
local ORDER = { "Weapon", "Armor" }
local WIDTH = 280

local ForgeCard = {}

local function effectText(key: string, percent: number): string
	local value = math.round(percent * 1000) / 10 -- mastery armor steps are 0.5%
	return if key == "Weapon" then `+{value}% damage` else `-{value}% damage taken`
end

function ForgeCard.start()
	local player = Players.LocalPlayer
	local gui = UiKit.screen("ForgeCard")
	-- Phones: on the left, clear of the touch buttons.
	local compact = UiKit.compact()
	local shownAt = if compact
		then UDim2.new(0, UiConfig.PromptCards.CompactLeft, UiConfig.PromptCards.CompactForgeY, 0)
		else UDim2.new(1, -16, 0.55, 0)
	local hiddenAt = if compact
		then UDim2.new(0, -WIDTH, UiConfig.PromptCards.CompactForgeY, 0)
		else UDim2.new(1, WIDTH, 0.55, 0)
	local panel = UiKit.panel(
		gui,
		UDim2.fromOffset(WIDTH, 40),
		shownAt,
		if compact then Vector2.new(0, 0.5) else Vector2.new(1, 0.5)
	)
	panel.Name = "SideCard" -- HudVisibility: quest lines step aside while this shows
	UiKit.scaler(panel)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.Visible = false
	local stroke = panel:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Thickness = 3
		stroke.Transparency = 0
	end
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 10)
	padding.PaddingBottom = UDim.new(0, 12)
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = panel

	local header = UiKit.label(panel, "The Forge", 22)
	header.Size = UDim2.new(1, 0, 0, 26)
	header.TextColor3 = Theme.Gold
	header.LayoutOrder = 0
	local coinsLine = UiKit.label(panel, "", 16, Theme.BodyFont)
	coinsLine.Size = UDim2.new(1, 0, 0, 18)
	coinsLine.LayoutOrder = 1

	type Row = { level: TextLabel, now: TextLabel, nextLine: TextLabel, costLine: TextLabel, pips: { Frame } }
	local rows: { [string]: Row } = {}
	for index, key in ORDER do
		local track = HubConfig.Forge.Tracks[key]
		if not track then
			continue
		end
		local box = Instance.new("Frame")
		box.Size = UDim2.new(1, 0, 0, 102) -- 2 lines for "next": the price ran out of the card (Asta 3, 2.12)
		box.LayoutOrder = 1 + index
		UiKit.inset(box)
		box.Parent = panel

		local name = UiKit.label(box, track.Label:upper(), 18)
		name.Size = UDim2.new(0.5, 0, 0, 24)
		name.Position = UDim2.fromOffset(10, 4)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local level = UiKit.label(box, "", 16, Theme.BodyFont)
		level.Size = UDim2.new(0.5, -10, 0, 24)
		level.Position = UDim2.new(0.5, 0, 0, 4)
		level.TextXAlignment = Enum.TextXAlignment.Right

		local pips: { Frame } = {}
		local maxLevel = #track.LevelCosts
		local pipWidth = (WIDTH - 24 - 20 - (maxLevel - 1) * 4) / maxLevel
		for i = 1, maxLevel do
			local pip = Instance.new("Frame")
			pip.BorderSizePixel = 0
			pip.Size = UDim2.fromOffset(pipWidth, 8)
			pip.Position = UDim2.fromOffset(10 + (i - 1) * (pipWidth + 4), 32)
			UiKit.corner(pip, 3)
			pip.Parent = box
			table.insert(pips, pip)
		end

		local now = UiKit.label(box, "", 14, Theme.BodyFont)
		now.Size = UDim2.new(1, -20, 0, 16)
		now.Position = UDim2.fromOffset(10, 46)
		now.TextXAlignment = Enum.TextXAlignment.Left
		now.TextColor3 = Theme.MutedText
		local nextLine = UiKit.label(box, "", 14, Theme.BodyFont)
		nextLine.Size = UDim2.new(1, -20, 0, 16)
		nextLine.Position = UDim2.fromOffset(10, 64)
		nextLine.TextXAlignment = Enum.TextXAlignment.Left
		local costLine = UiKit.label(box, "", 14, Theme.BodyFont)
		costLine.Size = UDim2.new(1, -20, 0, 16)
		costLine.Position = UDim2.fromOffset(10, 82)
		costLine.TextXAlignment = Enum.TextXAlignment.Left
		costLine.TextTruncate = Enum.TextTruncate.AtEnd
		rows[key] = { level = level, now = now, nextLine = nextLine, costLine = costLine, pips = pips }
	end

	local function number(name: string): number
		local value = player:GetAttribute(name)
		return if type(value) == "number" then value else 0
	end

	local function refresh()
		local coins = number("Coins")
		coinsLine.Text = `You have {UiKit.thousands(coins)} coins`
		for key, row in rows do
			local track = HubConfig.Forge.Tracks[key]
			local level = number(track.DataKey)
			local maxLevel = HubConfig.maxLevel(track)
			-- The pips are the first #LevelCosts levels; after them it's Mastery (endless-ish).
			row.level.Text = if level > #track.LevelCosts
				then `Level {level} / {maxLevel}  (Mastery)`
				else `Level {level} / {#track.LevelCosts}`
			for i, pip in row.pips do
				pip.BackgroundColor3 = if i <= level then Theme.Gold else Color3.fromRGB(64, 48, 34)
			end
			row.now.Text = if level > 0
				then `Now: {effectText(key, HubConfig.bonusAt(track, level))}`
				else "Now: no bonus"
			local cost = HubConfig.costOf(track, level)
			if level >= maxLevel or not cost then
				row.nextLine.Text = "MAX LEVEL"
				row.nextLine.TextColor3 = Theme.Gold
				row.costLine.Text = ""
			else
				-- Nir 25.11: levels also cost gathered wood / stone (HubConfig LevelMaterials)
				local materials = HubConfig.materialsOf(track, level)
				local extra = ""
				local enough = coins >= cost
				if materials then
					for _, item in GatherConfig.ItemOrder do
						local amount = materials[item]
						if amount then
							extra ..= ` + {amount} {GatherConfig.Items[item].Icon}`
							enough = enough and number(item) >= amount
						end
					end
				end
				row.nextLine.Text = `Next: {effectText(key, HubConfig.bonusAt(track, level + 1))}`
				row.costLine.Text = `Cost: {UiKit.thousands(cost)} coins{extra}`
				row.nextLine.TextColor3 = if enough then Theme.Green else Theme.Red
				row.costLine.TextColor3 = row.nextLine.TextColor3
			end
		end
	end

	local shown = 0 -- forge prompts currently shown
	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
		if not PROMPTS[prompt.Name] then
			return
		end
		shown += 1
		if not panel.Visible then
			refresh()
			panel.Visible = true
			panel.Position = hiddenAt
			TweenService:Create(panel, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Position = shownAt }):Play()
			MusicDirector.playUi("Whoosh")
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
		if not PROMPTS[prompt.Name] then
			return
		end
		shown = math.max(0, shown - 1)
		if shown == 0 then
			panel.Visible = false
		end
	end)

	player:GetAttributeChangedSignal("Coins"):Connect(refresh)
	for _, item in GatherConfig.ItemOrder do
		player:GetAttributeChangedSignal(item):Connect(refresh)
	end
	for _, track in HubConfig.Forge.Tracks do
		player:GetAttributeChangedSignal(track.DataKey):Connect(refresh)
	end
end

return ForgeCard
