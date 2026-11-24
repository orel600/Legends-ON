--!strict
-- Start area (hub): the portal around the Stage 1 start pad, and the forge.
-- The forge spends coins (RewardConfig) on weapon levels: each level adds damage to every class.
-- PROPOSAL numbers (Nir 24.11): tune after a real playtest. Level is saved (PlayerDataSchema v3).

local HubConfig = {
	Forge = {
		Position = Vector3.new(-18, 0, 12), -- on the lobby baseplate (its top is y = 0)
		-- Cost of each next level: index 1 = level 0 -> 1. The table's length is the max level.
		LevelCosts = { 50, 100, 175, 275, 400 },
		DamagePerLevel = 0.05, -- +5% damage per level (level 5 = +25%)
		PromptDistance = 10,
		PromptHoldSeconds = 0.4,
	},

	Portal = {
		-- Frames the Stage 1 start pad (WaveConfig.Run.StartPadPosition / StartPadSize).
		PillarSize = Vector3.new(2, 14, 2),
		BeamHeight = 2,
		GlowColor = Color3.fromRGB(150, 80, 255),
	},
}

table.freeze(HubConfig.Forge.LevelCosts)
table.freeze(HubConfig.Forge)
table.freeze(HubConfig.Portal)
return table.freeze(HubConfig)
