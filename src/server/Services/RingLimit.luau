--!strict
-- THE CLOSING RING, as a limit on where anything may stand (DANA stage23-balance-notes; QUINN's
-- stage 3 runs 2.12). HazardService publishes the live ring - centre and radius - as attributes
-- (HazardConfig.Ring*Attribute), and this module is the one place that reads them, because the
-- services that have to respect the ring cannot require HazardService: it requires WaveDirector,
-- which requires CreatureService. Attributes are the house pattern for exactly this (Stage_*).
--
-- Nothing here damages, moves or draws anything. It answers two questions: where may this goal be,
-- and is this spot out of bounds.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HazardConfig = require(ReplicatedStorage.Shared.Config.HazardConfig)

local RingLimit = {}

-- The live ring as centre and the radius creatures must stay inside (the ring itself, less the
-- margin), or nil when no ring is up - which is every room but the last.
function RingLimit.current(): (Vector3?, number)
	local centre = ReplicatedStorage:GetAttribute(HazardConfig.RingCentreAttribute)
	local radius = ReplicatedStorage:GetAttribute(HazardConfig.RingRadiusAttribute)
	if typeof(centre) ~= "Vector3" or type(radius) ~= "number" then
		return nil, 0
	end
	return centre, math.max(radius - HazardConfig.RingCreatureMargin, 1)
end

-- `goal` if it is inside the ring, else the nearest point that is (same height). With no ring up,
-- the goal is returned untouched.
function RingLimit.clamp(goal: Vector3): Vector3
	local centre, limit = RingLimit.current()
	if not centre then
		return goal
	end
	local offset = Vector3.new(goal.X - centre.X, 0, goal.Z - centre.Z)
	if offset.Magnitude <= limit then
		return goal
	end
	local pulled = centre + offset.Unit * limit
	return Vector3.new(pulled.X, goal.Y, pulled.Z)
end

-- How far something may travel from `from` along `direction` before it leaves the ring, or
-- math.huge when no ring is up. This is the ray / circle intersection, and it is what lets a leap
-- or a charge be SHORTENED to fit the ring instead of being refused: QUINN measured W27 using
-- neither across a whole 257 s wave, because a 28-stud charge cannot fit inside a 24-stud limit in
-- any direction, so a yes/no test said no every time. 0 means it is already outside (or tangent):
-- no travel at all keeps it inside.
function RingLimit.maxTravel(from: Vector3, direction: Vector3): number
	local centre, limit = RingLimit.current()
	if not centre then
		return math.huge
	end
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.01 then
		return 0
	end
	local unit = flat.Unit
	local offset = Vector3.new(from.X - centre.X, 0, from.Z - centre.Z)
	local along = offset:Dot(unit)
	local outside = offset:Dot(offset) - limit * limit
	local root = along * along - outside
	if root <= 0 then
		return 0
	end
	return math.max(-along + math.sqrt(root), 0)
end

-- True when `position` is outside the ring (false when no ring is up, so callers read as "allowed").
function RingLimit.outside(position: Vector3): boolean
	local centre, limit = RingLimit.current()
	if not centre then
		return false
	end
	return Vector3.new(position.X - centre.X, 0, position.Z - centre.Z).Magnitude > limit
end

return RingLimit
