--!strict
-- Special gear (Nir 29.11, thread "Luck 2"): weapons with powers, armor, shields and skins that a
-- player CRAFTS at the Armory in town and then equips (one per slot). Open world only by default.
--   Weapon = an enchant on your class weapon (it glows + gets a power on hit). Works for every class.
--   Armor  = visible chest piece, less damage taken from creatures (+ thorns / regen on some).
--   Shield = visible shield on the back + a barrier that soaks a hit, then recharges.
--   Skin   = cosmetic aura + trail around your hero.
-- Cost = coins + wood/stone (GatherService) + monster trophies (data.WildTrophies, dropped by the
-- wild camps and the elites / world boss of thread "Noelle 2"; ids must match theirs).
-- Saved as data.Gear = { Owned = { [id] = true }, Equipped = { [slot] = id } } (GearService).
-- All numbers are PROPOSALS: tune after a playtest.

export type Cost = {
	Coins: number?,
	Wood: number?,
	Stone: number?,
	Trophies: { [string]: number }?, -- trophy id -> count
	-- other GatherService items by id, e.g. Amber / Crystal (rare finds, thread "Vanessa 2")
	Materials: { [string]: number }?,
}

export type Item = {
	Slot: string, -- "Weapon" | "Armor" (chest) | "Shield" | "Skin" | "Helmet" | "Cape" | "Amulet" | "Ring"
	Set: string?, -- a Sets key: this piece belongs to that legend set (thread "Luck 5")
	Name: string, -- player-facing
	Rarity: string, -- a Rarities key
	Color: Color3, -- main colour (glow, display, aura)
	Accent: Color3?,
	Text: string, -- player-facing power line (shown above the display)
	Cost: Cost,
	MinLevel: number?, -- hero level needed to craft; default = MinLevelByRarity[Rarity]
	-- Weapon powers (on a direct hit on a creature)
	BurnShare: number?, -- burns for this share of the hit, split over BurnTicks
	SlowSeconds: number?, -- every hit: Slowed
	FreezeEvery: number?, -- every Nth hit: Rooted + Staggered for FreezeSeconds
	FreezeSeconds: number?,
	LifeSteal: number?, -- heals this share of the damage dealt
	ChainEvery: number?, -- every Nth hit: lightning jumps to ChainTargets more creatures
	ChainTargets: number?,
	ChainShare: number?, -- share of the hit each jump deals
	SplashShare: number?, -- every hit: this share to other creatures within SplashRadius
	BiteEvery: number?, -- every Nth hit: the weapon bites again for BiteShare of the hit
	BiteShare: number?,
	-- Armor
	DamageTaken: number?, -- multiplier on creature damage (0.9 = -10%)
	Thorns: number?, -- share of the damage taken dealt back to the creature
	Regen: number?, -- share of max health per second, after RegenDelay seconds without a hit
	-- Shield
	BarrierShare: number?, -- barrier = this share of max health
	Recharge: number?, -- seconds after it breaks / was last hit until it is full again
	BreakBlast: number?, -- damage to creatures near you when the barrier breaks
	-- Skin
	-- Loot gear (GearLootConfig, thread "Gauche 5"): found on monsters, built in code
	Base: string?, -- a GearLootConfig.Bases key
	Shape: string?, -- GearLootLooks builder
	Loot: boolean?,
	Might: number?, -- multiplier on your direct hits on monsters (1.05 = +5%)
	Aura: string?, -- "Leaves" | "Embers" | "Snow" | "Sparks" | "Gold"
}

-- A legend set (thread "Luck 5", 30.11): helmet + chest + cape born from one creature of the world,
-- matching one hero sword. Each piece is crafted on its own; all three worn = the set bonus.
export type Set = {
	Name: string, -- player-facing
	Story: string, -- one short player-facing line
	Rarity: string,
	Color: Color3,
	Accent: Color3,
	Glow: Color3, -- eyes / gems / embers (lights and Neon on the plain fallback pieces)
	Pieces: { Helmet: string, Armor: string, Cape: string }, -- item ids
	BonusText: string,
	Bonus: Item, -- only Color + its power fields are read (hit powers + DamageTaken / Thorns / Regen)
}

-- Where a worn piece sits (thread "Luck 5"). Offsets are studs in the HERO'S facing frame
-- (X right, Y up, Z back), measured from the rig Bone's rest position (rigged heroes) or the hidden
-- R15 part's centre (fallback). Every hero rig has its neck (Head bone) at 0.85 of its height and
-- the chest (UpperTorso bone) at 0.64 (art/char/rig_joint_notes.md), 5.5 studs tall (tank 5.75).
export type Anchor = {
	Bone: string,
	Offset: Vector3,
	Part: string, -- the hidden R15 part when the hero has no rig
	PartOffset: Vector3,
}

-- Per hero class: a scale + a nudge per slot, tuned in Studio (Asta). Missing = Default.
export type Fit = { Scale: number?, Offset: Vector3? }

-- A worn piece's imported model (ServerStorage.Models.Gear.<id>, the MeshPart as imported).
-- Kept as imported (no auto-upright): RotationDegrees turns it so its front faces the hero's front
-- (-Z). Size = studs across its widest side (X) after the turn, or for capes its height (Y).
export type WornLook = {
	Size: number,
	RotationDegrees: Vector3?,
	Offset: Vector3?, -- extra nudge in the hero's frame after Fit
	Emissive: number?,
	GlowAt: Vector3?, -- a point light here (piece space, studs, after scaling), e.g. the ember eye
	AvatarOffset: Vector3?, -- extra nudge only on the plain R15 avatar (no hero body)
	-- per hero class (KitName): Scale (x this look's Size) and the piece's TOTAL offset from the rig bone in
	-- the hero's frame (the slot Anchor is not added). A class missing here uses the slot Fit + Anchor.
	ClassFits: { [string]: { Scale: number, Offset: Vector3, ScaleX: number?, ScaleZ: number? } }?, -- ScaleX / ScaleZ: extra width / depth only
}

export type Look = {
	Length: number,
	GripShare: number?, -- swords only
	Flip: boolean?,
	Out: number?, -- shields only
	Emissive: number?,
	RotationDegrees: Vector3?, -- extra turn if the auto-upright guessed wrong
	EyeAt: number?, -- swords: a glowing point (the eye in the guard), share of the length from the pommel
	EyeColor: Color3?, -- colour of that point (default: the item accent)
	RackYawDegrees: number?, -- rack only: turn around the upright axis so the flat face meets the viewer
	Raw: boolean?, -- an uploaded model whose PrimaryPart is not a pivot: always build it from its MeshPart
}

local C = Color3.fromRGB
local V = Vector3.new

local GearConfig = {
	-- The neon flash balls (barrier soak / break / recharge, lifesteal, freeze, bite, splash). Off:
	-- Orel's 12.03 rule, no pre-toolkit effects in combat until they are rebuilt with the new systems.
	Flashes = false,
	-- false = powers / armor / shields only work in the open world (Orel's arena keeps its balance).
	-- Skins always show. Orel can flip this to true.
	ArenaToo = false,

	-- short on purpose: displays stand 3 studs apart, so only the one in front of you answers (Asta 29.11)
	PromptDistance = 2.6,
	PromptHoldSeconds = 0.4,
	LabelDistance = 14, -- the name + power line above a display shows within this range
	LabelCheckSeconds = 0.2, -- how often the client picks the nearest label (only that one shows)

	-- weapon power timings
	BurnTicks = 3,
	BurnTickSeconds = 0.5,
	ChainRadius = 16,
	SplashRadius = 8,
	RegenDelay = 5,
	BlastRadius = 12,

	-- Hero level needed to CRAFT (thread "Luck 3"). Only used when hero levels exist in the game
	-- (LevelConfig from thread "Asta 2", PR #13); without them nothing is locked. Gear you already own
	-- is never locked. An item can override this with its own MinLevel.
	MinLevelByRarity = { Common = 1, Rare = 3, Epic = 6, Legendary = 10 } :: { [string]: number },

	Rarities = {
		-- same names + colours as the monster tiers (RarityConfig, thread "Lucky 2"; Gauche 5)
		Common = { Label = "Common", Color = C(215, 215, 215) },
		Uncommon = { Label = "Uncommon", Color = C(95, 225, 95) },
		Rare = { Label = "Rare", Color = C(80, 160, 255) },
		Epic = { Label = "Epic", Color = C(195, 105, 255) },
		Legendary = { Label = "Legendary", Color = C(255, 165, 40) },
	},

	-- Trophy names (ids from thread "Noelle 2": WildEliteService / data.WildTrophies).
	Trophies = {
		EmberCore = "Ember Core",
		FrostShard = "Frost Shard",
		BloodFang = "Blood Fang",
		StormHorn = "Storm Horn",
		WardenHeart = "Warden's Heart",
	},
	TrophyOrder = { "EmberCore", "FrostShard", "BloodFang", "StormHorn", "WardenHeart" },

	-- The Armory: an open yard west of the portal shrine, north of the west lane (a tree at
	-- -46,14 marks the way in). Footprint about x -56..-34, z 17..44 (house at -62,30 stays clear). Racks: Origin = ground point of the rack's centre, Yaw = degrees
	-- from facing -Z (-90 faces +X, 90 faces -X). Items stand left to right along the rack.
	Armory = {
		Center = V(-46, 0, 30),
		Sign = "The Armory",
		SignAt = V(-46, 0, 20), -- the gate arch over the way in
		Spacing = 3.6, -- > PromptDistance + a margin, so a neighbour never answers (Asta 29.11)
		Racks = {
			{
				Label = "Weapons",
				Origin = V(-53, 0, 30), -- first display clear of the gate post at -50,20
				Yaw = -90,
				Items = { "EmberEdge", "Frostbite", "Bloodfang", "Stormcaller", "Dawnbreaker" },
			},
			{
				Label = "Skins",
				Origin = V(-46, 0, 43), -- >= 5 studs from the weapons rack end (Asta 29.11)
				Yaw = 0,
				Items = { "SkinForest", "SkinEmber", "SkinFrost", "SkinStorm", "SkinGold" },
			},
			{
				-- thread "Luck 5": the old chest pieces (Leafguard, Hornplate, Warden's Plate) still work
				-- for players who own them; the rack now shows the 4 legend sets as dressed stands.
				Label = "Legend Sets",
				Origin = V(-37, 0, 34.5),
				Yaw = 90,
				Items = {},
				Sets = { "Gnarlhorn", "Cindermaw", "Rimeclaw", "Warden" },
			},
			{
				Label = "Shields",
				Origin = V(-37, 0, 22),
				Spacing = 4.6, -- seen diagonally from the yard centre, so wider
				Yaw = 90,
				Items = { "OakBuckler", "StoneWard", "StormAegis" },
			},
			{
				-- the showcase weapon alone in the yard, facing the gate (thread "Henry 2", 30.11).
				-- >= 7 studs from every other display, so no prompt overlaps. To verify in Studio.
				Label = "Legendary",
				-- sign above the 4.2-stud blade (at 5 the sword hid the word, Asta 3, 30.11), on a taller wall
				SignHeight = 7.4,
				WallHeight = 8.4,
				Origin = V(-46, 0, 33),
				Yaw = 0,
				Items = { "CindermawJaw" },
			},
		},
	},

	Items = {
		-- ===== Weapons (enchant your class weapon) =====
		EmberEdge = {
			Slot = "Weapon",
			Name = "Ember Edge",
			Rarity = "Epic",
			Color = C(255, 110, 30),
			Text = "Hits set monsters on fire",
			BurnShare = 0.45,
			Cost = { Coins = 150, Wood = 20, Stone = 20, Trophies = { EmberCore = 3 } },
		} :: Item,
		Frostbite = {
			Slot = "Weapon",
			Name = "Frostbite",
			Rarity = "Epic",
			Color = C(120, 210, 255),
			-- Gauche 3: freezing moved to the Frost Lance skill's chill stacks (3 chills = frozen, then a
			-- thaw immunity), so the two never stun-lock together.
			Text = "Hits chill and slow monsters: 3 chills freeze them",
			SlowSeconds = 2,
			Cost = { Coins = 150, Wood = 20, Stone = 20, Trophies = { FrostShard = 3 } },
		} :: Item,
		Bloodfang = {
			Slot = "Weapon",
			Name = "Bloodfang",
			Rarity = "Epic",
			Color = C(220, 30, 60),
			Text = "Heals you for 12% of the damage you deal",
			LifeSteal = 0.12,
			Cost = { Coins = 150, Wood = 20, Stone = 20, Trophies = { BloodFang = 3 } },
		} :: Item,
		Stormcaller = {
			Slot = "Weapon",
			Name = "Stormcaller",
			Rarity = "Epic",
			Color = C(255, 240, 90),
			Accent = C(140, 120, 255),
			Text = "Every 4th hit: lightning jumps to 3 more monsters",
			ChainEvery = 4,
			ChainTargets = 3,
			ChainShare = 0.6,
			Cost = { Coins = 150, Wood = 20, Stone = 20, Trophies = { StormHorn = 3 } },
		} :: Item,
		Dawnbreaker = {
			Slot = "Weapon",
			Name = "Dawnbreaker",
			Rarity = "Legendary",
			Color = C(255, 210, 90),
			Accent = C(255, 120, 40),
			Text = "Every hit bursts with sunfire: burns and splashes nearby monsters",
			BurnShare = 0.3,
			SplashShare = 0.35,
			Cost = {
				Coins = 400,
				Wood = 40,
				Stone = 40,
				Trophies = { WardenHeart = 1, EmberCore = 2, StormHorn = 2 },
				Materials = { Crystal = 2 },
			},
		} :: Item,

		CindermawJaw = {
			Slot = "Weapon",
			Name = "Cindermaw's Jaw",
			Rarity = "Legendary",
			Color = C(255, 90, 20),
			Accent = C(255, 200, 40), -- the eye
			Text = "Burns on every hit. Every 3rd hit the Jaw bites again",
			BurnShare = 0.25,
			BiteEvery = 3,
			BiteShare = 0.8,
			Cost = {
				Coins = 450,
				Wood = 40,
				Stone = 40,
				Trophies = { EmberCore = 4, WardenHeart = 1 },
				Materials = { Crystal = 2 },
			},
		} :: Item,

		-- ===== Armor =====
		Leafguard = {
			Slot = "Armor",
			Name = "Leafguard Vest",
			Rarity = "Rare",
			Color = C(84, 150, 60),
			Accent = C(110, 80, 50),
			Text = "-10% damage, heals you when you rest out of a fight",
			DamageTaken = 0.9,
			Regen = 0.02,
			Cost = { Coins = 80, Wood = 40, Stone = 10 },
		} :: Item,
		Hornplate = {
			Slot = "Armor",
			Name = "Hornplate",
			Rarity = "Epic",
			Color = C(170, 120, 70),
			Accent = C(235, 225, 200),
			Text = "-15% damage, spikes hurt monsters that hit you",
			DamageTaken = 0.85,
			Thorns = 0.35,
			Cost = { Coins = 160, Stone = 35, Trophies = { BloodFang = 2, FrostShard = 2 } },
		} :: Item,
		WardenPlate = {
			Slot = "Armor",
			Name = "Warden's Plate",
			Rarity = "Legendary",
			Color = C(70, 80, 100),
			Accent = C(255, 190, 40),
			Text = "-25% damage, spikes, and heals you out of a fight",
			DamageTaken = 0.75,
			Thorns = 0.25,
			Regen = 0.02,
			Cost = { Coins = 350, Stone = 60, Wood = 20, Trophies = { WardenHeart = 1 }, Materials = { Amber = 2 } },
		} :: Item,

		-- ===== Shields (on your back + a barrier) =====
		OakBuckler = {
			Slot = "Shield",
			Name = "Oak Buckler",
			Rarity = "Common",
			Color = C(140, 96, 56),
			Accent = C(150, 150, 160),
			Text = "A barrier soaks 15 damage, refills after 10 s",
			BarrierShare = 0.15,
			Recharge = 10,
			Cost = { Coins = 40, Wood = 25 },
		} :: Item,
		StoneWard = {
			Slot = "Shield",
			Name = "Stoneheart Ward",
			Rarity = "Rare",
			Color = C(130, 130, 140),
			Accent = C(90, 200, 255),
			Text = "A barrier soaks 30 damage, refills after 12 s",
			BarrierShare = 0.3,
			Recharge = 12,
			Cost = { Coins = 100, Wood = 10, Stone = 40 },
		} :: Item,
		StormAegis = {
			Slot = "Shield",
			Name = "Storm Aegis",
			Rarity = "Epic",
			Color = C(60, 70, 150),
			Accent = C(255, 240, 90),
			Text = "Soaks 40 damage, and blasts monsters away when it breaks",
			BarrierShare = 0.4,
			Recharge = 12,
			BreakBlast = 35,
			Cost = { Coins = 180, Stone = 30, Trophies = { StormHorn = 2, EmberCore = 2 }, Materials = { Amber = 1 } },
		} :: Item,

		-- ===== Skins (cosmetic aura + trail, work everywhere) =====
		SkinForest = {
			Slot = "Skin",
			Name = "Forest Spirit",
			Rarity = "Rare",
			Color = C(110, 200, 80),
			Text = "Leaves swirl around you",
			Aura = "Leaves",
			Cost = { Coins = 60, Wood = 30 },
		} :: Item,
		SkinEmber = {
			Slot = "Skin",
			Name = "Ember Soul",
			Rarity = "Epic",
			Color = C(255, 120, 30),
			Text = "You burn with embers",
			Aura = "Embers",
			Cost = { Coins = 100, Trophies = { EmberCore = 2 } },
		} :: Item,
		SkinFrost = {
			Slot = "Skin",
			Name = "Frost Wraith",
			Rarity = "Epic",
			Color = C(150, 220, 255),
			Text = "Snow falls wherever you walk",
			Aura = "Snow",
			Cost = { Coins = 100, Trophies = { FrostShard = 2 } },
		} :: Item,
		SkinStorm = {
			Slot = "Skin",
			Name = "Storm Born",
			Rarity = "Epic",
			Color = C(170, 140, 255),
			Text = "Sparks crackle around you",
			Aura = "Sparks",
			Cost = { Coins = 100, Trophies = { StormHorn = 2 } },
		} :: Item,
		SkinGold = {
			Slot = "Skin",
			Name = "Golden Legend",
			Rarity = "Legendary",
			Color = C(255, 200, 60),
			Text = "A golden glow for true legends",
			Aura = "Gold",
			Cost = { Coins = 500, Trophies = { WardenHeart = 1 }, Materials = { Crystal = 1 } },
		} :: Item,
		-- ===== Legend sets (thread "Luck 5"): helmet + chest + cape, one creature each =====
		-- Gnarlhorn, the Forest Tyrant (world boss): Warden's Heart + Blood Fang
		GnarlhornHelm = {
			Slot = "Helmet",
			Set = "Gnarlhorn",
			Name = "Tyrant's Crown",
			Rarity = "Legendary",
			Color = C(225, 215, 190),
			Accent = C(255, 170, 40),
			Text = "Gnarlhorn's antlered skull. -5% damage",
			DamageTaken = 0.95,
			Cost = { Coins = 220, Wood = 30, Trophies = { WardenHeart = 1, BloodFang = 2 } },
		} :: Item,
		GnarlhornPlate = {
			Slot = "Armor",
			Set = "Gnarlhorn",
			Name = "Heartwood Plate",
			Rarity = "Legendary",
			Color = C(110, 80, 55),
			Accent = C(255, 170, 40),
			Text = "Living bark around an amber heart. -15% damage, spikes",
			DamageTaken = 0.85,
			Thorns = 0.2,
			Cost = { Coins = 300, Wood = 60, Trophies = { WardenHeart = 1, BloodFang = 3 }, Materials = { Amber = 1 } },
		} :: Item,
		GnarlhornCape = {
			Slot = "Cape",
			Set = "Gnarlhorn",
			Name = "Mossback Cloak",
			Rarity = "Legendary",
			Color = C(95, 120, 55),
			Accent = C(110, 80, 55),
			Text = "Moss and hide from the deep forest. -5% damage",
			DamageTaken = 0.95,
			Cost = { Coins = 180, Wood = 50, Trophies = { BloodFang = 2 } },
		} :: Item,

		-- Cindermaw, the lava demon of the Ember Wastes: Ember Cores
		CindermawHelm = {
			Slot = "Helmet",
			Set = "Cindermaw",
			Name = "Maw Helm",
			Rarity = "Epic",
			Color = C(40, 34, 34),
			Accent = C(255, 110, 30),
			Text = "Cindermaw's fanged skull. -5% damage",
			DamageTaken = 0.95,
			Cost = { Coins = 140, Stone = 25, Trophies = { EmberCore = 2 } },
		} :: Item,
		CindermawPlate = {
			Slot = "Armor",
			Set = "Cindermaw",
			Name = "Ember Eye Plate",
			Rarity = "Epic",
			Color = C(40, 34, 34),
			Accent = C(255, 110, 30),
			Text = "Obsidian with the beast's living eye. -15% damage",
			DamageTaken = 0.85,
			Cost = { Coins = 200, Stone = 40, Trophies = { EmberCore = 3 } },
		} :: Item,
		CindermawCape = {
			Slot = "Cape",
			Set = "Cindermaw",
			Name = "Scorched Mantle",
			Rarity = "Epic",
			Color = C(30, 26, 26),
			Accent = C(255, 120, 30),
			Text = "Its hem never stops burning. -5% damage",
			DamageTaken = 0.95,
			Cost = { Coins = 120, Wood = 20, Trophies = { EmberCore = 2 } },
		} :: Item,

		-- Rimeclaw, the ice beast of Frostfang Peaks: Frost Shards
		RimeclawHelm = {
			Slot = "Helmet",
			Set = "Rimeclaw",
			Name = "Rimeclaw Hood",
			Rarity = "Epic",
			Color = C(235, 240, 245),
			Accent = C(120, 210, 255),
			Text = "The beast's pelt with its crown of ice. -5% damage",
			DamageTaken = 0.95,
			Cost = { Coins = 140, Wood = 20, Trophies = { FrostShard = 2 } },
		} :: Item,
		RimeclawPlate = {
			Slot = "Armor",
			Set = "Rimeclaw",
			Name = "Frozen Heart Plate",
			Rarity = "Epic",
			Color = C(140, 200, 240),
			Accent = C(235, 240, 245),
			Text = "Glacier ice that never melts. -15% damage",
			DamageTaken = 0.85,
			Cost = { Coins = 200, Stone = 40, Trophies = { FrostShard = 3 } },
		} :: Item,
		RimeclawCape = {
			Slot = "Cape",
			Set = "Rimeclaw",
			Name = "Rimepelt Mantle",
			Rarity = "Epic",
			Color = C(235, 240, 245),
			Accent = C(120, 210, 255),
			Text = "White fur hung with icicles. -5% damage",
			DamageTaken = 0.95,
			Cost = { Coins = 120, Wood = 30, Trophies = { FrostShard = 2 } },
		} :: Item,

		-- The Warden, the ancient stone guardian of the town: Warden's Heart + Storm Horn
		WardenHelm = {
			Slot = "Helmet",
			Set = "Warden",
			Name = "Warden's Visage",
			Rarity = "Legendary",
			Color = C(200, 195, 180),
			Accent = C(60, 230, 200),
			Text = "The guardian's carved face watches over you. -5% damage",
			DamageTaken = 0.95,
			Cost = { Coins = 220, Stone = 40, Trophies = { WardenHeart = 1, StormHorn = 2 } },
		} :: Item,
		WardenChest = {
			Slot = "Armor",
			Set = "Warden",
			Name = "Oathstone Plate",
			Rarity = "Legendary",
			Color = C(200, 195, 180),
			Accent = C(230, 180, 70),
			Text = "Stone wings and the Warden's Heart. -20% damage",
			DamageTaken = 0.8,
			Cost = {
				Coins = 320,
				Stone = 70,
				Trophies = { WardenHeart = 1, StormHorn = 2 },
				Materials = { Crystal = 1 },
			},
		} :: Item,
		WardenCape = {
			Slot = "Cape",
			Set = "Warden",
			Name = "Banner of the Walls",
			Rarity = "Legendary",
			Color = C(35, 60, 160),
			Accent = C(230, 180, 70),
			Text = "The town's banner on your back. -5% damage",
			DamageTaken = 0.95,
			Cost = { Coins = 180, Wood = 30, Trophies = { StormHorn = 2 } },
		} :: Item,
	} :: { [string]: Item },

	SlotOrder = { "Weapon", "Armor", "Shield", "Skin", "Helmet", "Cape", "Amulet", "Ring" },

	-- ===== Legend sets (thread "Luck 5", 30.11) =====
	-- Shown on the "Legend Sets" rack as dressed stands: hold = craft the next missing piece, then
	-- wear / take off the whole set. All numbers are PROPOSALS: tune after a playtest.
	SetOrder = { "Gnarlhorn", "Cindermaw", "Rimeclaw", "Warden" },
	Sets = {
		Gnarlhorn = {
			Name = "Tyrant's Wrath",
			Story = "Worn by the one who felled Gnarlhorn",
			Rarity = "Legendary",
			Color = C(225, 215, 190),
			Accent = C(95, 120, 55),
			Glow = C(255, 170, 40),
			Pieces = { Helmet = "GnarlhornHelm", Armor = "GnarlhornPlate", Cape = "GnarlhornCape" },
			BonusText = "Full set: spikes hurt attackers, heals you out of a fight",
			Bonus = { Color = C(255, 170, 40), Thorns = 0.25, Regen = 0.02 } :: any,
		} :: Set,
		Cindermaw = {
			Name = "Maw of Embers",
			Story = "Forged from Cindermaw's obsidian hide",
			Rarity = "Epic",
			Color = C(40, 34, 34),
			Accent = C(140, 30, 30),
			Glow = C(255, 110, 30),
			Pieces = { Helmet = "CindermawHelm", Armor = "CindermawPlate", Cape = "CindermawCape" },
			BonusText = "Full set: your hits set monsters on fire",
			Bonus = { Color = C(255, 110, 30), BurnShare = 0.3 } :: any,
		} :: Set,
		Rimeclaw = {
			Name = "Heart of Rime",
			Story = "Cut from Rimeclaw's frozen pelt",
			Rarity = "Epic",
			Color = C(235, 240, 245),
			Accent = C(140, 200, 240),
			Glow = C(120, 220, 255),
			Pieces = { Helmet = "RimeclawHelm", Armor = "RimeclawPlate", Cape = "RimeclawCape" },
			BonusText = "Full set: hits slow monsters, every 5th freezes them",
			Bonus = { Color = C(120, 220, 255), SlowSeconds = 1.5, FreezeEvery = 5, FreezeSeconds = 1 } :: any,
		} :: Set,
		Warden = {
			Name = "Oath of the Walls",
			Story = "The town's ancient guardian chose you",
			Rarity = "Legendary",
			Color = C(200, 195, 180),
			Accent = C(35, 60, 160),
			Glow = C(60, 230, 200),
			Pieces = { Helmet = "WardenHelm", Armor = "WardenChest", Cape = "WardenCape" },
			BonusText = "Full set: -10% more damage, heals you out of a fight",
			Bonus = { Color = C(60, 230, 200), DamageTaken = 0.9, Regen = 0.02 } :: any,
		} :: Set,
	} :: { [string]: Set },
	SetPieceOrder = { "Helmet", "Armor", "Cape" }, -- the order the stand crafts them in

	-- Where each worn slot sits (see the Anchor type). Rigged heroes: Head bone = the neck,
	-- UpperTorso bone = mid chest. Fallback = the hidden R15 part's centre.
	Anchors = {
		Helmet = { Bone = "Head", Offset = V(0, 0.43, -0.08), Part = "Head", PartOffset = V(0, 0.05, 0) },
		Armor = { Bone = "UpperTorso", Offset = V(0, 0.42, 0.02), Part = "UpperTorso", PartOffset = V(0, 0.1, -0.05) },
		-- the cape's pivot is its top edge (the hinge), just behind the neck
		Cape = { Bone = "UpperTorso", Offset = V(0, 1.05, 0.45), Part = "UpperTorso", PartOffset = V(0, 0.75, 0.55) },
		-- loot amulets (Gauche 5): a pendant in front of the chest, clear of any chest armor
		Amulet = { Bone = "UpperTorso", Offset = V(0, 0.62, -0.62), Part = "UpperTorso", PartOffset = V(0, 0.3, -0.6) },
	} :: { [string]: Anchor },
	-- Per class (KitName): Scale and Offset per slot. Tank: 5.75 studs and much wider shoulders.
	-- Default + Tank measured on the real hero bodies with the Cindermaw models (fit renders, 30.11);
	-- Archer/Assassin/Mage are still guesses until the Studio check.
	Fits = {
		Default = {},
		Tank = {
			Helmet = { Scale = 1, Offset = V(0, 0.06, -0.03) },
			Armor = { Scale = 0.9, Offset = V(0, -0.35, -0.1) }, -- 1.2 covered his head (Asta 3, 6.12)
			Cape = { Scale = 1, Offset = V(0, -0.35, 0.25) },
		},
		-- No hero body (a place without ServerStorage.Models.Characters): the plain R15 avatar, its
		-- Head / UpperTorso parts. Its head (1.2) is much bigger than the heroes' (0.75), the torso flat.
		Avatar = {
			Helmet = { Scale = 1.6, Offset = V(0, -0.35, 0) }, -- phase 1 helmets sit on the big head (Asta 3, 6.12)
			Armor = { Scale = 0.75, Offset = V(0, -0.5, 0.1) },
			Cape = { Scale = 0.8, Offset = V(0, -0.3, -0.05) },
		},
		-- Archer / Mage: measured with the phase 1 models (Asta 3, 6.12); the old 0.9 plate covered the face
		Archer = {
			Helmet = { Offset = V(0, -0.08, 0) }, -- the Crown sat high on the hair
			Armor = { Scale = 0.7, Offset = V(0, -0.55, 0.05) },
			Cape = { Scale = 0.8, Offset = V(0, -0.3, -0.05) },
		},
		-- same skeleton as the Archer (Asta 3, PR 280 check): the Archer fit verified live; helmet a bit
		-- smaller so the Nasal does not hide the face
		Assassin = {
			Helmet = { Scale = 0.85 },
			Armor = { Scale = 0.7, Offset = V(0, -0.55, 0.05) },
			Cape = { Scale = 0.8, Offset = V(0, -0.3, -0.05) },
		},
		Mage = {
			Armor = { Scale = 0.7, Offset = V(0, -0.55, 0.05) },
			Cape = { Scale = 0.8, Offset = V(0, -0.3, -0.05) },
		},
	} :: { [string]: { [string]: Fit } },
	-- The plain stand-in size per slot when no model is imported yet (and the size a model is scaled
	-- to when it has no WornLooks entry): helmet width, chest width, cape height.
	WornSizes = { Helmet = 1.5, Armor = 2.1, Cape = 3.1, Amulet = 0.5 } :: { [string]: number },
	-- Imported models (ServerStorage.Models.Gear.<id>): the GLBs face +Z, heroes face -Z, so 180.
	WornLooks = {
		CindermawHelm = { Size = 2.0, RotationDegrees = V(0, 180, 0) }, -- skull mask + horns
		CindermawPlate = { Size = 3.4, RotationDegrees = V(0, 180, 0), GlowAt = V(0, 0.15, -0.75) }, -- the eye
		CindermawCape = { Size = 3.1, RotationDegrees = V(0, 180, 0) },
		-- Phase 1 (6.12, CreativeClaw hyper3d-lowpoly), tuned on the Warrior by Asta 3. Helmets face +Z
		-- already (0,0,0) except Gnarlhorn; plates and capes need 180 like the Cindermaw set.
		GnarlhornHelm = { Size = 2.4, RotationDegrees = V(0, 180, 0) },
		GnarlhornPlate = { Size = 3.2, RotationDegrees = V(0, 180, 0), Offset = V(0, -0.15, -0.28) },
		GnarlhornCape = { Size = 3.1, RotationDegrees = V(0, 180, 0), Offset = V(0, 0, 0.3) },
		RimeclawHelm = { Size = 1.25, Offset = V(0, 0.22, 0.03), AvatarOffset = V(0, -0.35, 0) },
		RimeclawPlate = { Size = 2.9, RotationDegrees = V(0, 180, 0), Offset = V(0, -0.1, -0.2) },
		RimeclawCape = { Size = 3.1, RotationDegrees = V(0, 180, 0), Offset = V(0, 0, 0.3) },
		WardenHelm = { Size = 1.5, Offset = V(0, 0.2, 0.05) },
		WardenChest = { Size = 3.1, RotationDegrees = V(0, 180, 0), Offset = V(0, -0.15, -0.22) },
		WardenCape = { Size = 3.1, RotationDegrees = V(0, 180, 0), Offset = V(0, 0, 0.3) },
		-- the 6 base helmets (all 5 tiers of a base share one model, tinted by tier in code)
		HelmetCap = { Size = 1.3, Offset = V(0, 0.15, 0) },
		HelmetNasal = { Size = 1.3, Offset = V(0, 0.15, 0) },
		HelmetHorned = { Size = 1.95, Offset = V(0, 0.2, 0.03) },
		HelmetWinged = { Size = 2.3, Offset = V(0, 0.3, 0.05) },
		HelmetCrown = { Size = 1.2, Offset = V(0, 0.42, 0) },
		HelmetHood = { Size = 1.45, Offset = V(0, 0.22, 0.05) },
		-- Phase 2 (6.12, Meshy t2 + n1, Itay's credits): 13 wearables. Upright, facing -Z as uploaded
		-- (rotation 0). Size = the Warrior's studs across X (armor, amulet) or height (cape); the per-class
		-- numbers are Asta 3's 6.12 fit check, see phase2Fits below.
		ArmorChain = { Size = 2.8 },
		ArmorPlate = { Size = 2.8 },
		ArmorRobe = { Size = 2.6 },
		ArmorScale = { Size = 2.58 },
		ArmorVest = { Size = 2.32 },
		CapeBanner = { Size = 4.2, Offset = V(0, -0.2, 0) }, -- its top touched the hair
		CapeCloak = { Size = 4.2 },
		CapeFeather = { Size = 4.2 },
		CapeFur = { Size = 4.2 },
		-- amulets read too small at 0.6-0.7: longest side 0.9 (Asta 3)
		AmuletHeart = { Size = 0.68 },
		AmuletMoon = { Size = 0.57 },
		AmuletSun = { Size = 0.75 },
		AmuletTooth = { Size = 0.33 },
	} :: { [string]: WornLook },

	-- Models uploaded to Roblox (group-owned, Asta 3, 6.12) that the server loads once at start into
	-- ServerStorage.Models.<ModelsFolder>.<key> when the place does not have them (InsertService,
	-- group-owned places only, like the benchmark rigs). Phase 2 (Meshy) adds swords, shields, armor, capes, amulets.
	ModelLoadTimeout = 20, -- seconds the server waits for the uploaded models at start
	ModelAssets = {
		GnarlhornHelm = 122660293896489,
		GnarlhornPlate = 91778656565287,
		GnarlhornCape = 101533385388573,
		RimeclawHelm = 100313973332042,
		RimeclawPlate = 106864995915422,
		RimeclawCape = 80403523976137,
		WardenHelm = 136229993369212,
		WardenChest = 139424980192826,
		WardenCape = 139167136321502,
		HelmetCap = 86985978872794,
		HelmetNasal = 98957490493094,
		HelmetHorned = 79223593231627,
		HelmetWinged = 116359102466030,
		HelmetCrown = 93988968527526,
		HelmetHood = 105261614680757,
		-- phase 2 (6.12, Meshy): 21 models, all approved
		SwordEmber = 100075834719859,
		SwordStorm = 112241321849073,
		SwordVenom = 99025882858245,
		ShieldHeater = 120107019075598,
		ShieldKite = 81182129068326,
		ShieldRound = 81434323278940,
		ShieldSpiked = 106137773015509,
		ShieldTower = 106704149129525,
		ArmorChain = 81347306497024,
		ArmorPlate = 73409750498490,
		ArmorRobe = 85519162856608,
		ArmorScale = 80854316206935,
		ArmorVest = 88340907602511,
		CapeBanner = 138319261130651,
		CapeCloak = 113112105171394,
		CapeFeather = 92367801260220,
		CapeFur = 122868120845027,
		AmuletHeart = 102516654849259,
		AmuletMoon = 139781140818468,
		AmuletSun = 109640063426125,
		AmuletTooth = 80217183433102,
	} :: { [string]: number },
	-- Loot base -> the model key it wears (one model per base shape, all 5 tiers).
	BaseModels = {
		Cap = "HelmetCap",
		Nasal = "HelmetNasal",
		Horned = "HelmetHorned",
		Winged = "HelmetWinged",
		Crown = "HelmetCrown",
		Hood = "HelmetHood",
		Ember = "SwordEmber",
		Storm = "SwordStorm",
		Venom = "SwordVenom",
		Crest = "ShieldHeater",
		Kite = "ShieldKite",
		Buckler = "ShieldRound",
		Spiked = "ShieldSpiked",
		Tower = "ShieldTower",
		Chain = "ArmorChain",
		Plate = "ArmorPlate",
		Robe = "ArmorRobe",
		Scale = "ArmorScale",
		Vest = "ArmorVest",
		Banner = "CapeBanner",
		Cloak = "CapeCloak",
		Feather = "CapeFeather",
		Fur = "CapeFur",
		HeartGem = "AmuletHeart",
		Moon = "AmuletMoon",
		Sun = "AmuletSun",
		FangCharm = "AmuletTooth",
	} :: { [string]: string },

	-- The cape swings back as you move (client CapeSway): degrees.
	Cape = {
		RestTilt = 6, -- standing still, the cape leans this far out from the back
		RunTilt = 22, -- extra at full run speed (38 threw the stiff imported capes out like a board, Asta 3, 6.12)
		RunSpeed = 16, -- studs/s that counts as full run
		SwayDegrees = 2.5, -- gentle idle sway
		SwaySpeed = 1.6,
		Smooth = 6, -- higher = follows speed changes faster
		MaxDistance = 120, -- studs from the camera; farther capes stop moving
	},
	WornFolder = "WornGear", -- the Model inside the character holding helmet, chest, cape (hidden in 1st person)
	-- Nir 4.12 (live phone: a Mage in loot looked like floating blocks, no body): on a RIGGED hero body
	-- only pieces with an imported model (Models.Gear.<id>) are worn; the code-built stand-ins and loot
	-- looks are left off until those pieces get real models. false = wear the stand-ins again.
	-- Also shields on the back, old chest plates and loot swords in hand (Asta 3, 5.12: a flat yellow
	-- Legendary shield slab on every hero; a loot sword without a model keeps the class weapon).
	HeroWearsImportedOnly = true,
	WashTag = "GearTierWash", -- tag on every tier-wash Highlight (client TierWash keeps only the nearest few on)
	WashBudget = { Owners = 4, MaxDistance = 90, Interval = 0.5 }, -- 4 heroes / items x up to 6 Highlights < 31
	CapeTag = "GearCapeHinge", -- CollectionService tag on each cape's hinge weld (client sways it)

	-- ===== Real 3D models (thread "Henry 3", 30.11) =====
	-- Imported models live in ServerStorage.Models.<ModelsFolder>.<item id>, e.g. Models.Gear.EmberEdge.
	-- Drop the imported MeshPart (or a Model holding it) there as is: GearModels turns it upright
	-- (longest side = up), scales it to Length and puts the pivot at the grip. A missing model = the
	-- plain parts from before, so the game never breaks. A Model that already has a PrimaryPart is used
	-- as prepared (pivot = grip, weapon along +Y; shield centre, front toward -Z) and only scaled.
	-- Swords: in the warrior's hand (replacing the look of Stormrend, its swing kept) + on the rack.
	-- Other classes keep their own weapon with the glow + power (no models for them yet).
	-- Shields: on everyone's back + on the rack.
	ModelsFolder = "Gear",
	-- Extra turn of the sword in the hand, around the grip (degrees, X Y Z). The rest grip hides most
	-- of the blade behind the body from the normal camera (Asta 29.11): tune this in Studio.
	-- Studio 30.11 (Asta 3): X tilts the blade forward / back (-30 = forward, clear of the body; +30 put
	-- it along the head and backward mid-swing). Z swings it out sideways so it shows from the behind
	-- camera: -25 verified (Asta 3, 30.11: visible from behind at rest and on every swing; +25 hid it).
	-- Plain R15 hand only: rigged heroes use the rig grip with no extra tilt (GearService.dressSword).
	HeldRotationDegrees = Vector3.new(-30, 0, -25),
	-- Auto grip (GearGrip, Nir 4.12): a NEW sword needs no grip numbers. At server start its handle
	-- is measured from the mesh and used when a Look has no GripShare / Flip of its own. Swords that
	-- already have hand-tuned numbers keep them (the measurement is only printed next to them as an
	-- audit: Asta 3's check showed it can't yet be trusted over a person's eye on every shape).
	-- A measured grip with a handle under MinHandleShare, or unsure which end is up, is not used.
	-- KNOWN LIMIT (Asta 3, 4.12): the up/down guess still reads Dawnbreaker and Frostbite (wide guards)
	-- upside down. So every NEW sword gets one in-hand look in Studio; if it is held by the blade, add
	-- Flip = true to its Look (one word, no other numbers needed).
	AutoGrip = {
		Enabled = true,
		Bins = 60, -- slices along the blade
		NarrowShare = 0.45, -- a slice narrower than this share of the widest slice counts as handle
		MaxGuardShare = 0.45, -- the guard must be in this share of the length from the pommel
		MinHandleShare = 0.15, -- a narrower run shorter than this is not a handle: fall back
		EndShare = 0.2, -- up/down: compare the median width of this share at each end
		GripBelowGuard = 0.3, -- the hand's centre sits this far below the guard (studs)
		SureRatio = 1.25, -- the blade half must be this much wider than the pommel half to trust "up"
		WarnDiff = 0.04, -- flag when the measured grip differs this much from the old hand-tuned one
	},
	-- Look.EyeAt: a small light + a soft glint at that point of the blade (rack and hand).
	-- Stronger after the phone night check (Asta 3, 30.11: the first glint was too small to see).
	Eye = { Range = 7, Brightness = 4, GlintRate = 4, GlintSize = 0.8, GlintBrightness = 3 },
	-- Rack models: the name label floats this many studs above the model's top.
	LabelGap = 1.2,
	-- Where the shield model sits on the back (from the torso centre; +Z = behind the hero).
	ShieldBack = { Offset = Vector3.new(0.1, 0.25, 0.6), RollDegrees = 12 },
	-- with a cape on, the shield sits this much farther out, over the cape (thread "Gauche 5")
	ShieldOverCape = 0.65,
	-- thick capes (model key) push the Tank's back shield out more, or the cape swallows it (Asta 3, PR 281)
	ShieldCapeExtra = { CapeFur = 0.65, CapeFeather = 0.6 } :: { [string]: number }, -- every class
	-- the small-bodied classes' capes are shorter (3.2-3.4 vs 4.2): only a fraction of the extra (Mage measured)
	ShieldCapeClassScale = { Mage = 0.15, Archer = 0.15, Assassin = 0.15 } :: { [string]: number },
	ShieldTankCapeExtra = { CapeFur = 0.35, CapeFeather = 0.35 } :: { [string]: number }, -- Tank: added on top (its cape sits farther back)
	-- Per item. Length = studs along the longest side (swords 3.8, Asta 29.11; shields 2.4).
	-- GripShare = where the grip centre is, as a share of the length from the pommel (13-17%).
	-- Flip = the import came in upside down; RotationDegrees = a turn around the upright axis only
	-- (e.g. 0,180,0 when a shield shows its back; tilting the long side would move the grip). Out = extra studs away from the back
	-- so it does not clip (Asta 29.11). Emissive = glow strength of the model's own texture at night:
	-- the whole texture glows, so bright blades get a low value (else they shine like lamps, Asta 29.11).
	Looks = {
		EmberEdge = { Length = 3.8, GripShare = 0.15, Emissive = 1 },
		Frostbite = { Length = 3.8, GripShare = 0.15, Emissive = 0.2 },
		Bloodfang = { Length = 3.8, GripShare = 0.15, Emissive = 0.2 },
		Stormcaller = { Length = 3.8, GripShare = 0.15, Emissive = 0.2 },
		Dawnbreaker = { Length = 3.8, GripShare = 0.13, Emissive = 0.3 },
		-- showcase greatsword: longer; dark stone blade, so the lava cracks can glow strongly
		-- the imported mesh (no PrimaryPart) already shows its flat face to the gate: no RackYawDegrees
		-- (90 turned it edge-on, Asta 3 re-check 30.11)
		CindermawJaw = { Length = 4.2, GripShare = 0.19, Emissive = 0.8, EyeAt = 0.38 },
		-- 3 Legendary loot swords (thread "Gauche 5", 1.12): CreativeClaw nano-banana-2 concepts (30.11) made
		-- into 3D by hyper3d-lowpoly. Each one is the weapon of a legend set's monster / the town's Warden.
		-- Grip and eye points measured on the concept art (share of the length from the pommel).
		L_Fang_Legendary = { Length = 4.2, GripShare = 0.17, Emissive = 0.3, EyeAt = 0.38 }, -- amber gem
		-- its flat face points the other way from the other two (thin from the side, Asta 3 01.12):
		-- turned a quarter; longer; less night glow (it washed out white)
		L_Titan_Legendary = {
			Length = 4.6,
			GripShare = 0.16,
			Emissive = 0.1,
			RotationDegrees = V(0, 90, 0),
			EyeAt = 0.36, -- the stone face's teal eyes
			EyeColor = C(60, 230, 210),
		},
		L_Frost_Legendary = {
			Length = 4.2,
			GripShare = 0.19,
			Emissive = 0.3,
			EyeAt = 0.45, -- the frozen heart
			EyeColor = C(150, 235, 255),
		},
		OakBuckler = { Length = 2.4, Out = 0.44, Emissive = 0.15 },
		StoneWard = { Length = 2.4, Out = 0.24, Emissive = 0.25 },
		StormAegis = { Length = 2.4, Out = 0.25, Emissive = 0.3 },
		-- Phase 2 loot models, one per base shape (tier tint in GearModels). Swords: blade up as uploaded,
		-- longest side 4.0 on the Warrior (Asta 3, 6.12). Shields hang on the back like the other shields.
		SwordEmber = { Length = 4.0, GripShare = 0.14, Flip = false, Emissive = 0.3, Raw = true },
		SwordStorm = { Length = 4.0, GripShare = 0.14, Flip = false, Emissive = 0.3, Raw = true },
		SwordVenom = { Length = 4.0, GripShare = 0.14, Flip = false, Emissive = 0.3, Raw = true },
		ShieldHeater = { Length = 2.4, Out = 0.45, Emissive = 0.15, Raw = true },
		ShieldKite = { Length = 2.5, Out = 0.6, Emissive = 0.15, Raw = true },
		ShieldRound = { Length = 2.2, Out = 0.45, Emissive = 0.15, Raw = true },
		ShieldSpiked = { Length = 2.2, Out = 0.45, Emissive = 0.15, Raw = true },
		ShieldTower = { Length = 2.8, Out = 0.45, Emissive = 0.15, Raw = true },
	} :: { [string]: Look },

	-- Skin auras: particles around the hero + a trail behind. Low rates for phones.
	Auras = {
		Leaves = { Rate = 6, Size = 0.35, Speed = 1.5, Lifetime = 1.6, Spread = 180, Light = 0 },
		Embers = { Rate = 10, Size = 0.25, Speed = 3, Lifetime = 1.0, Spread = 25, Light = 1 },
		Snow = { Rate = 8, Size = 0.3, Speed = 0.8, Lifetime = 2.0, Spread = 180, Light = 0.3 },
		Sparks = { Rate = 8, Size = 0.2, Speed = 5, Lifetime = 0.4, Spread = 180, Light = 1 },
		Gold = { Rate = 10, Size = 0.3, Speed = 1.2, Lifetime = 1.4, Spread = 180, Light = 1 },
	},

	Text = {
		Crafted = "Crafted {name}! It is equipped",
		Equipped = "Equipped {name}",
		Removed = "Took off {name}",
		Missing = "You still need: {missing}",
		NotLoaded = "Your bag is still loading, try again in a moment",
		NeedLevel = "Reach hero level {level} to craft {name}",
		Unlock = "Armory: {rarity} gear",
		BarrierUp = "Barrier ready",
		SetOn = "Wearing {name}! {bonus}",
		SetOff = "Took off {name}",
		SetDone = "{name} complete! {bonus}",
	},
}

-- Hero level needed to craft this item, or nil when hero levels are not in the game.
function GearConfig.levelFor(item: Item): number?
	local config = (script.Parent :: Instance):FindFirstChild("LevelConfig")
	if not config then
		return nil
	end
	local need = item.MinLevel or GearConfig.MinLevelByRarity[item.Rarity] or 1
	return if need > 1 then need else nil
end

-- The Models.Gear key of an item: its loot base's shared model, else its own id.
function GearConfig.modelKey(id: string): string
	local item = GearConfig.Items[id]
	local base = if item then (item :: any).Base else nil
	return (if base then GearConfig.BaseModels[base] else nil) or id
end

-- The held-item look of an item: its own entry, else its loot base's shared model entry.
function GearConfig.lookFor(id: string): Look?
	return GearConfig.Looks[id] or GearConfig.Looks[GearConfig.modelKey(id)]
end

-- Phase 2 per-class fits (Asta 3, 6.12, measured on the real rigs): offsets are TOTAL from the
-- UpperTorso bone. Armor / amulet pivot = the piece's centre; a cape pivots at its top edge (the hinge),
-- so its offset is the centre fit + half the cape's height. Scale is relative to the Warrior size.
local function phase2Fits()
	local armor = {
		Warrior = { 1, V(0, 0.1, 0) },
		Mage = { 2.6 / 2.8, V(0, 0.4, 0) },
		Archer = { 2.2 / 2.8, V(0, 0.5, 0) },
		Assassin = { 2.4 / 2.8, V(0, 0.2, 0) },
		Tank = { 2.7 / 2.8, V(0, 0.15, 0) }, -- 2.9 was bulky, the shoulder pad showed (Asta 3, PR 281)
	}
	local capeCentre = {
		Warrior = { 4.2, V(0, -0.8, 0.9) },
		Mage = { 3.4, V(0, -0.2, 0.75) },
		Archer = { 3.2, V(0, -0.2, 0.7) },
		Assassin = { 3.2, V(0, -0.2, 0.6) },
		Tank = { 4.4, V(0, -0.5, 0.95) },
	}
	local amulet = {
		Warrior = V(0, 0.4, -0.9),
		Mage = V(0, 0.75, -0.8),
		Archer = V(0, 0.9, -0.62),
		Assassin = V(0, 0.65, -0.72),
		Tank = V(0, 0.8, -1.1),
	}
	local function fits(slot: { [string]: any }, build: (any) -> { Scale: number, Offset: Vector3 })
		local out = {}
		for kit, v in slot do
			out[kit] = build(v)
		end
		return out
	end
	local armorFits = fits(armor, function(v)
		return { Scale = v[1], Offset = v[2] }
	end)
	local function capeFit(wideTank: boolean, backTank: boolean)
		return fits(capeCentre, function(v)
			local fit: any = { Scale = v[1] / 4.2, Offset = v[2] + V(0, v[1] / 2, 0) }
			if wideTank and v[1] == 4.4 then
				fit.ScaleX = 1.5 -- the Tank's back is about 4 wide, the cape 2.7 (Asta 3, PR 281 check)
			end
			if backTank and v[1] == 4.4 then
				fit.Offset += V(0, 0, 0.35) -- clears the Tank's own back rods (Fur / Feather only)
			end
			return fit
		end)
	end
	local wideBack = capeFit(true, true)
	local wide = capeFit(true, false)
	local plain = capeFit(false, false)
	local amuletFits = fits(amulet, function(v)
		return { Scale = 1, Offset = v }
	end)
	for _, key in { "ArmorChain", "ArmorPlate", "ArmorRobe", "ArmorVest" } do
		(GearConfig.WornLooks[key] :: any).ClassFits = armorFits
	end
	-- Scale armor is the bulkiest shell: on the slim Mage it read as a barrel (Nir, 6.12). Only the Mage
	-- gets a smaller, narrower fit; the other classes keep the shared numbers. Starting guess, Asta tunes.
	local scaleFits = table.clone(armorFits)
	scaleFits.Mage = { Scale = 2.15 / 2.8, ScaleX = 0.9, ScaleZ = 0.8, Offset = V(0, 0.4, 0.15) }
	-- Archer / Assassin shells are as deep as the Mage's was (Asta, PR 290): same depth cut, own width
	-- depth / back shift tuned by Asta's recheck: Archer 0.8 / 0.1, Assassin 0.72 / 0.15
	for kit, cut in { Archer = { 0.8, 0.1 }, Assassin = { 0.72, 0.15 } } do
		local base = scaleFits[kit]
		scaleFits[kit] = { Scale = base.Scale, ScaleZ = cut[1], Offset = base.Offset + V(0, 0, cut[2]) }
	end
	local scaleLook: any = GearConfig.WornLooks.ArmorScale
	scaleLook.ClassFits = scaleFits
	for _, key in { "CapeFeather", "CapeFur" } do
		local look: any = GearConfig.WornLooks[key]
		look.ClassFits = wideBack
	end
	local cloak: any = GearConfig.WornLooks.CapeCloak
	cloak.ClassFits = wide
	local banner: any = GearConfig.WornLooks.CapeBanner
	banner.ClassFits = plain
	for _, key in { "AmuletHeart", "AmuletMoon", "AmuletSun", "AmuletTooth" } do
		(GearConfig.WornLooks[key] :: any).ClassFits = amuletFits
	end
end
phase2Fits()

-- the 170 loot items (thread "Gauche 5") join the crafted ones
require(script.Parent.GearLootConfig).inject(GearConfig.Items :: any)

return GearConfig
