--!strict
-- Grab primitive: the SERVER holds the target in front of the holder (target root anchored and
-- placed every frame), state Grabbed / Grabbing. Released on: timeout (HoldSeconds), the holder
-- taking a big enough hit (an ally frees you), any interrupt of either side (stun, Downed, death),
-- or either model leaving. Data comes from the action's Grab table.
-- The carry is clamped: at most MaxCarryDistance from where it was grabbed, never through walls,
-- never over a ledge; LiftHeight holds it up in the air; on release it is put down on the ground.
-- Rules: models with the CannotBeGrabbed attribute are never grabbed; a released target is immune
-- for GrabImmunitySeconds (no chain-locking). A grab can start with a pull (hook 4A) along a
-- checked path, and end with a throw (wall-checked arc, one landing hit per target).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ActionState = require(script.Parent.ActionState)
local CombatLog = require(script.Parent.CombatLog)
local HealthService = require(script.Parent.HealthService)
local QueryParams = require(script.Parent.QueryParams)
local MovementService = require(script.Parent.MovementService)

type GrabDef = CombatConfig.GrabDef
type ThrowDef = CombatConfig.ThrowDef

type Grab = {
	holder: Model,
	target: Model,
	targetRoot: BasePart,
	def: GrabDef,
	holderToken: number,
	targetToken: number,
	wasAnchored: boolean,
	origin: Vector3, -- carry distance is measured from here
	pivotHeight: number, -- target's pivot height above the ground when grabbed
	halfWidth: number, -- half the target's widest side, so its body never ends up inside a wall
	holdDistance: number, -- HoldDistance, pushed out so a wide body still fits in front of the holder
	pullFrom: Vector3?, -- set while being pulled in (hook 4A)
	pullStarted: number,
	pullDelay: number, -- hangs on the hook this long before the yank
	pullSeconds: number,
	connection: RBXScriptConnection?,
	released: boolean,
}

local GrabService = {}

type Launch = { token: number, root: BasePart, wasAnchored: boolean, pivotHeight: number, ended: boolean }

local byHolder: { [Model]: Grab } = {}
local launched: { [Model]: Launch } = {} -- targets in the air with no holder (warrior launcher)
local byTarget: { [Model]: Grab } = {}
local immuneUntil: { [Model]: number } = {}

local Movement = CombatConfig.Movement
local CLAMP_EPSILON = 1e-3 -- float tolerance for the room-in-front check

local function getRoot(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

local function worldParams(): RaycastParams
	return QueryParams.world() -- cached, read-only (used every frame while holding)
end

local groundY = MovementService.groundY

-- Where the held target should be this frame: in front of the holder, but never further than
-- MaxCarryDistance from where it was grabbed, never through a wall, never over a ledge.
-- Returns nil to keep the target where it is.
local function holdCFrame(grab: Grab, holderRoot: BasePart, lift: number): CFrame?
	local holderPosition = holderRoot.Position
	local desired = (holderRoot.CFrame * CFrame.new(0, 0, -grab.holdDistance)).Position

	local fromOrigin = Vector3.new(desired.X - grab.origin.X, 0, desired.Z - grab.origin.Z)
	if fromOrigin.Magnitude > grab.def.MaxCarryDistance then
		desired = grab.origin + fromOrigin.Unit * grab.def.MaxCarryDistance
	end

	-- Walls: look past the target's centre by its half-width, at chest and knee height. The target's
	-- centre may come no closer to a wall than half-width + padding. If that leaves no room for the
	-- target's body in front of the holder's body (half-width + HolderClearance), keep the target
	-- where it is (never pull it into or through the holder). In the open nothing is clamped.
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
		if reach + CLAMP_EPSILON < grab.halfWidth + Movement.HolderClearance then
			return nil
		end
		desired = holderPosition + direction * reach + Vector3.yAxis * (desired.Y - holderPosition.Y)
	end

	local ground = groundY(desired)
	if not ground then
		return nil -- ledge: do not carry it into the void
	end
	local position = Vector3.new(desired.X, ground + grab.pivotHeight + lift, desired.Z)
	local facing = Vector3.new(holderPosition.X - position.X, 0, holderPosition.Z - position.Z)
	if facing.Magnitude < 0.01 then
		return CFrame.new(position)
	end
	return CFrame.lookAt(position, position + facing)
end

-- Puts the target back on the ground and gives its physics back.
local function putDown(grab: Grab)
	if grab.targetRoot.Parent then
		local pivot = grab.target:GetPivot()
		local ground = groundY(pivot.Position)
		if ground then
			grab.target:PivotTo(pivot.Rotation + Vector3.new(pivot.X, ground + grab.pivotHeight, pivot.Z))
		end
		grab.targetRoot.Anchored = grab.wasAnchored
	end
	grab.target:SetAttribute(CombatConfig.GrabbedByAttribute, nil)
	MovementService.exempt(grab.target, Movement.ExemptGraceSeconds)
	immuneUntil[grab.target] = ActionState.now() + CombatConfig.GrabImmunitySeconds
end

-- Stops the hold (no state changes). Returns false if it was already stopped.
local function detach(grab: Grab): boolean
	if grab.released then
		return false
	end
	grab.released = true
	if grab.connection then
		grab.connection:Disconnect()
	end
	byHolder[grab.holder] = nil
	byTarget[grab.target] = nil
	return true
end

local function release(grab: Grab, reason: string)
	if not detach(grab) then
		return
	end
	putDown(grab)
	ActionState.finish(grab.target, grab.targetToken, "released")
	if ActionState.isCurrent(grab.holder, grab.holderToken) then
		local token = ActionState.begin(grab.holder, "Recovery", grab.def.ReleaseRecovery, "grab released")
		ActionState.after(grab.holder, token, grab.def.ReleaseRecovery, "Idle")
	end
	CombatLog.line(grab.holder, grab.target, "grab", 0, `released:{reason}`)
end

-- Why `target` cannot be grabbed by `holder` right now, or nil if it can.
function GrabService.cannotGrab(holder: Model, target: Model): string?
	if byHolder[holder] or byTarget[holder] then
		return "holder busy"
	end
	if byTarget[target] then
		return "already grabbed"
	end
	if launched[target] then
		return "target airborne" -- nobody grabs a launched target: one owner of its movement at a time
	end
	if target:GetAttribute(CombatConfig.CannotBeGrabbedAttribute) == true then
		return "cannot be grabbed"
	end
	if ActionState.now() < (immuneUntil[target] or 0) then
		return "grab immunity"
	end
	local combatant = HealthService.get(target)
	if not combatant or not combatant.alive or combatant.downed then
		return "target not alive"
	end
	if not getRoot(holder) or not getRoot(target) then
		return "no root part"
	end
	return nil
end

-- Checks a straight pull from `from` to `to` for a body `halfWidth` wide: no walls, no void.
local function pullPathClear(from: Vector3, to: Vector3, halfWidth: number): boolean
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local length = flat.Magnitude
	if length < 0.01 then
		return true
	end
	local direction = flat.Unit
	local centre = from + Vector3.yAxis * Movement.CastOffsetY
	local size = Vector3.new(halfWidth * 2, Movement.CastSize.Y, 1)
	if workspace:Blockcast(CFrame.lookAt(centre, centre + direction), size, direction * length, worldParams()) then
		return false
	end
	local step = 0
	while step <= length do
		if not groundY(from + direction * step) then
			return false
		end
		step += 2
	end
	return true
end

-- Starts holding `target`. pullSeconds > 0 first pulls it in (hook 4A). Returns a reason on failure
-- (nothing changes then).
function GrabService.grab(holder: Model, target: Model, def: GrabDef, pullSeconds: number?): string?
	local reason = GrabService.cannotGrab(holder, target)
	if reason then
		return reason
	end
	local holderRoot = getRoot(holder) :: BasePart
	local targetRoot = getRoot(target) :: BasePart
	local start = target:GetPivot().Position
	local extents = target:GetExtentsSize()
	local halfWidth = math.max(extents.X, extents.Z) / 2
	-- A wide body (T-pose dummy, big creature) is held further out instead of not at all: with the
	-- plain HoldDistance it would not fit in front of the holder and holdCFrame kept it where it was
	-- (the hook "did not pull anything", Orel 12-04).
	local holdDistance = math.max(def.HoldDistance, halfWidth + Movement.HolderClearance + CLAMP_EPSILON)
	local pulling = (pullSeconds or 0) > 0
	local holdPoint = (holderRoot.CFrame * CFrame.new(0, 0, -holdDistance)).Position
	if pulling and not pullPathClear(start, holdPoint, halfWidth) then
		return "pull path blocked"
	end

	local startGround = groundY(start)
	local grab: Grab = {
		holder = holder,
		target = target,
		targetRoot = targetRoot,
		def = def,
		holderToken = 0,
		targetToken = 0,
		wasAnchored = targetRoot.Anchored,
		origin = if pulling then holdPoint else start,
		pivotHeight = if startGround then start.Y - startGround else 0,
		halfWidth = halfWidth,
		holdDistance = holdDistance,
		pullFrom = if pulling then start else nil,
		pullStarted = os.clock(),
		pullDelay = if pulling then def.PullDelay or 0 else 0,
		pullSeconds = pullSeconds or 0,
		connection = nil,
		released = false,
	}
	-- Registered first, so the interrupts below are recognised as this grab's own.
	byHolder[holder] = grab
	byTarget[target] = grab
	grab.targetToken = ActionState.interrupt(target, "grabbed", "Grabbed", ActionState.FOREVER)
	grab.holderToken = ActionState.begin(holder, "Grabbing", ActionState.FOREVER, "grab")
	target:SetAttribute(CombatConfig.GrabbedByAttribute, holder.Name)

	targetRoot.Anchored = true
	local pullTotal = grab.pullDelay + grab.pullSeconds
	MovementService.exempt(target, pullTotal + def.HoldSeconds + Movement.ExemptGraceSeconds)
	grab.connection = RunService.Heartbeat:Connect(function()
		if holderRoot.Parent == nil or targetRoot.Parent == nil then
			release(grab, "model gone")
			return
		end
		local elapsed = os.clock() - grab.pullStarted
		local pullFrom = grab.pullFrom
		if pullFrom and elapsed < grab.pullDelay then
			return -- caught on the hook: hangs where it was for a moment, then the yank
		end
		-- The pull runs on the ground line (plus its arc); the lift to LiftHeight comes after it.
		local lift = def.LiftHeight
		local liftSeconds = def.LiftSeconds
		if pullFrom and liftSeconds and liftSeconds > 0 then
			local liftAlpha = math.clamp((elapsed - pullTotal) / liftSeconds, 0, 1)
			lift *= liftAlpha * liftAlpha * (3 - 2 * liftAlpha)
		end
		local hold = holdCFrame(grab, holderRoot, lift)
		if pullFrom then
			local alpha = math.clamp((elapsed - grab.pullDelay) / grab.pullSeconds, 0, 1)
			if alpha >= 1 and (not liftSeconds or elapsed >= pullTotal + liftSeconds) then
				grab.pullFrom = nil
			elseif hold and alpha < 1 then
				-- ease in-out yank with a small upward arc (TN5 sample)
				local power = def.PullEasePower
				local eased = if power
					then alpha ^ power -- a yank: slow off the mark, slams into the holder
					elseif alpha < 0.5 then 2 * alpha * alpha
					else 1 - (-2 * alpha + 2) ^ 2 / 2
				local arc = Vector3.yAxis * math.sin(math.pi * alpha) * (def.PullArc or 0)
				-- toward the point pullPathClear checked (grab.origin), never a fresh one: a holder that
				-- turns mid-pull must not drag the target through a wall
				local checked = Vector3.new(grab.origin.X, hold.Position.Y, grab.origin.Z)
				hold = hold.Rotation + pullFrom:Lerp(checked, eased) + arc
			end
		end
		if hold then
			target:PivotTo(hold)
		end
	end)
	task.delay(pullTotal + def.HoldSeconds, function()
		release(grab, "timeout")
	end)
	CombatLog.line(holder, target, "grab", 0, if pulling then "pulled + grabbed" else "grabbed")
	return nil
end

local function endLaunch(target: Model, entry: Launch, reason: string)
	if entry.ended then
		return
	end
	entry.ended = true
	launched[target] = nil
	if entry.root.Parent then
		local pivot = target:GetPivot()
		local ground = groundY(pivot.Position)
		if ground then
			target:PivotTo(pivot.Rotation + Vector3.new(pivot.X, ground + entry.pivotHeight, pivot.Z))
		end
		entry.root.Anchored = entry.wasAnchored
	end
	MovementService.exempt(target, Movement.ExemptGraceSeconds)
	ActionState.finish(target, entry.token, "landed")
	CombatLog.line(nil, target, "launch", 0, `landed:{reason}`)
end

-- Throws `target` into the air for `seconds` with NO holder (state Grabbed: it cannot act; the
-- server holds its position, then puts it down on the ground). Honours CannotBeLifted, and the
-- usual grab rules (not already grabbed/airborne). Returns a reason on failure.
function GrabService.launch(target: Model, seconds: number, height: number): string?
	if target:GetAttribute(CombatConfig.CannotBeLiftedAttribute) == true then
		return "cannot be lifted"
	end
	if byTarget[target] or launched[target] or byHolder[target] then
		return "busy"
	end
	local combatant = HealthService.get(target)
	local root = getRoot(target)
	if not combatant or not combatant.alive or combatant.downed or not root then
		return "target not alive"
	end
	local pivot = target:GetPivot()
	local ground = groundY(pivot.Position)
	local entry: Launch = {
		token = 0,
		root = root,
		wasAnchored = root.Anchored,
		pivotHeight = if ground then pivot.Position.Y - ground else 0,
		ended = false,
	}
	launched[target] = entry
	entry.token = ActionState.interrupt(target, "launched", "Grabbed", ActionState.FOREVER)
	root.Anchored = true
	MovementService.exempt(target, seconds + Movement.ExemptGraceSeconds)
	target:PivotTo(pivot + Vector3.new(0, height, 0))
	task.delay(seconds, function()
		endLaunch(target, entry, "time")
	end)
	CombatLog.line(nil, target, "launch", 0, `launched {seconds}s`)
	return nil
end

function GrabService.isLaunched(model: Model): boolean
	return launched[model] ~= nil
end

function GrabService.isGrabbed(model: Model): boolean
	return byTarget[model] ~= nil
end

function GrabService.isHolding(model: Model): boolean
	return byHolder[model] ~= nil
end

-- What `holder` is holding right now, or nil.
function GrabService.heldBy(holder: Model): Model?
	local grab = byHolder[holder]
	return if grab then grab.target else nil
end

-- Throws what `holder` holds along the flattened aim: a wall-checked arc, then one landing hit
-- per target (the thrown one takes TargetDamage, others nearby ImpactDamage). Returns a reason on failure.
function GrabService.throw(holder: Model, def: ThrowDef, aim: Vector3, actionId: string): string?
	local grab = byHolder[holder]
	if not grab then
		return "not holding anything"
	end
	detach(grab)
	local target = grab.target
	local flat = Vector3.new(aim.X, 0, aim.Z)
	if flat.Magnitude < 0.01 then
		flat = holder:GetPivot().LookVector
	end
	local destination = target:GetPivot().Position + Vector3.new(flat.X, 0, flat.Z).Unit * def.Distance
	CombatLog.line(holder, target, actionId, 0, "thrown")

	MovementService.moveTo(
		target,
		destination,
		def.Seconds,
		def.Height,
		grab.targetToken,
		function(landing: Vector3, completed: boolean)
			putDown(grab)
			ActionState.finish(target, grab.targetToken, "landed")
			if not completed then
				return -- interrupted mid-air (died, stunned...): no landing hit
			end
			local attacker = HealthService.get(holder)
			local params = QueryParams.combatantsOnly()
			local seen: { [Model]: boolean } = {}
			for _, part in workspace:GetPartBoundsInRadius(landing, def.ImpactRadius, params) do
				local victim = HealthService.findFromPart(part)
				if
					victim
					and not seen[victim.model]
					and victim.model ~= holder
					and victim.alive
					and not victim.downed
				then
					seen[victim.model] = true
					-- The thrower's team decides: a player's throw hurts creatures it lands on, never teammates.
					local friendly = attacker ~= nil and not HealthService.canHurt(attacker, victim)
					if not friendly or victim.model == target then
						local damage = if victim.model == target then def.TargetDamage else def.ImpactDamage
						local applied = HealthService.applyDamage(victim.model, damage, {
							attacker = holder,
							attackerPlayer = if attacker then attacker.player else nil,
							actionId = actionId,
							guardable = false,
							direct = true,
						})
						CombatLog.line(
							holder,
							victim.model,
							actionId,
							applied,
							(if victim.model == target then "hit thrown" else "hit landing")
								.. (
									if applied > 0
											and victim.health <= 0
											and applied < damage
										then ` (of {damage}, overkill)`
										else ""
								)
						)
					end
				end
			end
		end
	)
	return nil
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
		local inAir = launched[model]
		if inAir and cause ~= "launched" then
			endLaunch(model, inAir, cause) -- stunned, knocked down, Downed or killed in the air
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
		immuneUntil[combatant.model] = nil
		launched[combatant.model] = nil
	end)
end

return GrabService
