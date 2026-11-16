--!strict
-- Action pipeline. The client only sends intents:
--   AttackRequest (actionId, aim [, lockOnTarget])
--   ChargeRequest ("Start", actionId, aim) | ("Release", aim)
-- Aim must be a finite unit vector and is cast from the SERVER character. The server checks rate
-- (Remotes), arguments, loadout (KitService), state (ActionState) and cooldown; picks the next combo
-- step itself; times charges itself; validates lock-on targets (exist, in range, visible); applies
-- movement itself (MovementService); after the windup finds hits itself (HitQuery), checks range +
-- line of sight, applies backstab bonus, deals damage through HealthService (guard/parry/co-op
-- apply there), knocks down, and starts grabs, hooks and throws (GrabService).
-- Server time only; client timestamps and hit lists are never accepted.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ActionState = require(script.Parent.ActionState)
local CombatLog = require(script.Parent.CombatLog)
local CoopService = require(script.Parent.CoopService)
local GrabService = require(script.Parent.GrabService)
local HealthService = require(script.Parent.HealthService)
local HitQuery = require(script.Parent.HitQuery)
local KitService = require(script.Parent.KitService)
local MovementService = require(script.Parent.MovementService)
local Remotes = require(script.Parent.Remotes)
local StatusService = require(script.Parent.StatusService)
local Validate = require(script.Parent.Validate)

type ActionDef = CombatConfig.ActionDef
type Combatant = HealthService.Combatant

type ChargeRecord = { actionId: string, startedAt: number, token: number, aim: Vector3 }
-- After a combo step: pressing `root` again before `expires` runs `nextId`.
type ComboRecord = { root: string, nextId: string, expires: number }

local AttackService = {}

local charges: { [Model]: ChargeRecord } = {}
local combos: { [Model]: ComboRecord } = {}

local function getRoot(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

local function canDamage(attacker: Combatant, target: Combatant): boolean
	return HealthService.canHurt(attacker, target)
end

-- Damage multiplier for a charge fraction (0..1): straight lines between the curve points.
local function curveAt(points: { CombatConfig.CurvePoint }, fraction: number): number
	if #points == 0 then
		return 1
	end
	if fraction <= points[1].Fraction then
		return points[1].Multiplier
	end
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		if fraction <= b.Fraction then
			local span = b.Fraction - a.Fraction
			local t = if span > 0 then (fraction - a.Fraction) / span else 1
			return a.Multiplier + (b.Multiplier - a.Multiplier) * t
		end
	end
	return points[#points].Multiplier
end

-- Runs when the action's Active window starts: shape hits.
local function resolveHits(
	attackerModel: Model,
	token: number,
	actionId: string,
	aim: Vector3,
	multiplier: number,
	lockTarget: Model?
)
	if not ActionState.isCurrent(attackerModel, token) then
		CombatLog.line(attackerModel, nil, actionId, 0, "rejected:interrupted")
		return
	end
	local attacker = HealthService.get(attackerModel)
	local root = getRoot(attackerModel)
	local action = Actions.get(actionId)
	if not attacker or not attacker.alive or not root or not action then
		return
	end

	-- Lock-on: re-check the target now and aim straight at it.
	if lockTarget then
		local target, reason = HitQuery.validateLockOn(attackerModel, root, lockTarget, action)
		if not target then
			CombatLog.line(attackerModel, lockTarget, actionId, 0, `rejected:{reason}`)
			return
		end
		aim = (target.model:GetPivot().Position - root.Position).Unit
	end

	local targets = HitQuery.query(attackerModel, root, action, aim)
	if #targets == 0 then
		CombatLog.line(attackerModel, nil, actionId, 0, "rejected:no target in shape")
	end
	for index, target in targets do
		local reason: string? = nil
		if not canDamage(attacker, target) then
			reason = "friendly fire off"
		elseif not HitQuery.inRange(root, target, action) then
			reason = "out of range"
		elseif not HitQuery.hasLineOfSight(root, target) then
			reason = "no line of sight"
		elseif target.invulnerable then
			reason = "target invulnerable"
		end
		if reason then
			CombatLog.line(attackerModel, target.model, actionId, 0, `rejected:{reason}`)
			continue
		end

		local damage = action.Damage * multiplier
		local notes = if multiplier ~= 1 then ` charge x{string.format("%.2f", multiplier)}` else ""
		local backstab = action.Backstab
		if backstab and HitQuery.isBehind(target.model, root.Position, backstab.ArcDegrees) then
			damage *= backstab.DamageMultiplier
			notes ..= " backstab"
		end
		damage = math.round(damage)
		local info: HealthService.DamageInfo = {
			attacker = attackerModel,
			attackerPlayer = attacker.player,
			actionId = actionId,
			guardable = action.Guardable,
			charged = action.Charge ~= nil,
			breaksGuard = action.BreaksGuardSeconds ~= nil,
		}
		local applied = if damage > 0 then HealthService.applyDamage(target.model, damage, info) else 0
		local guardNote = if info.guardResult then ` {info.guardResult}` else ""
		local coopNote = if info.coop then " coop" else ""
		-- The log prints APPLIED damage; say so when the target ran out of health first.
		local overkill = if applied > 0
				and target.health <= 0
				and applied < damage
			then ` (of {damage}, overkill)`
			else ""
		CombatLog.line(attackerModel, target.model, actionId, applied, `hit{notes}{guardNote}{coopNote}{overkill}`)

		local landed = info.guardResult == nil and target.alive and not target.downed
		local knockdown = action.Knockdown
		if knockdown and landed and target.model:GetAttribute(CombatConfig.CannotBeKnockedDownAttribute) ~= true then
			ActionState.knockdown(target.model, knockdown)
			if action.OpensCoop and attacker.player then
				CoopService.open(target.model, attacker.player, "KnockedDown")
			end
		end
		local status = action.StatusOnHit
		if status and landed then
			StatusService.apply(target.model, status.Status, status.Seconds) -- immune models are skipped
		end
		local guardBreak = action.BreaksGuardSeconds
		if guardBreak and landed and not target.player then
			if StatusService.applyOnce(target.model, "GuardBroken", guardBreak) then
				CombatLog.line(attackerModel, target.model, actionId, 0, `guard broken {guardBreak}s`)
			end
		end
		local grab = action.Grab
		if grab and index == 1 and landed and ActionState.isCurrent(attackerModel, token) then
			GrabService.grab(attackerModel, target.model, grab, nil)
		end
		local launch = action.Launch
		if launch and index == 1 and landed then
			local failed = GrabService.launch(target.model, launch.Seconds, launch.Height)
			if failed then
				CombatLog.line(attackerModel, target.model, actionId, 0, `launch skipped:{failed}`)
			elseif action.OpensCoop and attacker.player then
				CoopService.open(target.model, attacker.player, "Lifted")
			end
		end
	end
end

-- Lunge: the first valid enemy on the straight path (a box PathWidth wide), or nil.
local function lungeTarget(model: Model, root: BasePart, direction: Vector3, distance: number, width: number): Model?
	local attacker = HealthService.get(model)
	if not attacker then
		return nil
	end
	local candidates = {}
	for _, tagged in CollectionService:GetTagged(CombatConfig.Tag) do
		local other = if tagged:IsA("Model") and tagged ~= model then HealthService.get(tagged) else nil
		if other and other.alive and not other.downed and HealthService.canHurt(attacker, other) then
			table.insert(candidates, tagged)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = candidates
	local centre = root.Position
	local hit = workspace:Blockcast(
		CFrame.lookAt(centre, centre + direction),
		Vector3.new(width, 5, 1),
		direction * distance,
		params
	)
	local combatant = if hit then HealthService.findFromPart(hit.Instance) else nil
	if combatant and HitQuery.hasLineOfSight(root, combatant) then
		return combatant.model
	end
	return nil
end

-- Runs at the lunge's Active start: hits the one enemy it passed through (if still in reach).
local function resolveLunge(model: Model, token: number, actionId: string, passed: Model?)
	if not ActionState.isCurrent(model, token) then
		CombatLog.line(model, nil, actionId, 0, "rejected:interrupted")
		return
	end
	local action = Actions.get(actionId)
	local attacker = HealthService.get(model)
	local target = if passed then HealthService.get(passed) else nil
	if not action or not attacker or not target or not target.alive or target.downed then
		CombatLog.line(model, nil, actionId, 0, "rejected:no target passed")
		return
	end
	local reach = (action.Lunge and action.Lunge.Distance or 0) + CombatConfig.RangeTolerance
	if (target.model:GetPivot().Position - model:GetPivot().Position).Magnitude > reach then
		CombatLog.line(model, target.model, actionId, 0, "rejected:out of range")
		return
	end
	local info: HealthService.DamageInfo = {
		attacker = model,
		attackerPlayer = attacker.player,
		actionId = actionId,
		guardable = action.Guardable,
	}
	local applied = HealthService.applyDamage(target.model, action.Damage, info)
	CombatLog.line(model, target.model, actionId, applied, "hit lunge")
	local status = action.StatusOnHit
	if status and info.guardResult == nil and target.alive then
		StatusService.apply(target.model, status.Status, status.Seconds)
	end
end

-- Runs when a hook's Active window starts: the chain resolves now (it is not a projectile).
local function resolveHook(attackerModel: Model, token: number, actionId: string, lockTarget: Model?)
	if not ActionState.isCurrent(attackerModel, token) then
		CombatLog.line(attackerModel, nil, actionId, 0, "rejected:interrupted")
		return
	end
	local attacker = HealthService.get(attackerModel)
	local root = getRoot(attackerModel)
	local action = Actions.get(actionId)
	local hook = action and action.Hook
	if not attacker or not attacker.alive or not root or not action or not hook then
		return
	end
	local target, reason = HitQuery.validateLockOn(attackerModel, root, lockTarget, action)
	if target and not canDamage(attacker, target) then
		target, reason = nil, "friendly fire off"
	end
	if not target then
		CombatLog.line(attackerModel, lockTarget, actionId, 0, `rejected:{reason}`)
		return
	end

	if hook.Mode == "PullSelf" then
		-- 4B: the tank flies to the enemy (server-applied, wall/landing checked), no lift.
		local offset = root.Position - target.model:GetPivot().Position
		local flat = Vector3.new(offset.X, 0, offset.Z)
		local away = if flat.Magnitude > 0.01 then flat.Unit else -root.CFrame.LookVector
		local destination = target.model:GetPivot().Position + away * hook.SelfPullStopDistance
		MovementService.moveTo(attackerModel, destination, hook.PullSeconds, 0, token, nil)
		CombatLog.line(attackerModel, target.model, actionId, 0, "hooked:pull self")
		return
	end

	local grab = hook.Grab
	if not grab then
		return
	end
	local pullSeconds = if hook.Mode == "PullEnemy" then hook.PullSeconds else nil
	local failed = GrabService.grab(attackerModel, target.model, grab, pullSeconds)
	if failed then
		CombatLog.line(attackerModel, target.model, actionId, 0, `rejected:{failed}`)
		return
	end
	CombatLog.line(attackerModel, target.model, actionId, 0, `hooked:{string.lower(hook.Mode)}`)
	if action.OpensCoop and attacker.player then
		CoopService.open(target.model, attacker.player, "Lifted")
	end
end

-- Runs when a throw's Active window starts.
local function resolveThrow(model: Model, token: number, actionId: string, aim: Vector3)
	local action = Actions.get(actionId)
	if not ActionState.isCurrent(model, token) or not action or not action.Throw then
		CombatLog.line(model, nil, actionId, 0, "rejected:interrupted")
		return
	end
	local reason = GrabService.throw(model, action.Throw, aim, actionId)
	if reason then
		CombatLog.line(model, nil, actionId, 0, `rejected:{reason}`)
	end
end

-- Runs an action now (all checks already passed). multiplier scales damage (charge).
local function perform(
	model: Model,
	actionId: string,
	aim: Vector3,
	multiplier: number,
	lockTarget: Model?,
	comboRoot: string?
)
	local action = Actions.get(actionId) :: ActionDef
	local activeAt = action.Windup
	local recoveryAt = activeAt + action.Active
	local idleAt = recoveryAt + action.Recovery

	local token = ActionState.begin(model, "Windup", idleAt, actionId)
	ActionState.startCooldown(model, actionId, action.Cooldown)
	ActionState.after(model, token, activeAt, "Active")
	ActionState.after(model, token, recoveryAt, "Recovery")
	ActionState.after(model, token, idleAt, "Idle")

	local nextId = action.ComboNext
	if nextId then
		combos[model] = {
			root = comboRoot or actionId,
			nextId = nextId,
			expires = ActionState.now() + idleAt + (action.ComboWindow or 0),
		}
	else
		combos[model] = nil
	end

	if action.Movement then
		MovementService.perform(model, action.Movement, aim, token)
	end
	local lunge = action.Lunge
	local passed: Model? = nil
	if lunge then
		-- Server-applied dash THROUGH one enemy: it is picked now; walls, ledges and every other
		-- combatant still stop the move (moveTo's pass-through is for this one target, this cast).
		local root = getRoot(model)
		local flat = Vector3.new(aim.X, 0, aim.Z)
		if root and flat.Magnitude > 0.01 then
			local direction = flat.Unit
			passed = lungeTarget(model, root, direction, lunge.Distance, lunge.PathWidth)
			local destination = model:GetPivot().Position + direction * lunge.Distance
			MovementService.moveTo(model, destination, lunge.Seconds, 0, token, nil, passed)
		end
	end
	Remotes.fireAll("CombatEvent", "AttackStarted", {
		attacker = model,
		actionId = actionId,
		aim = aim,
		target = lockTarget,
	})
	if lunge then
		task.delay(activeAt, resolveLunge, model, token, actionId, passed)
	elseif action.Throw then
		task.delay(activeAt, resolveThrow, model, token, actionId, aim)
	elseif action.Hook then
		task.delay(activeAt, resolveHook, model, token, actionId, lockTarget)
	elseif action.Shape then
		task.delay(activeAt, resolveHits, model, token, actionId, aim, multiplier, lockTarget)
	end
end

-- Shared checks for starting any action. Returns a rejection reason or nil.
local function checkStart(model: Model, actionId: string): string?
	local action = Actions.get(actionId)
	if not action then
		return "unknown action"
	end
	if not getRoot(model) then
		return "no root part"
	end
	if action.Throw then
		-- A throw is the only thing a holder can do while Grabbing.
		if ActionState.get(model) ~= "Grabbing" or not GrabService.isHolding(model) then
			return "not holding anything"
		end
	else
		local ok, reason = ActionState.canAct(model)
		if not ok then
			return reason
		end
	end
	if not ActionState.cooldownReady(model, actionId) then
		return "on cooldown"
	end
	return nil
end

-- The combo step a press of `actionId` runs now (the next step if the chain is still open).
local function comboStep(model: Model, actionId: string): (string, string?)
	local combo = combos[model]
	if combo and combo.root == actionId and ActionState.now() <= combo.expires then
		return combo.nextId, combo.root
	end
	return actionId, nil
end

-- Starts an action for any combatant (players now, NPC AI later). Charge actions run at
-- `chargeFraction` (default full). Returns a rejection reason or nil.
function AttackService.tryStartAction(
	model: Model,
	actionId: string,
	aim: Vector3,
	lockTarget: Model?,
	chargeFraction: number?
): string?
	local stepId, comboRoot = comboStep(model, actionId)
	local reason = checkStart(model, stepId)
	if reason then
		return reason
	end
	local action = Actions.get(stepId) :: ActionDef
	local root = getRoot(model) :: BasePart
	local target: Model? = nil
	if action.LockOn then
		local combatant, lockReason = HitQuery.validateLockOn(model, root, lockTarget, action)
		if not combatant then
			return lockReason
		end
		target = combatant.model
		aim = (combatant.model:GetPivot().Position - root.Position).Unit
	end
	local charge = action.Charge
	local multiplier = if charge then curveAt(charge.DamageCurve, math.clamp(chargeFraction or 1, 0, 1)) else 1
	perform(model, stepId, aim, multiplier, target, comboRoot)
	return nil
end

-- Charge start: the server records the start time and auto-releases at MaxSeconds.
function AttackService.startCharge(model: Model, actionId: string, aim: Vector3): string?
	local action = Actions.get(actionId)
	if not action or not action.Charge then
		return "not a charge action"
	end
	local reason = checkStart(model, actionId)
	if reason then
		return reason
	end
	local token = ActionState.begin(model, "Charging", ActionState.FOREVER, "charge")
	charges[model] = { actionId = actionId, startedAt = ActionState.now(), token = token, aim = aim }
	task.delay(action.Charge.MaxSeconds, function()
		local record = charges[model]
		if record and record.token == token then
			AttackService.releaseCharge(model, record.aim, "auto-release at max")
		end
	end)
	return nil
end

-- Charge release: below MinSeconds cancels; otherwise fires with the curve's multiplier.
function AttackService.releaseCharge(model: Model, aim: Vector3, cause: string?): string?
	local record = charges[model]
	if not record or not ActionState.isCurrent(model, record.token) then
		return "not charging"
	end
	charges[model] = nil
	local action = Actions.get(record.actionId) :: ActionDef
	local charge = action.Charge :: CombatConfig.ChargeDef
	local held = ActionState.now() - record.startedAt
	if held < charge.MinSeconds then
		ActionState.finish(model, record.token, "charge too short")
		return `released before min charge ({string.format("%.2f", held)}s)`
	end
	local span = charge.MaxSeconds - charge.MinSeconds
	local fraction = if span > 0 then math.clamp((held - charge.MinSeconds) / span, 0, 1) else 1
	local multiplier = curveAt(charge.DamageCurve, fraction)
	CombatLog.line(
		model,
		nil,
		record.actionId,
		0,
		`charge released after {string.format("%.2f", held)}s fraction {string.format("%.2f", fraction)}{if cause
			then ` ({cause})`
			else ""}`
	)
	perform(model, record.actionId, aim, multiplier, nil, nil)
	return nil
end

local function isUnitAim(aim: any): boolean
	return Validate.isVector3(aim, 1 + CombatConfig.AimUnitTolerance)
		and math.abs((aim :: Vector3).Magnitude - 1) <= CombatConfig.AimUnitTolerance
end

local function validateAttack(actionId: any, aim: any, ...: any): boolean
	local extra = select("#", ...)
	if extra > 1 then
		return false
	end
	if extra == 1 then
		local target = ...
		if target ~= nil and not (typeof(target) == "Instance" and (target :: Instance):IsA("Model")) then
			return false
		end
	end
	return Actions.isValid(actionId) and isUnitAim(aim)
end

local function validateCharge(phase: any, ...: any): boolean
	local count = select("#", ...)
	if phase == "Start" then
		local actionId, aim = ...
		return count == 2 and Actions.isValid(actionId) and isUnitAim(aim)
	elseif phase == "Release" then
		local aim = ...
		return count == 1 and isUnitAim(aim)
	end
	return false
end

-- Call after Remotes.init(), before Remotes.publish().
function AttackService.start()
	ActionState.onInterrupt(function(model: Model)
		charges[model] = nil
		combos[model] = nil
	end)
	HealthService.onRemoved(function(combatant: Combatant)
		charges[combatant.model] = nil
		combos[combatant.model] = nil
	end)

	Remotes.onEvent("AttackRequest", validateAttack, function(player: Player, actionId: any, aim: any, target: any)
		local character = player.Character
		if not character then
			return
		end
		local action = Actions.get(actionId) :: ActionDef
		local reason: string?
		if not KitService.inLoadout(player, actionId) then
			reason = "not in loadout"
		elseif Actions.isFollowUp(actionId) then
			reason = "combo step must come from its chain"
		elseif action.Charge then
			reason = "charge actions use ChargeRequest"
		else
			reason = AttackService.tryStartAction(character, actionId, (aim :: Vector3).Unit, target)
		end
		if reason then
			CombatLog.line(
				character,
				if typeof(target) == "Instance" then target else nil,
				actionId,
				0,
				`rejected:{reason}`
			)
		end
	end)

	Remotes.onEvent("ChargeRequest", validateCharge, function(player: Player, phase: any, a: any, b: any)
		local character = player.Character
		if not character then
			return
		end
		local reason: string?
		local move = "charge"
		if phase == "Start" then
			move = a
			if not KitService.inLoadout(player, a) then
				reason = "not in loadout"
			else
				reason = AttackService.startCharge(character, a, (b :: Vector3).Unit)
			end
		else
			reason = AttackService.releaseCharge(character, (a :: Vector3).Unit, nil)
		end
		if reason then
			CombatLog.line(character, nil, move, 0, `rejected:{reason}`)
		end
	end)
end

return AttackService
