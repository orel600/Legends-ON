--!strict
-- Hit feedback on YOUR camera and YOUR weapon (Orel's approved reference; MAX 17.11). Client only,
-- purely cosmetic, driven by the server's existing CombatEvents and your replicated ActionState:
--   * Camera shake (the vendored VFX Studio CameraShaker, one per client), numbers from its presets:
--       Hit       - YOUR charged hit or combo finisher lands (never a basic hit)
--       Bump      - YOU are knocked down
--       Explosion - a Skybreaker / Earth Breaker / W9 leap lands within ExplosionRadius of you
--     One shared Cooldown, a master toggle and a Scale (CameraConfig.CameraShake).
--   * Hit-stop: ~0.05 s freeze of YOUR OWN weapon swing + its emitters when YOUR charged hit / finisher
--     lands (StormrendFX.hitStop). Never the server, input or any other player.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local CameraShaker = require(ReplicatedStorage.Shared.Vendor.CameraShaker) :: any
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local StormrendFX = require(script.Parent.StormrendFX)

local Shake = CameraConfig.CameraShake
local HitStop = CameraConfig.HitStop
local localPlayer = Players.LocalPlayer

local HitFeedback = {}

local shaker: any = nil
local lastShake = -math.huge

local function shake(kind: string, strength: number?)
	if not shaker or not Shake.Enabled then
		return
	end
	local now = os.clock()
	if now - lastShake < Shake.Cooldown then
		return
	end
	lastShake = now
	local k = (Shake.Kinds :: any)[kind]
	local instance = CameraShaker.CameraShakeInstance.new(
		k.Magnitude * Shake.Scale * (strength or 1),
		k.Roughness,
		k.FadeIn,
		k.FadeOut
	)
	instance.PositionInfluence = k.Position
	instance.RotationInfluence = k.Rotation
	shaker:Shake(instance)
end

-- A charged action or the last step of a combo chain: the "heavy" hits (basic hits never count).
local function isHeavy(actionId: string): boolean
	local action = Actions.get(actionId)
	if not action then
		return false
	end
	return action.Charge ~= nil or (action.ComboNext == nil and Actions.isFollowUp(actionId))
end

local function isExplosion(actionId: string): boolean
	if table.find(Shake.ExplosionActions, actionId) then
		return true
	end
	-- the warrior's combo finisher (Skybreaker)
	local action = Actions.get(actionId)
	return action ~= nil
		and string.match(actionId, "^WarriorCombo%d+$") ~= nil
		and action.ComboNext == nil
		and Actions.isFollowUp(actionId)
end

local function myRoot(): BasePart?
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

local function onHit(payload: { [string]: any })
	local character = localPlayer.Character
	local attacker, actionId = payload.attacker, payload.actionId
	if not character or attacker ~= character or type(actionId) ~= "string" or not isHeavy(actionId) then
		return
	end
	shake("Hit")
	if HitStop.Enabled then
		StormrendFX.hitStop(character, HitStop.Seconds)
	end
end

local function onAttackStarted(payload: { [string]: any })
	local attacker, actionId = payload.attacker, payload.actionId
	if typeof(attacker) ~= "Instance" or not attacker:IsA("Model") or type(actionId) ~= "string" then
		return
	end
	if not isExplosion(actionId) then
		return
	end
	local action = Actions.get(actionId)
	task.delay(if action then action.Windup else 0, function()
		local root = myRoot()
		if not root or not attacker.Parent then
			return
		end
		local distance = (attacker:GetPivot().Position - root.Position).Magnitude
		if distance <= Shake.ExplosionRadius then
			shake("Explosion", 1 - 0.5 * distance / Shake.ExplosionRadius) -- a little softer far away
		end
	end)
end

local function watchCharacter(character: Model)
	character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
		if character:GetAttribute(CombatConfig.ActionStateAttribute) == "KnockedDown" then
			shake("Bump")
		end
	end)
end

function HitFeedback.start()
	-- One shaker per client, applied after the default camera each frame.
	shaker = CameraShaker.new(Enum.RenderPriority.Camera.Value + 1, function(offset: CFrame)
		local camera = workspace.CurrentCamera
		if camera then
			camera.CFrame *= offset
		end
	end)
	shaker:Start()

	if localPlayer.Character then
		watchCharacter(localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(watchCharacter)

	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "Hit" then
			onHit(payload)
		elseif kind == "AttackStarted" then
			onAttackStarted(payload)
		end
	end)
end

return HitFeedback
