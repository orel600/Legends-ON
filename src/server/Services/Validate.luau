--!strict
-- Small argument checks for remote handlers. Every value from a client is untrusted.
-- Each check returns true only for a clean value of the expected shape.

local Validate = {}

function Validate.isBoolean(value: unknown): boolean
	return type(value) == "boolean"
end

-- Finite number in [min, max]. Rejects NaN and infinity.
function Validate.isNumber(value: unknown, min: number, max: number): boolean
	if type(value) ~= "number" then
		return false
	end
	if value ~= value or value == math.huge or value == -math.huge then
		return false
	end
	return value >= min and value <= max
end

function Validate.isInteger(value: unknown, min: number, max: number): boolean
	return Validate.isNumber(value, min, max) and math.floor(value :: number) == value
end

function Validate.isString(value: unknown, maxLength: number): boolean
	return type(value) == "string" and utf8.len(value) ~= nil and #value <= maxLength
end

-- String that must be one of the allowed options (e.g. an item id from a data module).
function Validate.isOneOf(value: unknown, options: { [string]: any }): boolean
	return type(value) == "string" and options[value] ~= nil
end

function Validate.isVector3(value: unknown, maxMagnitude: number): boolean
	if typeof(value) ~= "Vector3" then
		return false
	end
	local v = value :: Vector3
	return Validate.isNumber(v.X, -maxMagnitude, maxMagnitude)
		and Validate.isNumber(v.Y, -maxMagnitude, maxMagnitude)
		and Validate.isNumber(v.Z, -maxMagnitude, maxMagnitude)
end

return Validate
