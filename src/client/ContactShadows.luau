--!strict
-- Contact shadows (ContactShadowConfig, Nir 5.12): soft dark patches on the ground where trees, rocks,
-- walls, houses and props meet it, so they sit on the ground instead of looking pasted on. Phones at
-- low graphics draw no real shadows, so this is the only grounding they get.
-- Built once per object (a flat local part with the soft T_Glow image tinted black), never moved.
--   round things (trunks, rocks, crates): one soft patch a little wider than the object
--   long things (walls, cliffs, logs): a row of overlapping patches along the length
--   thick blocks (houses, towers): a band along each of the four sides, so the corners darken too
-- Cost: one ground ray per patch, at build time only. Patches are grouped in grid cells and only cells
-- near the camera are parented, so far ones cost nothing to draw. Client only, cosmetic.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ContactShadowConfig = require(ReplicatedStorage.Shared.Config.ContactShadowConfig)
local UiKit = require(script.Parent.UiKit)

local Cfg = ContactShadowConfig

local ContactShadows = {}

type Patch = { part: Part, source: BasePart }

local cells: { [Vector3]: { Patch } } = {}
local shownCells: { [Vector3]: boolean } = {}
local done: { [BasePart]: boolean } = {}
-- ground spots that already have a patch (a wall and its plinth meet the ground at the same line):
-- a second patch there would double the darkness
local taken: { [Vector3]: boolean } = {}
local holder: Folder
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false

-- Cells are keyed by Vector3 with Y = 0: a Vector3 is a value key in Luau (two equal ones are the same
-- key), a Vector2 is not (Asta 5.12: every cell lookup missed, so no patch ever showed).
local function cellOf(position: Vector3): Vector3
	return Vector3.new(math.floor(position.X / Cfg.CellStuds), 0, math.floor(position.Z / Cfg.CellStuds))
end

local function kindOf(part: BasePart): ContactShadowConfig.Kind?
	local name = (Cfg.Names :: any)[part.Name]
	if not name then
		local folderName = (Cfg.NamesInFolder :: any)[part.Name]
		if folderName and part:FindFirstAncestor(folderName) then
			name = "Wall"
		end
	end
	return if name then (Cfg.Kinds :: any)[name] else nil
end

-- The part's three axes in the world, each times its size; the most vertical one is "up", the other
-- two (flattened) are the footprint.
local function footprint(part: BasePart): (Vector3, number, Vector3, number, number, number)
	local cf, size = part.CFrame, part.Size
	local axes = {
		{ v = cf.RightVector, s = size.X },
		{ v = cf.UpVector, s = size.Y },
		{ v = cf.LookVector, s = size.Z },
	}
	table.sort(axes, function(a, b): boolean
		return math.abs(a.v.Y) > math.abs(b.v.Y)
	end)
	local function flat(v: Vector3): Vector3
		local f = Vector3.new(v.X, 0, v.Z)
		return if f.Magnitude > 1e-3 then f.Unit else Vector3.xAxis
	end
	-- world half height (for the bottom), whatever the rotation
	local halfY = 0
	for _, a in axes do
		halfY += math.abs(a.v.Y) * a.s / 2
	end
	local bottom = cf.Position.Y - halfY
	return flat(axes[2].v), axes[2].s, flat(axes[3].v), axes[3].s, bottom, halfY * 2
end

-- The ground just outside the object at `point` (XZ), between the object's bottom - MaxGap and a little
-- above it, with room for a patch `margin` studs wide around the spot. nil = floating, stacked on
-- something, nothing there, or a ledge too narrow (a plinth, a step): the patch would hang in the air.
local function groundAt(point: Vector3, bottom: number, height: number, margin: number): RaycastResult?
	local up = math.clamp(height * 0.5, 1, 4) + 0.5
	local from = Vector3.new(point.X, bottom + up, point.Z)
	local result = workspace:Raycast(from, Vector3.new(0, -(up + Cfg.MaxGap), 0), params)
	if not result or result.Normal.Y < 0.6 then
		return nil
	end
	local hitPart = result.Instance
	if hitPart:IsA("BasePart") and not hitPart:IsA("Terrain") then
		local cf, size = hitPart.CFrame, hitPart.Size
		local spot = cf:PointToObjectSpace(result.Position)
		local m = math.min(margin, Cfg.EdgeMarginMax)
		if
			(math.abs(cf.RightVector.Y) < 0.5 and math.abs(spot.X) > size.X / 2 - m)
			or (math.abs(cf.UpVector.Y) < 0.5 and math.abs(spot.Y) > size.Y / 2 - m)
			or (math.abs(cf.LookVector.Y) < 0.5 and math.abs(spot.Z) > size.Z / 2 - m)
		then
			return nil
		end
	end
	return result
end

local function newPatch(
	source: BasePart,
	center: Vector3,
	normal: Vector3,
	along: Vector3,
	length: number,
	width: number,
	kind: ContactShadowConfig.Kind,
	material: Enum.Material,
	round: boolean
)
	-- Nir 5.12: on bright snow and dark lava rock the normal patch hardly showed. There the patch is
	-- darker and wider, and a pine's patch reaches out past its lowest needles (they hid the old one).
	local transparency = kind.Transparency
	local boost = (Cfg.GroundBoost :: any)[material.Name]
	if boost then
		transparency *= boost.Darken
		width *= boost.Grow
		if round then
			length *= boost.Grow
			if kind == Cfg.Kinds.Tree then
				length, width = math.max(length, boost.TreeMin), math.max(width, boost.TreeMin)
			end
		end
	end
	local q = Cfg.DedupeStuds
	local key = Vector3.new(math.round(center.X / q), math.round(center.Y / q), math.round(center.Z / q))
	if taken[key] then
		return
	end
	taken[key] = true
	local part = Instance.new("Part")
	part.Name = "ContactShadow"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(length, 0.05, width)
	local right = (along - normal * along:Dot(normal))
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.xAxis
	local back = right:Cross(normal)
	part.CFrame = CFrame.fromMatrix(center + normal * Cfg.Lift, right, normal, back)
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Top
	decal.Texture = Cfg.Texture
	decal.Color3 = Color3.new(0, 0, 0)
	decal.Transparency = transparency
	decal.Parent = part
	local cell = cellOf(center)
	local list = cells[cell]
	if not list then
		list = {}
		cells[cell] = list
	end
	table.insert(list, { part = part, source = source })
	if shownCells[cell] then
		part.Parent = holder
	end
end

-- A row of overlapping patches centred on the line from `a` to `b` (XZ), each `width` wide.
local function band(
	source: BasePart,
	kind: ContactShadowConfig.Kind,
	a: Vector3,
	b: Vector3,
	width: number,
	outward: Vector3,
	bottom: number,
	height: number
)
	local line = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local length = line.Magnitude
	if length < 0.5 then
		return
	end
	local along = line.Unit
	local segment = width * Cfg.SegmentAspect
	local count = math.max(1, math.ceil(length / (segment * Cfg.SegmentStep)))
	local step = length / count
	for i = 0, count - 1 do
		local mid = a + along * (step * (i + 0.5))
		local hit = groundAt(mid + outward, bottom, height, width * 0.4)
		if hit then
			-- each patch is longer than its step so neighbours overlap and the row reads as one band
			newPatch(
				source,
				Vector3.new(mid.X, hit.Position.Y, mid.Z),
				hit.Normal,
				along,
				math.max(step / Cfg.SegmentStep, width),
				width,
				kind,
				hit.Material,
				false
			)
		end
	end
end

local function build(part: BasePart)
	done[part] = true
	local kind = kindOf(part)
	if not kind or part.Transparency >= 0.5 then
		return
	end
	local right, sizeR, look, sizeL, bottom, height = footprint(part)
	if height < Cfg.MinHeight or math.max(sizeR, sizeL) > kind.MaxFootprint then
		return
	end
	-- the object's own model is skipped by the ground ray (a tree's crown, a rock's other chunks)
	local model = part:FindFirstAncestorWhichIsA("Model")
	params.FilterDescendantsInstances = { holder, if model then model else part }
	local center = Vector3.new(part.Position.X, bottom, part.Position.Z)
	local long, short, longAxis, shortAxis = sizeR, sizeL, right, look
	if sizeL > sizeR then
		long, short, longAxis, shortAxis = sizeL, sizeR, look, right
	end
	local spread = kind.Spread
	if part:IsA("Part") and part.Shape ~= Enum.PartType.Block and short >= 6 then
		-- a big round tower: patches all around its edge (one big oval would be faint at the wall)
		local radius = short / 2
		local w = spread * 2
		local count = math.max(6, math.ceil(2 * math.pi * radius / (w * Cfg.SegmentAspect * Cfg.SegmentStep)))
		for i = 0, count - 1 do
			local angle = 2 * math.pi * i / count
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local edge = center + out * radius
			local hit = groundAt(edge + out * 0.3, bottom, height, w * 0.4)
			if hit then
				local tangent = Vector3.new(-out.Z, 0, out.X)
				local length = 2 * math.pi * radius / count / Cfg.SegmentStep
				newPatch(
					part,
					Vector3.new(edge.X, hit.Position.Y, edge.Z),
					hit.Normal,
					tangent,
					length,
					w,
					kind,
					hit.Material,
					false
				)
			end
		end
		return
	end
	if long / math.max(short, 0.1) < Cfg.LongAspect and short < 6 then
		-- round-ish: one soft patch, sampled just outside the edge
		local d = math.max(long * kind.Scale, long + spread * 2)
		local hit = groundAt(center + shortAxis * (short / 2 + 0.3), bottom, height, spread)
			or groundAt(center - shortAxis * (short / 2 + 0.3), bottom, height, spread)
		if hit then
			newPatch(
				part,
				Vector3.new(center.X, hit.Position.Y, center.Z),
				hit.Normal,
				longAxis,
				d,
				math.max(short * kind.Scale, short + spread * 2),
				kind,
				hit.Material,
				true
			)
		end
		return
	end
	local halfL, halfS = longAxis * (long / 2), shortAxis * (short / 2)
	if short < 3 then
		-- a thin wall / log: one band along it, covering both sides
		band(part, kind, center - halfL, center + halfL, short + spread * 2, halfS + shortAxis * 0.3, bottom, height)
		return
	end
	-- a thick block (house, tower, cliff): a band along each side, centred on the edge
	local w = spread * 2
	local c1, c2 = center - halfL - halfS, center + halfL - halfS
	local c3, c4 = center + halfL + halfS, center - halfL + halfS
	band(part, kind, c1, c2, w, -shortAxis * 0.3, bottom, height)
	band(part, kind, c4, c3, w, shortAxis * 0.3, bottom, height)
	band(part, kind, c1, c4, w, -longAxis * 0.3, bottom, height)
	band(part, kind, c2, c3, w, longAxis * 0.3, bottom, height)
end

local function scan()
	for _, folderName in Cfg.Folders do
		local folder = workspace:FindFirstChild(folderName)
		if not folder then
			continue
		end
		local count = 0
		for _, d in folder:GetDescendants() do
			if d:IsA("BasePart") and not done[d] and (kindOf(d) ~= nil) then
				build(d)
				count += 1
				if count % 60 == 0 then
					task.wait() -- spread the rays over frames
				end
			end
		end
	end
end

-- Show the cells near the camera, park the rest; hide a patch whose object is gone (a chopped tree).
local function refresh()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local range = if UiKit.isTouch() then Cfg.Phone.Range else Cfg.Pc.Range
	local reach = math.ceil(range / Cfg.CellStuds)
	local here = cellOf(camera.CFrame.Position)
	local want: { [Vector3]: boolean } = {}
	for x = -reach, reach do
		for z = -reach, reach do
			if (x * x + z * z) * Cfg.CellStuds * Cfg.CellStuds <= (range + Cfg.CellStuds) ^ 2 then
				want[here + Vector3.new(x, 0, z)] = true
			end
		end
	end
	for cell in shownCells do
		if not want[cell] then
			shownCells[cell] = nil
			for _, patch in cells[cell] or {} do
				patch.part.Parent = nil
			end
		end
	end
	for cell in want do
		local list = cells[cell]
		shownCells[cell] = true
		if not list then
			continue
		end
		for _, patch in list do
			local source = patch.source
			local visible = source.Parent ~= nil and source.Transparency < 0.9
			local parent = if visible then holder else nil
			if patch.part.Parent ~= parent then
				patch.part.Parent = parent
			end
		end
	end
end

function ContactShadows.start()
	if not Cfg.Enabled then
		return
	end
	holder = Instance.new("Folder")
	holder.Name = "ContactShadows"
	holder.Parent = workspace
	-- parts the server builds later (zones, camps, a regrown node): queued by name, built in the loop
	local queue: { BasePart } = {}
	local function watch(folder: Instance)
		folder.DescendantAdded:Connect(function(d)
			if d:IsA("BasePart") and not done[d] and kindOf(d) ~= nil then
				table.insert(queue, d)
			end
		end)
	end
	local watched: { [Instance]: boolean } = {}
	local function watchAll()
		for _, folderName in Cfg.Folders do
			local folder = workspace:FindFirstChild(folderName)
			if folder and not watched[folder] then
				watched[folder] = true
				watch(folder)
			end
		end
	end
	task.spawn(function()
		task.wait(Cfg.FirstScanSeconds)
		watchAll()
		scan()
		refresh()
		local lastFolderCheck = os.clock()
		while true do
			task.wait(Cfg.UpdateSeconds)
			if os.clock() - lastFolderCheck >= Cfg.RescanSeconds then
				lastFolderCheck = os.clock()
				local before = 0
				for _ in watched do
					before += 1
				end
				watchAll()
				local after = 0
				for _ in watched do
					after += 1
				end
				if after > before then
					scan() -- a folder appeared late: take what it already holds
				end
			end
			if #queue > 0 then
				task.wait(0.5) -- let a model finish building (its parts move into place)
				local list = queue
				queue = {}
				for i, part in list do
					if part.Parent and not done[part] then
						build(part)
					end
					if i % 60 == 0 then
						task.wait()
					end
				end
			end
			refresh()
		end
	end)
end

return ContactShadows
