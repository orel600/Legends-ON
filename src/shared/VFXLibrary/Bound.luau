--!strict
-- Is this class action bound to a library effect (VFXLibraryConfig.Bindings)? The class kits ask this so a
-- bound action plays ONE impact: the library's, not the kit's own on top (DANA E1, 12-05: Skyfall showed
-- the kit's red Heavy impact + Skyfall_Base flipbook stacked under EnergyImpact). The kit keeps its swing.

local Bench = require(script.Parent.Parent.Config.BenchmarkLookConfig)
local Cfg = require(script.Parent.Parent.Config.VFXLibraryConfig)

return function(class: string, actionId: unknown): boolean
	if type(actionId) ~= "string" then
		return false
	end
	for _, b in Cfg.Bindings do
		-- a Benchmark binding is live only while the A/B switch is on (as Bindings.find plays it):
		-- with the switch off the kit keeps its own impact
		local live = b.Benchmark ~= true or Bench.onFor(b.Class)
		if live and b.Class == class and string.match(actionId, b.Action) then
			return true
		end
	end
	return false
end
