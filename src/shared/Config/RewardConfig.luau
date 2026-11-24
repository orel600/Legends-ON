--!strict
-- Rewards: what a Stage 1 run pays out. Coins are saved (PlayerDataSchema v3) and shown in the
-- player list (leaderstats). Nothing spends coins yet; the forge in the start area will.
-- PROPOSAL numbers (Nir 24.11, "start building"): tune after a real playtest.

local RewardConfig = {
	CurrencyName = "Coins", -- shown in the player list

	-- Coins for each wave cleared, by wave number (1..10). Later waves pay more; wave 10 is the boss.
	-- A wave pays only the first time it is cleared in a run, so a retry after a loss cannot farm it.
	CoinsPerWave = { 5, 5, 8, 8, 8, 12, 12, 12, 15, 30 },

	StageClearBonus = 50, -- extra when wave 10 is cleared (every clear)
	FirstClearBonus = 100, -- extra on a player's very first Stage 1 clear
}

table.freeze(RewardConfig.CoinsPerWave)
return table.freeze(RewardConfig)
