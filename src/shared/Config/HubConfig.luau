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
	-- Mastery: after the LevelCosts levels, the track keeps going (Nir 30.11: an endless coin sink).
	-- Mastery level k costs round(BaseCost * Growth^(k-1)) coins + Materials and adds PercentPerLevel.
	Mastery: {
		Levels: number,
		BaseCost: number,
		Growth: number,
		PercentPerLevel: number,
		Materials: { [string]: number }?,
	}?,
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
				-- levels 6-50: +1% each (max +70%); level 6 costs 500, level 20 about 3,500, level 50 about 230k
				Mastery = {
					Levels = 45,
					BaseCost = 500,
					Growth = 1.15,
					PercentPerLevel = 0.01,
					Materials = { Wood = 30, Stone = 60 },
				},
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
				-- levels 6-50: -0.5% each (max -42.5% damage taken)
				Mastery = {
					Levels = 45,
					BaseCost = 450,
					Growth = 1.15,
					PercentPerLevel = 0.005,
					Materials = { Wood = 60, Stone = 30 },
				},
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
		BeamHeight = 3, -- 3 (Asta 4.12): the sign on it was too small to read from 55 studs
		GlowColor = Color3.fromRGB(150, 80, 255),
		NightmareGlowColor = Color3.fromRGB(255, 40, 40),
		-- Nir's phone 4.12: a 60%-clear Neon sheet read as a flat magenta panel blocking the Town Hall
		-- door, with no hint it is the arena. ForceField shimmers like a portal and does not bloom.
		GlowMaterial = Enum.Material.ForceField,
		GlowTransparency = 0, -- ForceField draws only its pattern; 0 = the full pattern
		-- On the beam, facing the plaza: a big title over a smaller line. GothamBlack (Asta 4.12: in
		-- Fantasy the "1" read as "I" or "r").
		Sign = "ARENA",
		SignSubtitle = "STAGE 1",
		SignFont = Enum.Font.GothamBlack,
		SignColor = Color3.fromRGB(255, 214, 120),
		-- Motion (Asta 4.12: ForceField alone was a still tint on the phone): slow sparkles drifting
		-- up off the sheet, in the glow colour (red on Nightmare). Phone-cheap: one emitter.
		Sparkles = {
			Texture = "rbxasset://textures/particles/sparkles_main.dds",
			Rate = 70, -- Asta 4.12: 14 / 0.7 showed 0-3 dots at 12 studs; 70 / 1.8 reads as motion
			Lifetime = NumberRange.new(1.6, 2.6),
			Speed = NumberRange.new(0.6, 1.6),
			Size = 1.8,
			Rise = 1.5, -- studs / s^2 upward pull
		},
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

-- Forge track helpers (server HubService + client ForgeCard / ForgePrompt use the same maths).
function HubConfig.maxLevel(track: Track): number
	return #track.LevelCosts + (if track.Mastery then track.Mastery.Levels else 0)
end

-- Coins for going from `level` to level + 1 (nil at max).
function HubConfig.costOf(track: Track, level: number): number?
	if level < #track.LevelCosts then
		return track.LevelCosts[level + 1]
	end
	local m = track.Mastery
	if not m or level >= HubConfig.maxLevel(track) then
		return nil
	end
	local k = level - #track.LevelCosts + 1
	return math.round(m.BaseCost * m.Growth ^ (k - 1) / 5) * 5
end

function HubConfig.materialsOf(track: Track, level: number): { [string]: number }?
	if level < #track.LevelCosts then
		return if track.LevelMaterials then track.LevelMaterials[level + 1] else nil
	end
	return if track.Mastery then track.Mastery.Materials else nil
end

-- Total bonus at `level` as a fraction (weapon: +damage dealt; armor: -damage taken).
function HubConfig.bonusAt(track: Track, level: number): number
	local base = math.min(level, #track.LevelCosts) * track.PercentPerLevel
	local extra = math.max(0, level - #track.LevelCosts)
	return base + (if track.Mastery then extra * track.Mastery.PercentPerLevel else 0)
end

deepFreeze(HubConfig)
return HubConfig
