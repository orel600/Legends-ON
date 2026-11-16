--!strict
-- Guard and timed guard (parry), measured on SERVER time only. The client sends "Start" / "Stop".
--   Guarding        : guardable hits from the front arc deal Guard.DamageMultiplier of their damage.
--   Parry           : a guardable front hit within ParryWindowSeconds of the guard start deals 0
--                     and stuns the attacker for ParryStunSeconds.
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
local Remotes = require(script.Parent.Remotes)

local Settings = CombatConfig.Guard

type Combatant = HealthService.Combatant
type DamageInfo = HealthService.DamageInfo

type GuardRecord = { token: number, startedAt: number }
type RecentHit = { time: number, attacker: Model?, applied: number, actionId: string? }

local GuardService = {}

local guards: { [Model]: GuardRecord } = {}
local lastGuardEnd: { [Model]: number } = {}
local recentHits: { [Model]: { RecentHit } } = {}
local fakePing: { [Player]: number } = {} -- Studio-only test override (/dbg ping)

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

local function stunAttacker(attacker: Model?)
	if attacker then
		-- Deferred: we may be inside the attacker's own hit loop.
		task.defer(ActionState.stun, attacker, Settings.ParryStunSeconds)
	end
end

local function fromBehind(target: Model, info: DamageInfo): boolean
	local attacker = info.attacker
	if not attacker or attacker.Parent == nil then
		return false
	end
	return HitQuery.isBehind(target, attacker:GetPivot().Position, 360 - Settings.FrontArcDegrees)
end

-- Damage modifier: guard reduces, parry cancels. Writes info.guardResult.
local function modifyDamage(target: Combatant, amount: number, info: DamageInfo): number
	local record = isGuarding(target.model)
	if not record or info.guardable == false then
		return amount
	end
	if fromBehind(target.model, info) then
		CombatLog.line(info.attacker, target.model, info.actionId or "-", amount, "guard bypassed:behind")
		return amount
	end
	if ActionState.now() - record.startedAt <= Settings.ParryWindowSeconds then
		info.guardResult = "parry"
		stunAttacker(info.attacker)
		CombatLog.line(info.attacker, target.model, info.actionId or "-", 0, "parried")
		return 0
	end
	info.guardResult = "guard"
	return math.round(amount * Settings.DamageMultiplier)
end

-- Remembers unguarded guardable hits on players briefly, for the late-press rewind.
local function rememberHit(target: Combatant, amount: number, info: DamageInfo)
	if not target.player or info.guardable == false or info.guardResult ~= nil then
		return
	end
	-- Guard never covers the back, so a late press must not refund hits from behind either.
	if fromBehind(target.model, info) then
		return
	end
	local list = recentHits[target.model]
	if not list then
		list = {}
		recentHits[target.model] = list
	end
	local now = ActionState.now()
	table.insert(list, { time = now, attacker = info.attacker, applied = amount, actionId = info.actionId })
	while #list > 0 and now - list[1].time > Settings.MaxRewindSeconds do
		table.remove(list, 1)
	end
end

-- A guard start that arrived up to `rewind` seconds after a hit parries that hit after all.
local function rewindParry(model: Model, rewind: number)
	local list = recentHits[model]
	if not list or rewind <= 0 then
		return
	end
	local now = ActionState.now()
	for _, hit in list do
		-- The press is credited at (now - rewind); a hit after that moment falls in the parry window.
		if now - hit.time <= rewind then
			local refunded = HealthService.heal(model, hit.applied)
			stunAttacker(hit.attacker)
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
	local ok, reason = ActionState.canAct(model)
	if not ok then
		return reason
	end
	if ActionState.now() - (lastGuardEnd[model] or -math.huge) < Settings.ReGuardCooldownSeconds then
		return "guard cooldown"
	end
	local token = ActionState.begin(model, "Guarding", ActionState.FOREVER, "guard")
	guards[model] = { token = token, startedAt = ActionState.now() }
	if player then
		rewindParry(model, math.min(measuredPing(player), Settings.MaxRewindSeconds))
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

function GuardService.isGuarding(model: Model): boolean
	return isGuarding(model) ~= nil
end

local function validateRequest(phase: any, ...: any): boolean
	return select("#", ...) == 0 and (phase == "Start" or phase == "Stop")
end

function GuardService.start()
	HealthService.addDamageModifier(modifyDamage)
	HealthService.onDamaged(rememberHit)
	ActionState.onInterrupt(function(model: Model)
		if guards[model] then
			guards[model] = nil
			lastGuardEnd[model] = ActionState.now()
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
