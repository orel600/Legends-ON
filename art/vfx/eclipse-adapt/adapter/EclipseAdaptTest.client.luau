--!nocheck
-- EclipseAdaptTest (test driver, StarterPlayerScripts; ours, not part of the vfx-designer package).
-- Listens to the kit's own film cue (tools/cast.luau sets CrimsonKit "Cue" = "<MOVE>:<clock>"):
--   cue "V" (take A, the kit's own Eclipse V): measures where and when its impact lands, without touching the kit:
--          the lowest "Eclipse" anchor the impact makes (the tower holder, Eclipse.luau:437, sits exactly at `ground`)
--          -> workspace attributes EA_Ground, EA_A_HitDelay
--   cue "B" (take B, the adapter): the same contact time from the cue as KitEclipse (T.hit = 2.35), at EA_Ground,
--          through EclipseImpactAdapter. When the kit's screen layer is on for the caster (Screen.on, the same gate
--          KitEclipse uses), the screen state the Eclipse benchmark has at contact is reproduced with the kit's own
--          calls at the kit's own times: Eclipse.sky(8) at 0 (KitEclipse.luau:141), Eclipse.dim(0.5, 1.9, 2.6) at 1.45
--          (KitEclipse.luau:158). Nothing else of the move (sun, moon, fall, victim) is played.
local RS = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local kit = RS:WaitForChild("CrimsonKit")
local Eclipse = require(kit:WaitForChild("Eclipse"))
local Screen = require(kit:WaitForChild("Screen"))
local Fx = require(kit:WaitForChild("Fx"))
local Adapter = require(RS:WaitForChild("EclipseAdapt"):WaitForChild("EclipseImpactAdapter"))

local HIT = 2.35   -- KitEclipse.luau:25

local function caster()
	return CollectionService:GetTagged("CrimsonCaster")[1]
end

local function watchA(t0: number)
	local folder = Fx.folder()
	local best, bestAt = nil, nil
	local conn = folder.ChildAdded:Connect(function(p)
		local age = os.clock() - t0
		if p:IsA("BasePart") and p.Name == "Eclipse" and age > 2.2 and age < 2.55 then
			if best == nil or p.Position.Y < best.Y then
				best = p.Position
			end
			bestAt = bestAt or age
		end
	end)
	task.delay(3, function()
		conn:Disconnect()
		if best then
			workspace:SetAttribute("EA_Ground", best)
			workspace:SetAttribute("EA_A_HitDelay", math.floor(bestAt * 1000 + 0.5) / 1000)
		end
	end)
end

local function playB(t0: number)
	local ground = workspace:GetAttribute("EA_Ground")
	if typeof(ground) ~= "Vector3" then
		warn("[EclipseAdaptTest] no EA_Ground yet: film take A first")
		return
	end
	local c = caster()
	local screen = Screen.on(c, false)
	workspace:SetAttribute("EA_B_Screen", screen)
	local done = { sky = false, dim = false, hit = false }
	Adapter.clock(function(t)   -- Body.play's clock (PreSimulation, clamped dt), from the cue like KitEclipse's beats
		if screen and not done.sky then
			done.sky = true
			task.spawn(Eclipse.sky, 8)
		end
		if screen and not done.dim and t >= 1.45 then
			done.dim = true
			task.spawn(Eclipse.dim, 0.5, 1.9, 2.6)
		end
		if not done.hit and t >= HIT then
			done.hit = true
			workspace:SetAttribute("EA_B_HitDelay", math.floor(t * 1000 + 0.5) / 1000)
			task.spawn(Adapter.land, kit, ground, screen)
			return true
		end
	end)
end

kit:GetAttributeChangedSignal("Cue"):Connect(function()
	local cue = kit:GetAttribute("Cue")
	local move = if typeof(cue) == "string" then string.match(cue, "^(%a)") else nil
	local t0 = os.clock()
	if move == "V" then
		watchA(t0)
	elseif move == "B" then
		playB(t0)
	end
end)
