--!nocheck
-- Merges a fresh Rojo build into the current test place, so Studio-only content is kept.
-- Usage: lune run tools/ci/merge-place <base.rbxl> <code.rbxl> <out.rbxl> [--models <dir>] [--require-models]
--   --models <dir>     put every <dir>/<Group>.rbxm into ServerStorage.Models.<Group> (model by model,
--                      same name replaced, others kept). The repo's models/ folder, exported with
--                      tools/ci/export-models.luau from the local place files that hold the imported models.
--   --require-models   stop if the result has no models at all, so a place without them is never saved.
--   --skip-models <p>  leave out every models/ file whose name starts with <p> (repeatable). For Nir's
--                      test place: Orel's Orel_*.rbxm reference meshes his account owns, which Roblox
--                      refuses to load in RonRonNoa29's place ("User is not authorized to access
--                      Asset") - a swapped model would be INVISIBLE. Drop the flag once they are shared.
--   --workspace-attribute <Name>=<true|false|number|text>   set an attribute on Workspace (per-place switches,
--                      e.g. SoloLaterStages=true on Nir's test place only).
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
local modelsDir, requireModels = nil, false
local skipPrefixes: { string } = {}
local attributes = {}
do
	local i = 4
	while process.args[i] do
		local arg = process.args[i]
		if arg == "--models" then
			modelsDir = process.args[i + 1]
			i += 2
		elseif arg == "--skip-models" then
			local prefix = process.args[i + 1]
			assert(prefix, "--skip-models needs a file name prefix")
			table.insert(skipPrefixes, prefix)
			i += 2
		elseif arg == "--require-models" then
			requireModels = true
			i += 1
		elseif arg == "--workspace-attribute" then
			local name, raw = string.match(process.args[i + 1] or "", "^([%w_]+)=(.*)$")
			assert(name, "--workspace-attribute needs Name=value")
			local value: any = raw
			if raw == "true" then
				value = true
			elseif raw == "false" then
				value = false
			elseif tonumber(raw) then
				value = tonumber(raw)
			end
			attributes[name] = value
			i += 2
		else
			error(`unknown option {arg}`)
		end
	end
end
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

-- QA leftovers: test copies a tester drops into the live place (Team Create) are named QA_*. They must
-- never ride along into a save or a publish (3.12: 8 QA_* copies were briefly in the published place).
do
	local leftovers = {}
	for _, instance in base:GetDescendants() do
		if string.sub(instance.Name, 1, 3) == "QA_" then
			table.insert(leftovers, instance)
		end
	end
	for _, instance in leftovers do
		if instance.Parent ~= nil then
			print(`removed QA leftover {instance:GetFullName()}`)
			instance:Destroy()
		end
	end
	print(`QA leftovers removed: {#leftovers}`)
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

-- Service properties from default.project.json ("$properties" on a top-level service), e.g. StarterPlayer
-- CharacterJumpPower = 0 (no jump, Nir 30.11). Only these services, so Studio-tuned Lighting etc. stay.
local PROPERTY_SERVICES = { "StarterPlayer" }
for _, serviceName in PROPERTY_SERVICES do
	local node = project.tree[serviceName]
	local props = node and node["$properties"]
	if props then
		local fresh = code:GetService(serviceName)
		local target = base:GetService(serviceName)
		for prop in props do
			target[prop] = fresh[prop]
			print(`{serviceName}.{prop} = {tostring(fresh[prop])}`)
		end
	end
end

-- Models from the repo: ServerStorage.Models.<Group>.<model>, replacing same-name models only.
if modelsDir then
	assert(fs.isDir(modelsDir), `no {modelsDir}/ folder: export the models first (tools/ci/export-models.luau)`)
	local serverStorage = base:GetService("ServerStorage")
	local root = serverStorage:FindFirstChild("Models")
	if root == nil then
		root = roblox.Instance.new("Folder")
		root.Name = "Models"
		root.Parent = serverStorage
	end
	for _, file in fs.readDir(modelsDir) do
		local skipped = false
		for _, prefix in skipPrefixes do
			if string.sub(file, 1, #prefix) == prefix then
				skipped = true
			end
		end
		if skipped then
			print(`skipped models file {file} (--skip-models)`)
		elseif string.match(file, "%.rbxm$") then
			for _, source in roblox.deserializeModel(fs.readFile(`{modelsDir}/{file}`)) do
				local group = root:FindFirstChild(source.Name)
				if group == nil then
					group = roblox.Instance.new("Folder")
					group.Name = source.Name
					group.Parent = root
				end
				for _, model in source:GetChildren() do
					local old = group:FindFirstChild(model.Name)
					if old then
						old:Destroy()
					end
					model:Clone().Parent = group
				end
				print(`added models from {file}: Models.{source.Name} ({#source:GetChildren()})`)
			end
		end
	end
end

for name, value in attributes do
	base:GetService("Workspace"):SetAttribute(name, value)
	print(`Workspace attribute {name} = {tostring(value)}`)
end

-- Report the models in the result, so the log shows nothing was lost.
local models = base:GetService("ServerStorage"):FindFirstChild("Models")
if models and #models:GetChildren() > 0 then
	local groups = {}
	for _, group in models:GetChildren() do
		table.insert(groups, `{group.Name}({#group:GetChildren()})`)
	end
	table.sort(groups)
	print(`ServerStorage.Models: {table.concat(groups, ", ")}`)
elseif requireModels then
	error("no ServerStorage.Models in the place or in models/; stopping so a place without models is not saved")
else
	print("WARNING: no ServerStorage.Models; creatures and gear will use placeholders")
end

fs.writeFile(outPath, roblox.serializePlace(base))
print(`wrote {outPath}`)
