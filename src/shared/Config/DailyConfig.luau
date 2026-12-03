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

	-- Player-facing English.
	Text = {
		Title = "Daily Reward",
		Day = "Day {day}",
		Streak = "{days}-day streak! Come back tomorrow for more.",
		Claim = "Claim",
		Claimed = "+{coins} coins",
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
