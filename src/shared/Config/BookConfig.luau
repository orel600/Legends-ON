--!strict
-- The Legends Book (thread "Charmy 2", Nir 30.11): a collection that fills as a player defeats each
-- kind of open-world creature, visits places and finds gear and trophies. A full page gives a title
-- (same Titles / Title save as the town shop) and coins; every page full gives the master title.
-- Saved as data.Collection = { Found = { [entryId] = count }, Done = { [pageId] = true } }
-- (made on load if missing, no schema bump). Numbers are PROPOSALS: tune after playtests.
--
-- How an entry is found (Kind):
--   "Creature": a wild camp creature dies. Its key is the zone-monster id when the camp maps it to a
--               3D monster (ZoneMonsterConfig.Camps), else its creature type (W1..W10). Keys lists
--               every key that counts, so a camp that later gets a 3D model still fills the same entry.
--   "Elite":    an elite with this affix dies (WildEliteService.onEliteKilled). Key "Boss" = Gnarlhorn.
--   "Zone":     the player's Zone attribute is one of Keys ("Town", "Meadow", world zone ids).
--   "Camp":     the player stands within CampVisitRadius of a WildConfig camp (Keys = camp ids).
--   "Gear":     owned Armory gear (data.Gear.Owned) or bounty gear (data.WildGear).
--   "Loot":     a piece of gear found on a monster (loot items in data.Gear.Owned); Keys = its tier.
--   "Trophy":   a trophy was ever held (data.WildTrophies).
--   "Secret":   a secret chest / hidden treasure was opened (data.Discovery.Secrets; Rill 4).

export type Entry = {
	Id: string,
	Name: string, -- player-facing
	Kind: string, -- see above
	Keys: { string },
	Hint: string, -- shown while not found yet
}

export type Page = {
	Id: string,
	Name: string,
	Title: string, -- title id (Titles below) granted when every entry is found
	Coins: number,
	Entries: { Entry },
}

local function e(id: string, name: string, kind: string, keys: { string }, hint: string): Entry
	return { Id = id, Name = name, Kind = kind, Keys = keys, Hint = hint }
end

local BookConfig = {
	PollSeconds = 2, -- how often places, gear and trophies are checked
	CampVisitRadius = 40, -- studs from a camp's centre that count as visiting it
	ShareRadius = 80, -- players this close to a creature when it dies also get it in their book
	Attribute = "BookFound", -- player attribute "id=count;id=count" (client book reads it)
	DoneAttribute = "BookDone", -- player attribute "pageId;pageId"
	MasterTitle = "BookMaster", -- given when every page is full
	MasterCoins = 500,

	Text = {
		NewEntry = "New in your Legends Book: {name}!",
		PageDone = 'Book page "{page}" complete! Title "{title}" + {coins} coins',
		MasterDone = 'Every page complete! Title "{title}" + {coins} coins',
		TitleOn = "Title on: {title}",
		TitleOff = "Title off",
	},

	-- Titles the book gives (shown after the name, like the shop's titles).
	Titles = {
		BookForest = { Text = "the Forest Hunter" },
		BookBeasts = { Text = "the Beastbreaker" },
		BookLegends = { Text = "the Tyrant Slayer" },
		BookPlaces = { Text = "the Wayfarer" },
		BookGear = { Text = "the Armsmaster" },
		BookLoot = { Text = "the Gear Seeker" },
		BookTrophies = { Text = "the Trophy Hunter" },
		BookTreasures = { Text = "the Treasure Seeker" },
		BookMaster = { Text = "Keeper of Legends" },
	} :: { [string]: { Text: string } },

	Pages = {
		{
			Id = "Forest",
			Name = "Forest Creatures",
			Title = "BookForest",
			Coins = 100,
			Entries = {
				e("Thornfang", "Thornfang", "Creature", { "W1" }, "Prowls the Biter Den"),
				e("Bogspitter", "Bogspitter", "Creature", { "Bogspitter", "W2" }, "Spits from the Spitter Bog"),
				e(
					"ThornhideCharger",
					"Thornhide Charger",
					"Creature",
					{ "ThornhideCharger", "W3" },
					"Charges on Charger Ridge"
				),
				e("RotCrawler", "Rot Crawler", "Creature", { "W5" }, "Crawls in the Rotting Grove"),
				e("MossbackBrute", "Mossback Brute", "Creature", { "MossbackBrute", "W9" }, "Rules Brute's Hollow"),
			},
		},
		{
			Id = "Beasts",
			Name = "Ice and Fire Beasts",
			Title = "BookBeasts",
			Coins = 150,
			Entries = {
				e("Rimeclaw", "Rimeclaw", "Creature", { "Rimeclaw" }, "Hunts in Frostfang Peaks"),
				e("Swooper", "Swooper", "Creature", { "W4" }, "Dives at the Frozen Spire"),
				e("Cindermaw", "Cindermaw", "Creature", { "Cindermaw" }, "Burns in the Ember Wastes"),
				e("Warder", "Warder", "Creature", { "Warder", "W8" }, "Guards the Magma Throne"),
			},
		},
		{
			Id = "Legends",
			Name = "Legends",
			Title = "BookLegends",
			Coins = 200,
			Entries = {
				e("Gnarlhorn", "Gnarlhorn", "Elite", { "Boss" }, "The Forest Tyrant wakes now and then"),
				e("EliteBlazing", "Blazing elite", "Elite", { "Blazing" }, "A camp beast wreathed in fire"),
				e("EliteFrost", "Frost elite", "Elite", { "Frost" }, "A camp beast wrapped in ice"),
				e("EliteVampiric", "Bloodthirsty elite", "Elite", { "Vampiric" }, "A camp beast that drinks life"),
				e("EliteStorm", "Stormcaller elite", "Elite", { "Storm" }, "A camp beast that calls lightning"),
			},
		},
		{
			Id = "Places",
			Name = "Places",
			Title = "BookPlaces",
			Coins = 100,
			Entries = {
				e("Town", "The Town", "Zone", { "Town" }, "Where every legend starts"),
				e("Meadow", "The Wild Lands", "Zone", { "Meadow" }, "Past the town walls"),
				e("Frostfang", "Frostfang Peaks", "Zone", { "Frostfang" }, "Cold, high and far"),
				e("Ember", "Ember Wastes", "Zone", { "Ember" }, "Hot, red and far"),
				e("WolfDen", "Biter Den", "Camp", { "WolfDen" }, "A camp in the forest"),
				e("Bog", "Spitter Bog", "Camp", { "Bog" }, "A camp in the forest"),
				e("Ridge", "Charger Ridge", "Camp", { "Ridge" }, "A camp in the forest"),
				e("Grove", "Rotting Grove", "Camp", { "Grove" }, "A camp in the forest"),
				e("Hollow", "Brute's Hollow", "Camp", { "Hollow" }, "The deepest forest camp"),
				e("Icehowl", "Icehowl Pack", "Camp", { "Icehowl" }, "A camp in Frostfang Peaks"),
				e("FrozenSpire", "Frozen Spire", "Camp", { "FrozenSpire" }, "A camp in Frostfang Peaks"),
				e("CinderNest", "Cinder Nest", "Camp", { "CinderNest" }, "A camp in the Ember Wastes"),
				e("MagmaThrone", "Magma Throne", "Camp", { "MagmaThrone" }, "A camp in the Ember Wastes"),
			},
		},
		{
			Id = "Gear",
			Name = "Armory & Bounties", -- was "Gear": it said 0/15 while you owned found gear (Asta 3, 2.12)
			Title = "BookGear",
			Coins = 150,
			Entries = {
				e("FangNecklace", "Fang Necklace", "Gear", { "FangNecklace" }, "A hunter's bounty"),
				e("TuskPauldrons", "Tusk Pauldrons", "Gear", { "TuskPauldrons" }, "A hunter's bounty"),
				e("NightCape", "Night Cape", "Gear", { "NightCape" }, "A hunter's bounty"),
				e("BruteCrown", "Brute Crown", "Gear", { "BruteCrown" }, "A hunter's bounty"),
				e("EmberEdge", "Ember Edge", "Gear", { "EmberEdge" }, "Made at the Armory"),
				e("Frostbite", "Frostbite", "Gear", { "Frostbite" }, "Made at the Armory"),
				e("Bloodfang", "Bloodfang", "Gear", { "Bloodfang" }, "Made at the Armory"),
				e("Stormcaller", "Stormcaller", "Gear", { "Stormcaller" }, "Made at the Armory"),
				e("Dawnbreaker", "Dawnbreaker", "Gear", { "Dawnbreaker" }, "Made at the Armory"),
				e("Leafguard", "Leafguard Vest", "Gear", { "Leafguard" }, "Made at the Armory"),
				e("Hornplate", "Hornplate", "Gear", { "Hornplate" }, "Made at the Armory"),
				e("WardenPlate", "Warden's Plate", "Gear", { "WardenPlate" }, "Made at the Armory"),
				e("OakBuckler", "Oak Buckler", "Gear", { "OakBuckler" }, "Made at the Armory"),
				e("StoneWard", "Stoneheart Ward", "Gear", { "StoneWard" }, "Made at the Armory"),
				e("StormAegis", "Storm Aegis", "Gear", { "StormAegis" }, "Made at the Armory"),
			},
		},
		{
			-- gear found on monsters (thread "Gauche 6", 2.12): one entry per tier
			Id = "Loot",
			Name = "Found Gear",
			Title = "BookLoot",
			Coins = 150,
			Entries = {
				e("LootCommon", "Common Gear", "Loot", { "Common" }, "Any monster can drop gear"),
				e("LootUncommon", "Uncommon Gear", "Loot", { "Uncommon" }, "Tougher monsters drop better gear"),
				e("LootRare", "Rare Gear", "Loot", { "Rare" }, "Pack leaders drop rarer gear"),
				e("LootEpic", "Epic Gear", "Loot", { "Epic" }, "Epic monsters and bosses"),
				e("LootLegendary", "Legendary Gear", "Loot", { "Legendary" }, "Only the mightiest foes"),
			},
		},
		{
			Id = "Trophies",
			Name = "Trophies",
			Title = "BookTrophies",
			Coins = 100,
			Entries = {
				e("EmberCore", "Ember Core", "Trophy", { "EmberCore" }, "Dropped by fiery beasts"),
				e("FrostShard", "Frost Shard", "Trophy", { "FrostShard" }, "Dropped by icy beasts"),
				e("BloodFang", "Blood Fang", "Trophy", { "BloodFang" }, "Dropped by bloodthirsty beasts"),
				e("StormHorn", "Storm Horn", "Trophy", { "StormHorn" }, "Dropped by storm beasts"),
				e("WardenHeart", "Warden Heart", "Trophy", { "WardenHeart" }, "Dropped by the Forest Tyrant"),
			},
		},
		{
			-- Rill 4 (2.12): every secret chest and hidden treasure (WorldDiscoveryConfig.Secrets).
			Id = "Treasures",
			Name = "Hidden Treasures",
			Title = "BookTreasures",
			Coins = 200,
			Entries = {
				e("WatcherStash", "Watcher's Stash", "Secret", { "WatcherStash" }, "High up in the meadow"),
				e("FairyRing", "Fairy Ring", "Secret", { "FairyRing" }, "In the meadow, only at night"),
				e("HollowLog", "Hollow Log", "Secret", { "HollowLog" }, "In the meadow"),
				e("WardenShrine", "Warden's Fallen Shrine", "Secret", { "WardenShrine" }, "In the meadow woods"),
				e("BramStump", "Bram's Old Stump", "Secret", { "BramStump" }, "In the meadow woods"),
				e("MossyFalls", "Behind the Mossy Falls", "Secret", { "MossyFalls" }, "In a corner of the meadow"),
				e("BogBoat", "Sunken Boat", "Secret", { "BogBoat" }, "By a forest camp"),
				e("LakeHeart", "Heart of the Lake", "Secret", { "LakeHeart" }, "In Frostfang Peaks"),
				e("TitanPalm", "Titan's Palm", "Secret", { "TitanPalm" }, "In Frostfang Peaks, up high"),
				e("FrozenFalls", "Behind the Frozen Falls", "Secret", { "FrozenFalls" }, "In Frostfang Peaks"),
				e("LostClimber", "Lost Climber's Camp", "Secret", { "LostClimber" }, "In Frostfang Peaks"),
				e("WolfHoard", "Icehowl Hoard", "Secret", { "WolfHoard" }, "By a Frostfang camp"),
				e("CrystalHeart", "Crystal Heart", "Secret", { "CrystalHeart" }, "Deep in Frostfang Peaks"),
				e("MoltenIsle", "Molten Isle", "Secret", { "MoltenIsle" }, "In the Ember Wastes, past lava"),
				e("ForgeVault", "Smith's Hoard", "Secret", { "ForgeVault" }, "In the Ember Wastes"),
				e("DragonRibs", "Dragon's Ribcage", "Secret", { "DragonRibs" }, "Far in the Ember Wastes"),
				e("Firefall", "Behind the Firefall", "Secret", { "Firefall" }, "In the Ember Wastes"),
				e("BurntCaravan", "Burnt Caravan", "Secret", { "BurntCaravan" }, "In the Ember Wastes"),
				e("CinderClutch", "Cindermaw Clutch", "Secret", { "CinderClutch" }, "By an Ember camp"),
			},
		},
	} :: { Page },
}

return BookConfig
