--!nocheck
-- PartyService: invites, accept, leave, kick, limits and expiry, played through the real validator.
local Fakes = require("./fakes")

return function(T)
	local describe, it, expect = T.describe, T.it, T.expect

	local function setup()
		T.reset()
		local remotes = Fakes.remotes()
		T.mock("src/server/Services/Remotes", remotes)
		local PartyService = T.require("src/server/Services/PartyService")
		local PartyConfig = T.require("src/shared/Config/PartyConfig")
		PartyService.start()
		return PartyService, remotes, PartyConfig
	end

	local function ids(list)
		local out = {}
		for _, player in list do
			table.insert(out, player.Name)
		end
		return table.concat(out, ",")
	end

	describe("party basics", function()
		it("a lone player is a party of one", function()
			local PartyService = setup()
			local a = T.addPlayer("A")
			expect(ids(PartyService.members(a))).toBe("A")
		end)

		it("invite + accept makes a party, inviter leads", function()
			local PartyService, remotes = setup()
			local a, b = T.addPlayer("A"), T.addPlayer("B")
			remotes.client("PartyRequest", a, "Invite", b.UserId)
			local state = remotes.last("PartyState", b)
			expect(#state.invites).toBe(1)
			expect(state.invites[1].userId).toBe(a.UserId)
			remotes.client("PartyRequest", b, "Accept", a.UserId)
			expect(ids(PartyService.members(b))).toBe("A,B")
			expect(PartyService.sameParty(a, b)).toBe(true)
			expect(a:GetAttribute("PartyLeader")).toBe(true)
			expect(b:GetAttribute("PartyLeader")).toBe(false)
			expect(a:GetAttribute("PartyId")).toBe(b:GetAttribute("PartyId"))
			local key = `Party_{a:GetAttribute("PartyId")}`
			expect(T.services.ReplicatedStorage:GetAttribute(key)).toBe(`{a.UserId},{b.UserId}`)
			expect(#remotes.last("PartyState", b).members).toBe(2)
		end)

		it("accepting without an invite does nothing", function()
			local PartyService, remotes = setup()
			local a, b = T.addPlayer("A"), T.addPlayer("B")
			remotes.client("PartyRequest", b, "Accept", a.UserId)
			expect(PartyService.sameParty(a, b)).toBe(false)
		end)

		it("decline removes the invite", function()
			local PartyService, remotes = setup()
			local a, b = T.addPlayer("A"), T.addPlayer("B")
			remotes.client("PartyRequest", a, "Invite", b.UserId)
			remotes.client("PartyRequest", b, "Decline", a.UserId)
			expect(#remotes.last("PartyState", b).invites).toBe(0)
			remotes.client("PartyRequest", b, "Accept", a.UserId)
			expect(PartyService.sameParty(a, b)).toBe(false)
		end)

		it("an invite expires", function()
			local PartyService, remotes, PartyConfig = setup()
			local a, b = T.addPlayer("A"), T.addPlayer("B")
			remotes.client("PartyRequest", a, "Invite", b.UserId)
			T.advance(PartyConfig.InviteSeconds + 1)
			remotes.client("PartyRequest", b, "Accept", a.UserId)
			expect(PartyService.sameParty(a, b)).toBe(false)
		end)

		it("leaving a party of two dissolves it and clears the attribute", function()
			local PartyService, remotes = setup()
			local a, b = T.addPlayer("A"), T.addPlayer("B")
			remotes.client("PartyRequest", a, "Invite", b.UserId)
			remotes.client("PartyRequest", b, "Accept", a.UserId)
			local key = `Party_{a:GetAttribute("PartyId")}`
			remotes.client("PartyRequest", b, "Leave")
			expect(PartyService.sameParty(a, b)).toBe(false)
			expect(a:GetAttribute("PartyId")).toBe("")
			expect(b:GetAttribute("PartyId")).toBe("")
			expect(T.services.ReplicatedStorage:GetAttribute(key)).toBe(nil)
		end)

		it("when the leader leaves, the next member leads", function()
			local PartyService, remotes = setup()
			local a, b, c = T.addPlayer("A"), T.addPlayer("B"), T.addPlayer("C")
			for _, p in { b, c } do
				remotes.client("PartyRequest", a, "Invite", p.UserId)
				remotes.client("PartyRequest", p, "Accept", a.UserId)
			end
			remotes.client("PartyRequest", a, "Leave")
			expect(ids(PartyService.members(b))).toBe("B,C")
			expect(b:GetAttribute("PartyLeader")).toBe(true)
		end)

		it("a player leaving the server leaves the party", function()
			local PartyService, remotes = setup()
			local a, b = T.addPlayer("A"), T.addPlayer("B")
			remotes.client("PartyRequest", a, "Invite", b.UserId)
			remotes.client("PartyRequest", b, "Accept", a.UserId)
			T.removePlayer(b)
			expect(ids(PartyService.members(a))).toBe("A")
		end)
	end)

	describe("party limits", function()
		it("never grows past MaxSize", function()
			local PartyService, remotes, PartyConfig = setup()
			local leader = T.addPlayer("L")
			for i = 1, PartyConfig.MaxSize + 1 do
				local p = T.addPlayer(`P{i}`)
				remotes.client("PartyRequest", leader, "Invite", p.UserId)
				remotes.client("PartyRequest", p, "Accept", leader.UserId)
			end
			expect(#PartyService.members(leader)).toBe(PartyConfig.MaxSize)
		end)

		it("invites sent before the party filled up cannot overfill it", function()
			local PartyService, remotes, PartyConfig = setup()
			local leader = T.addPlayer("L")
			local waiting = {}
			for i = 1, PartyConfig.MaxSize + 1 do
				local p = T.addPlayer(`P{i}`)
				remotes.client("PartyRequest", leader, "Invite", p.UserId)
				table.insert(waiting, p)
			end
			for _, p in waiting do
				remotes.client("PartyRequest", p, "Accept", leader.UserId)
			end
			expect(#PartyService.members(leader)).toBe(PartyConfig.MaxSize)
		end)

		it("only the leader can kick", function()
			local PartyService, remotes = setup()
			local a, b, c = T.addPlayer("A"), T.addPlayer("B"), T.addPlayer("C")
			for _, p in { b, c } do
				remotes.client("PartyRequest", a, "Invite", p.UserId)
				remotes.client("PartyRequest", p, "Accept", a.UserId)
			end
			remotes.client("PartyRequest", b, "Kick", c.UserId)
			expect(#PartyService.members(a)).toBe(3)
			remotes.client("PartyRequest", a, "Kick", c.UserId)
			expect(ids(PartyService.members(a))).toBe("A,B")
		end)

		it("a member's invite brings the new player into the same party", function()
			local PartyService, remotes = setup()
			local a, b, c = T.addPlayer("A"), T.addPlayer("B"), T.addPlayer("C")
			remotes.client("PartyRequest", a, "Invite", b.UserId)
			remotes.client("PartyRequest", b, "Accept", a.UserId)
			remotes.client("PartyRequest", b, "Invite", c.UserId)
			remotes.client("PartyRequest", c, "Accept", b.UserId)
			expect(ids(PartyService.members(c))).toBe("A,B,C")
		end)
	end)

	describe("party request validation", function()
		it("rejects bad client input", function()
			local _, remotes = setup()
			local a = T.addPlayer("A")
			expect(remotes.client("PartyRequest", a, "Explode", 1)).toBe(false)
			expect(remotes.client("PartyRequest", a, "Invite", "x")).toBe(false)
			expect(remotes.client("PartyRequest", a, "Invite", 1.5)).toBe(false)
			expect(remotes.client("PartyRequest", a, "Invite", 0 / 0)).toBe(false)
			expect(remotes.client("PartyRequest", a, "Leave", 5)).toBe(false)
			expect(remotes.client("PartyRequest", a, 42)).toBe(false)
			expect(remotes.client("PartyRequest", a, "Sync")).toBe(true)
		end)
	end)
end
