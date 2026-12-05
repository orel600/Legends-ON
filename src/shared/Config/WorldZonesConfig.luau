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
	-- Legacy Lighting fog colour (Studio 1.12: the town's beige fog still showed far off in a zone)
	FogColor: Color3?,
	-- Optional night lift (blended in by TownClock.nightAmount) so a dark zone stays readable.
	Night: {
		Ambient: Color3,
		OutdoorAmbient: Color3,
		ExposureCompensation: number,
		HazeDensity: number?, -- thinner haze at night (dense haze turns black in the dark)
		GradeBrightness: number?,
		HazeColor: Color3?, -- night haze colours, switched once mid-dusk (colours do not blend well)
		HazeDecay: Color3?,
		TintColor: Color3?, -- night grade tint (blends with the night amount)
		Brightness: number?, -- night sun/moon brightness (blends with the night amount)
		FogColor: Color3?, -- night fog colour (blends with the night amount)
	}?,
}

-- One particle layer of a zone's weather (client ZoneLook). The emitter is a flat box that follows
-- the camera: "Sky" layers hang Height studs above the camera, "Ground" layers sit Height studs above
-- the zone's ground. Alive particles ~= Rate x Lifetime: keep that small (phones get PhoneRateScale).
export type Layer = {
	Name: string,
	Texture: string,
	Color: ColorSequence,
	Rate: number, -- particles per second at full blend on PC
	Lifetime: NumberRange,
	Speed: NumberRange,
	Size: NumberSequence,
	Transparency: NumberSequence?, -- default: fade in, hold, fade out
	Direction: ("Down" | "Up")?, -- default "Down"
	Acceleration: Vector3?, -- drift / wind (default a light breeze)
	Drag: number?,
	SpreadAngle: number?, -- degrees off the direction (default 18)
	RotSpeed: NumberRange?, -- spin (flakes, leaves)
	LightEmission: number?,
	LightInfluence: number?, -- default 0.6
	Anchor: "Sky" | "Ground",
	Height: number,
	Thickness: number?, -- emitter box height (default 1)
	Spread: number, -- emitter square width around the camera, studs
	Time: ("Day" | "Night")?, -- only by day / by night (fades with the dusk/dawn hour)
	PhoneScale: number?, -- overrides PhoneRateScale for this layer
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
	Cliff: { Color: Color3, Cap: Color3?, Band: Color3?, Material: Enum.Material }, -- Band: rock seam between tiers (no Cap)
	Props: { Seed: number, Trees: number, Rocks: number, Crystals: number },
	Look: Look,
	HazeDip: number?, -- overrides BorderBand.HazeDip (a stronger dip hides a bigger haze colour jump)
	Layers: { Layer },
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
	BlendSeconds = 2.5, -- client: lobby weather (meadow) fades this long in / out
	-- Client: a world zone's light and weather grow with how deep you walk in, across a band
	-- straddling its edge (Width studs: half outside, half inside), not on a timer (Kat + Claude,
	-- 1.12). HazeDip thins the haze at the band's middle, where its colour switches.
	BorderBand = { Width = 40, HazeDip = 0.6 },
	SettleSeconds = 0.5, -- after a stage run, wait this long before re-reading the server's light
	FollowSeconds = 0.8, -- the on-screen weight catches up with a jump (waystone travel) this fast
	PhoneFogScale = 0.7, -- touch devices: zone haze density x this (heavy fog renders darker on phones)
	BannerSeconds = 3.5,
	PhoneRateScale = 0.6, -- touch devices: weather particle rates x this (PhoneScale per layer wins)

	-- Lobby areas (player attribute Zone = Town / Meadow, set by TownService) can have weather too;
	-- their light stays the server's (TownConfig.Lighting). The town's own dust and fireflies are
	-- TownAmbience's (PR #31), so Town has no layers here.
	Lobby = {
		Meadow = {
			Layers = {
				{ -- golden pollen hanging in the sunlight
					Name = "Pollen",
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					Color = ColorSequence.new(C(255, 236, 150)),
					Rate = 10,
					Lifetime = NumberRange.new(6, 9),
					Speed = NumberRange.new(0.2, 0.8),
					Size = NumberSequence.new(0.18),
					Direction = "Up",
					Acceleration = Vector3.new(0.6, 0.1, 0.3),
					SpreadAngle = 180,
					LightEmission = 0.4,
					Anchor = "Ground",
					Height = 2,
					Thickness = 8,
					Spread = 60,
					Time = "Day",
				},
				{ -- the odd leaf tumbling down
					Name = "Leaves",
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					Color = ColorSequence.new(C(140, 168, 70), C(200, 150, 60)),
					Rate = 4,
					Lifetime = NumberRange.new(5, 7),
					Speed = NumberRange.new(2, 3),
					Size = NumberSequence.new(0.4),
					RotSpeed = NumberRange.new(-180, 180),
					Acceleration = Vector3.new(2.5, 0, 1),
					LightInfluence = 1,
					Anchor = "Sky",
					Height = 18,
					Spread = 70,
				},
			},
		},
	} :: { [string]: { Layers: { Layer } } },

	-- The lobby's (town + meadow) night haze and fog, applied by ZoneLook (Noelle 5, Studio 2.12: the
	-- day's cream haze 214,200,176 painted the far horizon peaks pale cream against the black sky).
	LobbyNight = {
		HazeColor = C(34, 40, 62), -- deep night blue
		HazeDecay = C(18, 20, 34),
		HazeDensity = 0.3,
		Haze = 1.2,
		FogColor = C(22, 26, 40),
		-- the lobby's night fill = its old daytime fill (the day got deeper for shadows 5.12; nights
		-- were tuned for readability and stay as they were)
		Ambient = C(96, 90, 84),
		OutdoorAmbient = C(138, 132, 124),
		Brightness = 2.4, -- the old sun by night too (Asta 5.12: 2.8 made nights brighter than before)
	},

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
				-- Shadow pass 5.12: only Ambient cut (was 112,126,150). Asta: any OutdoorAmbient cut took the
				-- sky's blue out of the fill and turned the snow grey-lilac under the warm sun, exposure did
				-- not fix the colour. OutdoorAmbient, sun and exposure stay as they were.
				Brightness = 2.7,
				Ambient = C(92, 104, 126),
				OutdoorAmbient = C(152, 172, 204),
				ColorShift_Top = C(214, 232, 255),
				ExposureCompensation = 0.15,
				Night = { -- the old fill by night (nights stay as they were)
					Ambient = C(112, 126, 150),
					OutdoorAmbient = C(152, 172, 204),
					ExposureCompensation = 0.15,
					Brightness = 2.7,
				},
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
			Layers = {
				{
					Name = "Snow",
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					-- a cool blue-white, a touch bigger: pure white flakes vanished against the snow
					-- ground on a phone (Studio 1.12)
					Color = ColorSequence.new(C(206, 222, 246)),
					Rate = 70,
					Lifetime = NumberRange.new(5, 7),
					Speed = NumberRange.new(6, 10),
					Size = NumberSequence.new(0.6),
					LightInfluence = 0.35,
					PhoneScale = 1, -- still too sparse on a phone at 0.8 (Studio retest 1.12)
					RotSpeed = NumberRange.new(-60, 60),
					Anchor = "Sky",
					Height = 35,
					Spread = 70, -- tighter box = denser snow near the camera
				},
				{ -- a gust now and then: flakes blown sideways past the camera
					Name = "Gust",
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					Color = ColorSequence.new(C(240, 248, 255)),
					Rate = 14,
					Lifetime = NumberRange.new(2, 3),
					Speed = NumberRange.new(1, 3),
					Size = NumberSequence.new(0.25),
					Acceleration = Vector3.new(26, -2, 9),
					Drag = 0.4,
					SpreadAngle = 60,
					Anchor = "Ground",
					Height = 6,
					Thickness = 8,
					Spread = 70,
				},
				{ -- low drifting snow mist around your feet
					Name = "Mist",
					Texture = "rbxasset://textures/particles/smoke_main.dds",
					Color = ColorSequence.new(C(236, 244, 255)),
					Rate = 3,
					Lifetime = NumberRange.new(7, 10),
					Speed = NumberRange.new(0.5, 1.5),
					Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 10), NumberSequenceKeypoint.new(1, 16) }),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.3, 0.82),
						NumberSequenceKeypoint.new(0.7, 0.85),
						NumberSequenceKeypoint.new(1, 1),
					}),
					Direction = "Up",
					Acceleration = Vector3.new(3, 0, 1),
					SpreadAngle = 80,
					Anchor = "Ground",
					Height = 1.5,
					Spread = 90,
					PhoneScale = 0, -- big soft sprites cost the most on phone GPUs: PC only
				},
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
			-- (Noelle 4: 42,36,36 read as a pure black silhouette at noon)
			-- (Studio 1.12: 72,62,60 Basalt still read pure black in shade at noon; Rock takes ambient better)
			Cliff = { Color = C(112, 90, 82), Band = C(74, 56, 52), Material = Enum.Material.Rock },
			Props = { Seed = 77, Trees = 26, Rocks = 40, Crystals = 18 },
			Look = {
				-- (Noelle 4, Studio 1.12: cliff faces turned away from the sun were pure black at noon)
				-- Shadow pass 5.12: any fill cut pushed the cliffs back toward black (Asta: near-black pixels
				-- 10% -> 13-16%), so Ember keeps its light. It already has the most contrast of all zones.
				Brightness = 1.7,
				Ambient = C(140, 84, 64),
				OutdoorAmbient = C(178, 108, 78),
				ColorShift_Top = C(255, 152, 92),
				ExposureCompensation = 0.05,
				Haze = {
					Density = 0.46,
					Offset = 0.08,
					Color = C(206, 112, 72),
					Decay = C(92, 32, 30),
					Glare = 0.45,
					Haze = 2.6,
				},
				Grade = { Brightness = -0.02, Contrast = 0.16, Saturation = 0.08, TintColor = C(255, 218, 196) },
				-- Studio 1.12 (Asta, fog test): the pale far band at night was the town's beige legacy fog
				FogColor = C(150, 84, 60),
				-- Studio 1.12: at night the basalt went almost black away from the lava
				-- Noelle 4 (1.12 tour): the far cliffs washed out pale in the orange night haze. Thinner haze
				-- and a little less lift keep them dark red-black against the glow; the near ground stays readable.
				Night = {
					-- Studio 1.12 (ccffbd3): Ambient 158,98,78 and moonlight at 1.7 still lit the far cliffs pale
					-- Noelle 5 (Studio 2.12): night very dark away from the lava -> a little more lift
					Ambient = C(116, 66, 52),
					Brightness = 1.0,
					-- Studio 1.12 (raycast): the far Rock cliffs lit by 150,92,72 at +0.4 read as a pale stone
					-- band against the black sky. Less sky light, less exposure, and a red night tint.
					OutdoorAmbient = C(124, 70, 52),
					ExposureCompensation = 0.4,
					HazeDensity = 0.22, -- 0.28 washed the cliffs pale, 0.17 left the far horizon bare grey
					-- the day's orange haze turned the far horizon a flat pale grey at night: smoky ember red
					HazeColor = C(96, 40, 28),
					HazeDecay = C(40, 14, 12),
					GradeBrightness = 0.03,
					TintColor = C(255, 184, 160),
					FogColor = C(40, 14, 12),
				},
			},
			HazeDip = 0.85, -- the orange haze is a big jump from the meadow's (Studio 1.12)
			Layers = {
				{
					Name = "Embers",
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					Color = ColorSequence.new(C(255, 150, 60), C(110, 100, 96)),
					Rate = 45,
					Lifetime = NumberRange.new(4, 6),
					Speed = NumberRange.new(2, 5),
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.3),
						NumberSequenceKeypoint.new(1, 0.1),
					}),
					Direction = "Up",
					Acceleration = Vector3.new(2, 1, 1),
					LightEmission = 0.6,
					Anchor = "Ground",
					Height = 0.5,
					Spread = 90,
				},
				{ -- grey ash flakes falling slowly from the smoky sky
					Name = "Ash",
					Texture = "rbxasset://textures/particles/smoke_main.dds",
					Color = ColorSequence.new(C(92, 86, 84), C(140, 132, 126)),
					Rate = 26,
					Lifetime = NumberRange.new(6, 8),
					Speed = NumberRange.new(2, 4),
					Size = NumberSequence.new(0.45),
					RotSpeed = NumberRange.new(-90, 90),
					Acceleration = Vector3.new(3, 0, 1.5),
					LightInfluence = 1,
					Anchor = "Sky",
					Height = 30,
					Spread = 100,
				},
				{ -- dark smoke rolling low over the basalt
					Name = "Smoke",
					Texture = "rbxasset://textures/particles/smoke_main.dds",
					Color = ColorSequence.new(C(70, 58, 54), C(120, 84, 66)),
					Rate = 2.5,
					Lifetime = NumberRange.new(8, 11),
					Speed = NumberRange.new(0.5, 1.5),
					Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 12), NumberSequenceKeypoint.new(1, 20) }),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.3, 0.84),
						NumberSequenceKeypoint.new(0.7, 0.86),
						NumberSequenceKeypoint.new(1, 1),
					}),
					Direction = "Up",
					Acceleration = Vector3.new(2, 0.3, 1),
					SpreadAngle = 80,
					Anchor = "Ground",
					Height = 2,
					Spread = 90,
					PhoneScale = 0, -- big soft sprites cost the most on phone GPUs: PC only
				},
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

	-- Shape polish (Noelle 4, 1.12): no lone flat slabs or bare cubes. The lava burn area stays the
	-- strip box above; these only change how things look.
	Shapes = {
		Lava = {
			SegmentLength = 12, -- a river is built from short overlapping pieces, each a little turned
			WidthMin = 0.7, -- piece width = strip width x this .. WidthMax (never wider than the burn box)
			WidthMax = 0.95,
			Meander = 0.9, -- studs a piece's middle may drift sideways
			Rim = 0.8, -- studs of dark crust bed showing on each side (follows the bends)
			BankRocks = 1, -- loose dark rocks per piece along each bank (was one long straight bar)
			CrustPlates = 3, -- cooled basalt plates floating on each river
		},
		CliffShoulder = 0.55, -- every cliff gets a lower leaning rock this big (x its width) on the inner side
		RockChunks = 2, -- Frostfang boulders: extra smaller chunks around the main rock
		CrystalTip = 0.8, -- crystal shards end in a point (a turned cube, x the shard width)
		-- Noelle 5 (2.12): every cliff gets a pointed ridge on top (snow on Frostfang), x the cliff width
		CliffTop = { Height = NumberRange.new(5, 13), Length = 0.8, Depth = 0.85 },
		-- Noelle 6 (2.12): a cliff is 2-3 stacked rock tiers, each narrower, turned a little and set back
		-- away from the zone, with snow (Frostfang) or a dark seam (Ember) on every ledge, so the wall
		-- reads as layered natural rock instead of a row of tall boxes. Heights follow a slow wave along
		-- each edge (high massifs, low saddles) instead of a fresh random per rock.
		CliffTiers = {
			ThreeAbove = 34, -- cliffs at least this tall get 3 tiers, lower ones 2
			Share = { 0.46, 0.32, 0.22 }, -- each tier's share of the cliff height (2 tiers: first two, rescaled)
			Shrink = 0.16, -- each tier is this much narrower (x the tier below)
			Setback = 0.24, -- each tier sits this far back, away from the zone (x the cliff depth)
			Turn = 0.45, -- radians: each tier turns up to this much from the one below
			Lean = 0.16, -- radians: tiers lean back up to this much
			Shade = 0.07, -- tier colours alternate darker / lighter by this much: rock strata
			Ledge = 1.1, -- snow / seam slab on each ledge, studs thick
			Wave = { Long = 70, Short = 26, Mix = 0.7 }, -- height wave lengths (studs) and its share vs the old random
		},
		-- Frostfang pines: three pointed tiers (crossed ridges) instead of stacked boxes. Studs x tree scale.
		Pine = {
			Base = 2.6, -- first tier's bottom
			Rise = 2.7, -- each tier starts this much higher
			Width = 8.6, -- tier i base width = Width - WidthStep x i
			WidthStep = 2.1,
			Height = 5.4, -- tier i height = Height - HeightStep x i
			HeightStep = 0.5,
			Length = 0.5, -- ridge length x width (the crossed fins' thickness)
			SnowShare = 0.4, -- top share of the top tier under snow
		},
	},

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
