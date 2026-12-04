--!strict
-- Critical hits (Nir 3.12, plan /mnt/project-files/plans/critical-hits.md). Server: CritService
-- rolls them; client: CombatFeedback shows the big gold number. Open world only (Room >= 100):
-- the arena (Orel's) is unchanged. All numbers live here.

local C = Color3.fromRGB

local CritConfig = {
	FirstRoomId = 100, -- = WildConfig.FirstRoomId
	Chance = 0.1, -- per aimed hit (AttackService / projectiles / grabs); burns and walls never crit
	Multiplier = 1.6, -- average damage +6%

	-- Client look: the picked N10 B (Nir's idea, picks-final), 1:1 like its sample
	-- (art/vfx/nir-ideas-3d fx_ideas.js N10 v B, branch chore/remove-old-vfx): one red line
	-- "CRIT! 245" over a burst of dark-red shards, rings and a dome, the line rising and fading.
	NumberScale = 1.7, -- x the normal number size (all numbers are x0.7 now: UiConfig SizeScale)
	Color = C(255, 74, 88), -- the sample's #ff4a58
	StrokeColor = C(60, 0, 10),
	Tag = "CRIT!", -- prefix on the same line ("CRIT! 245")
	TiltDegrees = 0, -- the sample pops straight
	Pop = { From = 1.25, Seconds = 0.2 }, -- the sample's 1 + 0.25 e^(-14 t)
	-- The burst: the sample's own frames (tools/class-fx-render bake_nir.cjs, assets/fx/N10/) at the
	-- target's chest, played by SampleFlipbook. LegendsOn group images.
	Burst = {
		Images = { "rbxassetid://117335371621250", "rbxassetid://135030405942667" }, -- N10_Crit_0/1.png
		Mirrors = {},
		Cols = 3,
		CellW = 341,
		CellH = 252,
		PerSheet = 12,
		Frames = 24,
		Fps = 30,
		SizePx = { 811, 600 },
		AnchorPx = { 415.8, 291.8 },
		KnightPx = 382.5,
		HitAt = 0,
		Scale = 0.7, -- Orel 12-04: "too big"
		Events = {},
	},
	BurstChestUp = 1, -- studs above the target's root
	KnightStuds = 6.5,
	BurstMaxDistance = 150,
	Sparks = 10, -- fallback burst until the frames are uploaded (YOUR crits; others' get half)
	SparkColor = C(255, 220, 90),
	HitStopSeconds = 0.04, -- extra freeze of YOUR swing
	HapticStrength = 0.5,
	HapticSeconds = 0.05,
}

return CritConfig
