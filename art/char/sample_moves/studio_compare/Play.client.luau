-- The clips play on the client: KeyframeSequences registered with KeyframeSequenceProvider exist only where they
-- were registered, so a server-played local clip shows the bind pose on the client.
local KSP = game:GetService("KeyframeSequenceProvider")
local RS = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
local cam = workspace.CurrentCamera
game:GetService("RunService"):BindToRenderStep("CompareCam", Enum.RenderPriority.Camera.Value + 1, function()
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 5, 15), Vector3.new(0, 2.6, 0))
	cam.FieldOfView = 50
end)
while not workspace:GetAttribute("AS6Ready") do
	task.wait()
end
local tracks = {}
local models = {}
for _, m in workspace:GetChildren() do
	if m:IsA("Model") and m:FindFirstChild("Humanoid") then
		table.insert(models, m)
	end
end
table.sort(models, function(a, b)
	return a:GetPivot().Position.X < b:GetPivot().Position.X
end)
for i, clip in { "Today", "PlanD" } do
	local m = models[i]
	local anim = Instance.new("Animation")
	anim.AnimationId = KSP:RegisterKeyframeSequence(RS:WaitForChild("Clips"):WaitForChild(clip))
	local tr = m.Humanoid:WaitForChild("Animator"):LoadAnimation(anim)
	tr.Priority = Enum.AnimationPriority.Action
	tr.Looped = false
	local lbl = m.HumanoidRootPart:WaitForChild("BillboardGui"):WaitForChild("Hit")
	tr:GetMarkerReachedSignal("Hit"):Connect(function()
		lbl.Visible = true
		task.delay(0.25, function()
			lbl.Visible = false
		end)
	end)
	table.insert(tracks, tr)
end
workspace:GetAttributeChangedSignal("AS6Cycle"):Connect(function()
	for _, tr in tracks do
		tr:Play(0)
	end
end)
