--!strict
-- One soft round shadow on the ground (Nir 5.12: "everything as professional as possible"): a flat
-- invisible part with a soft-edged circle image on its top face, tinted black. Replaces the two hard
-- discs (core + rim) that showed a ring edge up close. Used by GroundShadows and HeroShadow.
-- Numbers: GroundShadowConfig.Soft.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GroundShadowConfig = require(ReplicatedStorage.Shared.Config.GroundShadowConfig)

local Cfg = GroundShadowConfig.Soft

export type Blob = { part: Part, decal: Decal }

local SoftShadow = {}

local HIDDEN = CFrame.new(0, -10000, 0)

function SoftShadow.new(parent: Instance): Blob
	local part = Instance.new("Part")
	part.Name = "SoftShadow"
	part.Size = Vector3.new(1, 0.05, 1)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = HIDDEN
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Top
	decal.Texture = Cfg.Texture
	decal.Color3 = Color3.new(0, 0, 0)
	decal.Transparency = 1
	decal.Parent = part
	part.Parent = parent
	return { part = part, decal = decal }
end

-- Lay the shadow flat on the ground at `ground` (facing `normal`). `size` is the old hard core's
-- diameter: the soft image is drawn Scale times wider, since its edge fades to nothing. `strength`
-- 0..1 (1 = Cfg.Transparency, the darkest).
function SoftShadow.place(blob: Blob, ground: Vector3, normal: Vector3, size: number, strength: number)
	local at = ground + normal * Cfg.Lift
	local right = normal:Cross(Vector3.zAxis)
	if right.Magnitude < 0.01 then
		right = Vector3.xAxis
	end
	local d = size * Cfg.Scale
	blob.part.Size = Vector3.new(d, 0.05, d)
	blob.part.CFrame = CFrame.fromMatrix(at, right.Unit, normal)
	blob.decal.Transparency = 1 - (1 - Cfg.Transparency) * math.clamp(strength, 0, 1)
end

function SoftShadow.hide(blob: Blob)
	blob.decal.Transparency = 1
	blob.part.CFrame = HIDDEN
end

return SoftShadow
