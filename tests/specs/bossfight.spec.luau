--!nocheck
-- Epic boss / leader fights (BossFightConfig, Magna 8): every big move can be dodged on foot, and
-- the rage sits between the boss body's own phases.
return function(T)
	local describe, it, expect = T.describe, T.it, T.expect

	describe("boss fight config", function()
		local Cfg = T.require("src/shared/Config/BossFightConfig")
		local WaveConfig = T.require("src/shared/Config/WaveConfig")
		local WALK = 16 -- studs per second (StarterPlayer default; Roblox CharacterWalkSpeed)

		it("you can run out of the Cataclysm and the Leader Slam from their middle", function()
			-- from the centre to the edge, with a quarter second to react
			expect(Cfg.Cataclysm.Radius / WALK + 0.25 <= Cfg.Cataclysm.TellSeconds).toBeTruthy()
			expect(Cfg.LeaderSlam.Radius / WALK + 0.25 <= Cfg.LeaderSlam.TellSeconds).toBeTruthy()
		end)

		it("the rage comes between the world boss body's own phases", function()
			local phases = WaveConfig.CreatureTypes.W10.Phases
			expect(Cfg.Enrage.AtFraction < phases[1].AtFraction).toBeTruthy()
			expect(Cfg.Enrage.AtFraction > phases[2].AtFraction).toBeTruthy()
		end)

		it("the slow fall ends before the body is removed", function()
			expect(Cfg.Death.BossDeathSeconds < Cfg.Death.BossCorpseFadeDelay).toBeTruthy()
			expect(Cfg.Death.BossCorpseFadeDelay < Cfg.Death.BossCorpseSeconds).toBeTruthy()
			expect(Cfg.Death.LeaderDeathSeconds < WaveConfig.Limits.CorpseDespawnSeconds).toBeTruthy()
		end)

		it("its event name and rage attribute do not clash with older ones", function()
			expect(Cfg.Event ~= "Hit" and Cfg.Event ~= "AttackStarted" and Cfg.Event ~= "CreatureTell").toBeTruthy()
			expect(Cfg.EnragedAttribute ~= "Enraged").toBeTruthy()
		end)
	end)
end
