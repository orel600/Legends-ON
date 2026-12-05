--!strict
-- Epic boss and pack-leader fights (Nir: killing monsters must feel very satisfying; "Magna 8").
-- No new big systems: it dresses the fights we already have (the hourly world boss, Gnarlhorn, the
-- crowned pack leaders) with clear moments.
--   * INTRO: the first time a player comes close, the boss stops, roars, the screen gets thin black
--     bars and its name; a pack leader gives a short war cry with its name over its head.
--   * RAGE at half health (bosses): it stops and roars, a red shockwave, it walks faster, hits a bit
--     harder, uses its powers more often, and unlocks one big telegraphed move, the CATACLYSM: a huge
--     circle on the ground around it, you have time to run out.
--   * LEADER SLAM: a pack leader sometimes stops and slams the ground: a circle in its colour first.
--   * BIG HITS: a boss / leader blow on you, or a slam landing near you, shakes your camera (Shake
--     setting) and freezes your swing for a blink.
--   * DEATH: the boss falls in slow motion, the colours drain, a light pillar, a shockwave, a loot
--     fountain and a VICTORY banner. A leader's death gets a smaller version.
--   * "MOVE!" on screen while you stand inside a circle that is about to hit (phones read it).
-- Server decides every hit (BossFightService); the client only shows (BossFightFx). All numbers
-- are PROPOSALS: tune after a phone playtest.

local BossFightConfig = {
	TickSeconds = 0.2,

	-- ── intro ───────────────────────────────────────────────────────
	Intro = {
		Range = 70, -- studs: a player this close to a sleeping-in boss starts its intro
		PauseSeconds = 2.4, -- the boss stands and roars this long (no attacks)
		AudienceRange = 160, -- players this close see the bars and the name
		BarHeight = 0.09, -- of the screen height, top and bottom
		Seconds = 2.6, -- the bars and the name stay this long
	},
	WarCry = {
		Range = 34, -- a player this close to a leader with a target: its war cry
		PauseSeconds = 0.9,
		AudienceRange = 70,
		Seconds = 1.6,
	},

	RoarAtAttribute = "BossRoarAt", -- server time of the last roar bump
	RoarLateSeconds = 1.2, -- a client first seeing the model this soon after a roar still plays it
	RoarSeconds = 1.6, -- the code roar pose of a rigged zone monster (ZoneMonsterAnimator)

	-- ── rage (bosses only) ──────────────────────────────────────────
	Enrage = {
		AtFraction = 0.5, -- health left
		PauseSeconds = 1.6, -- roar
		SpeedScale = 1.3, -- x its walk
		DamageScale = 1.15, -- x its damage (on top of its own scale)
		PowerCooldownScale = 0.65, -- its powers come back faster
		Color = Color3.fromRGB(255, 60, 40),
		Text = "{name} is ENRAGED!",
	},
	Cataclysm = { -- the big move, only while enraged
		FirstDelaySeconds = 4, -- after the rage roar
		Cooldown = 15,
		TellSeconds = 1.9, -- a hero walks 16 studs/s: from the middle you are out in ~1 s
		Radius = 15,
		Damage = 30, -- x the boss's own damage scale (WildElite modifier)
		ActionId = "BossCataclysm",
	},

	-- ── pack leaders ────────────────────────────────────────────────
	LeaderSlam = {
		Cooldown = 9,
		FirstDelaySeconds = 3, -- after the war cry
		TellSeconds = 1.1,
		Radius = 7,
		Damage = 14, -- x the leader's tier damage (WildPack modifier)
		TriggerRange = 9, -- a player this close (and it has a target)
		ActionId = "LeaderSlam",
	},

	-- ── death ───────────────────────────────────────────────────────
	Death = {
		AudienceRange = 200,
		-- the boss's fall plays this slow (client animators read the model attribute DeathSeconds)
		BossDeathSeconds = 2.6,
		BossCorpseFadeDelay = 2.9,
		BossCorpseSeconds = 5, -- the body stays this long (the arena default is 3)
		BossLootDelaySeconds = 1.2, -- Gnarlhorn's gems land after the fall (world boss: WorldBossConfig)
		LeaderDeathSeconds = 1.4,
		LeaderAudienceRange = 80,
	},

	-- ── client look (BossFightFx) ───────────────────────────────────
	Fx = {
		ImpactShakeRange = 32, -- studs: a slam landing this close shakes your camera
		HitOnYouStop = 0.08, -- seconds your swing freezes when a boss / leader blow lands on you
		BossKillStop = 0.22, -- ... when a boss falls near you
		LeaderKillStop = 0.1,
		DrainSeconds = 1.8, -- the colours drain this long after a boss falls (the "slow motion")
		DrainSaturation = -0.65,
		FlashBrightness = 0.25,
		PillarHeight = 70,
		ShockwaveRadius = 46,
		LeaderShockwaveRadius = 18,
		FountainCount = 14, -- loot sparks thrown from the body (phones: a few anchored parts)
		VictoryTitle = "VICTORY",
		VictoryLine = "{name} defeated",
		VictorySeconds = 3.2,
		VictoryMaxWait = 14, -- seconds: VICTORY waits this long at most behind LEVEL UP / NEW SKILL
		DangerText = "⚠ MOVE!",
		DangerCheckSeconds = 0.1,
		LeaderBillboardSeconds = 1.6,
		TitleY = 0.36, -- the name / ENRAGED / VICTORY line (PC); under the boss bar
		TitleYTouch = 0.42, -- phones (Asta 2.12: at 0.30 it sat on the boss bar's title)
		SeeThrough = 0.7, -- how see-through a boss gets while it blocks your view (YOU only)
		SeeThroughWidth = 0.35, -- x its height: the body's half width for the check
		SeeThroughRange = 60, -- studs from your hero
		SeeThroughFadeSeconds = 0.2,
		SeeThroughMinHeight = 5.5, -- studs: any creature this tall fades too (a Charger hid the tank; Asta 2.12)
		SeeThroughMeasureSeconds = 3, -- how often an unseen creature's size is measured
	},

	Event = "BossFx", -- CombatEvent kind (server -> clients)
	EnragedAttribute = "BossEnraged", -- not "Enraged" (the arena twins use that one)
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end

deepFreeze(BossFightConfig)
return BossFightConfig
