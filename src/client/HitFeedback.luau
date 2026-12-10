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

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local CameraShaker = require(ReplicatedStorage.Shared.Vendor.CameraShaker) :: any
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local CharacterAnimator = require(script.Parent.CharacterAnimator)
local HeroPose = require(script.Parent.HeroPose)
local HitStopTargets = require(script.Parent.HitStopTargets)
local StormrendFX = require(script.Parent.StormrendFX)
local Settings = require(script.Parent.Settings) -- Gauche: the player can turn shake off
local CameraNudge = require(script.Parent.CameraNudge)
local WarriorFX = require(script.Parent.VFX.WarriorFX)
local WarriorCamera = require(script.Parent.VFX.WarriorCamera)
local WarriorFXConfig = require(ReplicatedStorage.Shared.Config.WarriorFXConfig)

local Shake = CameraConfig.CameraShake
local HitStop = CameraConfig.HitStop
local Assist = CombatConfig.Client.AttackAssist
local localPlayer = Players.LocalPlayer

local HitFeedback = {}

local shaker: any = nil
local lastShake = -math.huge
local lastPriority = 0
local lastLightStop = -math.huge -- light hit-stop at most every 0.12 s (multi-hits, ticks)
local lastOwnHit = -math.huge -- os.clock() of the last Hit event YOU caused (miss text)

local function shake(kind: string, strength: number?)
	if not shaker or not Shake.Enabled or not Settings.get().Shake then
		return
	end
	local now = os.clock()
	local priority = (Shake.Priority :: any)[kind] or 0
	if now - lastShake < Shake.Cooldown and priority <= lastPriority then
		return -- inside the cooldown only a STRONGER kind may override
	end
	lastShake = now
	lastPriority = priority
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

-- Other client feel scripts (BossFightFx, Magna 8) shake through the same shaker, cooldown and
-- Shake setting. kind = a CameraConfig.CameraShake.Kinds key; strength scales it (default 1).
function HitFeedback.shake(kind: string, strength: number?)
	shake(kind, strength)
end

-- Skybreaker: the warrior's LAST combo step (WarriorCombo3 or 4, by the kit choice).
local function isSkybreaker(actionId: string): boolean
	local action = Actions.get(actionId)
	return action ~= nil
		and string.match(actionId, "^WarriorCombo%d+$") ~= nil
		and action.ComboNext == nil
		and Actions.isFollowUp(actionId)
end

-- The "heavy" hits: charged actions that deal damage themselves, and the NAMED finishers. Never a
-- basic hit, never another kit's last combo step, never lingering ticks (walls, burns).
local function isHeavy(actionId: string): boolean
	local action = Actions.get(actionId)
	if not action then
		return false
	end
	if table.find(Shake.HeavyActions, actionId) then
		return true
	end
	if Shake.HeavyWarriorFinisher and isSkybreaker(actionId) then
		return true
	end
	return action.Charge ~= nil and action.Damage > 0
end

local function isExplosion(actionId: string): boolean
	return table.find(Shake.ExplosionActions, actionId) ~= nil or isSkybreaker(actionId)
end

local function myRoot(): BasePart?
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

local feelHit: (Model, string, Model?) -> ()

-- Asta's fresh run 3.12: at the Icehowl Pack normal hits did 2-3 damage to the armored Rimeclaws and
-- the one-time "Armored!" hint (1.8 s) was cut off by the camp name. Every hit armor cuts now says so
-- over the creature, with the way to break it in the tutorial's own words.
local Armor = CombatConfig.Client.ArmorHint
local lastArmorText = -math.huge
local function showArmor(target: Model)
	local now = os.clock()
	if now - lastArmorText < Armor.EverySeconds then
		return
	end
	lastArmorText = now
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = target:GetPivot().Position + Vector3.new(0, Armor.Above, 0)
	anchor.Parent = workspace.Terrain
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(Armor.Width, Armor.Height)
	gui.AlwaysOnTop = true
	gui.Adornee = anchor
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Armor.Background
	label.BackgroundTransparency = 0.25
	label.Text = if UserInputService.TouchEnabled
		then Armor.TouchText
		else (string.gsub(Armor.KeyText, "{key}", CombatConfig.Client.KitKeys.Charge.Name))
	label.TextColor3 = Armor.Color
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.TextStrokeTransparency = 0
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Parent = gui
	TweenService:Create(
		label,
		TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, Armor.Seconds - 0.4),
		{ TextTransparency = 1, TextStrokeTransparency = 1, BackgroundTransparency = 1 }
	):Play()
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 3), UDim.new(0, 3)
	pad.Parent = label
	Debris:AddItem(anchor, Armor.Seconds + 0.1)
end

local function onHit(payload: { [string]: any })
	local character = localPlayer.Character
	local attacker, actionId = payload.attacker, payload.actionId
	if not character or attacker ~= character or type(actionId) ~= "string" then
		return
	end
	if payload.lingering then
		return -- burns / wall ticks: no tap, no pause, and they don't count as "your swing hit"
	end
	local target = payload.target
	if payload.armored and typeof(target) == "Instance" and target:IsA("Model") then
		showArmor(target)
	end
	lastOwnHit = os.clock()
	local hitModel: Model? = if typeof(target) == "Instance"
			and target:IsA("Model")
			and Players:GetPlayerFromCharacter(target) == nil
		then target
		else nil
	HeroPose.atImpact(payload, function()
		feelHit(character, actionId, hitModel)
	end)
end

-- The tap / micro pause (light) or shake + hit-stop (heavy), at the blade's impact moment.
-- Warrior AAA Phase 6 (pick 9A): the Warrior's finisher and abilities. Only these get a hit-stop; his combo hits
-- get only WarriorCamera's small directional kick (WarriorFX plays it with the impact).
local function warriorHeavy(actionId: string): boolean
	if
		string.match(actionId, "^ClassWarrior") ~= nil
		or actionId == "WarriorSpecial"
		or actionId == "WarriorCharge"
	then
		return true
	end
	local action = Actions.get(actionId)
	return action ~= nil and string.match(actionId, "^WarriorCombo%d+$") ~= nil and action.ComboNext == nil
end

local function heavyStop(character: Model, target: Model?)
	if HitStop.Enabled then
		StormrendFX.hitStop(character, HitStop.Seconds)
		CharacterAnimator.hitStop(character, HitStop.Seconds)
		HeroPose.hitStop(character, HitStop.Seconds)
		if target then
			HitStopTargets.freeze(target, HitStop.Seconds)
		end
	end
end

feelHit = function(character: Model, actionId: string, target: Model?)
	if WarriorFXConfig.Kicks ~= false and WarriorFX.owns(character, actionId) then
		local heavy = warriorHeavy(actionId)
		if heavy then
			heavyStop(character, target) -- client-only track pause: the server's timing is untouched
		end
		local at = if target then target:GetPivot().Position else nil
		if at then
			-- 9A: a small knock on a combo hit; strong on the finisher and abilities, strongest on Skyfall
			local strength = if actionId == "ClassWarriorSkyfall" then 1.3 elseif heavy then 1 else 0.35
			WarriorCamera.kick(at, character:GetPivot().Position, strength, heavy, 60)
		end
		return -- no noise shake: WarriorCamera's kicks own the Warrior's camera
	end
	if not isHeavy(actionId) then
		-- Gauche 3: every hit you land gets a small tap + micro pause, so you FEEL it connect.
		if Shake.LightOnEveryHit then
			shake("Light")
		end
		local now = os.clock()
		if HitStop.Enabled and HitStop.LightSeconds > 0 and now - lastLightStop >= 0.12 then
			lastLightStop = now
			StormrendFX.hitStop(character, HitStop.LightSeconds)
			CharacterAnimator.hitStop(character, HitStop.LightSeconds)
			HeroPose.hitStop(character, HitStop.LightSeconds)
			if target then
				HitStopTargets.freeze(target, HitStop.LightSeconds)
			end
		end
		return
	end
	shake("Hit")
	if HitStop.Enabled then
		StormrendFX.hitStop(character, HitStop.Seconds)
		CharacterAnimator.hitStop(character, HitStop.Seconds) -- the attack clip, when one plays
		HeroPose.hitStop(character, HitStop.Seconds) -- the code swing, when no clip plays
		if target then
			HitStopTargets.freeze(target, HitStop.Seconds) -- the monster holds with you (Nir 5.12)
		end
	end
end

-- Gauche 3 miss text: your melee swing hit nothing while an enemy was close -> a small grey "miss"
-- in front of you, so a whiff reads as a whiff (not as a broken game).
local function enemyNear(root: BasePart, radius: number): boolean
	for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
		if
			instance:IsA("Model")
			and instance ~= localPlayer.Character
			and instance:GetAttribute(CombatConfig.TeamAttribute) ~= "Players"
			and Players:GetPlayerFromCharacter(instance) == nil
		then
			local state = instance:GetAttribute(CombatConfig.ActionStateAttribute)
			if state ~= "Dead" and (instance:GetPivot().Position - root.Position).Magnitude <= radius then
				return true
			end
		end
	end
	return false
end

local function showMiss(at: Vector3)
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = at
	anchor.Parent = workspace.Terrain
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(110, 40) -- Asta 30.11: was too small to read on a phone
	gui.AlwaysOnTop = true
	gui.Adornee = anchor
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = Assist.MissText
	label.TextColor3 = Assist.MissColor
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.TextStrokeTransparency = 0
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Parent = gui
	TweenService:Create(anchor, TweenInfo.new(0.7), { WorldPosition = at + Vector3.new(0, 1.5, 0) }):Play()
	TweenService:Create(
		label,
		TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.35),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	):Play()
	Debris:AddItem(anchor, 0.8)
end

local function watchMiss(actionId: string, aim: any)
	local action = Actions.get(actionId)
	-- Melee shape hits only (projectiles / areas land later and report on their own).
	if
		not action
		or not action.Shape
		or action.Damage <= 0
		or action.Projectile
		or action.AreaPulses
		or action.Charge
	then
		return
	end
	local startedAt = os.clock()
	task.delay(action.Windup + action.Active + 0.2, function()
		local root = myRoot()
		if not root or lastOwnHit >= startedAt or not enemyNear(root, Assist.MissCheckRadius) then
			return
		end
		local forward = if typeof(aim) == "Vector3" then Vector3.new(aim.X, 0, aim.Z) else Vector3.zero
		local offset = if forward.Magnitude > 0.01 then forward.Unit * 4 else Vector3.zero
		showMiss(root.Position + offset + Vector3.new(0, 2, 0))
	end)
end

local function onAttackStarted(payload: { [string]: any })
	local attacker, actionId = payload.attacker, payload.actionId
	if typeof(attacker) ~= "Instance" or not attacker:IsA("Model") or type(actionId) ~= "string" then
		return
	end
	if attacker == localPlayer.Character then
		watchMiss(actionId, payload.aim)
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
			CameraNudge.add(offset) -- undone next frame (no drift)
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
