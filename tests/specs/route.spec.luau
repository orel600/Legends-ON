--!nocheck
-- TownOutline.route (Asta 3.12): a hero who keeps walking toward route(here, goal) reaches the goal
-- and never walks through the town wall or the moat, from inside the town and from outside it.
return function(T)
	local describe, it = T.describe, T.it
	local Vector3 = require("@lune/roblox").Vector3
	local TownOutline = T.require("src/shared/TownOutline")

	local STEP = 3
	local HALF = 42 -- WildConfig.CampHalfSize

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

	local function walk(from, to, avoid)
		local at = from
		local seen, flips, last = {}, 0, nil
		for _ = 1, 2000 do
			if (to - at).Magnitude <= STEP then
				return true
			end
			local next = TownOutline.route(at, to, avoid)
			-- Asta's #153 run: creatures only attack inside their camp's square leash box (half 42), so
			-- the hero must never step into another camp's box (its own goal's and start's boxes aside).
			local function inBox(p, c)
				return math.abs(p.X - c.center.X) < HALF and math.abs(p.Z - c.center.Z) < HALF
			end
			for _, c in avoid or {} do
				if not inBox(to, c) and not inBox(from, c) and inBox(at, c) then
					T.fail(`walked into a camp at ({c.center.X}, {c.center.Z}) going to ({to.X}, {to.Z})`)
					return false
				end
			end
			local key = `{math.floor(next.X)},{math.floor(next.Z)}`
			if key ~= last then
				if seen[key] then
					flips += 1
					if flips > 2 then
						T.fail(
							`the arrow flips between waypoints near ({math.floor(at.X)}, {math.floor(at.Z)}) going to ({to.X}, {to.Z})`
						)
						return false
					end
				end
				seen[key], last = true, key
			end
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
	describe("story arrows skirt other camps", function()
		-- the forest camps (WildConfig), as the Story arrow passes them
		local CAMPS = {
			Vector3.new(-110, 0, -240),
			Vector3.new(178, 0, -60),
			Vector3.new(-170, 0, 30),
			Vector3.new(215, 0, 125),
			Vector3.new(200, 0, 205),
		}
		local camps = {}
		for _, c in CAMPS do
			table.insert(camps, { Position = c })
		end
		local avoid = TownOutline.campCircles(camps, HALF)
		it("gate -> Watcher's Tower goes round the Spitter Bog", function()
			walk(Vector3.new(0, 0, -250), Vector3.new(216, 0, 48), avoid)
		end)
		it("gate -> Watcher's Beacon and the Tower's trees stay out of the Bog", function()
			walk(Vector3.new(0, 0, -250), Vector3.new(186, 0, 38), avoid)
			walk(Vector3.new(0, 0, -250), Vector3.new(262, 0, 36), avoid)
			walk(Vector3.new(186, 0, 38), Vector3.new(262, 0, 36), avoid)
		end)
		it("Watcher's Tower -> Brute's Hollow goes round the Grove", function()
			walk(Vector3.new(216, 0, 48), Vector3.new(200, 0, 205), avoid)
		end)
		it("every camp to every camp, and town to every camp", function()
			for _, a in CAMPS do
				for _, b in CAMPS do
					if a ~= b then
						walk(a, b, avoid)
					end
				end
				walk(Vector3.new(0, 0, 0), a, avoid)
			end
		end)
	end)
end
