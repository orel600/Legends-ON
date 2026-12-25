--!strict
-- Wild lands (Nir 25.11, open world = Nir's area): creature camps in the forest ring outside the
-- town walls. Walk near a camp and its creatures appear; clear it for coins; it comes back later.
-- At night (drawbridge up) camps get extra creatures and pay more: the town is safe, outside is not.
-- Reuses the arena creature types (WaveConfig.CreatureTypes) and the same combat feel, but every camp
-- is its own leash area (a room id from FirstRoomId up): creatures never chase you out of their camp.
-- Positions are ground points (baseplate top y = 0), in the forest ring 26..120 studs beyond the moat.
-- All numbers are PROPOSALS: tune after a phone playtest.

export type Group = { Type: string, Count: number }

-- A hunter's bounty, one at a time, in order. Either clear camp `Camp` Goal times (at night only when
-- Night), or bring him Goal of a gathered item (`Gather` = "Wood" / "Stone", GatherConfig): handed in
-- (taken from your bag) when you tap him with enough.
export type Bounty = {
	Id: string, -- stable save key: never rename or reuse one (saves store it, not the position)
	Camp: string?, -- a Camps[].Id
	Gather: string?, -- a GatherConfig.Items key
	Goal: number,
	Night: boolean?,
	Coins: number,
	Gear: string?, -- a WildLooksConfig.Gear id, worn from then on (WildGearService)
	Text: string, -- player-facing
}

export type Camp = {
	Id: string,
	Name: string, -- player-facing (banner + compass label)
	Position: Vector3,
	Groups: { Group },
	NightExtra: Group?, -- added on top at night
	HealthScale: number, -- x the creature type's MaxHealth
	DamageScale: number?, -- x the damage its creatures deal (default 1)
	GentleUntilStep: string?, -- story step Id: until a waking player has done it, no night extra / leader / elite
	GentleGroups: { Group }?, -- a gentle wake spawns these instead of Groups (a smaller first pack)
	GentleDamageScale: number?, -- a gentle wake uses this DamageScale instead (default: DamageScale)
	ClearCoins: number, -- paid to every player near the camp when its last creature falls
	Color: Color3, -- the camp's banner
}

local C = Color3.fromRGB

local WildConfig = {
	FolderName = "WildLands",
	RunId = -1, -- creatures of the wild never belong to an arena run (CreatureService skips them in counts)
	Wave = 0,
	FirstRoomId = 100, -- camp i uses leash room FirstRoomId + i (ArenaService.setRegion)

	TickSeconds = 1,
	CampHalfSize = 42, -- leash box half width: leave it and the camp's creatures stop chasing you
	-- ...unless you hurt one from outside: it answers its attacker for ProvokeSeconds while they stand
	-- within ProvokeReach of its spawn (archers and mages can't farm a camp risk-free from the edge).
	ProvokeSeconds = 8,
	ProvokeReach = 90,
	CampHeight = 40,
	ActivateRange = 90, -- a player this close (and alive) wakes a camp
	SleepSeconds = 30, -- a woken camp with nobody near for this long puts its creatures away
	RespawnSeconds = 120, -- a cleared camp comes back after this
	SpawnRadius = 9, -- creatures stand on a ring this wide around the campfire
	KillCoins = 2, -- per creature you finish
	NightCoinScale = 2, -- kill and clear coins at night
	-- Shared kill credit (Vera 2.12, multiplayer audit): everyone who did real damage to a wild
	-- creature gets the kill (coins, XP, gear roll, quest/story/errand counts), not only the last hit.
	KillCredit = {
		MinShare = 0.1, -- dealt at least this share of the creature's max health
		BossMinShare = 0.03, -- for Gnarlhorn-style bosses (long fights, many hitters)
		WindowSeconds = 30, -- and hit it within this many seconds of its death
		Range = 150, -- and stands this close (studs) when it dies
	},

	Camps = {
		{
			Id = "WolfDen",
			Name = "Biter Den",
			Position = Vector3.new(-110, 0, -240), -- > 90 from the gate, bell and Hunter (Carcassonne wall, 30.11)
			Groups = { { Type = "W1", Count = 4 } },
			NightExtra = { Type = "W1", Count = 2 },
			HealthScale = 1,
			-- New-player recheck 2 (5.12): roaming Epic elites and Rare/Epic leaders joined the camps
			-- chapter 2 sends a level 4-5 hero to (x1.4 damage, no camp scale). Plain packs until the
			-- hero has cleared the Rotting Grove once.
			GentleUntilStep = "Ch2Grove",
			-- recheck 3 (5.12): the level line and the death tip send a level 4-5 hero back here, and its
			-- biters hit at full strength (9.7 each; Bog 4.7-7.2, Grove 5.4). Softer until then.
			GentleDamageScale = 0.6,
			ClearCoins = 10,
			Color = C(150, 60, 50),
		},
		{
			Id = "Bog",
			Name = "Spitter Bog",
			Position = Vector3.new(178, 0, -60),
			-- New-player recheck 5.12 (Asta, Lv 4, 130 HP): four deaths here. Two spitters shoot from
			-- 15-20 m and back off as a sword hero walks in, while the biters bite. Now the camp chapter 2
			-- sends a level 4 hero to (the step before the Grove): one spitter, softer hits.
			Groups = { { Type = "W2", Count = 1 }, { Type = "W1", Count = 2 } },
			NightExtra = { Type = "W2", Count = 1 },
			HealthScale = 1,
			DamageScale = 0.6,
			GentleUntilStep = "Ch2Grove", -- recheck 2: no night extra, leader or elite before then
			-- go-live run 5.12: the Bogspitter still hit a level 4 hero for 7.1 every 2.1 s from range
			GentleDamageScale = 0.4,
			ClearCoins = 15,
			Color = C(90, 140, 60),
		},
		{
			Id = "Ridge",
			Name = "Charger Ridge",
			-- > ActivateRange from the Ember Wastes gate (-268, 0, 0), so walking out of it doesn't wake
			-- four chargers on you (was (-180, 0, 10), 88 studs: audit 30.11).
			Position = Vector3.new(-170, 0, 30),
			Groups = { { Type = "W3", Count = 2 }, { Type = "W1", Count = 2 } },
			NightExtra = { Type = "W3", Count = 1 },
			HealthScale = 1,
			ClearCoins = 20,
			Color = C(170, 110, 40),
		},
		{
			Id = "Grove",
			Name = "Rotting Grove",
			Position = Vector3.new(215, 0, 125), -- > 90 from the town, Frostfang gate and errands (Carcassonne wall, 30.11)
			-- Playtest 3.12 (v136): still dead in 6-8 s at level 4. Cause: the pack leader (a second,
			-- bigger splitter) never got the camp's DamageScale, so it hit at full strength. Fixed in
			-- WildPackService; one spitter instead of two (spit always lands, from 40 studs).
			Groups = { { Type = "W5", Count = 1 }, { Type = "W2", Count = 1 } },
			NightExtra = { Type = "W5", Count = 1 },
			HealthScale = 0.85, -- Asta 3.12: 0.7 cleared in ~6 s at level 5 (too easy); Zora 2 (Asta's run 2.12): chapter 2's first real camp was a wall at level 4
			-- recheck 5.12 (Asta): still dead in ~15 s at level 5 with skills; 0.5 -> 0.4 (~6-10 HP/s)
			DamageScale = 0.4, -- whole pack, leader and split halves too
			-- recheck 2 (5.12): an Epic Vampiric elite (229 HP, x1.4) sat beside an Epic leader. The first
			-- clear (the story's) is a plain pack; leaders, elites and the night extra come after.
			GentleUntilStep = "Ch2Grove",
			ClearCoins = 25,
			Color = C(120, 70, 140),
		},
		{
			Id = "Hollow",
			Name = "Brute's Hollow",
			Position = Vector3.new(200, 0, 205),
			Groups = { { Type = "W9", Count = 1 }, { Type = "W1", Count = 2 } },
			NightExtra = { Type = "W3", Count = 1 },
			-- Asta 3.12 (#153 run): first step of Ch3 now, and never cleared in 5 tries: 2-3 brutes (180 /
			-- 288 / 540 HP with leader + elite) vs ~14 DPS. 0.45, and gentle until the story step is done.
			HealthScale = 0.45,
			GentleUntilStep = "Ch3Hollow",
			-- Asta 3.12: two brutes (leader + member) took a level-6 hero from full HP to dead in 10 s, after
			-- 7-11 s camps. Now chapter 3's first step, so it hits softer: a hard fight, not a wall.
			DamageScale = 0.55,
			ClearCoins = 60,
			Color = C(60, 60, 70),
		},
		-- World zones (WorldZonesConfig, Nir 29.11): tougher camps past the meadow. Appended so the
		-- forest camps keep their leash rooms (FirstRoomId + index).
		{
			Id = "Icehowl",
			Name = "Icehowl Pack",
			Position = Vector3.new(-70, 0, 360), -- Frostfang Peaks
			Groups = { { Type = "W6", Count = 2 }, { Type = "W1", Count = 3 } },
			NightExtra = { Type = "W1", Count = 2 },
			-- Asta's fresh run 3.12: chapter 4's first fight was a wall (two armored Rimeclaws, normal hits
			-- did 2-3). Until Ch4Pack is done: one Rimeclaw, no leader, elite or night extra.
			GentleUntilStep = "Ch4Pack",
			GentleGroups = { { Type = "W6", Count = 1 }, { Type = "W1", Count = 3 } },
			HealthScale = 1.1,
			ClearCoins = 45,
			Color = C(140, 190, 230),
		},
		{
			Id = "FrozenSpire",
			Name = "Frozen Spire",
			Position = Vector3.new(60, 0, 480), -- Frostfang Peaks, far end
			Groups = { { Type = "W7", Count = 2 }, { Type = "W4", Count = 2 } },
			NightExtra = { Type = "W4", Count = 1 },
			HealthScale = 1.2,
			ClearCoins = 70,
			Color = C(90, 150, 220),
		},
		{
			Id = "CinderNest",
			Name = "Cinder Nest",
			Position = Vector3.new(-350, 0, -70), -- Ember Wastes
			-- 1.12: an armored W6 (wears Cindermaw) replaces the two flyers, so the camp has a real monster
			Groups = { { Type = "W6", Count = 1 }, { Type = "W2", Count = 2 } },
			NightExtra = { Type = "W2", Count = 1 },
			HealthScale = 1.2,
			ClearCoins = 55,
			Color = C(230, 110, 40),
		},
		{
			Id = "MagmaThrone",
			Name = "Magma Throne",
			Position = Vector3.new(-480, 0, 60), -- Ember Wastes, far end
			Groups = { { Type = "W9", Count = 1 }, { Type = "W8", Count = 1 }, { Type = "W6", Count = 1 } },
			NightExtra = { Type = "W3", Count = 1 },
			HealthScale = 0.8,
			ClearCoins = 100,
			Color = C(180, 40, 30),
		},
	} :: { Camp },

	-- The hunter: a townsperson by the road outside the gate who hands out camp bounties, one at a
	-- time and in order (progress saved as WildBounty = { Index, Progress, Accepted }).
	Hunter = {
		Name = "Hunter Rowan", -- was "Bram", the same name as the town merchant (audit 30.11)
		-- east of the road past the bridge, > 90 studs from Biter Den so visiting him never wakes it (Asta 25.11)
		Position = Vector3.new(34, 0, -248), -- moved out with the gate (Carcassonne wall, 30.11)
		Yaw = -90, -- faces the road (-X)
		Lines = {
			"The woods are crawling with them. I pay for every camp you clear.",
			"At night they come out in numbers. More danger, more coin.",
			"I need wood and stone for traps and stakes. The grove and the quarry are east of the road.",
		},
		PromptDistance = 10,
	},
	Bounties = {
		{ Id = "Den", Camp = "WolfDen", Goal = 1, Coins = 25, Gear = "FangNecklace", Text = "Clear the Biter Den" },
		-- Nir 25.11: gathering bounties. Progress = what you carry (spending at the forge lowers it).
		{ Id = "Wood20", Gather = "Wood", Goal = 20, Coins = 20, Text = "Carry 20 wood to the hunter" },
		{ Id = "Bog", Camp = "Bog", Goal = 1, Coins = 35, Text = "Clear the Spitter Bog" },
		{ Id = "Stone20", Gather = "Stone", Goal = 20, Coins = 30, Text = "Carry 20 stone to the hunter" },
		{
			Id = "Ridge",
			Camp = "Ridge",
			Goal = 2,
			Coins = 50,
			Gear = "TuskPauldrons",
			Text = "Clear Charger Ridge twice",
		},
		{ Id = "Wood40", Gather = "Wood", Goal = 40, Coins = 45, Text = "Carry 40 wood to the hunter" },
		{ Id = "Grove", Camp = "Grove", Goal = 1, Coins = 50, Text = "Clear the Rotting Grove" },
		{
			Id = "DenNight",
			Camp = "WolfDen",
			Goal = 1,
			Night = true,
			Coins = 60,
			Gear = "NightCape",
			Text = "Clear the Biter Den at night",
		},
		{
			Id = "Hollow",
			Camp = "Hollow",
			Goal = 1,
			Coins = 120,
			Gear = "BruteCrown",
			Text = "Defeat the brute in Brute's Hollow",
		},
		-- World zones (29.11), after the forest bounties.
		{ Id = "Icehowl", Camp = "Icehowl", Goal = 1, Coins = 70, Text = "Clear the Icehowl Pack (Frostfang Peaks)" },
		{
			Id = "Magma",
			Camp = "MagmaThrone",
			Goal = 1,
			Coins = 130,
			Text = "Topple the Magma Throne (Ember Wastes)",
		},
	} :: { Bounty },
	-- Saves from before bounty Ids stored only a position in this old list (no gather bounties):
	-- WildBountyService maps such a save's Index to its Id once, on load. Never change this list.
	LegacyBountyOrder = { "Den", "Bog", "Ridge", "Grove", "DenNight", "Hollow" },

	-- Extra hit feel for wild creatures only (client WildFeel; the arena's feel is unchanged).
	Feel = {
		KickDegrees = 0.8, -- your camera nods this much when YOUR hit lands on a wild creature
		KickSeconds = 0.09,
		KillKickDegrees = 2,
		-- The death burst and coins moved to KillJuiceConfig (Magna 7).
	},

	Text = {
		BountyNew = "New bounty: {text}  (reward {coins} coins)",
		BountyProgress = "Bounty: {text}  {progress}/{goal}",
		BountyReady = "Bounty done! Return to the hunter by the road.",
		BountyGatherReady = "You have the {item}! Bring it to the hunter by the road.",
		BountyPaid = "Bounty paid: +{coins} coins",
		-- Asta 3.12: "New gear" sent players to the Gear bag, where bounty trophies are not (they are
		-- always worn, no stats; the Legends Book lists them)
		GearEarned = "Trophy: {gear}", -- #160 run: the long line ran to 3 big lines over the hero on a phone
		BountyAllDone = "You cleared every bounty. The hunter tips his hat to you",
		-- "2 min" = RespawnSeconds: keep them in step.
		Cleared = "{name} cleared!  +{coins} coins. Back in 2 min", -- one short line on a phone (#153 run)
		ClearedNight = "{name} cleared at night!  +{coins} coins  (creatures return in 2 min)",
		Entered = "{name}", -- shown once when you walk into a camp's area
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

deepFreeze(WildConfig)
return WildConfig
