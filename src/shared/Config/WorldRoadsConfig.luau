--!strict
-- World roads (Nero 3, Nir 1.12: "make walking between the zones feel like a journey, not empty grass").
-- Open world only (Nir's area). Server WorldRoadsService builds, once at start:
--   * Roads: smooth curves through the Points below. Dirt cart tracks with wheel ruts in the meadow,
--     packed-snow sled tracks with snow poles in Frostfang Peaks, basalt flagstones with glowing
--     cracks in the Ember Wastes, and the overgrown "Old Warden Road" between the two zone gates.
--     The roads form a ring around the town: out of the gate, east past Watcher's Tower to the peaks,
--     west past the Travelers' Rest to the wastes, and the old road joining the two gates.
--   * Borders: snow creeping onto the grass before the peaks, scorched grass before the wastes.
--   * Roadside landmarks with a story: the crossroads signpost, Warden milestones, the Travelers'
--     Rest campfire, a merchant cart the beasts got to, the burnt watchpost at the edge of the
--     wastes, the broken Warden arch on the old road and a plank bridge over a frozen stream.
-- Forest trees and zone props standing on a road or a landmark are removed at start (gathering
-- nodes, camps and discovery spots are never touched: the routes keep clear of them).
-- Everything is anchored; road surfaces and small decor have no collision, shadow, touch or query.
-- Axes as TownConfig: +Z north, -Z south (town gate). Ground top y = 0.1. All numbers are PROPOSALS.

local C = Color3.fromRGB
local V = Vector2.new

export type Style = {
	Color: Color3,
	Material: Enum.Material,
	Jitter: number, -- 0..255 colour wobble per segment (low-poly patchwork)
	Ruts: { Color: Color3, Width: number, Offset: number }?, -- two tracks, Offset = share of the half width
	Crack: { Color: Color3, Every: number }?, -- a glowing crack every N segments (Neon)
	Edge: "Stones" | "SnowPoles" | "Shards" | "Moss",
	EdgeEvery: number, -- studs between edge pieces (each side alternates)
	Gaps: number?, -- 0..1 share of segments left out (a broken old road)
}

export type Road = {
	Id: string,
	Style: string, -- key of Styles
	Width: number,
	Points: { Vector2 }, -- x/z ground points, walked in order (a Catmull-Rom curve passes through all)
	Milestones: boolean?,
}

local WorldRoadsConfig = {
	FolderName = "WorldRoads",
	Top = 0.2, -- road surface top (as the town's road past the bridge); grass top is 0.1
	Step = 7, -- studs between curve samples
	MaxSegment = 28, -- straight stretches merge into segments up to this long
	MergeDegrees = 3, -- ...while the curve turns less than this per sample
	ClearMargin = 4, -- forest trees / zone props closer than half width + this to a road are removed
	-- Phones share the server's world, so detail is one knob for all: 1 = full, 0.5 = half the edge
	-- pieces, border patches and milestones (the roads and landmarks stay).
	Density = 1,
	Seed = 1203,

	Styles = {
		Dirt = {
			Color = C(134, 104, 72), -- TownConfig.Palette.Dirt: the road past the bridge
			Material = Enum.Material.Ground,
			Jitter = 6,
			Ruts = { Color = C(108, 82, 56), Width = 0.9, Offset = 0.42 },
			Edge = "Stones",
			EdgeEvery = 11,
		},
		Snow = {
			Color = C(198, 210, 226), -- trodden snow, a shade greyer and bluer than the zone's ground
			Material = Enum.Material.Snow,
			Jitter = 4,
			Ruts = { Color = C(160, 178, 204), Width = 0.7, Offset = 0.35 }, -- sled runners
			Edge = "SnowPoles",
			EdgeEvery = 22,
		},
		Ash = {
			Color = C(122, 108, 100), -- worn basalt flagstones, clearly lighter than the scorched ground (Studio 1.12)
			Material = Enum.Material.Slate,
			Jitter = 10,
			Crack = { Color = C(255, 118, 40), Every = 3 },
			Edge = "Shards",
			EdgeEvery = 12,
		},
		Old = {
			Color = C(132, 128, 116), -- worn Warden paving, broken and grown over
			Material = Enum.Material.Cobblestone,
			Jitter = 12,
			Edge = "Moss",
			EdgeEvery = 11,
			Gaps = 0.18,
		},
	} :: { [string]: Style },

	-- The crossroads lies at the south end of the town's road (it ends at z -283).
	Roads = {
		{ -- the town road on to the crossroads
			Id = "GateRoad",
			Style = "Dirt",
			Width = 12,
			Points = { V(0, -280), V(0, -292) },
		},
		{ -- east around the walls, past the woodcutters and the quarry, Watcher's Tower, up to the peaks
			Id = "EastRoad",
			Style = "Dirt",
			Width = 10,
			Points = {
				V(0, -292),
				V(48, -296),
				V(96, -280),
				V(146, -262),
				V(212, -236),
				V(238, -170),
				V(242, -96),
				V(222, -30),
				V(188, 30),
				V(186, 66),
				V(168, 92),
				V(146, 158),
				V(98, 214),
				V(44, 246),
				V(0, 262),
			},
			Milestones = true,
		},
		{ -- west past the Biter Den's edge and the Travelers' Rest to the Ember Wastes gate
			Id = "WestRoad",
			Style = "Dirt",
			Width = 10,
			Points = {
				V(0, -292),
				V(-48, -298),
				V(-102, -302),
				V(-138, -290),
				V(-162, -254),
				V(-196, -226),
				V(-216, -206),
				V(-224, -176),
				V(-235, -118),
				V(-248, -64),
				V(-250, -22),
				V(-262, 0),
			},
			Milestones = true,
		},
		{ -- the overgrown Warden road between the two zone gates
			Id = "OldRoad",
			Style = "Old",
			Width = 8,
			Points = {
				V(-262, 0),
				V(-246, 34),
				V(-234, 82),
				V(-212, 136),
				V(-172, 202),
				V(-112, 238),
				V(-50, 256),
				V(0, 262),
			},
		},
		{ -- through the Frostfang gate north to the Frozen Titan
			Id = "FrostTrail",
			Style = "Snow",
			Width = 8,
			Points = {
				V(0, 262),
				V(2, 300),
				V(-4, 340),
				V(-6, 382),
				V(7, 420),
				V(-28, 458),
				V(-46, 480),
			},
		},
		{ -- through the Ember gate, south of the Cinder Nest, to the Ashen Forge
			Id = "AshTrail",
			Style = "Ash",
			Width = 8,
			Points = {
				V(-262, 0),
				V(-272, -2),
				V(-284, -16),
				V(-284, -54),
				V(-310, -124),
				V(-370, -132),
				V(-410, -118),
			},
		},
	} :: { Road },

	-- Warden milestones beside the dirt roads: every Spacing studs, skipping near landmarks.
	Milestone = {
		Spacing = 130,
		Side = 1, -- +1 = right of the walking direction
		Offset = 2.2, -- studs beyond the road edge
		KeepFrom = 24, -- no milestone this close to a landmark spot
		RuneDay = C(82, 118, 160), -- carved Warden blue, visible by day
		RuneNight = C(90, 170, 255), -- deeper blue: paler read as white under bloom (Studio 1.12) -- the Warden blue, after dusk
	},

	-- Border dressing (meadow side mostly, a little onto the zone): flat patches, denser nearer the zone.
	Borders = {
		{
			Id = "FrostEdge",
			Kind = "Snow",
			-- x/z box; Toward = the side the zone is on (density grows toward it)
			Min = V(-160, 206),
			Max = V(160, 272),
			Toward = "North",
			Patches = 64,
			Rocks = 8,
		},
		{
			Id = "EmberEdge",
			Kind = "Scorch",
			Min = V(-276, -160),
			Max = V(-200, 160),
			Toward = "West",
			Patches = 46,
			Rocks = 9, -- charred stumps here
		},
	},
	BorderLook = {
		Snow = { C(238, 244, 250), C(222, 232, 244), C(210, 224, 240) },
		SnowMaterial = Enum.Material.Snow,
		Scorch = { C(52, 44, 40), C(70, 60, 52), C(104, 98, 92) },
		ScorchMaterial = Enum.Material.Ground,
		Ember = C(255, 120, 40), -- smouldering flecks on some scorch patches
		EmberShare = 0.3,
	},

	-- Landmarks. Position = ground point; Yaw in degrees, the front faces -Z turned by Yaw.
	-- Clear = forest trees / zone props inside this radius are removed.
	Landmarks = {
		Crossroads = { Position = Vector3.new(0, 0, -302), Yaw = 0, Clear = 12 },
		Rest = { Position = Vector3.new(-229, 0, -222), Yaw = -70, Clear = 16 },
		Cart = { Position = Vector3.new(229, 0, -104), Yaw = 15, Clear = 12 },
		Watchpost = { Position = Vector3.new(-232, 0, -40), Yaw = -100, Clear = 14 },
		Arch = { Position = Vector3.new(-212, 0, 136), Yaw = 0, Clear = 14 }, -- straddles the old road
		FrozenStream = { Position = Vector3.new(-4, 0, 340), Yaw = 0, Clear = 18 }, -- bridge on the trail
	},

	-- Player-facing text (English).
	Text = {
		Crossroads = {
			West = "EMBER WASTES",
			East = "FROSTFANG PEAKS",
			EastLow = "WATCHER'S TOWER",
			North = "TOWN",
			Notice = "WANTED\nthe Gnarlhorn\nForest Tyrant",
		},
		Watchpost = "TURN BACK\nTHE WASTES BURN",
		Rest = "Travelers' Rest",
	},
}

return WorldRoadsConfig
