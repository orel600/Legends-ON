--!nocheck
-- The hourly world boss (WorldBossConfig): every name it points at exists in the system it uses.
return function(T)
	local describe, it, expect = T.describe, T.it, T.expect

	describe("world boss config", function()
		local Cfg = T.require("src/shared/Config/WorldBossConfig")
		local ZoneMonsterConfig = T.require("src/shared/Config/ZoneMonsterConfig")
		local WildEliteConfig = T.require("src/shared/Config/WildEliteConfig")
		local WaveConfig = T.require("src/shared/Config/WaveConfig")
		local GearLootConfig = T.require("src/shared/Config/GearLootConfig")
		local WildConfig = T.require("src/shared/Config/WildConfig")

		it("its body is a Boss creature and its room is not a camp or Gnarlhorn's", function()
			expect(WaveConfig.CreatureTypes[Cfg.Type].Role).toBe("Boss")
			expect(Cfg.Room > WildConfig.FirstRoomId + #WildConfig.Camps).toBeTruthy()
			expect(Cfg.Room ~= WildEliteConfig.Boss.Room).toBeTruthy()
		end)

		it("its gear tier has drop weights", function()
			expect(GearLootConfig.Drops.Weights[Cfg.GearTier] ~= nil).toBeTruthy()
		end)

		it("every boss points at real monsters, powers, trophies and helpers", function()
			expect(#Cfg.Bosses >= 1).toBeTruthy()
			for _, boss in Cfg.Bosses do
				expect(ZoneMonsterConfig.Monsters[boss.Monster] ~= nil).toBeTruthy()
				for _, affix in boss.Affixes do
					expect(WildEliteConfig.Affixes[affix] ~= nil).toBeTruthy()
				end
				expect(WaveConfig.CreatureTypes[boss.Minions.Type] ~= nil).toBeTruthy()
				if boss.Minions.Monster then
					expect(ZoneMonsterConfig.Monsters[boss.Minions.Monster] ~= nil).toBeTruthy()
				end
			end
			for _, trophy in Cfg.Trophies do
				expect(WildEliteConfig.Trophies[trophy] ~= nil).toBeTruthy()
			end
		end)

		it("each boss spot is far from every camp", function()
			for _, boss in Cfg.Bosses do
				for _, camp in WildConfig.Camps do
					local dx, dz = boss.Position.X - camp.Position.X, boss.Position.Z - camp.Position.Z
					expect(math.sqrt(dx * dx + dz * dz) >= WildConfig.ActivateRange).toBeTruthy()
				end
			end
		end)
	end)
end
