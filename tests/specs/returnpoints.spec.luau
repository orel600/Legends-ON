--!nocheck
-- Coming back after leaving (Nir 4.12): every region has safe rest points, none sits inside a camp's or
-- a world boss's leash box, the nearest one never crosses a region, and a bad or old save gives the
-- town spawn (nil).

return function(T)
	local describe, it, expect = T.describe, T.it, T.expect
	local Cfg = T.require("src/shared/Config/WorldDiscoveryConfig")
	local ReturnPoints = T.require("src/shared/ReturnPoints")
	local Vector3 = require("@lune/roblox").Vector3

	describe("return points", function()
		it("every region has at least two rest points", function()
			local per = {}
			for _, p in ReturnPoints.all() do
				per[p.Region] = (per[p.Region] or 0) + 1
			end
			for _, region in { "Meadow", "Frostfang", "Ember" } do
				expect((per[region] or 0) >= 2).toBe(true)
			end
			print(
				`  [return] {#ReturnPoints.all()} rest points (Meadow {per.Meadow}, Frostfang {per.Frostfang}, Ember {per.Ember})`
			)
		end)
		it("every cache rest point has a player-facing name", function()
			for _, cache in Cfg.Caches do
				expect(type(Cfg.Return.CacheNames[cache.Id])).toBe("string")
			end
		end)
		it("no rest point is inside a camp or world boss leash box", function()
			for _, p in ReturnPoints.all() do
				expect(ReturnPoints.isThreatened(p.At)).toBe(false)
			end
		end)
		it("rest point ids are unique across waystones and caches", function()
			local seen = {}
			for _, p in ReturnPoints.all() do
				expect(seen[p.Id]).toBe(nil)
				seen[p.Id] = true
			end
		end)
		it("each rest point is in the region it claims", function()
			for _, p in ReturnPoints.all() do
				expect(ReturnPoints.regionAt(p.At)).toBe(p.Region)
			end
		end)
		it("nearest stays in the player's own region", function()
			-- a grid over the whole world: the chosen point is always of the spot's region
			for x = -520, 300, 40 do
				for z = -300, 520, 40 do
					local at = Vector3.new(x, 0, z)
					local p = ReturnPoints.nearest(at)
					expect(p ~= nil).toBe(true)
					expect(p.Region).toBe(ReturnPoints.regionAt(at))
				end
			end
		end)
		it("a spot right by a rest point returns that point", function()
			for _, p in ReturnPoints.all() do
				expect(ReturnPoints.nearest(p.At + Vector3.new(1, 0, 1)).Id).toBe(p.Id)
			end
		end)
		it("a good save resolves; bad, future and old saves give the town (nil)", function()
			local now = 1_800_000_000
			local id = ReturnPoints.all()[1].Id
			expect(ReturnPoints.resolve({ Id = id, At = now - 60 }, now).Id).toBe(id)
			expect(ReturnPoints.resolve(nil, now)).toBe(nil)
			expect(ReturnPoints.resolve("TownGate", now)).toBe(nil)
			expect(ReturnPoints.resolve({ Id = "NoSuchPlace", At = now }, now)).toBe(nil)
			expect(ReturnPoints.resolve({ Id = 5, At = now }, now)).toBe(nil)
			expect(ReturnPoints.resolve({ Id = id }, now)).toBe(nil)
			expect(ReturnPoints.resolve({ Id = id, At = 0 / 0 }, now)).toBe(nil)
			expect(ReturnPoints.resolve({ Id = id, At = now + 86400 }, now)).toBe(nil)
			local old = now - (Cfg.Return.MaxAwayDays * 86400 + 1)
			expect(ReturnPoints.resolve({ Id = id, At = old }, now)).toBe(nil)
		end)
	end)
end
