--!strict
-- World discovery + ambient life (Rill 2, Nir 30.11: "make the open world feel alive and worth exploring").
-- Open world only (Nir's area). Research (Kat): the top complaint about open worlds is "empty, no reason
-- to travel". Fixes used here:
--   * Landmarks you can see from far away, each a destination with something to do
--     (a waystone, a lore stone, a secret).
--   * Waystones: fast travel, unlocked by walking to each landmark once (saved).
--   * Secret chests that really pay out (one per player, saved), riskier zones pay more and give
--     that zone's own trophy. Some need a stair or ramp up, a narrow path over lava, or the night.
--     The game has no jump (Nir 30.11): every spot is reachable by walking.
--   * Supply caches beside the main paths (a small reward every few minutes, per player).
--   * Lore stones that tell the world's story; read all of them for a Warden Heart.
--   * Ambient life (client only): birds, ground birds that fly off when you come close,
--     butterflies by day, fireflies at night, aurora over the peaks, lava bursts in the wastes.
-- Server: WorldDiscoveryService (+ WorldDiscoveryProps for the big builds). Client: WorldLife (ambient)
-- and WorldDiscoveryUi (banner, lore card, waystone card). Saved as data.Discovery (made on load).
-- Axes as TownConfig: +Z north, -Z south (town gate), ground top y = 0.1. All numbers are PROPOSALS.

local C = Color3.fromRGB

export type Reward = {
	Coins: number,
	Xp: number,
	Wood: number?,
	Stone: number?,
	Trophy: string?, -- WildEliteConfig.Trophies id
	TrophyCount: number?,
}

export type Place = {
	Id: string, -- saved; never rename
	Name: string, -- player-facing
	Region: "Meadow" | "Frostfang" | "Ember",
	Center: Vector3, -- ground point of the landmark
	DiscoverRadius: number, -- walk this close once to discover it (and attune its waystone)
	Waystone: Vector3, -- ground point of its waystone
	Build: "None" | "Tower" | "Titan" | "Forge", -- which landmark WorldDiscoveryProps builds
	Yaw: number, -- degrees; the landmark's front faces -Z rotated by this
	Clear: number, -- WorldZones props (trees, rocks, crystals) inside this radius are removed
}

export type Secret = {
	Id: string, -- saved; never rename
	Name: string,
	Region: "Meadow" | "Frostfang" | "Ember",
	Position: Vector3, -- where the chest stands (not always on the ground: some are up a stair or ramp)
	Yaw: number,
	Hint: string, -- player-facing, shown on the waystone card while not found
	NightOnly: boolean?, -- the chest only shows (and opens) at night
	Frozen: boolean?, -- sealed in ice: "Break ice" (longer hold)
	-- Hidden treasures (Rill 4, 2.12): a dressed hiding spot built by TreasureProps.<Build>; the chest
	-- stands where that build says (Position = the build's ground point). Clear = trees / zone props
	-- removed in this radius first.
	Build: string?,
	Clear: number?,
	Gear: string?, -- also drops gear rolled like a kill of this monster tier (GearLootConfig.Drops)
	MapAt: Vector3?, -- world map mark when Position is set by a landmark build (Titan's palm, Forge)
	Reward: Reward,
}

export type Cache = { Id: string, Position: Vector3, Yaw: number, Region: "Meadow" | "Frostfang" | "Ember" }

export type Lore = { Id: string, Title: string, Position: Vector3, Yaw: number, Text: string }

local WorldDiscoveryConfig = {
	FolderName = "WorldDiscovery",
	CheckSeconds = 0.5,
	GroundTop = 0.1,

	-- ── rewards ─────────────────────────────────────────────────────────
	DiscoverReward = { Coins = 15, Xp = 40 } :: Reward,
	LoreReward = { Coins = 10, Xp = 20 } :: Reward, -- first read of each stone
	LoreCompleteReward = { Coins = 150, Xp = 150, Trophy = "WardenHeart", TrophyCount = 1 } :: Reward,
	-- Supply caches: per player, one open per cooldown. Riskier regions give more.
	Cache = {
		CooldownSeconds = 8 * 60,
		Coins = {
			Meadow = NumberRange.new(6, 12),
			Frostfang = NumberRange.new(12, 20),
			Ember = NumberRange.new(14, 24),
		},
		Resources = NumberRange.new(2, 4), -- wood or stone
		Xp = 10,
	},
	-- Prompts: a cheater can fire a prompt from anywhere, so the server re-checks the distance.
	PromptDistance = 9,
	ServerReachSlack = 8,
	ServerReachHeight = 7, -- studs between your feet level and the chest (no claiming a climb from below)

	-- ── waystones (fast travel) ──────────────────────────────────────────
	Waystone = {
		TravelCooldown = 6, -- seconds between two travels
		UseRange = 16, -- you must stand this close to a waystone to travel from it
		ArriveOffset = Vector3.new(0, 3.5, -7), -- in front of the destination stone
		-- Zora 2 (Asta's run 2.12: every death sent you to the town centre, 250-480 studs from the fight,
		-- often behind the shut night gate): dying outside the town wakes you at the attuned waystone
		-- nearest to where you fell (the Town Gate stone counts, so you are never behind the night gate).
		RespawnAtNearest = true,
		-- a death wakes you at the nearest stone of the region you fell in, even if you never found it
		-- (Asta 3.12). Never another region's: a Charger Ridge death woke at the Ember Wastes' forge.
		RespawnAtUnfound = true,
		RuneColor = C(120, 220, 255),
		Stone = C(118, 116, 128),
	},

	-- ── coming back after leaving (Nir 4.12) ─────────────────────────────
	-- "If you leave the game you should come back somewhere near, not start again in the town."
	-- While you are alive in the open world outside the walls, your save keeps the nearest REST POINT of
	-- your region (a waystone or a supply cache; shared/ReturnPoints). Your next join wakes you there.
	-- Never your exact spot: that could be inside a pack or a boss fight. In town, in an arena run,
	-- mid-tutorial, or after a long time away: the normal town spawn.
	Return = {
		Enabled = true,
		MaxAwayDays = 30, -- away longer than this: start in town again (a fresh look round, shops, news)
		-- spawns this soon after your data loads count as the join (the saved-class respawn is one of them)
		JoinWindowSeconds = 25,
		-- a rest point inside a camp's or a world boss's leash box (+ this margin) is never used
		ThreatMarginStuds = 5,
		CacheArriveOffset = Vector3.new(0, 3.5, -6), -- beside the supply cache (stones use Waystone.ArriveOffset)
		-- player-facing names of the supply caches as rest points (waystones use their place Name)
		CacheNames = {
			SouthRoad = "South Road",
			WestWall = "West Wall",
			EastMeadow = "East Meadow",
			NorthRoad = "North Road",
			FrostPass = "Frost Pass",
			FrostRidge = "Frost Ridge",
			AshTrail = "Ash Trail",
			CinderFlats = "Cinder Flats",
		} :: { [string]: string },
	},

	-- ── landmarks + waystones ────────────────────────────────────────────
	Places = {
		{
			Id = "TownGate",
			Name = "Town Gate",
			Region = "Meadow",
			Center = Vector3.new(-18, 0, -252),
			DiscoverRadius = 0, -- attuned from the start
			-- outside the moat of both town walls (old one and Vanessa's Carcassonne wall, gate z -198)
			Waystone = Vector3.new(-18, 0, -252),
			Build = "None",
			Yaw = 0,
			Clear = 0,
		},
		{
			Id = "WatchersTower",
			Name = "Watcher's Tower",
			Region = "Meadow",
			Center = Vector3.new(232, 0, 35), -- ~90 from the Rotting Grove and Spitter Bog camps
			DiscoverRadius = 45,
			Waystone = Vector3.new(210, 0, 22),
			Build = "Tower",
			Yaw = 0,
			Clear = 0,
		},
		{
			Id = "FrozenTitan",
			Name = "The Frozen Titan",
			Region = "Frostfang",
			Center = Vector3.new(-95, 0, 505),
			DiscoverRadius = 60,
			Waystone = Vector3.new(-62, 0, 462),
			Build = "Titan",
			Yaw = -22, -- kneels facing the gate (south-east)
			Clear = 40, -- also keeps the ice ramp's foot free
		},
		{
			Id = "AshenForge",
			Name = "The Ashen Forge",
			Region = "Ember",
			Center = Vector3.new(-440, 0, -105),
			DiscoverRadius = 55,
			Waystone = Vector3.new(-412, 0, -88),
			Build = "Forge",
			Yaw = -124, -- the furnace mouth faces the gate (north-east)
			Clear = 36,
		},
	} :: { Place },

	-- ── secret chests (one per player, saved) ────────────────────────────
	Secrets = {
		{
			Id = "WatcherStash",
			Name = "Watcher's Stash",
			Region = "Meadow",
			Position = Vector3.new(232, 21.5, 35), -- base of the chest on the tower's broken top floor: walk up the spiral stair
			Yaw = 30,
			Hint = "Something glints at the top of Watcher's Tower. The old stair still holds.",
			Reward = { Coins = 45, Xp = 60, Wood = 6, Stone = 6 },
		},
		{
			Id = "FairyRing",
			Name = "Fairy Ring",
			Region = "Meadow",
			Position = Vector3.new(150, 0.1, 60),
			Yaw = 0,
			Hint = "A ring of mushrooms in the meadow east of the town glows after dark.",
			NightOnly = true,
			Reward = { Coins = 60, Xp = 80, Trophy = "StormHorn", TrophyCount = 1 },
		},
		{
			Id = "HollowLog",
			Name = "Hollow Log",
			Region = "Meadow",
			Position = Vector3.new(-222, 0.1, -92), -- the log's open end (the chest is inside, at the far end)
			Yaw = 70,
			Hint = "A fallen giant tree lies west of the town walls.",
			Reward = { Coins = 35, Xp = 50, Wood = 10 },
		},
		{
			Id = "LakeHeart",
			Name = "Heart of the Lake",
			Region = "Frostfang",
			Position = Vector3.new(55, 0.25, 350),
			Yaw = 0,
			Hint = "Something is frozen in the middle of the Frostfang lake.",
			Frozen = true,
			Reward = { Coins = 70, Xp = 90, Trophy = "FrostShard", TrophyCount = 1 },
		},
		{
			Id = "TitanPalm",
			Name = "Titan's Palm",
			Region = "Frostfang",
			Position = Vector3.zero, -- set by the Titan build (in its open hand): walk up the ice ramp
			MapAt = Vector3.new(-95, 0, 505),
			Yaw = 0,
			Hint = "The Frozen Titan holds something in its open hand. Its ice slope leads up.",
			Reward = { Coins = 90, Xp = 120, Trophy = "FrostShard", TrophyCount = 2 },
		},
		{
			Id = "MoltenIsle",
			Name = "Molten Isle",
			Region = "Ember",
			Position = Vector3.new(-310, 1.3, 105),
			Yaw = 0,
			Hint = "A chest sits on an island ringed by lava in the south of the Wastes. One path crosses.",
			Reward = { Coins = 110, Xp = 140, Trophy = "EmberCore", TrophyCount = 2 },
		},
		{
			Id = "ForgeVault",
			Name = "Smith's Hoard",
			Region = "Ember",
			Position = Vector3.zero, -- set by the Forge build (behind the anvil)
			MapAt = Vector3.new(-440, 0, -105),
			Yaw = 0,
			Hint = "The old smiths hid their pay somewhere behind the Ashen Forge.",
			Reward = { Coins = 80, Xp = 100, Trophy = "EmberCore", TrophyCount = 1, Stone = 8 },
		},
		-- ── hidden treasures (Rill 4, 2.12): a handful per region, each in its own dressed spot ──
		-- Map "?" once the fog there is gone, a check mark once looted. Riskier = more coins + gear.
		-- Player text: compass N = -Z (the town gate side), S = +Z (Frostfang), E = +X, W = -X.
		{
			Id = "WardenShrine",
			Name = "Warden's Fallen Shrine",
			Region = "Meadow",
			Position = Vector3.new(-165, 0.1, 130),
			Yaw = 97, -- the altar faces W, toward the old road's Warden arch
			Hint = "Broken pillars stand in the woods near the Warden arch. Look under the fallen altar.",
			Build = "Shrine",
			Clear = 14,
			Gear = "Uncommon",
			Reward = { Coins = 50, Xp = 70, Stone = 6 },
		},
		{
			Id = "BramStump",
			Name = "Bram's Old Stump",
			Region = "Meadow",
			Position = Vector3.new(-160, 0.1, -200),
			Yaw = -90, -- the opening faces E, toward the town gate
			Hint = "Hunter Bram hid his first pay in a giant hollow stump west of the town gate.",
			Build = "Stump",
			Clear = 12,
			Gear = "Uncommon",
			Reward = { Coins = 40, Xp = 60, Wood = 8 },
		},
		{
			Id = "MossyFalls",
			Name = "Behind the Mossy Falls",
			Region = "Meadow",
			Position = Vector3.new(236, 0.1, 232),
			Yaw = 45, -- the falls face the town; the rocks fill the meadow's corner
			Hint = "A little waterfall pours off mossy rocks in the far corner past Brute's Hollow. Walk through it.",
			Build = "Falls",
			Clear = 16,
			Gear = "Rare",
			Reward = { Coins = 60, Xp = 80, Stone = 6 },
		},
		{
			Id = "BogBoat",
			Name = "Sunken Boat",
			Region = "Meadow",
			Position = Vector3.new(200, 0.1, -92),
			Yaw = -70,
			Hint = "A rowboat sank at the edge of the Spitter Bog. The spitters do not like visitors.",
			Build = "Bog",
			Clear = 12,
			Gear = "Rare",
			Reward = { Coins = 55, Xp = 70, Wood = 6 },
		},
		{
			Id = "FrozenFalls",
			Name = "Behind the Frozen Falls",
			Region = "Frostfang",
			Position = Vector3.new(116, 0.1, 420),
			Yaw = 90, -- the ice faces W, the cliff is behind it (E)
			Hint = "A waterfall froze solid on the east cliffs of Frostfang. There is a gap at its side.",
			Build = "IceFalls",
			Clear = 18,
			Gear = "Rare",
			Reward = { Coins = 90, Xp = 110, Trophy = "FrostShard", TrophyCount = 1 },
		},
		{
			Id = "LostClimber",
			Name = "Lost Climber's Camp",
			Region = "Frostfang",
			Position = Vector3.new(-118, 0.1, 300),
			Yaw = -60,
			Hint = "A climber never came home from the west side of Frostfang. The camp is still there.",
			Build = "Climber",
			Clear = 13,
			Gear = "Rare",
			Reward = { Coins = 75, Xp = 100, Wood = 6 },
		},
		{
			Id = "WolfHoard",
			Name = "Icehowl Hoard",
			Region = "Frostfang",
			Position = Vector3.new(-97, 0.1, 390),
			Yaw = -40, -- faces the wolves' camp
			Hint = "The Icehowl wolves drag shiny things to the edge of their camp. Bring friends.",
			Build = "Hoard",
			Clear = 11,
			Gear = "Rare",
			Reward = { Coins = 80, Xp = 100, Trophy = "FrostShard", TrophyCount = 1 },
		},
		{
			Id = "CrystalHeart",
			Name = "Crystal Heart",
			Region = "Frostfang",
			Position = Vector3.new(80, 0.1, 528),
			Yaw = 20, -- the narrow way in faces the Frozen Spire
			Hint = "Far past the Frozen Spire, ice crystals grow in a ring. One gap lets you in.",
			Build = "Geode",
			Clear = 14,
			Gear = "Epic",
			Reward = { Coins = 100, Xp = 130, Trophy = "FrostShard", TrophyCount = 2 },
		},
		{
			Id = "DragonRibs",
			Name = "Dragon's Ribcage",
			Region = "Ember",
			Position = Vector3.new(-500, 0.1, 5),
			Yaw = -90, -- the skull looks E, back toward the gate; the tail runs W toward the cliffs
			Hint = "The bones of a great dragon lie in the far west of the Wastes. Look inside its ribs.",
			Build = "Ribs",
			Clear = 30,
			Gear = "Epic",
			Reward = { Coins = 110, Xp = 140, Trophy = "EmberCore", TrophyCount = 1 },
		},
		{
			Id = "Firefall",
			Name = "Behind the Firefall",
			Region = "Ember",
			Position = Vector3.new(-524, 0.1, 100),
			Yaw = -90, -- faces E, the cliff is behind it (W)
			Hint = "Lava pours off the west cliffs of the Wastes. A ledge runs behind it.",
			Build = "Firefall",
			Clear = 18,
			Gear = "Epic",
			Reward = { Coins = 120, Xp = 150, Trophy = "EmberCore", TrophyCount = 2 },
		},
		{
			Id = "BurntCaravan",
			Name = "Burnt Caravan",
			Region = "Ember",
			Position = Vector3.new(-322, 0.1, -106),
			Yaw = 30,
			Hint = "A merchant's wagon burned beside the ash trail. Its strongbox might still be there.",
			Build = "Caravan",
			Clear = 12,
			Gear = "Rare",
			Reward = { Coins = 90, Xp = 110, Stone = 8 },
		},
		{
			Id = "CinderClutch",
			Name = "Cindermaw Clutch",
			Region = "Ember",
			Position = Vector3.new(-340, 0.1, -38),
			Yaw = 160,
			Hint = "Cindermaws keep a nest of huge eggs near the Cinder Nest. Something else is in it.",
			Build = "Clutch",
			Clear = 11,
			Gear = "Epic",
			Reward = { Coins = 100, Xp = 130, Trophy = "EmberCore", TrophyCount = 1 },
		},
	} :: { Secret },

	-- Opening a secret (client TreasureJuice, Rill 4): gold beam, coin fountain, banner. Phone-light.
	Juice = {
		Banner = "TREASURE FOUND!",
		BannerSeconds = 2.6,
		QueueMaxSeconds = 6, -- the banner waits at most this long behind the LEVEL UP card
		BeamHeight = 26,
		BeamSeconds = 1.4,
		Coins = 12, -- gold coins that spring out of the chest (anchored, tweened)
		CoinSeconds = 0.9,
		FlashRange = 22,
		LootRank = 4, -- coins / XP sparks into the counters like a kill of this rank (KillJuice)
		Gold = C(255, 200, 60),
		MaxDistance = 60, -- studs from the camera: farther opens get no effect
	},

	-- Walking near an unopened treasure (client, Rill 4): its sparkles thicken, a faint gold glow and a soft
	-- shimmer sound (AudioConfig.Creatures.TreasureNear) so explorers notice it. Cosmetic only.
	Near = {
		Range = 25, -- studs from your character to the chest
		Leave = 40, -- walk this far away and back in to chime again (no chiming on the edge)
		SoundCooldown = 3, -- spam guard only: every new entry chimes
		SparkleRate = 16, -- the lid's sparkles while you're near (5 when far)
		FarRate = 5,
		GlowBrightness = 1.2,
		GlowRange = 10,
		Tick = 0.25, -- seconds between checks
	},

	-- The Molten Isle: a ring of lava around a basalt island (burns like the Wastes' rivers).
	MoltenIsle = {
		Center = Vector3.new(-310, 0, 105),
		IslandRadius = 6,
		LavaOuterRadius = 17,
		-- No jumping in the game: one narrow basalt causeway crosses the lava (step off it and you burn).
		BridgeYaw = 0, -- degrees; 0 = the causeway runs south from the island (toward the Wastes' gate road)
		BridgeWidth = 3,
	},

	-- ── supply caches (beside the main paths; respawn per player) ────────
	Caches = {
		{ Id = "SouthRoad", Region = "Meadow", Position = Vector3.new(16, 0, -244), Yaw = 15 },
		{ Id = "WestWall", Region = "Meadow", Position = Vector3.new(-164, 0, -58), Yaw = 80 },
		{ Id = "EastMeadow", Region = "Meadow", Position = Vector3.new(140, 0, -8), Yaw = -40 },
		{ Id = "NorthRoad", Region = "Meadow", Position = Vector3.new(-14, 0, 205), Yaw = 5 },
		{ Id = "FrostPass", Region = "Frostfang", Position = Vector3.new(18, 0, 300), Yaw = 0 },
		{ Id = "FrostRidge", Region = "Frostfang", Position = Vector3.new(-12, 0, 420), Yaw = 30 },
		{ Id = "AshTrail", Region = "Ember", Position = Vector3.new(-300, 0, -24), Yaw = 90 },
		{ Id = "CinderFlats", Region = "Ember", Position = Vector3.new(-390, 0, 42), Yaw = 60 },
	} :: { Cache },

	-- ── lore stones (the world's story; read all for a Warden Heart) ─────
	Lore = {
		{
			Id = "Founding",
			Title = "The Gate Stone",
			-- Asta 3.12: 11 studs from the gate waystone, so both prompts showed on one spot (you wanted
			-- to travel and got the lore). Now ~28 studs on, by the road (clear of the hunter).
			Position = Vector3.new(-26, 0, -278),
			Yaw = 30,
			Text = "When the Wardens fell, the last of their people built a wall and swore to keep the gate open "
				.. "by day. Beyond it the forest took back the old roads, and the beasts took the forest.",
		},
		{
			Id = "Watcher",
			Title = "The Watcher's Oath",
			Position = Vector3.new(216, 0, 48),
			Yaw = -60,
			Text = "From this tower the Watchers saw the Tyrant's horns move through the trees. "
				.. "They lit the fire, the town shut its gate, and the Watchers stayed outside. "
				.. "The fire still burns. Nobody knows who keeps it.",
		},
		{
			Id = "FairyTale",
			Title = "Mossy Stone",
			Position = Vector3.new(138, 0, 48),
			Yaw = 45,
			Text = "Children say the mushroom ring dances after dark, and that those who visit it at night "
				.. "never leave empty-handed. Their parents say: stay inside after dark.",
		},
		{
			Id = "Titan",
			Title = "The Last Warden",
			Position = Vector3.new(-74, 0, 476),
			Yaw = -22,
			Text = "The greatest Warden knelt here to hold back the cold. His heart turned to ice, "
				.. "and so did he. The Gnarlhorn hunts for Warden Hearts to this day: "
				.. "it remembers what they did to its kind.",
		},
		{
			Id = "Forge",
			Title = "The Smiths' Last Fire",
			Position = Vector3.new(-404, 0, -102),
			Yaw = -124,
			Text = "Here the Wardens' blades were forged in dragon fire. When the smiths fled, the fire "
				.. "did not go out. It spread. The Cindermaws are what the forge made of itself.",
		},
		{
			Id = "Isle",
			Title = "Scorched Plaque",
			Position = Vector3.new(-288, 0, 92),
			Yaw = 120,
			Text = "Whoever crosses the fire for the isle's prize earns the smiths' respect. "
				.. "Keep to the causeway. Do not look down.",
		},
	} :: { Lore },

	Text = {
		Discovered = "Discovered: {name}",
		Attuned = "Waystone attuned",
		SecretFound = "Secret found: {name}!",
		CacheOpened = "Supply cache  +{coins} coins",
		CacheEmpty = "Empty. Come back later.",
		LoreAll = "You know the whole story!  +1 Warden Heart",
		TravelLocked = "Find that waystone first.",
		TravelFar = "Stand next to a waystone to travel.",
		RespawnAt = "You wake by the waystone: {name}.", -- names may start with "The" (Asta 3.12: "the The Frozen Titan")
		TravelBusy = "Not now.",
		WelcomeBack = "Welcome back! You pick up near {name}.",
		NightOnly = "The ring sleeps. Come back at night.",
	},

	-- ── ambient life (client, cosmetic) ──────────────────────────────────
	Life = {
		UpdateRange = 320, -- studs from the camera: flocks farther away do not move (no cost)
		PhoneScale = 0.5, -- phones get this share of birds / butterflies
		Flocks = {
			-- Circling birds. Kind: Small (meadow), Hawk (big, slow glide), Crow (dark, ember).
			{ Kind = "Small", Center = Vector3.new(-150, 34, -120), Radius = 50, Count = 6, Speed = 0.22 },
			{ Kind = "Small", Center = Vector3.new(150, 38, 150), Radius = 60, Count = 6, Speed = -0.18 },
			{ Kind = "Small", Center = Vector3.new(60, 30, -230), Radius = 36, Count = 4, Speed = 0.26 },
			{ Kind = "Hawk", Center = Vector3.new(-80, 80, 480), Radius = 60, Count = 2, Speed = 0.09 },
			{ Kind = "Hawk", Center = Vector3.new(30, 70, 380), Radius = 45, Count = 1, Speed = -0.11 },
			{ Kind = "Crow", Center = Vector3.new(-440, 60, -110), Radius = 40, Count = 5, Speed = 0.2 },
		},
		-- Birds pecking on the ground; they burst up and fly off when you come close, then come back.
		GroundBirds = {
			Positions = {
				Vector3.new(-45, 0, -262),
				Vector3.new(140, 0, -175),
				Vector3.new(-170, 0, -40),
				Vector3.new(165, 0, 10),
				Vector3.new(-40, 0, 195),
			},
			Count = 4,
			ScareRange = 16,
			ReturnSeconds = 25,
		},
		Butterflies = {
			Count = 6,
			Range = 28,
			MinStuds = 8, -- never closer to the hero than this (they used to circle the hero's head)
			LowStuds = -1.5, -- flight height relative to the hero's root: knee to chest, below the camera
			HighStuds = 1.5,
			CameraClearStuds = 12, -- never chosen this close to the camera
			SightLineClearStuds = 5, -- nor this close to the camera -> hero line
			Speed = 2.5, -- studs/s (was 4: darting blobs)
			Colors = { C(255, 210, 80), C(255, 150, 200), C(160, 210, 255), C(255, 255, 255) },
		},
		Fireflies = { Rate = 6, Range = 40, Color = C(220, 255, 120) },
		Aurora = {
			Center = Vector3.new(0, 210, 640),
			Width = 520,
			Height = 90,
			Colors = { C(90, 255, 170), C(120, 180, 255), C(200, 120, 255) },
			NightTransparency = 0.35, -- brighter: v2 test found it faint at phone size
			DayTransparency = 0.94,
		},
		LavaBursts = { EverySeconds = NumberRange.new(1.2, 3), Range = 160 },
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

deepFreeze(WorldDiscoveryConfig)
return WorldDiscoveryConfig
