--!strict
-- Plays the wild boss's own clips on its real model (server: WildEliteService gives the boss the
-- model WildEliteConfig.Boss.Visual.Template and the tag Visual.Tag). Cosmetic and client only: the
-- hit box, the moves and the timing all stay the server's. No model, no clips or too far = nothing.
--   * Walk: looped while the boss's body moves faster than Visual.WalkMinSpeed.
--   * Roar: once when it wakes and each time the server bumps the model attribute Visual.RoarAttribute.
--   * Attack: posed in code (shared MonsterMotion, Visual.Motion) when the ActionState attribute turns
--     "Windup", timed so the blow lands when the server's hit does. No clip, so nothing to upload.
--   * Death: the same code fall as the zone monsters when Health reaches 0.
-- Clips (Animator) and code poses never run at once: an attack or the fall stops the clips first.
-- Code poses are written in RunService.PreSimulation, AFTER the Animator's step, so the Animator can
-- not overwrite them before the frame is drawn (written in RenderStepped they would be lost).
-- WHERE THE CLIPS COME FROM (same rule as AnimationConfig, no uploads here):
--   * Visual.AssetIds: uploaded animation ids by clip name. Empty until an upload is approved.
--   * Studio only: KeyframeSequences named like the clips in ReplicatedStorage.<Visual.StudioClipsFolder>
--     (saved in the place, e.g. from the importer's RBX_ANIMSAVES) are registered locally.
-- The Meshy clip files call their root "Armature" while the imported model's root is its MeshPart, so
-- a clip does not move the model until that root pose is renamed: done here for the Studio clips.
-- Uploaded clips must be renamed BEFORE the upload.

local CollectionService = game:GetService("CollectionService")
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local MonsterMotion = require(ReplicatedStorage.Shared.MonsterMotion)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local WildEliteConfig = require(ReplicatedStorage.Shared.Config.WildEliteConfig)

local Visual = WildEliteConfig.Boss.Visual
local Motion = Visual.Motion

type BoneRig = { bone: Bone, name: string, rest: CFrame, restInverse: CFrame, at: Vector3, fix: Vector3 }

type Rig = {
	model: Model,
	root: BasePart,
	walk: AnimationTrack?,
	roar: AnimationTrack?,
	connection: RBXScriptConnection?,
	lateController: RBXScriptConnection?,
	bones: { BoneRig }?, -- nil: the rig lacks a bone the code motion needs (clips still play)
	height: number,
	attackSeconds: number,
	wasWindup: boolean,
	attackStart: number?,
	deathStart: number?,
	posed: boolean, -- code poses were written last frame
	hips: RestBone?, -- for the clip ground lock (4.12)
	feet: { RestBone },
	drawn: { [Bone]: CFrame }, -- the clip pose drawn last frame (with the lock's Hips offset)
	blendFrom: { [Bone]: CFrame }?, -- a code pose starting over a clip blends in from this
	blendStart: number,
}

-- A bone with its rest pose in its mesh part's space: the chain of Bone.CFrame, no Transform.
type RestBone = { bone: Bone, rest: CFrame }

local BossAnimator = {}

local rigs: { [Model]: Rig } = {}

local function skinnedPart(visual: Instance): MeshPart?
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("Bone") then
			local part = descendant:FindFirstAncestorWhichIsA("MeshPart")
			if part then
				return part
			end
		end
	end
	return nil
end

-- The imported model brings its own AnimationController, and it can reach the client AFTER the bones.
-- Two controllers on one model freeze every clip, so wait for the model's own one and make a local
-- one only when none arrives. Returns the animator and the controller made here (nil if not made).
local function animatorOf(visual: Instance): (Animator, AnimationController?)
	local made: AnimationController? = nil
	local controller = visual:FindFirstChildWhichIsA("AnimationController", true)
	local tries = 0
	while not controller and tries < Visual.BoneWaitTries do
		tries += 1
		task.wait(Visual.BoneWaitSeconds)
		controller = visual:FindFirstChildWhichIsA("AnimationController", true)
	end
	if not controller then
		local created = Instance.new("AnimationController")
		created.Parent = visual
		controller = created
		made = created
	end
	local animator = (controller :: Instance):FindFirstChildWhichIsA("Animator")
	if not animator then
		local created = Instance.new("Animator")
		created.Parent = controller
		animator = created
	end
	return animator :: Animator, made
end

-- A clip's id: the uploaded one, or (Studio only) the place's KeyframeSequence registered locally
-- with its root pose renamed to the model's root part.
local function clipId(name: string, rootName: string): string?
	local uploaded = (Visual.AssetIds :: { [string]: number })[name]
	if uploaded then
		return `rbxassetid://{uploaded}`
	end
	if not RunService:IsStudio() then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild(Visual.StudioClipsFolder)
	local source = if folder then folder:FindFirstChild(name) else nil
	if not (source and source:IsA("KeyframeSequence")) then
		return nil
	end
	local copy = source:Clone()
	for _, keyframe in copy:GetChildren() do
		local pose = keyframe:FindFirstChild(Visual.ClipRootName)
		if pose then
			pose.Name = rootName
		end
	end
	local ok, id = pcall(function()
		return KeyframeSequenceProvider:RegisterKeyframeSequence(copy)
	end)
	return if ok then id else nil
end

local function loadTrack(animator: Animator, name: string, rootName: string, looped: boolean): AnimationTrack?
	local id = clipId(name, rootName)
	if not id then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local ok, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not ok then
		return nil
	end
	track.Looped = looped
	track.Priority = if looped then Enum.AnimationPriority.Movement else Enum.AnimationPriority.Action
	return track
end

-- The bones the code motion poses, with their rest pose in the model frame (front +Z, up +Y, left +X).
-- Bone.WorldCFrame is the rest pose (it leaves Transform out), so this works while a clip plays.
local function collectBones(part: MeshPart, root: BasePart): { BoneRig }?
	local wanted: { [string]: boolean } = {}
	for _, name in MonsterMotion.Bones do
		wanted[name] = true
	end
	-- The model faces the hit box's look (-Z); the motion's front is +Z.
	local toModel = (root.CFrame.Rotation * CFrame.Angles(0, math.pi, 0)):Inverse()
	local bones: { BoneRig } = {}
	for _, descendant in part:GetDescendants() do
		if descendant:IsA("Bone") and wanted[descendant.Name] then
			local rest = toModel * descendant.WorldCFrame.Rotation
			table.insert(bones, {
				bone = descendant,
				name = descendant.Name,
				rest = rest,
				restInverse = rest:Inverse(),
				at = toModel * descendant.WorldPosition,
				fix = Vector3.zero,
			})
			wanted[descendant.Name] = false
		end
	end
	if #bones ~= #MonsterMotion.Bones then
		return nil
	end
	-- Same arm fit as the zone monsters: bring each upper arm to the rest the motion was written on.
	local byName: { [string]: BoneRig } = {}
	for _, bone in bones do
		byName[bone.name] = bone
	end
	for side, sign in { Left = -1, Right = 1 } do
		local upper, fore = byName[side .. "Arm"], byName[side .. "ForeArm"]
		if upper and fore then
			local along = fore.at - upper.at
			local drop = math.deg(math.atan2(-along.Y, Vector3.new(along.X, 0, along.Z).Magnitude))
			upper.fix = Vector3.new(0, 0, sign * (Motion.AuthoredArmDropDegrees - drop))
		end
	end
	return bones
end

local function busy(rig: Rig): boolean
	return rig.attackStart ~= nil or rig.deathStart ~= nil
end

local function stopClips(rig: Rig)
	for _, track in { rig.walk, rig.roar } do
		if track and track.IsPlaying then
			track:Stop(Motion.ClipFade)
		end
	end
end

local function playRoar(rig: Rig)
	local roar = rig.roar
	if roar and not busy(rig) then
		roar:Play(Visual.Fade, 1, Visual.Clips.Roar.Speed)
	end
end

local function drop(model: Model)
	local rig = rigs[model]
	if rig then
		if rig.connection then
			rig.connection:Disconnect()
		end
		if rig.lateController then
			rig.lateController:Disconnect()
		end
		rigs[model] = nil
	end
end

-- The visual streams in piece by piece: the tag can arrive before the skinned part and its bones, so
-- look again for a while before deciding the model is static.
local function waitForSkinnedPart(model: Model, visual: Instance): MeshPart?
	for _ = 1, Visual.BoneWaitTries do
		local part = skinnedPart(visual)
		if part then
			return part
		end
		task.wait(Visual.BoneWaitSeconds)
		if not (model.Parent and visual.Parent) then
			return nil
		end
	end
	return nil
end

-- The bones the clip ground lock uses (Hips + feet / toes), with their rest pose in part space.
local function restBones(part: MeshPart): (RestBone?, { RestBone })
	local hips: RestBone? = nil
	local feet: { RestBone } = {}
	for _, descendant in part:GetDescendants() do
		if descendant:IsA("Bone") then
			local isFoot = table.find(Visual.GroundBones, descendant.Name) ~= nil
			if isFoot or descendant.Name == MonsterMotion.HipsBone then
				local rest = descendant.CFrame
				local parent = descendant.Parent
				while parent and parent:IsA("Bone") do
					rest = parent.CFrame * rest
					parent = parent.Parent
				end
				if isFoot then
					table.insert(feet, { bone = descendant, rest = rest })
				else
					hips = { bone = descendant, rest = rest }
				end
			end
		end
	end
	return hips, feet
end

-- While a clip plays (Asta 4.12): the model is scaled ~6.5x and Roblox scales the clip's Hips
-- translation with it, so the body flew 20-40 studs up each walk cycle. Drop the clip's Hips
-- translation, then move the Hips so the lowest foot / toe sits at its rest height.
local function groundLock(rig: Rig, part: BasePart)
	local hips = rig.hips
	if not hips then
		return
	end
	local bone = hips.bone
	bone.Transform = bone.Transform.Rotation
	if #rig.feet == 0 then
		return
	end
	local lift = math.huge
	for _, foot in rig.feet do
		local restY = (part.CFrame * foot.rest).Position.Y
		lift = math.min(lift, foot.bone.TransformedWorldCFrame.Position.Y - restY)
	end
	local limit = rig.height * Visual.GroundLockMaxPortion
	lift = math.clamp(lift, -limit, limit)
	if math.abs(lift) > 0.01 then
		local offset = (part.CFrame * hips.rest):VectorToObjectSpace(Vector3.new(0, -lift, 0))
		bone.Transform = CFrame.new(offset) * bone.Transform
	end
end

local adopting: { [Model]: boolean } = {}
local readopt: (Model) -> ()

local function adopt(model: Instance)
	if not model:IsA("Model") or rigs[model] or adopting[model] then
		return
	end
	adopting[model] = true
	local root = model:WaitForChild("HumanoidRootPart", Visual.PartWaitSeconds)
	local visual = model:WaitForChild(ModelSwapConfig.VisualName, Visual.PartWaitSeconds)
	local part = if visual and root and root:IsA("BasePart") then waitForSkinnedPart(model, visual) else nil
	adopting[model] = nil
	if not (part and visual and root and root:IsA("BasePart")) then
		return -- no model, or a static one: nothing to animate
	end
	if rigs[model] or not CollectionService:HasTag(model, Visual.Tag) then
		return
	end
	adopting[model] = true
	local animator, made = animatorOf(visual :: Instance)
	adopting[model] = nil
	if rigs[model] or not (model.Parent and CollectionService:HasTag(model, Visual.Tag)) then
		if made then
			made:Destroy()
		end
		return
	end
	local typeId = model:GetAttribute("Creature")
	local types = WaveConfig.CreatureTypes :: { [string]: { AttackWindup: number? } }
	local def = if type(typeId) == "string" then types[typeId] else nil
	local windup = (if def then def.AttackWindup else nil) or 0.8
	local hitAt = (MonsterMotion.HitAt :: { [string]: number })[Motion.Attack] or 0.6
	local hips, feet = restBones(part)
	local rig: Rig = {
		model = model,
		root = root :: BasePart,
		walk = loadTrack(animator, Visual.Clips.Walk.Name, part.Name, true),
		roar = loadTrack(animator, Visual.Clips.Roar.Name, part.Name, false),
		connection = nil,
		lateController = nil,
		bones = collectBones(part, root :: BasePart),
		height = part.Size.Y,
		attackSeconds = math.max(Motion.AttackMinSeconds, windup / hitAt),
		wasWindup = false,
		attackStart = nil,
		deathStart = nil,
		posed = false,
		hips = hips,
		feet = feet,
		drawn = {},
		blendFrom = nil,
		blendStart = 0,
	}
	rig.connection = model:GetAttributeChangedSignal(Visual.RoarAttribute):Connect(function()
		playRoar(rig)
	end)
	if made then
		-- Safety net: the model's own controller turned up after all. Drop ours and start again on it.
		rig.lateController = (visual :: Instance).DescendantAdded:Connect(function(descendant)
			if descendant:IsA("AnimationController") and descendant ~= made then
				drop(model)
				made:Destroy()
				task.spawn(readopt, model)
			end
		end)
	end
	rigs[model] = rig
	playRoar(rig) -- it wakes with a roar
end

readopt = adopt

local function update()
	local camera = Workspace.CurrentCamera
	for model, rig in rigs do
		local walk = rig.walk
		if not model.Parent then
			drop(model)
		elseif walk then
			local velocity = rig.root.AssemblyLinearVelocity
			local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
			local near = camera ~= nil
				and (camera.CFrame.Position - rig.root.Position).Magnitude <= Visual.AnimateMaxDistance
			local moving = near and speed >= Visual.WalkMinSpeed and not busy(rig)
			if moving and not walk.IsPlaying then
				walk:Play(Visual.Fade, 1, Visual.Clips.Walk.Speed)
			elseif not moving and walk.IsPlaying then
				walk:Stop(Visual.Fade)
			end
		end
	end
end

-- Code poses (attack, fall): a rotation delta per bone in the model frame, Transform = R^-1 * D * R,
-- blended with the rest pose by weight (the clips are stopped, so rest is where they leave it).
local function applyPose(rig: Rig, bones: { BoneRig }, pose: MonsterMotion.Pose, weight: number)
	for _, bone in bones do
		local delta = pose.r[bone.name] + bone.fix
		local turn = CFrame.fromEulerAnglesYXZ(math.rad(delta.X), math.rad(delta.Y), math.rad(delta.Z))
		local transform = bone.restInverse * turn * bone.rest
		if bone.name == MonsterMotion.HipsBone then
			transform = CFrame.new(bone.restInverse * (pose.hips * rig.height)) * transform
		end
		bone.bone.Transform = if weight >= 1 then transform else CFrame.new():Lerp(transform, weight)
	end
	-- Starting over a clip (an attack cutting the roar, Asta 4.12: a 2.5 stud hip jump): blend in from
	-- the clip pose drawn last frame.
	local from = rig.blendFrom
	if from then
		local k = (os.clock() - rig.blendStart) / Visual.ClipBlendSeconds
		if k >= 1 then
			rig.blendFrom = nil
		else
			k = k * k * (3 - 2 * k)
			for _, bone in bones do
				local old = from[bone.bone]
				if old then
					bone.bone.Transform = old:Lerp(bone.bone.Transform, k)
				end
			end
		end
	end
	rig.posed = true
end

-- Is this clip still moving the bones (playing, or fading out after Stop)?
local function active(track: AnimationTrack?): boolean
	return track ~= nil and (track.IsPlaying or track.WeightCurrent > 0.001)
end

-- A code pose takes over now: blend in from the clip pose drawn last frame, if a clip was drawn.
local function takeOver(rig: Rig, now: number)
	if active(rig.walk) or active(rig.roar) then
		rig.blendFrom = table.clone(rig.drawn)
		rig.blendStart = now
	end
end

local function clearPose(rig: Rig, bones: { BoneRig })
	if rig.posed then
		for _, bone in bones do
			bone.bone.Transform = CFrame.identity
		end
		rig.posed = false
	end
end

local function poseStep()
	local camera = Workspace.CurrentCamera
	local now = os.clock()
	for model, rig in rigs do
		local bones = rig.bones
		if not bones or not model.Parent then
			continue
		end
		-- Follow the state even when far away, so a fall is never missed.
		local health = model:GetAttribute(CombatConfig.HealthAttribute)
		if not rig.deathStart and type(health) == "number" and health <= 0 then
			rig.deathStart = now
			rig.attackStart = nil
			takeOver(rig, now)
			stopClips(rig)
		end
		local windup = model:GetAttribute(CombatConfig.ActionStateAttribute) == "Windup"
		if windup and not rig.wasWindup and not rig.deathStart then
			rig.attackStart = now
			takeOver(rig, now)
			stopClips(rig)
		end
		rig.wasWindup = windup
		local near = camera ~= nil
			and (camera.CFrame.Position - rig.root.Position).Magnitude <= Visual.AnimateMaxDistance
		local deathStart, attackStart = rig.deathStart, rig.attackStart
		if deathStart then
			local slow = model:GetAttribute("DeathSeconds") -- Magna 8: the slow-motion fall
			local u = math.min(
				1,
				(now - deathStart) / (if type(slow) == "number" and slow > 0 then slow else Motion.DeathSeconds)
			)
			applyPose(rig, bones, MonsterMotion.death(u), math.min(1, u * 8))
		elseif attackStart then
			local u = (now - attackStart) / rig.attackSeconds
			if u >= 1 then
				rig.attackStart = nil
				clearPose(rig, bones) -- the clips take over again (update)
			elseif near then
				local edge = Motion.BlendPortion
				local weight = math.min(1, u / edge, (1 - u) / edge)
				applyPose(rig, bones, MonsterMotion.attack(Motion.Attack :: any, u), weight)
			end
		elseif active(rig.walk) or active(rig.roar) then
			-- at any distance (the wake roar plays far away too) and through the fade-out after Stop
			-- (Asta 4.12: IsPlaying turns false while the clip still fades, and the body jumped 20 studs)
			local part = rig.hips and rig.hips.bone:FindFirstAncestorWhichIsA("BasePart")
			if part then
				groundLock(rig, part)
				for _, bone in bones do
					rig.drawn[bone.bone] = bone.bone.Transform
				end
			end
		end
	end
end

function BossAnimator.start()
	CollectionService:GetInstanceAddedSignal(Visual.Tag):Connect(function(instance)
		task.spawn(adopt, instance)
	end)
	CollectionService:GetInstanceRemovedSignal(Visual.Tag):Connect(function(instance)
		if instance:IsA("Model") then
			drop(instance)
		end
	end)
	for _, instance in CollectionService:GetTagged(Visual.Tag) do
		task.spawn(adopt, instance)
	end
	task.spawn(function()
		while true do
			task.wait(Visual.UpdateSeconds)
			update()
		end
	end)
	RunService.PreSimulation:Connect(poseStep)
end

return BossAnimator
