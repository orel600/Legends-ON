-- Meteor5Client (test place only): the film cue "M:<clock>" on ReplicatedStorage.CrimsonKit plays the Mage's
-- summon (FM5_Meteors, rig-animator) on workspace.MageRig and drops one meteor on the training dummy on the clip's
-- Hit (the summon, 0.42 s); "B:<clock>" the barrage (when built).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KSP = game:GetService("KeyframeSequenceProvider")
local kit = ReplicatedStorage:WaitForChild("CrimsonKit")
local M = require(ReplicatedStorage:WaitForChild("Meteor5"))
task.spawn(M.prepare)
local tracks = {}
local function play(name: string)
	local rig = workspace:FindFirstChild("MageRig")
	local ks = ReplicatedStorage.RigAnimations.MageRig:FindFirstChild(name)
	if rig == nil or ks == nil then
		return nil
	end
	local ac = rig:FindFirstChildOfClass("AnimationController")
	local animator = ac:FindFirstChildOfClass("Animator") or Instance.new("Animator", ac)
	if tracks[name] == nil then
		local a = Instance.new("Animation")
		a.AnimationId = KSP:RegisterKeyframeSequence(ks)
		tracks[name] = animator:LoadAnimation(a)
		tracks[name].Priority = Enum.AnimationPriority.Action4
	end
	tracks[name]:Play(0.15)
	return tracks[name]
end
kit:GetAttributeChangedSignal("Cue"):Connect(function()
	local cue = kit:GetAttribute("Cue")
	local move = if typeof(cue) == "string" then string.match(cue, "^(%a)") else nil
	local dummy = workspace:FindFirstChild("TrainingDummy")
	local target = if dummy then dummy:GetPivot().Position + Vector3.new(0, 0, -3) else Vector3.new(0, 0, -15)
	if move == "M" then
		play("FM5_Meteors")
		M.sky(4.4)
		local crystal = workspace.MageRig:FindFirstChild("VFX_CrystalCore", true)
		task.delay(0.42, function()
			if crystal then
				M.summon(crystal, target + Vector3.new(72, 58, -26), 0.26)
			end
		end)
		task.delay(0.68, M.one, target, { size = 12 })
	elseif move == "B" and M.barrage then
		play("FM5_Meteors")
		M.barrage(target)
	end
end)
