--!strict
-- Town shops (Nir 24.11 via coordinator: potions, consumables, cosmetics for coins).
-- Each item sits on a small display in front of its shop / stall with a "Buy" ProximityPrompt
-- (no remote). Coins come from RewardService (Asta). Owned items are saved in PlayerData:
--   Items = { [ItemId] = count }, Titles = { [TitleId] = true }, Title = equipped title id ("" = none).
-- Consumables are used AUTOMATICALLY in a fight (no button): when a creature hurts you below the
-- item's threshold, the best item you own heals you. Titles are cosmetic (player attribute "Title").
-- All prices / numbers are PROPOSALS: tune after playtests.

export type Item = {
	Kind: string, -- "Consumable" | "Title"
	Label: string, -- player-facing name
	Price: number, -- coins
	Shop: string, -- the TownConfig Sign of the building, or "Stall<n>" for a market stall
	Slot: number, -- 1, 2, ... display spot at that shop
	Look: string, -- "Potion" | "Bread" | "Scroll"
	Color: Color3,
	-- consumables
	MaxCarry: number?,
	HealBelow: number?, -- used when health drops below this share of max health
	HealShare: number?, -- heals this share of max health
	Priority: number?, -- lower is tried first
	-- titles
	Text: string?, -- shown after the player's name, e.g. "Nir the Brave"
}

local ShopConfig = {
	PromptDistance = 8,
	PromptHoldSeconds = 0.5,
	AutoUseCooldown = 6, -- seconds between two auto-used consumables for one player
	-- Display spot relative to the shop's door (shop front = local -Z): x along the front, z out from the wall.
	DisplayOffset = Vector3.new(3.6, 0, -2.8),
	DisplaySpacing = 2.6, -- between slots, along the front
	StallDisplayOffset = Vector3.new(-5.4, 0, -3.2), -- beside a stall's counter, on the street side

	Items = {
		HealingDraught = {
			Kind = "Consumable",
			Label = "Healing Draught",
			Price = 40,
			Shop = "Potions & Brews",
			Slot = 1,
			Look = "Potion",
			Color = Color3.fromRGB(210, 40, 60),
			MaxCarry = 3,
			HealBelow = 0.3,
			HealShare = 0.4,
			Priority = 1,
		} :: Item,
		HoneyBread = {
			Kind = "Consumable",
			Label = "Honey Bread",
			Price = 15,
			Shop = "The Golden Loaf",
			Slot = 1,
			Look = "Bread",
			Color = Color3.fromRGB(206, 150, 76),
			MaxCarry = 5,
			HealBelow = 0.5,
			HealShare = 0.15,
			Priority = 2,
		} :: Item,
		TitleBrave = {
			Kind = "Title",
			Label = 'Title: "the Brave"',
			Price = 100,
			Shop = "General Goods",
			Slot = 1,
			Look = "Scroll",
			Color = Color3.fromRGB(62, 104, 172),
			Text = "the Brave",
		} :: Item,
		TitleChicken = {
			Kind = "Title",
			Label = 'Title: "Chicken Whisperer"',
			Price = 150,
			Shop = "General Goods",
			Slot = 2,
			Look = "Scroll",
			Color = Color3.fromRGB(232, 196, 72),
			Text = "Chicken Whisperer",
		} :: Item,
		TitleLegend = {
			Kind = "Title",
			Label = 'Title: "the Legendary"',
			Price = 500,
			Shop = "Stall4", -- Weaver Ida's cloth stall
			Slot = 1,
			Look = "Scroll",
			Color = Color3.fromRGB(150, 60, 190),
			Text = "the Legendary",
		} :: Item,
	} :: { [string]: Item },
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end

deepFreeze(ShopConfig)
return ShopConfig
