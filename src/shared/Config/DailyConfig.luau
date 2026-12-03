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
	-- If one renders blank in an ImageLabel, swap in the Decal's underlying image id.
	Icons = {
		Days = {
			"rbxassetid://127715781163494",
			"rbxassetid://125892865285130",
			"rbxassetid://79985111537610",
			"rbxassetid://132767417297079",
			"rbxassetid://85408856810333",
			"rbxassetid://120922686349302",
			"rbxassetid://89611849435753",
		},
		Day7Wide = "rbxassetid://106324131515894",
		Size = 32,
		WideSize = Vector2.new(48, 32),
	},
	ShowDelay = 2, -- seconds after the HUD is free before the card pops (lets the screen settle)
	FightRange = 45, -- studs: no card while a living creature is this close (Zora 2)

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
