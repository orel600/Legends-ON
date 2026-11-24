--!strict
-- Rewards: what a Stage 1 run pays out. Coins are saved (PlayerDataSchema v3) and shown in the
-- player list (leaderstats). Nothing spends coins yet; the forge in the start area will.
-- PROPOSAL numbers (Nir 24.11, "start building"): tune after a real playtest.

local RewardConfig = {
	CurrencyName = "Coins", -- shown in the player list

	-- Coins for each wave cleared, by global wave number: Stage 1 = 1..10, Stage 2 = 11..20,
	-- Stage 3 = 21..30 (WaveConfig.Stages). Later waves pay more; 10, 20 and 30 are bosses.
	-- A wave pays only the first time it is cleared in a run, so a retry after a loss cannot farm it.
	CoinsPerWave = {
		5,
		5,
		8,
		8,
		8,
		12,
		12,
		12,
		15,
		30,
		15,
		15,
		18,
		20,
		20,
		25,
		25,
		30,
		30,
		80,
		20,
		20,
		25,
		25,
		25,
		30,
		30,
		35,
		35,
		120,
	},

	StageClearBonus = 50, -- extra when Stage 1 is cleared (every clear)
	FirstClearBonus = 100, -- extra on a player's very first Stage 1 clear
	-- Stages after Stage 1, by stage number: bonus on every clear, extra on the first clear.
	-- Saved per stage as Stage<n>Clears / BestStage<n>Seconds (PlayerDataSchema).
	LaterStageBonuses = {
		[2] = { Clear = 120, FirstClear = 200 },
		[3] = { Clear = 200, FirstClear = 350 },
	},
}

table.freeze(RewardConfig.CoinsPerWave)
for _, bonus in RewardConfig.LaterStageBonuses do
	table.freeze(bonus)
end
table.freeze(RewardConfig.LaterStageBonuses)
return table.freeze(RewardConfig)
