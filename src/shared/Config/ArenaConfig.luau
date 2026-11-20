--!strict
-- Stage 1 arena GREYBOX, after Orel's approved direction (NOVA reference, 16.11): 4 open-roof ruined
-- stone courtyards in a line along -Z. Each has a big flat fighting floor, raised terraces with
-- stairs along the edges, broken walls and pillars, and an archway exit (north, -Z) that opens after
-- the room's waves. Room 2: a stone bridge across. Room 3: stepped side platforms. Room 4: a round
-- central dais with stairs. Placeholder layout only; NOVA/ARI own the real look.
--
-- JUMP CALIBRATION (Roblox default JumpHeight 7.2, walk 16; the tank walks 13.6):
--   every raised spot is reachable by STAIRS (1-stud steps, walkable by players and pathfinding);
--   optional jumps stay within SafeJumpRise (up) and SafeJumpGap (across), with flat landings.
-- Offsets are from the room's floor centre; +Y up, -Z toward the exit.

export type Block = {
	Offset: Vector3, -- centre of the block
	Size: Vector3,
	Shape: ("Block" | "Cylinder")?, -- Cylinder: vertical, diameter Size.X, height Size.Y
}

-- A straight flight of 1-stud steps going up along Direction, starting at Base (floor level).
export type Stairs = {
	Base: Vector3, -- centre of the bottom edge of the first step
	Direction: Vector3, -- flat unit vector, the way UP
	Width: number,
	Steps: number,
	Rise: number, -- per step
	Run: number, -- per step
}

export type Room = {
	Blocks: { Block }, -- terraces, bridge, dais, broken wall pieces
	Stairs: { Stairs },
	Pillars: { Vector3 }, -- floor offsets of standing pillars (broken, various heights)
	Trees: { Vector3 }, -- withered trees, floor offsets
	PlayerStart: Vector3,
}

local function stairs(base: Vector3, direction: Vector3, width: number, steps: number): Stairs
	return { Base = base, Direction = direction, Width = width, Steps = steps, Rise = 1, Run = 1.5 }
end

local N, S, E, W = Vector3.new(0, 0, -1), Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0)

local ArenaConfig = {
	Origin = Vector3.new(1000, 0, 0), -- centre of room 1's floor (far from the lobby baseplate)
	RoomSize = Vector3.new(140, 18, 140), -- floor X/Z; perimeter (broken) wall height
	BarrierHeight = 40, -- invisible wall above the broken walls: keeps players in, ignored by the camera
	RoomSpacing = 170, -- centre to centre along -Z
	DoorWidth = 16,
	DoorHeight = 14, -- archway opening
	CorridorLength = 30, -- = RoomSpacing - RoomSize.Z
	WallThickness = 3,
	FloorThickness = 4,
	PillarSize = Vector3.new(3, 12, 3), -- height varies per pillar (broken tops)

	SafeJumpRise = 5, -- documentation of the rule used in the layouts below
	SafeJumpGap = 5,

	Colors = {
		Floor = Color3.fromRGB(52, 52, 58),
		Wall = Color3.fromRGB(38, 38, 44),
		Block = Color3.fromRGB(62, 60, 66),
		Gate = Color3.fromRGB(90, 30, 30),
		Trunk = Color3.fromRGB(35, 28, 24),
	},

	Rooms = {
		-- Room 1 (waves 1-3): two edge terraces (6 up) with stairs, pillars, broken wall bits.
		{
			Blocks = {
				{ Offset = Vector3.new(-55, 3, -20), Size = Vector3.new(30, 6, 50) }, -- west terrace
				{ Offset = Vector3.new(55, 3, 15), Size = Vector3.new(30, 6, 50) }, -- east terrace
				{ Offset = Vector3.new(-20, 1.5, 30), Size = Vector3.new(10, 3, 2) }, -- broken low wall
				{ Offset = Vector3.new(22, 1.5, -35), Size = Vector3.new(2, 3, 10) },
			},
			Stairs = {
				stairs(Vector3.new(-31, 0, -10), W, 8, 6), -- up onto the west terrace from the floor
				stairs(Vector3.new(31, 0, 25), E, 8, 6),
			},
			Pillars = {
				Vector3.new(-30, 0, 45),
				Vector3.new(30, 0, -50),
				Vector3.new(-45, 0, 50),
				Vector3.new(48, 0, -45),
			},
			Trees = { Vector3.new(-60, 0, 58), Vector3.new(60, 0, -60) },
			PlayerStart = Vector3.new(0, 0, 55),
		},
		-- Room 2 (waves 4-6): north-west and north-east terraces (8 up) joined by a stone bridge
		-- across the middle on pillars; a south-east terrace (6 up).
		{
			Blocks = {
				{ Offset = Vector3.new(-52, 4, -45), Size = Vector3.new(36, 8, 40) }, -- NW terrace
				{ Offset = Vector3.new(52, 4, -45), Size = Vector3.new(36, 8, 40) }, -- NE terrace
				{ Offset = Vector3.new(0, 7, -45), Size = Vector3.new(68, 2, 10) }, -- bridge (top 8)
				{ Offset = Vector3.new(-17, 3, -45), Size = Vector3.new(3, 6, 3) }, -- bridge supports
				{ Offset = Vector3.new(17, 3, -45), Size = Vector3.new(3, 6, 3) },
				{ Offset = Vector3.new(55, 3, 35), Size = Vector3.new(30, 6, 36) }, -- SE terrace
			},
			Stairs = {
				stairs(Vector3.new(-52, 0, -13), N, 8, 8), -- NW terrace, from the floor going north
				stairs(Vector3.new(52, 0, -13), N, 8, 8),
				stairs(Vector3.new(31, 0, 35), E, 8, 6), -- SE terrace
			},
			Pillars = { Vector3.new(-40, 0, 40), Vector3.new(0, 0, 10), Vector3.new(-60, 0, 10) },
			Trees = { Vector3.new(-60, 0, 58), Vector3.new(20, 0, 58) },
			PlayerStart = Vector3.new(0, 0, 55),
		},
		-- Room 3 (waves 7-9): stepped side platforms (4 up, then 8 up) on both sides, with stairs;
		-- each 4-stud level step is also a safe jump.
		{
			Blocks = {
				{ Offset = Vector3.new(-56, 2, 0), Size = Vector3.new(28, 4, 90) }, -- west level 1
				{ Offset = Vector3.new(-62, 6, -20), Size = Vector3.new(16, 4, 30) }, -- west level 2 (top 8)
				{ Offset = Vector3.new(56, 2, 0), Size = Vector3.new(28, 4, 90) }, -- east level 1
				{ Offset = Vector3.new(62, 6, 20), Size = Vector3.new(16, 4, 30) }, -- east level 2
				{ Offset = Vector3.new(0, 1.5, -10), Size = Vector3.new(12, 3, 2) }, -- broken low wall
			},
			Stairs = {
				stairs(Vector3.new(-36, 0, 30), W, 8, 4), -- floor -> west level 1
				stairs(Vector3.new(-48, 4, -20), W, 6, 4), -- west level 1 -> level 2 (from x -48 at height 4)
				stairs(Vector3.new(36, 0, -30), E, 8, 4),
				stairs(Vector3.new(48, 4, 20), E, 6, 4),
			},
			Pillars = { Vector3.new(-25, 0, -50), Vector3.new(25, 0, 50), Vector3.new(0, 0, 40) },
			Trees = { Vector3.new(-30, 0, 60), Vector3.new(30, 0, -60) },
			PlayerStart = Vector3.new(0, 0, 55),
		},
		-- Room 4 (wave 10): a round central dais (5 up) with stairs on four sides; pillars around.
		{
			Blocks = {
				{ Offset = Vector3.new(0, 2.5, -15), Size = Vector3.new(50, 5, 50), Shape = "Cylinder" },
			},
			Stairs = {
				stairs(Vector3.new(0, 0, 17), N, 8, 5), -- south stairs going north; last step overlaps the round edge
				stairs(Vector3.new(0, 0, -47), S, 8, 5),
				stairs(Vector3.new(32, 0, -15), W, 8, 5),
				stairs(Vector3.new(-32, 0, -15), E, 8, 5),
			},
			Pillars = {
				Vector3.new(-50, 0, -50),
				Vector3.new(50, 0, -50),
				Vector3.new(-50, 0, 30),
				Vector3.new(50, 0, 30),
				Vector3.new(-30, 0, -60),
				Vector3.new(30, 0, -60),
			},
			Trees = { Vector3.new(-60, 0, 58), Vector3.new(60, 0, 58) },
			PlayerStart = Vector3.new(0, 0, 55),
		},
	} :: { Room },

	-- Local readability in the dark (NOVA's review): no daylight, only small lights where it matters.
	-- Per stage: dark-character fill at night (Stage 1 = this arena).
	NightReadability = true,

	Readability = {
		-- Thin dim glow along terrace top edges and every stair nosing, so levels and steps read.
		EdgeGlow = { Color = Color3.fromRGB(120, 130, 175), Transparency = 0.55, Thickness = 0.15 },
		-- Warm braziers beside every archway and at the foot of every staircase.
		Brazier = {
			Color = Color3.fromRGB(255, 140, 60),
			Brightness = 1.6,
			Range = 18,
			FlameSize = Vector3.new(1.2, 1, 1.2),
			BowlSize = Vector3.new(0.8, 2, 2), -- cylinder: height, diameter, diameter
			PostHeight = 3,
		},
		-- Client: a creature's attack WINDUP is shown as a bright fill on its outline for exactly the windup
		-- (the tell until animations exist).
		-- Client: "guard broken" over a creature while its GuardBroken status runs (W9's charged break).
		GuardBroken = {
			Text = "GUARD BROKEN",
			TextColor = Color3.fromRGB(255, 200, 90),
			Height = 4.6, -- studs above the model's top (above the FREEZE / MARKED / WEAK POINT markers)
			Size = UDim2.fromOffset(150, 28),
			RimColor = Color3.fromRGB(255, 200, 90), -- its outline turns this colour meanwhile
		},
		-- Client: while a Staggered target can still be Frozen by the mage's cold (StaggerConvertUntil),
		-- a small ice bar over it shrinks with the remaining window (DANA tuning-v1-2-mage).
		StaggerConvert = {
			Text = "FREEZE",
			Color = Color3.fromRGB(150, 220, 255), -- ice blue
			Height = 2, -- studs above the model's top (each marker its own height: they can stack)
			Size = UDim2.fromOffset(70, 18),
		},
		-- Same style for the combo hooks (MAX 17.11): while the status runs, a label + shrinking bar.
		Marked = { -- archer: piercing arrow mark (the payoff for a follow-up)
			Text = "MARKED",
			Color = Color3.fromRGB(255, 120, 200), -- pink
			Height = 2.8,
			Size = UDim2.fromOffset(70, 18),
		},
		WeakPoint = { -- assassin: backstab weak point (another player consumes it)
			Text = "WEAK POINT",
			Color = Color3.fromRGB(190, 255, 110), -- acid green
			Height = 3.6,
			Size = UDim2.fromOffset(84, 18),
		},
		-- Client: a soft light on YOUR character only (night readability; Ambient unchanged).
		PlayerLight = {
			Enabled = true,
			Range = 16,
			Brightness = 0.8,
			Color = Color3.fromRGB(255, 225, 190),
			Shadows = false,
		},
		WindupTell = {
			Color = Color3.fromRGB(255, 230, 120),
			FillTransparency = 0.35, -- lower = brighter
		},
		-- W8's shield link (creature-notes-v1: always visible): a Beam from each buffer to every creature it
		-- shields. Visual only; the server decides who is shielded.
		ShieldLink = {
			TextureId = "", -- rune texture: empty until its upload is approved -> plain colour beam
			TextureMode = Enum.TextureMode.Static,
			TextureLength = 2,
			TextureSpeed = 1.5, -- runes flow buffer -> target
			Width = 1,
			LightEmission = 1,
			LightInfluence = 0,
			FaceCamera = true,
			Segments = 1,
			ColorFrom = Color3.fromRGB(0, 220, 255), -- cyan at the buffer
			ColorTo = Color3.fromRGB(0, 160, 150), -- teal at the target
			Transparency = 0.3,
			BrokenTransparency = 0.85, -- stage1-solo-balance: a link a charged hit broke goes dark (dim)
		},
		-- Client: the archer's arrow when ServerStorage.Models.Projectiles.Arrow is missing (QUINN: the
		-- old 0.15 streak read thin at 60 studs in fog).
		ArrowPlaceholder = {
			Size = Vector3.new(0.25, 0.25, 2),
			Color = Color3.fromRGB(255, 220, 150),
			TrailSeconds = 0.12, -- short streak behind it
			TrailWidth = 0.25,
			TrailTransparency = 0.3, -- at the arrow; fades to 1
		},
		-- Client: an outline on the nearest creatures (Roblox renders at most 31 highlights at once).
		-- Dark player characters at night (ARI: the tank body measured floor-dark, 35 vs 35). Client only.
		-- Mode "Light" (default): a soft PointLight on the upper torso. Mode "Highlight": a soft fill
		-- Highlight on the swapped visual; off by default because creature rims (up to 20) plus hit
		-- flashes can already reach Roblox's 31-Highlight limit in a full wave.
		CharacterNightFill = {
			Mode = "Light" :: "Light" | "Highlight",
			Kits = { -- kits not listed get nothing
				Tank = { FillTransparency = 0.82 },
				Assassin = { FillTransparency = 0.88 },
			} :: { [string]: { FillTransparency: number } },
			FillColor = Color3.fromRGB(170, 150, 255), -- Highlight mode
			Light = { Color = Color3.fromRGB(190, 175, 255), Brightness = 1.2, Range = 6 }, -- Light mode
		},
		CreatureRim = {
			Color = Color3.fromRGB(230, 70, 60),
			OutlineTransparency = 0.25,
			MaxCount = 20,
			Range = 160,
			RefreshSeconds = 0.5,
		},
	},

	-- Night + fog while a run is on (combat must stay readable); the lobby's lighting returns afterwards.
	Lighting = {
		ClockTime = 0,
		Brightness = 1,
		Ambient = Color3.fromRGB(70, 70, 85),
		OutdoorAmbient = Color3.fromRGB(70, 70, 90),
		FogColor = Color3.fromRGB(30, 30, 40),
		FogStart = 30,
		FogEnd = 220,
		AtmosphereDensity = 0.35, -- mist
		AtmosphereColor = Color3.fromRGB(80, 80, 95),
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

deepFreeze(ArenaConfig)

return ArenaConfig
