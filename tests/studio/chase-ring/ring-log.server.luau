--!nocheck
--# selene: allow(global_usage) -- _G is the hand-off between separate execute_luau calls
-- QUINN, 3.12.2026. Server-side sampler for the chase-ring branch (execute_luau, "Server").
-- Every 0.25 s: for each living creature, flat distance and bearing (degrees) from the first player.
-- Counts every "[State] <W>: ... -> Windup (<action>)" line and every "[Combat] attacker=<W> target=<player>"
-- line with its time, so simultaneous gap-closers show up. Poll _G.ring; stop with _G.ring.stop = true.
--   _G.ring.snap()            -> one line per creature: name dist bearing
--   _G.ring.summary(typeName) -> per creature of that type: min / median / max distance, distinct bearings

local LogService = game:GetService("LogService")
local Players = game:GetService("Players")

local ring = { samples = {}, windups = {}, events = {}, hits = {}, stop = false, t0 = os.clock() }
_G.ring = ring

local function t()
	return os.clock() - ring.t0
end

ring.conn = LogService.MessageOut:Connect(function(message)
	local who, action = string.match(message, "%[State%] ([%w_]+): %a+ %-> Windup %(([%w_]+)%)")
	if who then
		ring.windups[action] = (ring.windups[action] or 0) + 1
		if #ring.events < 400 then
			table.insert(ring.events, string.format("%.2f %s %s", t(), who, action))
		end
	end
	local attacker, move, damage, result =
		string.match(message, "%[Combat%] attacker=([%w_]+) target=%S+ move=(%S+) damage=(%S+) result=(%S+)")
	if attacker and #ring.hits < 400 then
		table.insert(ring.hits, string.format("%.2f %s %s %s %s", t(), attacker, move, damage, result))
	end
end)

local function player()
	local p = Players:GetPlayers()[1]
	local c = p and p.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function creatures()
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

local function measure(m, root)
	local d = m:GetPivot().Position - root.Position
	local flat = Vector3.new(d.X, 0, d.Z)
	return flat.Magnitude, (math.deg(math.atan2(d.X, d.Z)) + 360) % 360
end

ring.snap = function()
	local root = player()
	if not root then
		return "no player"
	end
	local rows = {}
	for _, m in creatures() do
		local dist, bearing = measure(m, root)
		table.insert(
			rows,
			string.format("%s %.1f %.0f %s", m.Name, dist, bearing, tostring(m:GetAttribute("ActionState") or ""))
		)
	end
	table.sort(rows)
	return table.concat(rows, "\n")
end

task.spawn(function()
	while not ring.stop do
		local root = player()
		if root then
			local frame = { t = t() }
			for _, m in creatures() do
				local dist, bearing = measure(m, root)
				table.insert(frame, { m, m.Name, dist, bearing })
			end
			table.insert(ring.samples, frame)
			if #ring.samples > 4000 then
				table.remove(ring.samples, 1)
			end
		end
		task.wait(0.25)
	end
	ring.conn:Disconnect()
end)

ring.summary = function(typeName, fromT)
	local per = {}
	for _, frame in ring.samples do
		if frame.t >= (fromT or 0) then
			for _, row in frame do
				if type(row) == "table" and (not typeName or row[2] == typeName) then
					local rec = per[row[1]]
					if not rec then
						rec = { name = row[2], d = {}, b = {} }
						per[row[1]] = rec
					end
					table.insert(rec.d, row[3])
					table.insert(rec.b, row[4])
				end
			end
		end
	end
	local lines = {}
	for _, rec in per do
		table.sort(rec.d)
		local n = #rec.d
		table.insert(
			lines,
			string.format(
				"%s n=%d min %.1f med %.1f max %.1f last-bearing %.0f",
				rec.name,
				n,
				rec.d[1],
				rec.d[math.max(1, math.floor(n / 2))],
				rec.d[n],
				rec.b[n]
			)
		)
	end
	table.sort(lines)
	return table.concat(lines, "\n")
end

return "ring log running"
