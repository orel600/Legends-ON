--!strict
-- Town day/night clock: one shared formula so the server (sky, drawbridge) and every client
-- (lamps, windows, music) agree without any remote. Input: workspace:GetServerTimeNow().
-- Numbers in TownConfig.DayNight.

local RunService = game:GetService("RunService")

local PromoConfig = require(script.Parent.Config.PromoConfig)
local TownConfig = require(script.Parent.Config.TownConfig)

local DayNight = TownConfig.DayNight

local TownClock = {}

-- Lighting.ClockTime (0..24) for a server time. Day runs DayStart -> DayEnd over DayShare of the cycle,
-- night runs DayEnd -> DayStart (+24) over the rest.
function TownClock.clockTime(serverTime: number): number
	if RunService:IsStudio() and workspace:FindFirstChild(PromoConfig.HeroName) then
		return PromoConfig.ClockTime -- promo filming (Studio only): golden hour, bridge down
	end
	local phase = (serverTime % DayNight.CycleSeconds) / DayNight.CycleSeconds
	local dayHours = DayNight.DayEnd - DayNight.DayStart
	local clock
	if phase < DayNight.DayShare then
		clock = DayNight.DayStart + dayHours * (phase / DayNight.DayShare)
	else
		local nightPhase = (phase - DayNight.DayShare) / (1 - DayNight.DayShare)
		clock = DayNight.DayEnd + (24 - dayHours) * nightPhase
	end
	return clock % 24
end

-- True at night (drawbridge up, lamps full). Takes a ClockTime, e.g. Lighting.ClockTime.
function TownClock.isNight(clockTime: number): boolean
	return clockTime >= DayNight.NightFrom or clockTime < DayNight.NightTo
end

-- 0 at full day, 1 at full night, with a one-hour blend at dusk and dawn (for lamps / windows).
function TownClock.nightAmount(clockTime: number): number
	local dusk = math.clamp(clockTime - (DayNight.NightFrom - 1), 0, 1)
	local dawn = math.clamp((DayNight.NightTo + 1) - clockTime, 0, 1)
	if clockTime >= 12 then
		return dusk
	end
	return dawn
end

return TownClock
