--!strict
-- Rarity tiers (Nir 1.12): Common, Uncommon, Rare, Epic, Legendary, Boss. ONE shared table for
-- monsters (WildPackService) and loot / gear, so a tier always has the same name and colour
-- everywhere. Colours follow the usual game rarity colours so players read them at a glance.
-- Monster stats per tier live here too (Health / Damage / Reward); gear may add its own fields.
-- Loot hook: WildPackService.onTieredKill(listener) fires (player, tierId, model, position) for every
-- tiered wild kill, so a loot system can drop gear by tier without touching the monster code.

export type TierId = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Boss"

export type Tier = {
	Id: TierId,
	Name: string, -- player-facing
	Rank: number, -- 1 = Common ... 6 = Boss
	Color: Color3,
	Health: number, -- monsters: x health (on top of the camp's HealthScale)
	Damage: number, -- monsters: x the damage it deals
	Reward: number, -- monsters: x kill coins and kill XP (the extra goes to whoever lands the last hit)
	Sparkle: number, -- monsters: particle rate of a soft glow (0 = none); kept low for phones
}

local C = Color3.fromRGB

local function tier(
	id: TierId,
	rank: number,
	color: Color3,
	health: number,
	damage: number,
	reward: number,
	sparkle: number
): Tier
	return {
		Id = id,
		Name = id,
		Rank = rank,
		Color = color,
		Health = health,
		Damage = damage,
		Reward = reward,
		Sparkle = sparkle,
	}
end

local RarityConfig = {
	Order = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Boss" } :: { TierId },
	Tiers = {
		Common = tier("Common", 1, C(215, 215, 215), 1, 1, 1, 0),
		Uncommon = tier("Uncommon", 2, C(95, 225, 95), 1.25, 1.1, 1.5, 0),
		Rare = tier("Rare", 3, C(80, 160, 255), 1.6, 1.2, 2.5, 3),
		Epic = tier("Epic", 4, C(195, 105, 255), 2.2, 1.35, 4, 4), -- also: the wild elites
		Legendary = tier("Legendary", 5, C(255, 165, 40), 3, 1.5, 8, 6),
		Boss = tier("Boss", 6, C(255, 70, 70), 1, 1, 1, 0), -- the world mini-boss (its own numbers)
	} :: { [TierId]: Tier },
}

-- The tier `steps` above `id`, never past `cap` (default Legendary).
function RarityConfig.above(id: TierId, steps: number, cap: TierId?): TierId
	local top = RarityConfig.Tiers[cap or "Legendary"].Rank
	local rank = math.clamp(RarityConfig.Tiers[id].Rank + steps, 1, top)
	return RarityConfig.Order[rank]
end

return RarityConfig
