--!strict
-- Welds the look-only pieces of CreatureDressingConfig onto a freshly spawned creature (stage 2 slots).
-- Nothing collides, is queried, touches or has mass; the hit box (the root) is unchanged. On death the
-- pieces fade with the rest of the body (CreatureService makes every visible part 0.6 transparent).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreatureDressingConfig = require(ReplicatedStorage.Shared.Config.CreatureDressingConfig)

local CreatureDressing = {}

local SHAPES: { [string]: Enum.PartType } = {
	Block = Enum.PartType.Block,
	Ball = Enum.PartType.Ball,
	Cylinder = Enum.PartType.Cylinder,
}

local function place(root: BasePart, body: Vector3, piece: CreatureDressingConfig.Piece, side: number, parent: Instance)
	local size = piece.Size * body
	local offset = piece.Offset * body
	local rotation = piece.Rotation or Vector3.zero
	local part: BasePart
	if piece.Shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local p = Instance.new("Part")
		p.Shape = SHAPES[piece.Shape] or Enum.PartType.Block
		part = p
	end
	-- Roblox forward is -Z; config z is FORWARD. A mirrored copy flips x and the z / y spins.
	local pieceFrame = CFrame.new(offset.X * side, offset.Y, -offset.Z)
		* CFrame.Angles(math.rad(rotation.X), math.rad(rotation.Y) * side, math.rad(rotation.Z) * side)
	if piece.Shape == "Cylinder" then
		-- a flat disc: Size.X = diameter, Size.Y = thickness (Roblox cylinders run along their X axis)
		part.Size = Vector3.new(size.Y, size.X, size.Z)
		pieceFrame *= CFrame.Angles(0, 0, math.rad(90))
	else
		part.Size = size
	end
	part.Name = "Dressing"
	part.Color = piece.Color
	part.Material = piece.Material or Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Anchored = false
	part.CastShadow = false
	part.CFrame = root.CFrame * pieceFrame
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
	part.Parent = parent
end

-- Adds the slot's dressing to `model` (no-op for slots without one, or when switched off).
-- hasModel: the place gave it a real model (ModelSwap); slots marked OnlyWithoutModel then skip.
function CreatureDressing.apply(model: Model, typeId: string, root: BasePart, body: Vector3, hasModel: boolean?)
	if not CreatureDressingConfig.Enabled then
		return
	end
	local dressing = CreatureDressingConfig.Slots[typeId]
	if not dressing or not dressing.Enabled or (dressing.OnlyWithoutModel and hasModel) then
		return
	end
	local folder = Instance.new("Model")
	folder.Name = "Dressing"
	for _, piece in dressing.Pieces do
		place(root, body, piece, 1, folder)
		if piece.Mirror then
			place(root, body, piece, -1, folder)
		end
	end
	folder.Parent = model
	local glow = dressing.Light
	if glow then
		local light = Instance.new("PointLight")
		light.Name = "DressingLight"
		light.Color = glow.Color
		light.Range = glow.Range
		light.Brightness = glow.Brightness
		light.Shadows = false
		light.Parent = root
	end
end

return CreatureDressing
