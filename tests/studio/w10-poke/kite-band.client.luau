--!nocheck
--# selene: allow(global_usage) -- _G is the hand-off between separate execute_luau calls
-- QUINN, 3.12.2026: copy of archer-kite/kite.client.luau for fix/w10-poke-reach, holding 45-55 studs.
-- QUINN, 2.12.2026. Archer kite CONTROLLER (not a bot): a fixed, stated policy from
-- docs/concept/test-request-archer-kite.md (DANA v3). Run from the CLIENT window (execute_luau, "Client")
-- in a solo Play session, with the player on the Archer kit, inside a running wave 10
-- (/dbg stage start, /dbg wave 10). It starts in task.spawn and writes progress to _G.kite;
-- poll _G.kite from later calls. Stop early with _G.kite.stop = true.
--
-- Policy (DANA):
--   three-shot combo only while the boss is >= 40 studs away (flat distance);
--   charged shot (ArcherPierce) only at >= 44 studs;
--   below those, retreat until the distance is back.
-- RUN = 1 (floor): basic shots + charged shot only.
-- RUN = 2 (ceiling): also the back-jump escape when the boss is inside 20 studs, and the Net fired
--   once at the boss (expected: "net skipped:immune").
-- Retreat steering: 16 candidate directions; each must have 14 studs of clear ground at chest height
-- and floor under it at about the same height (no dais edge, no stairs, no pit). Pick the one most
-- directly away from the boss. Only the steering is ours; the policy numbers are DANA's.

local RUN = _G.KITE_RUN or 1

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("CoreRemotes")
local me = Players.LocalPlayer

local COMBO_MIN = 45 -- w10-poke run: DANA holds 45-55
local CHARGE_MIN = 45
local BAND_MAX = 55 -- w10-poke run: step back in when the boss is further than this
local ESCAPE_UNDER = 20
local CLEAR_STUDS = 14
local CHARGE_HOLD = 1.05 -- ChargeSeconds = 1

local state = {
	run = RUN,
	started = os.clock(),
	minDist = math.huge,
	shots = 0,
	charges = 0,
	escapes = 0,
	nets = 0,
	retreatTicks = 0,
	stuckTicks = 0,
	hpStart = nil,
	hpMin = nil,
	minX = math.huge,
	maxX = -math.huge,
	minZ = math.huge,
	maxZ = -math.huge,
	notes = {},
	done = false,
	stop = false,
}
_G.kite = state

local function boss(): Model?
	local folder = workspace:FindFirstChild("Creatures")
	return folder and folder:FindFirstChild("W10")
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function clearAlong(origin: Vector3, dir: Vector3): boolean
	local excl = { me.Character }
	local b = boss()
	if b then
		table.insert(excl, b)
	end
	params.FilterDescendantsInstances = excl
	-- chest-height wall check
	if workspace:Raycast(origin + Vector3.new(0, 1, 0), dir * CLEAR_STUDS, params) then
		return false
	end
	-- floor at the same height 6 and 14 studs ahead (no dais edge, stairs or pit)
	for _, ahead in { 6, CLEAR_STUDS } do
		local probe = origin + dir * ahead + Vector3.new(0, 3, 0)
		local hit = workspace:Raycast(probe, Vector3.new(0, -12, 0), params)
		if not hit or math.abs(hit.Position.Y - (origin.Y - 3)) > 1.5 then
			return false
		end
	end
	return true
end

local function retreatDir(root: Vector3, bossPos: Vector3): Vector3?
	local away = flat(root - bossPos)
	away = if away.Magnitude > 0.01 then away.Unit else Vector3.new(0, 0, 1)
	local best, bestScore = nil, -math.huge
	for i = 0, 15 do
		local angle = math.rad(i * 22.5)
		local dir = (CFrame.Angles(0, angle, 0) * CFrame.new(away)).Position
		dir = flat(dir).Unit
		local score = dir:Dot(away)
		if score > -0.2 and clearAlong(root, dir) and score > bestScore then
			best, bestScore = dir, score
		end
	end
	return best
end

local function note(text: string)
	if #state.notes < 40 then
		table.insert(state.notes, string.format("%.1fs %s", os.clock() - state.started, text))
	end
end

local function hum()
	local c = me.Character
	return c and c:FindFirstChildOfClass("Humanoid"), c and c:FindFirstChild("HumanoidRootPart")
end

local function aimAt(b: Model, root: BasePart): Vector3
	local d = b:GetPivot().Position - root.Position
	return if d.Magnitude > 0.01 then d.Unit else Vector3.new(0, 0, -1)
end

local function track(root: BasePart, b: Model?)
	local p = root.Position
	state.minX, state.maxX = math.min(state.minX, p.X), math.max(state.maxX, p.X)
	state.minZ, state.maxZ = math.min(state.minZ, p.Z), math.max(state.maxZ, p.Z)
	if b then
		local d = flat(b:GetPivot().Position - p).Magnitude
		state.minDist = math.min(state.minDist, d)
		state.lastDist = d
	end
	local h = hum()
	if h then
		state.hpStart = state.hpStart or h.Health
		state.hpMin = math.min(state.hpMin or h.Health, h.Health)
		state.hp = h.Health
	end
end

-- Stands still for `seconds` while still recording distance (the boss keeps closing).
local function hold(seconds: number, root: BasePart)
	local t0 = os.clock()
	while os.clock() - t0 < seconds do
		track(root, boss())
		task.wait(0.05)
	end
end

task.spawn(function()
	local lastPos: Vector3? = nil
	while not state.stop do
		local h, root = hum()
		local b = boss()
		if not b or not b.Parent or (b:GetAttribute("Health") or 0) <= 0 then
			state.bossDead = b == nil or (b:GetAttribute("Health") or 0) <= 0
			note("boss gone / dead")
			break
		end
		if not h or not root or h.Health <= 0 then
			note("archer down")
			state.archerDown = true
			break
		end
		track(root, b)
		local bossPos = b:GetPivot().Position
		local d = flat(bossPos - root.Position).Magnitude

		if d > BAND_MAX then
			-- outside the band: walk 6 studs toward the boss, then shoot again
			h:MoveTo(root.Position + flat(bossPos - root.Position).Unit * 6)
			state.closeTicks = (state.closeTicks or 0) + 1
			task.wait(0.3)
		elseif RUN == 2 and state.nets == 0 and d <= 39 and d >= 24 then
			h:MoveTo(root.Position)
			remotes.AttackRequest:FireServer("ArcherSpecial", aimAt(b, root), b)
			state.nets += 1
			note(string.format("net fired at %.1f", d))
			hold(0.6, root)
		elseif RUN == 2 and d < ESCAPE_UNDER then
			remotes.AttackRequest:FireServer("ArcherEscape", flat(root.Position - bossPos).Unit)
			state.escapes += 1
			note(string.format("escape at %.1f", d))
			task.wait(0.4)
		elseif d >= CHARGE_MIN and (state.charges <= state.shots / 3) then
			h:MoveTo(root.Position)
			remotes.ChargeRequest:FireServer("Start", "ArcherPierce", aimAt(b, root))
			local t0 = os.clock()
			while os.clock() - t0 < CHARGE_HOLD do
				remotes.ChargeRequest:FireServer("Aim", aimAt(b, root))
				track(root, b)
				task.wait(0.1)
			end
			remotes.ChargeRequest:FireServer("Release", aimAt(b, root))
			state.charges += 1
			hold(0.65, root) -- active + recovery
		elseif d >= COMBO_MIN then
			h:MoveTo(root.Position)
			for _ = 1, 3 do
				remotes.AttackRequest:FireServer("ArcherShot1", aimAt(b, root))
				state.shots += 1
				hold(0.42, root)
			end
		else
			local dir = retreatDir(root.Position, bossPos)
			state.retreatTicks += 1
			if dir then
				h:MoveTo(root.Position + dir * 12)
			else
				state.stuckTicks += 1
				if state.stuckTicks % 10 == 1 then
					note(
						string.format(
							"no clear retreat at %.1f studs, pos %.0f,%.0f",
							d,
							root.Position.X,
							root.Position.Z
						)
					)
				end
				-- circle: perpendicular to the boss
				local away = flat(root.Position - bossPos).Unit
				h:MoveTo(root.Position + Vector3.new(-away.Z, 0, away.X) * 10)
			end
			if lastPos and (root.Position - lastPos).Magnitude < 0.2 then
				state.blockedTicks = (state.blockedTicks or 0) + 1
			end
			lastPos = root.Position
			task.wait(0.15)
		end
	end
	state.endedAt = os.clock() - state.started
	state.done = true
end)

return "kite controller started, run " .. RUN
