--!strict
-- Where a blow lands, for client effects (WarriorFX, Phase 2 step 1): the point on the target's
-- bounding box facing the attacker, at its centre height. Server side, read-only, no damage logic.
-- Without an attacker (lava, hazards) it is the target's centre.

local HitPos = {}

function HitPos.of(target: Model, attacker: Model?): Vector3
	local centre, size = target:GetBoundingBox()
	local at = centre.Position
	if not attacker or attacker.Parent == nil then
		return at
	end
	local toward = attacker:GetPivot().Position - at
	local flat = Vector3.new(toward.X, 0, toward.Z)
	if flat.Magnitude < 0.01 then
		return at
	end
	-- Half the target's narrower horizontal side: on its surface, never past the attacker.
	local reach = math.min(math.min(size.X, size.Z) / 2, flat.Magnitude)
	return at + flat.Unit * reach
end

return HitPos
