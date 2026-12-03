-- Sort models brought in with Studio's Insert from File (MAX, Orel's yes 2.12.2026) into
-- ServerStorage.Models.<Group>, the way tools/ci/merge-place.luau does: model by model, the group = the
-- file's root Folder name. ARI's rule on top: NOTHING is replaced or deleted. If a same-name model already
-- exists in the group, that model is left where it is and reported (DRY_RUN shows it before any move).
-- Paste into execute_luau (Edit) with the Studio lock. Set DRY_RUN = false only after reading the dry run.
local DRY_RUN = true
local GROUPS = { Creatures = true, Gear = true, Keepers = true, Pets = true, Props = true }
local ServerStorage = game:GetService("ServerStorage")
local Models = ServerStorage:FindFirstChild("Models")
assert(Models, "no ServerStorage.Models")

-- Inserted roots: a Folder named after a group, anywhere EXCEPT the real ServerStorage.Models.<Group>.
local roots = {}
for _, container in { workspace, ServerStorage, game:GetService("ReplicatedStorage") } do
	for _, d in container:GetDescendants() do
		if d:IsA("Folder") and GROUPS[d.Name] and d.Parent ~= Models and not d:IsDescendantOf(Models) then
			table.insert(roots, d)
		end
	end
end

local lines, moved, clashes = {}, 0, 0
for _, root in roots do
	local target = Models:FindFirstChild(root.Name)
	table.insert(lines, `root {root:GetFullName()} ({#root:GetChildren()} models) -> Models.{root.Name}{if target then "" else " (new group folder)"}`)
	for _, model in root:GetChildren() do
		if model:IsA("Folder") and GROUPS[model.Name] then
			continue -- a nested import root (Insert from File into a selected folder), handled on its own
		end
		local existing = target and target:FindFirstChild(model.Name)
		if existing then
			clashes += 1
			table.insert(lines, `  CLASH {model.Name}: Models.{root.Name}.{model.Name} already exists - left alone, import kept in {root:GetFullName()}`)
		else
			table.insert(lines, `  {if DRY_RUN then "would move" else "moved"} {model.Name} [{model.ClassName}, {#model:GetDescendants()} descendants]`)
			if not DRY_RUN then
				if not target then
					target = Instance.new("Folder")
					target.Name = root.Name
					target.Parent = Models
				end
				model.Parent = target
			end
			moved += 1
		end
	end
	-- Empty import folders are LEFT in place: removing them is a delete (CLAUDE.md rule 10, Orel's yes).
end
if not DRY_RUN then
	game:GetService("ChangeHistoryService"):SetWaypoint("ARI: sort imported models into ServerStorage.Models")
end
table.insert(lines, `{if DRY_RUN then "DRY RUN" else "DONE"}: {#roots} import roots, {moved} models {if DRY_RUN then "to move" else "moved"}, {clashes} clashes`)
return table.concat(lines, string.char(10))
