--!nocheck
-- Route A of art/models/EXPORT_PLAN.md: export OUR imported models from a local copy of Orel's dev place
-- into models/Orel_<Group>.rbxm. Each file's root Folder is named <Group>, so tools/ci/merge-place merges
-- it into ServerStorage.Models.<Group> model by model, next to Nir's models/<Group>.rbxm (never over it).
-- Based on tools/ci/export-models.luau (QUINN's, unchanged); differences: our groups only (incl. ArmorSets),
-- only the model names the game expects (WANT below), the Orel_ prefix, and a per-model instance count.
-- Usage (from the repo root): lune run art/models/export_orel_models <out folder> <orel_dev_copy.rbxl>
-- Read-only on the place file. Writes only into <out folder>.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local outDir, placePath = process.args[1], process.args[2]
assert(outDir and placePath, "usage: lune run art/models/export_orel_models <out folder> <place.rbxl>")

-- What the game expects from us (ModelInventory / ModelSwapConfig / ArmorSetConfig / RoomLookConfig).
-- W11-W18 borrow W1-W9 looks (ModelSwapConfig), so only W1-W10 + W5Half are wanted.
local WANT = {
	Creatures = { "W1", "W2", "W3", "W4", "W5", "W5Half", "W6", "W7", "W8", "W9", "W10" },
	Characters = {
		"Tank", "SwordFighter", "Archer", "Mage", "Assassin",
		"TankRig", "SwordFighterRig", "ArcherRig", "MageRig", "AssassinRig",
	},
	Weapons = { "Bow", "Quiver", "Stormrend", "Staff", "BladeL", "BladeR", "MaceL", "MaceR" },
	Projectiles = { "Arrow" },
	ArmorSets = { "Claude" },
	Props = { "DeadTree" },
}
local PREFIX = "Orel_"

local CONTENT_PROPS = {
	"MeshContent", "TextureContent", "ColorMapContent", "NormalMapContent", "MetalnessMapContent",
	"RoughnessMapContent", "MeshId", "TextureID", "TextureId", "ColorMap", "NormalMap", "MetalnessMap",
	"RoughnessMap", "AnimationId", "SoundId",
}

local game = roblox.deserializePlace(fs.readFile(placePath))
local models = game:GetService("ServerStorage"):FindFirstChild("Models")
assert(models, `{placePath}: no ServerStorage.Models`)

fs.writeDir(outDir)
local problems, missing = 0, {}
for group, names in WANT do
	local source = models:FindFirstChild(group)
	local target = roblox.Instance.new("Folder")
	target.Name = group
	for _, name in names do
		local model = source and source:FindFirstChild(name)
		if model == nil then
			table.insert(missing, `Models.{group}.{name}`)
			continue
		end
		local copy = model:Clone()
		copy.Parent = target
		print(`  Models.{group}.{name} [{model.ClassName}]: {#model:GetDescendants()} descendants`)
	end
	for _, inst in target:GetDescendants() do
		for _, prop in CONTENT_PROPS do
			local ok, value = pcall(function()
				return inst[prop]
			end)
			local text = if ok and value ~= nil then tostring(value) else ""
			if
				text ~= ""
				and text ~= "Content(None)"
				and not string.match(text, "rbxassetid://%d+")
				and not string.match(text, "^rbxasset://")
				and not string.match(text, "roblox%.com/asset/%?id=%d+")
			then
				problems += 1
				print(`LOCAL CONTENT {inst:GetFullName()}.{prop} = {text}`)
			end
		end
	end
	if #target:GetChildren() > 0 then
		fs.writeFile(`{outDir}/{PREFIX}{group}.rbxm`, roblox.serializeModel({ target }))
		print(`wrote {outDir}/{PREFIX}{group}.rbxm: {#target:GetChildren()} models, {#target:GetDescendants()} instances`)
	end
end
table.sort(missing)
print(`not in the place (left to the game's fallback): {if #missing > 0 then table.concat(missing, ", ") else "none"}`)
print(`done. local-only content references: {problems}`)
