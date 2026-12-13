--!nocheck
-- EclipseImpactAdapter (test adapter, 2026-12-13; ours, not part of the vfx-designer package).
-- Plays the Eclipse V's contact, its two native aftershocks and its cooling, UNMODIFIED, at any landing point.
-- It only calls the kit's own Eclipse.impact / Eclipse.aftershock / Eclipse.cool (and, when the screen layer is on,
-- the kit's own Eclipse.inkFrames / Screen.shake / Screen.fov) with the numbers KitEclipse.V passes them
-- (KitEclipse.luau:24-26 and 177-196). No damage, no hit-stop, no targeting, no victim reaction: the caller gives
-- the landing point.

local Adapter = {}

Adapter.SUN_R = 5.2                 -- KitEclipse.luau:26 (the radius KitEclipse.V gives Eclipse.impact)
Adapter.AFTER = { 0.27, 0.57 }      -- KitEclipse T.after - T.hit = 2.62 - 2.35, 2.92 - 2.35 (KitEclipse.luau:24-25)
Adapter.COOL_LIFE = 3.4             -- KitEclipse.luau:194

-- land(kit, pos, screen)
--   kit:    the built kit folder (ReplicatedStorage.CrimsonKit) holding the unmodified Eclipse, Screen and Fx modules
--   pos:    the landing point on the ground (what KitEclipse calls `ground`)
--   screen: true = also fire the kit's screen calls at contact and at each aftershock, exactly as KitEclipse.V does
--           under Screen.on (ink frames 3, shake 1.2 / 0.45 / 0.35, FOV +8)
-- Clocked exactly like Body.play (Body.luau:208-243, 308): RunService.PreSimulation, the move clock advanced by dt
-- clamped to [1/240, 1/20], each beat fired once in its own thread. (Take 1 used Fx.run = RenderStepped: the screen
-- calls then landed one render phase earlier and inkFrames held 4 B/W frames instead of 3; reverted.)
local RunService = game:GetService("RunService")
function Adapter.clock(fn)   -- fn(t) every PreSimulation step until it returns true
	local t = 0
	local conn
	conn = RunService.PreSimulation:Connect(function(dt)
		t += math.clamp(dt, 1 / 240, 1 / 20)
		local ok, finished = pcall(fn, t)
		if not ok then warn("[EclipseImpactAdapter] " .. tostring(finished)) end
		if not ok or finished then conn:Disconnect() end
	end)
end
function Adapter.land(kit, pos: Vector3, screen: boolean?)
	local Eclipse = require(kit.Eclipse)
	local Screen = require(kit.Screen)
	local rng = Random.new()
	local R = Adapter.SUN_R
	-- contact (KitEclipse.luau:180, 183-185)
	Eclipse.impact(pos, R)
	if screen then
		Eclipse.inkFrames(3)
		Screen.shake(1.2)
		Screen.fov(8, 0.03, 0.6)
	end
	local fired = { false, false }
	Adapter.clock(function(t)
		if not fired[1] and t >= Adapter.AFTER[1] then
			fired[1] = true
			task.spawn(function()   -- KitEclipse.luau:188-191
				Eclipse.aftershock(pos + Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)), R * 0.8, "burst")
				if screen then Screen.shake(0.45) end
			end)
		end
		if not fired[2] and t >= Adapter.AFTER[2] then
			fired[2] = true
			task.spawn(function()   -- KitEclipse.luau:192-196
				Eclipse.aftershock(pos, R * 0.7, "pillar")
				Eclipse.cool(pos, R * 0.8, Adapter.COOL_LIFE)
				if screen then Screen.shake(0.35) end
			end)
			return true
		end
	end)
end

return Adapter
