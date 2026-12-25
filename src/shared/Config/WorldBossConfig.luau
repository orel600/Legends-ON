--!strict
-- The hourly WORLD BOSS (Nir 1.12, open world = Nir's area). Bigger and rarer than Gnarlhorn (the
-- forest mini-boss every few minutes, WildEliteConfig.Boss).
--   * It wakes at every full hour (real clock, the same minute on every server), so players can
--     plan for it. Each hour it is the next boss of the rotation: forest, Frostfang, Ember Wastes.
--   * Everyone in the server is told WarnSeconds before (a line under the compass counts down and
--     the compass points at it), and again when it wakes (a big banner).
--   * A giant rigged monster (a zone monster's model, ZoneMonsterConfig) on the arena boss body W10:
--     its leap / charge phases, two telegraphed powers (WildEliteConfig.Affixes), helpers each phase.
--   * Big health bar for everyone near it (client BossBar, attribute WorldBoss).
--   * Shared rewards: EVERY player who hit it or stood near when it fell gets coins, XP, trophies
--     and their OWN gear drops of the Boss tier (GearLootService.dropFor). The top damage dealer
--     gets one more piece.
-- Gnarlhorn does not wake while the world boss is coming or awake (one boss at a time).
-- Phones: one rigged model + a few helpers; nothing runs while it sleeps. All numbers are
-- PROPOSALS: tune after a phone playtest.

export type Boss = {
	Id: string,
	Name: string, -- player-facing
	Short: string, -- in the toast lines (phones: the long name ran under the skill buttons)
	Place: string, -- where, player-facing: "Frostfang Peaks"
	Monster: string, -- ZoneMonsterConfig.Monsters key: the rigged model it wears
	Height: number, -- studs (a hero is about 5.5)
	Position: Vector3, -- ground point it wakes on (picked clear of camps, lairs, landmarks and lakes)
	Color: Color3, -- aura, name, banner
	Affixes: { string }, -- WildEliteConfig.Affixes keys
	Minions: { Type: string, Monster: string?, Height: number?, Count: number },
}

local C = Color3.fromRGB
local V = Vector3.new

local WorldBossConfig = {
	TickSeconds = 0.5,

	-- ── when ────────────────────────────────────────────────────────
	PeriodSeconds = 3600, -- once an hour...
	OffsetSeconds = 0, -- ...at this many seconds past the full hour (UTC clock, same on all servers)
	WarnSeconds = 300, -- everyone is told this long before it wakes
	ReminderSeconds = 60, -- and once more this long before

	-- ── the fight ───────────────────────────────────────────────────
	Type = "W10", -- the arena boss body: 3 phases (leap, charge), its swing; dressed as a giant
	Room = 131, -- its own leash room (ArenaService.setRegion); Gnarlhorn uses 130
	LeashHalfSize = 60,
	LeashHeight = 50,
	ClearRadius = 26, -- random trees / zone props this close to its spot are removed at server start
	-- Health = W10's 1500 x (HealthScale + HealthScalePerPlayer x (players in the server - 1)).
	-- Solo about 3000 (a 2 minute fight), 4 players about 9750.
	HealthScale = 2,
	HealthScalePerPlayer = 1.5,
	MaxPlayersCounted = 8,
	DamageScale = 1.3, -- its swing and its powers
	ActiveRange = 200, -- a player this close keeps it awake
	LeaveSeconds = 120, -- nobody within ActiveRange this long: it leaves (comes back next hour)
	MaxAwakeSeconds = 900, -- it leaves after this long anyway (15 minutes)
	BarRange = 260, -- its big health bar shows this close (client BossBar)

	-- ── rewards (each fighter) ──────────────────────────────────────
	RewardRange = 160, -- a player hit BY the boss shares its reward if this close when it falls (hitters: KillCredit.BossMinShare)
	Coins = 300,
	Xp = 600, -- extra hero XP (only if LevelService is in the place)
	Trophies = { "WardenHeart" }, -- each fighter...
	BonusTrophies = 2, -- ...plus this many random common trophies
	GearTier = "Boss", -- GearLootConfig.Drops.Weights row: Rare 20% / Epic 50% / Legendary 30%
	GearCount = 2, -- gear pieces each
	TopDamageGear = 1, -- extra pieces for the player who dealt the most damage
	LootDelaySeconds = 1.2, -- gear and trophies land after the slow-motion fall (BossFightConfig)

	-- ── the rotation (hour number % 3) ──────────────────────────────
	Bosses = {
		{
			Id = "Mossback",
			Name = "Old Mossback, the Walking Hill",
			Short = "Old Mossback",
			Place = "the north meadow",
			Monster = "MossbackBrute",
			Height = 16,
			Position = V(-90, 0, 192), -- Studio 1.12: (190,-175) was inside the gathering quarry
			Color = C(150, 255, 110),
			Affixes = { "Storm", "Vampiric" },
			Minions = { Type = "W3", Monster = "ThornhideCharger", Height = 6, Count = 3 },
		},
		{
			Id = "Hoarfang",
			Name = "Hoarfang, Queen of the Peaks",
			Short = "Hoarfang",
			Place = "Frostfang Peaks",
			Monster = "Rimeclaw",
			Height = 15,
			Position = V(100, 0, 295), -- a little off the Frozen Lake edge (Studio 1.12)
			Color = C(140, 215, 255),
			Affixes = { "Frost", "Storm" },
			Minions = { Type = "W6", Monster = "Rimeclaw", Height = 6, Count = 3 },
		},
		{
			Id = "Cindervault",
			Name = "Cindervault, the Forge Titan",
			Short = "Cindervault",
			Place = "the Ember Wastes",
			Monster = "Cindermaw",
			Height = 16,
			Position = V(-480, 0, -58),
			Color = C(255, 130, 50),
			Affixes = { "Blazing", "Vampiric" },
			Minions = { Type = "W6", Monster = "Cindermaw", Height = 6, Count = 3 },
		},
	} :: { Boss },

	-- ── what the clients read (workspace attributes) ────────────────
	Attributes = {
		State = "WorldBossState", -- "Coming" | "Awake" | nil
		At = "WorldBossAt", -- server time (os.time) it wakes / woke
		Name = "WorldBossName",
		Place = "WorldBossPlace",
		Color = "WorldBossColor",
	},
	Tag = "WorldBoss", -- attribute on the boss creature (true)

	Text = { -- toast lines: short, they must fit a phone screen
		Coming = "☠ World boss {name} in {minutes} min: {place}!",
		Reminder = "☠ {name} wakes in 1 minute!",
		Awake = "☠ {name} is awake in {place}! Tough alone: bring friends!",
		Phase = "{name} calls its brood!",
		Slain = "{name} beaten!  +{coins} coins",
		TopDamage = "Most damage! +1 gear piece",
		Left = "{name} went back to sleep.",
		-- client
		CountdownLine = "☠ World boss in {time} · {place}",
		AwakeLine = "☠ {name} is awake · {place}",
		BannerTitle = "WORLD BOSS",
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

deepFreeze(WorldBossConfig)
return WorldBossConfig
