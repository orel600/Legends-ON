--!strict
-- Guard and timed guard (parry), measured on SERVER time only. The client sends "Start" / "Stop".
--   Each combatant uses its kit's GuardDef (KitService), else CombatConfig.Guard.
--   Raise           : the guard protects only RaiseSeconds after the start; walking is slowed to
--                     MoveSpeedMultiplier while guarding.
--   Guarding        : guardable hits from the front arc deal DamageMultiplier of their damage.
--   Parry           : a guardable front hit within ParryWindowSeconds of the raise deals 0, stuns
--                     the attacker for ParryStunSeconds and pushes it ParryKnockbackStuds away
--                     (server-applied movement).
--   Late press      : a guard start that arrives just AFTER a hit (network delay) is credited back
--                     by at most min(player's measured ping, MaxRewindSeconds): the hit's damage is
--                     refunded and the attacker stunned. Client timestamps are never used.
--   Hits from behind ignore guard. A new guard waits ReGuardCooldownSeconds (no parry spamming).
-- Which kits may guard is a kit decision; for now every combatant can (placeholder).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ActionState = require(script.Parent.ActionState)
local CombatLog = require(script.Parent.CombatLog)
local HealthService = require(script.Parent.HealthService)
local HitQuery = require(script.Parent.HitQuery)
local KitService = require(script.Parent.KitService)
local MovementService = require(script.Parent.MovementService)
local HitPos = require(script.Parent.HitPos)
local Remotes = require(script.Parent.Remotes)

type Combatant = HealthService.Combatant
type DamageInfo = HealthService.DamageInfo

type GuardDef = CombatConfig.GuardDef
-- raisedAt = when the guard starts protecting (start + RaiseSeconds); the parry window opens then.
type GuardRecord = { token: number, raisedAt: number, profile: GuardDef }
type RecentHit = { time: number, attacker: Model?, applied: number, actionId: string? }

local GuardService = {}

local guards: { [Model]: GuardRecord } = {}
local lastGuardEnd: { [Model]: number } = {}
local recentHits: { [Model]: { RecentHit } } = {}
local fakePing: { [Player]: number } = {} -- Studio-only test override (/dbg ping)
local alwaysParry: { [Model]: boolean } = {} -- Studio-only (/dbg parryall): every guarded front hit parries

-- The player's measured ping in seconds (or the Studio test override).
local function measuredPing(player: Player): number
	local fake = fakePing[player]
	if fake and RunService:IsStudio() then
		return fake
	end
	return player:GetNetworkPing()
end

local function isGuarding(model: Model): GuardRecord?
	local record = guards[model]
	if record and ActionState.isCurrent(model, record.token) then
		return record
	end
	return nil
end

-- Parry result on the attacker: stunned, and pushed away from the guard by the server.
local function punishAttacker(attacker: Model?, guard: Model, profile: GuardDef)
	if not attacker then
		return
	end
	-- Deferred: we may be inside the attacker's own hit loop.
	task.defer(function()
		ActionState.stun(attacker, profile.ParryStunSeconds)
		if profile.ParryKnockbackStuds > 0 and attacker.Parent and guard.Parent then
			local away = attacker:GetPivot().Position - guard:GetPivot().Position
			local flat = Vector3.new(away.X, 0, away.Z)
			if flat.Magnitude > 0.01 then
				MovementService.moveTo(
					attacker,
					attacker:GetPivot().Position + flat.Unit * profile.ParryKnockbackStuds,
					profile.ParryKnockbackSeconds,
					0,
					ActionState.token(attacker),
					nil
				)
			end
		end
	end)
end

local function fromBehind(target: Model, info: DamageInfo, profile: GuardDef): boolean
	local attacker = info.attacker
	if not attacker or attacker.Parent == nil then
		return false
	end
	return HitQuery.isBehind(target, attacker:GetPivot().Position, 360 - profile.FrontArcDegrees)
end

-- Walking speed while guarding (MoveSpeedMultiplier), restored when the guard ends.
local function setGuardSpeed(model: Model, guarding: boolean, profile: GuardDef)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		local normal = KitService.walkSpeed(model)
		humanoid.WalkSpeed = if guarding then normal * profile.MoveSpeedMultiplier else normal
	end
end

-- A parry deals 0, so no "Hit" goes out for it: this is its one event instead (WarriorFX, Phase 2
-- step 1). Visual only; the stun and push were already decided. `target` is the one who parried.
local function announceParry(target: Model, attacker: Model?, actionId: string?)
	Remotes.fireAll("CombatEvent", "Parried", {
		target = target,
		attacker = attacker,
		actionId = actionId,
		hitPos = HitPos.of(target, attacker),
		hitType = "parried",
	})
end

-- A guard took a hit (WarriorFX step 3). Sent here, at the guard's decision, because a later modifier
-- (a gear barrier) can absorb the rest to 0, and then no "Hit" goes out at all (QUINN 3.12). Visual
-- only; the damage is decided by the modifier. No per-tick event for lingering damage.
local function announceGuarded(target: Model, info: DamageInfo)
	if info.lingering then
		return
	end
	Remotes.fireAll("CombatEvent", "Guarded", {
		target = target,
		attacker = info.attacker,
		actionId = info.actionId,
		hitPos = HitPos.of(target, info.attacker),
		hitType = "blocked",
	})
end

-- Damage modifier: guard reduces, parry cancels. Writes info.guardResult.
local function modifyDamage(target: Combatant, amount: number, info: DamageInfo): number
	local record = isGuarding(target.model)
	if not record or info.guardable == false then
		return amount
	end
	local profile = record.profile
	local now = ActionState.now()
	if now < record.raisedAt then
		CombatLog.line(info.attacker, target.model, info.actionId or "-", amount, "guard not raised yet")
		return amount
	end
	if fromBehind(target.model, info, profile) then
		CombatLog.line(info.attacker, target.model, info.actionId or "-", amount, "guard bypassed:outside arc")
		return amount
	end
	if now - record.raisedAt <= profile.ParryWindowSeconds or (alwaysParry[target.model] and RunService:IsStudio()) then
		info.guardResult = "parry"
		punishAttacker(info.attacker, target.model, profile)
		CombatLog.line(info.attacker, target.model, info.actionId or "-", 0, "parried")
		task.spawn(announceParry, target.model, info.attacker, info.actionId)
		return 0
	end
	info.guardResult = "guard"
	if amount > 0 then -- (an earlier modifier, e.g. a dodge, already took it all: nothing to block)
		task.spawn(announceGuarded, target.model, info) -- off the damage path: an error here never skips the reduction
	end
	return math.round(amount * profile.DamageMultiplier)
end

-- Remembers unguarded guardable hits on players briefly, for the late-press rewind.
local function rememberHit(target: Combatant, amount: number, info: DamageInfo)
	if not target.player or info.guardable == false or info.guardResult ~= nil then
		return
	end
	-- Guard never covers outside its arc, so a late press must not refund those hits either.
	local profile = KitService.guardFor(target.model)
	if fromBehind(target.model, info, profile) then
		return
	end
	local list = recentHits[target.model]
	if not list then
		list = {}
		recentHits[target.model] = list
	end
	local now = ActionState.now()
	table.insert(list, { time = now, attacker = info.attacker, applied = amount, actionId = info.actionId })
	while #list > 0 and now - list[1].time > profile.MaxRewindSeconds do
		table.remove(list, 1)
	end
end

-- A guard start that arrived up to `rewind` seconds after a hit parries that hit after all.
local function rewindParry(model: Model, rewind: number, profile: GuardDef)
	local list = recentHits[model]
	if not list or rewind <= 0 then
		return
	end
	local now = ActionState.now()
	for _, hit in list do
		-- The press is credited at (now - rewind); a hit after that moment falls in the parry window.
		if now - hit.time <= rewind then
			local refunded = HealthService.heal(model, hit.applied)
			-- a refund, not a heal: MoveFx shows no heal sparkles for this health (Orel 12.03: the green
			-- glow on a guarded hit read as an old effect)
			local after = HealthService.get(model)
			if after then
				model:SetAttribute(CombatConfig.QuietHealAttribute, after.health)
			end
			punishAttacker(hit.attacker, model, profile)
			announceParry(model, hit.attacker, hit.actionId)
			CombatLog.line(
				hit.attacker,
				model,
				hit.actionId or "-",
				-refunded,
				`parried(rewind {math.round(rewind * 1000)}ms)`
			)
		end
	end
	recentHits[model] = nil
end

-- Starts guarding. `player` (if any) gives the measured ping for the late-press rewind.
function GuardService.startGuard(model: Model, player: Player?): string?
	local kit = KitService.getKitForModel(model)
	if kit and kit.CanGuard == false then
		return "this class has no guard"
	end
	local ok, reason = ActionState.canAct(model)
	if not ok then
		return reason
	end
	local profile = KitService.guardFor(model)
	if ActionState.now() - (lastGuardEnd[model] or -math.huge) < profile.ReGuardCooldownSeconds then
		return "guard cooldown"
	end
	local token = ActionState.begin(model, "Guarding", ActionState.FOREVER, "guard")
	guards[model] = { token = token, raisedAt = ActionState.now() + profile.RaiseSeconds, profile = profile }
	setGuardSpeed(model, true, profile)
	if player then
		rewindParry(model, math.min(measuredPing(player), profile.MaxRewindSeconds), profile)
	end
	return nil
end

function GuardService.stopGuard(model: Model)
	local record = guards[model]
	if not record then
		return
	end
	guards[model] = nil
	lastGuardEnd[model] = ActionState.now()
	setGuardSpeed(model, false, record.profile)
	ActionState.finish(model, record.token, "guard released")
end

-- Studio-only: pretend `player` has this ping (seconds), nil to clear. Ignored on live servers.
function GuardService.setFakePing(player: Player, seconds: number?)
	if seconds then
		fakePing[player] = seconds
	else
		fakePing[player] = nil
	end
end

-- Studio test (/dbg parryall): while on, every guardable front hit on `model`'s raised guard is a parry,
-- whatever the timing, so QA can trigger parries with /dbg dummyloop. Ignored on live servers.
function GuardService.setAlwaysParry(model: Model, on: boolean)
	alwaysParry[model] = if on and RunService:IsStudio() then true else nil
end

function GuardService.isGuarding(model: Model): boolean
	return isGuarding(model) ~= nil
end

local function validateRequest(phase: any, ...: any): boolean
	return select("#", ...) == 0 and (phase == "Start" or phase == "Stop")
end

function GuardService.start()
	HealthService.addDamageModifier("guard", modifyDamage)
	HealthService.onDamaged(rememberHit)
	ActionState.onInterrupt(function(model: Model)
		local record = guards[model]
		if record then
			guards[model] = nil
			lastGuardEnd[model] = ActionState.now()
			setGuardSpeed(model, false, record.profile)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		fakePing[player] = nil
	end)
	HealthService.onRemoved(function(combatant: Combatant)
		guards[combatant.model] = nil
		lastGuardEnd[combatant.model] = nil
		recentHits[combatant.model] = nil
	end)
	Remotes.onEvent("GuardRequest", validateRequest, function(player: Player, phase: any)
		local character = player.Character
		if not character then
			return
		end
		if phase == "Start" then
			local reason = GuardService.startGuard(character, player)
			if reason then
				CombatLog.line(character, nil, "guard", 0, `rejected:{reason}`)
			end
		else
			GuardService.stopGuard(character)
		end
	end)
end

return GuardService
