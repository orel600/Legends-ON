--!nocheck
-- BalanceService: multipliers by stage and party size, counts never drop a group to zero.
local Fakes = require("./fakes")

return function(T)
	local describe, it, expect = T.describe, T.it, T.expect

	local function setup()
		T.reset()
		T.mock("src/server/Services/HealthService", Fakes.healthService())
		return T.require("src/server/Services/BalanceService"), T.require("src/shared/Config/BalanceConfig")
	end

	describe("balance multipliers", function()
		it("follows BalanceConfig for 1-4 players and beyond", function()
			local BalanceService, BalanceConfig = setup()
			for stage, scale in BalanceConfig.Stages do
				for players = 1, 6 do
					local expected = scale.Health[math.min(players, #scale.Health)]
					if BalanceConfig.SoloLaterStages.Enabled and stage >= 2 and players == 1 then
						expected *= BalanceConfig.SoloLaterStages.Health
					end
					expect(BalanceService.healthScale(stage, players)).toBeNear(expected)
				end
			end
		end)

		it("an unknown stage is unchanged", function()
			local BalanceService = setup()
			expect(BalanceService.healthScale(99, 2)).toBe(1)
		end)

		it("a group that sends creatures always sends at least one", function()
			local BalanceService = setup()
			for stage = 1, 3 do
				for players = 1, 4 do
					expect(BalanceService.count(0, stage, players)).toBe(0)
					expect(BalanceService.count(1, stage, players) >= 1).toBeTruthy()
				end
			end
		end)

		it("zero players is treated as solo", function()
			local BalanceService = setup()
			expect(BalanceService.healthScale(1, 0)).toBe(BalanceService.healthScale(1, 1))
		end)
	end)
end
