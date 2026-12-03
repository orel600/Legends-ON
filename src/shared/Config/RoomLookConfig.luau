--!strict
-- The look of the stage rooms (1-4 = stage 1; 5-8 = stage 2, Nir 24.11) (Orel 17.11: all 4 rooms at once; docs/concept/rooms-upgrade-prep.md,
-- DANA). LOOK ONLY: the layout (ArenaConfig.Rooms), the waves and the creatures are unchanged, and
-- nothing here collides, is queried or blocks a path.
--   * per-room lighting / fog / mist during a run (progress through the stage reads); FogStart stays
--     ArenaConfig's 30 (the archer's range rule), FogEnd never below FogEndMin;
--   * per-room palette: a DARKER floor with a different material from the LIGHTER terraces (the
--     cheapest height cue), and a tinted edge glow (cold = height and edges, warm braziers unchanged);
--   * a glow ring on cylinder blocks (the room-4 dais was the only raised surface without one);
--   * rubble at pillar bases and broken walls, and broken pillar tops with a fallen chunk;
--   * extra dead-tree slots at the periphery: ARI's template (ServerStorage.Models.Props.<Tree>) if it
--     exists, else the code-built placeholder tree.
-- Every added prop is placed only where it is clear of spawn points, stairs, blocks, pillars and the
-- player start (ArenaService checks), and the central ~60 studs stay free and lit.
-- All values BOB PLACEHOLDER / tunable after QUINN's captures.

export type RoomLook = {
	Lighting: {
		Ambient: Color3,
		OutdoorAmbient: Color3,
		FogColor: Color3,
		FogEnd: number,
		MoonScale: number, -- x Moon.Brightness in this room
		Exposure: number?, -- this room's ExposureCompensation (nil = Moon.ExposureCompensation)
		AtmosphereDensity: number,
		AtmosphereColor: Color3,
		-- Horizon glow (MAX 18.11: trees vs sky had too little contrast, sky luma ~7): Haze lifts the
		-- band just above the wall line toward Decay's hue; Glare 0 (no sun); Offset 0 keeps the stars
		-- visible higher up. Target ~15-20 luma at the horizon in the player view (QUINN tunes Haze).
		Horizon: { Haze: number, Glare: number, Decay: Color3, Offset: number },
	},
	Floor: { Color: Color3, Material: Enum.Material },
	Block: { Color: Color3, Material: Enum.Material }, -- terraces, bridge, dais, stairs
	Wall: Color3, -- perimeter walls, pillars, rubble
	EdgeGlow: Color3,
	ExtraTrees: number, -- how many tall periphery (skyline) tree slots to fill (clear spots only)
}

-- ONE cold edge tint in every room (DANA round 2, MAX 17.11): the edge line is a readability channel
-- and must mean the same thing everywhere; per-room identity is fog, ambient and props. The tint
-- players already learned (room 1's), on terrace edges, stair nosings and the dais rim alike.
local EDGE_GLOW = Color3.fromRGB(120, 150, 210)

local RoomLookConfig = {
	FogEndMin = 120,

	-- MOONLIGHT (MAX 18.11: all four rooms read near-black): a dim, cool top-light so floors, terraces
	-- and tree trunks read against the dark, while staying a scary night. Lighting is Voxel (project),
	-- so EnvironmentDiffuse / SpecularScale do not apply (nothing flattens); the moon is the key light:
	-- ClockTime stays 0 (midnight: stars + moon), Brightness drives the moon, ColorShift_Top tints it.
	-- Self-lit reads stay brightest: creature rims (Highlights), windup tells, neon edge glow, braziers.
	-- QUINN tunes: Brightness (key), the rooms' Ambient / OutdoorAmbient (fill), MoonScale (per room),
	-- ExposureCompensation (whole image; 0 = off).
	Moon = {
		Brightness = 3.0, -- QUINN-tuned (player camera); was 1 (ArenaConfig.Lighting)
		ColorShiftTop = Color3.fromRGB(120, 140, 190), -- cool moon tint on lit tops
		ColorShiftBottom = Color3.fromRGB(0, 0, 0),
		ExposureCompensation = 1.5, -- Nir 3.12: brighter arena (was 0.3)
	}, -- hard floor (DANA / the archer): a room you fight in never fogs in closer
	CentreClearRadius = 30, -- studs from the room centre kept free of every added prop

	-- Rubble: small non-colliding stones.
	Rubble = {
		PerPillar = 3,
		PerLowWall = 3, -- blocks no taller than LowWallMaxHeight count as broken walls
		LowWallMaxHeight = 3,
		MinSize = 0.6,
		MaxSize = 1.6,
		Spread = 3.5, -- studs around the base
	},
	-- Broken pillars: a tilted top piece and one fallen chunk beside the pillar.
	PillarBreak = {
		TopTiltDegrees = 14,
		ChunkLength = 3.5,
		ChunkDistance = 4,
	},
	-- Trees: ARI's dead-tree model if present, else the code tree. Slots on a ring at the periphery.
	Trees = {
		Template = "DeadTree", -- ServerStorage.Models.Props.DeadTree
		PropsFolder = "Props",
		SlotRadius = 60, -- studs from the room centre
		SlotCount = 16, -- candidate slots around the ring (the first ExtraTrees clear ones are used)
		ClearRadius = 6, -- a slot needs this much room from spawn points, stairs, blocks, pillars
		-- ARI's DeadTree: ~18 studs tall, pivot at the trunk base. DANA round 2: a tree must break the
		-- skyline or stand in front of light. Periphery (ring) trees are only ever TALL, so their tops
		-- clear the 18-stud walls against the starry sky (deterministic scale per room / slot).
		ScaleMin = 1.1,
		ScaleMax = 1.3,
		-- A pair flanking every lit archway (the braziers' light behind them), DANA round 2: repeat the
		-- room-1 archway composition. SideOffset from the door's centre line, Inset from the wall.
		Archway = { SideOffset = 18, Inset = 7, ScaleMin = 0.9, ScaleMax = 1.15 },
		-- Fallbacks when a spot fails clearance (MAX 17.11: rooms 2-3 came up short), tried in order:
		-- an archway tree shifts sideways (+ = away from the door) and in from the wall, staying in the
		-- braziers' light; skyline trees try more angles on a few radii.
		ArchwayShifts = {
			Vector2.new(0, 0),
			Vector2.new(4, 0),
			Vector2.new(8, 0),
			Vector2.new(0, 3),
			Vector2.new(4, 3),
			Vector2.new(-3, 0),
			Vector2.new(8, 3),
		},
		SkylineRadii = { 60, 56, 64 },
		SkylineAngles = 32,
		MinSpacing = 14, -- studs between any two added trees
	},

	Rooms = {
		-- 1 (waves 1-3): cold blue-grey, the first impression.
		{
			Lighting = {
				Ambient = Color3.fromRGB(185, 192, 222), -- Nir 3.12: brighter arena (Asta's phone check: floor, walls and monsters readable)
				OutdoorAmbient = Color3.fromRGB(212, 220, 250),
				FogColor = Color3.fromRGB(58, 72, 110),
				FogEnd = 420,
				Exposure = 1.2, -- Asta 3.12: calmer torch-lit grass in stages 1-2
				MoonScale = 1.0,
				AtmosphereDensity = 0.38,
				AtmosphereColor = Color3.fromRGB(70, 76, 98),
				Horizon = { Haze = 1.6, Glare = 0, Decay = Color3.fromRGB(70, 84, 120), Offset = 0 }, -- cold blue
			},
			Floor = { Color = Color3.fromRGB(40, 40, 46), Material = Enum.Material.Cobblestone },
			Block = { Color = Color3.fromRGB(86, 84, 92), Material = Enum.Material.Slate },
			Wall = Color3.fromRGB(36, 36, 42),
			EdgeGlow = EDGE_GLOW,
			ExtraTrees = 2, -- tall skyline trees on the periphery ring (plus the archway pairs)
		},
		-- 2 (waves 4-6): sickly green-grey.
		{
			Lighting = {
				Ambient = Color3.fromRGB(185, 192, 222), -- Nir 3.12: brighter arena (Asta's phone check: floor, walls and monsters readable)
				OutdoorAmbient = Color3.fromRGB(212, 220, 250),
				FogColor = Color3.fromRGB(58, 72, 110),
				FogEnd = 420,
				Exposure = 1.2, -- Asta 3.12: calmer torch-lit grass in stages 1-2
				MoonScale = 1.0,
				AtmosphereDensity = 0.42,
				AtmosphereColor = Color3.fromRGB(70, 86, 72),
				Horizon = { Haze = 1.6, Glare = 0, Decay = Color3.fromRGB(70, 96, 78), Offset = 0 }, -- sickly green
			},
			Floor = { Color = Color3.fromRGB(38, 42, 38), Material = Enum.Material.Cobblestone },
			Block = { Color = Color3.fromRGB(84, 90, 82), Material = Enum.Material.Slate },
			Wall = Color3.fromRGB(34, 38, 34),
			EdgeGlow = EDGE_GLOW,
			ExtraTrees = 2, -- tall skyline trees on the periphery ring (plus the archway pairs)
		},
		-- 3 (waves 7-9): rust and ash.
		{
			Lighting = {
				Ambient = Color3.fromRGB(185, 192, 222), -- Nir 3.12: brighter arena (Asta's phone check: floor, walls and monsters readable)
				OutdoorAmbient = Color3.fromRGB(212, 220, 250),
				FogColor = Color3.fromRGB(58, 72, 110),
				FogEnd = 420,
				Exposure = 1.2, -- Asta 3.12: calmer torch-lit grass in stages 1-2
				MoonScale = 0.95,
				AtmosphereDensity = 0.45,
				AtmosphereColor = Color3.fromRGB(96, 72, 62),
				Horizon = { Haze = 1.6, Glare = 0, Decay = Color3.fromRGB(108, 80, 66), Offset = 0 }, -- rust
			},
			Floor = { Color = Color3.fromRGB(44, 38, 36), Material = Enum.Material.Cobblestone },
			Block = { Color = Color3.fromRGB(96, 84, 78), Material = Enum.Material.Slate },
			Wall = Color3.fromRGB(40, 34, 32),
			EdgeGlow = EDGE_GLOW,
			ExtraTrees = 2, -- tall skyline trees on the periphery ring (plus the archway pairs)
		},
		-- 4 (wave 10, the finale): deep violet, the densest mist; still FogEnd >= 120.
		{
			Lighting = {
				Ambient = Color3.fromRGB(185, 192, 222), -- Nir 3.12: brighter arena (Asta's phone check: floor, walls and monsters readable)
				OutdoorAmbient = Color3.fromRGB(212, 220, 250),
				FogColor = Color3.fromRGB(58, 72, 110),
				FogEnd = 420,
				Exposure = 1.2, -- Asta 3.12: calmer torch-lit grass in stages 1-2
				MoonScale = 0.9,
				AtmosphereDensity = 0.5,
				AtmosphereColor = Color3.fromRGB(86, 66, 110),
				Horizon = { Haze = 1.4, Glare = 0, Decay = Color3.fromRGB(86, 66, 120), Offset = 0 }, -- violet
			},
			Floor = { Color = Color3.fromRGB(40, 36, 46), Material = Enum.Material.Cobblestone },
			Block = { Color = Color3.fromRGB(92, 84, 104), Material = Enum.Material.Slate },
			Wall = Color3.fromRGB(36, 32, 42),
			EdgeGlow = EDGE_GLOW,
			ExtraTrees = 2, -- tall skyline trees on the periphery ring (plus the archway pairs)
		},
		-- ── STAGE 2 (rooms 5-8): hotter, angrier colours than stage 1, same brightness ratios (QUINN's
		-- tested ambients), so the readability rules hold. BOB PLACEHOLDER, tune after captures.
		-- 5 (waves 11-13): ember orange, the stage 2 welcome.
		{
			Lighting = {
				Ambient = Color3.fromRGB(185, 192, 222), -- Nir 3.12: brighter arena (Asta's phone check: floor, walls and monsters readable)
				OutdoorAmbient = Color3.fromRGB(212, 220, 250),
				FogColor = Color3.fromRGB(58, 72, 110),
				FogEnd = 420,
				Exposure = 1.2, -- Asta 3.12: calmer torch-lit grass in stages 1-2
				MoonScale = 0.95,
				AtmosphereDensity = 0.42,
				AtmosphereColor = Color3.fromRGB(110, 66, 40),
				Horizon = { Haze = 1.6, Glare = 0, Decay = Color3.fromRGB(130, 70, 40), Offset = 0 },
			},
			Floor = { Color = Color3.fromRGB(46, 36, 32), Material = Enum.Material.Cobblestone },
			Block = { Color = Color3.fromRGB(100, 80, 68), Material = Enum.Material.Slate },
			Wall = Color3.fromRGB(42, 32, 28),
			EdgeGlow = EDGE_GLOW,
			ExtraTrees = 2,
		},
		-- 6 (waves 14-16): toxic teal.
		{
			Lighting = {
				Ambient = Color3.fromRGB(185, 192, 222), -- Nir 3.12: brighter arena (Asta's phone check: floor, walls and monsters readable)
				OutdoorAmbient = Color3.fromRGB(212, 220, 250),
				FogColor = Color3.fromRGB(58, 72, 110),
				FogEnd = 420,
				Exposure = 1.2, -- Asta 3.12: calmer torch-lit grass in stages 1-2
				MoonScale = 0.95,
				AtmosphereDensity = 0.44,
				AtmosphereColor = Color3.fromRGB(56, 98, 96),
				Horizon = { Haze = 1.6, Glare = 0, Decay = Color3.fromRGB(60, 110, 104), Offset = 0 },
			},
			Floor = { Color = Color3.fromRGB(34, 42, 42), Material = Enum.Material.Cobblestone },
			Block = { Color = Color3.fromRGB(78, 96, 94), Material = Enum.Material.Slate },
			Wall = Color3.fromRGB(30, 38, 38),
			EdgeGlow = EDGE_GLOW,
			ExtraTrees = 2,
		},
		-- 7 (waves 17-19): pale frost.
		{
			Lighting = {
				Ambient = Color3.fromRGB(185, 192, 222), -- Nir 3.12: brighter arena (Asta's phone check: floor, walls and monsters readable)
				OutdoorAmbient = Color3.fromRGB(212, 220, 250),
				FogColor = Color3.fromRGB(58, 72, 110),
				FogEnd = 420,
				Exposure = 1.2, -- Asta 3.12: calmer torch-lit grass in stages 1-2
				MoonScale = 1.05,
				AtmosphereDensity = 0.46,
				AtmosphereColor = Color3.fromRGB(92, 102, 130),
				Horizon = { Haze = 1.6, Glare = 0, Decay = Color3.fromRGB(100, 118, 150), Offset = 0 },
			},
			Floor = { Color = Color3.fromRGB(42, 44, 52), Material = Enum.Material.Cobblestone },
			Block = { Color = Color3.fromRGB(104, 108, 122), Material = Enum.Material.Slate },
			Wall = Color3.fromRGB(38, 40, 48),
			EdgeGlow = EDGE_GLOW,
			ExtraTrees = 2,
		},
		-- 8 (wave 20, stage 2 boss): blood red, the densest mist; still FogEnd >= 120.
		{
			Lighting = {
				Ambient = Color3.fromRGB(185, 192, 222), -- Nir 3.12: brighter arena (Asta's phone check: floor, walls and monsters readable)
				OutdoorAmbient = Color3.fromRGB(212, 220, 250),
				FogColor = Color3.fromRGB(58, 72, 110),
				FogEnd = 420,
				Exposure = 1.2, -- Asta 3.12: calmer torch-lit grass in stages 1-2
				MoonScale = 0.9,
				AtmosphereDensity = 0.5,
				AtmosphereColor = Color3.fromRGB(110, 46, 46),
				Horizon = { Haze = 1.6, Glare = 0, Decay = Color3.fromRGB(130, 46, 46), Offset = 0 },
			},
			Floor = { Color = Color3.fromRGB(46, 32, 32), Material = Enum.Material.Cobblestone },
			Block = { Color = Color3.fromRGB(104, 78, 78), Material = Enum.Material.Slate },
			Wall = Color3.fromRGB(40, 28, 28),
			EdgeGlow = EDGE_GLOW,
			ExtraTrees = 2,
		},
		-- ── STAGE 3 (rooms 9-12): volcanic basalt floors, lava-lit fog. BOB PLACEHOLDER.
		-- 9 (waves 21-23): lava court, orange glow from below.
		{
			Lighting = {
				Ambient = Color3.fromRGB(185, 192, 222), -- Nir 3.12: brighter arena (Asta's phone check: floor, walls and monsters readable)
				OutdoorAmbient = Color3.fromRGB(212, 220, 250),
				FogColor = Color3.fromRGB(58, 72, 110),
				FogEnd = 420,
				MoonScale = 0.9,
				AtmosphereDensity = 0.45,
				AtmosphereColor = Color3.fromRGB(120, 60, 30),
				Horizon = { Haze = 1.6, Glare = 0, Decay = Color3.fromRGB(150, 70, 30), Offset = 0 },
			},
			Floor = { Color = Color3.fromRGB(36, 28, 26), Material = Enum.Material.Basalt },
			Block = { Color = Color3.fromRGB(92, 72, 64), Material = Enum.Material.Slate },
			Wall = Color3.fromRGB(36, 26, 22),
			EdgeGlow = EDGE_GLOW,
			ExtraTrees = 1,
		},
		-- 10 (waves 24-26): fire lines, smoke grey-orange.
		{
			Lighting = {
				Ambient = Color3.fromRGB(185, 192, 222), -- Nir 3.12: brighter arena (Asta's phone check: floor, walls and monsters readable)
				OutdoorAmbient = Color3.fromRGB(212, 220, 250),
				FogColor = Color3.fromRGB(58, 72, 110),
				FogEnd = 420,
				Exposure = 1.8, -- Asta 3.12: enemies read against the far wall
				MoonScale = 1.05,
				AtmosphereDensity = 0.48,
				AtmosphereColor = Color3.fromRGB(100, 70, 52),
				Horizon = { Haze = 1.6, Glare = 0, Decay = Color3.fromRGB(120, 80, 50), Offset = 0 },
			},
			Floor = { Color = Color3.fromRGB(40, 34, 32), Material = Enum.Material.Basalt },
			Block = { Color = Color3.fromRGB(90, 80, 74), Material = Enum.Material.Slate },
			Wall = Color3.fromRGB(34, 30, 28),
			EdgeGlow = EDGE_GLOW,
			ExtraTrees = 1,
		},
		-- 11 (waves 27-29): broken bridges, ash purple.
		{
			Lighting = {
				Ambient = Color3.fromRGB(185, 192, 222), -- Nir 3.12: brighter arena (Asta's phone check: floor, walls and monsters readable)
				OutdoorAmbient = Color3.fromRGB(212, 220, 250),
				FogColor = Color3.fromRGB(58, 72, 110),
				FogEnd = 420,
				MoonScale = 0.95,
				AtmosphereDensity = 0.46,
				AtmosphereColor = Color3.fromRGB(90, 66, 100),
				Horizon = { Haze = 1.6, Glare = 0, Decay = Color3.fromRGB(100, 70, 120), Offset = 0 },
			},
			Floor = { Color = Color3.fromRGB(38, 32, 42), Material = Enum.Material.Basalt },
			Block = { Color = Color3.fromRGB(96, 86, 104), Material = Enum.Material.Slate },
			Wall = Color3.fromRGB(34, 28, 38),
			EdgeGlow = EDGE_GLOW,
			ExtraTrees = 1,
		},
		-- 12 (wave 30, the twins): white-hot core, the densest mist; still FogEnd >= 120.
		{
			Lighting = {
				Ambient = Color3.fromRGB(185, 192, 222), -- Nir 3.12: brighter arena (Asta's phone check: floor, walls and monsters readable)
				OutdoorAmbient = Color3.fromRGB(212, 220, 250),
				FogColor = Color3.fromRGB(58, 72, 110),
				FogEnd = 420,
				MoonScale = 0.85,
				AtmosphereDensity = 0.52,
				AtmosphereColor = Color3.fromRGB(140, 70, 36),
				Horizon = { Haze = 1.6, Glare = 0, Decay = Color3.fromRGB(170, 80, 30), Offset = 0 },
			},
			Floor = { Color = Color3.fromRGB(44, 30, 26), Material = Enum.Material.Basalt },
			Block = { Color = Color3.fromRGB(110, 80, 66), Material = Enum.Material.Slate },
			Wall = Color3.fromRGB(42, 28, 24),
			EdgeGlow = EDGE_GLOW,
			ExtraTrees = 1,
		},
	} :: { RoomLook },
}

return RoomLookConfig
