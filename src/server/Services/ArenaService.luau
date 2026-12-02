--!strict
-- Builds the arena greybox from ArenaConfig once at server start: every room (stage 1 = 1-4,
-- stage 2 = 5-8, stage 3 = 9-12) in one line along -Z,
-- each with floor, walls, platforms/steps/gaps and dead trees, joined by short corridors with a
-- gate. Gates open when the director unlocks a room. Each room's own archways have a shutter that
-- the director seals while a wave runs (sealRoom). Dark lighting + mist while a run is on.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ArenaConfig = require(ReplicatedStorage.Shared.Config.ArenaConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local RoomLookConfig = require(ReplicatedStorage.Shared.Config.RoomLookConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local ModelInventory = require(script.Parent.ModelInventory)

local ArenaService = {}

local ROOM_COUNT = #ArenaConfig.Rooms -- 12 today: stage 1 (1-4), stage 2 (5-8), stage 3 (9-12)
local ROOM_COUNT_INTERNAL = ROOM_COUNT
local STAND_HEIGHT = 3.5 -- root height above the floor for a standing character
local walkable: { Instance } = {} -- floors, blocks, steps: what a player can be placed on
local Colors = ArenaConfig.Colors

local gates: { [number]: BasePart } = {} -- gates[n] blocks the way from room n to room n + 1
local doorways: { [number]: { BasePart } } = {} -- doorways[n]: the shutters in room n's own archways
local sealedRoom: number? = nil -- the one room whose archways are shut (a wave is running in it)
local brokenPillar: (number, Vector3, Vector3, number, any, Instance) -> ()
local addRubble: (number, Vector3, any, Instance) -> ()
local addTrees: (number, Vector3, Instance) -> ()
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

-- Extra leash areas outside the arena (open-world camps, WildService): flat boxes with their own
-- room ids (WildConfig.FirstRoomId and up, never 1..ROOM_COUNT). Arena rooms never read this table.
type Region = { center: Vector3, half: Vector3, height: number }
local regions: { [number]: Region } = {}

function ArenaService.setRegion(room: number, center: Vector3, halfSize: number, height: number)
	assert(room > ROOM_COUNT, "ArenaService.setRegion: arena room ids are reserved")
	regions[room] = { center = center, half = Vector3.new(halfSize, 0, halfSize), height = height }
end

-- Centre of room n's floor surface.
function ArenaService.roomCenter(room: number): Vector3
	local region = regions[room]
	if region then
		return region.center
	end
	return ArenaConfig.Origin + Vector3.new(0, 0, -(room - 1) * ArenaConfig.RoomSpacing)
end

-- Is `position` inside room n (its floor area, from FallDepth below the floor up to the barrier)?
function ArenaService.isInRoom(room: number, position: Vector3, fallDepth: number): boolean
	local center = ArenaService.roomCenter(room)
	local region = regions[room]
	local half = if region then region.half else ArenaConfig.RoomSize / 2
	local top = if region then region.height else ArenaConfig.BarrierHeight
	local offset = position - center
	return math.abs(offset.X) <= half.X and math.abs(offset.Z) <= half.Z and offset.Y >= -fallDepth and offset.Y <= top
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
	if regions[room] then
		return center.Y -- open-world camps sit on flat meadow ground
	end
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
	local region = regions[room]
	local half = if region then region.half else ArenaConfig.RoomSize / 2
	local top = if region then region.height else ArenaConfig.BarrierHeight
	return Vector3.new(
		math.clamp(position.X, center.X - half.X + margin, center.X + half.X - margin),
		math.clamp(position.Y, center.Y, center.Y + top - margin),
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
local function glowStrip(cframe: CFrame, length: number, parent: Instance, color: Color3?)
	local glow = Readability.EdgeGlow
	local strip = Instance.new("Part")
	strip.Name = "EdgeGlow"
	strip.Anchored = true
	strip.CanCollide = false
	strip.CanQuery = false
	strip.CanTouch = false
	strip.CastShadow = false
	strip.Material = Enum.Material.Neon
	strip.Color = color or glow.Color -- the room's tint (RoomLookConfig), else the base glow
	strip.Transparency = glow.Transparency
	strip.Size = Vector3.new(length, glow.Thickness, glow.Thickness)
	strip.CFrame = cframe
	strip.Parent = parent
end

-- Glow along the four top edges of a box-shaped block.
local function edgeGlow(cframe: CFrame, size: Vector3, parent: Instance, color: Color3?)
	local top = size.Y / 2
	local hx, hz = size.X / 2, size.Z / 2
	glowStrip(cframe * CFrame.new(0, top, -hz), size.X, parent, color)
	glowStrip(cframe * CFrame.new(0, top, hz), size.X, parent, color)
	glowStrip(cframe * CFrame.new(-hx, top, 0) * CFrame.Angles(0, math.rad(90), 0), size.Z, parent, color)
	glowStrip(cframe * CFrame.new(hx, top, 0) * CFrame.Angles(0, math.rad(90), 0), size.Z, parent, color)
end

-- Glow around the top rim of a cylinder block (the room-4 dais): short straight strips on the circle.
local RING_SEGMENTS = 32
local function ringGlow(centre: Vector3, radius: number, topY: number, parent: Instance, color: Color3?)
	local chord = 2 * radius * math.sin(math.pi / RING_SEGMENTS) + 0.05
	for i = 0, RING_SEGMENTS - 1 do
		local angle = (i + 0.5) / RING_SEGMENTS * 2 * math.pi
		local position = Vector3.new(centre.X + math.cos(angle) * radius, topY, centre.Z + math.sin(angle) * radius)
		-- the strip's length is its X: turn X onto the tangent
		glowStrip(CFrame.new(position) * CFrame.Angles(0, -angle + math.pi / 2, 0), chord, parent, color)
	end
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

local function buildStairs(center: Vector3, flight: ArenaConfig.Stairs, parent: Instance, look: RoomLookConfig.RoomLook)
	local direction = flight.Direction
	for i = 1, flight.Steps do
		local height = i * flight.Rise
		local alongCentre = flight.Run * (i - 0.5)
		local position = center + flight.Base + direction * alongCentre + Vector3.new(0, height / 2, 0)
		local step = part(
			"Step",
			Vector3.new(flight.Width, height, flight.Run),
			CFrame.lookAt(position, position + direction),
			look.Block.Color,
			parent
		)
		step.Material = look.Block.Material -- stairs read with the terraces, not the floor
		-- Glow on the step's nosing (its outer top edge), so each step reads in the dark.
		local nose = position - direction * (flight.Run / 2) + Vector3.new(0, height / 2, 0)
		glowStrip(CFrame.lookAt(nose, nose + direction), flight.Width, parent, look.EdgeGlow) -- across the step
	end
end

-- ── decorative props (RoomLookConfig): never collide, never queried, never on a path ────

-- A decorative piece: anchored, no collision, no queries, no touch.
local function prop(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
	local p = part(name, size, cframe, color, parent)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end

-- Is the room-relative flat spot `offset` clear for a prop? Always kept clear: inside the walls, the
-- centre, the player start, every spawn point (all tags), every stair run and its foot. Blocks,
-- pillars and trees too, unless `nearSolid` (rubble hugs them on purpose).
local function clearSpot(room: number, offset: Vector3, radius: number, nearSolid: boolean): boolean
	local layout = ArenaConfig.Rooms[room]
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local half = ArenaConfig.RoomSize / 2
	if math.abs(flat.X) > half.X - 4 or math.abs(flat.Z) > half.Z - 4 then
		return false
	end
	if flat.Magnitude < RoomLookConfig.CentreClearRadius + radius then
		return false
	end
	if (flat - Vector3.new(layout.PlayerStart.X, 0, layout.PlayerStart.Z)).Magnitude < 8 + radius then
		return false
	end
	for _, points in WaveConfig.SpawnPoints :: { [string]: { { Offset: Vector3, Radius: number } } } do
		for _, point in points do
			local spot = Vector3.new(point.Offset.X, 0, point.Offset.Z)
			if (flat - spot).Magnitude < point.Radius + radius + 2 then
				return false
			end
		end
	end
	for _, flight in layout.Stairs do
		local length = flight.Steps * flight.Run
		local base = Vector3.new(flight.Base.X, 0, flight.Base.Z)
		local along = (flat - base):Dot(flight.Direction)
		local across = math.abs((flat - base):Dot(Vector3.new(-flight.Direction.Z, 0, flight.Direction.X)))
		if along > -3 - radius and along < length + 3 + radius and across < flight.Width / 2 + 2 + radius then
			return false
		end
	end
	if not nearSolid then
		for _, block in layout.Blocks do
			local d = flat - Vector3.new(block.Offset.X, 0, block.Offset.Z)
			if block.Shape == "Cylinder" then
				if d.Magnitude < block.Size.X / 2 + radius then
					return false
				end
			elseif math.abs(d.X) < block.Size.X / 2 + radius and math.abs(d.Z) < block.Size.Z / 2 + radius then
				return false
			end
		end
		for _, pillar in layout.Pillars do
			if (flat - Vector3.new(pillar.X, 0, pillar.Z)).Magnitude < radius + 3 then
				return false
			end
		end
		for _, other in layout.Trees do
			if (flat - Vector3.new(other.X, 0, other.Z)).Magnitude < radius + 3 then
				return false
			end
		end
	end
	return true
end

-- A broken pillar: a tilted top piece, and one fallen chunk beside it if that spot is clear.
function brokenPillar(
	room: number,
	center: Vector3,
	offset: Vector3,
	height: number,
	look: RoomLookConfig.RoomLook,
	model: Instance
)
	local settings = RoomLookConfig.PillarBreak
	local size = ArenaConfig.PillarSize
	local rng = Random.new(room * 1000 + math.floor(offset.X * 7 + offset.Z * 13))
	local tilt = math.rad(settings.TopTiltDegrees) * (if rng:NextNumber() < 0.5 then -1 else 1)
	prop(
		"PillarBreak",
		Vector3.new(size.X * 0.9, 0.8, size.Z * 0.9),
		CFrame.new(center + offset + Vector3.new(0, height + 0.3, 0)) * CFrame.Angles(tilt, rng:NextNumber() * 6.28, 0),
		look.Wall,
		model
	)
	local angle = rng:NextNumber() * 2 * math.pi
	local chunkOffset = offset + Vector3.new(math.cos(angle), 0, math.sin(angle)) * settings.ChunkDistance
	if clearSpot(room, chunkOffset, 1.5, true) then
		prop(
			"PillarChunk",
			Vector3.new(size.X * 0.8, size.Z * 0.8, settings.ChunkLength),
			CFrame.new(center + chunkOffset + Vector3.new(0, size.Z * 0.4, 0))
				* CFrame.Angles(0, angle, rng:NextNumber() * 0.4),
			look.Wall,
			model
		)
	end
end

-- Small stones around pillar bases and along broken low walls.
function addRubble(room: number, center: Vector3, look: RoomLookConfig.RoomLook, model: Instance)
	local settings = RoomLookConfig.Rubble
	local layout = ArenaConfig.Rooms[room]
	local sites: { { at: Vector3, count: number } } = {}
	for _, pillar in layout.Pillars do
		table.insert(sites, { at = pillar, count = settings.PerPillar })
	end
	for _, block in layout.Blocks do
		if block.Shape ~= "Cylinder" and block.Size.Y <= settings.LowWallMaxHeight then
			table.insert(sites, { at = Vector3.new(block.Offset.X, 0, block.Offset.Z), count = settings.PerLowWall })
		end
	end
	for index, site in sites do
		local rng = Random.new(room * 7919 + index)
		for _ = 1, site.count do
			local angle = rng:NextNumber() * 2 * math.pi
			local spot = site.at
				+ Vector3.new(math.cos(angle), 0, math.sin(angle)) * (2 + rng:NextNumber() * settings.Spread)
			if clearSpot(room, spot, 0.8, true) then
				local s3 = settings.MinSize + rng:NextNumber() * (settings.MaxSize - settings.MinSize)
				prop(
					"Rubble",
					Vector3.new(s3, s3 * 0.6, s3 * (0.7 + rng:NextNumber() * 0.6)),
					CFrame.new(center + spot + Vector3.new(0, s3 * 0.25, 0))
						* CFrame.Angles(rng:NextNumber() * 0.5, rng:NextNumber() * 6.28, rng:NextNumber() * 0.5),
					look.Wall,
					model
				)
			end
		end
	end
end

-- The dead-tree template (ARI) if the place has it, else nil (the code tree is used).
local function treeTemplate(): Instance?
	local settings = RoomLookConfig.Trees
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	local props = if root then root:FindFirstChild(settings.PropsFolder) else nil
	local found = if props then props:FindFirstChild(settings.Template) else nil
	if found and (found:IsA("Model") or found:IsA("BasePart")) then
		return found
	end
	ModelInventory.note(
		"arena:tree",
		`ServerStorage.{ModelSwapConfig.RootFolder}.{settings.PropsFolder}.{settings.Template} is missing: the code-built tree is used in every room`
	)
	return nil
end

local function makeDecorative(instance: Instance)
	local all = instance:GetDescendants()
	table.insert(all, instance)
	for _, item in all do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
		end
	end
end

-- One dead tree at room offset `offset` (ARI's template at `scale`, else the code tree), decorative.
local function placeTree(
	template: Instance?,
	center: Vector3,
	offset: Vector3,
	yaw: number,
	scale: number,
	model: Instance
)
	local at = CFrame.new(center + offset) * CFrame.Angles(0, yaw, 0)
	if template then
		local clone = template:Clone()
		makeDecorative(clone)
		if clone:IsA("Model") then
			clone:ScaleTo(scale)
			clone:PivotTo(at)
		elseif clone:IsA("BasePart") then
			clone.CFrame = at
		end
		clone.Parent = model
	else
		local holder = Instance.new("Model")
		holder.Name = "ExtraTree"
		tree(center + offset, holder)
		makeDecorative(holder)
		holder.Parent = model
	end
end

-- Dead trees where they READ (DANA round 2): a pair flanking each lit archway (braziers behind them),
-- and a few TALL trees on the periphery that break the skyline. Never in unlit mid-floor; every spot
-- passes clearSpot (fight area, spawns incl. Far, stairs, blocks, pillars) and keeps MinSpacing from
-- the other added trees; a failed spot tries its fallbacks before it is skipped. Never collide.
function addTrees(room: number, center: Vector3, model: Instance)
	local settings = RoomLookConfig.Trees
	local template = treeTemplate()
	local arch = settings.Archway
	local half = ArenaConfig.RoomSize / 2
	local placedAt: { Vector3 } = {}
	local function free(offset: Vector3, radius: number): boolean
		for _, other in placedAt do
			if (other - offset).Magnitude < settings.MinSpacing then
				return false
			end
		end
		return clearSpot(room, offset, radius, false)
	end
	-- the archways with braziers: north (exit) unless the last room, south (entry) unless the first
	local walls: { number } = {}
	if room < ROOM_COUNT then
		table.insert(walls, -1)
	end
	if room > 1 then
		table.insert(walls, 1)
	end
	for w, wallSide in walls do
		for s, side in { -1, 1 } do
			for _, shift in settings.ArchwayShifts do
				local x = side * (arch.SideOffset + shift.X)
				local z = wallSide * (half.Z - arch.Inset - shift.Y)
				local offset = Vector3.new(x, 0, z)
				if free(offset, settings.ClearRadius * 0.5) then
					table.insert(placedAt, offset)
					local rng = Random.new(room * 211 + w * 7 + s)
					local scale = arch.ScaleMin + rng:NextNumber() * (arch.ScaleMax - arch.ScaleMin)
					placeTree(template, center, offset, rng:NextNumber() * 6.28, scale, model)
					break
				end
			end
		end
	end
	-- tall skyline trees on the periphery: a few radii, many angles, the first clear ones
	local want = RoomLookConfig.Rooms[room].ExtraTrees
	local placed = 0
	for r, radius in settings.SkylineRadii do
		for i = 0, settings.SkylineAngles - 1 do
			if placed >= want then
				return
			end
			local angle = (i + 0.5 * (room % 2)) / settings.SkylineAngles * 2 * math.pi
			local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
			-- not in front of an archway (those get the pair)
			local nearArch = math.abs(offset.X) < arch.SideOffset + 6 and math.abs(offset.Z) > half.Z - 20
			if not nearArch and free(offset, settings.ClearRadius) then
				placed += 1
				table.insert(placedAt, offset)
				local rng = Random.new(room * 101 + r * 37 + i)
				local scale = settings.ScaleMin + rng:NextNumber() * (settings.ScaleMax - settings.ScaleMin)
				placeTree(template, center, offset, angle * 3.7, scale, model)
			end
		end
	end
end

local function buildRoom(room: number, parent: Instance)
	local layout = ArenaConfig.Rooms[room]
	local look = RoomLookConfig.Rooms[room]
	local model = Instance.new("Model")
	model.Name = `Room{room}`
	local center = ArenaService.roomCenter(room)
	local size = ArenaConfig.RoomSize
	local thick = ArenaConfig.FloorThickness
	local floor = part(
		"Floor",
		Vector3.new(size.X, thick, size.Z),
		CFrame.new(center - Vector3.new(0, thick / 2, 0)),
		look.Floor.Color,
		model
	)
	floor.Material = look.Floor.Material
	-- East and west walls; north (-Z) has the archway exit unless last room, south (+Z) the entry unless first.
	local t = ArenaConfig.WallThickness
	for _, side in { -1, 1 } do
		part(
			"Wall",
			Vector3.new(t, size.Y, size.Z),
			CFrame.new(center + Vector3.new(side * size.X / 2, size.Y / 2, 0)),
			look.Wall,
			model
		)
	end
	wallX(center, -size.Z / 2, room < ROOM_COUNT, model)
	wallX(center, size.Z / 2, room > 1, model)

	-- One wave shutter per archway, in the room's own wall plane, filling the opening exactly. Built
	-- open (no collision, invisible, ignored by the camera); the director seals the room for a wave.
	local shutters: { BasePart } = {}
	local doorZ: { number } = {}
	if room < ROOM_COUNT then
		table.insert(doorZ, -size.Z / 2)
	end
	if room > 1 then
		table.insert(doorZ, size.Z / 2)
	end
	for _, z in doorZ do
		local shutter = part(
			"Doorway",
			Vector3.new(ArenaConfig.DoorWidth, ArenaConfig.DoorHeight, t),
			CFrame.new(center + Vector3.new(0, ArenaConfig.DoorHeight / 2, z)),
			Colors.Gate,
			model
		)
		shutter.Material = Enum.Material.Metal
		shutter.CanCollide = false
		shutter.CanQuery = false
		shutter.Transparency = 1
		table.insert(shutters, shutter)
	end
	doorways[room] = shutters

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
		local piece = part("Block", block.Size, CFrame.new(center + block.Offset), look.Block.Color, model)
		piece.Material = look.Block.Material
		if block.Shape ~= "Cylinder" then
			edgeGlow(CFrame.new(center + block.Offset), block.Size, model, look.EdgeGlow)
		end
		if block.Shape == "Cylinder" then
			piece.Shape = Enum.PartType.Cylinder
			piece.Size = Vector3.new(block.Size.Y, block.Size.X, block.Size.X)
			piece.CFrame = CFrame.new(center + block.Offset) * CFrame.Angles(0, 0, math.rad(90))
			-- its rim glows too (DANA: the dais was the only raised surface without one)
			local top = center.Y + block.Offset.Y + block.Size.Y / 2
			ringGlow(center + block.Offset, block.Size.X / 2, top, model, look.EdgeGlow)
		end
	end
	for _, flight in layout.Stairs do
		buildStairs(center, flight, model, look)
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
		part("Pillar", size3, CFrame.new(center + offset + Vector3.new(0, height / 2, 0)), look.Wall, model)
		brokenPillar(room, center, offset, height, look, model)
	end
	for _, offset in layout.Trees do
		tree(center + offset, model)
	end
	addRubble(room, center, look, model)
	addTrees(room, center, model)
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

-- Opens (or closes) the gate leading INTO `room` (rooms 2..ROOM_COUNT).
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

-- Shuts (or opens) the wave shutters in room n's own archways.
function ArenaService.setRoomSealed(room: number, sealed: boolean)
	local shutters = doorways[room]
	if not shutters then
		return
	end
	for _, shutter in shutters do
		shutter.CanCollide = sealed
		shutter.CanQuery = sealed
		shutter.Transparency = if sealed then 0 else 1
	end
end

-- Seals ONE room (DANA archer-kite-fix-options option 1: the doorway closes while a wave runs) and
-- opens whatever was sealed before; nil opens everything. The corridor gates are not touched.
function ArenaService.sealRoom(room: number?)
	if sealedRoom and sealedRoom ~= room then
		ArenaService.setRoomSealed(sealedRoom, false)
	end
	sealedRoom = room
	if room then
		ArenaService.setRoomSealed(room, true)
	end
end

-- Is `position` in the band room n's shutters fill (either side of a wall plane, within the opening
-- and under its lintel)? Checked before sealing, so a closing doorway never shuts on a player.
function ArenaService.inDoorway(room: number, position: Vector3): boolean
	if not doorways[room] then
		return false
	end
	local center = ArenaService.roomCenter(room)
	local half = ArenaConfig.RoomSize / 2
	local margin = ArenaConfig.Doorway.ClearMarginStuds
	local offset = position - center
	return math.abs(offset.X) <= ArenaConfig.DoorWidth / 2 + margin
		and math.abs(offset.Z) >= half.Z - margin
		and offset.Y <= ArenaConfig.DoorHeight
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
			ColorShift_Top = Lighting.ColorShift_Top,
			ColorShift_Bottom = Lighting.ColorShift_Bottom,
			ExposureCompensation = Lighting.ExposureCompensation,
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

-- The room's own lighting / fog / mist (RoomLookConfig), while a run's dark lighting is on. FogStart
-- stays ArenaConfig's; FogEnd never below FogEndMin. Called by the wave director per wave (idempotent).
function ArenaService.applyRoomLook(room: number)
	local look = RoomLookConfig.Rooms[room]
	if not look or not savedLighting then
		return
	end
	local settings = look.Lighting
	local moon = RoomLookConfig.Moon
	Lighting.Brightness = moon.Brightness * settings.MoonScale -- the moon key (ClockTime 0)
	Lighting.ColorShift_Top = moon.ColorShiftTop
	Lighting.ColorShift_Bottom = moon.ColorShiftBottom
	Lighting.ExposureCompensation = moon.ExposureCompensation
	Lighting.Ambient = settings.Ambient
	Lighting.OutdoorAmbient = settings.OutdoorAmbient
	Lighting.FogColor = settings.FogColor
	Lighting.FogEnd = math.max(settings.FogEnd, RoomLookConfig.FogEndMin)
	if atmosphere then
		atmosphere.Density = settings.AtmosphereDensity
		atmosphere.Color = settings.AtmosphereColor
		-- horizon glow (the run's own Atmosphere: destroyed with the dark lighting, nothing to restore)
		atmosphere.Haze = settings.Horizon.Haze
		atmosphere.Glare = settings.Horizon.Glare
		atmosphere.Decay = settings.Horizon.Decay
		atmosphere.Offset = settings.Horizon.Offset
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
