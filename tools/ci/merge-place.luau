--!nocheck
-- Merges a fresh Rojo build into the current test place, so Studio-only content is kept.
-- Usage: lune run tools/ci/merge-place <base.rbxl> <code.rbxl> <out.rbxl>
--
-- Why: real models (Meshy monsters, weapons, NPCs) are imported into the PLACE (ServerStorage.Models),
-- not into Rojo. Saving a plain `rojo build` would wipe them. So we take the place as it is now and
-- replace ONLY the folders that default.project.json mounts with "$path" (the game code), like
-- `rojo serve` does in Studio. Everything else (models, terrain, lighting, Studio parts) stays.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local basePath, codePath, outPath = process.args[1], process.args[2], process.args[3]
-- Pass "--allow-no-models" only on purpose: by default a place without ServerStorage.Models is refused,
-- because saving it would mean the download gave us the wrong (or an empty) place.
local allowNoModels = process.args[4] == "--allow-no-models"
if not (basePath and codePath and outPath) then
	error("usage: lune run tools/ci/merge-place <base.rbxl> <code.rbxl> <out.rbxl>")
end

-- Every "$path" mount in the Rojo project, as a list of names from the DataModel down.
local project = serde.decode("json", fs.readFile("default.project.json"))
local mounts = {}
local function walk(node, names)
	if node["$path"] ~= nil and #names > 0 then
		table.insert(mounts, table.clone(names))
		return
	end
	for key, child in node do
		if type(child) == "table" and string.sub(key, 1, 1) ~= "$" then
			local nextNames = table.clone(names)
			table.insert(nextNames, key)
			walk(child, nextNames)
		end
	end
end
walk(project.tree, {})
table.sort(mounts, function(a, b)
	return table.concat(a, ".") < table.concat(b, ".")
end)
assert(#mounts > 0, "no $path mounts found in default.project.json")

local base = roblox.deserializePlace(fs.readFile(basePath))
local code = roblox.deserializePlace(fs.readFile(codePath))

-- Sanity: the base must look like a real game place, or we stop before touching anything.
for _, service in { "Workspace", "ServerScriptService", "ReplicatedStorage", "ServerStorage" } do
	assert(base:FindFirstChildOfClass(service) ~= nil, `base place has no {service}; refusing to merge`)
end

local function find(root, names, upTo)
	local node = root
	for i = 1, upTo do
		local child = node:FindFirstChild(names[i])
		if child == nil then
			return nil, node, i
		end
		node = child
	end
	return node
end

for _, names in mounts do
	local label = table.concat(names, ".")
	local fresh = find(code, names, #names)
	assert(fresh ~= nil, `Rojo build has no {label}`)

	-- Walk the base to the parent, creating any missing middle level from the code build.
	local parent = base
	for i = 1, #names - 1 do
		local child = parent:FindFirstChild(names[i])
		if child == nil then
			local source = find(code, names, i)
			child = source:Clone()
			child:ClearAllChildren()
			child.Parent = parent
		end
		parent = child
	end

	-- Remove every old copy with this name (a Studio sync can leave duplicates), then add the fresh one.
	local removed = 0
	for _, old in parent:GetChildren() do
		if old.Name == names[#names] then
			old:Destroy()
			removed += 1
		end
	end
	fresh:Clone().Parent = parent
	print(`replaced {label} (old copies removed: {removed})`)
end

-- Report what Studio-only content was kept, so the log shows models were not lost.
local models = base:GetService("ServerStorage"):FindFirstChild("Models")
if models then
	local groups = {}
	for _, group in models:GetChildren() do
		table.insert(groups, `{group.Name}({#group:GetChildren()})`)
	end
	table.sort(groups)
	print(`kept ServerStorage.Models: {table.concat(groups, ", ")}`)
elseif allowNoModels then
	print("WARNING: the current place has no ServerStorage.Models; creatures and gear will use placeholders")
else
	error("the downloaded place has no ServerStorage.Models; stopping so the imported models are not lost")
end

fs.writeFile(outPath, roblox.serializePlace(base))
print(`wrote {outPath}`)
