--!strict
-- Weapon skill rules (Gauche 3). Each skill's swing is a normal action (AttackService: timing,
-- cooldown, its hit shape). This service adds the LOGIC behind it, server-side only. Every element
-- builds its own 3-stack counter on a monster from your weapon's direct hits; the skill spends it:
--   FIRE  Ember Slash  : Scorch stacks. The slash consumes them (+damage each); at 3 it IGNITES the
--                        monster (explosion, fire spreads stacks to the pack); hit monsters keep burning.
--   ICE   Frost Lance  : Chill stacks (each slows). At 3 the monster FREEZES (rooted + staggered),
--                        then is immune to chill for a while after it thaws (no stun-lock).
--                        SHATTER: the lance or an Ember Slash on a FROZEN monster = x2 damage + shards.
--   STORM Chain Bolt   : hits one monster, then jumps (capped) to more, BURNING ones first for extra
--                        damage. Static stacks; at 3 the bolt OVERLOADS it (shock + short stagger,
--                        then immune to that stagger for a while).
-- Numbers: WeaponSkillConfig. Clients get "SkillFx" CombatEvents for the reactions (cosmetic only).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local GearConfig = require(ReplicatedStorage.Shared.Config.GearConfig)
local WeaponSkillConfig = require(ReplicatedStorage.Shared.Config.WeaponSkillConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local CombatLog = require(script.Parent.CombatLog)
local HealthService = require(script.Parent.HealthService)
local Remotes = require(script.Parent.Remotes)
local StatusService = require(script.Parent.StatusService)

type Combatant = HealthService.Combatant

local Ember = WeaponSkillConfig.Skills.EmberSlash
local Frost = WeaponSkillConfig.Skills.FrostLance
local Bolt = WeaponSkillConfig.Skills.ChainBolt

local WeaponSkillService = {}

-- ---------- stacks (one counter per element per monster)
type Element = "Fire" | "Ice" | "Storm"
local ATTRIBUTE: { [Element]: string } = {
	Fire = WeaponSkillConfig.StacksAttribute,
	Ice = WeaponSkillConfig.ChillAttribute,
	Storm = WeaponSkillConfig.StaticAttribute,
}
local LIMITS: { [Element]: { max: number, seconds: number } } = {
	Fire = { max = Ember.MaxStacks, seconds = Ember.StackSeconds },
	Ice = { max = Frost.MaxStacks, seconds = Frost.StackSeconds },
	Storm = { max = Bolt.MaxStacks, seconds = Bolt.StackSeconds },
}
local stacks: { [Element]: { [Model]: { count: number, expires: number } } } = { Fire = {}, Ice = {}, Storm = {} }

local function getStacks(element: Element, model: Model): number
	local entry = stacks[element][model]
	return if entry then entry.count else 0
end

local function setStacks(element: Element, model: Model, count: number)
	if count <= 0 then
		stacks[element][model] = nil
		if model.Parent then
			model:SetAttribute(ATTRIBUTE[element], nil)
		end
	else
		count = math.min(count, LIMITS[element].max)
		stacks[element][model] = { count = count, expires = os.clock() + LIMITS[element].seconds }
		model:SetAttribute(ATTRIBUTE[element], count)
	end
end

local function addStacks(element: Element, model: Model, count: number)
	setStacks(element, model, getStacks(element, model) + count)
end

-- ---------- helpers
local function skillOf(player: Player): string?
	local weapon = player:GetAttribute("Gear_Weapon")
	return if type(weapon) == "string" then WeaponSkillConfig.ByWeapon[weapon] else nil
end

-- Same rule as the Armory weapon powers: open world only unless GearConfig.ArenaToo.
local function powersOn(model: Model): boolean
	if GearConfig.ArenaToo then
		return true
	end
	local room = model:GetAttribute("Room")
	return type(room) ~= "number" or room > WildConfig.FirstRoomId
end

local function rootPos(model: Model): Vector3?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function extraHit(target: Model, amount: number, player: Player, actionId: string)
	local character = player.Character
	local combatant = HealthService.get(target)
	if amount <= 0 or not character or not combatant or not combatant.alive then
		return
	end
	HealthService.applyDamage(target, amount, {
		attacker = character,
		attackerPlayer = player,
		actionId = actionId,
		lingering = true, -- no "direct": never re-triggers powers or stacks
		guardable = false, -- a lingering tick is never guarded (MAX 3.12), like MageService's
	})
end

-- Living monsters (never players) within `radius` of `at`, nearest first, except `skip`.
local function monstersNear(at: Vector3, radius: number, skip: { [Model]: boolean }): { Model }
	local found: { { model: Model, d: number } } = {}
	for _, tagged in CollectionService:GetTagged(CombatConfig.Tag) do
		local combatant = if tagged:IsA("Model") then HealthService.get(tagged) else nil
		local model = if combatant then combatant.model else nil
		local p = if model then rootPos(model) else nil
		if
			combatant
			and model
			and p
			and not skip[model]
			and combatant.alive
			and not combatant.player
			and combatant.team ~= "Players"
		then
			local d = (p - at).Magnitude
			if d <= radius then
				table.insert(found, { model = model, d = d })
			end
		end
	end
	table.sort(found, function(a, b)
		return a.d < b.d
	end)
	local out = {}
	for i, entry in found do
		out[i] = entry.model
	end
	return out
end

-- ---------- FIRE
-- One afterburn per monster: a new slash restarts it instead of stacking burn loops.
local burning: { [Model]: number } = {}
local function afterburn(target: Model, player: Player)
	local token = (burning[target] or 0) + 1
	burning[target] = token
	task.spawn(function()
		for _ = 1, Ember.AfterburnTicks do
			task.wait(Ember.AfterburnTickSeconds)
			if burning[target] ~= token then
				return
			end
			extraHit(target, Ember.AfterburnDamage, player, "SkillEmberBurn")
		end
		if burning[target] == token then
			burning[target] = nil
		end
	end)
end

local function ignite(center: Model, player: Player)
	local at = rootPos(center)
	if not at then
		return
	end
	Remotes.fireAll("CombatEvent", "SkillFx", { kind = "Ignite", at = at, radius = Ember.IgniteRadius })
	local near = monstersNear(at, Ember.IgniteRadius, { [center] = true })
	for i = 1, math.min(#near, Ember.IgniteMaxTargets) do
		local model = near[i]
		task.defer(extraHit, model, Ember.IgniteDamage, player, "SkillEmberIgnite")
		if powersOn(model) then
			addStacks("Fire", model, Ember.SpreadStacks)
		end
	end
	CombatLog.line(
		player.Character,
		center,
		Ember.ActionId,
		0,
		`ignite: spread to {math.min(#near, Ember.IgniteMaxTargets)}`
	)
end

-- ---------- ICE
local frozenUntil: { [Model]: number } = {} -- os.clock()
local chillImmuneUntil: { [Model]: number } = {} -- os.clock()

local function isFrozen(model: Model): boolean
	return (frozenUntil[model] or 0) > os.clock()
end

local function endFreeze(model: Model)
	frozenUntil[model] = nil
	chillImmuneUntil[model] = os.clock() + Frost.ImmuneSeconds
	if model.Parent then
		model:SetAttribute(WeaponSkillConfig.FrozenAttribute, nil)
		-- end OUR root early (shatter), but never cut a longer root from another source
		local rooted = model:GetAttribute("RootedUntil")
		if type(rooted) == "number" and rooted <= workspace:GetServerTimeNow() + Frost.FreezeSeconds then
			StatusService.clear(model, "Rooted")
		end
	end
end

local function freeze(model: Model)
	if not StatusService.apply(model, "Rooted", Frost.FreezeSeconds) then
		return -- immune (CannotBeRooted, e.g. a boss): the chill just slows
	end
	StatusService.stagger(model, Frost.FreezeSeconds)
	local untilTime = os.clock() + Frost.FreezeSeconds
	frozenUntil[model] = untilTime
	setStacks("Ice", model, 0)
	model:SetAttribute(WeaponSkillConfig.FrozenAttribute, workspace:GetServerTimeNow() + Frost.FreezeSeconds)
	task.delay(Frost.FreezeSeconds, function()
		if frozenUntil[model] == untilTime then
			endFreeze(model)
		end
	end)
end

local function chill(model: Model, count: number)
	if isFrozen(model) or (chillImmuneUntil[model] or 0) > os.clock() then
		return -- frozen already, or just thawed: no stun-lock
	end
	StatusService.apply(model, "Slowed", Frost.SlowSeconds)
	addStacks("Ice", model, count)
	if getStacks("Ice", model) >= Frost.MaxStacks then
		freeze(model)
	end
end

-- The killing blow on the ice: x ShatterMultiplier on the frozen monster, shards around it.
local function shatter(model: Model, player: Player, hitAmount: number)
	local at = rootPos(model)
	endFreeze(model)
	task.defer(extraHit, model, hitAmount * (Frost.ShatterMultiplier - 1), player, "SkillShatter")
	if not at then
		return
	end
	Remotes.fireAll("CombatEvent", "SkillFx", { kind = "Shatter", at = at, radius = Frost.ShardRadius })
	local near = monstersNear(at, Frost.ShardRadius, { [model] = true })
	for i = 1, math.min(#near, Frost.ShardMaxTargets) do
		task.defer(extraHit, near[i], Frost.ShardDamage, player, "SkillShatterShard")
	end
	CombatLog.line(
		player.Character,
		model,
		"SkillShatter",
		0,
		`shatter: shards hit {math.min(#near, Frost.ShardMaxTargets)}`
	)
end

-- ---------- STORM
local overloadImmuneUntil: { [Model]: number } = {} -- os.clock()

local function overload(model: Model, player: Player)
	local at = rootPos(model)
	setStacks("Storm", model, 0)
	if (overloadImmuneUntil[model] or 0) <= os.clock() then
		if StatusService.stagger(model, Bolt.OverloadStaggerSeconds) then
			overloadImmuneUntil[model] = os.clock() + Bolt.OverloadStaggerSeconds + Bolt.OverloadImmuneSeconds
		end
	end
	if not at then
		return
	end
	Remotes.fireAll("CombatEvent", "SkillFx", { kind = "Overload", at = at, radius = Bolt.OverloadRadius })
	for _, other in monstersNear(at, Bolt.OverloadRadius, {}) do
		task.defer(extraHit, other, Bolt.OverloadDamage, player, "SkillOverload")
	end
end

-- The bolt jumps from the first monster to up to MaxJumps more: burning ones first, then nearest.
local function chain(first: Model, player: Player, hitAmount: number)
	local from = rootPos(first)
	if not from then
		return
	end
	local character = player.Character
	local origin = if character then rootPos(character) else nil
	local points: { Vector3 } = if origin then { origin, from } else { from }
	local visited: { [Model]: boolean } = { [first] = true }
	local current = from
	for _ = 1, Bolt.MaxJumps do
		local near = monstersNear(current, Bolt.JumpRadius, visited)
		local nextModel: Model? = nil
		for _, model in near do
			if getStacks("Fire", model) > 0 or burning[model] then
				nextModel = model
				break
			end
		end
		nextModel = nextModel or near[1]
		if not nextModel then
			break
		end
		local target = nextModel :: Model
		visited[target] = true
		local p = rootPos(target) :: Vector3
		table.insert(points, p)
		current = p
		local onFire = getStacks("Fire", target) > 0 or burning[target] ~= nil
		local amount = hitAmount * Bolt.JumpShare * (if onFire then Bolt.BurningMultiplier else 1)
		task.defer(extraHit, target, amount, player, "SkillChainJump")
		if powersOn(target) then
			addStacks("Storm", target, 1)
		end
	end
	if #points > 1 then
		Remotes.fireAll("CombatEvent", "SkillFx", { kind = "Chain", points = points })
	end
end

-- ---------- hits
local function onDamaged(target: Combatant, amount: number, info: HealthService.DamageInfo)
	local player = info.attackerPlayer
	if not player or not info.direct or target.player or amount <= 0 then
		return
	end
	local model = target.model
	if not powersOn(model) then
		return
	end
	local skill = skillOf(player)
	local actionId = info.actionId

	-- Shatter: any direct player hit on a frozen monster (the freeze is the setup, the next hit pays).
	-- (not within 0.15 s of the freeze itself, so one multi-hit swing never freezes and shatters at once)
	if isFrozen(model) and os.clock() - ((frozenUntil[model] or 0) - Frost.FreezeSeconds) > 0.15 then
		shatter(model, player, amount)
		if actionId == Frost.ActionId then
			return
		end
	end

	if not target.alive then
		return -- the killing blow: no stacks or ice on a corpse
	end
	if skill == "EmberSlash" then
		if actionId == Ember.ActionId then
			-- The slash: consume the stacks, ignite at full, then it keeps burning.
			local count = getStacks("Fire", model)
			setStacks("Fire", model, 0)
			if count > 0 then
				task.defer(extraHit, model, count * Ember.BonusPerStack, player, "SkillEmberBonus")
			end
			if count >= Ember.MaxStacks then
				-- After the whole swing is resolved, so the stacks it spreads stay on the other
				-- monsters this same slash hit (the next slash can chain the pack).
				task.defer(ignite, model, player)
			end
			afterburn(model, player)
			if target.alive then
				setStacks("Fire", model, 1) -- still on fire
			end
		else
			addStacks("Fire", model, 1)
		end
	elseif skill == "FrostLance" then
		chill(model, if actionId == Frost.ActionId then Frost.LanceStacks else 1)
	elseif skill == "ChainBolt" then
		if actionId == Bolt.ActionId then
			if getStacks("Storm", model) >= Bolt.MaxStacks then
				overload(model, player)
			else
				addStacks("Storm", model, 1)
			end
			task.defer(chain, model, player, amount)
		else
			addStacks("Storm", model, 1)
		end
	end
end

local function forget(model: Model)
	burning[model] = nil
	frozenUntil[model] = nil
	chillImmuneUntil[model] = nil
	overloadImmuneUntil[model] = nil
	for element in ATTRIBUTE do
		setStacks(element, model, 0) -- no pips on a corpse
	end
	if model.Parent then
		model:SetAttribute(WeaponSkillConfig.FrozenAttribute, nil)
	end
end

function WeaponSkillService.start()
	HealthService.onDamaged(onDamaged)
	HealthService.onDied(function(combatant: Combatant)
		forget(combatant.model)
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local ok, err = pcall(function()
				local now = os.clock()
				for element, list in stacks do
					for model, entry in list do
						if now >= entry.expires or not model.Parent then
							-- each entry alone: one bad entry never skips the rest (audit 2.12)
							local ok, err = pcall(setStacks, element, model, 0)
							if not ok then
								warn(`[WeaponStacks] entry failed: {err}`)
							end
						end
					end
				end
				for model, untilTime in chillImmuneUntil do
					if untilTime <= now or not model.Parent then
						chillImmuneUntil[model] = nil
					end
				end
				for model, untilTime in overloadImmuneUntil do
					if untilTime <= now or not model.Parent then
						overloadImmuneUntil[model] = nil
					end
				end
			end)
			if not ok then
				warn(`[WeaponStacks] tick failed: {err}`)
			end
		end
	end)
end

return WeaponSkillService
