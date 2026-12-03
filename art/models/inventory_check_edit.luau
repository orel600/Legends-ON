-- Edit-mode, READ-ONLY version of the server-start "[Models]" line (ModelInventory.report) plus the names
-- from Nir's model files and our Orel_* files. Nothing is created, moved or saved. Paste into execute_luau
-- (Edit) with the Studio lock. Weapons the builders make at server start (Stormrend, maces, ...) are absent
-- in Edit by design: they are listed separately as "built at start", not as missing.
local SSS = game:GetService("ServerScriptService")
local Models = game:GetService("ServerStorage"):FindFirstChild("Models")
local ok, ModelInventory = pcall(require, SSS.Server.Services.ModelInventory)
local out = {}
if not ok then
	return "could not require ModelInventory: " .. tostring(ModelInventory)
end
local wanted, missing, absentWeapons = 0, {}, {}
for _, item in ModelInventory.expected() do
	local found = ModelInventory.instance(item)
	if item.Optional and not found then
		continue
	end
	wanted += 1
	if not found or not ModelInventory.isUsable(item, found) then
		local path = ModelInventory.pathText(item)
		if string.find(path, ".Weapons.", 1, true) then
			table.insert(absentWeapons, path)
		else
			table.insert(missing, path)
		end
	end
end
table.insert(out, `[Models] Edit check: {wanted - #missing - #absentWeapons} of {wanted} present; MISSING {#missing}: {table.concat(missing, "; ")}`)
table.insert(out, `  weapons not in the place in Edit (builders make them at start if theirs): {table.concat(absentWeapons, "; ")}`)
-- Every model name from the repo's group files must exist (Nir's 5 + our 6). Names from main @1755ae7.
local FILES = {
	Creatures = { "Rimeclaw", "Cindermaw", "Gnarlhorn", "ThornhideCharger", "Bogspitter", "MossbackBrute", "Thornfang", "BogToad", "RotCrawler", "RotSprout",
		"W1", "W2", "W3", "W4", "W5", "W6", "W7", "W8", "W9", "W10" },
	Gear = { "CindermawJaw", "Bloodfang", "EmberEdge", "StormAegis", "StoneWard", "Frostbite", "OakBuckler", "Stormcaller", "Dawnbreaker",
		"L_Fang_Legendary", "L_Titan_Legendary", "L_Frost_Legendary" },
	Keepers = { "Hilda", "Ida", "Orrin" },
	Pets = { "Mossling", "Rimepup", "Gnarlet", "Cinderkit" },
	Props = { "GnarlhornTrophy", "DeadTree" },
	Characters = { "Tank", "SwordFighter", "Archer", "Mage", "Assassin", "TankRig", "SwordFighterRig", "ArcherRig", "MageRig", "AssassinRig" },
	Weapons = { "Bow", "Quiver", "Staff", "BladeL", "BladeR" },
	Projectiles = { "Arrow" },
	ArmorSets = { "Claude" },
}
local absent, total = {}, 0
for group, names in FILES do
	local folder = Models and Models:FindFirstChild(group)
	for _, n in names do
		total += 1
		if not (folder and folder:FindFirstChild(n)) then
			table.insert(absent, `{group}.{n}`)
		end
	end
end
table.sort(absent)
table.insert(out, `file names present: {total - #absent} of {total}; absent: {if #absent > 0 then table.concat(absent, ", ") else "none"}`)
return table.concat(out, string.char(10))
