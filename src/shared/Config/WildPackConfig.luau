--!strict
-- Monster packs and rarity tiers in the wild (Nir 1.12). Numbers only; WildPackService does the work.
--   * Every wild camp is a PACK: its creatures roam their area together behind a LEADER.
--   * The leader is always at least one tier above the best of its pack, a bit bigger, with a crown
--     tag. Kill it first and the pack falters (slower, weaker).
--   * Tiers (rarity, RarityConfig, shared with loot): a tier scales health, damage, coins and XP, and
--     shows as a coloured name tag (+ a soft sparkle from Rare up).
--   * Elites (WildEliteService) are Epic, the world mini-boss is Boss.
-- Packs only exist while a player is near (WildConfig.ActivateRange / SleepSeconds): far ones sleep.
-- All numbers are PROPOSALS: tune after a phone playtest.

local RarityConfig = require(script.Parent.RarityConfig)

type TierId = RarityConfig.TierId

local WildPackConfig = {
	Enabled = true,

	-- Pack members roll their tier (weights). Night packs are tougher.
	MemberOdds = { Common = 72, Uncommon = 24, Rare = 4 } :: { [string]: number },
	MemberOddsNight = { Common = 50, Uncommon = 40, Rare = 10 } :: { [string]: number },

	-- Zora 2 (2.12, Nir's phone video): a pack of four "Common Thornfang" tags over the bars stacked
	-- into an unreadable pile. Common members get no name tag (white bar only); leaders and Uncommon+ keep it.
	-- 5.12 go-live audit (npa-37): "Uncommon Thornfang" tags still piled up. Only these member tiers get a
	-- tag now; every leader keeps its tag, so a pack reads as bars + one leader name.
	TagMemberTiers = { Rare = true, Epic = true, Legendary = true } :: { [string]: boolean },
	Leader = {
		TierStep = 1, -- tiers above the pack's best member
		MaxTier = "Legendary" :: TierId, -- a leader never becomes Boss
		LegendaryChance = 0.03, -- rare thrill: the leader is Legendary whatever the pack is
		LegendaryChanceNight = 0.08,
		Scale = 1.2, -- bigger than its pack
		SpawnOffset = 4.5, -- studs from the campfire (members stand on WildConfig.SpawnRadius)
		Crown = "", -- Zora 2 (Asta Part B): "♛" drew as an empty box in Gotham on phones
		Suffix = "Leader", -- "Rare Biter Leader"
		BonusCoins = 5, -- on top of the tier's reward, to whoever finishes it
	},

	-- Leader down: the rest of its pack loses heart.
	Falter = {
		SpeedScale = 0.8,
		DamageScale = 0.75,
		Text = "The {name} fell: its pack falters!",
	},

	-- Roaming: an idle pack (nobody fighting it) wanders its camp area behind its leader.
	Roam = {
		TickSeconds = 1,
		Radius = 16, -- studs from the campfire; inside the camp's leash box (WildConfig.CampHalfSize 42)
		MinFromCenter = 6, -- keep off the campfire
		PauseSeconds = NumberRange.new(6, 11), -- between moves
		Spacing = 5, -- studs between the leader and each member slot
		GroundTolerance = 3, -- a waypoint's ground must be this close to the camp's height (no tents)
		Tries = 6, -- waypoint picks per move before waiting for the next one
	},

	-- Name tags: small, no AlwaysOnTop for Common / Uncommon so they never crowd a phone screen.
	Tag = {
		MemberDistance = 70, -- studs (Common / Uncommon / Rare members)
		LeaderDistance = 110,
		Gap = 1.6, -- studs above the health bar
	},
}

return WildPackConfig
