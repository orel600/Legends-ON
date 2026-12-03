--!strict
-- Critical hits (Nir 3.12, plan /mnt/project-files/plans/critical-hits.md). Server: CritService
-- rolls them; client: CombatFeedback shows the big gold number. Open world only (Room >= 100):
-- the arena (Orel's) is unchanged. All numbers live here.

local C = Color3.fromRGB

local CritConfig = {
	FirstRoomId = 100, -- = WildConfig.FirstRoomId
	Chance = 0.1, -- per aimed hit (AttackService / projectiles / grabs); burns and walls never crit
	Multiplier = 1.6, -- average damage +6%

	-- Client look.
	NumberScale = 1.7, -- x the normal number size (the kill number is x1.4)
	Color = C(255, 200, 40),
	StrokeColor = C(170, 40, 0),
	Tag = "CRIT!", -- small line above the number
	TiltDegrees = 12, -- the number pops in tilted and straightens
	Sparks = 10, -- burst at the target (YOUR crits; others' get half)
	SparkColor = C(255, 220, 90),
	HitStopSeconds = 0.04, -- extra freeze of YOUR swing
	HapticStrength = 0.5,
	HapticSeconds = 0.05,
}

return CritConfig
