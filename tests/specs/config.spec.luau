--!nocheck
-- Every config module loads, and the numbers that link systems together agree with each other.
local fs = require("@lune/fs")

return function(T)
	local describe, it, expect = T.describe, T.it, T.expect

	describe("config modules", function()
		for _, entry in fs.readDir("src/shared/Config") do
			local name = string.match(entry, "^(.-)%.luau$")
			if name then
				it(`{name} loads`, function()
					T.require(`src/shared/Config/{name}`)
				end)
			end
		end
	end)

	describe("stages and waves", function()
		local WaveConfig = T.require("src/shared/Config/WaveConfig")
		local waveCount = #WaveConfig.Waves

		it("stages cover every wave exactly once, in order", function()
			local nextWave = 1
			for i, stage in WaveConfig.Stages do
				expect(stage.FirstWave).toBe(nextWave)
				if stage.LastWave < stage.FirstWave then
					T.fail(`stage {i} ends before it starts`)
				end
				nextWave = stage.LastWave + 1
			end
			expect(nextWave - 1).toBe(waveCount)
		end)

		it("stage 1 is solo-friendly and later stages need 2+ players (Orel's rule)", function()
			expect(WaveConfig.Stages[1].MinPlayers).toBe(1)
			for i = 2, #WaveConfig.Stages do
				if WaveConfig.Stages[i].MinPlayers < 2 then
					T.fail(`stage {i} MinPlayers is {WaveConfig.Stages[i].MinPlayers}`)
				end
			end
		end)

		it("stage pads are at least 8 studs apart", function()
			for i, a in WaveConfig.Stages do
				for j, b in WaveConfig.Stages do
					if i < j and (a.PadPosition - b.PadPosition).Magnitude < 8 then
						T.fail(`pads {i} and {j} overlap`)
					end
				end
			end
		end)
	end)

	describe("rewards follow the waves", function()
		local WaveConfig = T.require("src/shared/Config/WaveConfig")
		local RewardConfig = T.require("src/shared/Config/RewardConfig")

		it("every wave pays coins", function()
			expect(#RewardConfig.CoinsPerWave).toBe(#WaveConfig.Waves)
			for wave, coins in RewardConfig.CoinsPerWave do
				if type(coins) ~= "number" or coins <= 0 then
					T.fail(`wave {wave} pays {tostring(coins)}`)
				end
			end
		end)

		it("every stage after stage 1 has a clear bonus", function()
			for i = 2, #WaveConfig.Stages do
				local bonus = RewardConfig.LaterStageBonuses[i]
				if not bonus or bonus.Clear <= 0 or bonus.FirstClear < 0 then
					T.fail(`stage {i} has no LaterStageBonuses entry`)
				end
			end
		end)
	end)

	describe("balance and hazards follow the stages and rooms", function()
		local WaveConfig = T.require("src/shared/Config/WaveConfig")
		local BalanceConfig = T.require("src/shared/Config/BalanceConfig")
		local HazardConfig = T.require("src/shared/Config/HazardConfig")
		local ArenaConfig = T.require("src/shared/Config/ArenaConfig")

		it("every stage has balance lists for 1-4 players", function()
			for i = 1, #WaveConfig.Stages do
				local scale = BalanceConfig.Stages[i]
				if not scale then
					T.fail(`stage {i} has no BalanceConfig entry`)
				end
				for _, field in { "Health", "Damage", "Count" } do
					if #scale[field] < 4 then
						T.fail(`stage {i} {field} has {#scale[field]} entries`)
					end
					for _, value in scale[field] do
						if value <= 0 then
							T.fail(`stage {i} {field} has {value}`)
						end
					end
				end
			end
		end)

		it("solo play in later stages is on (Nir 9.12) and eases the wave", function()
			expect(BalanceConfig.SoloLaterStages.Enabled).toBe(true)
			expect(BalanceConfig.SoloLaterStages.Health < 1).toBe(true)
		end)

		it("hazards sit in rooms that exist", function()
			for room in HazardConfig.Rooms do
				if room < 1 or room > #ArenaConfig.Rooms then
					T.fail(`hazard in room {room}, but there are {#ArenaConfig.Rooms} rooms`)
				end
			end
		end)
	end)

	describe("party config", function()
		local PartyConfig = T.require("src/shared/Config/PartyConfig")
		local NetworkConfig = T.require("src/shared/Config/NetworkConfig")

		it("has sane numbers", function()
			expect(PartyConfig.Mode == "Open" or PartyConfig.Mode == "PartyOnly").toBeTruthy()
			expect(PartyConfig.MaxSize >= 2).toBeTruthy()
			expect(PartyConfig.InviteSeconds > 0).toBeTruthy()
			expect(PartyConfig.WaitForPartySeconds >= 0).toBeTruthy()
		end)

		it("its remotes are registered", function()
			expect(NetworkConfig.Remotes.PartyRequest).toBeTruthy()
			expect(NetworkConfig.Remotes.PartyState).toBeTruthy()
		end)
	end)
end
