--!strict
-- Fog of war on the world map (thread "Rill 3", Nir 2.12): the map starts hidden past the town and
-- clears, cell by cell, where you walk. Saved per player (data.Discovery.Fog).
-- The grid covers the world map's sheet (UiConfig.WorldMap.Min..Max).

return {
	Cell = 20, -- studs per grid cell (square); small enough that the fog's edge looks round
	RevealRadius = 75, -- cells whose centre is this close to you clear
	CheckSeconds = 1, -- server check per player
	OpenMargin = 30, -- the town is mapped from the start, plus this many studs round its wall
	-- A region counts as fully mapped at this share of its cells (cliff edges you cannot reach).
	MappedShare = 0.9,
	MappedReward = { Coins = 60, Xp = 120 }, -- once per region, the first time it is fully mapped
	Text = { -- player-facing
		Mapped = "{name} fully mapped! +{coins} coins, +{xp} XP",
	},
}
