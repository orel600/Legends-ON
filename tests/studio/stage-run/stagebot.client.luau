--!nocheck
--# selene: allow(global_usage) -- _G is the hand-off between separate execute_luau calls
-- QUINN, 2.12.2026 (4.12: cover detour, carry). Stage run bot: plays waves like a simple player and measures them.
-- Run from the CLIENT window (execute_luau, "Client") of a Studio test session, after the kit is set
-- and BEFORE "/dbg stage start N" (or "/dbg wave N"). Optional config first:
--   _G.SB = { basic = "WarriorCombo1", reach = 7, keep = 0, dodge = true, lastWave = 20 }
--   reach = attack distance (melee ~7, archer ~45); keep = for a ranged kite, stay at least this far.
--   Honest Stage 1 run (4.12): { basic = "WarriorCombo1", reach = 7, lastWave = 10, charge = "WarriorCharge",
--   chargeHold = 0.9, armored = { W6 = true, W15 = true }, guarded = { W9 = 2 }, guard = true }
--   (Tank: basic "TankCombo1", reach 6, charge "TankEarthBreaker", chargeHold 1.3), then walk onto the pad.
--   maxLosses = N: stop after N lost runs (the game retries from its milestone wave; the bot keeps playing).
-- Each 0.1 s while Stage_State == "Wave": dodge any live hazard circle under me (AreaMarker events),
-- stay inside the closing ring (HazardRing parts), else walk to the nearest living creature and fire
-- the kit's Basic attack (the server picks the combo step) when Idle and within reach.
-- Records per wave: seconds, damage taken, lowest HP, deaths/downs, hazard circles seen / hits on me,
-- stuck events (wanted to move, moved < 1 stud in 2 s) with position. Poll _G.sb; stop with _G.sb.stop = true.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local cfg = _G.SB or {}
local BASIC = cfg.basic or "WarriorCombo1"
local REACH = cfg.reach or 7
local KEEP = cfg.keep or 0
local DODGE = cfg.dodge ~= false
local LAST = cfg.lastWave or 20
-- charged hit for armoured creatures (W15's armour only breaks on a charged hit)
local CHARGE = cfg.charge -- e.g. "WarriorCharge"; nil = never charge
local CHARGE_HOLD = cfg.chargeHold or 0.9
local ARMORED = cfg.armored or { W15 = true }
-- guarded creatures (front guard that a charged hit breaks for N s, e.g. W9 = 2): charge, then swing
-- while the guard is down, charge again once it is back up
local GUARDED = cfg.guarded or {}
local lastGuardBreak = {} -- [model] = os.clock() of my last charged hit on it
-- cfg.guard = true: block a nearby creature's wind-up with my own guard (GuardRequest Start/Stop)
local GUARD = cfg.guard == true
local GUARD_RANGE = cfg.guardRange or 9

local remotes = ReplicatedStorage:WaitForChild("CoreRemotes")
local me = Players.LocalPlayer

-- cfg.carry = an earlier run's waves table (restart the bot mid-run without losing the numbers)
local sb = { waves = cfg.carry or {}, stop = false, done = false, log = {} }
_G.sb = sb

local circles = {} -- { pos, radius, endsAt }
local conn = remotes.CombatEvent.OnClientEvent:Connect(function(kind, payload)
	if kind == "AreaMarker" and type(payload) == "table" and payload.position then
		table.insert(circles, {
			pos = payload.position,
			radius = payload.radius or 5,
			endsAt = os.clock() + (payload.duration or 1.5),
		})
		local w = sb.waves[ReplicatedStorage:GetAttribute("Stage_Wave") or 0]
		if w then
			w.circles += 1
		end
	end
end)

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

local function waveRec(n: number)
	local w = sb.waves[n]
	-- a closed record met again in Wave state = a retry after a loss: archive it, measure the retry fresh
	if w and w.seconds then
		sb.retried = sb.retried or {}
		table.insert(sb.retried, { wave = n, rec = w })
		w = nil
	end
	if not w then
		w = {
			start = os.clock(),
			room = ReplicatedStorage:GetAttribute("Stage_Room"),
			dmg = 0,
			minHp = math.huge,
			downs = 0,
			circles = 0,
			hazardHits = 0,
			stuck = {},
			attacks = 0,
		}
		sb.waves[n] = w
	end
	return w
end

-- damage taken, per wave; a drop that lands right when a circle under me resolves counts as a hazard hit
local lastHp
local function hookHealth(h: Humanoid)
	lastHp = h.Health
	h.HealthChanged:Connect(function(hp)
		local n = ReplicatedStorage:GetAttribute("Stage_Wave") or 0
		local w = sb.waves[n]
		if w and lastHp and hp < lastHp then
			w.dmg += lastHp - hp
			local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
			if root then
				for _, c in circles do
					if
						math.abs(os.clock() - c.endsAt) < 0.35
						and flat(root.Position - c.pos).Magnitude <= c.radius + 1
					then
						w.hazardHits += 1
						break
					end
				end
				local ring = workspace:FindFirstChild("HazardRing")
				if ring and #ring:GetChildren() > 0 and sb.ringOutside then
					w.ringHurt = (w.ringHurt or 0) + (lastHp - hp)
				end
			end
		end
		if w then
			w.minHp = math.min(w.minHp, hp)
			if hp <= 0 then
				w.downs += 1
			end
		end
		lastHp = hp
	end)
end

task.spawn(function()
	local hookedChar
	local lastPos, lastMoveCheck = nil, os.clock()
	local wantMove = false
	local detourUntil, detourGoal, detourSide = 0, nil, 1
	while not sb.stop do
		local c = me.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if c and h and c ~= hookedChar then
			hookedChar = c
			hookHealth(h)
		end
		local state = ReplicatedStorage:GetAttribute("Stage_State")
		local n = ReplicatedStorage:GetAttribute("Stage_Wave") or 0
		if state == "Wave" and root and h and h.Health > 0 then
			sb.inLost = false
			local w = waveRec(n)
			-- previous wave closes when a new one starts
			for k, other in sb.waves do
				if k ~= n and not other.seconds then
					other.seconds = w.start - other.start
				end
			end
			local pos = root.Position
			local goal: Vector3? = nil
			-- 1) dodge a live circle under me
			local now = os.clock()
			for i = #circles, 1, -1 do
				if circles[i].endsAt < now - 0.5 then
					table.remove(circles, i)
				end
			end
			if DODGE then
				for _, ci in circles do
					local d = flat(pos - ci.pos)
					if ci.endsAt > now and d.Magnitude <= ci.radius + 1.5 then
						local away = if d.Magnitude > 0.1 then d.Unit else Vector3.new(1, 0, 0)
						goal = ci.pos + away * (ci.radius + 4)
						break
					end
				end
			end
			-- 2) stay inside the ring (centre = average of the ring pieces)
			sb.ringOutside = false
			local ring = workspace:FindFirstChild("HazardRing")
			if not goal and ring and #ring:GetChildren() > 0 then
				local sum, cnt, rad = Vector3.zero, 0, 0
				for _, p in ring:GetChildren() do
					if p:IsA("BasePart") then
						sum += p.Position
						cnt += 1
					end
				end
				local centre = sum / cnt
				for _, p in ring:GetChildren() do
					if p:IsA("BasePart") then
						rad += flat(p.Position - centre).Magnitude
					end
				end
				rad /= cnt
				local off = flat(pos - centre)
				w.ringRadius = rad
				if off.Magnitude > rad - 3 then
					sb.ringOutside = off.Magnitude > rad
					goal = Vector3.new(centre.X, pos.Y, centre.Z)
						+ (if off.Magnitude > 0 then off.Unit else Vector3.zero) * (rad - 8)
				end
			end
			-- 3) fight the nearest creature
			local target, best = nil, math.huge
			for _, m in living() do
				local d = flat(m:GetPivot().Position - pos).Magnitude
				if d < best then
					target, best = m, d
				end
			end
			-- 2b) cover between me and the target (arena blocks): side-step around it like a player would
			if not goal and target and detourUntil > now then
				goal = detourGoal
			elseif not goal and target then
				local tp0 = target:GetPivot().Position
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { c, workspace:FindFirstChild("Creatures") or target }
				local hit = workspace:Raycast(pos, tp0 - pos, params)
				if hit and hit.Instance.CanCollide and best < 40 then
					local dir = flat(tp0 - pos).Unit
					-- keep one side for 3 tries, then try the other side
					detourSide = if ((w.detours or 0) // 3) % 2 == 0 then 1 else -1
					local side = Vector3.new(-dir.Z, 0, dir.X) * detourSide
					detourGoal = pos + side * 8 + dir * 4
					detourUntil = now + 1.2
					goal = detourGoal
					w.detours = (w.detours or 0) + 1
				end
			end
			if not goal and target then
				local tp = target:GetPivot().Position
				if best > REACH then
					goal = tp
				elseif KEEP > 0 and best < KEEP then
					goal = pos + flat(pos - tp).Unit * 10
				end
				-- cfg.guard: raise the guard (X) when the creature next to me winds up, like a player would;
				-- hold it until its attack is over (max 1.6 s)
				local tState = target:GetAttribute("ActionState")
				if GUARD and best <= GUARD_RANGE and tState == "Windup" and c:GetAttribute("ActionState") == "Idle" then
					local aim0 = flat(tp - pos)
					if aim0.Magnitude > 0.1 then
						root.CFrame = CFrame.lookAt(pos, pos + aim0.Unit)
					end
					remotes.GuardRequest:FireServer("Start")
					local t0 = os.clock()
					repeat
						task.wait(0.05)
						local s = target:GetAttribute("ActionState")
					until (s ~= "Windup" and s ~= "Active") or os.clock() - t0 > 1.6 or sb.stop
					remotes.GuardRequest:FireServer("Stop")
					w.guards = (w.guards or 0) + 1
				elseif best <= REACH and c:GetAttribute("ActionState") == "Idle" then
					local aim = flat(tp - pos)
					if aim.Magnitude > 0.1 then
						root.CFrame = CFrame.lookAt(pos, pos + aim.Unit)
						-- armoured creature whose armour is still up: a charged hit (breaks the armour)
						local guardUp = GUARDED[target.Name]
							and os.clock() - (lastGuardBreak[target] or 0) > GUARDED[target.Name]
						if
							CHARGE
							and (guardUp or (ARMORED[target.Name] and not target:GetAttribute("ArmorBroken")))
						then
							if guardUp then
								lastGuardBreak[target] = os.clock() + CHARGE_HOLD
							end
							remotes.ChargeRequest:FireServer("Start", CHARGE, aim.Unit)
							task.wait(CHARGE_HOLD)
							remotes.ChargeRequest:FireServer("Release", aim.Unit)
							w.charges = (w.charges or 0) + 1
						else
							remotes.AttackRequest:FireServer(BASIC, aim.Unit)
						end
						w.attacks += 1
					end
				end
			end
			if goal then
				h:MoveTo(Vector3.new(goal.X, pos.Y, goal.Z))
				wantMove = true
			else
				wantMove = false
			end
			-- stuck: wanted to move for 2 s, moved < 1 stud, not swinging
			if now - lastMoveCheck >= 2 then
				if
					wantMove
					and lastPos
					and flat(pos - lastPos).Magnitude < 1
					and c:GetAttribute("ActionState") == "Idle"
				then
					table.insert(
						w.stuck,
						string.format("(%.0f, %.0f, %.0f) t+%.0f", pos.X, pos.Y, pos.Z, now - w.start)
					)
				end
				lastPos, lastMoveCheck = pos, now
			end
		elseif state == "Lost" then
			-- run lost: the game retries from a milestone wave; keep playing, like a player who tries again
			for _, other in sb.waves do
				if not other.seconds then
					other.seconds = os.clock() - other.start
					other.lost = true
				end
			end
			if not sb.inLost then
				sb.inLost = true
				sb.losses = (sb.losses or 0) + 1
				if sb.losses >= (cfg.maxLosses or 99) then
					sb.note = string.format("stopped after %d losses (last at wave %d)", sb.losses, n)
					break
				end
			end
			sb.idleSince = 0
		elseif state ~= "Wave" then
			for _, other in sb.waves do
				if not other.seconds then
					other.seconds = os.clock() - other.start
				end
			end
			if sb.waves[LAST] and sb.waves[LAST].seconds and not sb.waves[LAST].lost then
				break
			end
			if state == "Idle" or state == nil then
				if next(sb.waves) ~= nil and (sb.idleSince or 0) == 0 then
					sb.idleSince = os.clock()
				end
				if sb.idleSince and sb.idleSince > 0 and os.clock() - sb.idleSince > 15 then
					sb.note = "stage went idle"
					break
				end
			else
				sb.idleSince = 0
			end
		end
		task.wait(0.1)
	end
	conn:Disconnect()
	sb.done = true
end)

-- table for the report
sb.report = function(): string
	local rows = {
		"wave | room | s | dmg taken | min HP | downs | circles / hazard hits | ring hurt | stuck | swings / charges / detours / guards",
	}
	local keys = {}
	for k in sb.waves do
		table.insert(keys, k)
	end
	table.sort(keys)
	for _, k in keys do
		local w = sb.waves[k]
		table.insert(
			rows,
			string.format(
				"%d | %s | %.1f | %.0f | %s | %d | %d / %d | %.0f | %s | %d / %d / %d / %d",
				k,
				tostring(w.room),
				w.seconds or (os.clock() - w.start),
				w.dmg,
				if w.minHp == math.huge then "-" else string.format("%.0f", w.minHp),
				w.downs,
				w.circles,
				w.hazardHits,
				w.ringHurt or 0,
				if #w.stuck == 0 then "-" else table.concat(w.stuck, "; "),
				w.attacks,
				w.charges or 0,
				w.detours or 0,
				w.guards or 0
			)
		)
	end
	return table.concat(rows, "\n") .. (if sb.note then "\nnote: " .. sb.note else "")
end

return "stage bot running: " .. BASIC .. " reach " .. REACH
