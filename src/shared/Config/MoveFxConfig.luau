--!strict
-- Small "alive" effects on heroes (Nir 3.12: the whole game should feel fun). Client only, cosmetic,
-- every hero (yours and friends nearby), arena and open world. Client: src/client/MoveFx.luau.
--   * Dust: puffs at the feet while a hero runs. The ground decides the look (dirt, sand, snow, ash).
--   * Heal: soft green sparkles rising while a hero's health goes up (rest regen, heals), and a
--     "+N" float for a big heal.
--   * Arrive: a short light column + ring when a hero (re)spawns.
-- All numbers live here.

local C = Color3.fromRGB

export type DustLook = {
	Color: Color3,
	Rate: number, -- particles per second at full run speed
	Size: number, -- studs at the start of a puff
	Transparency: number, -- start transparency (fades to 1)
}

local MoveFxConfig = {
	-- Which heroes get effects. Phones track fewer.
	Range = 70, -- studs from the camera
	MaxHeroes = 6,
	MaxHeroesPhone = 3,
	TickSeconds = 0.1, -- the check runs 10 times a second, not every frame

	Dust = {
		MinSpeed = 6, -- studs/s on the ground before any dust (walk 16)
		FullSpeed = 16, -- at this speed the full Rate is used
		Lifetime = NumberRange.new(0.35, 0.6),
		Speed = NumberRange.new(1.5, 3),
		Spread = 70, -- degrees around "up and back"
		Rise = 2.5, -- puffs drift up this much per second (gravity)
		PhoneRateScale = 0.6,
		-- By world zone kind first (the zone look wins over the part material).
		Kinds = { Frost = "Snow", Ember = "Ash" } :: { [string]: string },
		-- Then by the ground material under the feet. Missing = no dust (water, glass, neon...).
		Materials = {
			Grass = "Dirt",
			LeafyGrass = "Dirt",
			Ground = "Dirt",
			Mud = "Dirt",
			Pebble = "Dirt",
			Sand = "Sand",
			Sandstone = "Sand",
			Snow = "Snow",
			Glacier = "Snow",
			Ice = "Snow",
			Basalt = "Ash",
			CrackedLava = "Ash",
			Slate = "Stone",
			Rock = "Stone",
			Cobblestone = "Stone",
			Brick = "Stone",
			Concrete = "Stone",
			Asphalt = "Stone",
			Limestone = "Stone",
			Salt = "Sand",
			Wood = "Stone",
			WoodPlanks = "Stone",
			Plastic = "Stone",
			SmoothPlastic = "Stone",
		} :: { [string]: string? },
		Looks = {
			Dirt = { Color = C(150, 128, 95), Rate = 14, Size = 0.9, Transparency = 0.4 },
			Sand = { Color = C(222, 200, 150), Rate = 16, Size = 1.0, Transparency = 0.35 },
			Snow = { Color = C(240, 248, 255), Rate = 16, Size = 1.1, Transparency = 0.35 },
			Ash = { Color = C(85, 80, 80), Rate = 12, Size = 0.9, Transparency = 0.4 },
			Stone = { Color = C(175, 170, 160), Rate = 6, Size = 0.7, Transparency = 0.6 }, -- faint
		} :: { [string]: DustLook },
	},

	Heal = {
		MinStep = 0.5, -- health gained since the last check before sparkles show
		SparkleSeconds = 0.6, -- sparkles keep going this long after the last gain
		Rate = 10,
		Color = C(110, 255, 140),
		BigRatio = 0.15, -- a gain of 15% of max health within BigWindow shows "+N"
		BigWindow = 1.0,
		NumberColor = C(120, 255, 150),
	},

	Arrive = {
		Seconds = 0.8,
		ColumnHeight = 14,
		ColumnWidth = 3.2,
		RingSize = 9,
		Color = C(255, 240, 190),
		Sparkles = 18,
		LightRange = 14,
		SkipFirstSeconds = 3, -- no burst for heroes that were already there when you joined
	},
}

return MoveFxConfig
