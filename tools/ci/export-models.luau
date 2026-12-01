--!nocheck
-- Exports the imported models (ServerStorage.Models.<Group>) from local place files into models/*.rbxm,
-- so the repo holds them and CI can put them into the test place. Runs anywhere Lune runs; no Studio.
-- Usage: lune run tools/ci/export-models <out folder> <place1.rbxl> [place2.rbxl ...]
-- Groups with the same name are combined (e.g. Gear from two files). When two files hold a model with the
-- same name in the same group, the LATER file wins and the log says so.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local outDir = process.args[1]
assert(outDir and #process.args >= 2, "usage: lune run tools/ci/export-models <out folder> <place.rbxl> ...")
-- Only these groups are read by the game (ModelSwap, GearModels, KeeperLook, pets, MarketDressing trophies). Others are skipped.
local GROUPS = { "Creatures", "Characters", "Weapons", "Projectiles", "Gear", "Keepers", "Pets", "Props" }

local combined = {}
for i = 2, #process.args do
	local path = process.args[i]
	local game = roblox.deserializePlace(fs.readFile(path))
	local models = game:GetService("ServerStorage"):FindFirstChild("Models")
	if models == nil then
		print(`{path}: no ServerStorage.Models, skipped`)
		continue
	end
	for _, group in models:GetChildren() do
		if table.find(GROUPS, group.Name) == nil then
			print(`{path}: skipped Models.{group.Name} (not used by the game)`)
			continue
		end
		local target = combined[group.Name]
		if target == nil then
			target = roblox.Instance.new("Folder")
			target.Name = group.Name
			combined[group.Name] = target
		end
		for _, model in group:GetChildren() do
			local old = target:FindFirstChild(model.Name)
			if old then
				print(`{path}: Models.{group.Name}.{model.Name} replaces the copy from an earlier file`)
				old:Destroy()
			end
			model:Clone().Parent = target
		end
	end
end

-- Content that only exists on this PC (not uploaded to Roblox) would be missing in the cloud place.
local CONTENT_PROPS = {
	"MeshContent",
	"TextureContent",
	"ColorMapContent",
	"NormalMapContent",
	"MetalnessMapContent",
	"RoughnessMapContent",
	"MeshId",
	"TextureID",
	"TextureId",
	"ColorMap",
	"NormalMap",
	"MetalnessMap",
	"RoughnessMap",
	"AnimationId",
	"SoundId",
}
local problems = 0
fs.writeDir(outDir)
for name, folder in combined do
	for _, inst in folder:GetDescendants() do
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
				if problems <= 20 then
					print(`LOCAL CONTENT {inst:GetFullName()}.{prop} = {text}`)
				end
			end
		end
	end
	fs.writeFile(`{outDir}/{name}.rbxm`, roblox.serializeModel({ folder }))
	print(`wrote {outDir}/{name}.rbxm: {#folder:GetChildren()} models, {#folder:GetDescendants()} instances`)
end
print(`done. local-only content references: {problems}`)
