--!strict
-- VFX Studio emitters on every weapon (CombatVFXConfig; the emitters: Shared.VFX.CombatKit).
-- Client only, purely visual, driven by the server's existing CombatEvents; nothing is sent.
--   * VFXImpact at the target of every hit a player lands (all kits, the warrior included).
--   * VFXSparks running at rest on the bow, staff, blades and maces, + a burst on each damaging strike.
--   * Named strikes (assassin stabs, archer Pierce, tank Earth Breaker) on their weapon hooks.
-- Emitters are cloned verbatim; code only places them, Enables the rest ones (as authored) and :Emit()s.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local CombatVFXConfig = require(ReplicatedStorage.Shared.Config.CombatVFXConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local HeroPose = require(script.Parent.HeroPose)
local WarriorFX = require(script.Parent.VFX.WarriorFX)
local TankFX = require(script.Parent.VFX.TankFX)
local AssassinFX = require(script.Parent.VFX.AssassinFX)
local ArcherFX = require(script.Parent.VFX.ArcherFX)
local MageFX = require(script.Parent.VFX.MageFX)
local MageInferno = require(script.Parent.VFX.MageInferno)

local CombatVFX = {}

local function template(name: string): ParticleEmitter?
	local folder = ReplicatedStorage.Shared:FindFirstChild("VFX")
	local kit = if folder then folder:FindFirstChild(CombatVFXConfig.Kit) else nil
	local emitter = if kit then kit:FindFirstChild(name) else nil
	return if emitter and emitter:IsA("ParticleEmitter") then emitter else nil
end

local function weapon(character: Model, name: string): Model?
	local folder = character:FindFirstChild("KitWeapon")
	local found = if folder then folder:FindFirstChild(name) else nil
	return if found and found:IsA("Model") then found else nil
end

local function hookOn(model: Model, hookName: string): Attachment?
	local found = model:FindFirstChild(hookName, true) -- e.g. VFX_CrystalCore sits on the crystal pivot
	return if found and found:IsA("Attachment") then found else nil
end

-- The (one, reused) clone of `emitterName` on `hook`; created on first use.
local function emitterOn(hook: Attachment, emitterName: string): ParticleEmitter?
	local existing = hook:FindFirstChild(emitterName)
	if existing and existing:IsA("ParticleEmitter") then
		return existing
	end
	local source = template(emitterName)
	if not source then
		return nil
	end
	local clone = source:Clone()
	clone.Parent = hook
	return clone
end

-- Rest sparks on a character's weapons (idempotent: a hook that has them is skipped).
local function dressCharacter(character: Model)
	local rest = CombatVFXConfig.RestSparks
	for weaponName, hooks in rest.Weapons do
		local model = weapon(character, weaponName)
		if model then
			for _, hookName in hooks do
				local hook = hookOn(model, hookName)
				if hook and not hook:FindFirstChild(rest.Emitter) then
					local emitter = emitterOn(hook, rest.Emitter)
					if emitter then
						emitter.Enabled = true -- as authored (VFXSparks is persisted Enabled)
					end
				end
			end
		end
	end
end

local function scan()
	for _, player in Players:GetPlayers() do
		if player.Character then
			dressCharacter(player.Character)
		end
	end
end

local function emitOnWeapons(
	character: Model,
	weaponNames: { string },
	hookName: string,
	emitterName: string,
	count: number
)
	for _, weaponName in weaponNames do
		local model = weapon(character, weaponName)
		local hook = if model then hookOn(model, hookName) else nil
		local emitter = if hook then emitterOn(hook, emitterName) else nil
		if emitter then
			emitter:Emit(count)
		end
	end
end

local function onAttack(attacker: Model, actionId: string)
	if
		not Players:GetPlayerFromCharacter(attacker)
		or WarriorFX.owns(attacker, actionId)
		or TankFX.owns(attacker, actionId)
		or AssassinFX.owns(attacker, actionId)
		or ArcherFX.owns(attacker, actionId)
		or MageFX.owns(attacker, actionId)
		or MageInferno.owns(attacker, actionId)
	then
		return
	end
	local action = Actions.get(actionId)
	if not action then
		return
	end
	task.delay(action.Windup + HeroPose.midStrikeDelay(attacker, actionId), function() -- blade in front
		if not attacker.Parent then
			return
		end
		-- the strike's spark burst on this owner's rest-spark weapons
		if action.Damage > 0 then
			local rest = CombatVFXConfig.RestSparks
			for weaponName, hooks in rest.Weapons do
				for _, hookName in hooks do
					emitOnWeapons(attacker, { weaponName }, hookName, rest.Emitter, rest.StrikeCount)
				end
			end
		end
		-- named strikes
		for _, rule in CombatVFXConfig.OnAction do
			if string.match(actionId, rule.Pattern) then
				local targets = rule.Weapons
				if rule.AlternateByStep then
					local step = tonumber(string.match(actionId, "(%d+)$")) or 1
					targets = { rule.Weapons[(step - 1) % #rule.Weapons + 1] }
				end
				emitOnWeapons(attacker, targets, rule.Hook, rule.Emitter, rule.Count)
			end
		end
	end)
end

-- VFXImpact at the target: a short-lived Attachment on Terrain carrying a clone.
local impactAt: (Model) -> ()

local function onHit(payload: { [string]: any })
	local attacker, target = payload.attacker, payload.target
	if
		payload.lingering == true -- burns and wall ticks: no impact per tick (MAX 17.11)
		or typeof(attacker) ~= "Instance"
		or not attacker:IsA("Model")
		or not Players:GetPlayerFromCharacter(attacker)
		or typeof(target) ~= "Instance"
		or not target:IsA("Model")
		or WarriorFX.ownsHit(payload) -- WarriorFX plays this impact
		or TankFX.ownsHit(payload) -- TankFX plays this impact
		or AssassinFX.ownsHit(payload) -- AssassinFX plays this impact (recorded in its clip)
		or ArcherFX.ownsHit(payload) -- ArcherFX plays this impact
		or MageFX.ownsHit(payload) -- MageFX plays this impact
		or MageInferno.owns(attacker, payload.actionId) -- the Fire Mage draws its own impacts
	then
		return
	end
	HeroPose.atImpact(payload, function()
		impactAt(target)
	end)
end

impactAt = function(target: Model)
	local def = CombatVFXConfig.Impact
	local source = template(def.Emitter)
	if not source then
		return
	end
	local holder = Instance.new("Attachment")
	holder.Name = "CombatImpact"
	holder.WorldPosition = target:GetPivot().Position
	holder.Parent = workspace.Terrain
	local emitter = source:Clone()
	emitter.Parent = holder
	emitter:Emit(def.Count)
	Debris:AddItem(holder, source.Lifetime.Max + 0.5)
end

function CombatVFX.start()
	task.spawn(function()
		while true do
			scan()
			task.wait(CombatVFXConfig.ScanSeconds)
		end
	end)
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "Hit" then
			onHit(payload)
		elseif kind == "AttackStarted" then
			local attacker, actionId = payload.attacker, payload.actionId
			if typeof(attacker) == "Instance" and attacker:IsA("Model") and type(actionId) == "string" then
				onAttack(attacker, actionId)
			end
		end
	end)
end

return CombatVFX
