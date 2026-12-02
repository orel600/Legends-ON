--!nocheck
--# selene: allow(global_usage) -- _G is the hand-off between separate execute_luau calls
-- QUINN, 2.12.2026. Stage run bot: plays waves like a simple player and measures them.
-- Run from the CLIENT window (execute_luau, "Client") of a Studio test session, after the kit is set
-- and BEFORE "/dbg stage start N" (or "/dbg wave N"). Optional config first:
--   _G.SB = { basic = "WarriorCombo1", reach = 7, keep = 0, dodge = true, lastWave = 20 }
--   reach = attack distance (melee ~7, archer ~45); keep = for a ranged kite, stay at least this far.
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

local remotes = ReplicatedStorage:WaitForChild("CoreRemotes")
local me = Players.LocalPlayer

local sb = { waves = {}, stop = false, done = false, log = {} }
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
			if not goal and target then
				local tp = target:GetPivot().Position
				if best > REACH then
					goal = tp
				elseif KEEP > 0 and best < KEEP then
					goal = pos + flat(pos - tp).Unit * 10
				end
				if best <= REACH and c:GetAttribute("ActionState") == "Idle" then
					local aim = flat(tp - pos)
					if aim.Magnitude > 0.1 then
						root.CFrame = CFrame.lookAt(pos, pos + aim.Unit)
						-- armoured creature whose armour is still up: a charged hit (breaks the armour)
						if CHARGE and ARMORED[target.Name] and not target:GetAttribute("ArmorBroken") then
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
		elseif state ~= "Wave" then
			for _, other in sb.waves do
				if not other.seconds then
					other.seconds = os.clock() - other.start
				end
			end
			if sb.waves[LAST] and sb.waves[LAST].seconds then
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
	local rows = { "wave | room | s | dmg taken | min HP | downs | circles / hazard hits | ring hurt | stuck" }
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
				"%d | %s | %.1f | %.0f | %s | %d | %d / %d | %.0f | %s",
				k,
				tostring(w.room),
				w.seconds or (os.clock() - w.start),
				w.dmg,
				if w.minHp == math.huge then "-" else string.format("%.0f", w.minHp),
				w.downs,
				w.circles,
				w.hazardHits,
				w.ringHurt or 0,
				if #w.stuck == 0 then "-" else table.concat(w.stuck, "; ")
			)
		)
	end
	return table.concat(rows, "\n") .. (if sb.note then "\nnote: " .. sb.note else "")
end

return "stage bot running: " .. BASIC .. " reach " .. REACH
