--!strict
-- Shared, cached query params for the hot paths (AI tick, hit queries, line of sight, ground probes).
-- Before: every call built a new RaycastParams / OverlapParams and a fresh GetTagged() array of all
-- combatants. Now the combatant list is kept from the tag's added / removed signals and copied into
-- the cached params only when it changed. Callers must treat the returned params as READ-ONLY.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)

local QueryParams = {}

local version = 0 -- bumps whenever a combatant is tagged or untagged
local list: { Instance } = {}
local listVersion = -1

local worldParams = RaycastParams.new()
worldParams.FilterType = Enum.RaycastFilterType.Exclude
local worldVersion = -1

local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Include
local overlapVersion = -1

local shotParams = RaycastParams.new()
shotParams.FilterType = Enum.RaycastFilterType.Exclude
shotParams.CollisionGroup = CombatConfig.CollisionGroups.Shots
local shotVersion = -1

CollectionService:GetInstanceAddedSignal(CombatConfig.Tag):Connect(function()
	version += 1
end)
CollectionService:GetInstanceRemovedSignal(CombatConfig.Tag):Connect(function()
	version += 1
end)

-- Every tagged combatant (shared array, rebuilt only after a change). Do not modify it.
function QueryParams.combatants(): { Instance }
	if listVersion ~= version then
		list = CollectionService:GetTagged(CombatConfig.Tag)
		listVersion = version
	end
	return list
end

-- Raycast against the world only: every combatant is excluded.
function QueryParams.world(): RaycastParams
	if worldVersion ~= version then
		worldParams.FilterDescendantsInstances = QueryParams.combatants()
		worldVersion = version
	end
	return worldParams
end

-- Raycast for a SHOT or a line of sight: every combatant is excluded (combatants never block each
-- other), and the cast belongs to the "Shots" collision group, so decor props do not stop it -
-- CanQuery = false alone does not keep them out of a raycast. See CombatConfig.CollisionGroups.
function QueryParams.shots(): RaycastParams
	if shotVersion ~= version then
		shotParams.FilterDescendantsInstances = QueryParams.combatants()
		shotVersion = version
	end
	return shotParams
end

-- Overlap queries that only see combatants.
function QueryParams.combatantsOnly(): OverlapParams
	if overlapVersion ~= version then
		overlapParams.FilterDescendantsInstances = QueryParams.combatants()
		overlapVersion = version
	end
	return overlapParams
end

return QueryParams
