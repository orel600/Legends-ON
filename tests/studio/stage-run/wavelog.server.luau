--!nocheck
--# selene: allow(global_usage) -- _G is the hand-off between separate execute_luau calls
-- QUINN, 4.12.2026. Per-wave fight log for waves >= 8 (W8, W9, the boss), read from the [Combat] / [Wave] log.
-- Run from the SERVER window (execute_luau, "Server") right after Play starts. Set PNAME to your player name.
-- Per wave start: damage I dealt, damage I took (raw, overkill included), hits guarded / parried, the move
-- that downed me, the boss phases, WON / LOST and seconds. Print with _G.QA.report().
-- Optional: _G.BWrep() counts the boss's wind-ups per move and its misses ("rejected:no target in shape").

local PNAME = "MrNoBodY7996"

local QA = { att = {} }
_G.QA = QA
local cur
local bossCur
_G.BW = {}

game:GetService("LogService").MessageOut:Connect(function(s)
	local wv = s:match("%[Wave%] (%d+)/30 start")
	if wv then
		cur = {
			w = tonumber(wv),
			hdr = s:match("W%d+x%d+ hp=%d+"),
			dealt = 0,
			taken = 0,
			hits = 0,
			guarded = 0,
			parry = 0,
			t0 = os.clock(),
			phases = {},
		}
		table.insert(QA.att, cur)
		if cur.w == 10 then
			bossCur = {}
			table.insert(_G.BW, bossCur)
		end
		return
	end
	if bossCur then
		local mv = s:match("%[State%] W10: %w+ %-> Windup %((%S+)%)")
		if mv then
			bossCur[mv] = (bossCur[mv] or 0) + 1
		end
		local r = s:match("attacker=W10 target=%S+ move=%S+ damage=%d+ result=(rejected:[%w ]+)")
		if r then
			bossCur[r] = (bossCur[r] or 0) + 1
		end
	end
	if not cur then
		return
	end
	if s:find("phase %d at") then
		table.insert(cur.phases, s:match("phase %d at %d+%%"))
	end
	if s:find("retry from wave") or s:find("cleared in") then
		cur.endl = if s:find("cleared") then "WON" else "LOST"
		cur.secs = os.clock() - cur.t0
		cur = nil
		bossCur = nil
		return
	end
	if cur.w >= 8 then
		local d = tonumber(s:match("damage=(%d+)"))
		if
			s:find("attacker=" .. PNAME .. " target=W")
			and d
			and not s:find("modifier")
			and not s:find("guard broken")
		then
			cur.dealt += d
		end
		if s:find("target=" .. PNAME) and s:find("attacker=W") and d and not s:find("modifier") then
			cur.taken += d
			cur.hits += 1
			cur.last = s:match("move=(%S+)")
			if s:find("hit guard") then
				cur.guarded += 1
			end
			if s:find("parr") then
				cur.parry += 1
			end
		end
		if s:find(PNAME .. ": .*Downed") then
			cur.killer = cur.last
		end
	end
end)

QA.report = function(): string
	local o = {}
	for _, a in QA.att do
		if a.w >= 8 then
			table.insert(
				o,
				string.format(
					"W%d %s: %s %.1fs, dealt %d, took %d in %d hits (%d guarded, %d parried)%s%s",
					a.w,
					tostring(a.hdr),
					tostring(a.endl or "running"),
					a.secs or (os.clock() - a.t0),
					a.dealt,
					a.taken,
					a.hits,
					a.guarded,
					a.parry,
					if a.killer then ", downed by " .. a.killer else "",
					if #a.phases > 0 then ", " .. table.concat(a.phases, "/") else ""
				)
			)
		end
	end
	return table.concat(o, "\n")
end

_G.BWrep = function(): string
	local o = {}
	for i, c in _G.BW do
		local t = {}
		for k, v in c do
			table.insert(t, k .. "=" .. v)
		end
		table.insert(o, "boss attempt " .. i .. ": " .. table.concat(t, ", "))
	end
	return table.concat(o, "\n")
end

return "wave log on for " .. PNAME
