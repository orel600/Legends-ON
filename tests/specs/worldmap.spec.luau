--!nocheck
-- WorldMapLayout: the world map's name labels. Checks the declutter rules and that on real screen
-- sizes most names show, none overlap and none poke out of the sheet (Studio 1.12: a bug hid all).
local Vector2 = require("@lune/roblox").Vector2

return function(T)
	local describe, it, expect = T.describe, T.it, T.expect
	local L = T.require("src/shared/WorldMapLayout")

	local function item(x, y, w, h, priority, want)
		return {
			lo = Vector2.new(x, y),
			hi = Vector2.new(x + w, y + h),
			want = if want == nil then true else want,
			priority = priority,
		}
	end

	describe("world map declutter rules", function()
		it("shows labels that do not touch", function()
			local shown = L.declutter({ item(0, 0, 10, 10, 1), item(20, 0, 10, 10, 1) }, Vector2.new(100, 100))
			expect(shown[1]).toBe(true)
			expect(shown[2]).toBe(true)
		end)
		it("an overlap keeps the better priority, whatever the order", function()
			local shown = L.declutter({ item(0, 0, 10, 10, 5), item(5, 5, 10, 10, 1) }, Vector2.new(100, 100))
			expect(shown[1]).toBe(false)
			expect(shown[2]).toBe(true)
		end)
		it("hides a label that pokes out of the view", function()
			local shown = L.declutter({ item(95, 0, 10, 10, 1), item(-1, 0, 10, 10, 1) }, Vector2.new(100, 100))
			expect(shown[1]).toBe(false)
			expect(shown[2]).toBe(false)
		end)
		it("a label that does not want to show never blocks another", function()
			local shown = L.declutter({ item(0, 0, 10, 10, 1, false), item(5, 5, 10, 10, 5) }, Vector2.new(100, 100))
			expect(shown[1]).toBe(false)
			expect(shown[2]).toBe(true)
		end)
		it("a blocker (goal dot) always blocks names, even when it overlaps an earlier mark", function()
			local arrow = item(0, 0, 20, 20, -math.huge)
			arrow.blocker = true
			local dot = item(10, 10, 20, 20, -math.huge)
			dot.blocker = true
			local shown = L.declutter({ arrow, dot, item(22, 22, 30, 10, 1) }, Vector2.new(100, 100))
			expect(shown[2]).toBe(true)
			expect(shown[3]).toBe(false)
		end)
	end)

	-- The same maths the client runs: board at a zoom, view centred on a point (as "Me" does).
	local function layout(view, zoom, compact, centre)
		local size, canvas = L.boardSize(view, zoom)
		local offset = (canvas - size) / 2
		local focus = L.uv(centre.X, centre.Y)
		local goal = offset + focus * size - view / 2
		local scroll = Vector2.new(
			math.clamp(goal.X, 0, math.max(0, canvas.X - view.X)),
			math.clamp(goal.Y, 0, math.max(0, canvas.Y - view.Y))
		)
		local specs = L.staticLabels(compact)
		local items = {}
		for i, spec in specs do
			local frame = Vector2.new(L.LabelWidth, spec.textSize + 6)
			local lo, hi =
				L.box(L.uv(spec.x, spec.z), spec.anchor, frame, spec.text, spec.textSize, offset, size, scroll)
			items[i] = { lo = lo, hi = hi, want = zoom >= spec.minZoom - 1e-3, priority = spec.priority }
		end
		return specs, items, L.declutter(items, view)
	end

	local CASES = {
		{ name = "PC full HD", view = Vector2.new(790, 682), zoom = 1, compact = false, minShare = 0.8 },
		{
			name = "small Studio window (Asta 1.12)",
			view = Vector2.new(816, 283),
			zoom = 1,
			compact = false,
			minShare = 0.45,
		},
		{ name = "phone overview", view = Vector2.new(595, 267), zoom = 1, compact = true, minShare = 0.6 },
		{ name = "phone opening zoom", view = Vector2.new(595, 267), zoom = 1.8, compact = true, minShare = 0.3 },
	}

	describe("world map labels on real screen sizes", function()
		for _, case in CASES do
			it(`{case.name}: most names show, none overlap or poke out`, function()
				local specs, items, shown = layout(case.view, case.zoom, case.compact, Vector2.new(0, 0))
				local wanted, count, zones = 0, 0, 0
				for i, s in shown do
					if items[i].want then
						wanted += 1
					end
					if s then
						count += 1
						local a = items[i]
						if a.lo.X < 0 or a.lo.Y < 0 or a.hi.X > case.view.X or a.hi.Y > case.view.Y then
							T.fail(`{specs[i].text} is outside the view`)
						end
						for j, t in shown do
							local b = items[j]
							if
								j ~= i
								and t
								and a.lo.X < b.hi.X
								and a.hi.X > b.lo.X
								and a.lo.Y < b.hi.Y
								and a.hi.Y > b.lo.Y
							then
								T.fail(`{specs[i].text} overlaps {specs[j].text}`)
							end
						end
						if specs[i].kind == "Zone" then
							zones += 1
						end
					end
				end
				print(`  [worldmap] {case.name}: {count}/{wanted} names shown`)
				if count < wanted * case.minShare then
					T.fail(`only {count} of {wanted} names show`)
				end
				if case.zoom == 1 then
					expect(zones).toBe(2) -- both zone names at the overview
				end
			end)
		end
	end)
end
