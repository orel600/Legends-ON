--!strict
-- Daily login streak (Asta 4, Nir 30.11): come back each UTC day to claim a reward. Missing a day
-- resets the streak to day 1. After the last day the cycle starts again (the streak keeps counting).
-- The card shows once a day, after the first-time tutorial, and only out of arena runs.
-- PROPOSAL numbers (economy: a wild camp pays 25-50 coins, a Stage 1 clear ~265): tune after playtest.

export type Reward = {
	Coins: number,
	Xp: number?, -- LevelService.addXp on top of the coins
}

local DailyConfig = {
	-- Index = day of the streak (1..#Rewards). Day 7 is the big one.
	Rewards = {
		{ Coins = 25 },
		{ Coins = 35 },
		{ Coins = 50 },
		{ Coins = 60, Xp = 60 },
		{ Coins = 75 },
		{ Coins = 90 },
		{ Coins = 200, Xp = 200 },
	} :: { Reward },
	-- Streak tile icons (ARI, 32 px), by day. Uploaded to the LegendsOn group 3.12.2026 as Decals
	-- (art/ui/icons/asset-ids.json, import-manifest rows 79-86). Day 7 uses the wide 3:2 icon
	-- (Day7Wide); Days[7] is the square fallback if the wide one is set to "".
	-- These are the IMAGE ids behind the uploaded Decals (QUINN 3.12): a Decal id renders blank.
	Icons = {
		Days = {
			"rbxassetid://115247777569809",
			"rbxassetid://75857587354996",
			"rbxassetid://76928838475031",
			"rbxassetid://81805258881689",
			"rbxassetid://76698696038749",
			"rbxassetid://110851855670434",
			"rbxassetid://113546444606473",
		},
		Day7Wide = "rbxassetid://80053745873993",
		Size = 32,
		WideSize = Vector2.new(48, 32),
	},
	ShowDelay = 2, -- seconds after the HUD is free before the card pops (lets the screen settle)
	FightRange = 45, -- studs: no card while a living creature is this close (Zora 2)
	-- Asta 3.12: never at low health or right after a hit (it opened at 4 / 120 HP after a fight)
	MinHealthShare = 0.6,
	CalmSeconds = 8,

	-- Nir 3.12 ("too plain, not special"): the card's look and the claim celebration (DailyCard).
	-- Benchmark: top Roblox daily screens - claimed days ticked, today glowing, the big day 7
	-- always in sight, and a claim that bursts coins into your counter.
	Look = {
		Size = Vector2.new(440, 270),
		TileHeight = 108,
		TileGap = 5,
		BigTileShare = 1.5, -- day 7 is this many normal tiles wide
		TodayColor = Color3.fromRGB(122, 82, 26),
		BigColor = Color3.fromRGB(96, 40, 110), -- day 7: royal purple, gold edge
		ClaimedTint = 0.62, -- claimed tiles fade to this background transparency
		PulseScale = 1.07, -- today's tile breathes between 1 and this
		PulseSeconds = 0.7,
		ShineEvery = 2.2, -- seconds between shine sweeps over day 7 and the Claim button
		ShineSeconds = 0.7,
	},
	Juice = {
		Coins = 10, -- coins that fly from today's tile into the coin counter
		BigCoins = 18, -- on day 7
		BurstRadius = Vector2.new(40, 90), -- min / max pixels the coins spring out before flying
		BurstSeconds = 0.28,
		FlySeconds = 0.5,
		Stagger = 0.04,
		CoinSize = 16,
		RaysSize = 190, -- the gold sunburst behind today's tile
		BigRaysSize = 280,
		RaysSeconds = 1.1,
		StampFrom = 2.2, -- the tick lands from this scale
		CloseAfter = 2.6, -- seconds after the claim before the card closes
		-- The coin counter's ScreenGui rises to this DisplayOrder while the coins fly in, so it is seen
		-- above the card (card 9, coins 40); back to its own order afterwards.
		CounterOrder = 39,
	},

	-- Player-facing English.
	Text = {
		Title = "Daily Reward",
		Day = "Day {day}",
		Streak = "{days}-day streak! Day 7 holds the big prize.",
		Claim = "Claim +{coins}",
		Claimed = "+{coins} coins!",
		Tomorrow = "Come back tomorrow for {coins} coins!",
		Today = "TODAY",
		Big = "BIG",
		Xp = "+{xp} XP",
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
deepFreeze(DailyConfig)

return DailyConfig
