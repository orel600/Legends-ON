--!strict
-- Shopkeepers (client): a calm idle for every keeper that wears a rigged 3D model (KeeperLookService),
-- posed from code each frame, cosmetic only: slow breathing, a gentle sway, the arms hanging
-- relaxed instead of the model's A-pose, the head turning to a nearby player, and a nod when this
-- player talks to the keeper (any prompt on the keeper). Numbers in KeeperLookConfig.
-- A pose is a rotation delta D per bone in the model frame (front +Z, up +Y, left +X); with R = the
-- bone's rest rotation in that frame, Bone.Transform = R^-1 * D * R (same method as the zone monsters).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local KeeperLookConfig = require(ReplicatedStorage.Shared.Config.KeeperLookConfig)

local Cfg = KeeperLookConfig
local BONES = { "Spine01", "Spine", "neck", "Head", "LeftArm", "RightArm", "LeftForeArm", "RightForeArm" }

type BoneRig = { bone: Bone, rest: CFrame, restInverse: CFrame, at: Vector3 }

type Tracked = {
	model: Model,
	visual: Model,
	toModel: CFrame, -- world rotation -> model frame
	bones: { [string]: BoneRig },
	armRoll: { Left: number, Right: number }, -- degrees, brings the A-pose arms down
	headAt: Vector3, -- world position of the head bone at rest
	look: number, -- current head turn, degrees (+ = towards the keeper's left)
	seed: number,
	nodStart: number?,
	live: boolean, -- posed every frame (near the camera)
}

local KeeperAnimator = {}

local tracked: { [Model]: Tracked } = {}
local pending: { [Model]: boolean } = {}
local localPlayer = Players.LocalPlayer

local function collectBones(visual: Model, toModel: CFrame): { [string]: BoneRig }?
	local wanted: { [string]: boolean } = {}
	for _, name in BONES do
		wanted[name] = true
	end
	local bones: { [string]: BoneRig } = {}
	local count = 0
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("Bone") and wanted[descendant.Name] then
			-- WorldCFrame is read before any Transform is set, so it is the rest pose.
			local rest = toModel * descendant.WorldCFrame.Rotation
			bones[descendant.Name] = {
				bone = descendant,
				rest = rest,
				restInverse = rest:Inverse(),
				at = toModel * descendant.WorldPosition,
			}
			wanted[descendant.Name] = false
			count += 1
		end
	end
	return if count == #BONES then bones else nil
end

-- How far each upper arm must roll down (degrees) to hang at ArmDropDegrees below level.
-- Roll > 0 about the front axis raises the LEFT arm and lowers the RIGHT one.
local function armRolls(bones: { [string]: BoneRig }, target: number): { Left: number, Right: number }
	local function roll(side: string, sign: number): number
		local along = bones[side .. "ForeArm"].at - bones[side .. "Arm"].at
		local drop = math.deg(math.atan2(-along.Y, Vector3.new(along.X, 0, along.Z).Magnitude))
		return sign * (target - drop)
	end
	local result = { Left = roll("Left", -1), Right = roll("Right", 1) }
	return result
end

local function setDelta(rig: BoneRig?, delta: CFrame)
	if rig then
		rig.bone.Transform = rig.restInverse * delta * rig.rest
	end
end

local function pose(t: Tracked, now: number, dt: number)
	local bones = t.bones
	local breathe = math.sin((now + t.seed) * 2 * math.pi / Cfg.BreathSeconds)
	local sway = math.sin((now + t.seed * 1.7) * 2 * math.pi / Cfg.SwaySeconds)

	-- Head: turn to the nearest player in front, inside LookDistance; else back to the front.
	local wanted = 0
	if t.live then
		local best = Cfg.LookDistance
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local head = if character then character:FindFirstChild("Head") else nil
			if head and head:IsA("BasePart") then
				local offset = head.Position - t.headAt
				if offset.Magnitude < best then
					local rel = t.toModel * offset
					local yaw = math.deg(math.atan2(rel.X, rel.Z))
					if math.abs(yaw) <= Cfg.LookMaxDegrees + 30 then
						best = offset.Magnitude
						wanted = math.clamp(yaw, -Cfg.LookMaxDegrees, Cfg.LookMaxDegrees)
					end
				end
			end
		end
	end
	local blend = math.min(1, dt * Cfg.LookBlendPerSecond)
	t.look += (wanted - t.look) * blend

	local nod = 0
	if t.nodStart then
		local p = (now - t.nodStart) / Cfg.NodSeconds
		if p >= 1 then
			t.nodStart = nil
		else
			nod = math.sin(p * math.pi) * Cfg.NodDegrees
		end
	end

	local look = math.rad(t.look)
	setDelta(bones.Spine01, CFrame.Angles(math.rad(breathe * Cfg.BreathDegrees * 0.5), 0, 0))
	setDelta(bones.Spine, CFrame.Angles(0, 0, math.rad(sway * Cfg.SwayDegrees)))
	setDelta(bones.neck, CFrame.Angles(math.rad(nod * 0.4), look * Cfg.NeckShare, 0))
	setDelta(
		bones.Head,
		CFrame.Angles(math.rad(nod * 0.6 - breathe * Cfg.BreathDegrees * 0.3), look * (1 - Cfg.NeckShare), 0)
	)
	-- Arms: hang relaxed, swing a touch with the breath (counter to the chest so they stay still).
	setDelta(bones.LeftArm, CFrame.Angles(0, 0, math.rad(t.armRoll.Left - breathe * 0.6)))
	setDelta(bones.RightArm, CFrame.Angles(0, 0, math.rad(t.armRoll.Right + breathe * 0.6)))
end

local function track(model: Model)
	if tracked[model] or pending[model] then
		return
	end
	pending[model] = true
	task.spawn(function()
		local visual = model:WaitForChild(Cfg.VisualName, 10)
		pending[model] = nil
		local frame = if visual then visual:GetAttribute(Cfg.FrameAttribute) else nil
		local look = KeeperLookConfig.Keepers[model.Name]
		if not visual or not visual:IsA("Model") or typeof(frame) ~= "CFrame" or not look or model.Parent == nil then
			return
		end
		local toModel = frame.Rotation:Inverse()
		local bones = collectBones(visual, toModel)
		local tries = 0
		while not bones and tries < Cfg.BoneWaitTries and model.Parent ~= nil do
			tries += 1
			task.wait(Cfg.BoneWaitSeconds)
			bones = collectBones(visual, toModel)
		end
		if not bones then
			if model.Parent ~= nil then
				warn(`KeeperAnimator: {model.Name} has no usable bones; it stays in its rest pose`)
			end
			return
		end
		local t: Tracked = {
			model = model,
			visual = visual,
			toModel = toModel,
			bones = bones,
			armRoll = armRolls(bones, look.ArmDropDegrees),
			headAt = bones.Head.bone.WorldPosition,
			look = 0,
			seed = (#model.Name * 1.37) % 5,
			live = false,
		}
		tracked[model] = t
		pose(t, os.clock(), 1) -- arms down at once, even far away
	end)
end

function KeeperAnimator.start()
	for _, model in CollectionService:GetTagged(Cfg.Tag) do
		if model:IsA("Model") then
			track(model)
		end
	end
	CollectionService:GetInstanceAddedSignal(Cfg.Tag):Connect(function(instance: Instance)
		if instance:IsA("Model") then
			track(instance)
		end
	end)
	CollectionService:GetInstanceRemovedSignal(Cfg.Tag):Connect(function(instance: Instance)
		if instance:IsA("Model") then
			tracked[instance] = nil
		end
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if player ~= localPlayer then
			return
		end
		local model = prompt:FindFirstAncestorOfClass("Model")
		local t = if model then tracked[model] else nil
		if t then
			t.nodStart = os.clock()
		end
	end)

	RunService.RenderStepped:Connect(function(dt: number)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local maxDistance = if UserInputService.TouchEnabled
			then Cfg.AnimateMaxDistanceTouch
			else Cfg.AnimateMaxDistance
		local now = os.clock()
		for model, t in tracked do
			if model.Parent == nil or t.visual.Parent ~= model then
				tracked[model] = nil
				continue
			end
			local near = (t.headAt - camera.CFrame.Position).Magnitude <= maxDistance
			if near then
				t.live = true
				pose(t, now, dt)
			elseif t.live then
				t.live = false
				t.look = 0
				t.nodStart = nil
				pose(t, now, 1) -- settle into the calm rest, then hold it
			end
		end
	end)
end

return KeeperAnimator
