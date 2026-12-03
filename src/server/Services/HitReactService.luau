--!strict
-- Hit reaction (Magna 7, Nir 1.12): every hit a PLAYER lands on a living wild creature pushes it back
-- a little, so blows feel like they connect. Server only (the server owns creature movement), wild
-- creatures only (attribute Room >= KillJuiceConfig.FirstRoomId): the arena is unchanged.
-- Bigger tiers barely move and the world boss never does (creature attributes Tier, PackLeader,
-- EliteAffix, WildBoss). Burns and wall ticks never push. Numbers: KillJuiceConfig.Knockback.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local KillJuiceConfig = require(ReplicatedStorage.Shared.Config.KillJuiceConfig)
local ActionState = require(script.Parent.ActionState)
local HealthService = require(script.Parent.HealthService)
local MovementService = require(script.Parent.MovementService)
local QueryParams = require(script.Parent.QueryParams)

local Cfg = KillJuiceConfig.Knockback

local HitReactService = {}

local lastPush: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

-- Only a creature standing, winding up or recovering is pushed: never mid-leap / charge (its own
-- move), held, frozen or lying down.
local PUSHABLE = { Idle = true, Windup = true, Recovery = true }
-- A finisher also sends a creature back mid-swing, stunned, guarding or knocked down by this very
-- hit (Asta 3, 3.12: the tank's finisher knocks down BEFORE the push, so it never pushed; hit 3
-- pushed a median 0 studs).
local FINISHER_PUSHABLE = {
	Idle = true,
	Windup = true,
	Recovery = true,
	Active = true,
	Stunned = true,
	KnockedDown = true,
	Guarding = true,
}

local function rankOf(model: Model): number
	if model:GetAttribute("WildBoss") == true then
		return 6
	end
	local tier = model:GetAttribute("Tier")
	local rank = if type(tier) == "string" then KillJuiceConfig.Ranks[tier] or 1 else 1
	if model:GetAttribute("EliteAffix") ~= nil then
		rank = math.max(rank, KillJuiceConfig.Ranks.Epic)
	end
	if model:GetAttribute("PackLeader") == true then
		rank = math.min(rank + 1, 5)
	end
	return rank
end

-- A combo's LAST step (WarriorCombo3, TankCombo3...): it has a step number and no ComboNext.
local function isFinisher(actionId: string?): boolean
	if type(actionId) ~= "string" or not string.match(actionId, "%d+$") then
		return false
	end
	local action = Actions.get(actionId)
	local first = string.gsub(actionId, "%d+$", "1")
	return action ~= nil and action.ComboNext == nil and Actions.get(first) ~= nil
end

local function push(model: Model, attacker: Model, charged: boolean, finisher: boolean)
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if not root or not root:IsA("BasePart") or root.Anchored then
		return -- flyers are anchored and moved by their own code
	end
	local studs = Cfg.Studs[rankOf(model)] or 0
	if studs <= 0 then
		return
	end
	if charged then
		studs *= Cfg.ChargedScale
	elseif finisher then
		studs *= Cfg.FinisherScale
	end
	local now = os.clock()
	-- The finisher always pushes (Asta 3, 3.12: hit 3 should send light creatures back); the
	-- cooldown only stops fast multi-hits sliding a creature across the camp.
	if not finisher and now - (lastPush[model] or -math.huge) < Cfg.Cooldown then
		return
	end
	local state = model:GetAttribute(CombatConfig.ActionStateAttribute)
	local allowed = if finisher then FINISHER_PUSHABLE else PUSHABLE
	if state ~= nil and not allowed[state] then
		return
	end
	local away = root.Position - attacker:GetPivot().Position
	local flat = Vector3.new(away.X, 0, away.Z)
	if flat.Magnitude < 0.01 then
		return
	end
	lastPush[model] = now
	-- Our own short slide (MovementService.moveTo would turn the creature to face away): it keeps
	-- facing the player, stops at walls and other combatants, never down a ledge or over a void.
	local direction = flat.Unit
	studs = math.min(studs, MovementService.wallClearance(model, direction, studs, 0))
	local startPivot = model:GetPivot()
	local start = startPivot.Position
	local candidate = start + direction * studs
	local startGround = MovementService.groundY(start)
	local ground = MovementService.groundY(candidate)
	if studs < 0.1 or not ground or not startGround then
		return
	end
	-- Never down a ledge or up a step: the ground at the middle and the end must be about level.
	local midGround = MovementService.groundY(start + direction * studs * 0.5)
	if
		not midGround
		or math.abs(ground - startGround) > Cfg.MaxStep
		or math.abs(midGround - startGround) > Cfg.MaxStep
	then
		return
	end
	-- Never into another creature or a player standing behind it. In a pack a finisher still
	-- pushes as far as the gap allows (halving), instead of not at all.
	local function clear(point: Vector3): boolean
		local landing = Vector3.new(point.X, start.Y, point.Z)
		for _, part in workspace:GetPartBoundsInRadius(landing, Cfg.ClearRadius, QueryParams.combatantsOnly()) do
			if not part:IsDescendantOf(model) then
				return false
			end
		end
		return true
	end
	local tries = if finisher then 3 else 1
	while not clear(candidate) do
		tries -= 1
		studs *= 0.5
		if tries <= 0 or studs < 0.5 then
			return
		end
		candidate = start + direction * studs
	end
	local offset = Vector3.new(candidate.X, ground + (start.Y - startGround), candidate.Z) - start
	local token = ActionState.token(model)
	MovementService.exempt(model, Cfg.Seconds + 0.3) -- same as any server move (stuck / speed checks)
	local elapsed = 0
	local applied = 0 -- share of the push already applied
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		local alpha = math.clamp(elapsed / Cfg.Seconds, 0, 1)
		-- Stops if the creature starts its own action, dies or is gone.
		if
			not ActionState.isCurrent(model, token)
			or root.Parent == nil
			or (model:GetAttribute(CombatConfig.HealthAttribute) :: number? or 1) <= 0
		then
			connection:Disconnect()
			return
		end
		-- The push is ADDED to wherever the creature's own walking takes it this frame (no snapping
		-- back to a fixed path, no jump when the push ends).
		local eased = 1 - (1 - alpha) * (1 - alpha) -- fast out, soft stop
		local pivot = model:GetPivot()
		local step = offset * (eased - applied)
		applied = eased
		model:PivotTo(pivot + step)
		root.AssemblyLinearVelocity = Vector3.zero
		if alpha >= 1 then
			connection:Disconnect()
		end
	end)
end

function HitReactService.start()
	HealthService.onDamaged(function(target: HealthService.Combatant, _amount: number, info: HealthService.DamageInfo)
		if target.team ~= "Creatures" or target.health <= 0 or info.lingering then
			return
		end
		local maybeAttacker = info.attacker
		if not info.attackerPlayer or not maybeAttacker or maybeAttacker.Parent == nil then
			return
		end
		local attacker: Model = maybeAttacker
		local model = target.model
		local room = model:GetAttribute("Room")
		if type(room) ~= "number" or room < KillJuiceConfig.FirstRoomId then
			return
		end
		-- Deferred: we may be inside the attacker's own hit loop.
		task.defer(function()
			if model.Parent then
				push(model, attacker, info.charged == true, isFinisher(info.actionId))
			end
		end)
	end)
end

return HitReactService
