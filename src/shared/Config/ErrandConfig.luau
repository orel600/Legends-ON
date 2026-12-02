--!strict
-- Town errands: the shopkeepers in town ask for small favours that send you out into the wild lands.
-- Each giver (a TownConfig keeper, found by Name) has a short chain of errands, done in order.
-- You help one giver at a time (tap another giver twice to switch). Saved per player as
-- data.Errands = { Active = errand Id ("" = none), Progress = n, Done = { [Id] = true } } (ErrandService).
-- Kind = what counts:
--   "Kill"    finish Goal wild creatures whose type is in Creatures (arena kills don't count)
--   "Camp"    clear wild camp Camp (WildConfig.Camps[].Id) Goal times
--   "Gather"  carry Goal of Gather ("Wood"/"Stone") back to the giver; handed in (taken from your bag)
--   "Find"    find the item at Finds[Find] out in the wild (a light beam shows it once you take the errand)
--   "Deliver" take something to another giver (To = a Givers[].Id); paid there
-- Rewards: Coins, plus an optional town consumable (Item = a ShopConfig.Items id, up to its MaxCarry).
-- PROPOSAL numbers (Rill 29.11): in line with Hunter Bram's bounties (20-60 coins); tune after a playtest.

export type Giver = {
	Id: string, -- stable save key part: never rename
	Name: string, -- must equal a TownConfig keeper Name (Buildings[].Keeper / Stalls[].Keeper)
	Errands: { string }, -- Errand Ids in order
}

export type Errand = {
	Id: string, -- stable save key: never rename or reuse one
	Kind: string,
	Goal: number,
	Coins: number,
	Text: string, -- the line on screen while you do it
	Ask: string, -- what the giver says when handing it out
	Thanks: string, -- what the giver says when paying
	Creatures: { string }?, -- Kill: creature types (WaveConfig W1.. ids)
	Camp: string?, -- Camp
	Gather: string?, -- Gather
	Find: string?, -- Find: a Finds key
	To: string?, -- Deliver: the giver who receives it
	Item: string?, -- optional reward item (ShopConfig.Items id)
}

export type Find = {
	Name: string, -- player-facing
	Position: Vector3, -- ground point (baseplate top y = 0), outside the moat
	Look: string, -- "Basket" | "Net" | "Flower" | "Spindle" (ErrandService builds it, low-poly)
	NightOnly: boolean?, -- can only be picked up at night (TownClock)
}

local ErrandConfig = {
	FolderName = "Errands", -- under the WildLands folder (find spots)
	PromptDistance = 10,
	FindPromptDistance = 9,
	SwitchSeconds = 5, -- tap a second giver again within this to drop your errand and help them
	GoalRefreshSeconds = 3, -- client: re-pick the nearest camp / grove for the compass GOAL
	BeamHeight = 60, -- the light over an active find spot (client Errands)
	MarkerOffset = 5.6, -- the "!" / "?" this far above a giver's body centre (just over the head)

	Givers = {
		{ Id = "Hilda", Name = "Barkeep Hilda", Errands = { "HildaWood", "HildaDen" } },
		{ Id = "Mira", Name = "Baker Mira", Errands = { "MiraBread", "MiraStone" } },
		{ Id = "Tamsin", Name = "Grocer Tamsin", Errands = { "TamsinBasket", "TamsinBiters" } },
		{ Id = "Nell", Name = "Fishwife Nell", Errands = { "NellNet", "NellChargers" } },
		{ Id = "Orrin", Name = "Alchemist Orrin", Errands = { "OrrinSpitters", "OrrinMoonpetal" } },
		{ Id = "Ida", Name = "Weaver Ida", Errands = { "IdaSpindle", "IdaSplitters", "IdaBrute" } },
	} :: { Giver },

	Errands = {
		HildaWood = {
			Id = "HildaWood",
			Kind = "Gather",
			Gather = "Wood",
			Goal = 15,
			Coins = 20,
			Item = "HoneyBread",
			Text = "Bring Hilda 15 wood for the tavern fire",
			Ask = "The fire's dying and the stew's cold! Bring me 15 wood from the Lumber Grove, east of the road.",
			Thanks = "Ahh, warm again. Here, a little something for the road.",
		},
		HildaDen = {
			Id = "HildaDen",
			Kind = "Camp",
			Camp = "WolfDen",
			Goal = 1,
			Coins = 35,
			Text = "Clear the Biter Den for Hilda",
			Ask = "Biters from the den north-west of the gate keep scaring my customers. Clear them out!",
			Thanks = "My customers are back! You're welcome at the Tankard any time.",
		},
		MiraBread = {
			Id = "MiraBread",
			Kind = "Deliver",
			To = "Nell",
			Goal = 1,
			Coins = 15,
			Item = "HoneyBread",
			Text = "Take Mira's honey bread to Fishwife Nell",
			Ask = "Be a dear and take this honey bread to Nell at the fish stall. She's been working since dawn.",
			Thanks = "Bread from Mira? Bless her. Take this for your trouble, hero.",
		},
		MiraStone = {
			Id = "MiraStone",
			Kind = "Gather",
			Gather = "Stone",
			Goal = 10,
			Coins = 25,
			Text = "Bring Mira 10 stone to fix her oven",
			Ask = "My oven is cracking. 10 stone from the quarry east of the road would fix it.",
			Thanks = "Good as new! The first loaf out of it is yours.",
			Item = "HoneyBread",
		},
		TamsinBasket = {
			Id = "TamsinBasket",
			Kind = "Find",
			Find = "Basket",
			Goal = 1,
			Coins = 20,
			Text = "Find Tamsin's lost apple basket (west of the town walls)",
			Ask = "My apple basket fell off the cart on the way in, somewhere west of the walls. Could you look?",
			Thanks = "My apples! Only a little bruised. Thank you!",
		},
		TamsinBiters = {
			Id = "TamsinBiters",
			Kind = "Kill",
			Creatures = { "W1" },
			Goal = 6,
			Coins = 30,
			Text = "Defeat 6 biters for Tamsin",
			Ask = "Biters keep raiding the orchard. Defeat 6 of them and I'll sleep easy.",
			Thanks = "The orchard's quiet. You're a true friend of the market.",
		},
		NellNet = {
			Id = "NellNet",
			Kind = "Find",
			Find = "Net",
			Goal = 1,
			Coins = 20,
			Text = "Find Nell's old fishing net (east, past the moat)",
			Ask = "The wind took my good net over the east wall. It must be out past the moat somewhere.",
			Thanks = "That's the one! Smells about right, too.",
		},
		NellChargers = {
			Id = "NellChargers",
			Kind = "Kill",
			Creatures = { "W3" },
			Goal = 3,
			Coins = 40,
			Text = "Defeat 3 chargers for Nell",
			Ask = "Chargers trampled my drying racks. Charger Ridge is far west. Teach 3 of them a lesson.",
			Thanks = "Ha! They'll think twice now. Here, you earned it.",
		},
		OrrinSpitters = {
			Id = "OrrinSpitters",
			Kind = "Kill",
			Creatures = { "W2" },
			Goal = 5,
			Coins = 30,
			Item = "HealingDraught",
			Text = "Defeat 5 spitters for Orrin's potions",
			Ask = "Spitter venom makes a fine potion base. Defeat 5 spitters in the bog, east of town.",
			Thanks = "Lovely, lovely venom. Take a draught, fresh from the pot.",
		},
		OrrinMoonpetal = {
			Id = "OrrinMoonpetal",
			Kind = "Find",
			Find = "Moonpetal",
			Goal = 1,
			Coins = 45,
			Item = "HealingDraught",
			Text = "Pick a moonpetal at night (south-west, behind the walls)",
			Ask = "A moonpetal grows south-west, behind the town walls. It only opens at night. Bring me one.",
			Thanks = "It glows! My finest brew yet. One for you, of course.",
		},
		IdaSpindle = {
			Id = "IdaSpindle",
			Kind = "Find",
			Find = "Spindle",
			Goal = 1,
			Coins = 25,
			Text = "Find Ida's golden spindle (far north-west)",
			Ask = "A thief dropped my golden spindle as he ran, far to the north-west, past the Biter Den.",
			Thanks = "My spindle! Now I can weave again.",
		},
		IdaSplitters = {
			Id = "IdaSplitters",
			Kind = "Kill",
			Creatures = { "W5" },
			Goal = 2,
			Coins = 40,
			Text = "Defeat 2 splitters in the Rotting Grove for Ida",
			Ask = "Splitter silk is the softest thread there is. The Rotting Grove, south of town, is full of them.",
			Thanks = "Soft as a cloud. This will make a cloak fit for a king.",
		},
		IdaBrute = {
			Id = "IdaBrute",
			Kind = "Kill",
			Creatures = { "W9" },
			Goal = 1,
			Coins = 80,
			Item = "HealingDraught",
			Text = "Defeat the brute of Brute's Hollow for Ida",
			Ask = "Last thing, the brute in the far south-east hollow wears a wool cloak he stole from me. Take it back!",
			Thanks = "You beat the brute?! The whole town will hear of this, hero.",
		},
	} :: { [string]: Errand },

	-- Find spots: well away (90+ studs) from the camps, so picking up never wakes one.
	Finds = {
		Basket = { Name = "Apple Basket", Position = Vector3.new(-150, 0, -110), Look = "Basket" },
		Net = { Name = "Fishing Net", Position = Vector3.new(150, 0, 40), Look = "Net" },
		Moonpetal = { Name = "Moonpetal", Position = Vector3.new(-90, 0, 160), Look = "Flower", NightOnly = true },
		Spindle = { Name = "Golden Spindle", Position = Vector3.new(-200, 0, -200), Look = "Spindle" },
	} :: { [string]: Find },

	Text = {
		Line = "{giver}: {text}", -- errand line (client Errands)
		Progress = "{text}  {progress}/{goal}",
		Ready = "Done! Return to {giver}.",
		GatherReady = "You have the {item}! Bring it to {giver}.",
		Found = "Found the {name}! Bring it to {giver}.",
		NotNight = "The moonpetal is closed. Come back at night.",
		Paid = "+{coins} coins",
		ItemGot = "  +1 {item}",
		Busy = "You're helping {giver}. Tap again to drop that and help {other} instead.",
		Dropped = "You dropped the errand for {giver}.",
		AllDone = "Thank you for everything, hero!",
		Hint = "Not yet: {text}  {progress}/{goal}",
		DeliverHint = "Take it to {to}.",
	},
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end

deepFreeze(ErrandConfig)
return ErrandConfig
