--!strict
-- Every library effect by name. A new effect: add its module under its category folder and one line here.
-- Categories (vfx-library/): Combat, Fire, Energy, Magic, Elemental, Auras, Portals, Environment, UI, Ultimate.

local Types = require(script.Parent.Types)

local Registry: { [string]: Types.Effect } = {}

local modules: { ModuleScript } = {
	script.Parent.Energy.EnergyImpact,
	script.Parent.Combat.ThunderBlade,
}

for _, module in modules do
	for _, effect in require(module) :: { Types.Effect } do
		assert(Registry[effect.Name] == nil, "VFXLibrary: duplicate effect " .. effect.Name)
		Registry[effect.Name] = effect
	end
end

return Registry
