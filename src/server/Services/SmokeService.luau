--!strict
-- The assassin's smoke changes CREATURE target selection on the server (assassin-kit-v1):
--   Vanish: the caster is removed from valid creature targets for the duration ("Untargetable").
--   Blind : every creature inside the cloud drops its target and may only re-pick targets outside
--           the cloud while it lasts.
-- It never makes anyone invisible to players and never blocks damage already in flight.

local CombatLog = require(script.Parent.CombatLog)
local Remotes = require(script.Parent.Remotes)
local StatusService = require(script.Parent.StatusService)

type Cloud = { point: Vector3, radius: number, expires: number }

local SmokeService = {}

local clouds: { Cloud } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function prune()
	local t = now()
	for i = #clouds, 1, -1 do
		if clouds[i].expires <= t then
			table.remove(clouds, i)
		end
	end
end

function SmokeService.cast(caster: Model, mode: string, point: Vector3, radius: number, seconds: number)
	Remotes.fireAll("CombatEvent", "AreaMarker", {
		position = point,
		radius = radius,
		duration = seconds,
		color = Color3.fromRGB(90, 90, 100),
		fx = "Smoke", -- open world: the client draws a smoke bomb instead of the disc
		caster = caster,
	})
	if mode == "Blind" then
		table.insert(clouds, { point = point, radius = radius, expires = now() + seconds })
		CombatLog.line(caster, nil, "AssassinSmoke", 0, `smoke: blind {seconds}s`)
	else
		StatusService.apply(caster, "Untargetable", seconds)
		CombatLog.line(caster, nil, "AssassinSmoke", 0, `smoke: vanish {seconds}s`)
	end
end

-- Is `position` inside a live Blind cloud?
function SmokeService.inBlindCloud(position: Vector3): boolean
	prune()
	for _, cloud in clouds do
		local offset = position - cloud.point
		if Vector3.new(offset.X, 0, offset.Z).Magnitude <= cloud.radius then
			return true
		end
	end
	return false
end

-- May a creature at `creaturePosition` pick `target` (at `targetPosition`) right now?
function SmokeService.canTarget(target: Model, creaturePosition: Vector3, targetPosition: Vector3): boolean
	if StatusService.has(target, "Untargetable") then
		return false
	end
	if SmokeService.inBlindCloud(creaturePosition) and SmokeService.inBlindCloud(targetPosition) then
		return false
	end
	return true
end

return SmokeService
