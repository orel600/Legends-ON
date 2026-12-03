--!strict
-- Gathering (Nir 25.11, open world = Nir's area): the chopping and mining Nir built in his training
-- place (roblox-learn, gathering-sim + tune 1), brought into the open world.
-- Walk up to a tree or a rock: your character gathers by itself (no tool to pick, no button), 4 hits
-- break it, the pieces fly into you, and it grows back. Wood and Stone are saved and shown on the HUD.
-- Sell them to the Timber Trader on the way to the grove for coins.
-- Positions are ground points (baseplate top y = 0), outside the moat and far from the wild camps.
-- All numbers are PROPOSALS: tune after a phone playtest.

export type Resource = {
	Item: string, -- what the player gets ("Wood" / "Stone"); also a key of Items and of the saved Resources
	PerHit: number, -- items for each hit
	BreakBonus: number, -- extra items when it breaks
	Range: number, -- studs from the node's edge where gathering starts
	Cooldown: number, -- seconds between two hits
	CreakSeconds: number?, -- trees: lean and creak before the fall
	FallSeconds: number?, -- trees: how long the fall takes
	RumbleSeconds: number?, -- rocks: shake before they burst
	ShatterDelay: number, -- broken pieces lie this long before they fly to the player
	AbsorbSeconds: number, -- the pieces take this long to reach the player (the bonus lands then)
	RegrowSeconds: number, -- seconds until it starts growing back
	GrowSeconds: number, -- how long the regrow takes
}

export type Cluster = {
	Type: "Tree" | "Rock",
	Name: string, -- player-facing (compass label)
	Center: Vector3,
	Count: number,
	Radius: number,
	Spacing: number, -- trunk to trunk
	Scale: NumberRange,
}

export type ItemInfo = {
	Name: string,
	Icon: string, -- emoji, checked on screen
	Color: Color3,
	PerCoin: number, -- the trader pays 1 coin for this many
	Keep: boolean?, -- rare finds: never sold at the trader (kept for tool upgrades, GatherFunConfig)
}

local C = Color3.fromRGB

local GatherConfig = {
	FolderName = "Gathering", -- workspace folder for the trees, rocks and the trader
	Seed = 7, -- same layout every server
	WindupSeconds = 0.28, -- the swing is raised this long before it strikes (clients draw it)
	IdleWait = 0.25, -- seconds between looks for something to gather
	RegrowRetry = 1, -- a player standing in the way delays the regrow this long
	RegrowNudgeSeconds = 4, -- after waiting this long, players in the way are stepped out of it
	NudgeGap = 3, -- studs beyond the node's edge they are put
	ShowDistance = 150, -- clients skip drawing a show farther than this (the gatherer always sees theirs)
	-- Nir 3.12 ("does it work with every tree?"): only these nodes gather, and they looked like the
	-- forest's trees. A chip over each one (client GatherJuice).
	NodeChip = {
		TreeText = "CHOP: walk up",
		RockText = "MINE: walk up",
		Color = Color3.fromRGB(150, 210, 110),
		Width = 120,
		Height = 26,
		Above = 1.5, -- studs over the node's top
		MaxDistance = 70,
	},

	Resources = {
		Tree = {
			Item = "Wood",
			PerHit = 1,
			BreakBonus = 6,
			Range = 3,
			Cooldown = 0.45,
			CreakSeconds = 0.5,
			FallSeconds = 1.4,
			ShatterDelay = 0.6,
			AbsorbSeconds = 2,
			RegrowSeconds = 10,
			GrowSeconds = 2,
		},
		Rock = {
			Item = "Stone",
			PerHit = 1,
			BreakBonus = 6,
			Range = 3,
			Cooldown = 0.5,
			RumbleSeconds = 0.6,
			ShatterDelay = 0,
			AbsorbSeconds = 2,
			RegrowSeconds = 12,
			GrowSeconds = 2,
		},
	} :: { [string]: Resource },

	-- East of the road, past the bridge. Far from every camp (WildConfig.Camps) so gathering stays calm,
	-- and the grove and the quarry far apart so a falling tree never lands on a rock.
	Clusters = {
		{
			Type = "Tree",
			Name = "Lumber Grove",
			Center = Vector3.new(100, 0, -222),
			Count = 7,
			Radius = 24,
			Spacing = 12,
			Scale = NumberRange.new(0.9, 1.2),
		},
		{
			Type = "Rock",
			Name = "Stone Quarry",
			Center = Vector3.new(188, 0, -196),
			Count = 5,
			Radius = 26, -- Asta 25.11: radius 18 with spacing 15 only fit 3 rocks
			Spacing = 14,
			Scale = NumberRange.new(0.9, 1.25),
		},
		{
			-- Asta's #153 run: chapter 2's Beacon wants wood and the Lumber Grove was 266 studs back.
			-- East of the Tower, outside the Grove's and the Bog's leash boxes. Last in the list, so the
			-- clusters above keep their layout (one random stream for all).
			Type = "Tree",
			Name = "Watcher's Copse",
			Center = Vector3.new(264, 0, 36),
			Count = 4,
			Radius = 14,
			Spacing = 10,
			Scale = NumberRange.new(0.9, 1.1),
		},
	} :: { Cluster },

	Items = {
		Wood = { Name = "Wood", Icon = "🌲", Color = C(176, 120, 66), PerCoin = 4 },
		Stone = { Name = "Stone", Icon = "⛰️", Color = C(150, 150, 160), PerCoin = 3 },
		-- Rare finds (GatherFunConfig.Rare): kept for tool upgrades, never sold.
		Amber = { Name = "Amber", Icon = "🔶", Color = C(255, 176, 40), PerCoin = 1, Keep = true },
		Crystal = { Name = "Crystal", Icon = "💎", Color = C(110, 220, 255), PerCoin = 1, Keep = true },
	} :: { [string]: ItemInfo },
	ItemOrder = { "Wood", "Stone", "Amber", "Crystal" },

	-- The trader: on the way to the grove, east of the road and > 90 studs from every camp, so selling
	-- never wakes the Biter Den (Asta 25.11). One "Sell" prompt sells everything.
	Trader = {
		Name = "Timber Trader",
		Position = Vector3.new(60, 0, -240), -- moved out with the gate (Carcassonne wall, 30.11)
		Yaw = -90, -- faces the road (-X)
		Lines = {
			"Wood from the grove, stone from the quarry. I pay coin for both.",
			"Bring me a full load and I'll make it worth your while.",
		},
		PromptDistance = 10,
	},

	Text = {
		Sold = "Sold {parts} for {coins} coins",
		Nothing = "Bring me wood or stone. The grove and the quarry are east of the road.",
		TooFew = "That's not enough yet: {need}",
		Kept = "I left you {parts} for your task.", -- what an active errand or bounty needs is never sold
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

deepFreeze(GatherConfig)
return GatherConfig
