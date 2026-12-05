--!strict
-- The polish pass's graphics tier for this device (PolishConfig.Quality). Re-read every few
-- seconds, so changing the quality slider takes effect without a rejoin.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PolishConfig = require(ReplicatedStorage.Shared.Config.PolishConfig)
local UiKit = require(script.Parent.UiKit)

local Q = PolishConfig.Quality

local PolishQuality = {}

local cached = false
local cachedAt = -math.huge

local function read(): boolean
	local level = if UiKit.isTouch() then Q.AutomaticPhone else Q.Automatic
	pcall(function()
		local saved = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		if type(saved) == "number" and saved > 0 then
			level = saved
		end
	end)
	return level <= Q.LowMax
end

-- True on a low graphics setting: the extras (glow, sway, sparkle, other heroes' outlines) stay off.
function PolishQuality.low(): boolean
	local now = os.clock()
	if now - cachedAt > 3 then
		cachedAt = now
		cached = read()
	end
	return cached
end

-- Studio before/after captures: ReplicatedStorage attribute Polish_Off = true turns the whole
-- polish pass off on every client (glow, outlines, sway, glints); clearing it turns it back on.
function PolishQuality.off(): boolean
	return ReplicatedStorage:GetAttribute("Polish_Off") == true
end

-- The outline look being compared: ReplicatedStorage attribute Polish_OutlineStyle ("ZoneInk",
-- "Ink" or "Off") overrides PolishConfig.Outline.Style while set.
function PolishQuality.outlineStyle(): string
	local override = ReplicatedStorage:GetAttribute("Polish_OutlineStyle")
	if override == "ZoneInk" or override == "Ink" or override == "Off" then
		return override
	end
	return PolishConfig.Outline.Style
end

-- Touch device (phone / tablet).
function PolishQuality.phone(): boolean
	return UiKit.isTouch()
end

return PolishQuality
