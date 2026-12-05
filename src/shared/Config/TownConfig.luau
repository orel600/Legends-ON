--!strict
-- The starting town (Nir 24.11): high walls, a gatehouse with guards, a drawbridge that rises at night,
-- a market street with shops and stalls, houses, a farmyard with chickens, day/night and ambience.
-- Built AROUND the existing lobby pieces (they keep their own positions, set in their own configs):
--   spawn (0,0,0) = plaza; stage pads (0 / 26 / 40, 0, 30) = portal shrine (WaveConfig);
--   forge (HubConfig.Forge.Position, -18,0,12) = smithy; trainer (PerkConfig, 18,0,12) = heroes' tent;
--   training dummies (NpcConfig, x 8..18, z = -20, east of the fountain street) = training yard.
-- Axes: the gate is at the south (-Z), the town hall at the north (+Z). Ground top of the baseplate is y = 0.
-- Yaw = degrees a building turns from facing -Z (its door side): -90 faces +X, 90 faces -X, 180 faces +Z.
-- All numbers are PROPOSALS: tune after a Studio walk-through.

export type Building = {
	Kind: string, -- "Tavern" | "Shop" | "House" | "Hall" | "Barracks"
	Position: Vector3, -- ground point under the building's centre
	Yaw: number,
	Size: Vector3, -- width (along the front), wall height, depth
	Style: string, -- "Timber" (plaster + beams) | "Stone"
	Roof: Color3,
	Sign: string?, -- player-facing shop name on a board over the door
	Keeper: { Name: string, Lines: { string } }?, -- a shopkeeper in front of the door (talk prompt)
	Chimney: boolean?,
}

export type Stall = {
	Position: Vector3,
	Yaw: number,
	Awning: Color3,
	Goods: string, -- "Fruit" | "Fish" | "Cloth" | "Pottery" | "Bread" | "Flowers" | "Trophies" | "Crystals" | "Herbs" | "Supplies"
	Keeper: { Name: string, Lines: { string } }?,
}

export type AmbientSound = {
	Ids: { number }, -- free Roblox library audio ids, first that loads is used; EMPTY = silent (pick in Studio)
	Volume: number,
	When: string, -- "Day" | "Night" | "Always"
	Position: Vector3?, -- nil = heard everywhere in town; else a 3D sound at this point
	RollOff: number?, -- studs, for positioned sounds
	TownOnly: boolean?, -- true = only inside the walls (the Meadow has its own ambience, AudioConfig)
	Compress: number?, -- dB: squash peaks above this (clangs in a crowd bed) so the bed can play louder
}

local Custom = require(script.Parent.CustomAudioIds)

local C = Color3.fromRGB

local TownConfig = {
	FolderName = "Town",

	-- Ground layers (thin parts over the baseplate; everything else in the lobby stays at y = 0).
	Ground = {
		Size = 520, -- grass square around the origin
		-- extra grass south of it (the Carcassonne gate moved south: the road, Hunter Bram and the
		-- Timber Trader stood near the edge). Centre x/z, size x/z.
		South = { Center = Vector2.new(0, -320), Size = Vector2.new(320, 120) },
		GrassTop = 0.1,
		StreetTop = 0.2,
	},

	-- The town wall follows the real outline of Carcassonne's Cite (France; Nir 30.11 picked it), traced
	-- from OpenStreetMap tower positions, scaled ~0.73 stud/m (x stretched 1.25), turned to fit our town.
	-- Points are the wall centre line in order (x, z). Every corner gets a round tower, and long walls get
	-- extra towers every TowerEvery studs. The gate front is the flat piece at GateZ around x = 0: the gate
	-- towers sit at +-GateTowerX (TownService), the corners at +-GateFrontX get no round tower.
	-- Between the gate and the market lies a forecourt (Streets has its road).
	Outline = {
		Name = "Carcassonne",
		GateZ = -198,
		GateFrontX = 26,
		Points = {
			Vector2.new(94, -41),
			Vector2.new(109, -136),
			Vector2.new(87, -165),
			Vector2.new(54, -188),
			Vector2.new(26, -198),
			Vector2.new(13, -198),
			Vector2.new(-13, -198),
			Vector2.new(-26, -198),
			Vector2.new(-48, -177),
			Vector2.new(-95, -149),
			Vector2.new(-113, -96),
			Vector2.new(-117, -41),
			Vector2.new(-125, 25),
			Vector2.new(-109, 65),
			Vector2.new(-82, 93),
			Vector2.new(-29, 130),
			Vector2.new(19, 155),
			Vector2.new(72, 175),
			Vector2.new(97, 127),
			Vector2.new(94, 44),
		},
		TowerRadius = 7.5,
		TowerHeight = 31,
		TowerEvery = 60, -- an edge longer than this gets towers spread along it
		-- Wall-walk stairs on the inner face: { Edge = index of the edge starting at Points[Edge], At = studs
		-- from that point where the bottom step starts }.
		Stairs = { { Edge = 9, At = 8 }, { Edge = 16, At = 8 } },
	},
	-- The "Town" zone (player attribute Zone) is inside the walls; "Meadow" is the rest of the lobby.
	MeadowHalfSize = 260,
	ZoneCheckSeconds = 0.5,

	Wall = {
		Height = 26,
		Thickness = 6,
		MerlonSize = Vector3.new(2.6, 3, 1.4),
		MerlonStep = 5, -- one merlon every N studs along the outer edge
		StairWidth = 5,
		StairStepRun = 1.5, -- each step is 1 stud high and this deep
	},

	Tower = {
		Size = 14,
		Height = 34,
		-- the two square gate towers (the rest of the wall has round towers, see Outline)
	},

	Gate = {
		Width = 12, -- opening between the two gate towers
		Height = 16,
		TowerHeight = 38,
		ThresholdTop = 1.0, -- the gate floor and the lowered bridge deck sit at this height (ramps both ends)
		Portcullis = { BarStep = 1.6, BarSize = 0.5, LoweredSeconds = 2.5 },
	},

	-- Goal arrows go round the walls (TownOutline.route, Asta 3.12). Studs from the wall's centre line.
	Route = {
		BlockStuds = 28, -- the moat's outer bank (Moat.Gap + Moat.Width): a straight line crossing it is blocked
		CornerStuds = 44, -- waypoints round the town, clear of the bank
		GateInside = 25, -- the waypoint inside the gate (town side)
		GateOutside = 45, -- ...and outside it, past the bridge
		ReachStuds = 14, -- this close to a waypoint = on to the next one
		AvoidWiden = 1.25, -- skirt an avoided camp this many times its radius from its centre
		AvoidPoints = 10, -- waypoints round each avoided camp
		AvoidWithin = 300, -- studs from the town centre: only camps this close are skirted (the forest ones)
		-- Asta's #153 run: a 45-stud circle left the corners of the 84-stud square leash box out, and the
		-- daylight walk to the Tower was hit there. The circle now holds the whole box, plus this much.
		CampMargin = 5,
	},

	Moat = {
		Gap = 10, -- grass between the wall's centre line and the moat's inner bank (clears round tower feet)
		Width = 18,
		WaterTop = 0.4,
		WaterColor = C(46, 92, 118),
		-- Studio 30.11: Glass refracted the wall into dark bars and shaded strips unevenly -> SmoothPlastic
		WaterMaterial = Enum.Material.SmoothPlastic,
		WaterReflectance = 0.2,
		BankHeight = 1.0,
		-- A player who ends up in the water cannot get out by themselves: there is no jump in this
		-- game (CharacterJumpPower 0) and the banks are a stud high, so the Humanoid wedges between
		-- the water and the bank with FloorMaterial Air (QUINN 2.12: a soft-lock with no way out but
		-- a reset). The server lifts them out instead.
		Rescue = {
			-- What is UNDER them decides it, not how high their root is (QUINN 2.12: a root-height
			-- rule rescued players standing ON the outer bank). The banks and the bridge deck both
			-- top out at BankHeight (1.0) and the water at WaterTop (0.4), so a surface at or below
			-- this is the water or the mud under it, and anything higher is something to stand on.
			SurfaceStuds = 0.7,
			-- ...and it has to hold this long before they are moved. One tick of insurance against a
			-- single misread - a down-ray slipping past the deck's edge mid-crossing, say - at the
			-- cost of half a second for someone genuinely stuck.
			ConfirmSeconds = 0.5,
			BandSlackStuds = 1, -- a stud outside the water band still counts as in it
			-- Where they come out: on the dirt road, this far beyond the bridge's outer end. One
			-- known-flat spot on the gate axis, which is where anyone crossing was heading anyway.
			RoadOffsetStuds = 3,
			StandHeight = 3.5, -- root height above the bank for a standing character (as ArenaService)
		},
	},

	Bridge = {
		Length = 24, -- hinge at the gate towers' outer face, reaches over the moat
		Width = 12,
		Thickness = 1,
		RaiseSeconds = 5,
		CallDownSeconds = 30, -- at night, the bell / lever lowers it for this long
		-- Zora 2 (Asta's run 2.12: the night sign hid behind the phone buttons, and a hero in the gateway
		-- was trapped between the bars and the raised bridge for 2 minutes): at night the gate opens by
		-- itself while ANY hero is this close to it (both sides), and stays open while one stands there.
		-- The lever and the bell still work. 0 = only tutorial players (old rule).
		AutoOpenStuds = 40,
		RoadLength = 50, -- dirt road beyond the bridge
	},

	-- Day/night, shared by server (bridge, sky) and client (lamps, windows, music). See Shared.TownClock.
	DayNight = {
		CycleSeconds = 900, -- one full day
		DayShare = 0.72, -- part of the cycle that is day (6:00 -> DayEnd)
		DayStart = 6.0,
		DayEnd = 18.6,
		NightFrom = 19.2, -- bridge up, lamps full, windows lit
		NightTo = 5.6,
		UpdateSeconds = 1,
	},

	-- The lobby's daytime look (server). ArenaService saves it before a run and restores it after.
	Lighting = {
		-- Shadow pass 5.12 (Nir: deeper light so shadows stand out): less ambient fill by day, a little
		-- more sun to keep lit faces as bright. Was Brightness 2.4, Ambient 96,90,84, Outdoor 138,132,124
		-- (the night keeps those: WorldZonesConfig.LobbyNight).
		-- Asta 5.12: the first cut (74,70,66 / 104,99,94 / 2.6) was barely visible at phone quality:
		-- shade 72 -> 67. Stronger cut, more sun.
		Brightness = 2.8,
		Ambient = C(62, 58, 55),
		OutdoorAmbient = C(86, 82, 78),
		ColorShift_Top = C(255, 236, 205),
		ExposureCompensation = 0.1,
		FogColor = C(196, 190, 176),
		FogStart = 250,
		FogEnd = 900,
		Haze = {
			Density = 0.26,
			Offset = 0.15,
			Color = C(214, 200, 176),
			Decay = C(110, 104, 128),
			Glare = 0.25,
			Haze = 1.4,
		},
		Grade = { Brightness = 0.02, Contrast = 0.08, Saturation = 0.12, TintColor = C(255, 246, 232) },
		-- The Atmospheres OUR OWN stage run parents to Lighting (ArenaService's "ArenaMist"): while one
		-- of these is there, the town hands the sky over. Anything else in Lighting is not a sky owner.
		-- A place file's own template Atmosphere (Orel's dev place has one simply called "Atmosphere")
		-- counted as one before, and then the clock, the gate, the lever, the bell and the newcomer
		-- call-down stopped for the whole server (QUINN, 2.12). A new sky system adds its name here.
		RunAtmosphereNames = { ArenaMist = true } :: { [string]: boolean },
	},

	Palette = {
		Grass = C(104, 146, 66),
		Cobble = C(146, 138, 124),
		Dirt = C(134, 104, 72),
		Stone = C(132, 126, 116),
		StoneDark = C(98, 94, 90),
		Plaster = C(222, 210, 186), -- (30.11: a little darker, it blew out in the night glow)
		Wood = C(118, 80, 48),
		WoodDark = C(72, 50, 34),
		Iron = C(58, 58, 64),
		Banner = C(152, 30, 40),
		Gold = C(214, 170, 62),
		Leaves = { C(76, 130, 56), C(92, 148, 60), C(64, 112, 52) },
		-- Nir 3.12: scenery trees grey-green and dull, so the vivid gathering trees (GatherModels) stand out
		-- (Asta's #172 run: the first grey read a bit like stone up close: duller green, not grey)
		SceneryLeaves = { C(92, 120, 78), C(104, 130, 86), C(82, 108, 72) },
		SceneryBark = C(84, 74, 66),
		Skin = { C(234, 196, 160), C(198, 150, 110), C(150, 104, 72) },
		WindowDay = C(54, 48, 46),
		WindowNight = C(255, 196, 110),
		Bunting = { C(196, 48, 52), C(232, 196, 72), C(62, 104, 172), C(240, 236, 226) },
	},

	-- Lamps: their PointLights are tagged "TownLamp"; the client scales them by time of day.
	-- Phones: only every LightEvery-th lamp post gets a real light (the others just glow).
	Lamp = { Range = 20, Brightness = 1.6, DayScale = 0.15, Color = C(255, 180, 100), LightEvery = 2 },
	LampPosts = {
		-- market street, both sides
		Vector3.new(-10.5, 0, -140),
		Vector3.new(10.5, 0, -140),
		Vector3.new(-10.5, 0, -119),
		Vector3.new(10.5, 0, -119),
		Vector3.new(-10.5, 0, -98),
		Vector3.new(10.5, 0, -98),
		Vector3.new(-10.5, 0, -77),
		Vector3.new(10.5, 0, -77),
		-- plaza ring
		Vector3.new(-15, 0, -6),
		Vector3.new(15, 0, -6),
		Vector3.new(-15, 0, 8),
		Vector3.new(15, 0, 8),
		-- road to the town hall
		Vector3.new(-9, 0, 42),
		Vector3.new(9, 0, 42),
	},
	Braziers = { -- burning bowls at the portal shrine and the hall steps
		Vector3.new(-11, 0, 30),
		Vector3.new(13, 0, 30),
		Vector3.new(50, 0, 30),
		Vector3.new(-12, 0, 40),
		Vector3.new(12, 0, 40),
	},

	-- Streets (cobble rectangles: centre x/z, size x/z) and round squares.
	Streets = {
		{ Center = Vector3.new(0, 0, -102), Size = Vector2.new(18, 96) }, -- market street, gate -> fountain
		{ Center = Vector3.new(0, 0, -172), Size = Vector2.new(12, 48) }, -- forecourt road, gate -> market
		{ Center = Vector3.new(0, 0, -31), Size = Vector2.new(10, 20) }, -- fountain -> plaza (beside the yard)
		{ Center = Vector3.new(10, 0, 33), Size = Vector2.new(80, 22) }, -- portal shrine
		{ Center = Vector3.new(0, 0, 46), Size = Vector2.new(14, 8) }, -- up to the hall
		{ Center = Vector3.new(-40, 0, 0), Size = Vector2.new(50, 8) }, -- west lane
		{ Center = Vector3.new(40, 0, -6), Size = Vector2.new(50, 8) }, -- east lane to the farmyard
	},
	Squares = {
		{ Center = Vector3.new(0, 0, 0), Radius = 16 }, -- plaza (spawn)
		{ Center = Vector3.new(0, 0, -50), Radius = 15 }, -- fountain square
	},

	Fountain = { Position = Vector3.new(0, 0, -50), Radius = 7 },
	NoticeBoard = { Position = Vector3.new(11, 0, -40), Yaw = 48 }, -- faces the fountain

	TrainingYard = { Min = Vector2.new(-10, -29), Max = Vector2.new(22, -11) }, -- fence around the dummies

	Smithy = { Min = Vector2.new(-31, 5), Max = Vector2.new(-8, 19), RoofHeight = 10 }, -- around the forge
	HeroesTent = { Min = Vector2.new(11, 6), Max = Vector2.new(25, 18), Height = 9 }, -- around the trainer

	Buildings = {
		{
			Kind = "Tavern",
			Position = Vector3.new(-33, 0, -80),
			Yaw = -90,
			Size = Vector3.new(22, 15, 16),
			Style = "Timber",
			Roof = C(150, 62, 44),
			Sign = "The Rusty Tankard",
			Chimney = true,
			Keeper = {
				Name = "Barkeep Hilda",
				Lines = {
					"Welcome, traveller! Mind the chickens.",
					"Heroes drink free... once the stew is ready.",
					"They say the old ruins beyond the portal still stir at night.",
				},
			},
		},
		{
			Kind = "Shop",
			Position = Vector3.new(32, 0, -78),
			Yaw = 90,
			Size = Vector3.new(14, 12, 14),
			Style = "Timber",
			Roof = C(84, 58, 120),
			Sign = "Potions & Brews",
			Chimney = true,
			Keeper = {
				Name = "Alchemist Orrin",
				Lines = { "Potions bubbling, nearly ready.", "Don't touch the green one. Trust me." },
			},
		},
		{
			Kind = "Shop",
			Position = Vector3.new(-32, 0, -115),
			Yaw = -90,
			Size = Vector3.new(16, 11, 14),
			Style = "Timber",
			Roof = C(62, 96, 70),
			Sign = "General Goods",
			Keeper = {
				Name = "Merchant Bram",
				Lines = { "Rope, torches, boots! Well... soon.", "Fresh stock arrives with the next caravan." },
			},
		},
		{
			Kind = "Shop",
			Position = Vector3.new(32, 0, -112),
			Yaw = 90,
			Size = Vector3.new(16, 11, 14),
			Style = "Timber",
			Roof = C(176, 110, 52),
			Sign = "The Golden Loaf",
			Chimney = true,
			Keeper = {
				Name = "Baker Mira",
				Lines = { "Smell that? Honey bread, fresh this morning.", "A hero needs a full belly!" },
			},
		},
		{
			Kind = "Barracks",
			Position = Vector3.new(-52, 0, -128),
			Yaw = 180,
			Size = Vector3.new(24, 12, 14),
			Style = "Stone",
			Roof = C(70, 74, 92),
			Sign = "Town Guard",
		},
		{
			Kind = "Hall",
			Position = Vector3.new(0, 0, 60),
			Yaw = 0,
			Size = Vector3.new(36, 18, 22),
			Style = "Stone",
			Roof = C(58, 76, 120),
			Sign = "Town Hall",
		},
		-- Houses: west rows face east (+X), east rows face west (-X).
		{
			Kind = "House",
			Position = Vector3.new(-60, 0, -100),
			Yaw = -90,
			Size = Vector3.new(12, 9, 10),
			Style = "Timber",
			Roof = C(150, 62, 44),
			Chimney = true,
		},
		{
			Kind = "House",
			Position = Vector3.new(-60, 0, -72),
			Yaw = -90,
			Size = Vector3.new(14, 10, 10),
			Style = "Timber",
			Roof = C(196, 160, 88),
		},
		{
			Kind = "House",
			Position = Vector3.new(-60, 0, -44),
			Yaw = -90,
			Size = Vector3.new(12, 9, 10),
			Style = "Stone",
			Roof = C(110, 60, 50),
			Chimney = true,
		},
		{
			Kind = "House",
			Position = Vector3.new(-60, 0, -18),
			Yaw = -90,
			Size = Vector3.new(12, 10, 10),
			Style = "Timber",
			Roof = C(70, 74, 92),
		},
		{
			Kind = "House",
			Position = Vector3.new(-62, 0, 30),
			Yaw = -90,
			Size = Vector3.new(14, 9, 10),
			Style = "Timber",
			Roof = C(196, 160, 88),
			Chimney = true,
		},
		{
			Kind = "House",
			Position = Vector3.new(-80, 0, -118),
			Yaw = -90,
			Size = Vector3.new(12, 9, 10),
			Style = "Stone",
			Roof = C(150, 62, 44),
		},
		{
			Kind = "House",
			Position = Vector3.new(-80, 0, -86),
			Yaw = -90,
			Size = Vector3.new(12, 11, 10),
			Style = "Timber",
			Roof = C(62, 96, 70),
			Chimney = true,
		},
		{
			Kind = "House",
			Position = Vector3.new(-80, 0, -58),
			Yaw = -90,
			Size = Vector3.new(12, 9, 10),
			Style = "Timber",
			Roof = C(150, 62, 44),
		},
		{
			Kind = "House",
			Position = Vector3.new(-80, 0, -2),
			Yaw = -90,
			Size = Vector3.new(12, 9, 10),
			Style = "Stone",
			Roof = C(196, 160, 88),
			Chimney = true,
		},
		{
			Kind = "House",
			Position = Vector3.new(-80, 0, 50),
			Yaw = -90,
			Size = Vector3.new(12, 10, 10),
			Style = "Timber",
			Roof = C(110, 60, 50),
		},
		{
			Kind = "House",
			Position = Vector3.new(60, 0, -100),
			Yaw = 90,
			Size = Vector3.new(12, 9, 10),
			Style = "Timber",
			Roof = C(196, 160, 88),
			Chimney = true,
		},
		{
			Kind = "House",
			Position = Vector3.new(60, 0, -72),
			Yaw = 90,
			Size = Vector3.new(14, 10, 10),
			Style = "Stone",
			Roof = C(150, 62, 44),
		},
		{
			Kind = "House",
			Position = Vector3.new(60, 0, 24),
			Yaw = 90,
			Size = Vector3.new(12, 9, 10),
			Style = "Timber",
			Roof = C(70, 74, 92),
			Chimney = true,
		},
		{
			Kind = "House",
			Position = Vector3.new(62, 0, 52),
			Yaw = 90,
			Size = Vector3.new(14, 10, 10),
			Style = "Timber",
			Roof = C(150, 62, 44),
		},
		{
			Kind = "House",
			Position = Vector3.new(80, 0, -118),
			Yaw = 90,
			Size = Vector3.new(12, 9, 10),
			Style = "Timber",
			Roof = C(62, 96, 70),
		},
		{
			Kind = "House",
			Position = Vector3.new(80, 0, -86),
			Yaw = 90,
			Size = Vector3.new(12, 11, 10),
			Style = "Timber",
			Roof = C(196, 160, 88),
			Chimney = true,
		},
		{
			Kind = "House",
			Position = Vector3.new(80, 0, -58),
			Yaw = 90,
			Size = Vector3.new(12, 9, 10),
			Style = "Stone",
			Roof = C(110, 60, 50),
		},
		{
			Kind = "House",
			Position = Vector3.new(80, 0, 20),
			Yaw = 90,
			Size = Vector3.new(12, 9, 10),
			Style = "Timber",
			Roof = C(150, 62, 44),
			Chimney = true,
		},
		{
			Kind = "House",
			Position = Vector3.new(-36, 0, 58),
			Yaw = 0,
			Size = Vector3.new(14, 10, 10),
			Style = "Timber",
			Roof = C(150, 62, 44),
			Chimney = true,
		},
		{
			Kind = "House",
			Position = Vector3.new(36, 0, 58),
			Yaw = 0,
			Size = Vector3.new(14, 10, 10),
			Style = "Timber",
			Roof = C(62, 96, 70),
		},
	} :: { Building },

	Stalls = {
		{
			Position = Vector3.new(-14, 0, -70),
			Yaw = -90,
			Awning = C(196, 48, 52),
			Goods = "Fruit",
			Keeper = {
				Name = "Grocer Tamsin",
				Lines = { "Apples! Pears! Crisp as a knight's salute!", "Two for one if you don't squeeze them." },
			},
		},
		{
			Position = Vector3.new(14, 0, -86),
			Yaw = 90,
			Awning = C(62, 104, 172),
			Goods = "Fish",
			Keeper = {
				Name = "Fishwife Nell",
				Lines = { "Caught in the moat this morning. Probably.", "Don't ask what the big one is." },
			},
		},
		{ Position = Vector3.new(-14, 0, -102), Yaw = -90, Awning = C(232, 196, 72), Goods = "Bread" },
		{
			Position = Vector3.new(14, 0, -118),
			Yaw = 90,
			Awning = C(120, 70, 150),
			Goods = "Cloth",
			Keeper = {
				Name = "Weaver Ida",
				Lines = {
					"Finest wool this side of the mountains.",
					"A cloak for the road? Nights get cold out there.",
				},
			},
		},
		{ Position = Vector3.new(-14, 0, -130), Yaw = -90, Awning = C(62, 140, 90), Goods = "Pottery" },
		{ Position = Vector3.new(14, 0, -136), Yaw = 90, Awning = C(214, 110, 150), Goods = "Flowers" },
		-- The gate market (forecourt): travelling traders who sell what heroes bring back from the wild.
		-- New stalls go at the END of this list (townsfolk vendors and shop items use stall numbers).
		{
			Position = Vector3.new(-17, 0, -176),
			Yaw = -90,
			Awning = C(150, 92, 52),
			Goods = "Trophies",
			Keeper = {
				Name = "Huntress Wren",
				Lines = {
					"A Gnarlhorn antler? Bring me one and we'll talk.",
					"Every pelt has a story. Most of them end with me running.",
				},
			},
		},
		{
			Position = Vector3.new(17, 0, -176),
			Yaw = 90,
			Awning = C(46, 70, 120),
			Goods = "Crystals",
			Keeper = {
				Name = "Old Sable",
				Lines = {
					"Frost shards from the Peaks. Cold to the touch, even in summer.",
					"Ember stones from the Wastes. Don't keep them in your pocket.",
				},
			},
		},
		{
			Position = Vector3.new(-17, 0, -160),
			Yaw = -90,
			Awning = C(96, 132, 70),
			Goods = "Herbs",
			Keeper = {
				Name = "Herbalist Fen",
				Lines = {
					"Moonpetal only shines at night. Pick it then.",
					"Red caps cure nothing. They just look nice.",
				},
			},
		},
		{
			Position = Vector3.new(17, 0, -160),
			Yaw = 90,
			Awning = C(176, 128, 56),
			Goods = "Supplies",
			Keeper = {
				Name = "Tobin the Pedlar",
				Lines = {
					"Rope, maps, lanterns. Everything a hero forgets.",
					"The wild gets dark fast. Take a light.",
				},
			},
		},
	} :: { Stall },

	-- Guards: Position is the ground (or wall-top) point; they are props, not fighters.
	Guards = {
		{
			Position = Vector3.new(-9, 0.2, -189),
			Yaw = 180,
			Lines = {
				"Halt! ...Oh, a hero. Carry on.",
				"At nightfall we raise the bridge. Just walk up, we'll let you in.",
			},
		},
		{
			Position = Vector3.new(9, 0.2, -189),
			Yaw = 180,
			Lines = { "Keep your weapon sheathed in the market, friend.", "Quiet day. Too quiet." },
		},
		{ Position = Vector3.new(-23, 26, -196), Yaw = 0 }, -- gate front wall walk (gate towers end at 20)
		{ Position = Vector3.new(23, 26, -196), Yaw = 0 },
		{ Position = Vector3.new(-115, 26, -68), Yaw = 90 }, -- west wall walk, looks out
		{ Position = Vector3.new(94, 26, 2), Yaw = -90 }, -- east wall walk, looks out
	},
	StallMarkerOffset = 6.6, -- errand "!" over a stall keeper: clears the awning (body centre + this)
	-- At night (gate up): floating hints over the lever and the bell, and a short message to players in
	-- town (client TownAmbience reads the workspace attribute).
	GateHint = {
		Attribute = "TownGateRaised",
		InsideText = "Gate shut for the night - walk up and it opens",
		OutsideText = "Walk up and the bridge comes down",
		Message = "Night falls: the gate is shut. Walk up to it and the guards open it for you.",
		Size = Vector2.new(9, 2.2), -- studs
		Height = 4.5,
		MaxDistance = 120,
		PromptDistance = 14,
	},
	BellPost = Vector3.new(9, 0, -234), -- outside, at the end of the bridge
	Lever = Vector3.new(-5.2, 1.0, -192), -- inside the gate passage

	Farmyard = {
		Coop = { Position = Vector3.new(66, 0, -28), Yaw = 90 },
		HayBales = {
			Vector3.new(48, 0, -32),
			Vector3.new(51, 0, -33),
			Vector3.new(49.5, 1.6, -32.5),
			Vector3.new(70, 0, -10),
			Vector3.new(44, 0, -12),
		},
		Trough = { Position = Vector3.new(56, 0, -36), Yaw = 0 },
		Fence = { Min = Vector2.new(40, -42), Max = Vector2.new(74, -2) }, -- low fence, open towards the town
	},

	Chickens = {
		Count = 12,
		Center = Vector3.new(56, 0, -22), -- they wander around here...
		WanderRadius = 15,
		MaxRadius = 34, -- ...and never flee further than this
		WalkSpeed = 3,
		RunSpeed = 15,
		FleeRadius = 10, -- a player this close makes them run
		UpdateRange = 260, -- no animation when the camera is further away
		ExtraWanderRadius = 5,
		ExtraMaxRadius = 10,
		Extra = { -- a few wander the market and the plaza too
			Vector3.new(4, 0, -95),
			Vector3.new(-6, 0, -60),
			Vector3.new(6, 0, 12),
		},
	},

	-- Trees inside the town (fixed spots) and a forest ring outside the moat (random, fixed seed).
	Trees = {
		Inside = {
			Vector3.new(-24, 0, -44),
			Vector3.new(24, 0, -46),
			Vector3.new(-34, 0, -8),
			Vector3.new(34, 0, 10),
			Vector3.new(-50, 0, 66),
			Vector3.new(52, 0, 66),
			Vector3.new(-72, 0, 66),
			Vector3.new(74, 0, -134),
			Vector3.new(-70, 0, -140),
			Vector3.new(-46, 0, 14),
			Vector3.new(52, 0, 42),
		},
		ForestCount = 90,
		ForestSeed = 24,
		ForestInner = 26, -- studs beyond the moat's outer bank
		ForestOuter = 120,
		RoadClear = 16, -- half-width kept clear along the road south of the bridge
		-- Asta's #172 run: three forest trees stood in the Biter Den's fight ring, their crowns over the
		-- first fight on a phone. No forest tree this close to a wild camp's centre.
		CampClear = 30,
	},

	-- Bunting strings across the market street: { from, to }.
	Bunting = {
		{ Vector3.new(-10.5, 9, -140), Vector3.new(10.5, 9, -119) },
		{ Vector3.new(10.5, 9, -140), Vector3.new(-10.5, 9, -119) },
		{ Vector3.new(-10.5, 9, -98), Vector3.new(10.5, 9, -77) },
		{ Vector3.new(10.5, 9, -98), Vector3.new(-10.5, 9, -77) },
	},

	-- Client ambience. Our own sounds (Config.CustomAudioIds, Zora 3) where we have one; the rest
	-- stay EMPTY: pick free library sounds in Studio's Toolbox and paste their numbers. Empty = silent.
	-- Volumes for our own files come from their measured loudness: beds ~9 dB under the music,
	-- fountain / forge a little louder up close (AudioConfig.Ambience has the formula).
	Sounds = {
		Birds = { Ids = Custom.list("lo_amb_town_day"), Volume = 0.72, When = "Day", TownOnly = true },
		Crickets = { Ids = Custom.list("lo_amb_town_night"), Volume = 0.08, When = "Night" },
		-- market crowd: file RMS -28 dB; 0.35 measured ~17 dB under the music in Studio (3.12), so
		-- 0.85 sits it near the fountain; Compress keeps its clangs (file peaks -1.6 dB) from jumping out
		Market = {
			Ids = Custom.list("lo_amb_market"),
			Volume = 0.85,
			Compress = -24,
			When = "Day",
			Position = Vector3.new(0, 4, -100),
			RollOff = 70,
		},
		Fountain = {
			Ids = Custom.list("lo_amb_fountain"),
			Volume = 0.7,
			When = "Always",
			Position = Vector3.new(0, 3, -50),
			RollOff = 35,
		},
		Forge = {
			Ids = Custom.list("lo_amb_forge"),
			Volume = 0.45,
			When = "Always",
			Position = Vector3.new(-18, 3, 12),
			RollOff = 35,
		},
		-- coop clucking: file RMS -31 dB (clucks with short gaps); 0.55 measured -42 dB, a bit low
		Chickens = {
			Ids = Custom.list("lo_amb_chickens"),
			Volume = 0.8,
			When = "Day",
			Position = Vector3.new(56, 2, -22),
			RollOff = 45,
		},
	} :: { [string]: AmbientSound },
	-- Client TownLife plays each loop as two crossfading copies (hides seams and repeats).
	AmbientLoopOverlap = 3, -- seconds the two copies overlap
	AmbientStartSpread = 0.4, -- the next copy starts at a random point in this first part of the file
	-- One-shot sounds the server plays at the gate (empty = silent).
	BridgeSoundIds = Custom.list("lo_bridge"),
	BellSoundIds = Custom.list("lo_bell"),
	BridgeVolume = 0.5,
	BellVolume = 0.6,

	Talk = {
		PromptDistance = 10,
		BubbleSeconds = 5,
		-- lines for anyone without their own
		GuardLines = {
			"All quiet on the wall.",
			"I've watched this road for twenty years. Nothing gets past me.",
			"Creatures stir beyond the portal. Stay sharp, hero.",
		},
		TownsfolkLines = { "Lovely day, isn't it?", "Mind the chickens!" },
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

deepFreeze(TownConfig)
return TownConfig
