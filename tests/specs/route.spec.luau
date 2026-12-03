--!nocheck
-- TownOutline.route (Asta 3.12): a hero who keeps walking toward route(here, goal) reaches the goal
-- and never walks through the town wall or the moat, from inside the town and from outside it.
return function(T)
	local describe, it = T.describe, T.it
	local Vector3 = require("@lune/roblox").Vector3
	local TownOutline = T.require("src/shared/TownOutline")

	local STEP = 3

	local function crossesWall(a, b)
		local r = b - a
		local segments = {}
		for _, e in TownOutline.Edges do
			if e.gate then -- the gatehouse front is wall except the 12-stud opening
				table.insert(segments, { e.a, Vector3.new(6, 0, e.a.Z) })
				table.insert(segments, { Vector3.new(-6, 0, e.b.Z), e.b })
			else
				table.insert(segments, { e.a, e.b })
			end
		end
		for _, seg in segments do
			do
				local ea, eb = seg[1], seg[2]
				local q = eb - ea
				local den = r.X * q.Z - r.Z * q.X
				if math.abs(den) > 1e-9 then
					local w = ea - a
					local t = (w.X * q.Z - w.Z * q.X) / den
					local u = (w.X * r.Z - w.Z * r.X) / den
					if t >= 0 and t <= 1 and u >= 0 and u <= 1 then
						return true
					end
				end
			end
		end
		return false
	end

	local function walk(from, to)
		local at = from
		for _ = 1, 2000 do
			if (to - at).Magnitude <= STEP then
				return true
			end
			local next = TownOutline.route(at, to)
			local d = Vector3.new(next.X - at.X, 0, next.Z - at.Z)
			local moved = at + d.Unit * math.min(STEP, d.Magnitude)
			if crossesWall(at, moved) then
				T.fail(
					`walked through the wall near ({math.floor(at.X)}, {math.floor(at.Z)}) going to ({to.X}, {to.Z})`
				)
				return false
			end
			at = moved
		end
		T.fail(
			`never reached ({to.X}, {to.Z}) from ({from.X}, {from.Z}): stuck at ({math.floor(at.X)}, {math.floor(at.Z)})`
		)
		return false
	end

	local TOWN = { Vector3.new(0, 0, 0), Vector3.new(60, 0, -100), Vector3.new(-50, 0, 40) }
	-- the camps and story spots Asta walked to (Grove, Hollow, Ridge, den, tower side, bone field)
	local WILD = {
		Vector3.new(215, 0, 125),
		Vector3.new(200, 0, 205),
		Vector3.new(-170, 0, 30),
		Vector3.new(-110, 0, -240),
		Vector3.new(-40, 0, 240),
		Vector3.new(250, 0, -40),
	}

	describe("goal arrows go round the town", function()
		it("town -> wild goes out through the gate", function()
			for _, a in TOWN do
				for _, b in WILD do
					walk(a, b)
				end
			end
		end)
		it("wild -> town comes in through the gate", function()
			for _, a in WILD do
				for _, b in TOWN do
					walk(a, b)
				end
			end
		end)
		it("wild -> wild goes round the walls", function()
			for _, a in WILD do
				for _, b in WILD do
					if a ~= b then
						walk(a, b)
					end
				end
			end
		end)
	end)
end
