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
