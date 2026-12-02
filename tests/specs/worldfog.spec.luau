--!nocheck
-- WorldFog: the fog-of-war grid (Rill 3). Checks the cell maths, that saves round-trip, that the town
-- starts mapped and that every region has cells.

return function(T)
	local describe, it, expect = T.describe, T.it, T.expect
	local F = T.require("src/shared/WorldFog")
	local Cfg = T.require("src/shared/Config/WorldFogConfig")

	describe("world fog grid", function()
		it("covers the map sheet with a few thousand cells at most", function()
			expect(F.Count > 100 and F.Count < 4000).toBe(true)
		end)
		it("index and centre agree", function()
			for _, i in { 1, 2, F.Cols, F.Cols + 1, math.floor(F.Count / 2), F.Count } do
				local c = F.centre(i)
				expect(F.index(c.X, c.Y)).toBe(i)
			end
		end)
		it("off the sheet has no cell", function()
			expect(F.index(F.Min.X - 1, F.Min.Y + 5)).toBe(nil)
			expect(F.index(F.Min.X + 5, F.Min.Y - 1)).toBe(nil)
			expect(F.index(F.Min.X + F.Cols * F.Cell + 1, F.Min.Y + 5)).toBe(nil)
		end)
		it("near() holds the cell you stand in and only cells in reach", function()
			local cells = F.near(0, 0, Cfg.RevealRadius)
			expect(table.find(cells, F.index(0, 0)) ~= nil).toBe(true)
			for _, i in cells do
				local c = F.centre(i)
				expect(math.sqrt(c.X * c.X + c.Y * c.Y) <= Cfg.RevealRadius + 1e-6).toBe(true)
			end
		end)
		it("near() at the sheet's corner stays on the sheet", function()
			for _, i in F.near(F.Min.X, F.Min.Y, Cfg.RevealRadius) do
				expect(i >= 1 and i <= F.Count).toBe(true)
			end
		end)
	end)

	describe("world fog saves", function()
		it("encode / decode round-trips", function()
			local seen = {}
			for i = 1, F.Count, 7 do
				seen[i] = true
			end
			seen[F.Count] = true
			local back = F.decode(F.encode(seen))
			for i = 1, F.Count do
				expect(back[i] == true).toBe(seen[i] == true)
			end
		end)
		it("is short (6 cells a letter)", function()
			expect(#F.encode({})).toBe(math.ceil(F.Count / 6) + #`{F.Cols}x{F.Rows}:`)
		end)
		it("bad saves load as nothing seen, without errors", function()
			expect(next(F.decode(nil))).toBe(nil)
			expect(next(F.decode(42))).toBe(nil)
			expect(next(F.decode("!!!"))).toBe(nil)
			expect(next(F.decode("1x1:___"))).toBe(nil) -- a save from another grid
			local long = F.decode(`{F.Cols}x{F.Rows}:` .. string.rep("_", 5000))
			local n = 0
			for i in long do
				expect(i <= F.Count).toBe(true)
				n += 1
			end
			expect(n).toBe(F.Count)
		end)
	end)

	describe("world fog regions", function()
		it("the town starts mapped (its gate and plaza)", function()
			local open = {}
			for _, i in F.OpenCells do
				open[i] = true
			end
			expect(open[F.index(0, -165)]).toBe(true) -- the forecourt
			expect(open[F.index(0, 0)]).toBe(true)
			expect(open[F.index(0, 220)] == true).toBe(false) -- the north meadow is not
		end)
		it("every region has cells and none share one", function()
			local owner = {}
			expect(#F.Regions >= 3).toBe(true)
			for _, region in F.Regions do
				expect(#region.cells > 4).toBe(true)
				for _, i in region.cells do
					expect(owner[i]).toBe(nil)
					owner[i] = region.id
				end
			end
		end)
		it("shares count seen cells", function()
			local region = F.Regions[1]
			local seen = {}
			expect(F.share(region, seen)).toBe(0)
			for _, i in region.cells do
				seen[i] = true
			end
			expect(F.share(region, seen)).toBe(1)
			expect(F.regionAt(F.centre(region.cells[1]).X, F.centre(region.cells[1]).Y).id).toBe(region.id)
		end)
	end)
end
