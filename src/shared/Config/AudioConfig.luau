--!strict
-- Music per zone and UI sounds (Gauche, client only). Ids are free Roblox-licensed library audio
-- (DistrokidOfficial / APMOfficial / ProSoundEffects / Roblox), found in the Creator Store 24.11.
-- Each entry lists CANDIDATE ids: the first that loads is used; none = silent (never an error).
-- Placeholder picks: audition in Studio and swap freely.
-- Custom = our own CreativeClaw sound (a Config.CustomAudioIds name, Zora 3). It is tried FIRST once
-- its id is filled in; until then (id 0) the library Ids play exactly as before. CustomVolume is
-- its own volume (measured per file, sounds-manifest.md); LoopEnd (seconds) = where our music file
-- stops being music: MusicDirector starts a fresh copy LoopOverlap seconds before it and crossfades.

export type Track = {
	Ids: { number },
	Volume: number,
	Custom: string?,
	CustomVolume: number?,
	LoopEnd: number?, -- our music only
	Start: number?, -- our one-shots only: skip this many seconds of silence at the start
	Range: number?, -- 3D one-shots (Creatures): heard up to this many studs
	Instant: boolean?, -- UI taps: one Sound kept in the tree and replayed (a fresh clone starts 180-280 ms late)
}

local AudioConfig = {
	MusicVolume = 0.35, -- the "Music" SoundGroup
	UiVolume = 0.6, -- the "UiSFX" SoundGroup
	CrossfadeSeconds = 2.5,
	LoopOverlap = 3, -- seconds two copies of one of our music files overlap at its LoopEnd
	AmbienceVolume = 1, -- the "Ambience" SoundGroup (zone beds; not muted with the music)
	MuteKey = Enum.KeyCode.N, -- toggles the music on/off (UI sounds stay); M is the world map (Asta 6)
	-- Between waves the fight track keeps playing, a bit quieter.
	PauseVolumeScale = 0.6,

	-- Zone -> track. Out of a run: the player's "Zone" attribute (Finral's town: "Town" inside the
	-- walls, "Meadow" outside); Town turns TownNight at night (Shared.TownClock, when present).
	-- In a run: Stage1 / Stage2, and Boss while a Boss-role creature lives.
	Music = {
		Town = {
			Ids = { 121655004195658, 105576319104998, 128687420936677 }, -- Peaceful Kingdom
			Volume = 0.8,
			Custom = "lo_mus_town",
			CustomVolume = 0.35,
			LoopEnd = 60, -- no clean loop point in this file: the crossfade hides it
		},
		TownNight = {
			Ids = { 136852274854349, 116720741626448 }, -- Medieval Twilight
			Volume = 0.7,
			Custom = "lo_mus_town_night",
			CustomVolume = 0.35,
			LoopEnd = 87.25,
		},
		Meadow = {
			Ids = { 99458479340541, 73373485844370 }, -- Leaves on the Old Bridge
			Volume = 0.7,
			Custom = "lo_mus_meadow",
			CustomVolume = 0.35,
			LoopEnd = 76.25,
		},
		-- Open world outside the walls (Orel's tracks, Nir 4.12): Forest near the forest camps (and
		-- everywhere outside at night), Road on the roads and open meadow. Until our ids are in,
		-- both fall back to the Meadow track (empty Ids = no library fallback of their own).
		-- Measured 4.12 (both files -14.3 dB mean, ~1 dB hotter than our others): each ends in a fade-out, so
		-- LoopEnd sits where the fade starts and the next copy crossfades in over it.
		Forest = { Ids = {}, Volume = 0.33, Custom = "lo_mus_forest", CustomVolume = 0.33, LoopEnd = 54 }, -- 58.98 s, fades from ~52
		Road = { Ids = {}, Volume = 0.33, Custom = "lo_mus_road", CustomVolume = 0.33, LoopEnd = 58 }, -- 61.05 s, fades from ~56
		-- World zones (Sekke): silent until our files are uploaded, then the Meadow track stops
		-- standing in for them.
		Frostfang = { Ids = {}, Volume = 0.35, Custom = "lo_mus_frost", CustomVolume = 0.35, LoopEnd = 64 },
		Ember = { Ids = {}, Volume = 0.35, Custom = "lo_mus_ember", CustomVolume = 0.35, LoopEnd = 66 },
		-- Combat music (Orel 3.12): our own tracks first, the library ids stay as the fallback.
		Stage1 = { -- war drums: the main fight track
			Ids = { 139247281102583, 1837301451, 78682881927243 }, -- Battle (library fallback)
			Volume = 0.7,
			Custom = "lo_mus_war_drums",
			CustomVolume = 0.35,
			LoopEnd = 61.727, -- the file's measured length
		},
		Stage2 = {
			Ids = { 136767646038064, 114620767725107, 73256241787367 }, -- Chaos Engine (library fallback)
			Volume = 0.7,
			Custom = "lo_mus_stage2",
			CustomVolume = 0.35,
			LoopEnd = 66.821, -- the file's measured length
		},
		Stage3 = { -- the spare track
			Ids = { 136767646038064, 114620767725107, 73256241787367 }, -- as Stage2 until ours loads
			Volume = 0.7,
			Custom = "lo_mus_spare",
			CustomVolume = 0.35,
			LoopEnd = 66.821, -- the file's measured length
		},
		Boss = {
			Ids = { 128007000574959, 132347366936691, 139997523791273 }, -- Epic Boss Battle
			Volume = 0.85,
			Custom = "lo_mus_boss",
			CustomVolume = 0.4,
			LoopEnd = 63.739, -- the file's measured length
		},
	} :: { [string]: Track },
	-- Open-world music (MusicDirector, Nir 4.12). Distances in studs, on the ground (x/z).
	OpenWorld = {
		ForestEnter = 90, -- this close to a forest camp's fire: Forest (= WildConfig.ActivateRange, the pack wakes)
		ForestLeave = 120, -- ...and it stays Forest until you are this far (no flip-flop on the edge)
		NightForest = true, -- at night the whole meadow is monster land: Forest everywhere outside the walls
		MinSwitchSeconds = 8, -- Forest <-> Road switch at most this often
		FadeSeconds = 4, -- crossfade between open-world tracks (slower than the 2.5 s default: a mood change)
		-- An open-world boss (world boss or Gnarlhorn, attribute WildBoss) this close and in a fight: the Boss track.
		BossEnter = 110,
		BossLeave = 150,
		FightSeconds = 20, -- ...and it lost health within this many seconds (nobody hitting it: the zone's music returns)
	},
	-- Stage number (ReplicatedStorage Stage_Number) -> zone; anything else = Stage1.
	StageZones = { [1] = "Stage1", [2] = "Stage2", [3] = "Stage3" } :: { [number]: string },

	-- One-shots. Stings duck the music while they play.
	Stings = {
		Victory = { Ids = { 1836473422, 1836473398 }, Volume = 0.9 }, -- Victory Fanfare Sting
		Defeat = { Ids = { 9042992801, 9048278630 }, Volume = 0.8 }, -- Are You Sad? (sting)
		ZoneFrostfang = { Ids = {}, Volume = 0.7, Custom = "lo_zone_frost", CustomVolume = 0.7 },
		ZoneEmber = { Ids = {}, Volume = 0.7, Custom = "lo_zone_ember", CustomVolume = 0.7 },
		BossAppear = { Ids = {}, Volume = 0.6, Custom = "lo_boss_horn", CustomVolume = 0.6 }, -- world boss wakes
	} :: { [string]: Track },
	-- Entering one of these zones (player "Zone" attribute) plays its sting once.
	ZoneStings = { Frostfang = "ZoneFrostfang", Ember = "ZoneEmber" } :: { [string]: string },

	-- Looped zone beds under the music (the town has its own, TownConfig.Sounds). Not in a run.
	-- Volumes measured 30.11: our music plays at about -33 dB (file RMS -15 x 0.35 x group 0.35);
	-- each bed is set to about -42 dB, ~9 dB under it. Volume = 10^((-42 - file RMS dB) / 20).
	Ambience = {
		Meadow = { Ids = {}, Volume = 1.15, Custom = "lo_amb_meadow", CustomVolume = 1.15 },
		Frostfang = { Ids = {}, Volume = 0.14, Custom = "lo_amb_frost_wind", CustomVolume = 0.14 },
		Ember = { Ids = {}, Volume = 0.08, Custom = "lo_amb_lava", CustomVolume = 0.08 }, -- bass rumble, weak on phones: ~3 dB hotter
	} :: { [string]: Track },

	-- 3D one-shots on the wild lands' special monsters (client WildSounds). Range in studs.
	Creatures = {
		BossRoar = { Ids = {}, Volume = 0.5, Custom = "lo_boss_roar", CustomVolume = 0.5, Range = 220 },
		BossSlam = { Ids = {}, Volume = 0.6, Custom = "lo_boss_slam", CustomVolume = 0.6, Range = 180 },
		-- the slam file is bass only (silent on phones): this crack is layered on top
		SlamCrack = {
			Ids = {},
			Volume = 0.6,
			Custom = "lo_rock_burst",
			CustomVolume = 0.6,
			Range = 180,
		},
		EliteSpawn = { Ids = {}, Volume = 0.4, Custom = "lo_elite_spawn", CustomVolume = 0.4, Range = 150 },
		EliteDeath = {
			Ids = {},
			Volume = 0.5,
			Custom = "lo_elite_death",
			CustomVolume = 0.5,
			Start = 0.5, -- the thud lands at 0.57 s
			Range = 150,
		},
		Trophy = { Ids = {}, Volume = 0.7, Custom = "lo_trophy", CustomVolume = 0.7, Range = 120 },
		-- Hidden treasure near (Rill 4): a soft gold shimmer when you walk within Near.Range of an unopened one.
		TreasureNear = { Ids = {}, Volume = 1.2, Custom = "lo_golden", CustomVolume = 1.2, Range = 40 },
		-- KillJuice (Magna 7): YOUR wild kill. Pop = every kill, Big = Rare and up (elites / boss keep their own).
		-- Our own kill files (Magna 7) once uploaded; until then Ids = our lo_crit / lo_rock_burst.
		-- lo_kill_pop measured ~6 dB over the killing hit (Asta 3, 5.12): -3 dB, still the loudest beat of a kill.
		KillPop = { Ids = { 97210482521098 }, Volume = 0.55, Custom = "lo_kill_pop", CustomVolume = 0.32, Range = 90 },
		KillBig = { Ids = { 124598123483910 }, Volume = 0.6, Custom = "lo_kill_big", CustomVolume = 0.6, Range = 120 },
	} :: { [string]: Track },
	-- Boss death = no file of its own (the generated one was distorted): slam + crack now, trophy after.
	BossDeathTrophyDelay = 0.8,
	TrophyCooldown = 1, -- seconds: loot gems dropping together chime once
	StingDuckVolume = 0.15, -- music scale while a sting plays

	Ui = {
		Coins = { Ids = { 9116394545, 9116394876 }, Volume = 0.5, Custom = "lo_coins", CustomVolume = 0.6 },
		-- Magna 7: the kill coins landing in the counter (falls back to the coin sound until uploaded).
		CoinPickup = {
			Ids = { 75307311522641, 9116394545 },
			Volume = 0.5,
			Custom = "lo_coin_pickup",
			CustomVolume = 0.55,
		},
		ForgeUp = { Ids = { 9113445305, 9113447467 }, Volume = 0.8 }, -- anvil hit
		LevelUp = { Ids = { 1839901345 }, Volume = 0.6, Custom = "lo_levelup", CustomVolume = 0.7 }, -- Powered Up Chimes
		QuestDone = { Ids = { 1839901345 }, Volume = 0.6, Custom = "lo_quest_done", CustomVolume = 0.7 },
		Unlock = { Ids = {}, Volume = 0.8, Custom = "lo_unlock", CustomVolume = 0.8 }, -- level-up card lists an unlock
		Whoosh = { Ids = { 15675024286, 15675028888 }, Volume = 0.4 }, -- panels opening
		Wave = { Ids = { 9119751240, 9119750762 }, Volume = 0.6 }, -- sword whip at wave start
		-- Button feel (4.12): our own sounds, silent until uploaded (CustomAudioIds 0 / missing).
		Tap = { Ids = {}, Volume = 0.5, Custom = "lo_ui_tap", CustomVolume = 0.5, Instant = true }, -- any button pressed
		Close = { Ids = {}, Volume = 0.45, Custom = "lo_ui_close", CustomVolume = 0.45, Instant = true }, -- a menu closing
		Refuse = { Ids = {}, Volume = 0.5, Custom = "lo_ui_refuse", CustomVolume = 0.32, Instant = true }, -- an Off button tapped
	} :: { [string]: Track },
	UiCooldown = 0.12, -- seconds between two plays of the same UI sound
	VoiceLoadSeconds = 4, -- a story voice line that has not loaded by then is skipped (the card still shows)
}

return AudioConfig
