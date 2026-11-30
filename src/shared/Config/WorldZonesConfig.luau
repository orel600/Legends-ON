--!strict
-- World zones (Nir 29.11, open world = Nir's area): new lands past the edge of the lobby meadow, each
-- with its own ground, props, weather and light. Walk off the meadow's north edge into the snow of
-- Frostfang Peaks, or off its west edge into the lava fields of the Ember Wastes.
--   * server WorldZonesService builds the ground, cliffs, props and lava, and sets the player
--     attribute Zone = <Id> while you stand inside (Town/Meadow stay TownService's).
--   * client ZoneLook blends the light to the zone's Look, adds its weather and shows its name.
-- Each zone also has two creature camps (WildConfig.Camps, tougher than the forest ones).
-- Axes as in TownConfig: +Z north (town hall side), -Z south (gate). Ground top y = 0.1 (as the grass).
-- All numbers are PROPOSALS: tune after a phone playtest.

local C = Color3.fromRGB

export type Look = {
	Brightness: number,
	Ambient: Color3,
	OutdoorAmbient: Color3,
	ColorShift_Top: Color3,
	ExposureCompensation: number,
	Haze: { Density: number, Offset: number, Color: Color3, Decay: Color3, Glare: number, Haze: number },
	Grade: { Brightness: number, Contrast: number, Saturation: number, TintColor: Color3 },
}

export type Weather = {
	Texture: string,
	Color: ColorSequence,
	Rate: number, -- particles per second at full blend (phone: keep low)
	Lifetime: NumberRange,
	Speed: NumberRange,
	Size: NumberSequence,
	Rise: boolean?, -- particles drift up (embers) instead of falling (snow)
	Spread: number, -- emitter square width around the camera, studs
}

export type Zone = {
	Id: string, -- player attribute Zone; never rename (other systems compare it)
	Name: string, -- player-facing
	Tagline: string, -- player-facing, under the name when you walk in
	Kind: "Frost" | "Ember", -- which prop set WorldZonesService builds
	Min: Vector2, -- x/z box of the zone (the ground slab and the Zone attribute)
	Max: Vector2,
	OpenSide: "South" | "East", -- the side that touches the meadow (no cliff there)
	Gate: Vector3, -- ground point of the entrance arch (on the meadow edge)
	GateYaw: number, -- degrees about +Y; 0 = the arch's sign faces -Z (south, toward the meadow)
	Ground: { Color: Color3, Material: Enum.Material, Patch: Color3, PatchMaterial: Enum.Material },
	Cliff: { Color: Color3, Cap: Color3?, Material: Enum.Material },
	Props: { Seed: number, Trees: number, Rocks: number, Crystals: number },
	Look: Look,
	Weather: Weather,
}

export type LavaStrip = { Center: Vector3, Size: Vector2, Yaw: number }

local WorldZonesConfig = {
	FolderName = "WorldZones",
	CheckSeconds = 0.5, -- server Zone attribute check
	GroundTop = 0.1,
	GroundDepth = 4,
	CliffHeight = NumberRange.new(28, 46),
	CliffStep = 16, -- studs between cliff rocks along an edge
	PropClear = 22, -- props keep this far from camp centres and the gate
	BlendSeconds = 2.5, -- client: light fades this long into / out of a zone
	BannerSeconds = 3.5,

	-- Ember Wastes lava: stand in it and it burns (server, players only).
	Lava = {
		TickSeconds = 0.5,
		Damage = 6, -- per tick
		RootHeight = 5, -- burns only while your HumanoidRootPart is below this y (jumping over is fine)
		Color = C(255, 110, 30),
		Glow = C(255, 140, 60),
	},

	Zones = {
		{
			Id = "Frostfang",
			Name = "Frostfang Peaks",
			Tagline = "Cold winds. Colder claws.",
			Kind = "Frost",
			Min = Vector2.new(-150, 260),
			Max = Vector2.new(150, 560),
			OpenSide = "South",
			Gate = Vector3.new(0, 0, 268),
			GateYaw = 0,
			Ground = {
				Color = C(232, 240, 248),
				Material = Enum.Material.Snow,
				Patch = C(178, 214, 236),
				PatchMaterial = Enum.Material.Ice,
			},
			Cliff = { Color = C(118, 128, 146), Cap = C(240, 246, 252), Material = Enum.Material.Slate },
			Props = { Seed = 41, Trees = 70, Rocks = 34, Crystals = 22 },
			Look = {
				Brightness = 2.7,
				Ambient = C(112, 126, 150),
				OutdoorAmbient = C(152, 172, 204),
				ColorShift_Top = C(214, 232, 255),
				ExposureCompensation = 0.15,
				Haze = {
					Density = 0.4,
					Offset = 0.22,
					Color = C(214, 228, 248),
					Decay = C(150, 172, 212),
					Glare = 0.1,
					Haze = 2,
				},
				Grade = { Brightness = 0.03, Contrast = 0.06, Saturation = -0.12, TintColor = C(226, 238, 255) },
			},
			Weather = {
				Texture = "rbxasset://textures/particles/sparkles_main.dds",
				Color = ColorSequence.new(C(255, 255, 255)),
				Rate = 70,
				Lifetime = NumberRange.new(5, 7),
				Speed = NumberRange.new(6, 10),
				Size = NumberSequence.new(0.35),
				Spread = 110,
			},
		},
		{
			Id = "Ember",
			Name = "Ember Wastes",
			Tagline = "The ground itself wants you dead.",
			Kind = "Ember",
			Min = Vector2.new(-560, -150),
			Max = Vector2.new(-260, 150),
			OpenSide = "East",
			Gate = Vector3.new(-268, 0, 0),
			GateYaw = -90,
			Ground = {
				Color = C(58, 48, 46),
				Material = Enum.Material.Basalt,
				Patch = C(92, 64, 52),
				PatchMaterial = Enum.Material.CrackedLava,
			},
			Cliff = { Color = C(42, 36, 36), Material = Enum.Material.Basalt },
			Props = { Seed = 77, Trees = 26, Rocks = 40, Crystals = 18 },
			Look = {
				Brightness = 1.7,
				Ambient = C(112, 64, 48),
				OutdoorAmbient = C(152, 88, 62),
				ColorShift_Top = C(255, 152, 92),
				ExposureCompensation = -0.05,
				Haze = {
					Density = 0.46,
					Offset = 0.08,
					Color = C(206, 112, 72),
					Decay = C(92, 32, 30),
					Glare = 0.45,
					Haze = 2.6,
				},
				Grade = { Brightness = -0.02, Contrast = 0.16, Saturation = 0.08, TintColor = C(255, 218, 196) },
			},
			Weather = {
				Texture = "rbxasset://textures/particles/sparkles_main.dds",
				Color = ColorSequence.new(C(255, 150, 60), C(110, 100, 96)),
				Rate = 45,
				Lifetime = NumberRange.new(4, 6),
				Speed = NumberRange.new(2, 5),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0.1) }),
				Rise = true,
				Spread = 90,
			},
		},
	} :: { Zone },

	-- Ember Wastes lava rivers (ground points; keep them clear of the camps and the gate).
	LavaStrips = {
		{ Center = Vector3.new(-330, 0, 40), Size = Vector2.new(70, 9), Yaw = 25 },
		{ Center = Vector3.new(-420, 0, -10), Size = Vector2.new(110, 11), Yaw = -10 },
		{ Center = Vector3.new(-505, 0, -95), Size = Vector2.new(60, 8), Yaw = 60 },
		{ Center = Vector3.new(-400, 0, 115), Size = Vector2.new(70, 8), Yaw = -35 },
	} :: { LavaStrip },

	Text = {
		Burning = "Lava! Get out!",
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

deepFreeze(WorldZonesConfig)
return WorldZonesConfig
