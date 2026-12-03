--!strict
-- Stage 1 + 2 arena GREYBOX (stage 2 = rooms 5-8, same line, Nir 24.11). Stage 1, after Orel's approved direction (NOVA reference, 16.11): 4 open-roof ruined
-- stone courtyards in a line along -Z. Each has a big flat fighting floor, raised terraces with
-- stairs along the edges, broken walls and pillars, and an archway exit (north, -Z) that opens after
-- the room's waves. Room 2: a stone bridge across. Room 3: stepped side platforms. Room 4: a round
-- central dais with stairs. Placeholder layout only; NOVA/ARI own the real look.
--
-- REACHABILITY (players cannot jump at all: CharacterJumpPower 0, Nir 30.11; creatures still can,
-- WaveConfig.Ai.JumpHeight 7.2. Walk 16; the tank walks 13.6):
--   every raised spot a PLAYER needs must be reachable by STAIRS (1-stud steps, walkable by players
--   and by pathfinding), or by a bridge flush with the surface. SafeJumpRise / SafeJumpGap below now
--   describe creature hops only - never a route a player is expected to take.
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
	-- Wave doorways (DANA archer-kite-fix-options, option 1): every archway in a room's OWN wall has a
	-- shutter that closes while a wave runs, so nobody can stand in the ~13-stud corridor strip just
	-- outside the room box - where a creature cannot pick them as a target at all (CreatureService
	-- selectTarget gates on ArenaService.isInRoom). Open at every other time. The corridor Gate
	-- (mid-corridor, room unlock) is a separate part and keeps its own rule.
	Doorway = {
		-- A player closer than this to a doorway plane is moved to the room entry before it shuts, so
		-- nobody is caught inside a closing door: the shutter's own half thickness plus a body.
		ClearMarginStuds = 4,
	},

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
		-- each 4-stud level step is also a creature hop (not a player route: no jump, see the top).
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
		-- ── STAGE 2 (rooms 5-8, waves 11-20). Same rules: every raised spot has stairs (steps = height,
		-- run 1.5 each), nothing above 10 (the spawn ground probe), the centre stays open.
		-- Room 5 (waves 11-13), "ember causeway": two long ridges (4 up) on the east and west sides, two
		-- stairs each, broken low walls in the middle as cover from the spitters.
		{
			Blocks = {
				{ Offset = Vector3.new(-50, 2, -10), Size = Vector3.new(24, 4, 90) }, -- west ridge (x -62..-38)
				{ Offset = Vector3.new(50, 2, -10), Size = Vector3.new(24, 4, 90) }, -- east ridge
				{ Offset = Vector3.new(-12, 1.5, -5), Size = Vector3.new(10, 3, 2) }, -- broken low walls
				{ Offset = Vector3.new(14, 1.5, 15), Size = Vector3.new(2, 3, 10) },
				{ Offset = Vector3.new(4, 1.5, -40), Size = Vector3.new(12, 3, 2) },
			},
			Stairs = {
				stairs(Vector3.new(-32, 0, 22), W, 8, 4), -- floor -> west ridge
				stairs(Vector3.new(-32, 0, -42), W, 8, 4),
				stairs(Vector3.new(32, 0, 22), E, 8, 4),
				stairs(Vector3.new(32, 0, -42), E, 8, 4),
			},
			Pillars = {
				Vector3.new(-25, 0, -58),
				Vector3.new(25, 0, -60),
				Vector3.new(-22, 0, 42),
				Vector3.new(26, 0, 44),
			},
			Trees = { Vector3.new(-60, 0, 58), Vector3.new(60, 0, 58) },
			PlayerStart = Vector3.new(0, 0, 55),
		},
		-- Room 6 (waves 14-16), "twin towers": two towers (10 up) in the north corners joined by a bridge;
		-- the "Far" spawns sit on the towers (sniper perches). Two low terraces (6 up) in the south.
		{
			Blocks = {
				{ Offset = Vector3.new(-45, 5, -40), Size = Vector3.new(24, 10, 24) }, -- NW tower (z -52..-28)
				{ Offset = Vector3.new(45, 5, -40), Size = Vector3.new(24, 10, 24) }, -- NE tower
				{ Offset = Vector3.new(0, 9, -40), Size = Vector3.new(66, 2, 8) }, -- bridge (top 10)
				{ Offset = Vector3.new(-14, 4, -40), Size = Vector3.new(3, 8, 3) }, -- bridge supports
				{ Offset = Vector3.new(14, 4, -40), Size = Vector3.new(3, 8, 3) },
				{ Offset = Vector3.new(-50, 3, 35), Size = Vector3.new(30, 6, 30) }, -- SW terrace (x -65..-35)
				{ Offset = Vector3.new(50, 3, 35), Size = Vector3.new(30, 6, 30) }, -- SE terrace
			},
			Stairs = {
				stairs(Vector3.new(-45, 0, -13), N, 8, 10), -- floor -> NW tower, going north into its south face
				stairs(Vector3.new(45, 0, -13), N, 8, 10),
				stairs(Vector3.new(-26, 0, 35), W, 8, 6), -- SW terrace
				stairs(Vector3.new(26, 0, 35), E, 8, 6),
			},
			Pillars = { Vector3.new(-25, 0, 10), Vector3.new(25, 0, 10), Vector3.new(0, 0, -62) },
			Trees = { Vector3.new(-20, 0, 60), Vector3.new(20, 0, 60) },
			PlayerStart = Vector3.new(0, 0, 55),
		},
		-- Room 7 (waves 17-19), "the plateau": a square plateau (4 up) in the middle with stairs on all
		-- four sides, and two high ledges (8 up) where the "High" spawns wait (the Champion leaps in).
		{
			Blocks = {
				{ Offset = Vector3.new(0, 2, -10), Size = Vector3.new(40, 4, 40) }, -- plateau (x -20..20, z -30..10)
				{ Offset = Vector3.new(-62, 4, -20), Size = Vector3.new(14, 8, 30) }, -- west ledge (x -69..-55)
				{ Offset = Vector3.new(62, 4, 20), Size = Vector3.new(14, 8, 30) }, -- east ledge (x 55..69)
			},
			Stairs = {
				stairs(Vector3.new(0, 0, 16), N, 10, 4), -- plateau, all four sides
				stairs(Vector3.new(0, 0, -36), S, 10, 4),
				stairs(Vector3.new(26, 0, -10), W, 10, 4),
				stairs(Vector3.new(-26, 0, -10), E, 10, 4),
				stairs(Vector3.new(-43, 0, -20), W, 6, 8), -- floor -> west ledge
				stairs(Vector3.new(43, 0, 20), E, 6, 8),
			},
			Pillars = {
				Vector3.new(-40, 0, 40),
				Vector3.new(40, 0, -40),
				Vector3.new(-30, 0, -55),
				Vector3.new(30, 0, 50),
			},
			Trees = { Vector3.new(-60, 0, 58), Vector3.new(60, 0, -60) },
			PlayerStart = Vector3.new(0, 0, 55),
		},
		-- Room 8 (wave 20, the stage 2 boss), "ashen throne": a wide open floor with four low platforms
		-- (5 up) as places to catch a breath; the boss walks their stairs (GapCloseMaxRise).
		{
			Blocks = {
				{ Offset = Vector3.new(-40, 2.5, -40), Size = Vector3.new(18, 5, 18) }, -- NW (x -49..-31)
				{ Offset = Vector3.new(40, 2.5, -40), Size = Vector3.new(18, 5, 18) }, -- NE
				{ Offset = Vector3.new(-40, 2.5, 22), Size = Vector3.new(18, 5, 18) }, -- SW
				{ Offset = Vector3.new(40, 2.5, 22), Size = Vector3.new(18, 5, 18) }, -- SE
			},
			Stairs = {
				stairs(Vector3.new(-23.5, 0, -40), W, 8, 5), -- from the centre side of each platform
				stairs(Vector3.new(23.5, 0, -40), E, 8, 5),
				stairs(Vector3.new(-23.5, 0, 22), W, 8, 5),
				stairs(Vector3.new(23.5, 0, 22), E, 8, 5),
			},
			Pillars = {
				Vector3.new(-60, 0, -60),
				Vector3.new(60, 0, -60),
				Vector3.new(-62, 0, 48),
				Vector3.new(62, 0, 48),
				Vector3.new(0, 0, -62),
			},
			Trees = { Vector3.new(-30, 0, 62), Vector3.new(30, 0, 62) },
			PlayerStart = Vector3.new(0, 0, 55),
		},
		-- ── STAGE 3 (rooms 9-12, waves 21-30), "the sinking citadel". Rooms 9, 10 and 12 have hazards
		-- (HazardConfig), so their floors stay wide open.
		-- Room 9 (waves 21-23), "lava court": two side terraces (4 up), open floor for the lava vents.
		{
			Blocks = {
				{ Offset = Vector3.new(-55, 2, 5), Size = Vector3.new(24, 4, 50) }, -- west terrace (x -67..-43)
				{ Offset = Vector3.new(55, 2, 5), Size = Vector3.new(24, 4, 50) }, -- east terrace
				{ Offset = Vector3.new(-14, 1.5, -30), Size = Vector3.new(2, 3, 10) }, -- broken low walls
				{ Offset = Vector3.new(16, 1.5, 20), Size = Vector3.new(10, 3, 2) },
			},
			Stairs = {
				stairs(Vector3.new(-37, 0, 5), W, 8, 4),
				stairs(Vector3.new(37, 0, 5), E, 8, 4),
			},
			Pillars = {
				Vector3.new(-30, 0, -55),
				Vector3.new(30, 0, -55),
				Vector3.new(-35, 0, 45),
				Vector3.new(35, 0, 45),
			},
			Trees = { Vector3.new(-60, 0, 58), Vector3.new(60, 0, 58) },
			PlayerStart = Vector3.new(0, 0, 55),
		},
		-- Room 10 (waves 24-26), "fire lines": a long open hall with low cover walls; two corner platforms
		-- (6 up) in the north where the mortars ("Far" spawns) stand.
		{
			Blocks = {
				{ Offset = Vector3.new(-45, 3, -50), Size = Vector3.new(26, 6, 24) }, -- NW platform (z -62..-38)
				{ Offset = Vector3.new(45, 3, -50), Size = Vector3.new(26, 6, 24) }, -- NE platform
				{ Offset = Vector3.new(-30, 1.5, -15), Size = Vector3.new(16, 3, 2) }, -- cover walls
				{ Offset = Vector3.new(30, 1.5, 10), Size = Vector3.new(16, 3, 2) },
				{ Offset = Vector3.new(0, 1.5, 30), Size = Vector3.new(14, 3, 2) },
			},
			Stairs = {
				stairs(Vector3.new(-45, 0, -29), N, 8, 6), -- floor -> NW platform (south face at z -38)
				stairs(Vector3.new(45, 0, -29), N, 8, 6),
			},
			Pillars = { Vector3.new(-60, 0, 20), Vector3.new(60, 0, -20), Vector3.new(0, 0, -62) },
			Trees = { Vector3.new(-25, 0, 62), Vector3.new(25, 0, 62) },
			PlayerStart = Vector3.new(0, 0, 55),
		},
		-- Room 11 (waves 27-29), "broken bridges": three platforms (6 up) in a row in the north, joined by
		-- two narrow bridges (the game has no jump: CharacterJumpPower 0), and two high ledges (8 up) for
		-- the "High" spawns. Each platform also has its own stairs from the south, so the bridges are a
		-- shortcut, never the only way up.
		{
			Blocks = {
				{ Offset = Vector3.new(-30, 3, -40), Size = Vector3.new(26, 6, 20) }, -- x -43..-17, z -50..-30
				{ Offset = Vector3.new(0, 3, -40), Size = Vector3.new(26, 6, 20) }, -- x -13..13
				{ Offset = Vector3.new(30, 3, -40), Size = Vector3.new(26, 6, 20) }, -- x 17..43
				-- the two bridges across the 4-stud gaps, flush with the platform tops (y 6): narrow on purpose,
				-- 6 of the platforms' 20 studs of depth, so the crossing still reads as a bridge
				{ Offset = Vector3.new(-15, 5.5, -40), Size = Vector3.new(4, 1, 6) }, -- x -17..-13, z -43..-37
				{ Offset = Vector3.new(15, 5.5, -40), Size = Vector3.new(4, 1, 6) }, -- x 13..17, z -43..-37
				{ Offset = Vector3.new(-62, 4, -10), Size = Vector3.new(14, 8, 30) }, -- west ledge (x -69..-55, z -25..5)
				{ Offset = Vector3.new(62, 4, 20), Size = Vector3.new(14, 8, 30) }, -- east ledge (z 5..35)
			},
			Stairs = {
				stairs(Vector3.new(-30, 0, -21), N, 8, 6), -- each platform from the south
				stairs(Vector3.new(0, 0, -21), N, 8, 6),
				stairs(Vector3.new(30, 0, -21), N, 8, 6),
				stairs(Vector3.new(-43, 0, -10), W, 6, 8),
				stairs(Vector3.new(43, 0, 20), E, 6, 8),
			},
			Pillars = { Vector3.new(-30, 0, 40), Vector3.new(30, 0, 45) },
			Trees = { Vector3.new(-60, 0, 58), Vector3.new(60, 0, 58) },
			PlayerStart = Vector3.new(0, 0, 55),
		},
		-- Room 12 (wave 30, the twins), "the closing ring": flat and open; a ring of fire closes in during
		-- the fight (HazardConfig), so nothing raised to hide on.
		{
			Blocks = {},
			Stairs = {},
			Pillars = {
				Vector3.new(-25, 0, -30),
				Vector3.new(25, 0, -30),
				Vector3.new(-25, 0, 20),
				Vector3.new(25, 0, 20),
			},
			Trees = { Vector3.new(-62, 0, 62), Vector3.new(62, 0, 62) },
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
			-- 3.12 toolkit look (Orel: no old VFX): a stream of glowing beads (the NirFX T_Glow group
			-- image) flowing buffer -> target, cyan into blue.
			TextureId = "rbxassetid://102717221507852",
			TextureMode = Enum.TextureMode.Wrap,
			TextureLength = 1.6,
			TextureSpeed = 2.2, -- beads flow buffer -> target
			Width = 1.3,
			LightEmission = 1,
			LightInfluence = 0,
			FaceCamera = true,
			Segments = 10,
			ColorFrom = Color3.fromRGB(77, 232, 255), -- cyan at the buffer
			ColorTo = Color3.fromRGB(31, 75, 255), -- blue at the target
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
