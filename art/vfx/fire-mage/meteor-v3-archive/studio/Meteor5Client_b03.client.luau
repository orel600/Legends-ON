-- Meteor5Client (test place only): the film cue "M:<clock>" on ReplicatedStorage.CrimsonKit plays the Mage's
-- summon (FM5_Meteors, rig-animator) on workspace.MageRig and drops one meteor on the training dummy on the clip's
-- Hit (the summon, 0.42 s); "b:<clock>" the barrage (lower case: the kit client owns an upper-case "B").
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
		-- the presentation (cutscene-designer scene, kind "move"): stage on the ground under the Mage, -Z at the target
		local CS = game:GetService("ReplicatedStorage"):FindFirstChild("Cutscene")
		if CS then
			local root = workspace.MageRig:GetPivot().Position
			local base = Vector3.new(root.X, target.Y - (target.Y - root.Y), root.Z) - Vector3.new(0, 2.86, 0)
			local aim = Vector3.new(target.X, base.Y, target.Z)
			task.spawn(function()
				require(CS).play("meteor_cast", { stage = CFrame.lookAt(base, aim), actors = {} })
			end)
		end
		local crystal = workspace.MageRig:FindFirstChild("VFX_CrystalCore", true)
		task.delay(0.42, function()
			if crystal then
				M.summon(crystal, target + Vector3.new(72, 58, -26), 0.26)
			end
		end)
		task.delay(0.68, M.one, target, { size = 12 })
	elseif move == "b" and M.barrage then
		play("FM5_Meteors")
		local rootP = workspace.MageRig:GetPivot().Position
		local base = rootP - Vector3.new(0, 2.86, 0)
		local stage = CFrame.lookAt(base, Vector3.new(target.X, base.Y, target.Z))
		local dist = (Vector3.new(target.X, base.Y, target.Z) - base).Magnitude
		local CS = ReplicatedStorage:FindFirstChild("Cutscene")
		if CS then
			task.spawn(function()
				require(CS).play("meteor_barrage", { stage = stage, actors = {} })
			end)
		end
		local crystal = workspace.MageRig:FindFirstChild("VFX_CrystalCore", true)
		task.delay(0.42, function()
			if crystal then
				M.summon(crystal, target + Vector3.new(72, 58, -26), 0.26)
			end
		end)
		M.barrage(stage, dist, function(spot, size, final)
			-- enemy reaction (test dummy): thrown back and tilted away from the blast, then it rights itself;
			-- the real game applies damage on the server on this same impact time
			if dummy == nil then
				return
			end
			local p0 = dummy:GetPivot()
			local away = (p0.Position - spot) * Vector3.new(1, 0, 1)
			local d = away.Magnitude
			local reach = size * (if final then 2.2 else 1.4)
			if d > reach then
				return
			end
			local push = (if d > 0.01 then away.Unit else Vector3.zAxis) * (if final then 2.2 else 0.8)
			local axis = Vector3.yAxis:Cross(push.Unit)
			local tilt = math.rad(if final then 28 else 12)
			task.spawn(function()
				local t0 = os.clock()
				while true do
					local x = (os.clock() - t0) / (if final then 0.9 else 0.45)
					if x >= 1 then
						break
					end
					local hit = math.min(x / 0.15, 1)
					local back = if x > 0.4 then (x - 0.4) / 0.6 else 0
					local w = (1 - (1 - hit) ^ 3) * (1 - back * back * (3 - 2 * back))
					dummy:PivotTo(CFrame.new(push * w + Vector3.new(0, (if final then 0.8 else 0.3) * math.sin(hit * math.pi) * (1 - back), 0)) * p0 * CFrame.fromAxisAngle(p0:VectorToObjectSpace(axis), tilt * w))
					task.wait()
				end
				dummy:PivotTo(p0)
			end)
		end)
	end
end)
