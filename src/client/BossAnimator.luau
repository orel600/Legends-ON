--!strict
-- Plays the wild boss's own clips on its real model (server: WildEliteService gives the boss the
-- model WildEliteConfig.Boss.Visual.Template and the tag Visual.Tag). Cosmetic and client only: the
-- hit box, the moves and the timing all stay the server's. No model, no clips or too far = nothing.
--   * Walk: looped while the boss's body moves faster than Visual.WalkMinSpeed.
--   * Roar: once when it wakes and each time the server bumps the model attribute Visual.RoarAttribute.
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

local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local WildEliteConfig = require(ReplicatedStorage.Shared.Config.WildEliteConfig)

local Visual = WildEliteConfig.Boss.Visual

type Rig = {
	model: Model,
	root: BasePart,
	walk: AnimationTrack?,
	roar: AnimationTrack?,
	connection: RBXScriptConnection?,
	lateController: RBXScriptConnection?,
}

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

local function playRoar(rig: Rig)
	local roar = rig.roar
	if roar then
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
	local rig: Rig = {
		model = model,
		root = root :: BasePart,
		walk = loadTrack(animator, Visual.Clips.Walk.Name, part.Name, true),
		roar = loadTrack(animator, Visual.Clips.Roar.Name, part.Name, false),
		connection = nil,
		lateController = nil,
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
			local moving = near and speed >= Visual.WalkMinSpeed
			if moving and not walk.IsPlaying then
				walk:Play(Visual.Fade, 1, Visual.Clips.Walk.Speed)
			elseif not moving and walk.IsPlaying then
				walk:Stop(Visual.Fade)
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
end

return BossAnimator
