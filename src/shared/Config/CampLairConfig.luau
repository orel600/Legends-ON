--!strict
-- Camp lairs (Yuno 2, Nir 1.12): set dressing that turns each WildConfig camp into a lair that tells
-- a story (bones, nests, totems, loot, zone ice / embers) plus a raised "leader's spot" where a pack
-- leader can stand. Look only: CampLairs (server) dresses the camp models WildService already built,
-- it never spawns, moves or changes a creature.
-- Layout rules (all in studs from the camp centre, angles in degrees, 0 = +X, 90 = +Z):
--   * WildService's own campsite: fire at 0, tents at 35 and 160 (r 9), banner pole near 220 (r 9),
--     creatures spawn on a ring of r 9 (WildConfig.SpawnRadius).
--   * Nothing collidable inside FightRing; everything stays inside MaxRadius (world props keep
--     WorldZonesConfig.PropClear = 22 away from camp centres).
-- Theme of each camp by its WildConfig Id. A camp without an entry gets the plain "Forest" lair.

export type Theme = "Forest" | "Frost" | "Lava"

-- Story = which story pieces the camp gets (CampLairs builds each one):
--   Den        gnawed-bone pile, a hollow-log den and a straw nest      (Biter Den)
--   Bog        murky pools, reeds, glowing mushrooms and an egg clutch   (Spitter Bog)
--   Caravan    a raided cart with spilled crates and a broken wheel      (Charger Ridge)
--   Ritual     dead tree with a hanging cage, purple fungi, rune stones  (Rotting Grove)
--   Arena      standing stones, a chain post, shields of fallen heroes   (Brute's Hollow)
--   IcePack    ice crystals, frozen bones, hide racks, snow drifts       (Icehowl Pack)
--   Spire      a tall ice spire and a hero frozen in the ice              (Frozen Spire)
--   Cinder     obsidian spikes, ember cracks, a nest of glowing eggs     (Cinder Nest)
--   Throne     obsidian throne with lava runnels and skull braziers      (Magma Throne)
export type Lair = {
	Theme: Theme,
	Story: { string },
	LeaderYaw: number, -- where the leader's dais stands (degrees around the camp)
	Loot: boolean?, -- a hoard (coins, a chest, a dropped sword) beside the leader's dais
}

local C = Color3.fromRGB

local CampLairConfig = {
	FightRing = 12, -- nothing collidable closer than this to the camp centre
	MaxRadius = 21,
	LeaderRadius = 14.5, -- the dais centre, from the camp centre
	DaisHeight = 0.9, -- two low steps (a humanoid walks up them)
	DaisDiameter = 7,
	-- The glow ring on the dais: a pack leader's rarity tints it. Lucky 2 (packs) can set the dais
	-- attribute LeaderRarity to one of these names while a leader is up; nil = the camp's own colour.
	RarityColors = {
		Common = C(200, 200, 200),
		Uncommon = C(90, 200, 90),
		Rare = C(70, 140, 255),
		Epic = C(170, 80, 230),
		Legendary = C(255, 170, 40),
		Boss = C(230, 40, 40),
	} :: { [string]: Color3 },
	RingTransparency = 0.35,

	Palette = {
		Bone = C(226, 218, 196),
		BoneOld = C(196, 184, 156),
		Wood = C(92, 66, 44),
		WoodDark = C(64, 46, 32),
		Straw = C(196, 168, 96),
		Stone = C(118, 116, 110),
		StoneDark = C(78, 76, 74),
		Moss = C(84, 112, 58),
		Gold = C(240, 192, 60),
		Iron = C(96, 98, 104),
		Leather = C(110, 76, 50),
		-- frost
		Snow = C(236, 242, 250),
		Ice = C(160, 214, 245),
		IceDeep = C(96, 160, 220),
		Fur = C(214, 206, 190),
		-- lava
		Obsidian = C(36, 30, 36),
		Ash = C(70, 62, 60),
		Ember = C(255, 110, 30),
		EmberHot = C(255, 190, 70),
		-- bog / ritual glow
		BogWater = C(70, 96, 56),
		Spore = C(150, 255, 120),
		Rune = C(190, 110, 255),
	},

	-- Zone camps recolour WildService's own clearing and tents to fit the zone.
	Retint = {
		Frost = { Clearing = C(222, 230, 240), ClearingMaterial = Enum.Material.Snow, Tent = C(214, 206, 190) },
		Lava = { Clearing = C(58, 50, 48), ClearingMaterial = Enum.Material.Basalt, Tent = C(70, 46, 36) },
	},

	-- Night glow colours (client TownLife "TownNightGlow": Neon after dusk, no PointLight on phones).
	TorchNight = C(255, 120, 40), -- deep orange: Neon brightens it (255,160,70 read as yellow)
	FrostNight = C(150, 220, 255),

	Camps = {
		WolfDen = { Theme = "Forest", Story = { "Den" }, LeaderYaw = 290 },
		Bog = { Theme = "Forest", Story = { "Bog" }, LeaderYaw = 290 },
		Ridge = { Theme = "Forest", Story = { "Caravan" }, LeaderYaw = 290, Loot = true },
		Grove = { Theme = "Forest", Story = { "Ritual" }, LeaderYaw = 290 },
		Hollow = { Theme = "Forest", Story = { "Arena" }, LeaderYaw = 290, Loot = true },
		Icehowl = { Theme = "Frost", Story = { "IcePack" }, LeaderYaw = 290 },
		FrozenSpire = { Theme = "Frost", Story = { "Spire" }, LeaderYaw = 70, Loot = true }, -- other side than Icehowl (Studio 1.12: the two looked alike)
		CinderNest = { Theme = "Lava", Story = { "Cinder" }, LeaderYaw = 290 },
		MagmaThrone = { Theme = "Lava", Story = { "Throne" }, LeaderYaw = 290, Loot = true },
	} :: { [string]: Lair },
}

return CampLairConfig
