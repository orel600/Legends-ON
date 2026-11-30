--!strict
-- Builds WildLooksConfig pieces: plain low-poly parts welded to a host part. Every piece is
-- massless, non-colliding and not queryable, so hit boxes, pathing and physics never change.
-- Used for forest creature skins (WildService) and bounty gear (WildGearService).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WildLooksConfig = require(ReplicatedStorage.Shared.Config.WildLooksConfig)

local WildLooks = {}

local function makePart(piece: WildLooksConfig.Piece): BasePart
	local p: BasePart
	if piece.Shape == "Wedge" then
		p = Instance.new("WedgePart")
	else
		local block = Instance.new("Part")
		if piece.Shape == "Ball" then
			block.Shape = Enum.PartType.Ball
		elseif piece.Shape == "Cylinder" then
			block.Shape = Enum.PartType.Cylinder
		end
		p = block
	end
	p.Size = if piece.Shape == "Ball" then Vector3.one * piece.Size.X else piece.Size
	p.Color = piece.Color
	p.Material = if piece.Glow then Enum.Material.Neon else (piece.Material or Enum.Material.SmoothPlastic)
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Anchored = false
	if piece.Glow then
		p.CastShadow = false
	end
	return p
end

-- Welds `pieces` onto `host`, parented under `parent`. Returns the parts made.
function WildLooks.attach(
	host: BasePart,
	pieces: { WildLooksConfig.Piece },
	parent: Instance,
	name: string
): { BasePart }
	local made = {}
	for i, piece in pieces do
		local p = makePart(piece)
		p.Name = `{name}{i}`
		local a = piece.Angles or Vector3.zero
		local offset = CFrame.new(piece.At) * CFrame.Angles(math.rad(a.X), math.rad(a.Y), math.rad(a.Z))
		if piece.Shape == "Cylinder" then
			offset *= CFrame.Angles(0, 0, math.rad(90)) -- Roblox cylinders run along X: stand them up
		end
		p.CFrame = host.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = host
		weld.Part1 = p
		weld.Parent = p
		p.Parent = parent
		table.insert(made, p)
	end
	return made
end

return WildLooks
