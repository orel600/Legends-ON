--!nocheck
-- Hidden treasures (Rill 4): secret ids are unique and saved-safe, every secret has a Legends Book
-- entry, gear tiers exist, each dressed spot has a builder, and every map mark is on the map sheet.

return function(T)
	local describe, it, expect = T.describe, T.it, T.expect
	local Cfg = T.require("src/shared/Config/WorldDiscoveryConfig")
	local Book = T.require("src/shared/Config/BookConfig")
	local Loot = T.require("src/shared/Config/GearLootConfig")
	local Ui = T.require("src/shared/Config/UiConfig")
	local builders = require("@lune/fs").readFile("src/server/Services/TreasureProps.luau")

	describe("hidden treasures", function()
		it("secret ids are unique and short", function()
			local seen = {}
			for _, s in Cfg.Secrets do
				expect(seen[s.Id]).toBe(nil)
				seen[s.Id] = true
				expect(#s.Id <= 24 and string.find(s.Id, ",") == nil).toBe(true)
			end
		end)
		it("every secret is on the Legends Book's treasure page", function()
			local page
			for _, p in Book.Pages do
				if p.Id == "Treasures" then
					page = p
				end
			end
			expect(page ~= nil).toBe(true)
			local keys = {}
			for _, e in page.Entries do
				expect(e.Kind).toBe("Secret")
				keys[e.Keys[1]] = true
			end
			for _, s in Cfg.Secrets do
				expect(keys[s.Id]).toBe(true)
			end
			expect(#page.Entries).toBe(#Cfg.Secrets)
		end)
		it("gear tiers drop real loot", function()
			for _, s in Cfg.Secrets do
				if s.Gear then
					expect(Loot.Drops.Weights[s.Gear] ~= nil).toBe(true)
				end
			end
		end)
		it("each region has a handful of treasures", function()
			local per = {}
			for _, s in Cfg.Secrets do
				per[s.Region] = (per[s.Region] or 0) + 1
			end
			for _, region in { "Meadow", "Frostfang", "Ember" } do
				expect((per[region] or 0) >= 5).toBe(true)
			end
		end)
		it("every map mark is on the map sheet", function()
			local min, max = Ui.WorldMap.Min, Ui.WorldMap.Max
			for _, s in Cfg.Secrets do
				local p = s.MapAt or s.Position
				expect(p.Magnitude > 0).toBe(true)
				expect(p.X > min.X and p.X < max.X and p.Z > min.Y and p.Z < max.Y).toBe(true)
			end
		end)
		it("each dressed spot has a builder", function()
			for _, s in Cfg.Secrets do
				if s.Build then
					expect(string.find(builders, `function TreasureProps.{s.Build}(`, 1, true) ~= nil).toBe(true)
				end
			end
		end)
	end)
end
