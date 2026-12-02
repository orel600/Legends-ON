--!strict
-- World scenery (Noelle 5, 2.12): what you see around and between the places you can walk.
--   * Apron: ground that runs on past every walkable edge, so the world never ends in a bright void
--     line (Asta 6, 2.12: a long white line across the night sky outside the town gate).
--   * Horizon: rolling hills and far mountains all round the world. Green hills and grey peaks
--     round the meadow, tall snowy peaks behind Frostfang, dark volcanic peaks behind the Ember Wastes.
--   * Meadow: grass colour patches, flowers, tall grass, bushes, stones and small groves, so the big
--     meadow stops reading as one flat green sheet.
--   * Clouds (client SkyClouds): Roblox dynamic clouds, a mood per area.
-- Server WorldScenery builds the parts once (all anchored, no collision, no shadows, no queries);
-- nothing here changes gameplay. Density scales every random count (phones: lower it if needed).

local C = Color3.fromRGB

export type Sector = "Green" | "Snow" | "Ash"

-- Night (optional): cover and density at full night; blends in with TownClock.nightAmount
export type CloudLook = { Cover: number, Density: number, Color: Color3, Night: { Cover: number, Density: number }? }

local WorldSceneryConfig = {
	FolderName = "WorldScenery",
	Seed = 2512,
	Density = 1,

	-- Walkable ground (x0, x1, z0, z1), everything else is apron. Matches TownConfig.Ground
	-- (meadow + the south grass) and WorldZonesConfig.Zones.
	Walkable = {
		{ X = NumberRange.new(-260, 260), Z = NumberRange.new(-260, 260), Sector = "Green" },
		{ X = NumberRange.new(-160, 160), Z = NumberRange.new(-380, -260), Sector = "Green" },
		{ X = NumberRange.new(-150, 150), Z = NumberRange.new(260, 560), Sector = "Snow" },
		{ X = NumberRange.new(-560, -260), Z = NumberRange.new(-150, 150), Sector = "Ash" },
	} :: { { X: NumberRange, Z: NumberRange, Sector: Sector } },

	Apron = {
		Reach = 820, -- studs past the walkable box on every side (the Distant peaks reach ~640 + half their width)
		-- level with the walkable ground (top 0.1). It sat 0.25 lower: the step's side face showed as a
		-- thin dark line along every meadow edge (Asta, 2.12, Mossy Falls). Cells never overlap a walkable
		-- box, so there is no z-fighting.
		Top = 0.1,
		Depth = 2,
		Band = 60, -- studs: strips this wide along every walkable edge take the sector of the box they border
		Ground = {
			Green = { Color = C(104, 146, 66), Material = Enum.Material.Grass }, -- = the meadow grass: no seam
			Snow = { Color = C(226, 234, 244), Material = Enum.Material.Snow },
			Ash = { Color = C(54, 44, 42), Material = Enum.Material.Basalt },
		} :: { [Sector]: { Color: Color3, Material: Enum.Material } },
		-- Where two sectors meet (snow by grass, ash by grass) the ground changed on a ruler-straight
		-- line (Asta, 2.12, Frostfang east edge). Flat discs of both grounds straddle every such seam,
		-- so the line wanders. Only within MaxDistance of walkable ground (farther is under the hills).
		Seams = {
			Step = 9, -- studs between discs along a seam
			Size = NumberRange.new(7, 18), -- disc diameter
			Spread = 5, -- max offset across the seam
			MaxDistance = 150,
		},
	},

	-- Rings of hills and peaks, by distance past the nearest walkable edge (studs).
	-- Spacing = grid step of the candidate spots (bigger = fewer parts). A hill is one sunk ellipsoid;
	-- a peak is two crossed ridges (4 wedges) + a cap of 4 more when it is tall enough.
	Horizon = {
		Hills = { -- low rolling green hills just past the meadow's open edges (sunk ellipsoids)
			Distance = NumberRange.new(30, 130),
			Spacing = 46,
			Height = NumberRange.new(10, 26), -- top above the ground
			Width = NumberRange.new(70, 130),
			Sectors = { Green = true },
			Colors = { C(98, 140, 62), C(110, 150, 68), C(88, 128, 58) },
			Material = Enum.Material.Grass,
		},
		Near = { -- peaks right behind the zone cliffs (cliffs are 28-46 tall)
			Distance = NumberRange.new(45, 120),
			Spacing = 62,
			Height = NumberRange.new(60, 110),
			Width = NumberRange.new(60, 100),
			Sectors = { Snow = true, Ash = true },
		},
		Far = { -- the big skyline behind the snow and the ash (close: the zones are walled by cliffs)
			Distance = NumberRange.new(170, 360),
			Spacing = 96,
			Height = NumberRange.new(110, 210),
			Width = NumberRange.new(120, 200),
			Sectors = { Snow = true, Ash = true },
		},
		Distant = { -- round the meadow the peaks stand much further off, so it stays wide and open
			-- Studio 2.12 (Asta): 300-520 / up to 180 tall filled the top third of the view
			Distance = NumberRange.new(420, 640),
			Spacing = 110,
			Height = NumberRange.new(80, 150),
			Width = NumberRange.new(150, 240),
			Sectors = { Green = true },
		},
		Rock = {
			-- darker blue-grey (Studio 2.12: pale grey peaks glowed against the black night sky; the day
			-- haze lightens them anyway)
			Green = { Color = C(92, 100, 118), Material = Enum.Material.Slate },
			Snow = { Color = C(104, 116, 138), Material = Enum.Material.Slate },
			Ash = { Color = C(78, 60, 56), Material = Enum.Material.Basalt },
		} :: { [Sector]: { Color: Color3, Material: Enum.Material } },
		EdgeMargin = 6, -- a hill/peak's half width stays this far short of the walkable edge
		SnowCap = { Color = C(222, 230, 242), MinHeight = 90, Share = 0.36 }, -- top share of a peak
		AshCap = { Color = C(200, 70, 24), Every = 7, Share = 0.1 }, -- every Nth Ash peak glows (a crater)
	},

	Meadow = {
		Clear = 6, -- studs kept free around anything already built (roads, camps, trees, props)
		PointClear = 14, -- studs kept free around every config position (errand finds, spots, NPCs)
		TownClear = 34, -- studs past the town wall's outline (moat + banks + the forest's inner edge)
		Cell = 4, -- occupancy grid cell
		-- configs whose ground positions stay clear (plain data modules only: none of them may yield)
		PointConfigs = {
			"TownConfig",
			"WildConfig",
			"CampLairConfig",
			"GatherConfig",
			"ErrandConfig",
			"StoryConfig",
			"QuestConfig",
			"DailyConfig",
			"WorldDiscoveryConfig",
			"WorldRoadsConfig",
			"WorldBossConfig",
			"PetConfig",
			"NpcConfig",
			"TownsfolkConfig",
			"HubConfig",
			"MarketConfig",
		},
		Patches = {
			Count = 70,
			Size = NumberRange.new(14, 38),
			-- Noelle 6: softer (closer to the grass 104,146,66) and no big overlaps: the high camera saw blotches
			Colors = { C(114, 154, 70), C(94, 136, 60), C(122, 148, 74), C(120, 116, 74) }, -- light, dark, dry, dirt
			Overlap = 0.8, -- skip a patch whose centre is closer than this x the two radii summed
			Materials = { Enum.Material.Grass, Enum.Material.Grass, Enum.Material.Grass, Enum.Material.Ground },
		},
		Flowers = {
			Count = 40,
			PerCluster = NumberRange.new(3, 5),
			Colors = { C(250, 246, 236), C(250, 214, 70), C(176, 120, 220), C(232, 84, 84), C(120, 170, 255) },
		},
		Grass = { Count = 60 }, -- tall grass tufts (3 blades)
		Bushes = { Count = 42, Colors = { C(70, 118, 52), C(84, 132, 58), C(62, 104, 48) } },
		Stones = { Count = 34, Color = C(136, 132, 124) },
		Groves = { Count = 9, Trees = NumberRange.new(3, 6), Spread = 16 },
	},

	-- Zone ground dressing (pass 2): the flat snow and basalt floors get mounds and small props.
	-- Kept clear of everything built (same occupancy grid as the meadow).
	Zones = {
		Clear = 2.5, -- the zones are full of trees, rocks and pillars: a tighter gap than the meadow's
		Frost = {
			Drifts = {
				Count = 46,
				Width = NumberRange.new(14, 30),
				Height = NumberRange.new(0.6, 1.5),
				Color = C(238, 244, 252),
			},
			Shrubs = { Count = 26, Color = C(70, 98, 92) },
			Logs = { Count = 10, Color = C(84, 62, 48) },
		},
		Ember = {
			Dunes = {
				Count = 40,
				Width = NumberRange.new(12, 28),
				Height = NumberRange.new(0.7, 1.8),
				Colors = { C(70, 62, 60), C(84, 74, 70), C(60, 52, 50) },
			},
			Rocks = { Count = 26, Color = C(48, 40, 40) },
		},
	},

	-- Town yards (pass 3): the grass between the town's houses and the bare inner wall get gardens,
	-- woodpiles, hedges and trodden ground. Same occupancy grid (kept off streets,
	-- doors, stalls, lamps, NPC spots and the wall stairs).
	Town = {
		Clear = 3, -- studs kept free round anything already built
		PointClear = 5, -- round every config position (NPC spots, lamps, quest marks): the town is full of them
		WallClear = 9, -- yard items keep this far in from the wall's centre line
		Gardens = {
			Count = 12,
			Width = NumberRange.new(6, 9),
			Depth = NumberRange.new(4, 6),
			Soil = C(86, 62, 44),
			Rail = C(104, 74, 48),
			Crops = { C(86, 150, 58), C(120, 160, 60), C(200, 120, 50), C(150, 60, 70) }, -- greens, carrots, beets
		},
		Woodpiles = { Count = 10, Log = C(122, 88, 56) },
		Hedges = { Count = 12, Length = NumberRange.new(6, 11), Color = C(70, 116, 54) },
		-- worn grass by the yards (close to the grass colour: strong brown read as stains)
		Patches = { Count = 14, Size = NumberRange.new(7, 12), Colors = { C(122, 132, 76), C(126, 120, 80) } },
	},

	-- Client SkyClouds also darkens the horizon peaks and hills by night (Studio 2.12: lit by the
	-- constant outdoor ambient they glowed pale against the black sky). Colour -> NightColor by
	-- NightShare x the night amount.
	HorizonNight = { NightColor = C(18, 22, 38), NightShare = 0.72, CheckSeconds = 3 },

	-- Night sky (client SkyClouds; a Sky with the default textures is made if the place has none): stars
	-- and moon per area. Clear crisp stars over Frostfang, a big storybook moon over the meadow and town,
	-- few stars through the Ember smoke. Sizes blend with the clouds.
	SkyLook = {
		Default = { Stars = 3500, Moon = 16, Sun = 21 },
		Zones = {
			Frostfang = { Stars = 5000, Moon = 13, Sun = 21 },
			Ember = { Stars = 900, Moon = 12, Sun = 25 }, -- Noelle 6: a bigger moon hint through the opened night lid
		} :: { [string]: { Stars: number, Moon: number, Sun: number } },
	},

	-- Roblox dynamic clouds (client SkyClouds), blended by area. Phones keep them (Roblox lowers cloud
	-- quality on low graphics levels by itself).
	Clouds = {
		BlendSeconds = 4,
		Default = { Cover = 0.55, Density = 0.4, Color = C(255, 255, 255) },
		Zones = {
			Frostfang = { Cover = 0.72, Density = 0.55, Color = C(226, 234, 246) },
			-- Studio 2.12: at 0.68 the red layer had plain blue holes; a closed smoky lid instead
			-- Noelle 6 (2.12): by night the lid opens a little, so the moon and a few stars show through
			-- (night holes are dark, not the plain blue that looked bad by day)
			Ember = { Cover = 0.9, Density = 0.8, Color = C(96, 62, 54), Night = { Cover = 0.64, Density = 0.6 } },
		} :: { [string]: CloudLook },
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

deepFreeze(WorldSceneryConfig)
return WorldSceneryConfig
