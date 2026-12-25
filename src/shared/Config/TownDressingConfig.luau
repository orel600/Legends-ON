--!strict
-- Town dressing (Nir 30.11: "the first town inside the walls should look WOW"): detail added on top of the
-- town TownService builds, so the walls read as real stone walls and the market as a lived-in market.
-- Server: TownDressing places it once after the town is built. Client: TownAmbience runs the day/night
-- particles and the warm glow while you are in the town. Everything is plain anchored Parts (no meshes,
-- no uploads). Small pieces are decor (no collision / shadow / touch / query) to stay cheap on phones.
-- All numbers are PROPOSALS: tune after a Studio walk-through. Axes and Yaw as in TownConfig.

local C = Color3.fromRGB

export type Clutter = { Kind: string, Position: Vector3, Yaw: number }
export type Signpost = { Position: Vector3, Boards: { { Text: string, Direction: Vector3 } } }

local TownDressingConfig = {
	Enabled = true,
	-- Phones (Studio 30.11: town had 889 shadow casters): dressing never casts shadows except roofs; wall
	-- pieces under this size (studs, largest side) stop casting too.
	ShadowMinStuds = 8,
	-- Town pieces (any builder) that never cast shadows; forest leaves past the moat don't either.
	NoShadowNames = {
		"Trunk",
		"Stair",
		"Step",
		"Steps",
		"Footing",
		"Post",
		"FencePost",
		"FenceRail",
		"Bank",
		"Rim",
		"Bar",
		"Street",
		"HayBale",
		"Pedestal",
		"Bowl",
		"Counter",
		"Pole",
		-- flat ground pieces (their shadow is never seen)
		"Road",
		"Grass",
		"Square",
		"Landing",
		"RampIn",
		"RampOut",
		"Threshold",
		"Floor",
		"Joint",
		"Trough",
	},
	-- One knob for phones: scales every random count (stones, moss, streaks). 1 = as tuned below.
	Density = 1,
	Seed = 30,

	-- The big wall faces: the old flat slab becomes stone (material + shades), and gets a sloped stone
	-- foot, single stones that stand out, a corbelled parapet, drain streaks, moss and putlog holes.
	Wall = {
		-- Studio 30.11: Cobblestone read as busy crazy paving on 26-stud walls -> calm Slate; the single
		-- stones below carry the "built from blocks" look.
		Material = Enum.Material.Slate,
		TowerMaterial = Enum.Material.Slate,
		Color = C(138, 131, 120),
		TowerColor = C(116, 111, 104),
		StoneShades = { C(150, 143, 130), C(124, 118, 109), C(162, 154, 138), C(110, 104, 98) },
		Plinth = { Height = 4.5, Depth = 2.4, Color = C(104, 99, 94), Material = Enum.Material.Rock },
		-- Stones on a course grid (rows of this height), standing out a little from the face.
		Stones = {
			CourseHeight = 2.2,
			Width = NumberRange.new(2.2, 4.6),
			Protrude = 0.28,
			OuterPerArea = 1 / 80, -- stones per square stud of wall face
			InnerPerArea = 1 / 150,
			Material = Enum.Material.Slate,
		},
		Corbels = { Step = 6, Size = Vector3.new(1.2, 1.6, 1.5), Drop = 2.7, Embed = 0.5 },
		Ledge = { Height = 0.9, Protrude = 0.9, Drop = 1.35 },
		MerlonCap = { Height = 0.45, Overhang = 0.3, SlitEvery = 3, GateSideReach = 60 }, -- caps within this of the gate
		Streaks = { PerLength = 1 / 26, Width = NumberRange.new(0.6, 1.1), Length = NumberRange.new(5, 11) },
		StreakColor = C(84, 82, 76),
		Moss = {
			PerLength = 1 / 20,
			Colors = { C(70, 96, 48), C(84, 112, 54), C(58, 82, 44) },
			MerlonChance = 0.3,
		},
	},

	Tower = {
		Plinth = { Height = 5.5, Depth = 2.6 },
		Quoin = { Row = 3.2, Long = 2.9, Short = 1.6, Protrude = 0.18, Color = C(168, 160, 146) },
		Corbels = 3, -- per side, under the top ledge
		-- Pointed slate roof on the two square gate towers (round towers: RoundRoof). The flag moves up
		-- onto the peak.
		Roof = {
			Height = 14,
			Overhang = 1.3,
			Colors = { C(62, 70, 96), C(96, 58, 52), C(70, 84, 74), C(84, 70, 98) }, -- slate blue, rust, moss, plum
			Finial = C(214, 170, 62),
		},
		-- Carcassonne's round towers: tall pointed cones (Sides = flat faces of the cone; no shadows).
		RoundRoof = { Height = 15, Overhang = 1.2, Sides = 8 },
	},

	Gate = {
		Banner = { Size = Vector2.new(4.4, 12), TopY = 31, InsetX = 0 }, -- on each gate tower's outer face
		Arch = { Radius = 5.2, Stones = 11, StoneSize = Vector3.new(1.15, 1.9, 0.7) },
		CrestY = 19.6,
	},

	-- Climbing ivy: this many patches spread over the wall faces (mostly outside), clear of towers.
	IvyCount = 9,
	IvyHeight = NumberRange.new(12, 20),
	IvyColors = { C(58, 98, 46), C(72, 116, 52), C(48, 84, 40) },

	-- Shop fronts, by the building's Sign: a hanging sign with an icon, striped awnings over the lower
	-- windows, flower boxes and goods by the door.
	ShopFronts = {
		["The Rusty Tankard"] = "Tavern",
		["Potions & Brews"] = "Potions",
		["General Goods"] = "General",
		["The Golden Loaf"] = "Bakery",
	} :: { [string]: string },
	HangingSign = { Scale = 1.5 }, -- Studio 30.11: the icons were too small to read
	FlowerBoxEvery = 2, -- houses: every Nth house gets flower boxes (shops always do)
	FlowerColors = { C(232, 84, 120), C(250, 214, 70), C(240, 240, 236), C(150, 110, 220), C(240, 130, 60) },

	-- Extra life on the streets: carts, wood piles, sacks, barrels by the walls.
	Clutter = {
		{ Kind = "Cart", Position = Vector3.new(-15.5, 0, -146), Yaw = 70 }, -- (clear of the MARKET arch)
		{ Kind = "Woodpile", Position = Vector3.new(-40, 0, -88), Yaw = 0 },
		{ Kind = "Sacks", Position = Vector3.new(22.5, 0, -132), Yaw = 20 },
		{ Kind = "Barrels", Position = Vector3.new(-42, 0, -145), Yaw = 0 },
		{ Kind = "Barrels", Position = Vector3.new(88, 0, -100), Yaw = 90 },
		{ Kind = "Woodpile", Position = Vector3.new(-87.5, 0, -30), Yaw = 90 },
		{ Kind = "WeaponRack", Position = Vector3.new(-52, 0, -138.5), Yaw = 180 },
		{ Kind = "Cart", Position = Vector3.new(30, 0, -58), Yaw = -20 },
		{ Kind = "Sacks", Position = Vector3.new(-23.5, 0, -64), Yaw = -10 },
		{ Kind = "Well", Position = Vector3.new(-30, 0, -30), Yaw = 0 },
		-- the gate market (forecourt): the traders' carts and stock behind their stalls
		{ Kind = "Cart", Position = Vector3.new(-29, 0, -167), Yaw = 100 },
		{ Kind = "Barrels", Position = Vector3.new(27, 0, -181), Yaw = 0 },
		{ Kind = "Sacks", Position = Vector3.new(26.5, 0, -165), Yaw = 30 },
		{ Kind = "Barrels", Position = Vector3.new(-26, 0, -182), Yaw = 90 },
	} :: { Clutter },

	-- Signposts (audit 30.11: nothing told players where the new zones are). Direction is where the
	-- board's pointed end points (flat, any length); Text is player-facing.
	Signposts = {
		{
			Position = Vector3.new(-15, 0, -242), -- outside, beside the road past the bridge
			Boards = {
				{ Text = "Ember Wastes (west)", Direction = Vector3.new(-1, 0, 0.1) },
				{ Text = "Frostfang Peaks (south)", Direction = Vector3.new(-0.55, 0, 1) },
				{ Text = "Wild Lands", Direction = Vector3.new(0.3, 0, -1) },
			},
		},
		{
			Position = Vector3.new(-9, 0, -60), -- the fountain square
			Boards = {
				{ Text = "Gate - Frostfang - Ember", Direction = Vector3.new(0, 0, -1) },
				{ Text = "Town Hall - Portals", Direction = Vector3.new(0, 0, 1) },
			},
		},
	} :: { Signpost },

	-- Particles (built-in Roblox textures only). Day = dust in the sun over the market; Night = fireflies
	-- over the green; Always = sparks at the forge. Volumes: centre + size.
	Fx = {
		Dust = {
			{ Center = Vector3.new(0, 6, -100), Size = Vector3.new(22, 10, 96) },
			{ Center = Vector3.new(0, 6, -50), Size = Vector3.new(30, 10, 30) },
		},
		Fireflies = {
			{ Center = Vector3.new(56, 3, -22), Size = Vector3.new(36, 4, 40) },
			{ Center = Vector3.new(-45, 3, 40), Size = Vector3.new(40, 4, 40) },
			{ Center = Vector3.new(0, 3, -50), Size = Vector3.new(30, 4, 30) },
			{ Center = Vector3.new(50, 3, 50), Size = Vector3.new(30, 4, 30) },
		},
		Sparks = { Position = Vector3.new(-18, 3.6, 12) },
		DustRate = 5,
		FireflyRate = 15,
	},

	-- Client glow while your Zone is the town (or the meadow around it); off everywhere else, so the
	-- arena and the wild zones keep their own look.
	Glow = {
		Zones = { "Town", "Meadow" }, -- where TownAmbience switches the day / night particles
		-- SUPERSEDED (LO-STAGE0 item 3, 12-25): Bloom, SunRays and FadeSeconds are no longer read. The town
		-- glow is owned by PostGlow alone (PolishConfig.PostGlow.Zones.Town / Meadow carry these numbers).
		-- Kept as the record of the Studio 30.11 tuning (white plaster blew out at night -> higher
		-- threshold, and NightShare of it after dark).
		Bloom = { Intensity = 0.35, Size = 28, Threshold = 1.8, NightShare = 0.4 },
		SunRays = { Intensity = 0.05, Spread = 0.7 },
		FadeSeconds = 2,
		TorchFlicker = 0.18, -- +- share of a torch light's brightness (PC only)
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

deepFreeze(TownDressingConfig)
return TownDressingConfig
