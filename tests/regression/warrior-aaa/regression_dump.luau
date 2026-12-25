-- Warrior AAA overhaul: runtime regression dump (run on the Server DataModel in Play).
-- Serialises every protected gameplay config to JSON in workspace attributes RT_<Config>.
-- Run on the baseline place and on the overhaul build, then diff. Any gameplay-number diff = FAILED gate.
local H = game:GetService("HttpService")
local cfg = game.ReplicatedStorage.Shared.Config
local function ser(v, depth, seen)
	local t = typeof(v)
	if t == "table" then
		if seen[v] or depth > 8 then
			return "<cycle>"
		end
		seen[v] = true
		local o = {}
		for k, x in v do
			o[tostring(k)] = ser(x, depth + 1, seen)
		end
		seen[v] = nil
		return o
	elseif t == "number" or t == "string" or t == "boolean" then
		return v
	elseif t == "function" then
		return "<fn>"
	end
	return t .. ":" .. tostring(v)
end
local sizes = {}
for _, n in
	{
		"CombatConfig",
		"WarriorKitConfig",
		"ClassSkillConfig",
		"BalanceConfig",
		"ControlsConfig",
		"WeaponSkillConfig",
		"CritConfig",
		"StatsConfig",
		"GearConfig",
		"CameraConfig",
	}
do
	local s = H:JSONEncode(ser(require(cfg[n]), 0, {}))
	workspace:SetAttribute("RT_" .. n, s)
	table.insert(sizes, n .. "=" .. #s)
end
return table.concat(sizes, ", ")
