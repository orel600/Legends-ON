--!strict
-- Rewards: what a Stage 1 run pays out. Coins are saved (PlayerDataSchema v3) and shown in the
-- player list (leaderstats). Nothing spends coins yet; the forge in the start area will.
-- PROPOSAL numbers (Nir 24.11, "start building"): tune after a real playtest.

local RewardConfig = {
	CurrencyName = "Coins", -- shown in the player list

	-- Coins for each wave cleared, by global wave number: Stage 1 = 1..10, Stage 2 = 11..20
	-- (WaveConfig.Stages). Later waves pay more; 10 and 20 are bosses.
	-- A wave pays only the first time it is cleared in a run, so a retry after a loss cannot farm it.
	CoinsPerWave = { 5, 5, 8, 8, 8, 12, 12, 12, 15, 30, 15, 15, 18, 20, 20, 25, 25, 30, 30, 80 },

	StageClearBonus = 50, -- extra when Stage 1 is cleared (every clear)
	FirstClearBonus = 100, -- extra on a player's very first Stage 1 clear
	Stage2ClearBonus = 120, -- extra when Stage 2 is cleared (every clear)
	Stage2FirstClearBonus = 200, -- extra on a player's very first Stage 2 clear
}

table.freeze(RewardConfig.CoinsPerWave)
return table.freeze(RewardConfig)
