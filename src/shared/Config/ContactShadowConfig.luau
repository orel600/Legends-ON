--!strict
-- Contact shadows (Nir 5.12, "looks better" idea 2): a soft dark patch on the ground where trees, rocks,
-- walls, houses and crates meet it, the fake ambient-occlusion top Roblox RPGs use so things look like
-- they SIT on the ground instead of being pasted onto it. Phones at low graphics draw no real shadows
-- at all, so without this every rock and wall base is a hard bright seam.
-- Client ContactShadows builds them once (static, no per-frame cost) from the parts' names below, and
-- only the ones near the camera are shown. Image: the soft round glow already in the game (T_Glow,
-- the same one GroundShadowConfig.Soft uses), tinted black: no upload.

export type Kind = {
	-- the patch reaches this many studs past the object's footprint on every side
	Spread: number,
	-- and is at least this many times the footprint (round things: trunks, rocks)
	Scale: number,
	-- decal transparency at the centre (1 = invisible). Overlapping patches darken, so keep it light.
	Transparency: number,
	-- largest footprint (studs) that still gets a patch; bigger is a cliff or a hill, not a prop
	MaxFootprint: number,
}

local ContactShadowConfig = {
	Enabled = true,

	Texture = "rbxassetid://92499677428140", -- T_Glow (white circle, alpha fades to the edge)
	Lift = 0.08, -- studs above the ground hit (above flat ground decor, under feet)

	-- Workspace folders that are scanned (the arena is Orel's and is left alone).
	Folders = { "Town", "WildLands", "WorldZones", "WorldDiscovery", "WorldRoads", "WorldScenery", "Gathering" },

	-- Part name -> kind. Only these get a patch, and only where their bottom touches the ground.
	Names = {
		Trunk = "Tree",
		-- (no Stump: a gather tree's stump stays after a chop and its patch looked like the tree was still there)
		Rock = "Rock",
		RockChunk = "Rock",
		Crag = "Rock",
		Basalt = "Rock",
		Obsidian = "Rock",
		FrostRock = "Rock",
		RimRock = "Rock",
		StandingStone = "Rock",
		Boulder = "Rock",
		ShellNorth = "Rock", -- gather rocks: their four lower shells
		ShellEast = "Rock",
		ShellSouth = "Rock",
		ShellWest = "Rock",
		Wall = "Wall",
		Walls = "Wall", -- house bodies
		Plinth = "Wall",
		Footing = "Wall",
		PillarStone = "Wall",
		Pillar = "Wall",
		Column = "Wall",
		Cliff = "Wall",
		Crate = "Prop",
		DisplayCrate = "Prop",
		Barrel = "Prop",
		Sack = "Prop",
		Log = "Prop",
		LogSeat = "Prop",
		TentPanel = "Prop",
		OldTent = "Prop",
	} :: { [string]: string },
	-- Names that only count inside one folder (Body is also a creature's body): name -> folder name
	NamesInFolder = {
		Body = "Walls", -- town wall towers
	} :: { [string]: string },

	Kinds = {
		Tree = { Spread = 1.4, Scale = 2.4, Transparency = 0.3, MaxFootprint = 12 },
		Rock = { Spread = 1.2, Scale = 1.3, Transparency = 0.35, MaxFootprint = 30 },
		Wall = { Spread = 1.6, Scale = 1, Transparency = 0.18, MaxFootprint = 400 }, -- Asta 5.12: 0.3 was only 4-6% darker
		Prop = { Spread = 0.7, Scale = 1.2, Transparency = 0.4, MaxFootprint = 12 },
	} :: { [string]: Kind },

	-- By the ground material under a patch (Nir 5.12: hardly visible on Frostfang snow and Ember lava
	-- rock): Darken x the transparency (lower = darker), Grow x the width (and length of round ones),
	-- TreeMin = a tree's patch is at least this wide (studs) so it reaches past a pine's lowest needles.
	GroundBoost = {
		Snow = { Darken = 0.55, Grow = 1.35, TreeMin = 9 },
		Ice = { Darken = 0.55, Grow = 1.35, TreeMin = 8 },
		Basalt = { Darken = 0.4, Grow = 1.4, TreeMin = 6 },
		CrackedLava = { Darken = 0.4, Grow = 1.4, TreeMin = 6 },
	} :: { [string]: { Darken: number, Grow: number, TreeMin: number } },

	-- A long object (walls, cliffs, logs) gets a row of overlapping patches along its length, each
	-- this many times as long as the band is wide, instead of one stretched oval that thins at the ends.
	SegmentAspect = 2.4,
	SegmentStep = 0.7, -- patches start this share of a patch length apart (the rest overlaps)
	DedupeStuds = 1.5, -- one patch per this-size spot on the ground
	LongAspect = 2, -- length / width above this = long

	-- The object's bottom must be within this of the ground under it (studs), else it floats or is
	-- stacked on something else (merlons, roofs) and gets nothing.
	MaxGap = 0.9,
	MinHeight = 0.8, -- flatter things (planks, rugs) cast nothing; a house footing (1 stud) does
	-- the ground part must reach this far past the patch's centre (studs, at most): no patch hanging off
	-- a plinth, a step or a house footing's narrow lip
	EdgeMarginMax = 1.2,

	-- Shown only near the camera, by grid cell; the rest are parked (no draw cost).
	CellStuds = 48,
	Pc = { Range = 220 },
	Phone = { Range = 110 }, -- same as GroundShadowConfig.Phone
	UpdateSeconds = 0.5,
	-- the world builds on the server after you join: first scan after this; later parts are picked up as
	-- they are added, and a scanned folder that appears late is checked every RescanSeconds
	FirstScanSeconds = 3,
	RescanSeconds = 4,
}

return ContactShadowConfig
