--!strict
-- Action pipeline. The client only sends intents:
--   AttackRequest (actionId, aim [, lockOnTarget])
--   ChargeRequest ("Start", actionId, aim) | ("Aim", aim) while charging | ("Release", aim)
-- Aim must be a finite unit vector and is cast from the SERVER character. The server checks rate
-- (Remotes), arguments, loadout (KitService), state (ActionState) and cooldown; picks the next combo
-- step itself; times charges itself; validates lock-on targets (exist, in range, visible); applies
-- movement itself (MovementService); after the windup finds hits itself (HitQuery), checks range +
-- line of sight, applies backstab bonus, deals damage through HealthService (guard/parry/co-op
-- apply there), knocks down, and starts grabs, hooks and throws (GrabService).
-- Server time only; client timestamps and hit lists are never accepted.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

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
local MageService = require(script.Parent.MageService)
local MageKitConfig = require(ReplicatedStorage.Shared.Config.MageKitConfig)
local ProjectileService = require(script.Parent.ProjectileService)
local QueryParams = require(script.Parent.QueryParams)
local SmokeService = require(script.Parent.SmokeService)
local ArenaService = require(script.Parent.ArenaService)
local AssassinKitConfig = require(ReplicatedStorage.Shared.Config.AssassinKitConfig)
local Remotes = require(script.Parent.Remotes)
local StatusService = require(script.Parent.StatusService)
local Validate = require(script.Parent.Validate)

type ActionDef = CombatConfig.ActionDef
type Combatant = HealthService.Combatant

type ChargeRecord = { actionId: string, startedAt: number, token: number, aim: Vector3 }
-- After a combo step: pressing `root` again before `expires` runs `nextId`.
type ComboRecord = { root: string, nextId: string, expires: number }
-- A chain-root press that arrived during the presser's own swing (QUINN 20b33a7: the client waited for
-- the replicated Idle, then sent, so every stab cost a round trip: 0.4 s apart instead of 0.25). Run
-- the moment that swing ends, if it is still fresh (CombatConfig.Client.AttackAssist.BufferSeconds). Last one wins.
type BufferedPress = { actionId: string, aim: Vector3, lockTarget: Model?, at: number }
local buffered: { [Model]: BufferedPress } = {}
local OWN_SWING = { Windup = true, Active = true, Recovery = true }

local AttackService = {}

local charges: { [Model]: ChargeRecord } = {}

-- Gauche 4: listeners told when any action starts (after the server accepted it), e.g. class
-- skills' self-buffs. (model, actionId, aim, lockTarget, activeAtSeconds)
type StartedListener = (Model, string, Vector3, Model?, number) -> ()
local startedListeners: { StartedListener } = {}
-- Listeners told where an area action (AreaPulses) landed: (model, actionId, point).
type AreaListener = (Model, string, Vector3) -> ()
local areaListeners: { AreaListener } = {}
local slowed: { [Model]: number } = {} -- models whose walk speed an action changed (by token)

-- Gives back the normal walk speed after an action that changed it.
local function restoreSpeed(model: Model)
	slowed[model] = nil
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 and ActionState.get(model) ~= "Guarding" then
		humanoid.WalkSpeed = KitService.walkSpeed(model)
	end
end

-- Limited ammo (archer Q4): the player's "Arrows" attribute. Unlimited kits never count.
local function ammoPlayer(model: Model, action: ActionDef): Player?
	if not action.UsesAmmo then
		return nil
	end
	local combatant = HealthService.get(model)
	local player = if combatant then combatant.player else nil
	local kit = if player then KitService.getKit(player) else nil
	if not player or not kit or not kit.Ammo then
		return nil
	end
	return player
end

local function ammoBlocked(model: Model, action: ActionDef): boolean
	local player = ammoPlayer(model, action)
	local arrows = if player then player:GetAttribute("Arrows") else nil
	return type(arrows) == "number" and arrows <= 0
end

local function spendAmmo(model: Model, action: ActionDef)
	local player = ammoPlayer(model, action)
	local arrows = if player then player:GetAttribute("Arrows") else nil
	if player and type(arrows) == "number" then
		player:SetAttribute("Arrows", math.max(0, arrows - 1))
	end
end

-- Studio only: "/dbg lag <ms>" delays this player's action requests to mimic network delay.
local function fakeLag(player: Player)
	if RunService:IsStudio() then
		local ms = player:GetAttribute("FakeLagMs")
		if type(ms) == "number" and ms > 0 then
			task.wait(ms / 1000)
		end
	end
end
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
		elseif not HitQuery.inRange(root, target, action, aim) then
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
			direct = true,
			boosted = multiplier > 1 or notes:find("backstab", 1, true) ~= nil, -- hitType only (clients)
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
			if StatusService.applyOnHit(target.model, status) then -- immune models skipped
				-- Who applied it (WeakPoint: the applier can never consume their own).
				target.model:SetAttribute(`{status.Status}By`, if attacker.player then attacker.player.UserId else 0)
			end
		end
		local behind = action.RepositionBehind
		if behind and index == 1 and landed and ActionState.isCurrent(attackerModel, token) then
			-- Latching 4th stab: the server swings the user around to stand behind the target.
			local pivot = target.model:GetPivot()
			local back = Vector3.new(-pivot.LookVector.X, 0, -pivot.LookVector.Z)
			if back.Magnitude > 0.01 then
				local destination = pivot.Position + back.Unit * behind
				MovementService.moveTo(
					attackerModel,
					destination,
					AssassinKitConfig.Combo.RepositionSeconds,
					0,
					token,
					nil,
					target.model
				)
			end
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

-- Runs at Active start of a projectile action: the server fires the shot (ProjectileService).
local function resolveProjectile(model: Model, token: number, actionId: string, aim: Vector3, multiplier: number)
	local action = Actions.get(actionId)
	if not ActionState.isCurrent(model, token) or not action or not action.Projectile then
		CombatLog.line(model, nil, actionId, 0, "rejected:interrupted")
		return
	end
	ProjectileService.fire(model, action.Projectile, actionId, aim, math.round(action.Damage * multiplier), {
		guardable = action.Guardable,
		charged = action.Charge ~= nil,
		status = action.StatusOnHit,
	})
end

-- Runs at Active start of an area action (arrow rain): picks the landing point along the aim (or
-- where the aim meets the world), then after Delay hits Pulses times; one hit per target per pulse.
local function resolveArea(model: Model, token: number, actionId: string, aim: Vector3)
	local action = Actions.get(actionId)
	local area = action and action.AreaPulses
	local root = getRoot(model)
	local attacker = HealthService.get(model)
	if not ActionState.isCurrent(model, token) or not action or not area or not root or not attacker then
		return
	end
	local reach = area.Range
	if area.ToNearest then
		-- Gauche 4: land on the nearest enemy roughly in front (within Range), so a close monster
		-- isn't skipped by an area that always lands Range studs away.
		local flatAim = Vector3.new(aim.X, 0, aim.Z)
		local best = math.huge
		for _, tagged in CollectionService:GetTagged(CombatConfig.Tag) do
			local other = if tagged:IsA("Model") and tagged ~= model then HealthService.get(tagged) else nil
			if other and other.alive and not other.downed and HealthService.canHurt(attacker, other) then
				local offset = tagged:GetPivot().Position - root.Position
				local flat = Vector3.new(offset.X, 0, offset.Z)
				local d = flat.Magnitude
				local facing = d < 0.5 or flatAim.Magnitude < 0.01 or flat.Unit:Dot(flatAim.Unit) >= 0.5
				if d <= area.Range and facing and d < best then
					best = d
				end
			end
		end
		if best < math.huge then
			reach = best
		elseif area.MissRange then
			reach = area.MissRange
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = CollectionService:GetTagged(CombatConfig.Tag)
	local hit = workspace:Raycast(root.Position, aim * reach, params)
	local point = if hit then hit.Position else root.Position + aim * reach
	local ground = MovementService.groundY(point + Vector3.yAxis * 2)
	if ground then
		point = Vector3.new(point.X, ground, point.Z)
	end
	for _, listener in areaListeners do
		task.spawn(listener, model, actionId, point)
	end
	Remotes.fireAll("CombatEvent", "AreaMarker", {
		position = point,
		radius = area.Radius,
		duration = area.Delay + area.Interval * (area.Pulses - 1) + 0.3,
		attacker = model, -- cosmetic only: ArcherFX draws its picked arrow rain (AR4)
		actionId = actionId,
	})
	task.delay(area.Delay, function()
		for pulse = 1, area.Pulses do
			if pulse > 1 then
				task.wait(area.Interval)
			end
			local overlap = OverlapParams.new()
			overlap.FilterType = Enum.RaycastFilterType.Include
			overlap.FilterDescendantsInstances = CollectionService:GetTagged(CombatConfig.Tag)
			local seen: { [Model]: boolean } = {}
			for _, part in workspace:GetPartBoundsInRadius(point, area.Radius, overlap) do
				local target = HealthService.findFromPart(part)
				if
					target
					and not seen[target.model]
					and target.model ~= model
					and target.alive
					and not target.downed
					and HealthService.canHurt(attacker, target)
				then
					seen[target.model] = true
					local applied = HealthService.applyDamage(target.model, action.Damage, {
						attacker = model,
						attackerPlayer = attacker.player,
						actionId = actionId,
						guardable = action.Guardable,
						direct = true,
					})
					CombatLog.line(model, target.model, actionId, applied, `hit area pulse {pulse}`)
				end
			end
		end
	end)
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
		direct = true,
	}
	local applied = HealthService.applyDamage(target.model, action.Damage, info)
	CombatLog.line(model, target.model, actionId, applied, "hit lunge")
	local status = action.StatusOnHit
	if status and info.guardResult == nil and target.alive then
		StatusService.applyOnHit(target.model, status)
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
	-- DANA's pull rule: a creature mid-move (its own Active: leapers, chargers) is not yanked out of it.
	if pullSeconds and not target.player and ActionState.get(target.model) == "Active" then
		CombatLog.line(attackerModel, target.model, actionId, 0, "rejected:target mid-move")
		return
	end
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
-- Gauche 3: dodge i-frames (model -> ActionState.now() until which creature hits do nothing).
local dodgeUntil: { [Model]: number } = {}

local function perform(
	model: Model,
	actionId: string,
	aim: Vector3,
	multiplier: number,
	lockTarget: Model?,
	comboRoot: string?,
	distanceCap: number? -- this cast's Movement travels no further (the closing ring; RingLimit)
)
	local action = Actions.get(actionId) :: ActionDef
	local activeAt = action.Windup
	local recoveryAt = activeAt + action.Active
	local idleAt = recoveryAt + action.Recovery

	local token = ActionState.begin(model, "Windup", idleAt, actionId)
	if table.find(CombatConfig.DodgeIFrames.Actions, actionId) then
		dodgeUntil[model] = ActionState.now() + CombatConfig.DodgeIFrames.Seconds
	end
	ActionState.startCooldown(model, actionId, action.Cooldown)
	spendAmmo(model, action)
	ActionState.after(model, token, activeAt, "Active")
	ActionState.after(model, token, recoveryAt, "Recovery")
	ActionState.after(model, token, idleAt, "Idle")
	task.delay(idleAt, function()
		-- (deferred: after the Idle above, which resumes on the same frame)
		task.defer(function()
			local press = buffered[model]
			if not press or not ActionState.isCurrent(model, token) or ActionState.get(model) ~= "Idle" then
				return
			end
			buffered[model] = nil
			if ActionState.now() - press.at <= CombatConfig.Client.AttackAssist.BufferSeconds and model.Parent then
				AttackService.tryStartAction(model, press.actionId, press.aim, press.lockTarget)
			end
		end)
	end)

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

	local maxRise = action.LedgeLatch
	local variant: string? = nil -- (AttackStarted: which body clip the clients play)
	local ledgeRise: number? = nil -- (AttackStarted, Latch only: ledge top minus the floor at the cast)
	local ledgeTop: Vector3? = nil -- (AttackStarted, Latch only: the point on the ledge top)
	local ledgeFace: Vector3? = nil -- (AttackStarted, Latch only: flat, into the wall face; the hand pin)
	if action.Movement and maxRise then
		-- Latch dash (AS4): decided at the cast, so the body clip matches. A ledge = a wall within the
		-- dash + LatchReach whose top is LatchMinRise..maxRise above the floor, with headroom on top, in
		-- the same room. Ledge -> dash to the wall, then climb onto its top (feet on it). No ledge ->
		-- an ordinary ground dash (never a free vertical move).
		local Escape = AssassinKitConfig.Escape
		local movement = action.Movement
		local flat = Vector3.new(aim.X, 0, aim.Z)
		if flat.Magnitude > 0.01 then
			local direction = flat.Unit
			local start = model:GetPivot().Position
			local castAt = ActionState.now()
			-- the hero's real standing height (root over the floor), measured now while it stands at the
			-- cast: HipHeight + half the root overshot the rigged hero by ~0.9 (QUINN 12-05: HRP peaked
			-- 12.00 on the ledge, then settled 11.10). In the air -> HipHeight + half the root.
			local castHumanoid = model:FindFirstChildOfClass("Humanoid")
			local castRoot = model:FindFirstChild("HumanoidRootPart")
			local castFloor = MovementService.groundY(start)
			local standOffset: number? = nil
			if
				castHumanoid
				and castRoot
				and castRoot:IsA("BasePart")
				and castFloor
				and castHumanoid.FloorMaterial ~= Enum.Material.Air
			then
				standOffset = castRoot.Position.Y - castFloor
			elseif castHumanoid and castRoot and castRoot:IsA("BasePart") then
				standOffset = castHumanoid.HipHeight + castRoot.Size.Y / 2
			end
			local startRoom: number? = nil
			for room = 1, ArenaService.ROOM_COUNT do
				if ArenaService.isInRoom(room, start, 2) then
					startRoom = room
				end
			end
			-- the ledge, or nil: where the hero stands on its top, the rise, the top point
			local function findLedge(from: Vector3, reach: number): (Vector3?, number, Vector3?, Vector3?)
				local floor = MovementService.groundY(from)
				if not floor then
					return nil, 0, nil
				end
				-- the wall FACE itself (a ray a little above the floor, so a low wall counts too), not
				-- the dash's padded stop: the down-probe then lands LedgeInset onto the top (QUINN 12-05:
				-- probing from the padded stop landed in front of the wall, on the floor)
				-- A fan, not one ray (QUINN 20b33a7: a diagonal aim slid past the corner of a 6-wide wall the
				-- body still hit): parallel rays across the body's width plus a few turned ones; the nearest
				-- wall face facing us wins, and the hero lands square to it (into the face, along -normal).
				local low = Vector3.new(from.X, floor + Escape.LatchFaceHeight, from.Z)
				local side = Vector3.new(-direction.Z, 0, direction.X)
				local face: RaycastResult? = nil
				local inward = direction
				local function try(origin: Vector3, ray: Vector3)
					local hit = workspace:Raycast(origin, ray, QueryParams.world())
					if not hit or math.abs(hit.Normal.Y) > Escape.LatchFaceMaxSlope then
						return
					end
					local flatNormal = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
					if flatNormal.Magnitude < 0.01 or flatNormal.Unit:Dot(direction) > -Escape.LatchFaceMinFacing then
						return
					end
					-- nearest along the aim (a turned ray's hit is measured the same way)
					local along = (hit.Position - low):Dot(direction)
					if not face or along < (face.Position - low):Dot(direction) then
						face = hit
						inward = -flatNormal.Unit
					end
				end
				for _, offset in Escape.LatchFanOffsets do
					try(low + side * offset, direction * reach)
				end
				for _, degrees in Escape.LatchFanAngles do
					try(low, CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(direction) * reach)
				end
				local wall = face :: RaycastResult?
				if not wall then
					return nil, 0, nil -- (no wall in reach)
				end
				local probe = Vector3.new(wall.Position.X, from.Y, wall.Position.Z) + inward * Escape.LedgeInset
				local top = MovementService.groundY(probe + Vector3.yAxis * (maxRise + 2))
				if not top then
					return nil, 0, nil
				end
				local rise = top - floor
				-- standing height on the top: measured at the cast (above), never the pivot's height at the
				-- dash's end (that carried the dash's lift and dropped ~0.7 after the climb, QUINN)
				local stand = standOffset or (from.Y - floor)
				local landing = Vector3.new(probe.X, top + stand, probe.Z)
				local headroom = workspace:Raycast(
					Vector3.new(probe.X, top + 0.2, probe.Z),
					Vector3.yAxis * Escape.LatchHeadroom,
					QueryParams.world()
				)
				local sameRoom = startRoom == nil or ArenaService.isInRoom(startRoom, landing, 2)
				-- (+ RiseEpsilon: a wall exactly LatchMaxRise up read 8.0000011 over a 0.2000011 floor, QUINN)
				local eps = Escape.RiseEpsilon
				if rise >= Escape.LatchMinRise - eps and rise <= maxRise + eps and not headroom and sameRoom then
					return landing, rise, Vector3.new(probe.X, top, probe.Z), inward
				end
				return nil, 0, nil
			end
			local landing, rise, topPoint, inward = findLedge(start, movement.Distance + Escape.LatchReach)
			variant = if landing then "Latch" else "Ground"
			if landing then
				ledgeRise = rise
				ledgeTop = topPoint
				ledgeFace = inward
			end
			MovementService.moveTo(
				model,
				start + direction * movement.Distance,
				movement.Duration,
				0,
				token,
				function(position: Vector3, completed: boolean)
					if not landing or not completed or not ActionState.isCurrent(model, token) then
						return
					end
					-- re-checked from where the dash really ended (a combatant may have cut it short)
					-- (the dash stops a padded distance before the face: reach covers that and LatchReach)
					local reached, _, _, inward = findLedge(position, movement.Distance + Escape.LatchReach)
					if reached then
						local rise = math.round(reached.Y - position.Y)
						CombatLog.line(model, nil, actionId, 0, `latched a ledge {rise} up`)
						-- the pull-up starts on the clip's beat (Escape.Seconds after the cast), never when a
						-- near wall ended the dash early (QUINN AFTER 5d083cb: the root was up by 0.10 s, so
						-- the hand plant at clip 0.20-0.34 came after the hero already stood on top)
						local wait = castAt + Escape.Seconds - ActionState.now()
						local function climb()
							if ActionState.isCurrent(model, token) then
								MovementService.climbTo(
									model,
									reached,
									Escape.ClimbRiseSeconds,
									token,
									Escape.LatchSettleSeconds,
									Escape.ClimbForwardSeconds,
									inward
								)
							end
						end
						if wait > 0.01 then
							task.delay(wait, climb)
						else
							climb()
						end
					end
				end,
				nil,
				nil,
				nil,
				if landing then Escape.LatchWallPadding else nil
			)
		end
	elseif action.Movement then
		MovementService.perform(model, action.Movement, aim, token, lockTarget, distanceCap)
	end
	-- Walk speed during the whole action (archer: stand still / slow while shooting).
	local slow = action.MoveSpeedMultiplier
	local slowedCombatant = HealthService.get(model)
	if slow and slowedCombatant and slowedCombatant.player then
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			humanoid.WalkSpeed = KitService.walkSpeed(model) * slow
			slowed[model] = token
			task.delay(idleAt, function()
				if slowed[model] == token then
					restoreSpeed(model)
				end
			end)
		end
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
		variant = variant,
		ledgeRise = ledgeRise,
		ledgeTop = ledgeTop,
		ledgeFace = ledgeFace,
	})
	for _, listener in startedListeners do
		task.spawn(listener, model, actionId, aim, lockTarget, activeAt)
	end
	if action.Smoke then
		local mode = action.Smoke
		local Smoke = AssassinKitConfig.Smoke
		task.delay(activeAt, function()
			if ActionState.isCurrent(model, token) then
				SmokeService.cast(model, mode, model:GetPivot().Position, Smoke.Radius, Smoke.Seconds)
			end
		end)
	end
	if action.Trap then
		-- Archer escape (AR5): the trap stays where she took off and erupts after Delay, even if she
		-- is hit meanwhile (it is already down); a dead or gone archer's trap does nothing.
		local trap = action.Trap
		local spot = model:GetPivot().Position
		task.delay(trap.Delay, function()
			local owner = HealthService.get(model)
			if not owner or not owner.alive or not model.Parent then
				return
			end
			local overlap = OverlapParams.new()
			overlap.FilterType = Enum.RaycastFilterType.Include
			overlap.FilterDescendantsInstances = CollectionService:GetTagged(CombatConfig.Tag)
			local seen: { [Model]: boolean } = {}
			for _, part in workspace:GetPartBoundsInRadius(spot, trap.Radius, overlap) do
				local target = HealthService.findFromPart(part)
				if
					target
					and not seen[target.model]
					and target.model ~= model
					and target.alive
					and not target.downed
					and HealthService.canHurt(owner, target)
				then
					seen[target.model] = true
					local applied = HealthService.applyDamage(target.model, trap.Damage, {
						attacker = model,
						attackerPlayer = owner.player,
						actionId = actionId,
						guardable = true,
						direct = true,
					})
					StatusService.apply(target.model, "Rooted", trap.RootSeconds)
					CombatLog.line(model, target.model, actionId, applied, "hit trap")
				end
			end
		end)
	end
	if action.TrailSlow then
		-- Blink B: a slowing burst where the user is leaving from.
		local Blink = MageKitConfig.Blink
		MageService.slowArea(model, model:GetPivot().Position, Blink.TrailRadius, Blink.TrailSlowSeconds)
	end
	if action.Wall or action.ColdArea or action.Collapse then
		task.delay(activeAt, function()
			if not ActionState.isCurrent(model, token) then
				CombatLog.line(model, nil, actionId, 0, "rejected:interrupted")
				return
			end
			local reason = if action.Wall
				then MageService.placeWall(model, aim)
				elseif action.Collapse then MageService.collapse(model, actionId)
				else MageService.cold(model, aim)
			if reason then
				CombatLog.line(model, nil, actionId, 0, `rejected:{reason}`)
			end
		end)
	elseif action.Projectile then
		task.delay(activeAt, resolveProjectile, model, token, actionId, aim, multiplier)
	elseif action.AreaPulses then
		task.delay(activeAt, resolveArea, model, token, actionId, aim)
	elseif lunge then
		task.delay(activeAt, resolveLunge, model, token, actionId, passed)
	elseif action.Throw then
		task.delay(activeAt, resolveThrow, model, token, actionId, aim)
	elseif action.Hook then
		task.delay(activeAt, resolveHook, model, token, actionId, lockTarget)
	elseif action.Shape then
		task.delay(activeAt, resolveHits, model, token, actionId, aim, multiplier, lockTarget)
	end
end

function AttackService.onActionStarted(listener: StartedListener)
	table.insert(startedListeners, listener)
end

function AttackService.onAreaLanded(listener: AreaListener)
	table.insert(areaListeners, listener)
end

-- Shared checks for starting any action. Returns a rejection reason or nil.
-- True when `action` may cut the model's own running action short (CancelsOwnStates): alive, and
-- the current state is one it lists (only the user's own Windup / Recovery are ever listed; a stun,
-- freeze, grab or Downed never is).
local function cancelsOwn(model: Model, action: ActionDef): boolean
	local states = action.CancelsOwnStates
	local combatant = HealthService.get(model)
	return states ~= nil and combatant ~= nil and combatant.alive and table.find(states, ActionState.get(model)) ~= nil
end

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
		if not ok and not cancelsOwn(model, action) then
			return reason
		end
	end
	if not ActionState.cooldownReady(model, actionId) then
		return "on cooldown"
	end
	if ammoBlocked(model, action) then
		return "out of arrows"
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
	chargeFraction: number?,
	distanceCap: number? -- shortens this cast's Movement only (the closing ring; CreatureService)
): string?
	local stepId, comboRoot = comboStep(model, actionId)
	local reason = checkStart(model, stepId)
	if reason then
		-- a chain-root press during the own swing: kept for that swing's end (server-side buffer)
		local root = Actions.get(actionId) :: ActionDef?
		if
			CombatConfig.Client.AttackAssist.ServerComboBuffer
			and root
			and root.ComboNext
			and OWN_SWING[ActionState.get(model)]
			and not distanceCap
			and Players:GetPlayerFromCharacter(model) ~= nil
		then
			buffered[model] = { actionId = actionId, aim = aim, lockTarget = lockTarget, at = ActionState.now() }
			return nil
		end
		return reason
	end
	buffered[model] = nil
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
	local current = ActionState.get(model)
	-- A throw is started FROM Grabbing (checkStart requires it) and needs the hold it throws: it must
	-- not interrupt its own Grabbing, or GrabService releases the target in onInterrupt and the throw
	-- then finds "not holding anything" (QUINN 4.12: Tank G, G = "cancelled own grabbing").
	if current ~= "Idle" and not action.Throw then
		-- checkStart allowed it through CancelsOwnStates: end the own action first (its timers and
		-- its pending shot see a new token; owners clean up in onInterrupt).
		ActionState.interrupt(model, `cancelled by {stepId}`, "Idle", 0)
		CombatLog.line(model, nil, stepId, 0, `cancelled own {string.lower(current)}`)
	end
	perform(model, stepId, aim, multiplier, target, comboRoot, distanceCap)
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
	-- (set before the state, so clients know which charge clip to play when Charging arrives; it is
	-- read only on entering Charging, and startCharge is the only way in, so it is never cleared)
	model:SetAttribute(CombatConfig.ChargeActionAttribute, actionId)
	local token = ActionState.begin(model, "Charging", ActionState.FOREVER, "charge")
	charges[model] = { actionId = actionId, startedAt = ActionState.now(), token = token, aim = aim }
	-- Walk speed while charging (Collapse: 30%); restored on release / cancel.
	local moveMultiplier = action.Charge.MoveMultiplier
	local charger = HealthService.get(model)
	if moveMultiplier and charger and charger.player then
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			humanoid.WalkSpeed = KitService.walkSpeed(model) * moveMultiplier
			slowed[model] = token
		end
	end
	-- Fallback only: the client releases just after MaxSeconds with its current aim; this fires if
	-- that Release never arrives, with the latest aim update.
	task.delay(action.Charge.MaxSeconds + CombatConfig.ChargeReleaseGraceSeconds, function()
		local record = charges[model]
		if record and record.token == token then
			AttackService.releaseCharge(model, record.aim, "auto-release at max")
		end
	end)
	return nil
end

-- Latest aim of a running charge (client updates while held); used by the auto-release fallback.
function AttackService.updateChargeAim(model: Model, aim: Vector3)
	local record = charges[model]
	if record and ActionState.isCurrent(model, record.token) then
		record.aim = aim
	end
end

-- Charge release: below MinSeconds cancels; otherwise fires with the curve's multiplier.
function AttackService.releaseCharge(model: Model, aim: Vector3, cause: string?): string?
	local record = charges[model]
	if not record or not ActionState.isCurrent(model, record.token) then
		return "not charging"
	end
	charges[model] = nil
	if slowed[model] == record.token then
		restoreSpeed(model) -- the charge's own slow (MoveMultiplier)
	end
	local action = Actions.get(record.actionId) :: ActionDef
	local charge = action.Charge :: CombatConfig.ChargeDef
	local held = ActionState.now() - record.startedAt
	if held < charge.MinSeconds then
		ActionState.finish(model, record.token, "charge too short")
		if charge.TapAction then
			-- A tap on a held special (the mage): the tap action runs as if pressed (cold); the charge
			-- itself was free (no damage, no cooldown).
			local reason = AttackService.tryStartAction(model, charge.TapAction, aim, nil)
			if reason then
				CombatLog.line(model, nil, charge.TapAction, 0, `rejected:{reason}`)
			end
			return nil
		end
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
	elseif phase == "Release" or phase == "Aim" then
		local aim = ...
		return count == 1 and isUnitAim(aim)
	end
	return false
end

-- Call after Remotes.init(), before Remotes.publish().
function AttackService.start()
	HealthService.addDamageModifier(
		"dodge",
		function(target: Combatant, amount: number, info: HealthService.DamageInfo): number
			local untilTime = dodgeUntil[target.model]
			if not untilTime then
				return amount
			end
			if ActionState.now() >= untilTime then
				dodgeUntil[target.model] = nil
				return amount
			end
			-- only creatures' hits are dodged (never your own lingering effects or other players)
			return if info.attackerPlayer == nil and info.attacker ~= nil then 0 else amount
		end
	)
	ActionState.onInterrupt(function(model: Model)
		charges[model] = nil
		combos[model] = nil
		buffered[model] = nil
		if slowed[model] then
			restoreSpeed(model) -- before a Downed freeze stores the speed
		end
	end)
	HealthService.onRemoved(function(combatant: Combatant)
		charges[combatant.model] = nil
		combos[combatant.model] = nil
		buffered[combatant.model] = nil
		slowed[combatant.model] = nil
		-- dodgeUntil holds the Model as a strong key and was otherwise cleared only lazily, when a
		-- later hit happened to land on that same model: every dodge followed by a respawn or a
		-- disconnect kept that character in memory for the server's lifetime (code review, 2.12).
		dodgeUntil[combatant.model] = nil
	end)

	Remotes.onEvent("AttackRequest", validateAttack, function(player: Player, actionId: any, aim: any, target: any)
		fakeLag(player)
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
		fakeLag(player)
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
		elseif phase == "Aim" then
			AttackService.updateChargeAim(character, (a :: Vector3).Unit) -- silent: no log spam
		else
			reason = AttackService.releaseCharge(character, (a :: Vector3).Unit, nil)
		end
		if reason then
			CombatLog.line(character, nil, move, 0, `rejected:{reason}`)
		end
	end)
end

return AttackService
