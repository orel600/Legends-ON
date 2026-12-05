--!strict
-- See-through props (Noelle 7, 2.12 quality audit: in 3 independent audits the camera sat inside camp
-- tents, tree trunks and treasure rocks, with half the phone screen one flat colour).
-- Roblox's own camera (Invisicam / zoom) only sees parts its raycasts can hit: our decor parts are
-- CanQuery off (cheap) or CanCollide off, so the camera went straight through them. This fades
-- exactly those parts, for YOU only (LocalTransparencyModifier), while they stand between the camera
-- and your hero or the camera is inside them. Parts are bucketed on a flat grid once, so each check
-- only looks at the few cells along the short camera-to-hero line (cheap on phones).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)

local Cfg = CameraConfig.PropFade
local localPlayer = Players.LocalPlayer

local ViewFade = {}

type Cell = { [BasePart]: boolean }
-- number keys (a Vector2 key is userdata: two equal Vector2s are two different table keys)
local cells: { [number]: Cell } = {}
local cellsOf: { [BasePart]: { number } } = {}
local faded: { [BasePart]: number } = {}
local now: { [BasePart]: boolean } = {}
local seen: { [BasePart]: boolean } = {}

local function cellIndex(v: number): number
	return math.floor(v / Cfg.Cell)
end

local function key(cx: number, cz: number): number
	return cx * 100000 + cz
end

-- Only what the Roblox camera can't see on its own, big enough to block a view.
-- (static decor: position and size are read once; transparency is read every check)
-- Solid parts (trunks, rocks, walls) are left to the Roblox camera on the camera-to-hero line, but
-- Invisicam never fades one BESIDE the lens: Asta's #160 run had a tree trunk filling the left of a
-- phone screen at the Biter Den. Those join the grid for the near-the-lens rule only.
local nearOnly: { [BasePart]: boolean } = {}
-- Big crowns over your head (attribute FadeNear, TownProps.tree): faded from NearCameraCrown away.
local crown: { [BasePart]: boolean } = {}
-- Gather rocks and crystals (recheck 5.12, Asta: a rock face filled a third of the screen beside the
-- lens, only 4 of its 25 pieces faded): their pieces fade from NearCameraSolid away, like trunks.
local gatherPiece: { [BasePart]: boolean } = {}

local function wanted(part: BasePart): boolean
	if part:GetAttribute("NoFade") == true or Cfg.SkipNames[part.Name] then
		return false -- a big shape you stand against (a hill) would vanish round you
	end
	local s = part.Size
	local big = math.max(s.X, s.Y, s.Z)
	if big < Cfg.MinSize or big > Cfg.MaxSize then
		return false
	end
	-- gather trees name their leaf blobs Crown, CrownL, CrownT ... (GatherModels)
	if part:GetAttribute("FadeNear") == true or string.sub(part.Name, 1, 5) == "Crown" then
		crown[part] = true
	end
	if part.CanQuery and part.CanCollide then
		nearOnly[part] = true -- the Roblox camera handles it on the line; we handle it at the lens
	end
	return true
end

local function add(object: Instance)
	if not object:IsA("BasePart") or cellsOf[object] or not wanted(object) then
		return
	end
	local gathering = workspace:FindFirstChild("Gathering")
	if gathering and object:IsDescendantOf(gathering) then
		gatherPiece[object] = true
	end
	-- every cell its flat bounding circle touches, so a long part is found from any of them
	local p, r = object.Position, object.Size.Magnitude / 2
	local list = {}
	for cx = cellIndex(p.X - r), cellIndex(p.X + r) do
		for cz = cellIndex(p.Z - r), cellIndex(p.Z + r) do
			local k = key(cx, cz)
			local cell = cells[k]
			if not cell then
				cell = {}
				cells[k] = cell
			end
			cell[object] = true
			table.insert(list, k)
		end
	end
	cellsOf[object] = list
end

local function remove(object: Instance)
	if not object:IsA("BasePart") then
		return
	end
	local list = cellsOf[object]
	if list then
		cellsOf[object] = nil
		for _, k in list do
			local cell = cells[k]
			if cell then
				cell[object] = nil
			end
		end
	end
	nearOnly[object] = nil
	crown[object] = nil
	gatherPiece[object] = nil
	if faded[object] then
		faded[object] = nil
		object.LocalTransparencyModifier = 0 -- a streamed-out part comes back solid
	end
end

local function watch(folder: Instance)
	for _, d in folder:GetDescendants() do
		add(d)
	end
	folder.DescendantAdded:Connect(add)
	folder.DescendantRemoving:Connect(remove)
end

-- Slab clip of the line (start + move * s) against [-size, size] on one axis, narrowing [enter, leave].
local enter, leave = 0, 1
local function clip(start: number, move: number, size: number): boolean
	if math.abs(move) < 1e-6 then
		return math.abs(start) <= size
	end
	local a, b = (-size - start) / move, (size - start) / move
	enter = math.max(enter, math.min(a, b))
	leave = math.min(leave, math.max(a, b))
	return enter <= leave
end

-- Does the part's box (grown by the margin) touch the line from eye to target, or hold the eye?
local function blocks(part: BasePart, eye: Vector3, target: Vector3): boolean
	local from = part.CFrame:PointToObjectSpace(eye)
	local step = part.CFrame:PointToObjectSpace(target) - from
	local m = Cfg.Margin
	local half = part.Size / 2 + Vector3.new(m, m, m)
	enter, leave = 0, Cfg.LineShare -- stop short of the hero: what you stand in stays solid
	return clip(from.X, step.X, half.X) and clip(from.Y, step.Y, half.Y) and clip(from.Z, step.Z, half.Z)
end

-- Is the camera within `near` studs of the part's box (or inside it)? Ground pieces under the camera
-- (top below the lens) never count: a low camera would fade the road under you.
local function nearEye(part: BasePart, eye: Vector3, near: number, anyHeight: boolean?): boolean
	if (part.Position - eye).Magnitude > part.Size.Magnitude / 2 + near then
		return false -- far from its bounding sphere: skip the box maths (cheap on phones)
	end
	local cf = part.CFrame
	local h = part.Size / 2
	local reachY = math.abs(cf.RightVector.Y) * h.X + math.abs(cf.UpVector.Y) * h.Y + math.abs(cf.LookVector.Y) * h.Z
	-- (Asta's #172 run: a crown below a high camera is not ground and still fills the view)
	if not anyHeight and cf.Position.Y + reachY < eye.Y then
		return false
	end
	local p = cf:PointToObjectSpace(eye)
	local dx = math.max(math.abs(p.X) - h.X, 0)
	local dy = math.max(math.abs(p.Y) - h.Y, 0)
	local dz = math.max(math.abs(p.Z) - h.Z, 0)
	return dx * dx + dy * dy + dz * dz <= near * near
end

-- Flat ground pieces (worn grass, patches) lie at knee-line height: never faded for the knee line.
local function solid(part: BasePart): boolean
	local s = part.Size
	return math.min(s.X, s.Y, s.Z) >= Cfg.KneeMinThickness
end

local function setFade(part: BasePart, amount: number)
	if part.LocalTransparencyModifier ~= amount then
		part.LocalTransparencyModifier = amount
	end
end

function ViewFade.start()
	for _, name in Cfg.Folders do
		task.spawn(function() -- each on its own: one missing folder never holds up the others
			local folder = workspace:WaitForChild(name, 120)
			if folder then
				watch(folder)
			end
		end)
	end

	local tick = 0
	RunService.RenderStepped:Connect(function(dt: number)
		tick += dt
		if tick < Cfg.CheckSeconds then
			return
		end
		tick = 0
		local camera = workspace.CurrentCamera
		local character = localPlayer.Character
		local head = character and character:FindFirstChild("Head") :: BasePart?
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local target = if head then head.Position elseif root then root.Position else nil
		-- Asta (2.12): a low tent in front of you never crossed the line to your head, yet its slope
		-- hid your legs at the bottom of the screen: the line to your knees counts too
		local knees = if root then root.Position - Vector3.new(0, Cfg.KneeDrop, 0) else nil
		table.clear(now)
		table.clear(seen)
		if camera and target then
			local eye = camera.CFrame.Position
			local length = (target - eye).Magnitude
			-- Invisicam (open world) already fades parts its raycasts can hit: leave those to it, or the
			-- two would fight over the same LocalTransparencyModifier. Zoom (town) ignores no-collide parts.
			local invisicam = localPlayer.DevCameraOcclusionMode == Enum.DevCameraOcclusionMode.Invisicam
			-- first person / camera at the head: nothing to clear
			if length > 1 and length < Cfg.MaxCameraDistance then
				-- wide enough for the line's margin and for parts round the camera lens
				local m = math.max(Cfg.Margin, Cfg.NearCamera, Cfg.NearCameraSolid, Cfg.NearCameraCrown) * 1.3
				for cx = cellIndex(math.min(eye.X, target.X) - m), cellIndex(math.max(eye.X, target.X) + m) do
					for cz = cellIndex(math.min(eye.Z, target.Z) - m), cellIndex(math.max(eye.Z, target.Z) + m) do
						local cell = cells[key(cx, cz)]
						if cell then
							for part in cell do
								if seen[part] then
									continue
								end
								seen[part] = true
								if nearOnly[part] then
									if
										part.Parent ~= nil
										and part.Transparency < 0.9
										and nearEye(
											part,
											eye,
											if faded[part] then Cfg.NearCameraSolid * 1.3 else Cfg.NearCameraSolid,
											gatherPiece[part] -- gather rocks: any height (recheck 2)
										)
									then
										now[part] = true
									end
									continue
								end
								-- A gather rock piece the Roblox camera can hit: Invisicam owns the camera-to-hero
								-- line, we only add the beside-the-lens fade it never does (recheck 5.12).
								if
									invisicam
									and part.CanQuery
									and gatherPiece[part]
									and part.Parent ~= nil
									and part.Transparency < 0.9
									-- any height: a rock top below a high lens still fills the view (recheck 2:
									-- Crown, Ore, Vein3 at 4-4.8 studs stayed solid)
									and nearEye(part, eye, Cfg.NearCameraSolid * (if faded[part] then 1.3 else 1), true)
									and not blocks(part, eye, target)
								then
									now[part] = true
									continue
								end
								if
									part.Parent ~= nil
									and not (invisicam and part.CanQuery)
									and part.Transparency < 0.9
									and (
										blocks(part, eye, target)
										-- a faded part stays faded a little further out, so it never blinks at the edge
										or nearEye(
											part,
											eye,
											(
												if crown[part]
													then Cfg.NearCameraCrown
													elseif gatherPiece[part] then Cfg.NearCameraSolid
													else Cfg.NearCamera
											) * (if faded[part] then 1.3 else 1),
											crown[part]
										)
										or (knees ~= nil and solid(part) and blocks(part, eye, knees))
									)
								then
									now[part] = true
								end
							end
						end
					end
				end
			end
		end
		for part in now do
			faded[part] = Cfg.SeeThrough
			setFade(part, Cfg.SeeThrough) -- every tick: nothing else may have reset it
		end
		for part in faded do
			if not now[part] then
				faded[part] = nil
				setFade(part, 0)
			end
		end
	end)
end

return ViewFade
