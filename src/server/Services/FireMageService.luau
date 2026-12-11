--!strict
-- Fire Mage (Orel 12-11, docs/concept/fire-mage-kit.md): the hit rules her actions carry that AttackService does not
-- run by itself. Generic fields on any ActionDef (CombatConfig), so nothing here is keyed on an action id:
--   BurnOnHit   a direct hit burns the target (Ticks x Damage, Interval apart; a new burn restarts it)
--   SplashOnHit a direct hit also hits every other enemy within Radius of the struck one (not direct: no chains)
--   CoreBonus   an AreaPulses hit within Radius of where the area landed deals x Multiplier
--   Knockdown   on an AreaPulses action (AttackService only knocks down its own shape hits)
--   BurnPath    the user's Movement path burns for Seconds (Damage every Interval, Slowed) behind them
-- Burns, splashes and path ticks are lingering damage: never guarded, never consume a state (MageService's rule).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ActionState = require(script.Parent.ActionState)
local AttackService = require(script.Parent.AttackService)
local CombatLog = require(script.Parent.CombatLog)
local HealthService = require(script.Parent.HealthService)
local StatusService = require(script.Parent.StatusService)

local FireMageService = {}

type Combatant = HealthService.Combatant

local function hostile(owner: Combatant, target: Combatant): boolean
	return target.model ~= owner.model and target.alive and not target.downed and HealthService.canHurt(owner, target)
end

local function lingering(target: Model, amount: number, attacker: Model?, player: Player?, actionId: string): number
	return HealthService.applyDamage(target, amount, {
		attacker = attacker,
		attackerPlayer = player,
		actionId = actionId,
		guardable = false,
		lingering = true,
	})
end

-- ------------------------------------------------------------------ burns
local burning: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

function FireMageService.burn(
	target: Model,
	def: { Ticks: number, Interval: number, Damage: number },
	attacker: Model?,
	player: Player?
)
	local token = (burning[target] or 0) + 1
	burning[target] = token
	target:SetAttribute("BurningUntil", workspace:GetServerTimeNow() + def.Ticks * def.Interval)
	task.spawn(function()
		for _ = 1, def.Ticks do
			task.wait(def.Interval)
			if burning[target] ~= token or target.Parent == nil then
				return
			end
			lingering(target, def.Damage, attacker, player, "MageBurn")
		end
		if burning[target] == token then
			burning[target] = nil
		end
	end)
end

-- ------------------------------------------------------------------ splash
local function splash(at: Model, def: { Radius: number, Damage: number }, info: HealthService.DamageInfo)
	local attacker = if info.attacker then HealthService.get(info.attacker) else nil
	if not attacker then
		return
	end
	local centre = at:GetPivot().Position
	for _, tagged in CollectionService:GetTagged(CombatConfig.Tag) do
		local other = if tagged:IsA("Model") and tagged ~= at then HealthService.get(tagged) else nil
		if other and hostile(attacker, other) and (tagged:GetPivot().Position - centre).Magnitude <= def.Radius then
			local applied = lingering(tagged, def.Damage, info.attacker, info.attackerPlayer, "MageSplash")
			CombatLog.line(attacker.model, tagged, info.actionId or "MageSplash", applied, "splash")
		end
	end
end

-- ------------------------------------------------------------------ area centres (CoreBonus)
local centres: { [Model]: { [string]: Vector3 } } = setmetatable({}, { __mode = "k" }) :: any

local function modify(target: Combatant, amount: number, info: HealthService.DamageInfo): number
	if amount <= 0 or not info.direct or not info.actionId or not info.attacker then
		return amount
	end
	local action = Actions.get(info.actionId)
	local core = action and action.CoreBonus
	local centre = centres[info.attacker] and centres[info.attacker][info.actionId]
	if not core or not centre then
		return amount
	end
	local at = target.model:GetPivot().Position
	if Vector3.new(at.X - centre.X, 0, at.Z - centre.Z).Magnitude <= core.Radius then
		return math.round(amount * core.Multiplier)
	end
	return amount
end

local function onDamaged(target: Combatant, amount: number, info: HealthService.DamageInfo)
	if not info.direct or not info.actionId or info.guardResult ~= nil then
		return
	end
	local action = Actions.get(info.actionId)
	if not action then
		return
	end
	if action.SplashOnHit then
		splash(target.model, action.SplashOnHit, info)
	end
	if not target.alive or target.downed then
		return
	end
	if action.BurnOnHit and amount > 0 then
		FireMageService.burn(target.model, action.BurnOnHit, info.attacker, info.attackerPlayer)
	end
	local knockdown = action.Knockdown
	if
		knockdown
		and action.AreaPulses
		and target.model:GetAttribute(CombatConfig.CannotBeKnockedDownAttribute) ~= true
	then
		ActionState.knockdown(target.model, knockdown)
	end
end

-- ------------------------------------------------------------------ the burning path
local function pathTicks(owner: Model, actionId: string, from: Vector3, to: Vector3, def: any)
	local player = Players:GetPlayerFromCharacter(owner)
	local attacker = HealthService.get(owner)
	if not attacker then
		return
	end
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local length = flat.Magnitude
	local dir = if length > 0.01 then flat / length else Vector3.zAxis
	local half = def.Width / 2
	local ticks = math.max(1, math.floor(def.Seconds / def.Interval + 0.5))
	for _ = 1, ticks do
		task.wait(def.Interval)
		for _, tagged in CollectionService:GetTagged(CombatConfig.Tag) do
			local other = if tagged:IsA("Model") then HealthService.get(tagged) else nil
			if other and hostile(attacker, other) then
				local p = tagged:GetPivot().Position - from
				local along = math.clamp(p.X * dir.X + p.Z * dir.Z, 0, length)
				local side = Vector3.new(p.X - dir.X * along, 0, p.Z - dir.Z * along).Magnitude
				if side <= half and math.abs(p.Y) <= 6 then
					local applied = lingering(tagged, def.Damage, owner, player, "MageBurnPath")
					StatusService.apply(tagged, "Slowed", def.SlowSeconds)
					CombatLog.line(owner, tagged, actionId, applied, "burning path")
				end
			end
		end
	end
end

local function onStarted(model: Model, actionId: string, _aim: Vector3, _lock: Model?, activeAt: number)
	local action = Actions.get(actionId)
	local path = action and action.BurnPath
	local move = action and action.Movement
	if not path or not move then
		return
	end
	local from = model:GetPivot().Position
	task.wait(math.max(activeAt, (move.StartDelay or 0) + move.Duration))
	if model.Parent == nil then
		return
	end
	pathTicks(model, actionId, from, model:GetPivot().Position, path)
end

function FireMageService.start()
	HealthService.addDamageModifier("fireMage", modify)
	HealthService.onDamaged(onDamaged)
	AttackService.onActionStarted(onStarted)
	AttackService.onAreaLanded(function(model: Model, actionId: string, point: Vector3)
		local action = Actions.get(actionId)
		if action and action.CoreBonus then
			centres[model] = centres[model] or {}
			centres[model][actionId] = point
		end
	end)
end

return FireMageService
