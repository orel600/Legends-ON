--!strict
-- Readability in the dark: a red outline (silhouette rim) on the nearest creatures, client-side only.
-- Roblox draws at most 31 Highlights at once, so only the nearest MaxCount creatures within Range
-- get one (the hit flash in CombatFeedback uses a few more). Refreshed a few times per second.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaConfig = require(ReplicatedStorage.Shared.Config.ArenaConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local PerfConfig = require(ReplicatedStorage.Shared.Config.PerfConfig)
local UiKit = require(script.Parent.UiKit)
local RunView = require(script.Parent.RunView)

local Settings = ArenaConfig.Readability.CreatureRim

local CreatureRim = {}

local rims: { [Model]: Highlight } = {}

-- Phones in the open world get fewer, closer outlines (each Highlight is a render pass). A run
-- (Orel's arena) keeps the full numbers.
local function limits(): (number, number)
	local inRun = RunView.inRun()
	if UiKit.isTouch() and not inRun then
		return PerfConfig.Phone.RimMaxCount, PerfConfig.Phone.RimRange
	end
	return Settings.MaxCount, Settings.Range
end

local function makeRim(model: Model): Highlight
	local highlight = Instance.new("Highlight")
	highlight.Name = "CreatureRim"
	highlight.FillTransparency = 1
	highlight.OutlineColor = Settings.Color
	highlight.OutlineTransparency = Settings.OutlineTransparency
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = model
	highlight.Parent = model
	return highlight
end

local function refresh()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local origin = camera.CFrame.Position
	local maxCount, range = limits()
	local candidates: { { model: Model, distance: number } } = {}
	for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
		if instance:IsA("Model") and instance:GetAttribute("Creature") ~= nil then
			local health = instance:GetAttribute(CombatConfig.HealthAttribute)
			local distance = (instance:GetPivot().Position - origin).Magnitude
			if type(health) == "number" and health > 0 and distance <= range then
				table.insert(candidates, { model = instance, distance = distance })
			end
		end
	end
	table.sort(candidates, function(a, b): boolean
		return a.distance < b.distance
	end)
	local keep: { [Model]: boolean } = {}
	for index = 1, math.min(#candidates, maxCount) do
		local model = candidates[index].model
		keep[model] = true
		if not rims[model] or rims[model].Parent == nil then
			rims[model] = makeRim(model)
		end
	end
	for model, highlight in rims do
		if not keep[model] then
			highlight:Destroy()
			rims[model] = nil
		end
	end
end

-- How many creature rims are on screen now (CharacterOutline takes what is left of the budget).
function CreatureRim.count(): number
	local n = 0
	for _, highlight in rims do
		if highlight.Parent then
			n += 1
		end
	end
	return n
end

function CreatureRim.start()
	task.spawn(function()
		while true do
			task.wait(Settings.RefreshSeconds)
			refresh()
		end
	end)
end

return CreatureRim
