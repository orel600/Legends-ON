--!strict
-- Grab primitive: the SERVER holds the target in front of the holder (target root anchored and
-- placed every frame), state Grabbed / Grabbing. Released on: timeout (HoldSeconds), the holder
-- taking a big enough hit (an ally frees you), any interrupt of either side (stun, Downed, death),
-- or either model leaving. Data comes from the action's Grab table.
-- The carry is clamped: at most MaxCarryDistance from where it was grabbed, never through walls,
-- never over a ledge; on release the target is put down on the ground.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ActionState = require(script.Parent.ActionState)
local CombatLog = require(script.Parent.CombatLog)
local HealthService = require(script.Parent.HealthService)
local MovementService = require(script.Parent.MovementService)

type GrabDef = CombatConfig.GrabDef

type Grab = {
	holder: Model,
	target: Model,
	targetRoot: BasePart,
	def: GrabDef,
	holderToken: number,
	targetToken: number,
	wasAnchored: boolean,
	origin: Vector3, -- target's position when grabbed (carry distance is measured from here)
	pivotHeight: number, -- target's pivot height above the ground when grabbed
	halfWidth: number, -- half the target's widest side, so its body never ends up inside a wall
	connection: RBXScriptConnection?,
	released: boolean,
}

local GrabService = {}

local byHolder: { [Model]: Grab } = {}
local byTarget: { [Model]: Grab } = {}

local Movement = CombatConfig.Movement

local function getRoot(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

local function worldParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = CollectionService:GetTagged(CombatConfig.Tag)
	return params
end

-- Height of the ground under `position`, or nil over a void / beyond GroundCheckDepth.
local function groundY(position: Vector3): number?
	local result =
		workspace:Raycast(position + Vector3.yAxis * 3, Vector3.yAxis * -Movement.GroundCheckDepth, worldParams())
	return if result then result.Position.Y else nil
end

-- Where the held target should be this frame: in front of the holder, but never further than
-- MaxCarryDistance from where it was grabbed, never through a wall, never over a ledge.
-- Returns nil to keep the target where it is.
local function holdCFrame(grab: Grab, holderRoot: BasePart): CFrame?
	local holderPosition = holderRoot.Position
	local desired = (holderRoot.CFrame * CFrame.new(0, 0, -grab.def.HoldDistance)).Position

	local fromOrigin = Vector3.new(desired.X - grab.origin.X, 0, desired.Z - grab.origin.Z)
	if fromOrigin.Magnitude > grab.def.MaxCarryDistance then
		desired = grab.origin + fromOrigin.Unit * grab.def.MaxCarryDistance
	end

	-- Walls: look past the target's centre by its half-width, at chest and knee height. The target's
	-- centre may come no closer to a wall than half-width + padding. If that leaves no room in front
	-- of the holder, keep the target where it is (never pull it into or through the holder).
	local toDesired = Vector3.new(desired.X - holderPosition.X, 0, desired.Z - holderPosition.Z)
	local length = toDesired.Magnitude
	if length > 0.01 then
		local direction = toDesired.Unit
		local clearance = grab.halfWidth + Movement.WallPadding
		local reach = length
		for _, drop in { 0, 1.5 } do
			local from = holderPosition - Vector3.yAxis * drop
			local wall = workspace:Raycast(from, direction * (length + clearance), worldParams())
			if wall then
				reach = math.min(reach, wall.Distance - clearance)
			end
		end
		if reach < clearance then
			return nil
		end
		desired = holderPosition + direction * reach + Vector3.yAxis * (desired.Y - holderPosition.Y)
	end

	local ground = groundY(desired)
	if not ground then
		return nil -- ledge: do not carry it into the void
	end
	local position = Vector3.new(desired.X, ground + grab.pivotHeight, desired.Z)
	local facing = Vector3.new(holderPosition.X - position.X, 0, holderPosition.Z - position.Z)
	if facing.Magnitude < 0.01 then
		return CFrame.new(position)
	end
	return CFrame.lookAt(position, position + facing)
end

local function release(grab: Grab, reason: string)
	if grab.released then
		return
	end
	grab.released = true
	if grab.connection then
		grab.connection:Disconnect()
	end
	byHolder[grab.holder] = nil
	byTarget[grab.target] = nil

	if grab.targetRoot.Parent then
		-- Drop it onto the ground before giving physics back (anchored NPCs would float otherwise).
		local pivot = grab.target:GetPivot()
		local ground = groundY(pivot.Position)
		if ground then
			grab.target:PivotTo(pivot.Rotation + Vector3.new(pivot.X, ground + grab.pivotHeight, pivot.Z))
		end
		grab.targetRoot.Anchored = grab.wasAnchored
	end
	grab.target:SetAttribute(CombatConfig.GrabbedByAttribute, nil)
	MovementService.exempt(grab.target, CombatConfig.Movement.ExemptGraceSeconds)

	ActionState.finish(grab.target, grab.targetToken, "released")
	if ActionState.isCurrent(grab.holder, grab.holderToken) then
		local token = ActionState.begin(grab.holder, "Recovery", grab.def.ReleaseRecovery, "grab released")
		ActionState.after(grab.holder, token, grab.def.ReleaseRecovery, "Idle")
	end
	CombatLog.line(grab.holder, grab.target, "grab", 0, `released:{reason}`)
end

-- Starts holding `target`. Returns false (nothing changes) if either side cannot take part.
function GrabService.grab(holder: Model, target: Model, def: GrabDef): boolean
	if byHolder[holder] or byTarget[holder] or byTarget[target] then
		return false
	end
	local targetCombatant = HealthService.get(target)
	local holderRoot = getRoot(holder)
	local targetRoot = getRoot(target)
	if not targetCombatant or not targetCombatant.alive or targetCombatant.downed then
		return false
	end
	if not holderRoot or not targetRoot then
		return false
	end

	local grab: Grab = {
		holder = holder,
		target = target,
		targetRoot = targetRoot,
		def = def,
		holderToken = 0,
		targetToken = 0,
		wasAnchored = targetRoot.Anchored,
		origin = target:GetPivot().Position,
		pivotHeight = 0,
		halfWidth = 0,
		connection = nil,
		released = false,
	}
	local startGround = groundY(grab.origin)
	grab.pivotHeight = if startGround then grab.origin.Y - startGround else 0
	local extents = target:GetExtentsSize()
	grab.halfWidth = math.max(extents.X, extents.Z) / 2
	-- Registered first, so the interrupts below are recognised as this grab's own.
	byHolder[holder] = grab
	byTarget[target] = grab
	grab.targetToken = ActionState.interrupt(target, "grabbed", "Grabbed", ActionState.FOREVER)
	grab.holderToken = ActionState.begin(holder, "Grabbing", ActionState.FOREVER, "grab")
	target:SetAttribute(CombatConfig.GrabbedByAttribute, holder.Name)

	targetRoot.Anchored = true
	MovementService.exempt(target, def.HoldSeconds + CombatConfig.Movement.ExemptGraceSeconds)
	grab.connection = RunService.Heartbeat:Connect(function()
		if holderRoot.Parent == nil or targetRoot.Parent == nil then
			release(grab, "model gone")
			return
		end
		local hold = holdCFrame(grab, holderRoot)
		if hold then
			target:PivotTo(hold)
		end
	end)
	task.delay(def.HoldSeconds, function()
		release(grab, "timeout")
	end)
	CombatLog.line(holder, target, "grab", 0, "grabbed")
	return true
end

function GrabService.isGrabbed(model: Model): boolean
	return byTarget[model] ~= nil
end

function GrabService.start()
	ActionState.onInterrupt(function(model: Model, cause: string)
		local asHolder = byHolder[model]
		if asHolder and cause ~= "grab" then
			release(asHolder, `holder {cause}`)
		end
		local asTarget = byTarget[model]
		if asTarget and cause ~= "grabbed" then
			release(asTarget, `target {cause}`)
		end
	end)
	HealthService.onDamaged(function(combatant: HealthService.Combatant, amount: number)
		local grab = byHolder[combatant.model]
		if grab and amount >= grab.def.BreakOnHolderDamage then
			release(grab, "holder hit")
		end
	end)
	HealthService.onRemoved(function(combatant: HealthService.Combatant)
		local asHolder = byHolder[combatant.model]
		if asHolder then
			release(asHolder, "holder removed")
		end
		local asTarget = byTarget[combatant.model]
		if asTarget then
			release(asTarget, "target removed")
		end
	end)
end

return GrabService
