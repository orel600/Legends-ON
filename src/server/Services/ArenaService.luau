--!strict
-- Builds the stage 1 greybox from ArenaConfig once at server start: 4 rooms in a line along -Z,
-- each with floor, walls, platforms/steps/gaps and dead trees, joined by short corridors with a
-- gate. Gates open when the director unlocks a room. Dark lighting + mist while a run is on.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaConfig = require(ReplicatedStorage.Shared.Config.ArenaConfig)

local ArenaService = {}

local ROOM_COUNT = 4
local ROOM_COUNT_INTERNAL = ROOM_COUNT
local STAND_HEIGHT = 3.5 -- root height above the floor for a standing character
local walkable: { Instance } = {} -- floors, blocks, steps: what a player can be placed on
local Colors = ArenaConfig.Colors

local gates: { [number]: BasePart } = {} -- gates[n] blocks the way from room n to room n + 1
local savedLighting: { [string]: any }? = nil
local atmosphere: Atmosphere? = nil

local function part(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = Enum.Material.Slate
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	if name == "Floor" or name == "Block" or name == "Step" then
		table.insert(walkable, p)
	end
	return p
end

-- Centre of room n's floor surface.
function ArenaService.roomCenter(room: number): Vector3
	return ArenaConfig.Origin + Vector3.new(0, 0, -(room - 1) * ArenaConfig.RoomSpacing)
end

-- Is `position` inside room n (its floor area, from FallDepth below the floor up to the barrier)?
function ArenaService.isInRoom(room: number, position: Vector3, fallDepth: number): boolean
	local center = ArenaService.roomCenter(room)
	local half = ArenaConfig.RoomSize / 2
	local offset = position - center
	return math.abs(offset.X) <= half.X
		and math.abs(offset.Z) <= half.Z
		and offset.Y >= -fallDepth
		and offset.Y <= ArenaConfig.BarrierHeight
end

-- Is `position` anywhere a player may legally be in the arena (rooms and corridors), above the fall depth?
function ArenaService.isInArena(position: Vector3, fallDepth: number): boolean
	local origin = ArenaConfig.Origin
	local half = ArenaConfig.RoomSize / 2
	local northEdge = origin.Z - (ROOM_COUNT_INTERNAL - 1) * ArenaConfig.RoomSpacing - half.Z
	local southEdge = origin.Z + half.Z
	return math.abs(position.X - origin.X) <= half.X
		and position.Z <= southEdge
		and position.Z >= northEdge
		and position.Y >= origin.Y - fallDepth
end

-- Where a player (re)enters room n: the PlayerStart spot, snapped down onto the floor (walls,
-- lintels, roofs and barriers are ignored, so nobody lands on top of an arch), plus standing height.
function ArenaService.playerStart(room: number): CFrame
	local spot = ArenaService.roomCenter(room) + ArenaConfig.Rooms[room].PlayerStart
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = walkable
	local hit = workspace:Raycast(
		spot + Vector3.new(0, ArenaConfig.BarrierHeight, 0),
		Vector3.new(0, -ArenaConfig.BarrierHeight * 2, 0),
		params
	)
	local groundY = if hit then hit.Position.Y else spot.Y
	local position = Vector3.new(spot.X, groundY + STAND_HEIGHT, spot.Z)
	return CFrame.lookAt(position, position + Vector3.new(0, 0, -1))
end

-- Height of the walkable surface (floor, platform, step) under `position`'s X/Z in room n, measured
-- from the barrier top all the way down, so it never depends on how high a target stands.
-- Trees, pillars, walls and creatures are ignored. Falls back to the room floor.
local surfaceParams = RaycastParams.new()
surfaceParams.FilterType = Enum.RaycastFilterType.Include
local surfaceCount = -1 -- walkable parts in surfaceParams (rebuilt only when the arena changed)

function ArenaService.surfaceY(room: number, position: Vector3): number
	local center = ArenaService.roomCenter(room)
	if surfaceCount ~= #walkable then
		surfaceParams.FilterDescendantsInstances = walkable
		surfaceCount = #walkable
	end
	local params = surfaceParams
	local top = Vector3.new(position.X, center.Y + ArenaConfig.BarrierHeight, position.Z)
	local hit = workspace:Raycast(top, Vector3.new(0, -ArenaConfig.BarrierHeight - 1, 0), params)
	return if hit then hit.Position.Y else center.Y
end

-- `position` pulled inside room n's walls (margin studs in) and under the barrier top.
function ArenaService.clampToRoom(room: number, position: Vector3, margin: number): Vector3
	local center = ArenaService.roomCenter(room)
	local half = ArenaConfig.RoomSize / 2
	return Vector3.new(
		math.clamp(position.X, center.X - half.X + margin, center.X + half.X - margin),
		math.clamp(position.Y, center.Y, center.Y + ArenaConfig.BarrierHeight - margin),
		math.clamp(position.Z, center.Z - half.Z + margin, center.Z + half.Z - margin)
	)
end

-- A wall along X (north/south side) at local z, with an optional door gap in the middle.
local function wallX(center: Vector3, z: number, withDoor: boolean, parent: Instance)
	local size = ArenaConfig.RoomSize
	local t = ArenaConfig.WallThickness
	local y = size.Y / 2
	if not withDoor then
		part("Wall", Vector3.new(size.X, size.Y, t), CFrame.new(center + Vector3.new(0, y, z)), Colors.Wall, parent)
		return
	end
	local door = ArenaConfig.DoorWidth
	local sideWidth = (size.X - door) / 2
	local sideOffset = door / 2 + sideWidth / 2
	part(
		"Wall",
		Vector3.new(sideWidth, size.Y, t),
		CFrame.new(center + Vector3.new(-sideOffset, y, z)),
		Colors.Wall,
		parent
	)
	part(
		"Wall",
		Vector3.new(sideWidth, size.Y, t),
		CFrame.new(center + Vector3.new(sideOffset, y, z)),
		Colors.Wall,
		parent
	)
	local lintel = size.Y - ArenaConfig.DoorHeight
	part(
		"Lintel",
		Vector3.new(door, lintel, t),
		CFrame.new(center + Vector3.new(0, ArenaConfig.DoorHeight + lintel / 2, z)),
		Colors.Wall,
		parent
	)
end

local function tree(position: Vector3, parent: Instance)
	local trunk = part(
		"Trunk",
		Vector3.new(14, 2, 2),
		CFrame.new(position + Vector3.new(0, 7, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Colors.Trunk,
		parent
	)
	trunk.Shape = Enum.PartType.Cylinder
	trunk.Material = Enum.Material.Wood
	for i, angle in { 30, 150, 260 } do
		local branch = part(
			"Branch",
			Vector3.new(6, 0.6, 0.6),
			CFrame.new(position + Vector3.new(0, 9 + i, 0))
				* CFrame.Angles(0, math.rad(angle), 0)
				* CFrame.new(2.5, 0, 0)
				* CFrame.Angles(0, 0, math.rad(25)),
			Colors.Trunk,
			parent
		)
		branch.Material = Enum.Material.Wood
	end
end

local Readability = ArenaConfig.Readability

-- A thin dim neon strip (never collides, never blocks queries or the camera much).
local function glowStrip(cframe: CFrame, length: number, parent: Instance)
	local glow = Readability.EdgeGlow
	local strip = Instance.new("Part")
	strip.Name = "EdgeGlow"
	strip.Anchored = true
	strip.CanCollide = false
	strip.CanQuery = false
	strip.CanTouch = false
	strip.CastShadow = false
	strip.Material = Enum.Material.Neon
	strip.Color = glow.Color
	strip.Transparency = glow.Transparency
	strip.Size = Vector3.new(length, glow.Thickness, glow.Thickness)
	strip.CFrame = cframe
	strip.Parent = parent
end

-- Glow along the four top edges of a box-shaped block.
local function edgeGlow(cframe: CFrame, size: Vector3, parent: Instance)
	local top = size.Y / 2
	local hx, hz = size.X / 2, size.Z / 2
	glowStrip(cframe * CFrame.new(0, top, -hz), size.X, parent)
	glowStrip(cframe * CFrame.new(0, top, hz), size.X, parent)
	glowStrip(cframe * CFrame.new(-hx, top, 0) * CFrame.Angles(0, math.rad(90), 0), size.Z, parent)
	glowStrip(cframe * CFrame.new(hx, top, 0) * CFrame.Angles(0, math.rad(90), 0), size.Z, parent)
end

-- A small warm brazier standing on the floor at `position`.
local function brazier(position: Vector3, parent: Instance)
	local settings = Readability.Brazier
	local post = part(
		"BrazierPost",
		Vector3.new(0.6, settings.PostHeight, 0.6),
		CFrame.new(position + Vector3.new(0, settings.PostHeight / 2, 0)),
		Colors.Wall,
		parent
	)
	post.CanQuery = false
	post.CanCollide = false -- decorative: never blocks a walk path (QUINN: room-1 east stairs)
	local bowlY = settings.PostHeight + settings.BowlSize.X / 2
	local bowl = part(
		"BrazierBowl",
		settings.BowlSize,
		CFrame.new(position + Vector3.new(0, bowlY, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Colors.Wall,
		parent
	)
	bowl.Shape = Enum.PartType.Cylinder
	bowl.CanQuery = false
	bowl.CanCollide = false
	local flame = part(
		"BrazierFlame",
		settings.FlameSize,
		CFrame.new(position + Vector3.new(0, bowlY + settings.BowlSize.X / 2 + settings.FlameSize.Y / 2, 0)),
		settings.Color,
		parent
	)
	flame.Shape = Enum.PartType.Ball
	flame.Material = Enum.Material.Neon
	flame.CanCollide = false
	flame.CanQuery = false
	flame.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = settings.Color
	light.Brightness = settings.Brightness
	light.Range = settings.Range
	light.Shadows = false
	light.Parent = flame
end

local function buildStairs(center: Vector3, flight: ArenaConfig.Stairs, parent: Instance)
	local direction = flight.Direction
	for i = 1, flight.Steps do
		local height = i * flight.Rise
		local alongCentre = flight.Run * (i - 0.5)
		local position = center + flight.Base + direction * alongCentre + Vector3.new(0, height / 2, 0)
		local step = part(
			"Step",
			Vector3.new(flight.Width, height, flight.Run),
			CFrame.lookAt(position, position + direction),
			Colors.Block,
			parent
		)
		step.Material = Enum.Material.Cobblestone
		-- Glow on the step's nosing (its outer top edge), so each step reads in the dark.
		local nose = position - direction * (flight.Run / 2) + Vector3.new(0, height / 2, 0)
		glowStrip(CFrame.lookAt(nose, nose + direction), flight.Width, parent) -- strip runs across the step
	end
end

local function buildRoom(room: number, parent: Instance)
	local layout = ArenaConfig.Rooms[room]
	local model = Instance.new("Model")
	model.Name = `Room{room}`
	local center = ArenaService.roomCenter(room)
	local size = ArenaConfig.RoomSize
	local thick = ArenaConfig.FloorThickness
	local floor = part(
		"Floor",
		Vector3.new(size.X, thick, size.Z),
		CFrame.new(center - Vector3.new(0, thick / 2, 0)),
		Colors.Floor,
		model
	)
	floor.Material = Enum.Material.Cobblestone
	-- East and west walls; north (-Z) has the archway exit unless last room, south (+Z) the entry unless first.
	local t = ArenaConfig.WallThickness
	for _, side in { -1, 1 } do
		part(
			"Wall",
			Vector3.new(t, size.Y, size.Z),
			CFrame.new(center + Vector3.new(side * size.X / 2, size.Y / 2, 0)),
			Colors.Wall,
			model
		)
	end
	wallX(center, -size.Z / 2, room < ROOM_COUNT, model)
	wallX(center, size.Z / 2, room > 1, model)

	-- Invisible barrier above the broken walls: keeps everyone in; fully transparent, so the camera
	-- ignores it and never gets stuck on it.
	local barrierHeight = ArenaConfig.BarrierHeight - size.Y
	local barrierY = size.Y + barrierHeight / 2
	local barriers = {
		{ Vector3.new(t, barrierHeight, size.Z), Vector3.new(-size.X / 2, barrierY, 0) },
		{ Vector3.new(t, barrierHeight, size.Z), Vector3.new(size.X / 2, barrierY, 0) },
		{ Vector3.new(size.X, barrierHeight, t), Vector3.new(0, barrierY, -size.Z / 2) },
		{ Vector3.new(size.X, barrierHeight, t), Vector3.new(0, barrierY, size.Z / 2) },
	}
	for _, barrier in barriers do
		local wall = part("Barrier", barrier[1], CFrame.new(center + barrier[2]), Colors.Wall, model)
		wall.Transparency = 1
		wall.CanQuery = false
	end

	for _, block in layout.Blocks do
		local piece = part("Block", block.Size, CFrame.new(center + block.Offset), Colors.Block, model)
		if block.Shape ~= "Cylinder" then
			edgeGlow(CFrame.new(center + block.Offset), block.Size, model)
		end
		if block.Shape == "Cylinder" then
			piece.Shape = Enum.PartType.Cylinder
			piece.Size = Vector3.new(block.Size.Y, block.Size.X, block.Size.X)
			piece.CFrame = CFrame.new(center + block.Offset) * CFrame.Angles(0, 0, math.rad(90))
		end
	end
	for _, flight in layout.Stairs do
		buildStairs(center, flight, model)
		-- A brazier at the foot of the flight, beside it.
		local across = Vector3.new(-flight.Direction.Z, 0, flight.Direction.X)
		local foot = center + flight.Base - flight.Direction * 1.5 + across * (flight.Width / 2 + 1.5)
		brazier(Vector3.new(foot.X, center.Y + flight.Base.Y, foot.Z), model)
	end
	-- Braziers on both sides of each archway, just inside the room.
	local half = ArenaConfig.RoomSize / 2
	local doorSide = ArenaConfig.DoorWidth / 2 + 3
	local doorWalls = {}
	if room < ROOM_COUNT then
		table.insert(doorWalls, -half.Z + 3)
	end
	if room > 1 then
		table.insert(doorWalls, half.Z - 3)
	end
	for _, z in doorWalls do
		for _, side in { -1, 1 } do
			brazier(center + Vector3.new(side * doorSide, 0, z), model)
		end
	end
	for i, offset in layout.Pillars do
		local height = ArenaConfig.PillarSize.Y * (0.5 + 0.5 * ((i * 37) % 10) / 9) -- broken tops
		local size3 = Vector3.new(ArenaConfig.PillarSize.X, height, ArenaConfig.PillarSize.Z)
		part("Pillar", size3, CFrame.new(center + offset + Vector3.new(0, height / 2, 0)), Colors.Wall, model)
	end
	for _, offset in layout.Trees do
		tree(center + offset, model)
	end
	model.Parent = parent
end

-- Corridor from room n to n + 1, with its gate.
local function buildCorridor(room: number, parent: Instance)
	local model = Instance.new("Model")
	model.Name = `Corridor{room}`
	local size = ArenaConfig.RoomSize
	local length = ArenaConfig.CorridorLength
	local door = ArenaConfig.DoorWidth
	local thick = ArenaConfig.FloorThickness
	local t = ArenaConfig.WallThickness
	local mid = ArenaService.roomCenter(room) + Vector3.new(0, 0, -size.Z / 2 - length / 2)
	part(
		"Floor",
		Vector3.new(door + 2 * t, thick, length),
		CFrame.new(mid - Vector3.new(0, thick / 2, 0)),
		Colors.Floor,
		model
	)
	for _, side in { -1, 1 } do
		part(
			"Wall",
			Vector3.new(t, ArenaConfig.DoorHeight, length),
			CFrame.new(mid + Vector3.new(side * (door / 2 + t / 2), ArenaConfig.DoorHeight / 2, 0)),
			Colors.Wall,
			model
		)
	end
	part(
		"Roof",
		Vector3.new(door + 2 * t, t, length),
		CFrame.new(mid + Vector3.new(0, ArenaConfig.DoorHeight + t / 2, 0)),
		Colors.Wall,
		model
	)
	local gate = part(
		"Gate",
		Vector3.new(door, ArenaConfig.DoorHeight, t),
		CFrame.new(mid + Vector3.new(0, ArenaConfig.DoorHeight / 2, 0)),
		Colors.Gate,
		model
	)
	gate.Material = Enum.Material.Metal
	gates[room] = gate
	model.Parent = parent
end

-- Opens (or closes) the gate leading INTO `room` (rooms 2..4).
function ArenaService.setRoomOpen(room: number, open: boolean)
	local gate = gates[room - 1]
	if gate then
		gate.CanCollide = not open
		gate.Transparency = if open then 1 else 0
		gate.CanQuery = not open
	end
end

function ArenaService.closeAllGates()
	for room = 2, ROOM_COUNT do
		ArenaService.setRoomOpen(room, false)
	end
end

function ArenaService.setDark(on: boolean)
	local settings = ArenaConfig.Lighting
	if on and not savedLighting then
		savedLighting = {
			ClockTime = Lighting.ClockTime,
			Brightness = Lighting.Brightness,
			Ambient = Lighting.Ambient,
			OutdoorAmbient = Lighting.OutdoorAmbient,
			FogColor = Lighting.FogColor,
			FogStart = Lighting.FogStart,
			FogEnd = Lighting.FogEnd,
		}
		Lighting.ClockTime = settings.ClockTime
		Lighting.Brightness = settings.Brightness
		Lighting.Ambient = settings.Ambient
		Lighting.OutdoorAmbient = settings.OutdoorAmbient
		Lighting.FogColor = settings.FogColor
		Lighting.FogStart = settings.FogStart
		Lighting.FogEnd = settings.FogEnd
		local mist = Instance.new("Atmosphere")
		mist.Name = "ArenaMist"
		mist.Density = settings.AtmosphereDensity
		mist.Color = settings.AtmosphereColor
		mist.Parent = Lighting
		atmosphere = mist
	elseif not on and savedLighting then
		for key, value in savedLighting do
			(Lighting :: any)[key] = value
		end
		savedLighting = nil
		if atmosphere then
			atmosphere:Destroy()
			atmosphere = nil
		end
	end
end

ArenaService.ROOM_COUNT = ROOM_COUNT

function ArenaService.start()
	local newFolder = Instance.new("Folder")
	newFolder.Name = "Stage1Arena"
	for room = 1, ROOM_COUNT do
		buildRoom(room, newFolder)
		if room < ROOM_COUNT then
			buildCorridor(room, newFolder)
		end
	end
	newFolder.Parent = workspace
	ArenaService.closeAllGates()
end

return ArenaService
