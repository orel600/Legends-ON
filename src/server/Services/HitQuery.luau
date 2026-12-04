--!strict
-- Server-side hit detection for an action's hit shape, plus range and line-of-sight checks.
-- Uses the server's own positions only; nothing the client says about hits is trusted.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local HealthService = require(script.Parent.HealthService)
local Perf = require(script.Parent.Perf)
local QueryParams = require(script.Parent.QueryParams)

type ActionDef = CombatConfig.ActionDef
type Combatant = HealthService.Combatant

local HitQuery = {}

-- Studio only; "/dbg shapes on|off" toggles it at runtime (e.g. for clean screenshots).
local showShapes = RunService:IsStudio() and CombatConfig.Debug.ShowHitShapes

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
	return QueryParams.combatantsOnly() -- cached (was a new OverlapParams + GetTagged per query)
end

-- Same-team non-players are left out silently so they never use up MaxTargets (a creature's swing
-- skips the creature beside it and still reaches the player). Players keep the old path: with
-- friendly fire off they are rejected later with a log line.
local function collect(parts: { BasePart }, attacker: Model): { Combatant }
	local seen: { [Model]: boolean } = {}
	local list: { Combatant } = {}
	local self = HealthService.get(attacker)
	for _, part in parts do
		local combatant = HealthService.findFromPart(part)
		if
			combatant
			and combatant.model ~= attacker
			and combatant.alive
			and not combatant.downed
			and not seen[combatant.model]
			and not (self and self.team ~= "Players" and self.team == combatant.team)
		then
			seen[combatant.model] = true
			table.insert(list, combatant)
		end
	end
	return list
end

-- Gauche 3: players' melee boxes are a little more forgiving (CombatConfig.PlayerHitAssist).
local function assistFor(attacker: Model): (number, number)
	local self = HealthService.get(attacker)
	if self and self.player then
		local assist = CombatConfig.PlayerHitAssist
		return assist.BoxExtraWidth, assist.BoxExtraRange
	end
	return 0, 0
end

-- Returns living combatants inside the action's shape, nearest first, at most MaxTargets.
-- probe = a look-ahead (CreatureService before a swing): no debug shape drawn, no MaxTargets cut.
local function query(attacker: Model, root: BasePart, action: ActionDef, aim: Vector3, probe: boolean?): { Combatant }
	local showShapes = showShapes and not probe
	local origin = HitQuery.originFor(root, action, aim)
	local shape = action.Shape
	local found: { Combatant } = {}
	if not shape then
		return found
	end

	if shape.Kind == "Box" then
		local flat = Vector3.new(aim.X, 0, aim.Z)
		local forward = if flat.Magnitude > 0.01 then flat.Unit else root.CFrame.LookVector
		local extraWidth, extraRange = assistFor(attacker)
		local reach = action.Range + extraRange
		local cframe = CFrame.lookAt(origin, origin + forward) * CFrame.new(0, 0, -reach / 2)
		local size = Vector3.new(shape.Width + extraWidth, shape.Height, reach)
		found = collect(workspace:GetPartBoundsInBox(cframe, size, combatantParams()), attacker)
		if showShapes then
			showShape(Enum.PartType.Block, cframe, size)
		end
	elseif shape.Kind == "Sphere" then
		local centre = origin + aim * action.Range
		found = collect(workspace:GetPartBoundsInRadius(centre, shape.Radius, combatantParams()), attacker)
		if showShapes then
			showShape(Enum.PartType.Ball, CFrame.new(centre), Vector3.one * shape.Radius * 2)
		end
	elseif shape.Kind == "AreaBox" then
		local cframe = CFrame.new(origin) * root.CFrame.Rotation
		found = collect(workspace:GetPartBoundsInBox(cframe, shape.Size, combatantParams()), attacker)
		if showShapes then
			showShape(Enum.PartType.Block, cframe, shape.Size)
		end
	elseif shape.Kind == "Cone" then
		-- Everything within Range whose direction (flat) is inside the cone's angle around the aim.
		local flat = Vector3.new(aim.X, 0, aim.Z)
		local forward = if flat.Magnitude > 0.01 then flat.Unit else root.CFrame.LookVector
		local minDot = math.cos(math.rad(shape.AngleDegrees / 2))
		local inRadius = collect(workspace:GetPartBoundsInRadius(origin, action.Range, combatantParams()), attacker)
		for _, combatant in inRadius do
			local offset = combatant.model:GetPivot().Position - origin
			local flatOffset = Vector3.new(offset.X, 0, offset.Z)
			if flatOffset.Magnitude < 0.5 or flatOffset.Unit:Dot(forward) >= minDot then
				table.insert(found, combatant)
			end
		end
		if showShapes then
			showShape(Enum.PartType.Ball, CFrame.new(origin + forward * action.Range / 2), Vector3.one * action.Range)
		end
	elseif shape.Kind == "Ray" then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		-- Shots pass through the shooter's own (non-player) team instead of being blocked by them.
		local ignore: { Instance } = { attacker }
		local self = HealthService.get(attacker)
		if self and self.team ~= "Players" then
			for _, tagged in QueryParams.combatants() do
				local other = if tagged:IsA("Model") then HealthService.get(tagged) else nil
				if other and other.team == self.team then
					table.insert(ignore, tagged)
				end
			end
		end
		params.FilterDescendantsInstances = ignore
		local result = workspace:Raycast(origin, aim * action.Range, params)
		if result then
			found = collect({ result.Instance :: BasePart }, attacker)
		end
		if showShapes then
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
	while not probe and #found > action.MaxTargets do
		table.remove(found)
	end
	return found
end

function HitQuery.query(attacker: Model, root: BasePart, action: ActionDef, aim: Vector3): { Combatant }
	local started = Perf.start()
	local found = query(attacker, root, action, aim)
	Perf.stop("HitQuery", started)
	return found
end

-- Would this action, started now with this aim, have `target` inside its hit shape? The same
-- geometry the swing itself uses (HitQuery.query), so a creature can tell "in reach" from "in shape":
-- a 3D distance check passes a target 5 studs below the boss's dais, while the 5-high melee box
-- centred on the boss's root misses it (QUINN 4.12: "rejected:no target in shape").
function HitQuery.shapeHas(attacker: Model, root: BasePart, action: ActionDef, aim: Vector3, target: Model): boolean
	local started = Perf.start()
	local found = query(attacker, root, action, aim, true)
	Perf.stop("HitQuery", started)
	for _, combatant in found do
		if combatant.model == target then
			return true
		end
	end
	return false
end

-- Sanity check on top of the shape: the target's centre must be within reach.
-- Where an action's hit shape and range start: the root, or (rule 2) the attacking part.
function HitQuery.originFor(root: BasePart, action: ActionDef, aim: Vector3?): Vector3
	local offset = action.OriginOffset
	if not offset then
		return root.Position
	end
	local direction = aim or root.CFrame.LookVector
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local forward = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	return (CFrame.lookAt(root.Position, root.Position + forward) * CFrame.new(offset)).Position
end

function HitQuery.inRange(root: BasePart, target: Combatant, action: ActionDef, aim: Vector3?): boolean
	local reach = action.Range + CombatConfig.RangeTolerance
	local shape = action.Shape
	if shape and shape.Kind == "Box" then
		local owner = root.Parent
		if owner and owner:IsA("Model") then
			local _, extraRange = assistFor(owner)
			reach += extraRange
		end
	end
	if shape and shape.Kind == "Sphere" then
		reach += shape.Radius
	end
	return (target.model:GetPivot().Position - HitQuery.originFor(root, action, aim)).Magnitude <= reach
end

-- True if no wall stands between attacker and target. Other combatants never block, and neither
-- does decor (QueryParams.shots: tents and staves are not walls).
function HitQuery.hasLineOfSight(root: BasePart, target: Combatant): boolean
	local origin = root.Position + Vector3.yAxis * CombatConfig.LineOfSightHeight
	local toTarget = target.model:GetPivot().Position - origin
	local started = Perf.start()
	local clear = workspace:Raycast(origin, toTarget, QueryParams.shots()) == nil
	Perf.stop("LineOfSight", started)
	return clear
end

-- True if `fromPosition` is inside the target's back arc (arcDegrees wide, centred behind it).
-- Used for backstab bonuses and to let hits from behind bypass guard.
function HitQuery.isBehind(target: Model, fromPosition: Vector3, arcDegrees: number): boolean
	local pivot = target:GetPivot()
	local toFrom = Vector3.new(fromPosition.X - pivot.Position.X, 0, fromPosition.Z - pivot.Position.Z)
	local back = Vector3.new(-pivot.LookVector.X, 0, -pivot.LookVector.Z)
	if toFrom.Magnitude < 0.01 or back.Magnitude < 0.01 then
		return false
	end
	return toFrom.Unit:Dot(back.Unit) >= math.cos(math.rad(arcDegrees / 2))
end

-- Lock-on rule: the target must be a living combatant (not the user), within the action's reach,
-- and visible. Returns the combatant, or nil and a reason.
function HitQuery.validateLockOn(
	attacker: Model,
	root: BasePart,
	target: Instance?,
	action: ActionDef
): (Combatant?, string?)
	if not target or not target:IsA("Model") or target == attacker then
		return nil, "no lock-on target"
	end
	local combatant = HealthService.get(target)
	if not combatant or not combatant.alive or combatant.downed then
		return nil, "lock-on target not alive"
	end
	if not HitQuery.inRange(root, combatant, action) then
		return nil, "lock-on target out of range"
	end
	if not HitQuery.hasLineOfSight(root, combatant) then
		return nil, "lock-on target not visible"
	end
	return combatant, nil
end

function HitQuery.setShowShapes(on: boolean)
	showShapes = RunService:IsStudio() and on
end

function HitQuery.isShowingShapes(): boolean
	return showShapes
end

return HitQuery
