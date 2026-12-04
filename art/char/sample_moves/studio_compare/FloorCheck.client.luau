-- Plays every clip in ReplicatedStorage.Clips once on the Hero and measures the feet against the floor (Y = 0):
-- per clip, the lowest foot bottom per frame (0 = standing on the floor, > 0 = in the air, < 0 = sunk).
-- "float" = frames where BOTH feet are more than 0.15 above the floor while the clip's LowerTorso is not lifted
-- (lifted = the sample's own jumps / hover / climbs, which are meant to be in the air). Results go to
-- workspace attribute FloorReport (one line per clip).
local KSP = game:GetService("KeyframeSequenceProvider")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local cam = workspace.CurrentCamera
RunService:BindToRenderStep("CheckCam", Enum.RenderPriority.Camera.Value + 1, function()
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 4, 12), Vector3.new(0, 2.5, 0))
end)
while not workspace:GetAttribute("AS6Ready") do
	task.wait()
end
local hero = workspace:WaitForChild("Hero")
local animator = hero:WaitForChild("Humanoid"):WaitForChild("Animator")
local feet = { hero:WaitForChild("LeftFoot"), hero:WaitForChild("RightFoot") }
local lower = hero:WaitForChild("LowerTorso")
local restLower = lower.Position.Y
local lines = {}
local clips = RS:WaitForChild("Clips"):GetChildren()
table.sort(clips, function(a, b)
	return a.Name < b.Name
end)
for _, kfs in clips do
	local anim = Instance.new("Animation")
	anim.AnimationId = KSP:RegisterKeyframeSequence(kfs)
	local tr = animator:LoadAnimation(anim)
	tr.Priority = Enum.AnimationPriority.Action
	tr.Looped = false
	tr:Play(0)
	local n, floatN, minLow, maxGround = 0, 0, math.huge, 0
	local t0 = os.clock()
	while tr.IsPlaying and os.clock() - t0 < 8 do
		RunService.RenderStepped:Wait()
		local low = math.huge
		for _, f in feet do
			low = math.min(low, f.Position.Y - f.Size.Y / 2)
		end
		local lifted = lower.Position.Y - restLower > 0.35
		n += 1
		minLow = math.min(minLow, low)
		if not lifted then
			maxGround = math.max(maxGround, low)
			if low > 0.15 then
				floatN += 1
			end
		end
	end
	tr:Stop(0)
	table.insert(lines, string.format("%s frames %d float %d (%.0f%%) worst grounded gap %.2f lowest %.2f", kfs.Name, n,
		floatN, 100 * floatN / math.max(1, n), maxGround, minLow))
	task.wait(0.3)
end
workspace:SetAttribute("FloorReport", table.concat(lines, "\n"))
