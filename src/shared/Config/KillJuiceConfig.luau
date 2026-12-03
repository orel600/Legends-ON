--!strict
-- Kill juice (Nir 1.12, "Magna 7": killing monsters must feel really satisfying). Client only,
-- cosmetic, open world only (wild camps + world zones, creature attribute Room >= FirstRoomId), so
-- the arena (Orel's) is unchanged. Client: src/client/KillJuice.luau. All numbers live here.
-- Tier contract with the monster tiers thread (Lucky 2): creature attributes Tier ("Common".."Boss"),
-- TierColor (Color3), PackLeader (true). Elites (EliteAffix) count as Epic, WildBoss as Boss.
-- Missing attributes = Common, so this works before and after the tiers are merged.

local C = Color3.fromRGB

local KillJuiceConfig = {
	FirstRoomId = 100, -- = WildConfig.FirstRoomId (wild creatures only)

	-- Rank per tier id (1 = Common .. 6 = Boss). A pack leader counts one rank higher.
	Ranks = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Boss = 6 } :: { [string]: number },
	-- Used when the creature has no TierColor attribute.
	RankColors = {
		C(235, 235, 235),
		C(95, 225, 95),
		C(80, 160, 255),
		C(195, 105, 255),
		C(255, 165, 40),
		C(255, 70, 70),
	} :: { Color3 },
	BigRank = 3, -- from this rank up: shockwave ring, light flash, a "slain" banner, a bigger punch

	-- The finishing blow YOU land: a longer freeze of your swing, a camera punch, a buzz.
	Punch = {
		HitStopSeconds = 0.06, -- on top of the light hit-stop every hit already has
		HitStopPerRank = 0.012, -- + this per rank above Common (Boss = 0.12 s)
		FovDegrees = 3, -- the camera zooms in this much for a moment (off with the Shake setting)
		FovPerRank = 0.8,
		FovSeconds = 0.22,
		HapticStrength = 0.45, -- 0..1, phones / gamepads that can vibrate
		HapticSeconds = 0.06,
		HapticBigStrength = 1,
		HapticBigSeconds = 0.22,
	},

	-- The death burst at the creature: its own colour chunks + the zone's own flavour.
	Burst = {
		MaxLiveParts = 90, -- phones: never more burst parts than this at once (counts shrink to fit)
		Range = 140, -- studs from the camera: farther kills get no burst
		OthersScale = 0.5, -- another player's kill: half the parts, no punch / coins / banner
		RankScale = 0.25, -- +25% parts per rank above Common
		FlashSize = 5, -- the white pop at the body (studs), x(1 + 0.2 per rank)
		FlashSeconds = 0.16,
		Chunks = 5, -- the creature's own colour, low-poly cubes
		ChunkSize = 0.7,
		ChunkSpeed = 16,
		ChunkSeconds = 0.65,
		-- Per zone kind (WorldZonesConfig Kind). Forest = everywhere else (the forest ring camps).
		Kinds = {
			Frost = { -- ice shatter: glassy wedges that fly out and drop, a puff of frost
				Count = 9,
				Colors = { C(200, 235, 255), C(150, 205, 250), C(235, 250, 255) },
				Material = Enum.Material.Glass,
				Transparency = 0.15,
				Size = Vector3.new(0.35, 1.2, 0.6),
				Wedge = true,
				Speed = 18,
				Seconds = 0.7,
				Fall = true,
				Puff = C(235, 248, 255),
			},
			Ember = { -- lava ember burst: glowing sparks that rise and fade, a flash of fire light
				Count = 10,
				Colors = { C(255, 150, 40), C(255, 210, 80), C(255, 90, 30) },
				Material = Enum.Material.Neon,
				Transparency = 0,
				Size = Vector3.new(0.35, 0.35, 0.35),
				Wedge = false,
				Speed = 12,
				Seconds = 0.9,
				Rise = 7, -- studs the sparks drift up
				Light = C(255, 140, 50),
				Puff = C(70, 55, 50), -- a dark smoke puff
			},
			Forest = { -- leaf poof: leaves burst out and flutter down
				Count = 9,
				Colors = { C(95, 160, 70), C(140, 185, 75), C(205, 175, 70), C(80, 125, 55) },
				Material = Enum.Material.SmoothPlastic,
				Transparency = 0,
				Size = Vector3.new(0.7, 0.06, 0.45),
				Wedge = false,
				Speed = 9,
				Seconds = 1.3,
				Flutter = true,
				Puff = C(180, 165, 130), -- dust
			},
		} :: { [string]: any },
		PuffSize = 6,
		PuffSeconds = 0.45,
		LightRange = 18,
		LightBrightness = 4,
		LightSeconds = 0.4,
		-- Rare and up: a flat ring in the tier colour runs out along the ground.
		RingStart = 2,
		RingSize = 14, -- + RingPerRank per rank above BigRank - 1
		RingPerRank = 4,
		RingSeconds = 0.45,
	},

	-- YOUR kill: coins (gold diamonds) and XP (blue sparks) fly from the creature into the counters.
	Loot = {
		Coins = { 3, 4, 6, 8, 10, 12 }, -- by rank
		Xp = { 2, 3, 3, 4, 5, 6 },
		CoinColor = C(255, 205, 60),
		CoinRim = C(150, 100, 20),
		XpColor = C(110, 200, 255),
		Size = 16, -- pixels (phones: x0.8)
		BurstPixels = 70, -- the first hop away from the creature
		BurstSeconds = 0.18,
		FlySeconds = 0.42,
		Stagger = 0.035, -- between two pieces leaving
		MaxPieces = 60, -- never more flying pieces on screen at once
	},

	-- Several kills in a row (each within Window seconds of the last).
	Streak = {
		Window = 2.8,
		Words = { [2] = "DOUBLE KILL", [3] = "TRIPLE KILL", [4] = "QUAD KILL", [5] = "RAMPAGE!" } :: { [number]: string },
		More = "RAMPAGE x{n}", -- 6 and up
		Colors = { [2] = C(255, 230, 120), [3] = C(255, 180, 60), [4] = C(255, 120, 50), [5] = C(255, 70, 90) } :: {
			[number]: Color3,
		},
		Seconds = 1.3,
		Y = 0.26, -- screen height share of the banner centre
		YOverCard = 0.1, -- while the LEVEL UP card shows (its top is at 0.22): above it
	},

	-- Rare and up (YOUR kill): "<Name> slain!" in the tier colour, under the streak line.
	Slain = {
		Text = "{name} slain!",
		Seconds = 1.8,
		Y = 0.32,
		YOverCard = 0.16,
	},

	-- Hit reaction (every hit a PLAYER lands on a living wild creature):
	-- Knockback = the server pushes it back a little (HitReactService); bigger tiers barely move, the
	-- world boss never. Flinch = rigged zone monsters jerk back for a moment (ZoneMonsterAnimator).
	Knockback = {
		Studs = { 1.6, 1.4, 1.1, 0.7, 0.5, 0 }, -- by rank (Common .. Boss); a pack leader = one rank up
		ChargedScale = 1.8, -- charged hits push further
		FinisherScale = 2.2, -- a combo's last hit (3.12: light creatures fly back ~3.5 studs; bosses still 0)
		Seconds = 0.12, -- how long the push takes
		Cooldown = 0.3, -- per creature, so fast hits never slide it across the camp
		MaxStep = 1.5, -- studs of ground height change allowed along the push (no ledges)
		ClearRadius = 1.5, -- studs: no push when another combatant stands where it would land
	},
	Flinch = {
		Seconds = 0.22,
		HipsDegrees = -12, -- leans back (negative = backwards, like the death fall)
		SpineDegrees = -10,
		HeadDegrees = -18,
		ArmDegrees = -25,
	},

	-- After YOUR kill, server notices on the hint line (e.g. "New in your Legends Book") wait this
	-- long, so they never cover the burst (StageHud reads the KillJuice gui's HoldNoticesUntil).
	HoldNoticesSeconds = 0.9,

	-- The finishing blow's damage number: bigger, gold and with a "!" (CombatFeedback).
	KillNumberScale = 1.4,
	KillNumberColor = C(255, 225, 90),
}

return table.freeze(KillJuiceConfig)
