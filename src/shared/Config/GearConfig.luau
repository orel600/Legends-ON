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
	Slot: string, -- "Weapon" | "Armor" | "Shield" | "Skin"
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
	Aura: string?, -- "Leaves" | "Embers" | "Snow" | "Sparks" | "Gold"
}

export type Look = {
	Length: number,
	GripShare: number?, -- swords only
	Flip: boolean?,
	Out: number?, -- shields only
	Emissive: number?,
	RotationDegrees: Vector3?, -- extra turn if the auto-upright guessed wrong
	EyeAt: number?, -- swords: a glowing point (the eye in the guard), share of the length from the pommel
	RackYawDegrees: number?, -- rack only: turn around the upright axis so the flat face meets the viewer
}

local C = Color3.fromRGB
local V = Vector3.new

local GearConfig = {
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
		Common = { Label = "Common", Color = C(200, 200, 200) },
		Rare = { Label = "Rare", Color = C(80, 150, 255) },
		Epic = { Label = "Epic", Color = C(190, 90, 255) },
		Legendary = { Label = "Legendary", Color = C(255, 190, 40) },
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
				Label = "Armor",
				Origin = V(-37, 0, 34.5),
				Yaw = 90,
				Items = { "Leafguard", "Hornplate", "WardenPlate" },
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
	} :: { [string]: Item },

	SlotOrder = { "Weapon", "Armor", "Shield", "Skin" },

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
	HeldRotationDegrees = Vector3.new(-30, 0, -25),
	-- Look.EyeAt: a small light + a soft glint at that point of the blade (rack and hand).
	-- Stronger after the phone night check (Asta 3, 30.11: the first glint was too small to see).
	Eye = { Range = 7, Brightness = 4, GlintRate = 4, GlintSize = 0.8, GlintBrightness = 3 },
	-- Rack models: the name label floats this many studs above the model's top.
	LabelGap = 1.2,
	-- Where the shield model sits on the back (from the torso centre; +Z = behind the hero).
	ShieldBack = { Offset = Vector3.new(0.25, -0.1, 0.6), RollDegrees = 12 },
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
		OakBuckler = { Length = 2.4, Out = 0.44, Emissive = 0.15 },
		StoneWard = { Length = 2.4, Out = 0.24, Emissive = 0.25 },
		StormAegis = { Length = 2.4, Out = 0.25, Emissive = 0.3 },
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

return GearConfig
