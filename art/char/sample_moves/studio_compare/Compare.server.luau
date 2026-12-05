-- ARI 4.12: Studio side-by-side for Orel (real 3D R15, never stick figures). Two plain R15 heroes; the client
-- (Play.client.luau) plays ReplicatedStorage.Clips.Today on the left and .PlanD on the right, restarted together
-- every 4.6 s (the server only bumps workspace.AS6Cycle). Build: rojo build compare.project.json -o compare.rbxl,
-- open it in its own Studio window (never in QUINN's), Play, then record the Client with Studio video_capture.
local Players = game:GetService("Players")
Players.CharacterAutoLoads = false
-- Orel's own avatar (the game's heroes are the players' avatars); the default R15 if it can't load
local okDesc, avatar = pcall(function()
	return Players:GetHumanoidDescriptionFromUserId(11982446898)
end)
local function rig(x, label, color)
	local m = Players:CreateHumanoidModelFromDescription(if okDesc then avatar:Clone() else Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	m.Name = label
	local hum = m:FindFirstChildOfClass("Humanoid")
	m:PivotTo(CFrame.new(x, hum.HipHeight + m.HumanoidRootPart.Size.Y / 2, 0) * CFrame.Angles(0, math.rad(150), 0))
	m.HumanoidRootPart.Anchored = true
	if not okDesc then
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
				p.Color = (p.Name:find("Torso") and color) or Color3.fromRGB(234, 184, 146)
			end
		end
	end
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(5, 0, 1.6, 0)
	bb.StudsOffset = Vector3.new(0, 4.4, 0)
	bb.Parent = m.HumanoidRootPart
	local t = Instance.new("TextLabel")
	t.Name = "Title"
	t.Size = UDim2.new(1, 0, 0.5, 0)
	t.BackgroundTransparency = 1
	t.TextScaled = true
	t.Font = Enum.Font.GothamBold
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.3
	t.Text = label
	t.Parent = bb
	local h = t:Clone()
	h.Name = "Hit"
	h.Position = UDim2.new(0, 0, 0.5, 0)
	h.Font = Enum.Font.GothamBlack
	h.TextColor3 = Color3.fromRGB(255, 40, 40)
	h.TextStrokeTransparency = 0
	h.Text = "HIT"
	h.Visible = false
	h.Parent = bb
	m.Humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	m.Parent = workspace
	return m
end
rig(-3.5, workspace:GetAttribute("LeftLabel") or "Today: hit 0.75 s", Color3.fromRGB(150, 30, 40))
rig(3.5, workspace:GetAttribute("RightLabel") or "Plan d: hit 0.15 s", Color3.fromRGB(150, 30, 40))
workspace:SetAttribute("AS6Ready", true)
task.wait(2)
while true do
	workspace:SetAttribute("AS6Cycle", (workspace:GetAttribute("AS6Cycle") or 0) + 1)
	task.wait(4.6)
end
