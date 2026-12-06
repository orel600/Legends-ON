--!strict
-- Roblox draws at most 31 Highlights at once. Epic / Legendary gear carries one soft "TierWash" Highlight
-- per piece (GearWorn / GearModels, tag GearConfig.WashTag), up to 6 per hero. This keeps the wash on
-- your own hero and the nearest few other owners (heroes or dropped items); the rest are switched off
-- locally, so the engine never runs out and silently drops the wanted ones (Asta 3, PR 281). Local only.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local GearConfig = require(ReplicatedStorage.Shared.Config.GearConfig)

local TierWash = {}

local function ownerOf(highlight: Highlight): Instance
	local node: Instance? = highlight.Parent
	while node and node ~= workspace do
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then
			return node
		end
		node = node.Parent
	end
	return highlight.Adornee or highlight
end

local function positionOf(owner: Instance): Vector3?
	if owner:IsA("Model") then
		return owner:GetPivot().Position
	elseif owner:IsA("BasePart") then
		return owner.Position
	end
	return nil
end

function TierWash.start()
	local budget = GearConfig.WashBudget
	task.spawn(function()
		while true do
			task.wait(budget.Interval)
			local camera = workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else Vector3.zero
			local mine = Players.LocalPlayer.Character
			local groups: { [Instance]: { Highlight } } = {}
			for _, instance in CollectionService:GetTagged(GearConfig.WashTag) do
				if instance:IsA("Highlight") and instance:IsDescendantOf(workspace) then
					local owner = ownerOf(instance)
					local list = groups[owner]
					if not list then
						list = {}
						groups[owner] = list
					end
					table.insert(list, instance)
				end
			end
			local order: { { owner: Instance, d: number } } = {}
			for owner in groups do
				local at = positionOf(owner)
				table.insert(
					order,
					{ owner = owner, d = if owner == mine then -1 else if at then (at - eye).Magnitude else math.huge }
				)
			end
			table.sort(order, function(a, b)
				return a.d < b.d
			end)
			for rank, entry in order do
				local on = rank <= budget.Owners and (entry.d < budget.MaxDistance)
				for _, highlight in groups[entry.owner] do
					if highlight.Enabled ~= on then
						highlight.Enabled = on
					end
				end
			end
		end
	end)
end

return TierWash
