--!nocheck
-- TownsfolkConfig: the street graph is one connected piece, every spot / home / route names a real
-- node, chat spots come in pairs, and the roster only uses roles and looks the client knows.
return function(T)
	local describe, it, expect = T.describe, T.it, T.expect
	local Cfg = T.require("src/shared/Config/TownsfolkConfig")
	local TownConfig = T.require("src/shared/Config/TownConfig")

	local ROLES = {
		Shopper = true,
		Gossip = true,
		Elder = true,
		Farmer = true,
		Lamplighter = true,
		Patrol = true,
		Kid = true,
		Vendor = true,
	}
	local LOOKS = { Hood = true, Hair = true, Straw = true, Cap = true, Scarf = true, Bald = true, Guard = true }
	local CARRY = { Basket = true, Sack = true, Cane = true, Pole = true, Spear = true, Bread = true }

	describe("townsfolk street graph", function()
		it("every edge joins two real nodes", function()
			for i, e in Cfg.Edges do
				if not Cfg.Nodes[e[1]] or not Cfg.Nodes[e[2]] then
					T.fail(`edge {i} ({e[1]} - {e[2]}) names a missing node`)
				end
			end
		end)

		it("every node can be reached from every other", function()
			local links = {}
			for name in Cfg.Nodes do
				links[name] = {}
			end
			for _, e in Cfg.Edges do
				table.insert(links[e[1]], e[2])
				table.insert(links[e[2]], e[1])
			end
			local start = next(Cfg.Nodes)
			local seen, queue = { [start] = true }, { start }
			while #queue > 0 do
				local cur = table.remove(queue, 1)
				for _, n in links[cur] do
					if not seen[n] then
						seen[n] = true
						table.insert(queue, n)
					end
				end
			end
			for name in Cfg.Nodes do
				if not seen[name] then
					T.fail(`node {name} is cut off from the rest of the streets`)
				end
			end
		end)

		it("all nodes and spots sit well inside the town wall", function()
			local TownOutline = T.require("src/shared/TownOutline")
			for name, p in Cfg.Nodes do
				if not TownOutline.contains(p, 12) then
					T.fail(`node {name} is outside or too close to the wall`)
				end
			end
			for name, spot in Cfg.Spots do
				if not TownOutline.contains(spot.Pos, 12) then
					T.fail(`spot {name} is outside or too close to the wall`)
				end
			end
		end)
	end)

	describe("townsfolk spots and people", function()
		it("every spot is reached from a real node, and chat spots pair up", function()
			for name, spot in Cfg.Spots do
				if not Cfg.Nodes[spot.At] then
					T.fail(`spot {name} hangs off missing node {spot.At}`)
				end
				if spot.Kind == "Chat" then
					local other = spot.Pair and Cfg.Spots[spot.Pair]
					if not other or other.Pair ~= name then
						T.fail(`chat spot {name} has no matching other half`)
					end
				end
			end
		end)

		it("every person has a known role, look, carry and a real home", function()
			for _, p in Cfg.People do
				expect(ROLES[p.Role]).toBe(true)
				expect(LOOKS[p.Look]).toBe(true)
				if p.Carry then
					expect(CARRY[p.Carry]).toBe(true)
				end
				if p.Role == "Vendor" then
					local stall = TownConfig.Stalls[tonumber(p.Home)]
					if not stall then
						T.fail(`{p.Name}: no stall {p.Home}`)
					elseif stall.Keeper then
						T.fail(`{p.Name}: stall {p.Home} already has a keeper`)
					end
				elseif not Cfg.Nodes[p.Home] then
					T.fail(`{p.Name}: home {p.Home} is not a street node`)
				end
				if p.NightSpot then
					local spot = Cfg.Spots[p.NightSpot]
					if not spot or spot.Kind ~= "Chat" then
						T.fail(`{p.Name}: night spot {p.NightSpot} is not a chat spot`)
					end
				end
			end
		end)

		it("routes and the dog's kid exist", function()
			for _, name in Cfg.PatrolRoute do
				expect(Cfg.Nodes[name] ~= nil).toBe(true)
			end
			expect(Cfg.Nodes[Cfg.LampRoundStart] ~= nil).toBe(true)
			expect(Cfg.Nodes[Cfg.Kids.Entry] ~= nil).toBe(true)
			local found = false
			for _, p in Cfg.People do
				if p.Name == Cfg.Dog.Follows and p.Role == "Kid" then
					found = true
				end
			end
			expect(found).toBe(true)
		end)

		it("every stall's goods has hawker calls", function()
			for i, stall in TownConfig.Stalls do
				if not Cfg.Hawks[stall.Goods] then
					T.fail(`stall {i} ({stall.Goods}) has no calls`)
				end
			end
		end)
	end)
end
