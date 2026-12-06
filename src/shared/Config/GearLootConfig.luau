--!strict
-- Gear loot (Nir 1.12, thread "Gauche 5"): lots of weapons, shields, armor, helmets, capes, amulets
-- and rings that DROP from open-world monsters, in 5 tiers. Every item is built in code from parts
-- (GearLootLooks), so 170 items cost no art budget: a base design (its silhouette + its power) x a
-- tier (materials, colours, glow, strength).
--   Ids: "L_<Base>_<Tier>", e.g. L_Horned_Rare. inject() adds them to GearConfig.Items, so the
--   Armory code (equip, powers, worn pieces, barrier) treats them like crafted gear.
--   Tier names and colours = the monster tiers of thread "Lucky 2" (RarityConfig): a Rare monster
--   shows the same blue as a Rare helmet. Boss is a monster tier only (bosses drop the best gear).
-- Drops: GearLootService (server). The bag: client GearBag. All numbers are PROPOSALS.

local C = Color3.fromRGB

export type Tier = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"

-- Look of a tier on code-built gear. Metal = plates / blades, Cloth = hoods, robes, capes,
-- Trim = edges and bands, Gem = the stone (Neon from Rare up).
export type TierLook = {
	Rank: number,
	Color: Color3, -- the tier colour (labels, beams, card borders)
	Metal: Color3,
	MetalMaterial: Enum.Material,
	Cloth: Color3,
	Trim: Color3,
	TrimMaterial: Enum.Material,
	Gem: Color3,
	GemNeon: boolean,
	Sparkle: boolean, -- a few slow sparkles on the helmet / weapon (Legendary only, phone-cheap)
}

export type Base = {
	Slot: string,
	Shape: string, -- GearLootLooks builder key
	Element: Color3?, -- weapons: the power's colour (burn, chain, glow); others: the gem colour
	Names: { string }, -- 5, Common .. Legendary
	-- stat name -> 5 values (Common .. Legendary). Field names = GearConfig.Item power fields.
	Stats: { [string]: { number } },
}

local GearLootConfig = {
	Prefix = "L_",
	Tiers = { "Common", "Uncommon", "Rare", "Epic", "Legendary" } :: { Tier },

	-- Imported models (one per base shape) are tinted by tier: multiplies the texture colour, so detail
	-- stays. Common is the plain look.
	ModelTint = {
		Common = C(255, 255, 255),
		Uncommon = C(150, 235, 150),
		Rare = C(110, 165, 255),
		Epic = C(225, 195, 255),
		Legendary = C(255, 235, 170), -- tint alone read olive on dark metal (Asta 3, 6.12): ModelWash adds the gold
	} :: { [string]: Color3 },

	-- A soft colour wash over the imported model (Highlight fill), for tiers a tint cannot reach.
	ModelWash = {
		Legendary = { Color = C(255, 200, 40), FillTransparency = 0.45 },
		-- every tier above Common: MeshPart.Color / SurfaceAppearance.Color do NOT tint the Meshy models (a
		-- TextureID mesh ignores Color), so the Highlight carries the tier colour (Asta 3, PR 281). The engine
		-- draws 31 Highlights at once: the client TierWash keeps only the nearest few heroes' washes on.
		Epic = { Color = C(170, 90, 255), FillTransparency = 0.6 },
		Rare = { Color = C(90, 150, 255), FillTransparency = 0.55 },
		Uncommon = { Color = C(90, 220, 110), FillTransparency = 0.7 },
	} :: { [string]: { Color: Color3, FillTransparency: number } },

	TierLooks = {
		Common = {
			Rank = 1,
			Color = C(215, 215, 215),
			Metal = C(120, 112, 104),
			MetalMaterial = Enum.Material.Metal,
			Cloth = C(64, 100, 150), -- clear mid blue cloth (pale blue read as grey metal): brown read as boards / bark, beige as paper (Asta 3, 2.12)
			Trim = C(110, 74, 44),
			TrimMaterial = Enum.Material.SmoothPlastic, -- Wood / Fabric grain made Common cloaks / vests look like planks
			Gem = C(160, 150, 140),
			GemNeon = false,
			Sparkle = false,
		},
		Uncommon = {
			Rank = 2,
			Color = C(95, 225, 95),
			Metal = C(150, 152, 158),
			MetalMaterial = Enum.Material.Metal,
			Cloth = C(58, 112, 58),
			Trim = C(110, 80, 50),
			TrimMaterial = Enum.Material.SmoothPlastic,
			Gem = C(95, 225, 95),
			GemNeon = false,
			Sparkle = false,
		},
		Rare = {
			Rank = 3,
			Color = C(80, 160, 255),
			Metal = C(196, 202, 214),
			MetalMaterial = Enum.Material.Metal,
			Cloth = C(40, 70, 150),
			Trim = C(225, 225, 235),
			TrimMaterial = Enum.Material.Metal,
			Gem = C(80, 160, 255),
			GemNeon = true,
			Sparkle = false,
		},
		Epic = {
			Rank = 4,
			Color = C(195, 105, 255),
			Metal = C(52, 46, 64),
			MetalMaterial = Enum.Material.Slate,
			Cloth = C(70, 36, 110),
			Trim = C(195, 105, 255),
			TrimMaterial = Enum.Material.Neon,
			Gem = C(210, 130, 255),
			GemNeon = true,
			Sparkle = false,
		},
		Legendary = {
			Rank = 5,
			Color = C(255, 165, 40),
			Metal = C(232, 182, 64),
			MetalMaterial = Enum.Material.Metal,
			Cloth = C(150, 28, 36),
			Trim = C(255, 165, 40),
			TrimMaterial = Enum.Material.Neon,
			Gem = C(255, 225, 120),
			GemNeon = true,
			Sparkle = true,
		},
	} :: { [string]: TierLook },

	-- Bag order and tab names.
	Slots = { "Weapon", "Shield", "Helmet", "Armor", "Cape", "Amulet", "Ring" },
	SlotNames = {
		Weapon = "Weapons",
		Shield = "Shields",
		Helmet = "Helmets",
		Armor = "Armor",
		Cape = "Capes",
		Amulet = "Amulets",
		Ring = "Rings",
		Skin = "Skins",
	} :: { [string]: string },

	-- ===== Drops (GearLootService) =====
	Drops = {
		-- chance that a kill drops one item, by monster tier (creature attribute "Tier"; none = Common)
		-- after the first drop about 1 in 10 Common kills (Nir wants plenty); pity caps the dry spell
		Chance = { Common = 0.1, Uncommon = 0.14, Rare = 0.2, Epic = 0.45, Legendary = 0.8, Boss = 1 },
		Count = { Boss = 2 } :: { [string]: number }, -- items per drop (default 1)
		RingSpread = 5, -- studs: several pieces for one player (world boss) land this far apart
		-- item tier weights (Common, Uncommon, Rare, Epic, Legendary) by monster tier
		Weights = {
			Common = { 78, 19, 3, 0, 0 },
			Uncommon = { 45, 40, 13, 2, 0 },
			Rare = { 15, 40, 35, 9, 1 },
			Epic = { 0, 20, 45, 30, 5 },
			Legendary = { 0, 0, 35, 45, 20 },
			Boss = { 0, 0, 20, 50, 30 },
		} :: { [string]: { number } },
		-- which slot (weights)
		SlotWeights = { Weapon = 18, Shield = 12, Helmet = 16, Armor = 14, Cape = 12, Amulet = 14, Ring = 14 } :: {
			[string]: number,
		},
		-- no drop for this many kills in a row = the next kill drops for sure (per session)
		PityKills = 10,
		-- a new hero's first drop comes after about this many kills (pity starts part-filled)
		FirstDropKills = 3,
		-- a duplicate becomes coins (by item tier)
		SalvageCoins = { Common = 3, Uncommon = 6, Rare = 12, Epic = 25, Legendary = 60 } :: { [string]: number },
		-- the dropped item on the ground
		-- walk ONTO it (a kill drop lands at the monster, inside melee range: 7 took it at once, Asta 3)
		PickupRange = 3.5,
		ShowSeconds = 2.5, -- it stays at least this long, so you see what dropped
		MinDistance = 5, -- studs from the killer (a melee kill dropped it at your feet, Asta 3)
		WeaponLean = 60, -- degrees a dropped weapon leans over
		WeaponSize = 4.2, -- weapons a bit bigger: a blade is thin (round 3: 2.8 read as a sliver)
		FloatHeight = 3, -- studs above the ground (the piece's middle)
		Size = 2.8, -- studs across the dropped piece (1.8 read as 0.5-1 on a phone)
		SmallSize = 1.4, -- rings and amulets
		FlySeconds = 10, -- collected anyway after this
		-- Common gets a short beam too: without one a grey cloak on the grass read as a sheet of paper
		-- (Nir's phone video 2.12, Magna 9 / Zora 2)
		BeamHeight = { Common = 3, Uncommon = 4, Rare = 7, Epic = 10, Legendary = 16 } :: { [string]: number },
		-- a glowing ring on the ground under every drop, in its tier colour: reads as "loot here" from afar
		-- (a ring of short glowing segments, so the middle stays open: a full disc read as a plate)
		GroundRing = { Radius = 1.7, Segments = 14, Width = 0.16, Transparency = 0.15 },
		LabelDistance = 22, -- names only up close: at 45 several drops' names piled into one line (Asta 3, 2.12)
		-- Asta 6 (Nir via Yami 2.12): helmets and chest armor lean toward your class. ClassBias of the
		-- time the roll picks a base that fits your class (Fits, by player attribute "Class"); the rest
		-- is any base, so off-class pieces still turn up. Bases not listed for any class (weapons,
		-- shields, capes, amulets, rings) fit everyone. Off-class gear is never put on by itself.
		ClassBias = 0.75,
		Fits = {
			Tank = { "Plate", "Chain", "Scale", "Nasal", "Horned" },
			Warrior = { "Chain", "Scale", "Plate", "Nasal", "Winged", "Horned" },
			Archer = { "Vest", "Scale", "Cap", "Hood", "Winged" },
			Mage = { "Robe", "Vest", "Hood", "Crown" },
			Assassin = { "Vest", "Robe", "Hood", "Cap" },
		} :: { [string]: { string } },
	},

	-- Legendary effects (Nir 1.12: glow + particles, worn and on drops; light enough for phones).
	-- Worn: ONE emitter per hero (rising gold motes round the body), more motes per Legendary piece
	-- worn, and one soft light only when the weapon brings none (at most one light per hero).
	-- Drops: a Legendary drop also gets rising motes and a brighter light.
	LegendFx = {
		Color = C(255, 190, 70),
		WornRate = 2, -- motes per second with one Legendary piece
		WornRatePerPiece = 1.5, -- each extra Legendary piece
		WornRateMax = 9,
		WornSize = 0.16,
		WornLife = 1.6,
		WornRise = 1.6, -- studs per second upward
		WornLight = { Range = 7, Brightness = 0.7 },
		DropRate = 10,
		DropSize = 0.4,
		DropLife = 1.8,
		DropRise = 2.2,
		DropBox = Vector3.new(2.6, 3, 2.6), -- motes spawn in this box round the floating piece
		DropLightBrightness = 2.6, -- other tiers 1.5
	},
	Text = {
		-- short: the toast sits near the skill buttons on phones
		Found = "{tier} {slot}: {name}!",
		FoundWorn = "Wearing {name}! ({tier})",
		Salvaged = "{name} again: +{coins} coins",
		Equipped = "Wearing {name}",
		Removed = "Took off {name}",
		BagFull = "",
	},

	-- Avatar fit for code-built pieces on the PLAIN Roblox avatar (no hero bodies in the place).
	-- The avatar head is 1.6x a hero head; the pieces are built for hero size (GearLootLooks).
	AvatarFits = {
		-- a bit bigger than the head ratio so it reads at phone size (hair is hidden under a helmet)
		Helmet = { Scale = 1.75, Offset = Vector3.new(0, 0.05, 0) },
		Armor = { Scale = 1.45, Offset = Vector3.new(0, -0.12, 0) }, -- -0.12: the collar covered the mouth (Asta 3, 2.12)
		Cape = { Scale = 1, Offset = Vector3.new(0, 0, 0.2) },
		Amulet = { Scale = 1.3, Offset = Vector3.new(0, 0, -0.1) },
	} :: { [string]: { Scale: number?, Offset: Vector3? } },
}

local T = function(a: number, b: number, c: number, d: number, e: number): { number }
	return { a, b, c, d, e }
end

-- ===== The base designs =====
-- Weapons enchant your class weapon (glow + power); the Warrior also holds a sword in that shape.
GearLootConfig.Bases = {
	-- Weapons (Might = more damage on every direct hit)
	Ember = {
		Slot = "Weapon",
		Shape = "Flame",
		Element = C(255, 110, 30),
		Names = { "Smolder", "Emberkiss", "Flamekeeper", "Cinderheart", "Heart of the Wastes" },
		Stats = { Might = T(1.03, 1.05, 1.08, 1.11, 1.15), BurnShare = T(0.08, 0.12, 0.18, 0.25, 0.35) },
	},
	Frost = {
		Slot = "Weapon",
		Shape = "Crystal",
		Element = C(120, 210, 255),
		Names = { "Chill", "Frostkiss", "Rimekeeper", "Glacier's Bite", "Rimeclaw's Heart" },
		Stats = { Might = T(1.03, 1.05, 1.08, 1.11, 1.15), SlowSeconds = T(0.5, 0.8, 1.2, 1.6, 2) },
	},
	Fang = {
		Slot = "Weapon",
		Shape = "Saber",
		Element = C(220, 30, 60),
		Names = { "Notch", "Hunter's Fang", "Bloodletter", "Night Fang", "Gnarlhorn's Wrath" },
		Stats = { Might = T(1.03, 1.05, 1.08, 1.11, 1.15), LifeSteal = T(0.02, 0.04, 0.06, 0.08, 0.11) },
	},
	Storm = {
		Slot = "Weapon",
		Shape = "Jagged",
		Element = C(255, 240, 90),
		Names = { "Static", "Sparkcaller", "Thunderclap", "Tempest", "Skybreaker" },
		Stats = {
			Might = T(1.03, 1.05, 1.08, 1.11, 1.15),
			ChainEvery = T(6, 6, 5, 5, 4),
			ChainTargets = T(1, 1, 2, 2, 3),
			ChainShare = T(0.35, 0.4, 0.45, 0.5, 0.6),
		},
	},
	Venom = {
		Slot = "Weapon",
		Shape = "Serrated",
		Element = C(120, 220, 60),
		Names = { "Bogbite", "Thornbite", "Venomkiss", "Blightfang", "Bog Queen's Sting" },
		Stats = {
			Might = T(1.03, 1.05, 1.08, 1.11, 1.15),
			BurnShare = T(0.06, 0.09, 0.13, 0.18, 0.25),
			SplashShare = T(0, 0, 0.1, 0.15, 0.2),
		},
	},
	Titan = {
		Slot = "Weapon",
		Shape = "Cleaver",
		Element = C(235, 225, 200),
		Names = { "Heavy Hand", "Ironfall", "Wallbreaker", "Warden's Wrath", "Warden's Oath" },
		Stats = {
			Might = T(1.06, 1.1, 1.15, 1.21, 1.28),
			BiteEvery = T(0, 0, 0, 4, 4),
			BiteShare = T(0, 0, 0, 0.5, 0.7),
		},
	},

	-- Shields (on the back; a barrier that soaks hits, then refills)
	Buckler = {
		Slot = "Shield",
		Shape = "Round",
		Names = { "Plank Buckler", "Iron Buckler", "Duelist's Buckler", "Shadow Buckler", "Sunwheel" },
		Stats = { BarrierShare = T(0.07, 0.1, 0.14, 0.19, 0.25), Recharge = T(9, 9, 8, 7, 6) },
	},
	Kite = {
		Slot = "Shield",
		Shape = "Kite",
		Names = { "Old Kite Shield", "Guard's Kite", "Knight's Kite", "Nightwatch Kite", "Dawnguard" },
		Stats = { BarrierShare = T(0.08, 0.12, 0.17, 0.23, 0.3), Recharge = T(12, 12, 11, 10, 9) },
	},
	Tower = {
		Slot = "Shield",
		Shape = "Tower",
		Names = { "Door Shield", "Iron Wall", "Bastion", "Obsidian Bulwark", "The Town Gate" },
		Stats = { BarrierShare = T(0.11, 0.16, 0.22, 0.3, 0.4), Recharge = T(15, 15, 14, 13, 12) },
	},
	Spiked = {
		Slot = "Shield",
		Shape = "Spiked",
		Names = { "Thorn Buckler", "Spiked Shield", "Porcupine", "Ember Urchin", "Horns of the Tyrant" },
		Stats = {
			BarrierShare = T(0.07, 0.1, 0.14, 0.19, 0.25),
			Recharge = T(12, 12, 11, 10, 9),
			BreakBlast = T(6, 10, 18, 26, 35),
		},
	},
	Crest = {
		Slot = "Shield",
		Shape = "Heater",
		Names = { "Painted Crest", "Ranger's Crest", "Lion Crest", "Raven Crest", "Crest of the Founders" },
		Stats = {
			BarrierShare = T(0.08, 0.11, 0.15, 0.2, 0.26),
			Recharge = T(12, 12, 11, 10, 9),
			DamageTaken = T(0.99, 0.98, 0.97, 0.96, 0.95),
		},
	},

	-- Helmets
	Cap = {
		Slot = "Helmet",
		Shape = "Cap",
		Names = { "Leather Cap", "Hunter's Cap", "Scout's Cap", "Shadow Cap", "Cap of the Wanderer" },
		Stats = { DamageTaken = T(0.98, 0.97, 0.96, 0.94, 0.92), Regen = T(0, 0, 0.004, 0.006, 0.008) },
	},
	Nasal = {
		Slot = "Helmet",
		Shape = "Nasal",
		Names = { "Dented Helm", "Iron Helm", "Knight's Helm", "Blackguard Helm", "Helm of the First Wall" },
		Stats = { DamageTaken = T(0.97, 0.955, 0.94, 0.92, 0.89) },
	},
	Horned = {
		Slot = "Helmet",
		Shape = "Horned",
		Names = { "Goat Horns", "Ram Helm", "Bull Helm", "Demon Horns", "Crown of the Tyrant" },
		Stats = { DamageTaken = T(0.98, 0.97, 0.96, 0.94, 0.92), Thorns = T(0.03, 0.05, 0.07, 0.1, 0.14) },
	},
	Winged = {
		Slot = "Helmet",
		Shape = "Winged",
		Names = { "Feather Helm", "Hawk Helm", "Griffin Helm", "Raven Helm", "Wings of Dawn" },
		Stats = { DamageTaken = T(0.98, 0.97, 0.96, 0.94, 0.92), Might = T(1.01, 1.02, 1.03, 1.04, 1.06) },
	},
	Crown = {
		Slot = "Helmet",
		Shape = "Crown",
		Element = C(255, 80, 80),
		Names = { "Twig Circlet", "Copper Circlet", "Silver Circlet", "Shadow Crown", "Crown of Legends" },
		Stats = { Might = T(1.02, 1.03, 1.05, 1.07, 1.1) },
	},
	Hood = {
		Slot = "Helmet",
		Shape = "Hood",
		Names = { "Ragged Hood", "Ranger's Hood", "Mystic Hood", "Shadow Hood", "Hood of the Night Sky" },
		Stats = { DamageTaken = T(0.99, 0.98, 0.97, 0.96, 0.95), LifeSteal = T(0.01, 0.015, 0.02, 0.03, 0.04) },
	},

	-- Chest armor
	Vest = {
		Slot = "Armor",
		Shape = "Vest",
		Names = { "Padded Vest", "Hunter's Vest", "Brigand Vest", "Shadow Vest", "Vest of the Wild" },
		Stats = { DamageTaken = T(0.97, 0.95, 0.93, 0.9, 0.87), Regen = T(0.004, 0.006, 0.008, 0.01, 0.013) },
	},
	Chain = {
		Slot = "Armor",
		Shape = "Chain",
		Names = { "Rusty Chainmail", "Chainmail", "Fine Chainmail", "Darkmail", "Starmail" },
		Stats = { DamageTaken = T(0.96, 0.94, 0.91, 0.87, 0.82) },
	},
	Scale = {
		Slot = "Armor",
		Shape = "Scale",
		Names = { "Fish Scale", "Lizard Scale", "Drake Scale", "Wyvern Scale", "Dragon Scale" },
		Stats = { DamageTaken = T(0.97, 0.95, 0.92, 0.89, 0.85), Thorns = T(0.04, 0.06, 0.09, 0.12, 0.16) },
	},
	Plate = {
		Slot = "Armor",
		Shape = "Plate",
		Element = C(255, 80, 80),
		Names = { "Dented Plate", "Iron Plate", "Knight's Plate", "Obsidian Plate", "Sun King's Plate" },
		Stats = { DamageTaken = T(0.94, 0.91, 0.88, 0.84, 0.78) },
	},
	Robe = {
		Slot = "Armor",
		Shape = "Robe",
		Names = { "Linen Robe", "Apprentice Robe", "Runed Robe", "Shadow Robe", "Robe of the Stars" },
		Stats = { DamageTaken = T(0.98, 0.97, 0.95, 0.93, 0.9), Might = T(1.02, 1.03, 1.05, 1.07, 1.09) },
	},

	-- Capes (hang from the shoulders and swing as you run)
	Cloak = {
		Slot = "Cape",
		Shape = "Cloak",
		Names = { "Travel Cloak", "Ranger's Cloak", "Noble Cloak", "Night Cloak", "Cloak of Kings" },
		Stats = { DamageTaken = T(0.99, 0.985, 0.98, 0.97, 0.96), Regen = T(0.003, 0.004, 0.006, 0.008, 0.01) },
	},
	Fur = {
		Slot = "Cape",
		Shape = "Fur",
		Names = { "Rabbit Mantle", "Wolf Mantle", "Bear Mantle", "Shadow Wolf Mantle", "Mantle of the Great Bear" },
		Stats = { DamageTaken = T(0.98, 0.97, 0.96, 0.95, 0.93) },
	},
	Banner = {
		Slot = "Cape",
		Shape = "Banner",
		Names = { "Town Banner", "Guard Banner", "Knight's Banner", "War Banner", "Banner of the Legends" },
		Stats = { DamageTaken = T(0.99, 0.985, 0.98, 0.97, 0.96), Might = T(1.01, 1.02, 1.03, 1.04, 1.05) },
	},
	Feather = {
		Slot = "Cape",
		Shape = "Feather",
		Names = { "Crow Cape", "Hawk Cape", "Eagle Cape", "Raven Lord Cape", "Phoenix Cape" },
		Stats = { DamageTaken = T(0.99, 0.985, 0.98, 0.97, 0.96), LifeSteal = T(0.01, 0.015, 0.02, 0.025, 0.035) },
	},

	-- Amulets (a pendant on the chest)
	FangCharm = {
		Slot = "Amulet",
		Shape = "Tooth",
		Element = C(235, 225, 200),
		Names = { "Wolf Tooth", "Boar Tusk", "Bear Fang", "Shadow Fang", "Gnarlhorn's Fang" },
		Stats = { LifeSteal = T(0.02, 0.025, 0.035, 0.045, 0.06) },
	},
	Moon = {
		Slot = "Amulet",
		Shape = "Moon",
		Element = C(200, 220, 255),
		Names = { "Pale Stone", "Moonstone", "Moon Pendant", "Eclipse Pendant", "Tear of the Moon" },
		Stats = { Regen = T(0.005, 0.008, 0.011, 0.015, 0.02) },
	},
	Sun = {
		Slot = "Amulet",
		Shape = "Sun",
		Element = C(255, 150, 40),
		Names = { "Copper Sun", "Bronze Sun", "Sun Medallion", "Ember Sun", "Heart of the Sun" },
		Stats = { BurnShare = T(0.05, 0.07, 0.09, 0.12, 0.15) },
	},
	HeartGem = {
		Slot = "Amulet",
		Shape = "Heart",
		Element = C(255, 70, 110),
		Names = { "Clay Heart", "Amber Heart", "Crystal Heart", "Void Heart", "Heart of the Warden" },
		Stats = { DamageTaken = T(0.98, 0.97, 0.96, 0.945, 0.93) },
	},

	-- Rings (no look on the hero: their power shows in the bag and in the fight)
	MightRing = {
		Slot = "Ring",
		Shape = "Ring",
		Element = C(255, 90, 60),
		Names = { "Iron Band", "Band of Might", "Ring of Power", "Ring of Fury", "Ring of the Titan" },
		Stats = { Might = T(1.02, 1.035, 1.05, 1.07, 1.1) },
	},
	LifeRing = {
		Slot = "Ring",
		Shape = "Ring",
		Element = C(110, 220, 90),
		Names = { "Copper Band", "Band of Life", "Ring of Mending", "Ring of Renewal", "Ring of the Forest" },
		Stats = { Regen = T(0.004, 0.006, 0.009, 0.012, 0.016) },
	},
	ThornRing = {
		Slot = "Ring",
		Shape = "Ring",
		Element = C(150, 200, 80),
		Names = { "Thorn Band", "Bramble Ring", "Briar Ring", "Ring of Spines", "Ring of the Thorn Queen" },
		Stats = { Thorns = T(0.05, 0.08, 0.12, 0.18, 0.25) },
	},
	LeechRing = {
		Slot = "Ring",
		Shape = "Ring",
		Element = C(200, 40, 70),
		Names = { "Bat Band", "Leech Ring", "Ring of Hunger", "Vampire Ring", "Ring of the Night Lord" },
		Stats = { LifeSteal = T(0.015, 0.02, 0.03, 0.04, 0.05) },
	},
} :: { [string]: Base }

-- Base order inside each bag tab (and drop pools).
GearLootConfig.BaseOrder = {
	"Ember",
	"Frost",
	"Fang",
	"Storm",
	"Venom",
	"Titan",
	"Buckler",
	"Kite",
	"Tower",
	"Spiked",
	"Crest",
	"Cap",
	"Nasal",
	"Horned",
	"Winged",
	"Crown",
	"Hood",
	"Vest",
	"Chain",
	"Scale",
	"Plate",
	"Robe",
	"Cloak",
	"Fur",
	"Banner",
	"Feather",
	"FangCharm",
	"Moon",
	"Sun",
	"HeartGem",
	"MightRing",
	"LifeRing",
	"ThornRing",
	"LeechRing",
}

-- ===== Generated items =====

local function pct(x: number): string
	local v = math.round(x * 1000) / 10
	return if v == math.floor(v) then tostring(v // 1) else tostring(v)
end

-- The player-facing power line, made from the numbers (so it never drifts from them).
function GearLootConfig.describe(stats: { [string]: number }): string
	local parts: { string } = {}
	local function add(s: string)
		table.insert(parts, s)
	end
	if stats.Might and stats.Might > 1 then
		add(`+{pct(stats.Might - 1)}% damage`)
	end
	if stats.DamageTaken and stats.DamageTaken < 1 then
		add(`-{pct(1 - stats.DamageTaken)}% damage taken`)
	end
	if stats.BarrierShare then
		add(`barrier of {pct(stats.BarrierShare)}% of your health, refills in {stats.Recharge or 10} s`)
	end
	if stats.BreakBlast and stats.BreakBlast > 0 then
		add(`blasts {stats.BreakBlast} when it breaks`)
	end
	if stats.BurnShare and stats.BurnShare > 0 then
		add(`burns for {pct(stats.BurnShare)}% more`)
	end
	if stats.SlowSeconds and stats.SlowSeconds > 0 then
		add(`slows monsters {stats.SlowSeconds} s`)
	end
	if stats.LifeSteal and stats.LifeSteal > 0 then
		add(`heals {pct(stats.LifeSteal)}% of your damage`)
	end
	if stats.ChainEvery and stats.ChainEvery > 0 then
		local n = stats.ChainTargets or 1
		add(`every {stats.ChainEvery}th hit: lightning jumps to {n} more`)
	end
	if stats.SplashShare and stats.SplashShare > 0 then
		add(`poison splashes {pct(stats.SplashShare)}% around`)
	end
	if stats.BiteEvery and stats.BiteEvery > 0 then
		add(`every {stats.BiteEvery}th hit strikes twice`)
	end
	if stats.Thorns and stats.Thorns > 0 then
		add(`spikes return {pct(stats.Thorns)}% of hits`)
	end
	if stats.Regen and stats.Regen > 0 then
		add(`heals {pct(stats.Regen)}% health/s out of a fight`)
	end
	local text = table.concat(parts, ", ")
	return (string.gsub(text, "^%l", string.upper))
end

function GearLootConfig.id(baseId: string, tier: string): string
	return `{GearLootConfig.Prefix}{baseId}_{tier}`
end

-- Adds every loot item to `items` (GearConfig.Items). Called once by GearConfig.
function GearLootConfig.inject(items: { [string]: any })
	for _, baseId in GearLootConfig.BaseOrder do
		local base = GearLootConfig.Bases[baseId]
		for index, tier in GearLootConfig.Tiers do
			local look = GearLootConfig.TierLooks[tier]
			local stats: { [string]: number } = {}
			for key, values in base.Stats do
				local v = values[index]
				if v and v ~= 0 then
					stats[key] = v
				end
			end
			local item: { [string]: any } = {
				Slot = base.Slot,
				Name = base.Names[index],
				Rarity = tier,
				Base = baseId,
				Shape = base.Shape,
				-- weapons: the element colour drives the glow and the power effects
				Color = if base.Slot == "Weapon" then (base.Element or look.Color) else look.Metal,
				Accent = if base.Slot == "Weapon" then look.Color else (base.Element or look.Gem),
				Text = GearLootConfig.describe(stats),
				Cost = {},
				Loot = true, -- found, never crafted
			}
			for key, v in stats do
				item[key] = v
			end
			items[GearLootConfig.id(baseId, tier)] = item
		end
	end
end

-- Does a loot base suit a class? Bases that no class lists fit everyone (see Drops.Fits).
local fitsByClass: { [string]: { [string]: boolean } } = {}
local classBound: { [string]: boolean } = {}
for class, bases in GearLootConfig.Drops.Fits do
	fitsByClass[class] = {}
	for _, baseId in bases do
		fitsByClass[class][baseId] = true
		classBound[baseId] = true
	end
end
function GearLootConfig.fits(baseId: string?, class: string?): boolean
	if not baseId or not classBound[baseId] then
		return true
	end
	local list = if class then fitsByClass[class] else nil
	return list == nil or list[baseId] == true
end

return GearLootConfig
