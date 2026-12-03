--!strict
-- Room hazards (HazardConfig): vents, fire lines and the closing ring of stage 3. Runs only while a
-- wave is on in a room that has one (reads the director's Stage_State / Stage_Room attributes), stops
-- while the director is frozen. Every hit is marked first; the server decides who is hit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HazardConfig = require(ReplicatedStorage.Shared.Config.HazardConfig)
local ArenaConfig = require(ReplicatedStorage.Shared.Config.ArenaConfig)
local ArenaService = require(script.Parent.ArenaService)
local HealthService = require(script.Parent.HealthService)
local MovementService = require(script.Parent.MovementService)
local Remotes = require(script.Parent.Remotes)
local WaveDirector = require(script.Parent.WaveDirector)

local TICK = 0.25
local FALL_DEPTH = 12
local HIT_HEIGHT = 7

local HazardService = {}

local activeRoom = 0 -- the room whose hazard is running (0 = none)
local startedAt = 0
local nextBurst = 0
local ringParts: { BasePart } = {}
local ringFolder: Folder? = nil

local function playersInRoom(room: number): { Model }
	local list = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local combatant = if character then HealthService.get(character) else nil
		if
			character
			and combatant
			and combatant.alive
			and not combatant.downed
			and ArenaService.isInRoom(room, character:GetPivot().Position, FALL_DEPTH)
		then
			table.insert(list, character)
		end
	end
	return list
end

local function groundAt(room: number, position: Vector3): number
	return MovementService.groundY(position + Vector3.yAxis * 15) or ArenaService.surfaceY(room, position)
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- One marked circle: shown now, hits after `delay`.
local function circle(room: number, at: Vector3, hazard: HazardConfig.Hazard)
	local radius = hazard.Radius or 5
	local delay = hazard.DelaySeconds or 1.5
	local spot = Vector3.new(at.X, groundAt(room, at), at.Z)
	Remotes.fireAll(
		"CombatEvent",
		"AreaMarker",
		{ position = spot, radius = radius, duration = delay, color = hazard.Color }
	)
	task.delay(delay, function()
		if activeRoom ~= room then
			return -- the wave ended meanwhile
		end
		for _, character in playersInRoom(room) do
			local feet = character:GetPivot().Position - Vector3.yAxis * 3
			if flatDistance(feet, spot) <= radius and math.abs(feet.Y - spot.Y) <= HIT_HEIGHT then
				HealthService.applyDamage(character, hazard.Damage or 0, { actionId = "Hazard", guardable = false })
			end
		end
	end)
end

local function randomFloorSpot(room: number): Vector3
	local half = ArenaConfig.RoomSize / 2 - Vector3.new(8, 0, 8)
	return ArenaService.roomCenter(room)
		+ Vector3.new((math.random() * 2 - 1) * half.X, 0, (math.random() * 2 - 1) * half.Z)
end

local function vents(room: number, hazard: HazardConfig.Hazard, targets: { Model })
	local counts = hazard.CountByPlayers or { 2 }
	local count = counts[math.clamp(#targets, 1, #counts)]
	local aimed = math.floor(count * (hazard.OnPlayersShare or 0) + 0.5)
	for i = 1, count do
		if i <= aimed and #targets > 0 then
			circle(room, targets[math.random(1, #targets)]:GetPivot().Position, hazard)
		else
			circle(room, randomFloorSpot(room), hazard)
		end
	end
end

local function lines(room: number, hazard: HazardConfig.Hazard, targets: { Model })
	local centre = ArenaService.roomCenter(room)
	local z = if #targets > 0 then targets[math.random(1, #targets)]:GetPivot().Position.Z else centre.Z
	local half = ArenaConfig.RoomSize.X / 2 - 6
	local spacing = hazard.Spacing or 10
	local x = -half
	while x <= half do
		circle(room, Vector3.new(centre.X + x, centre.Y, z), hazard)
		x += spacing
	end
end

local function clearRing()
	ReplicatedStorage:SetAttribute(HazardConfig.RingCentreAttribute, nil)
	ReplicatedStorage:SetAttribute(HazardConfig.RingRadiusAttribute, nil)
	if ringFolder then
		ringFolder:Destroy()
	end
	ringFolder = nil
	table.clear(ringParts)
end

local function ringRadius(hazard: HazardConfig.Hazard): number
	local start = hazard.StartRadius or 60
	local finish = hazard.EndRadius or 30
	local alpha = math.clamp((workspace:GetServerTimeNow() - startedAt) / (hazard.ShrinkSeconds or 120), 0, 1)
	return start + (finish - start) * alpha
end

-- Draws (or moves) the ring wall: RingSegments glowing pieces around the centre.
local function drawRing(room: number, hazard: HazardConfig.Hazard, radius: number)
	local centre = ArenaService.roomCenter(room) + (hazard.Centre or Vector3.zero)
	local count = HazardConfig.RingSegments
	local height = HazardConfig.RingWallHeight
	if not ringFolder then
		local folder = Instance.new("Folder")
		folder.Name = "HazardRing"
		folder.Parent = workspace
		ringFolder = folder
		for _ = 1, count do
			local piece = Instance.new("Part")
			piece.Anchored = true
			piece.CanCollide = false
			piece.CanQuery = false
			piece.CanTouch = false
			piece.CastShadow = false
			piece.Material = Enum.Material.Neon
			piece.Color = hazard.Color
			piece.Transparency = 0.35
			piece.Parent = folder
			table.insert(ringParts, piece)
		end
	end
	local width = 2 * math.pi * radius / count + 0.5
	for i, piece in ringParts do
		local angle = (i / count) * math.pi * 2
		local at = centre + Vector3.new(math.cos(angle) * radius, height / 2, math.sin(angle) * radius)
		piece.Size = Vector3.new(width, height, 0.6)
		piece.CFrame = CFrame.lookAt(at, Vector3.new(centre.X, at.Y, centre.Z))
	end
end

local function ring(room: number, hazard: HazardConfig.Hazard, targets: { Model })
	local radius = ringRadius(hazard)
	drawRing(room, hazard, radius)
	local centre = ArenaService.roomCenter(room) + (hazard.Centre or Vector3.zero)
	-- Published so creatures can stay inside it without this service being required anywhere
	-- (HazardConfig: that would be a require cycle). It shrinks every tick, so this is per tick.
	ReplicatedStorage:SetAttribute(HazardConfig.RingCentreAttribute, centre)
	ReplicatedStorage:SetAttribute(HazardConfig.RingRadiusAttribute, radius)
	for _, character in targets do
		if flatDistance(character:GetPivot().Position, centre) > radius then
			HealthService.applyDamage(
				character,
				(hazard.DamagePerSecond or 0) * TICK,
				{ actionId = "Hazard", guardable = false }
			)
		end
	end
end

local function tick()
	local state = ReplicatedStorage:GetAttribute("Stage_State")
	local room = ReplicatedStorage:GetAttribute("Stage_Room")
	local hazard = if type(room) == "number" then HazardConfig.Rooms[room] else nil
	if not HazardConfig.Enabled or state ~= "Wave" or not hazard or type(room) ~= "number" then
		if activeRoom ~= 0 then
			activeRoom = 0
			clearRing()
		end
		return
	end
	if activeRoom ~= room then
		activeRoom = room
		startedAt = workspace:GetServerTimeNow()
		nextBurst = os.clock() + (hazard.EverySeconds or 0) -- a breath before the first burst
		clearRing()
	end
	if WaveDirector.isFrozen() then
		return
	end
	local targets = playersInRoom(room)
	if hazard.Kind == "Ring" then
		ring(room, hazard, targets)
	elseif os.clock() >= nextBurst then
		nextBurst = os.clock() + (hazard.EverySeconds or 5)
		if hazard.Kind == "Vents" then
			vents(room, hazard, targets)
		elseif hazard.Kind == "Lines" then
			lines(room, hazard, targets)
		end
	end
end

function HazardService.start()
	task.spawn(function()
		while true do
			task.wait(TICK)
			local ok, err = pcall(tick)
			if not ok then
				warn(`HazardService: tick error: {err}`)
			end
		end
	end)
end

return HazardService
