--!strict
-- The main story: "The Last Warden" (Nir 30.11: the player needs one big goal). Six chapters lead
-- from the town, through the meadow camps, Frostfang Peaks and the Ember Wastes, to the Gnarlhorn.
-- It reuses what is already in the world: Hunter Rowan, the camps, the landmarks, waystones and lore
-- stones (WorldDiscoveryConfig), the world boss (WildEliteConfig). Open world only (Nir's area).
--
-- EVERYTHING ABOUT THE STORY IS IN THIS FILE: text, order, goals, rewards, level gates, places.
-- Safe to edit later. Rules that keep players' saved progress working after an edit:
--   * Every chapter and step has an Id. Progress is saved by Id, never by position, so you can
--     reorder, add or remove chapters and steps freely.
--   * Never reuse an old Id for something new. To rename an Id, add it to Renamed (old = new).
--   * A chapter a player already finished stays finished (even if you add steps to it later), and
--     its reward is never paid twice. A step you delete is simply skipped.
--   * Bump Version when you change the story a lot (it is saved with the progress, for later checks).
--   * Chapter titles must not contain "|".
--
-- Step kinds (what makes the step done; the server counts all of it):
--   "Talk"     tap the story NPC Npc (Npcs key)
--   "Reach"    walk within Radius studs of At (or of Hunter Rowan, wherever WildConfig puts him: AtHunter)
--   "Camp"     clear wild camp Camp (WildConfig.Camps Id) Goal times (default 1)
--   "Kill"     finish Goal wild creatures whose type is in Creatures; Camp = where the arrow points
--   "Discover" find landmark Place (WorldDiscoveryConfig.Places Id); done at once if already found
--   "Lore"     read lore stone Lore (WorldDiscoveryConfig.Lore Id); done at once if already read
--   "Bring"    carry Goal of Item ("Wood" / "Stone") to the story object Object and hand it in there
--   "Use"      tap the story object Object
--   "Boss"     beat the world boss (Gnarlhorn) near you; tapping Object calls it to Lair
--   "Points"   spend every hero stat point (Menu > Hero); done at once when there are none to spend
--   "Skill"    start any skill button move (Special, Charge, a class or weapon skill); the arrow
--              points at the chapter's nearest ready GrindCamp so there is something to hit
-- MinLevel on a step: the tracker shows the level goal (nearest ready GrindCamp + XP to go) until the
-- hero reaches it, like a chapter's MinLevel, so the story never sends a hero into a camp it can't beat.
-- Lines: { Who, Text }. Who = the speaker's name on the card. Player-facing text is English.
-- All numbers are PROPOSALS: tune after a phone playtest.

-- Voice: optional name of a recorded line in Config.CustomAudioIds (0 there = silent, the card still shows).
-- Near: false = voiced wherever you are (the speaker is with you); default = only within Ui.VoiceRange.
export type Line = { Who: string, Text: string, Voice: string?, Near: boolean? }

export type Reward = {
	Coins: number,
	Xp: number,
	Items: { [string]: number }?, -- ShopConfig.Items id -> count (consumables, up to MaxCarry)
	Trophies: { [string]: number }?, -- WildEliteConfig.Trophies id -> count
	Gear: string?, -- WildLooksConfig.Gear id: worn on the character for good
}

export type Step = {
	Id: string, -- saved: never rename (see Renamed) or reuse
	Kind: "Talk" | "Reach" | "Camp" | "Kill" | "Discover" | "Lore" | "Bring" | "Use" | "Boss" | "Points" | "Skill",
	MinLevel: number?, -- hero level this step waits for (see above)
	Text: string, -- the tracker line while you do it
	Goal: number?, -- Camp / Kill / Bring count (default 1)
	Npc: string?,
	At: Vector3?,
	AtHunter: boolean?, -- Reach: Hunter Rowan's spot (WildConfig.Hunter.Position), follows it if he moves
	Radius: number?,
	Camp: string?,
	Creatures: { string }?,
	Place: string?,
	Lore: string?,
	Object: string?,
	Item: string?,
	Lair: string?, -- Boss: WildEliteConfig.Boss.Lairs Name it is called to
	Say: { Line }?, -- shown when this step is done
	-- Said instead of Say when the player cleared camp `Camp` within its respawn time (WildConfig
	-- RespawnSeconds), so a line never asks for a camp the hero just cleared (playtest 3.12).
	SayIfCleared: { Camp: string, Say: { Line } }?,
	-- Done by itself (its Say still plays) once the player FINISHED the first-time tutorial (not a
	-- skip): the tutorial already took them out of town, so no walk back just to hear this.
	DoneByTutorial: boolean?,
	-- XP paid when the step is done. Go-live run 5.12: chapter 2 paid nothing until its end, so a
	-- level 4 hero ground 8 minutes at the Spitter Bog for level 5 (the Grove's MinLevel).
	Xp: number?,
}

export type Chapter = {
	Id: string, -- saved: never rename (see Renamed) or reuse
	Title: string,
	MinLevel: number, -- hero level needed to start it (the tracker says so until then)
	-- Zora 2 (2.12): while the hero is below MinLevel, the tracker and arrow point at the nearest
	-- ready camp from this list (camps the story already took you to), never a dead "reach level N".
	GrindCamps: { string }?, -- easiest first (the "too tough" tip names the first ready one)
	Intro: { Line }?, -- shown when the chapter starts
	Steps: { Step },
	Reward: Reward,
}

export type Npc = { Name: string, Position: Vector3, Yaw: number, Clothes: Color3, Lines: { string } }

export type Object = {
	Name: string, -- shown on its prompt
	Action: string, -- prompt button text
	Position: Vector3, -- ground point
	Yaw: number,
	Look: "Beacon" | "Anvil" | "Altar",
}

local C = Color3.fromRGB
local V = Vector3.new

local ELDER = "Elder Maren"
local BRAM = "Hunter Rowan" -- WildConfig.Hunter (was "Bram", the merchant's name; renamed 30.11)

local StoryConfig = {
	HunterSpeaker = BRAM, -- the speaker name whose voice comes from WildConfig.Hunter's spot
	Version = 1,
	FolderName = "Story", -- workspace folder for the story NPC and objects
	CheckSeconds = 0.5, -- how often Reach steps and the boss arrow are checked
	PromptDistance = 10,
	ServerReachSlack = 6, -- extra studs the server allows on a prompt (lag), never more
	BossCallDelay = 10, -- seconds from calling the Tyrant to it waking at the lair (a warning first)
	BossCallLines = { -- shown when you call it (the arrow turns to the lair meanwhile)
		{ Who = "The Altar", Text = "Green fire roars up. Far to the east, at the Old Stones, the ground splits." },
	} :: { Line },
	-- The Tyrant the story calls is tuned for one hero at chapter 6's level (Studio 30.11: the world-boss
	-- numbers downed a solo hero at once). The timed world boss keeps its own numbers (WildEliteConfig).
	BossCall = {
		-- Studio 30.11 (lvl 11 Warrior, 120 HP): at 0.3 / 0.55 / Blazing it died in 9 s, the fire pool
		-- alone took ~60 HP, a kill needed ~27 s. Now: ~20 s to kill, ~12 swings (each with its 0.8 s
		-- wind-up) to down you, no fire pools. Its own leap and charge (W10 phases) are what you learn.
		HealthScale = 0.22, -- x W10's 1500 for one player = 330 (world boss: 0.4); +0.3 per extra player
		DamageScale = 0.4, -- its swing, leap and charge: 10 per swing (world boss: 1)
		Affixes = {}, -- no extra powers (world boss: Storm + Blazing)
		MinionCount = 2, -- helpers at each W10 phase (its first phase is at 2/3 health)
	},
	BossCallCooldown = 30, -- per player: no spamming the call
	ChatCooldown = 2.5, -- per player: idle lines from the story NPC
	FirstCheckDelay = 4, -- seconds after a player's data loads before the story speaks (client ready)
	-- Asta 3.12: a camp clear counts for a camp step that starts within this many seconds (was the
	-- 120 s camp respawn: the tutorial's den clear expired on the walk to Rowan, so it had to be redone).
	RecentClearSeconds = 360,
	ChainDelay = 1.2, -- seconds between a step that is done at once (already found) and the next

	-- On screen (client Story). Phone-first: one slim line at the top, cards that never block play.
	Ui = {
		-- Asta's #160 run: lighting the Beacon was no moment (it already burned). The flare when your
		-- wood lights it, settling to the normal fire over SettleSeconds.
		BeaconLit = {
			FlareSize = 14,
			FlareHeat = 18,
			FlareRange = 45,
			FlareBrightness = 4,
			Sparks = 60,
			SettleSeconds = 3,
			HoldCardsSeconds = 2.5, -- story cards wait this long so the flare is seen (#165 run: the card covered it)
		},
		LineTop = 32, -- px: same row as the bounty / errand lines; the story line sits under them
		LineGap = 4,
		LineHeight = 20,
		ArrowNear = 14, -- studs: closer than this, the arrow and distance hide
		BeamHeight = 70, -- the light column over the target (hidden when close or very far)
		BeamHideNear = 24,
		BeamHideFar = 700,
		MarkerOffset = 4.8, -- "!" over the story NPC (above its body centre)
		CardY = 0.4, -- dialogue card: share of the screen height (Studio 30.11: 0.6 covered the HP bar)
		CardWidth = 440,
		-- Voiced lines: volume per speaker, set from measured loudness (Maren -16 dB, Rowan -21.5 dB RMS).
		-- A voiced card stays up at least as long as its line plus VoiceTail seconds.
		VoiceVolume = { [ELDER] = 0.6, [BRAM] = 1.1 } :: { [string]: number },
		VoiceTail = 0.5,
		VoiceRange = 60, -- studs: farther from the speaker, the card shows without the voice
		CardSecondsPerChar = 0.055, -- how long a line stays: by its length, within these bounds
		CardMinSeconds = 2.8,
		CardMaxSeconds = 7,
		BannerSeconds = 3.2, -- "Chapter 2 / The Watcher's Fire"
		DoneSeconds = 4.5, -- "Chapter 2 complete" + rewards
	},

	-- Ids that were renamed: old saved Id = new Id.
	Renamed = {} :: { [string]: string },

	Npcs = {
		Elder = {
			Name = ELDER,
			-- beside the Town Hall steps, west of the lamps and fire bowls (Studio 30.11: a bowl at
			-- -12,40 hid her at -14,44), turned a little toward the street
			Position = V(-22, 0.2, 45),
			Yaw = -15,
			Clothes = C(70, 92, 60),
			Lines = { -- when the story has nothing for you right now
				"The Wardens kept this land safe once. Now it's our turn.",
				"Strength comes from the road, hero. Help the townsfolk, and come back.",
			},
		},
	} :: { [string]: Npc },

	Objects = {
		WatcherBeacon = {
			Name = "Watcher's Beacon",
			Action = "Feed the fire",
			Position = V(186, 0, 38), -- near the Watcher's Tower waystone, past its prompt (Asta 3.12: both on one spot)
			Yaw = 30,
			Look = "Beacon",
		},
		WardenAnvil = {
			Name = "Warden's Anvil",
			Action = "Forge",
			Position = V(-404, 0, -76), -- beside the Ashen Forge waystone
			Yaw = -124,
			Look = "Anvil",
		},
		TyrantAltar = {
			Name = "Warden's Altar",
			Action = "Call the Tyrant",
			-- ~56 studs west of the Old Stones lair (-170,-150), where the Tyrant wakes: you see it come
			-- and have time to get ready (Studio 30.11: at 14 studs it downed the player at once)
			Position = V(-225, 0, -160),
			Yaw = 45,
			Look = "Altar",
		},
	} :: { [string]: Object },

	Chapters = {
		-- 1 ─────────────────────────────────────────────────────────────
		{
			Id = "Ch1",
			Title = "Beyond the Walls",
			MinLevel = 1,
			Steps = {
				{
					Id = "Ch1Elder",
					Kind = "Talk",
					Npc = "Elder",
					DoneByTutorial = true, -- Asta 5: no 300-stud walk back to town after the tutorial
					Text = "Talk to Elder Maren at the Town Hall",
					Say = {
						{
							Who = ELDER,
							Text = "So you're the new hero. Good. Our walls keep the beasts out, but they keep us in, too.",
							Voice = "lo_vo_maren_hero",
						},
						{ Who = ELDER, Text = "Find Hunter Rowan outside the gate. Nobody knows the forest better." },
					},
				},
				{
					Id = "Ch1Bram",
					Kind = "Reach",
					AtHunter = true,
					Radius = 14,
					Text = "Find Hunter Rowan outside the gate",
					Say = {
						{
							Who = BRAM,
							Text = "The Elder sent you? Then show me. Biters nest north-west of the gate.",
							Voice = "lo_vo_bram_sent",
						},
						{ Who = BRAM, Text = "Clear the den, and we'll talk." },
					},
					-- the tutorial usually cleared the den a minute ago: Ch1Den then counts it at once
					SayIfCleared = {
						Camp = "WolfDen",
						Say = {
							{
								Who = BRAM,
								Text = "The Elder sent you? Then you're the one who just cleared the Biter Den.",
							},
						},
					},
				},
				{
					Id = "Ch1Den",
					Kind = "Camp",
					Camp = "WolfDen",
					Text = "Clear the Biter Den",
				},
				{
					Id = "Ch1Back",
					Kind = "Reach",
					AtHunter = true,
					Radius = 14,
					Text = "Go back to Hunter Rowan",
					Say = {
						{ Who = BRAM, Text = "Not bad. But biters don't pack up like that on their own." },
						{
							Who = BRAM,
							Text = "Something big is pushing them out of the deep forest. Something with horns.",
							Voice = "lo_vo_bram_horns",
						},
					},
				},
			},
			Reward = { Coins = 60, Xp = 150, Items = { HealingDraught = 1 } },
		},

		-- 2 ─────────────────────────────────────────────────────────────
		{
			Id = "Ch2",
			Title = "The Watcher's Fire",
			MinLevel = 3,
			GrindCamps = { "WolfDen", "Bog" },
			Intro = {
				{
					Who = ELDER,
					Text = "Horns, Rowan said? Then the old stories are true.",
					Voice = "lo_vo_maren_horns",
				},
				{
					Who = ELDER,
					Text = "Read the Gate Stone, then go east to the Watcher's Tower. Someone still keeps its fire.",
				},
			},
			Steps = {
				{
					Id = "Ch2Gate",
					Kind = "Lore",
					Lore = "Founding",
					Xp = 30,
					Text = "Read the Gate Stone outside the gate",
				},
				{
					Id = "Ch2Tower",
					Kind = "Discover",
					Place = "WatchersTower",
					Xp = 60,
					Text = "Find the Watcher's Tower (east)",
				},
				{ Id = "Ch2Oath", Kind = "Lore", Lore = "Watcher", Xp = 30, Text = "Read the Watcher's Oath" },
				{
					Id = "Ch2Wood",
					Kind = "Bring",
					Item = "Wood",
					-- Asta's #153 run: players reach the Beacon with ~3 wood and the nearest trees were 266
					-- studs back (~50 s lost). 5 wood, and the Watcher's Copse grows beside the Tower.
					Goal = 5,
					Object = "WatcherBeacon",
					Xp = 70,
					Text = "Bring 5 wood to the Watcher's Beacon (trees by the Tower)",
					Say = {
						{
							Who = "The Beacon",
							Text = "The fire roars up. In its light you see hoofprints, bigger than a cart.",
						},
						{ Who = "The Beacon", Text = "They lead south, past the Rotting Grove." },
					},
				},
				-- Noelle new-player audit (5.12, Asta): a level 4 hero died at the Grove in ~4 s, twice, with 4
				-- unspent hero points and the skill buttons never touched. Using a skill turned the Biter
				-- Den from two deaths into the best moment of the run. Teach both before the Grove.
				{
					Id = "Ch2Points",
					Kind = "Points",
					Xp = 30,
					Text = "Get stronger: spend your hero points (Menu > Hero, tap +)",
				},
				{
					Id = "Ch2Skill",
					Kind = "Skill",
					Xp = 80,
					Text = "Hit a creature with a skill button (the small round ones)",
				},
				{
					Id = "Ch2Grove",
					Kind = "Camp",
					Camp = "Grove",
					-- Asta's runs 2.12, 3.12 and 5.12: the Grove was a wall at level 4 after three tunings.
					-- Below level 5 the tracker sends the hero to the nearest ready GrindCamp first.
					MinLevel = 5,
					Text = "Follow the tracks: clear the Rotting Grove",
				},
			},
			Reward = { Coins = 100, Xp = 250, Items = { HealingDraught = 1, HoneyBread = 1 } },
		},

		-- 3 ─────────────────────────────────────────────────────────────
		{
			Id = "Ch3",
			Title = "The Tyrant's Trail",
			MinLevel = 5,
			GrindCamps = { "WolfDen", "Bog", "Grove", "Ridge" },
			Intro = {
				{
					Who = BRAM,
					Text = "You saw the tracks too? I've been following them for a week.",
					Voice = "lo_vo_bram_tracks",
				},
				{ Who = BRAM, Text = "They pass the Hollow, cut west over the Ridge, then go south. Let's see where." },
			},
			Steps = {
				-- Asta 3.12: the Hollow first. It sits beside the Grove where chapter 2 ends; Ridge-first meant
				-- 414 m west then 423 m back (half the chapter spent walking).
				{
					Id = "Ch3Hollow",
					Kind = "Camp",
					Camp = "Hollow",
					Text = "Clear Brute's Hollow (just past the Grove)",
				},
				{
					Id = "Ch3Ridge",
					Kind = "Camp",
					Camp = "Ridge",
					Text = "Clear Charger Ridge (west)",
				},
				{
					Id = "Ch3Bones",
					Kind = "Reach",
					At = V(-40, 0, 240),
					Radius = 22,
					Text = "Follow the trail to the Bone Field (south)",
					Say = {
						{
							Who = "You",
							Text = "Bones everywhere. All of them Warden armour, cracked open at the chest.",
						},
						{
							Who = BRAM,
							Text = "It isn't eating them. It's looking for something. The tracks go up into the peaks.",
							Voice = "lo_vo_bram_peaks",
							Near = false,
						},
					},
				},
			},
			Reward = { Coins = 150, Xp = 400, Trophies = { BloodFang = 1 } },
		},

		-- 4 ─────────────────────────────────────────────────────────────
		{
			Id = "Ch4",
			Title = "The Frozen Titan",
			-- Zora 2 (2.12): 7 -> 6. A story-only hero ends Ch3 at ~1,320 XP (Lv6 = 1,128, Lv7 = 1,716):
			-- level 7 meant ~5 repeat camps right at the 20-minute mark, the first "stuck and bored" wall.
			MinLevel = 6,
			GrindCamps = { "Ridge", "Grove", "Hollow", "Bog" },
			Intro = {
				{
					Who = ELDER,
					Text = "Warden armour, cracked at the chest... It hunts Warden Hearts.",
					Voice = "lo_vo_maren_armour",
				},
				{
					Who = ELDER,
					Text = "One Warden is said to still kneel in Frostfang Peaks, south of the meadow. Find him.",
				},
			},
			Steps = {
				{
					Id = "Ch4Pack",
					Kind = "Camp",
					Camp = "Icehowl",
					Text = "Clear the Icehowl Pack (Frostfang Peaks)",
				},
				{
					Id = "Ch4Titan",
					Kind = "Discover",
					Place = "FrozenTitan",
					Text = "Find the Frozen Titan",
				},
				{
					Id = "Ch4Last",
					Kind = "Lore",
					Lore = "Titan",
					Text = "Read the Last Warden's stone",
					Say = {
						{ Who = "The Titan", Text = "...my heart... it took my heart..." },
						{
							Who = "The Titan",
							Text = "Only the forge that made us can make a flame it cannot eat. Go west. The Ashen Forge.",
						},
					},
				},
				{
					Id = "Ch4Spire",
					Kind = "Camp",
					Camp = "FrozenSpire",
					Text = "Clear the Frozen Spire before you go",
				},
			},
			Reward = { Coins = 200, Xp = 600, Trophies = { FrostShard = 2 }, Items = { HealingDraught = 1 } },
		},

		-- 5 ─────────────────────────────────────────────────────────────
		{
			Id = "Ch5",
			Title = "The Smiths' Last Fire",
			MinLevel = 9,
			GrindCamps = { "Icehowl", "FrozenSpire", "Hollow", "Grove" },
			Intro = {
				{
					Who = ELDER,
					Text = "The Ashen Forge, in the Ember Wastes, west of the meadow. Nobody comes back from there.",
				},
				{ Who = ELDER, Text = "Take stone for the anvil. And take care, hero.", Voice = "lo_vo_maren_care" },
			},
			Steps = {
				{
					Id = "Ch5Forge",
					Kind = "Discover",
					Place = "AshenForge",
					Text = "Find the Ashen Forge (Ember Wastes, west)",
				},
				{ Id = "Ch5Fire", Kind = "Lore", Lore = "Forge", Text = "Read the Smiths' Last Fire" },
				{
					Id = "Ch5Nest",
					Kind = "Camp",
					Camp = "CinderNest",
					Text = "Clear the Cinder Nest",
				},
				{
					Id = "Ch5Throne",
					Kind = "Camp",
					Camp = "MagmaThrone",
					Text = "Clear the Magma Throne",
				},
				{
					Id = "Ch5Anvil",
					Kind = "Bring",
					Item = "Stone",
					Goal = 15,
					Object = "WardenAnvil",
					Text = "Bring 15 stone to the Warden's Anvil",
					Say = {
						{ Who = "The Anvil", Text = "The anvil rings like a bell. Green fire runs over your weapon." },
						{ Who = "You", Text = "The Warden's Flame. The Tyrant will smell this from anywhere." },
					},
				},
			},
			Reward = { Coins = 250, Xp = 800, Trophies = { EmberCore = 2 }, Items = { HealingDraught = 1 } },
		},

		-- 6 ─────────────────────────────────────────────────────────────
		{
			Id = "Ch6",
			Title = "The Forest Tyrant",
			MinLevel = 11,
			GrindCamps = { "CinderNest", "MagmaThrone", "Icehowl", "FrozenSpire" },
			Intro = {
				{
					Who = ELDER,
					Text = "The Warden's Flame! Light it on the old altar west of the Old Stones. It will call the Tyrant to you.",
				},
				{ Who = BRAM, Text = "Bring friends. I'm serious.", Voice = "lo_vo_bram_friends" },
			},
			Steps = {
				{
					Id = "Ch6Tyrant",
					Kind = "Boss",
					Object = "TyrantAltar",
					Lair = "the Old Stones",
					Text = "Call the Tyrant at the altar, then beat it",
					Say = {
						{ Who = "You", Text = "The Gnarlhorn falls. Inside its chest, still glowing: a Warden Heart." },
					},
				},
				{
					Id = "Ch6Home",
					Kind = "Talk",
					Npc = "Elder",
					Text = "Bring the news to Elder Maren",
					Say = {
						{ Who = ELDER, Text = "The Tyrant is gone? Then the roads are ours again." },
						{
							Who = ELDER,
							Text = "Wear this. It belonged to the last Watcher. From today, you are a Warden of this town.",
							Voice = "lo_vo_maren_warden",
						},
					},
				},
			},
			Reward = {
				Coins = 500,
				Xp = 1500,
				Trophies = { WardenHeart = 1 },
				Items = { HealingDraught = 2 },
				Gear = "WardenMantle",
			},
		},
	} :: { Chapter },

	Text = {
		Line = "{text}", -- tracker line
		Locked = "Reach hero level {level} for the next chapter",
		LockedHint = "Next chapter at hero level {level}. Clear camps and help the townsfolk!",
		-- the tracker while waiting for a level, with the arrow on {camp} (Zora 2)
		LockedGoal = "Hero level {level} next ({xp} XP): clear {camp}",
		-- Zora 2 (Asta's run 2.12: two deaths at the Rotting Grove and nothing said "get stronger")
		TooTough = "Too tough for now? Get stronger first: clear the {camp}, then come back.",
		TooToughRange = 80, -- studs: a death this close to the step's camp counts
		-- New-player audit 5.12: the tip named a camp but the arrow stayed on the camp that killed you.
		-- Now the tracker line and arrow move to the named camp until you clear it or level up.
		TooToughGoal = "Get stronger first: clear the {camp}",
		ChapterStart = "Chapter {n}",
		ChapterDone = "Chapter {n} complete!",
		Unlock = "Story: Chapter {n}, {title}", -- line in the level-up popup
		StoryDone = "You finished the story! You are a Warden now.",
		NeedItem = "Bring {goal} {item}. You have {have}. Walk up to a tree or rock: you gather by yourself.",
		Brought = "-{goal} {item}",
		BossAwake = "The Tyrant is already awake! Follow the arrow.",
		BossCalled = "The ground shakes... the Tyrant wakes at the Old Stones in 10 seconds. Get ready!",
		BossWait = "The altar is still cooling. Try again in a moment.",
		BossBlocked = "A world boss stirs. The altar stays silent until it falls.",
		NotYet = "Not now.",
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

deepFreeze(StoryConfig)
return StoryConfig
