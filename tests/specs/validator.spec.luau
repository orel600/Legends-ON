--!nocheck
-- The game's own startup Validator, run here on the config files (no imported models: those checks
-- are skipped). Any warning here would also show in the Studio output on every server start.
return function(T)
	T.describe("startup validator (configs only)", function()
		T.it("creatures, waves, spawn points and kits give no warnings", function()
			local ArenaConfig = T.require("src/shared/Config/ArenaConfig")
			local Validator = T.require("src/server/Services/Validator")
			Validator.run(#ArenaConfig.Rooms)
			local real = {}
			for _, line in T.warnings do
				-- no models are imported outside Studio, and "Validator: N warnings" is a summary
				if
					not string.find(line, "ServerStorage", 1, true) and not string.find(line, "models check", 1, true)
				then
					table.insert(real, line)
				end
			end
			if #real > 0 then
				T.fail(table.concat(real, "\n    "))
			end
			if #T.warnings == 0 then
				T.fail("the validator printed nothing (it did not run?)")
			end
		end)
	end)
end
