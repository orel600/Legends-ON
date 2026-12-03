--!strict
-- Hero stat points (Nir 30.11). Every level up gives points the player spends on the stats below;
-- a reset (respec) gives them all back for coins. Read by the server's HeroStatsService (the only
-- place that applies them) and by the client's StatsPanel (what the screen shows).
-- ALL NUMBERS HERE: change a value and the game uses it on the next start.
--
-- Changing the system later (Nir asked how easy it is):
--   * Tuning a number below (per point, cap, cost): just change it. Saved points stay as they are.
--   * Adding, removing or renaming a stat, or changing what a point is worth in a way that makes
--     old choices unfair: ALSO bump Version by 1. On their next join every player gets all their
--     points back for free and a "your stat points were refunded" note, so nobody is stuck with an
--     old build. Nothing else to migrate.
--
-- Balance (30.11): replaces the automatic +1% health / +1% damage per level from 11 on (audit
-- PR #33). A level 50 hero has 49 points; an even split (25 Might / 24 Vitality) is about
-- +38% damage and +48% health, close to the old automatic +40% / +40%. Caps stop one stat from
-- taking everything. All numbers are PROPOSALS: tune after playtests.

export type Stat = {
	Id: string, -- saved key, never change it without bumping Version
	Name: string, -- player-facing
	Blurb: string, -- one short line under the name
	PerPoint: number, -- 0.02 = +2% per point
	MaxPoints: number, -- cap for this stat
	Color: Color3,
}

local StatsConfig = {
	Version = 2, -- 3.12: Vitality now +4% (cap 15): everyone gets their points back once. Bump to refund everybody's points for free (see above)

	PointsPerLevel = 1, -- points for every level gained (level 50 = 49 points)

	-- Shown in this order on the screen.
	Stats = {
		{
			Id = "Vitality",
			Name = "Vitality",
			Blurb = "Max health",
			PerPoint = 0.04, -- playtest 3.12: +2% was +2.4 HP a point at 120 HP, felt like nothing
			MaxPoints = 15, -- +60%
			Color = Color3.fromRGB(235, 80, 80),
		},
		{
			Id = "Might",
			Name = "Might",
			Blurb = "Damage to monsters",
			PerPoint = 0.015,
			MaxPoints = 25, -- +37.5%
			Color = Color3.fromRGB(255, 160, 60),
		},
		{
			Id = "Swiftness",
			Name = "Swiftness",
			Blurb = "Move speed",
			PerPoint = 0.01,
			MaxPoints = 10, -- +10% (more makes fights and camps too easy to run from)
			Color = Color3.fromRGB(110, 210, 255),
		},
	} :: { Stat },

	-- Reset all points: costs RespecBase + RespecPerLevel x level coins. The first FreeRespecs
	-- resets are free (so a new player can try things without fear).
	Respec = { Base = 50, PerLevel = 10, FreeRespecs = 1 },

	-- Screen: opened by tapping the XP bar, the phone Menu ("Hero"), or this key on PC.
	OpenKey = Enum.KeyCode.P, -- C is the charge key; K opens the Skills screen (Asta 6: was K, clashed)
	BadgeColor = Color3.fromRGB(255, 205, 70), -- "+N" on the XP bar while points wait
}

-- The stat with this id, or nil.
function StatsConfig.get(id: string): Stat?
	for _, stat in StatsConfig.Stats do
		if stat.Id == id then
			return stat
		end
	end
	return nil
end

-- Points a hero of this level has earned in total.
function StatsConfig.earned(level: number): number
	return math.max(0, math.floor(level) - 1) * StatsConfig.PointsPerLevel
end

-- Coins for a reset at this level, after `used` resets so far (0 = free).
function StatsConfig.respecCost(level: number, used: number): number
	if used < StatsConfig.Respec.FreeRespecs then
		return 0
	end
	return StatsConfig.Respec.Base + StatsConfig.Respec.PerLevel * math.floor(level)
end

-- Player attribute that mirrors the points in a stat (set by the server only).
function StatsConfig.attribute(id: string): string
	return `Stat_{id}`
end

return StatsConfig
