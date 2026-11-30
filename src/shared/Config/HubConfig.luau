--!strict
-- Start area (hub): the portal around the Stage 1 start pad, the forge, and Stage 1 difficulty.
-- The forge spends coins (RewardConfig) on two upgrade tracks; levels are saved (PlayerDataSchema v3).
-- Nir 25.11: each level also needs gathered wood and stone (LevelMaterials, GatherConfig), so gathering
-- in the open world feeds the arena upgrades.
-- PROPOSAL numbers (Nir 24.11): tune after a real playtest.

export type Track = {
	DataKey: string, -- field in saved player data
	Label: string, -- player-facing name
	LevelCosts: { number }, -- cost of each next level (index 1 = level 0 -> 1); length = max level
	PercentPerLevel: number, -- weapon: +damage dealt; armor: -damage taken
	LevelMaterials: { { [string]: number } }?, -- extra cost per level in gathered items ({ Wood = 5 }); nil = coins only
}

local HubConfig = {
	Forge = {
		Position = Vector3.new(-18, 0, 12), -- on the lobby baseplate (its top is y = 0)
		PromptDistance = 10,
		PromptHoldSeconds = 0.4,
		Tracks = {
			Weapon = {
				DataKey = "ForgeLevel",
				Label = "Weapon",
				LevelCosts = { 50, 100, 175, 275, 400 },
				PercentPerLevel = 0.05, -- level 5 = +25% damage to creatures
				-- a blade wants more stone (one broken rock or tree = 10)
				LevelMaterials = {
					{ Wood = 5, Stone = 10 },
					{ Wood = 10, Stone = 20 },
					{ Wood = 15, Stone = 30 },
					{ Wood = 20, Stone = 45 },
					{ Wood = 30, Stone = 60 },
				},
			} :: Track,
			Armor = {
				DataKey = "ArmorLevel",
				Label = "Armor",
				LevelCosts = { 40, 90, 160, 250, 375 },
				PercentPerLevel = 0.04, -- level 5 = -20% damage taken from creatures
				-- armor wants more wood (shields, frames)
				LevelMaterials = {
					{ Wood = 10, Stone = 5 },
					{ Wood = 20, Stone = 10 },
					{ Wood = 30, Stone = 15 },
					{ Wood = 45, Stone = 20 },
					{ Wood = 60, Stone = 30 },
				},
			} :: Track,
		},
	},

	Portal = {
		-- Frames the Stage 1 start pad (WaveConfig.Run.StartPadPosition / StartPadSize).
		PillarSize = Vector3.new(2, 14, 2),
		BeamHeight = 2,
		GlowColor = Color3.fromRGB(150, 80, 255),
		NightmareGlowColor = Color3.fromRGB(255, 40, 40),
	},

	-- Stage 1 difficulty, picked at the portal while no run is on. Nightmare unlocks for a player
	-- after their first Stage 1 clear; anyone who has it unlocked can switch the server's choice.
	Difficulty = {
		Normal = { HealthScale = 1, DamageScale = 1, CoinScale = 1 },
		Nightmare = { HealthScale = 1.6, DamageScale = 1.4, CoinScale = 2.5 },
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

deepFreeze(HubConfig)
return HubConfig
