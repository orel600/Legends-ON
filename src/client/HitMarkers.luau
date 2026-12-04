--!strict
-- Who may get a hit flash Highlight right now (CombatFeedback's generic HitFlash, WarriorFX's
-- WarriorHitFlash). A model showing a state or a tell keeps that look: a flash would be a second
-- Highlight over it (DANA tuning-v1-3). A NightFill Highlight is flashed THROUGH (recoloured, then
-- restored) instead of stacking another one.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)

local HitMarkers = {}

local MARKER_STATUSES = { "Frozen", "Marked", "WeakPoint", "GuardBroken", "StaggerConvert", "Staggered" }
local MARKER_STATES = { Frozen = true, Stunned = true, KnockedDown = true }

local telling: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- windup tells (os.clock end)

-- A windup tell runs on `model` until os.clock() reaches `untilClock`.
function HitMarkers.tell(model: Model, untilClock: number)
	telling[model] = untilClock
end

-- The tell has ended (only if it is still the one that ends at `untilClock`).
function HitMarkers.untell(model: Model, untilClock: number)
	if telling[model] == untilClock then
		telling[model] = nil
	end
end

-- True when a status marker, a tell or a marked state shows on `model`: no flash there.
function HitMarkers.covered(model: Model): boolean
	local tellEnd = telling[model]
	if tellEnd and os.clock() < tellEnd then
		return true
	end
	local now = workspace:GetServerTimeNow()
	for _, status in MARKER_STATUSES do
		local untilTime = model:GetAttribute(`{status}Until`)
		if type(untilTime) == "number" and untilTime > now then
			return true
		end
	end
	local state = model:GetAttribute(CombatConfig.ActionStateAttribute)
	return type(state) == "string" and MARKER_STATES[state] == true
end

-- With a NightFill Highlight on `model`, recolour it for `seconds` and return true (also when it is
-- already flashing); false = no fill, the caller makes its own Highlight.
function HitMarkers.flashThroughFill(model: Model, color: Color3, fillTransparency: number, seconds: number): boolean
	local fill = model:FindFirstChild("NightFill", true)
	if not fill or not fill:IsA("Highlight") then
		return false
	end
	if fill:GetAttribute("Flashing") then
		return true
	end
	local restoreColor, restoreFill = fill.FillColor, fill.FillTransparency
	fill:SetAttribute("Flashing", true)
	fill.FillColor = color
	fill.FillTransparency = fillTransparency
	task.delay(seconds, function()
		if fill.Parent then
			fill.FillColor = restoreColor
			fill.FillTransparency = restoreFill
			fill:SetAttribute("Flashing", nil)
		end
	end)
	return true
end

return HitMarkers
