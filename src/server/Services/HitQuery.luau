--!strict
-- Server-side hit detection for an action's hit shape, plus range and line-of-sight checks.
-- Uses the server's own positions only; nothing the client says about hits is trusted.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local HealthService = require(script.Parent.HealthService)

type ActionDef = CombatConfig.ActionDef
type Combatant = HealthService.Combatant

local HitQuery = {}

local SHOW_SHAPES = RunService:IsStudio() and CombatConfig.Debug.ShowHitShapes

local function showShape(shape: Enum.PartType, cframe: CFrame, size: Vector3)
	local part = Instance.new("Part")
	part.Name = "HitShapeDebug"
	part.Shape = shape
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(255, 0, 0)
	part.Transparency = 0.75
	part.Size = size
	part.CFrame = cframe
	part.Parent = workspace
	Debris:AddItem(part, CombatConfig.Debug.HitShapeSeconds)
end

local function combatantParams(): OverlapParams
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = CollectionService:GetTagged(CombatConfig.Tag)
	return params
end

local function collect(parts: { BasePart }, attacker: Model): { Combatant }
	local seen: { [Model]: boolean } = {}
	local list: { Combatant } = {}
	for _, part in parts do
		local combatant = HealthService.findFromPart(part)
		if combatant and combatant.model ~= attacker and combatant.alive and not seen[combatant.model] then
			seen[combatant.model] = true
			table.insert(list, combatant)
		end
	end
	return list
end

-- Returns living combatants inside the action's shape, nearest first, at most MaxTargets.
function HitQuery.query(attacker: Model, root: BasePart, action: ActionDef, aim: Vector3): { Combatant }
	local origin = root.Position
	local shape = action.Shape
	local found: { Combatant } = {}

	if shape.Kind == "Box" then
		local flat = Vector3.new(aim.X, 0, aim.Z)
		local forward = if flat.Magnitude > 0.01 then flat.Unit else root.CFrame.LookVector
		local cframe = CFrame.lookAt(origin, origin + forward) * CFrame.new(0, 0, -action.Range / 2)
		local size = Vector3.new(shape.Width, shape.Height, action.Range)
		found = collect(workspace:GetPartBoundsInBox(cframe, size, combatantParams()), attacker)
		if SHOW_SHAPES then
			showShape(Enum.PartType.Block, cframe, size)
		end
	elseif shape.Kind == "Sphere" then
		local centre = origin + aim * action.Range
		found = collect(workspace:GetPartBoundsInRadius(centre, shape.Radius, combatantParams()), attacker)
		if SHOW_SHAPES then
			showShape(Enum.PartType.Ball, CFrame.new(centre), Vector3.one * shape.Radius * 2)
		end
	elseif shape.Kind == "Ray" then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { attacker }
		local result = workspace:Raycast(origin, aim * action.Range, params)
		if result then
			found = collect({ result.Instance :: BasePart }, attacker)
		end
		if SHOW_SHAPES then
			local length = if result then result.Distance else action.Range
			showShape(
				Enum.PartType.Block,
				CFrame.lookAt(origin, origin + aim) * CFrame.new(0, 0, -length / 2),
				Vector3.new(0.2, 0.2, length)
			)
		end
	end

	table.sort(found, function(a: Combatant, b: Combatant): boolean
		return (a.model:GetPivot().Position - origin).Magnitude < (b.model:GetPivot().Position - origin).Magnitude
	end)
	while #found > action.MaxTargets do
		table.remove(found)
	end
	return found
end

-- Sanity check on top of the shape: the target's centre must be within reach.
function HitQuery.inRange(root: BasePart, target: Combatant, action: ActionDef): boolean
	local reach = action.Range + CombatConfig.RangeTolerance
	if action.Shape.Kind == "Sphere" then
		reach += action.Shape.Radius
	end
	return (target.model:GetPivot().Position - root.Position).Magnitude <= reach
end

-- True if no wall stands between attacker and target. Other combatants never block.
function HitQuery.hasLineOfSight(root: BasePart, target: Combatant): boolean
	local origin = root.Position + Vector3.yAxis * CombatConfig.LineOfSightHeight
	local toTarget = target.model:GetPivot().Position - origin
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = CollectionService:GetTagged(CombatConfig.Tag)
	return workspace:Raycast(origin, toTarget, params) == nil
end

return HitQuery
