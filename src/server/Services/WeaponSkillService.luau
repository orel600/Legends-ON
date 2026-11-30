--!strict
-- Weapon skill rules (Gauche 3). The skill's swing itself is a normal action (AttackService: timing,
-- cooldown, the Cone hit). This service adds the LOGIC behind it, server-side only:
--   Ember Slash:
--     * Scorch: every direct hit from a player whose Armory weapon carries Ember Slash adds a stack
--       to the monster (max MaxStacks, fades after StackSeconds). Clients draw them as flame pips.
--     * The slash consumes the stacks: +BonusPerStack damage each.
--     * At MaxStacks it IGNITES the monster: an explosion around it hits other monsters and gives
--       each SpreadStacks (fire spreads through a pack).
--     * Everything the slash hits keeps burning (Afterburn ticks).
-- Numbers: WeaponSkillConfig. Clients get "SkillFx" CombatEvents for the explosions (cosmetic).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local GearConfig = require(ReplicatedStorage.Shared.Config.GearConfig)
local WeaponSkillConfig = require(ReplicatedStorage.Shared.Config.WeaponSkillConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local CombatLog = require(script.Parent.CombatLog)
local HealthService = require(script.Parent.HealthService)
local Remotes = require(script.Parent.Remotes)

type Combatant = HealthService.Combatant

local Ember = WeaponSkillConfig.Skills.EmberSlash
local STACKS = WeaponSkillConfig.StacksAttribute

local WeaponSkillService = {}

-- model -> { stacks, expires (os.clock) }
local scorch: { [Model]: { stacks: number, expires: number } } = {}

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

local function setStacks(model: Model, stacks: number)
	if stacks <= 0 then
		scorch[model] = nil
		model:SetAttribute(STACKS, nil)
	else
		scorch[model] = { stacks = stacks, expires = os.clock() + Ember.StackSeconds }
		model:SetAttribute(STACKS, stacks)
	end
end

local function addStacks(model: Model, count: number)
	local current = scorch[model]
	setStacks(model, math.min(Ember.MaxStacks, (if current then current.stacks else 0) + count))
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
	})
end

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
	local found: { { model: Model, d: number } } = {}
	for _, tagged in CollectionService:GetTagged(CombatConfig.Tag) do
		local combatant = if tagged:IsA("Model") then HealthService.get(tagged) else nil
		local model = if combatant then combatant.model else nil
		local p = if model then rootPos(model) else nil
		if
			combatant
			and model
			and model ~= center
			and combatant.alive
			and not combatant.player
			and combatant.team ~= "Players"
			and p
		then
			local d = (p - at).Magnitude
			if d <= Ember.IgniteRadius then
				table.insert(found, { model = model, d = d })
			end
		end
	end
	table.sort(found, function(a, b)
		return a.d < b.d
	end)
	for i = 1, math.min(#found, Ember.IgniteMaxTargets) do
		local model = found[i].model
		task.defer(extraHit, model, Ember.IgniteDamage, player, "SkillEmberIgnite")
		if powersOn(model) then
			addStacks(model, Ember.SpreadStacks)
		end
	end
	CombatLog.line(
		player.Character,
		center,
		Ember.ActionId,
		0,
		`ignite: spread to {math.min(#found, Ember.IgniteMaxTargets)}`
	)
end

local function onDamaged(target: Combatant, amount: number, info: HealthService.DamageInfo)
	local player = info.attackerPlayer
	if not player or not info.direct or target.player or amount <= 0 then
		return
	end
	local model = target.model
	if not powersOn(model) or skillOf(player) ~= "EmberSlash" then
		return
	end
	if info.actionId == Ember.ActionId then
		-- The slash: consume the stacks, ignite at full, then it keeps burning.
		local current = scorch[model]
		local stacks = if current then current.stacks else 0
		setStacks(model, 0)
		if stacks > 0 then
			task.defer(extraHit, model, stacks * Ember.BonusPerStack, player, "SkillEmberBonus")
		end
		if stacks >= Ember.MaxStacks then
			-- After the whole swing is resolved, so the stacks it spreads stay on the other monsters
			-- this same slash hit (the next slash can chain the pack).
			task.defer(ignite, model, player)
		end
		afterburn(model, player)
		if target.alive then
			setStacks(model, 1) -- still on fire
		end
	else
		addStacks(model, 1)
	end
end

function WeaponSkillService.start()
	HealthService.onDamaged(onDamaged)
	HealthService.onDied(function(combatant: Combatant)
		burning[combatant.model] = nil
		if combatant.model.Parent then
			setStacks(combatant.model, 0) -- no pips on a corpse
		else
			scorch[combatant.model] = nil
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()
			for model, entry in scorch do
				if now >= entry.expires or not model.Parent then
					scorch[model] = nil
					if model.Parent then
						model:SetAttribute(STACKS, nil)
					end
				end
			end
		end
	end)
end

return WeaponSkillService
