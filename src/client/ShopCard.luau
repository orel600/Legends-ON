--!strict
-- Shop UI (Gauche) for Finral's town shops. Buying stays on the server (ProximityPrompt
-- "ShopItemPrompt", no remote); this only shows:
--   * Item card while a ShopItemPrompt is shown to you: name, what it does, price (green / red
--     against your coins), how many you carry, or for titles: owned / equipped.
--   * Supplies strip above your coins: your consumables and their counts (they are used
--     automatically in fights), with a pop when one is used or bought.
-- Reads the prompt's attributes (ItemId, Price, Label, Kind), Shared.Config.ShopConfig when this
-- build has it, and the player's Coins / Item_<id> / Title attributes.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)

local Theme = UiConfig.Theme
local WIDTH = 280
local PROMPT_NAME = "ShopItemPrompt"

local ShopCard = {}

-- ShopConfig only exists in builds with the town shops.
local function shopItems(): { [string]: any }
	local module = ReplicatedStorage.Shared.Config:FindFirstChild("ShopConfig")
	if module and module:IsA("ModuleScript") then
		local ok, config = pcall(require, module)
		if ok and type(config) == "table" and type((config :: any).Items) == "table" then
			return (config :: any).Items
		end
	end
	return {}
end

local function percent(x: any): string
	return if type(x) == "number" then `{math.round(x * 100)}%` else "?"
end

function ShopCard.start()
	local player = Players.LocalPlayer
	local items = shopItems()
	local gui = UiKit.screen("ShopCard")
	local compact = UiKit.compact()

	-- Item card (right side, or left on phones, like the forge card).
	local shownAt = if compact
		then UDim2.new(0, UiConfig.PromptCards.CompactLeft, 0.5, 0)
		else UDim2.new(1, -16, 0.55, 0)
	local card = UiKit.panel(
		gui,
		UDim2.fromOffset(WIDTH, 150),
		shownAt,
		if compact then Vector2.new(0, 0.5) else Vector2.new(1, 0.5)
	)
	card.Name = "SideCard" -- HudVisibility: quest lines step aside while this shows (not the pocket tiles)
	card.Visible = false
	local pop = UiKit.scaler(card)
	local stroke = card:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = Theme.Gold
		stroke.Transparency = 0.3
	end
	local band = Instance.new("Frame")
	band.BorderSizePixel = 0
	band.Size = UDim2.new(1, 0, 0, 6)
	band.BackgroundColor3 = Theme.Gold
	UiKit.corner(band, 3)
	band.Parent = card
	local name = UiKit.label(card, "", 22)
	name.Size = UDim2.new(1, -24, 0, 28)
	name.Position = UDim2.fromOffset(12, 12)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local kindLabel = UiKit.label(card, "", 13, Theme.BodyFont)
	kindLabel.Size = UDim2.new(1, -24, 0, 16)
	kindLabel.Position = UDim2.fromOffset(12, 40)
	kindLabel.TextXAlignment = Enum.TextXAlignment.Left
	kindLabel.TextColor3 = Theme.MutedText
	local info = UiKit.label(card, "", 15, Theme.BodyFont)
	info.Size = UDim2.new(1, -24, 0, 40)
	info.Position = UDim2.fromOffset(12, 60)
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextYAlignment = Enum.TextYAlignment.Top
	info.TextWrapped = true
	local price = UiKit.label(card, "", 18)
	price.Size = UDim2.new(1, -24, 0, 24)
	price.Position = UDim2.new(0, 12, 1, -36)
	price.TextXAlignment = Enum.TextXAlignment.Left

	local current: ProximityPrompt? = nil

	local function number(attribute: string): number
		local value = player:GetAttribute(attribute)
		return if type(value) == "number" then value else 0
	end

	local function refresh()
		local prompt = current
		if not prompt then
			card.Visible = false
			return
		end
		local itemId = prompt:GetAttribute("ItemId")
		local def = if type(itemId) == "string" then items[itemId] else nil
		local label = prompt:GetAttribute("Label")
		local kind = prompt:GetAttribute("Kind")
		local cost = prompt:GetAttribute("Price")
		cost = if type(cost) == "number" then cost elseif def then def.Price else 0
		name.Text = if type(label) == "string" then label elseif def then def.Label else "Item"
		band.BackgroundColor3 = if def and typeof(def.Color) == "Color3" then def.Color else Theme.Gold
		local coins = number("Coins")
		if kind == "Title" then
			kindLabel.Text = "TITLE (cosmetic)"
			local text = if def and type(def.Text) == "string" then def.Text else name.Text
			local equipped = player:GetAttribute("Title")
			local isEquipped = type(equipped) == "string" and equipped ~= "" and equipped == text
			info.Text = `Shown after your name: "{player.DisplayName} {text}"`
			-- Owned titles toggle for free; the prompt's own text says which.
			if isEquipped then
				price.Text = "Equipped (use again to remove)"
				price.TextColor3 = Theme.Green
			else
				price.Text = `{UiKit.thousands(cost)} coins (free if you own it)`
				price.TextColor3 = if coins >= cost then Theme.Gold else Theme.Red
			end
		else
			kindLabel.Text = "SUPPLY (used automatically)"
			local carry = number(`Item_{itemId}`)
			local max = if def and type(def.MaxCarry) == "number" then def.MaxCarry else nil
			info.Text = if def
				then `Heals {percent(def.HealShare)} of your health when you drop below {percent(def.HealBelow)}. You carry {carry}{if max
					then `/{max}`
					else ""}.`
				else `You carry {carry}.`
			if max and carry >= max then
				price.Text = "You can't carry more"
				price.TextColor3 = Theme.MutedText
			else
				price.Text = `{UiKit.thousands(cost)} coins  (you have {UiKit.thousands(coins)})`
				price.TextColor3 = if coins >= cost then Theme.Green else Theme.Red
			end
		end
		card.Visible = true
	end

	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
		if prompt.Name ~= PROMPT_NAME then
			return
		end
		current = prompt
		refresh()
		pop:pop(0.8, 0.2)
		MusicDirector.playUi("Whoosh")
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
		if prompt == current then
			current = nil
			refresh()
		end
	end)

	-- Supplies strip: one chip per consumable you carry, on the coin row, just left of the coins (the
	-- gather bag sits just right of them; above was the XP bar's spot: audit 30.11).
	-- Phones (Asta 3, PR #141): it used the PC spot (y -120), on the second line of long notices and on
	-- this card's price row. Phones: one row above the phone coin row, left side (the gather bag has the
	-- coin row's left; the touch buttons own the right).
	local coins = UiConfig.Coins
	local chipHeight = if compact then 22 else 26
	local strip = Instance.new("Frame")
	strip.Name = "Supplies" -- HudVisibility hides it while a side card (forge / shop) is open
	strip.AnchorPoint = Vector2.new(1, 1)
	strip.Position = if compact
		then coins.CompactPosition - UDim2.fromOffset(
			coins.CompactSize.X.Offset / 2 + 8,
			coins.CompactSize.Y.Offset + 6
		)
		else coins.Position - UDim2.fromOffset(coins.Size.X.Offset / 2 + 8, 0)
	strip.Size = UDim2.fromOffset(300, chipHeight)
	strip.BackgroundTransparency = 1
	strip.Parent = gui
	local stripPop = UiKit.scaler(strip)
	local stripLayout = Instance.new("UIListLayout")
	stripLayout.FillDirection = Enum.FillDirection.Horizontal
	stripLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	stripLayout.Padding = UDim.new(0, 6)
	stripLayout.Parent = strip

	local counts: { [string]: number } = {}
	local function rebuildStrip()
		for _, child in strip:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local changed = false
		for itemId, def in items do
			if def.Kind == "Consumable" then
				local count = number(`Item_{itemId}`)
				if counts[itemId] ~= nil and counts[itemId] ~= count then
					changed = true
				end
				counts[itemId] = count
				if count > 0 then
					local chip = UiKit.panel(strip, UDim2.fromOffset(10, chipHeight), UDim2.new(), Vector2.zero)
					chip.AutomaticSize = Enum.AutomaticSize.X
					local chipStroke = chip:FindFirstChildOfClass("UIStroke")
					if chipStroke and typeof(def.Color) == "Color3" then
						chipStroke.Color = def.Color
						chipStroke.Transparency = 0.2
					end
					local text = UiKit.label(chip, `{def.Label} x{count}`, if compact then 12 else 13, Theme.BodyFont)
					text.AutomaticSize = Enum.AutomaticSize.X
					text.Size = UDim2.fromOffset(0, chipHeight)
					local pad = Instance.new("UIPadding")
					pad.PaddingLeft = UDim.new(0, 8)
					pad.PaddingRight = UDim.new(0, 8)
					pad.Parent = chip
				end
			end
		end
		if changed then
			stripPop:pop(1.25, 0.25)
		end
	end
	for itemId in items do
		player:GetAttributeChangedSignal(`Item_{itemId}`):Connect(function()
			rebuildStrip()
			refresh()
		end)
	end
	player:GetAttributeChangedSignal("Coins"):Connect(refresh)
	player:GetAttributeChangedSignal("Title"):Connect(refresh)
	rebuildStrip()
end

return ShopCard
