--!nocheck
--# selene: allow(global_usage) -- _G is the hand-off between separate execute_luau calls
-- QUINN, 2.12.2026. Doorway kite probe (MAX's request after DANA's finding f379612:
-- CreatureService.selectTarget only accepts players inside ArenaService.isInRoom).
-- Run from the CLIENT window (execute_luau, "Client") in a solo Play session, Archer kit, right after
-- "/dbg stage start 1" + "/dbg wave N". Set _G.DOOR first:
--   _G.DOOR = { wave = 5, x = 1000, edgeZ = -100, out = 8 }  -- room 2 south edge (wave 5)
-- The archer walks to (x, edgeZ + out), i.e. `out` studs past the room's edge into the corridor,
-- and stands there. Each tick: nearest living creature; basic shot (ArcherShot1) at <= 58 studs,
-- charged shot (ArcherPierce) at 58-88, otherwise wait. Never moves again.
-- Records: clear time (from the wave start), HP start/min, per-creature closest distance, and a
-- position log every 2 s. Poll _G.door from later calls; stop early with _G.door.stop = true.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local cfg = _G.DOOR or { wave = 5, x = 1000, edgeZ = -100, out = 8 }
local remotes = ReplicatedStorage:WaitForChild("CoreRemotes")
local me = Players.LocalPlayer

local state = {
	cfg = string.format(
		"wave %d, stand at z %.0f (%d past edge %.0f)",
		cfg.wave,
		cfg.edgeZ + cfg.out,
		cfg.out,
		cfg.edgeZ
	),
	shots = 0,
	charges = 0,
	closest = {},
	log = {},
	stop = false,
	done = false,
}
_G.door = state

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function living(): { Model }
	local out = {}
	local folder = workspace:FindFirstChild("Creatures")
	if folder then
		for _, m in folder:GetChildren() do
			if m:IsA("Model") and (m:GetAttribute("Health") or 1) > 0 then
				table.insert(out, m)
			end
		end
	end
	return out
end

local function parts()
	local c = me.Character
	return c and c:FindFirstChildOfClass("Humanoid"), c and c:FindFirstChild("HumanoidRootPart")
end

task.spawn(function()
	-- wait for the wave to start
	local t0 = os.clock()
	while
		not (
			ReplicatedStorage:GetAttribute("Stage_State") == "Wave"
			and ReplicatedStorage:GetAttribute("Stage_Wave") == cfg.wave
		)
	do
		if os.clock() - t0 > 60 or state.stop then
			state.note = "wave never started"
			state.done = true
			return
		end
		task.wait(0.1)
	end
	local start = os.clock()
	state.waveStartedAfter = start - t0

	local h, root = parts()
	local spot = Vector3.new(cfg.x, root.Position.Y, cfg.edgeZ + cfg.out)
	h:MoveTo(spot)
	h.MoveToFinished:Wait()
	state.reachedSpotAt = os.clock() - start
	state.spot = string.format("%.1f, %.1f", root.Position.X, root.Position.Z)
	state.hpStart = h.Health
	state.hpMin = h.Health

	local nextLog = 0
	while not state.stop do
		h, root = parts()
		if not h or not root or h.Health <= 0 then
			state.archerDown = os.clock() - start
			break
		end
		state.hpMin = math.min(state.hpMin, h.Health)
		state.hp = h.Health
		local list = living()
		if #list == 0 then
			state.clearedAt = os.clock() - start
			break
		end
		local now = os.clock() - start
		local nearest, nd = nil, math.huge
		local line = {}
		for _, m in list do
			local p = m:GetPivot().Position
			local d = flat(p - root.Position).Magnitude
			local key = m.Name .. "#" .. tostring(m:GetDebugId(0))
			state.closest[key] = math.min(state.closest[key] or math.huge, d)
			if d < nd then
				nearest, nd = m, d
			end
			table.insert(line, string.format("%s d%.0f z%.0f hp%s", m.Name, d, p.Z, tostring(m:GetAttribute("Health"))))
		end
		if now >= nextLog and #state.log < 120 then
			table.insert(state.log, string.format("%.0fs me%.0f | %s", now, h.Health, table.concat(line, "; ")))
			nextLog = now + 2
		end
		local aim = (nearest:GetPivot().Position - root.Position).Unit
		if nd <= 58 then
			remotes.AttackRequest:FireServer("ArcherShot1", aim, nearest)
			state.shots += 1
			task.wait(0.5)
		elseif nd <= 88 then
			remotes.ChargeRequest:FireServer("Start", "ArcherPierce", aim)
			local c0 = os.clock()
			while os.clock() - c0 < 1.05 do
				remotes.ChargeRequest:FireServer("Aim", (nearest:GetPivot().Position - root.Position).Unit)
				task.wait(0.1)
			end
			remotes.ChargeRequest:FireServer("Release", (nearest:GetPivot().Position - root.Position).Unit)
			state.charges += 1
			task.wait(0.65)
		else
			task.wait(0.3)
		end
		if now > 180 then
			state.note = "gave up at 180 s"
			break
		end
	end
	state.endedAt = os.clock() - start
	state.done = true
end)

return "doorway probe started: " .. state.cfg
