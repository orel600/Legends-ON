--!nocheck
-- RewardService: coins per wave (paid once per run), stage clear bonuses, clears and best times.
local Fakes = require("./fakes")

return function(T)
	local describe, it, expect = T.describe, T.it, T.expect

	local function setup(mode: string?, coinScale: number?)
		T.reset()
		local saved = {}
		T.mock("src/server/Services/Remotes", Fakes.remotes())
		T.mock("src/server/Services/PlayerData", {
			get = function(player)
				return saved[player]
			end,
			onLoaded = function() end,
		})
		T.mock("src/server/Services/DifficultyService", {
			get = function()
				return mode or "Normal"
			end,
			coinScale = function()
				return coinScale or 1
			end,
		})
		local RewardService = T.require("src/server/Services/RewardService")
		local RewardConfig = T.require("src/shared/Config/RewardConfig")
		local function player(name)
			local p = T.addPlayer(name)
			saved[p] = { Coins = 0 }
			return p
		end
		return RewardService, RewardConfig, player, saved
	end

	describe("coins per wave", function()
		it("pays each wave once per run, even on a retry", function()
			local RewardService, RewardConfig, player, saved = setup()
			local a = player("A")
			RewardService.onWaveCleared({ a }, 1, 1)
			RewardService.onWaveCleared({ a }, 1, 2)
			RewardService.onWaveCleared({ a }, 1, 2) -- retry of wave 2
			expect(saved[a].Coins).toBe(RewardConfig.CoinsPerWave[1] + RewardConfig.CoinsPerWave[2])
			expect(a:GetAttribute("Coins")).toBe(saved[a].Coins)
		end)

		it("a new run pays again", function()
			local RewardService, RewardConfig, player, saved = setup()
			local a = player("A")
			RewardService.onWaveCleared({ a }, 1, 1)
			RewardService.onWaveCleared({ a }, 2, 1)
			expect(saved[a].Coins).toBe(RewardConfig.CoinsPerWave[1] * 2)
		end)

		it("pays every wave of stages 2 and 3", function()
			local RewardService, RewardConfig, player, saved = setup()
			local a = player("A")
			local total = 0
			for wave = 1, #RewardConfig.CoinsPerWave do
				RewardService.onWaveCleared({ a }, 1, wave)
				total += RewardConfig.CoinsPerWave[wave]
			end
			expect(saved[a].Coins).toBe(total)
		end)

		it("Nightmare's coin scale applies", function()
			local RewardService, RewardConfig, player, saved = setup("Nightmare", 2)
			local a = player("A")
			RewardService.onWaveCleared({ a }, 1, 1)
			expect(saved[a].Coins).toBe(RewardConfig.CoinsPerWave[1] * 2)
		end)

		it("a player whose data is not loaded gets nothing and nothing breaks", function()
			local RewardService = setup()
			local ghost = T.addPlayer("Ghost")
			expect(RewardService.addCoins(ghost, 10, "test")).toBe(0)
			RewardService.onWaveCleared({ ghost }, 1, 1)
		end)
	end)

	describe("spending", function()
		it("cannot go below zero", function()
			local RewardService, _, player, saved = setup()
			local a = player("A")
			RewardService.addCoins(a, 30, "test")
			expect(RewardService.spendCoins(a, 50, "forge")).toBe(false)
			expect(RewardService.spendCoins(a, 20, "forge")).toBe(true)
			expect(saved[a].Coins).toBe(10)
			expect(RewardService.spendCoins(a, -5, "forge")).toBe(false)
		end)
	end)

	describe("stage clears", function()
		it("first stage 1 clear pays the first-clear bonus once", function()
			local RewardService, RewardConfig, player, saved = setup()
			local a = player("A")
			RewardService.onStageWon({ a }, 600)
			expect(saved[a].Coins).toBe(RewardConfig.StageClearBonus + RewardConfig.FirstClearBonus)
			RewardService.onStageWon({ a }, 500)
			expect(saved[a].Coins).toBe(2 * RewardConfig.StageClearBonus + RewardConfig.FirstClearBonus)
			expect(saved[a].BestStage1Seconds).toBe(500)
			expect(RewardService.clears(a, 1)).toBe(2)
		end)

		it("later stages count clears, best time and bonuses per stage", function()
			local RewardService, RewardConfig, player, saved = setup()
			local a = player("A")
			for stage = 2, 3 do
				local bonus = RewardConfig.LaterStageBonuses[stage]
				expect(RewardService.clears(a, stage)).toBe(0)
				local before = saved[a].Coins
				RewardService.onStageCleared({ a }, 400, stage)
				expect(saved[a].Coins - before).toBe(bonus.Clear + bonus.FirstClear)
				before = saved[a].Coins
				RewardService.onStageCleared({ a }, 450, stage)
				expect(saved[a].Coins - before).toBe(bonus.Clear)
				expect(RewardService.clears(a, stage)).toBe(2)
				expect(saved[a][`BestStage{stage}Seconds`]).toBe(400)
			end
		end)

		it("reports progress for quests", function()
			local RewardService, _, player = setup()
			local a = player("A")
			local kinds = {}
			RewardService.onProgress(function(_, kind)
				kinds[kind] = true
			end)
			RewardService.onWaveCleared({ a }, 1, 1)
			RewardService.onStageCleared({ a }, 400, 2)
			expect(kinds.WaveCleared).toBe(true)
			expect(kinds.CoinsEarned).toBe(true)
			expect(kinds.Stage2Won).toBe(true)
		end)
	end)
end
