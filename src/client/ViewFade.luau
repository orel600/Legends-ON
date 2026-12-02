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
local cells: { [Vector2]: Cell } = {}
local cellsOf: { [BasePart]: { Vector2 } } = {}
local faded: { [BasePart]: number } = {}

local function key(x: number, z: number): Vector2
	return Vector2.new(math.floor(x / Cfg.Cell), math.floor(z / Cfg.Cell))
end

-- Only what the Roblox camera can't see on its own, big enough to block a view.
local function wanted(part: BasePart): boolean
	if part.CanQuery and part.CanCollide then
		return false -- the Roblox camera already handles it
	end
	if part.Transparency >= 0.9 then
		return false
	end
	local s = part.Size
	local big = math.max(s.X, s.Y, s.Z)
	return big >= Cfg.MinSize and big <= Cfg.MaxSize
end

local function add(object: Instance)
	if not object:IsA("BasePart") or cellsOf[object] or not wanted(object) then
		return
	end
	-- every cell its flat bounding circle touches, so a long part is found from any of them
	local p, r = object.Position, object.Size.Magnitude / 2
	local list = {}
	local a, b = key(p.X - r, p.Z - r), key(p.X + r, p.Z + r)
	for cx = a.X, b.X do
		for cz = a.Y, b.Y do
			local k = Vector2.new(cx, cz)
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
	faded[object] = nil
end

local function watch(folder: Instance)
	for _, d in folder:GetDescendants() do
		add(d)
	end
	folder.DescendantAdded:Connect(add)
	folder.DescendantRemoving:Connect(remove)
end

-- Does the part's box (grown by the margin) touch the line from eye to target, or hold the eye?
local function blocks(part: BasePart, eye: Vector3, target: Vector3): boolean
	local from = part.CFrame:PointToObjectSpace(eye)
	local step = part.CFrame:PointToObjectSpace(target) - from
	local m = Cfg.Margin
	local half = part.Size / 2 + Vector3.new(m, m, m)
	local enter, leave = 0, Cfg.LineShare -- stop short of the hero: what you stand in stays solid
	local function clip(start: number, move: number, size: number): boolean
		if math.abs(move) < 1e-6 then
			return math.abs(start) <= size
		end
		local a, b = (-size - start) / move, (size - start) / move
		enter = math.max(enter, math.min(a, b))
		leave = math.min(leave, math.max(a, b))
		return enter <= leave
	end
	return clip(from.X, step.X, half.X) and clip(from.Y, step.Y, half.Y) and clip(from.Z, step.Z, half.Z)
end

local function setFade(part: BasePart, amount: number)
	if part.LocalTransparencyModifier ~= amount then
		part.LocalTransparencyModifier = amount
	end
end

function ViewFade.start()
	task.spawn(function()
		for _, name in Cfg.Folders do
			local folder = workspace:WaitForChild(name, 120)
			if folder then
				watch(folder)
			end
		end
	end)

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
		local now: { [BasePart]: boolean } = {}
		if camera and target then
			local eye = camera.CFrame.Position
			local length = (target - eye).Magnitude
			-- first person / camera at the head: nothing to clear
			if length > 1 and length < Cfg.MaxCameraDistance then
				local m = Cfg.Margin
				local a = key(math.min(eye.X, target.X) - m, math.min(eye.Z, target.Z) - m)
				local b = key(math.max(eye.X, target.X) + m, math.max(eye.Z, target.Z) + m)
				for cx = a.X, b.X do
					for cz = a.Y, b.Y do
						local cell = cells[Vector2.new(cx, cz)]
						if cell then
							for part in cell do
								if not now[part] and part.Parent ~= nil and blocks(part, eye, target) then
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
			setFade(part, Cfg.SeeThrough)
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
