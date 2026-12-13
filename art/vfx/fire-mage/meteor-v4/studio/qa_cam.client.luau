-- test-copy only harness: workspace attributes QACam ("x,y,z,lx,ly,lz,fov") pin the camera; QAClean hides the HUD
-- (copied from the game test place's QA_V5Cam so the daylight baseplate films with the same camera spec)
local RS = game:GetService("RunService")
local pg = game.Players.LocalPlayer:WaitForChild("PlayerGui")
RS:BindToRenderStep("QA_V5Cam", Enum.RenderPriority.Last.Value + 50, function()
	local spec = workspace:GetAttribute("QACam")
	if spec and spec ~= "" then
		local n = string.split(spec, ",")
		local cam = workspace.CurrentCamera
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = CFrame.lookAt(
			Vector3.new(tonumber(n[1]), tonumber(n[2]), tonumber(n[3])),
			Vector3.new(tonumber(n[4]), tonumber(n[5]), tonumber(n[6]))
		)
		cam.FieldOfView = tonumber(n[7]) or 60
	end
	if workspace:GetAttribute("QAClean") then
		for _, g in pg:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled then
				g.Enabled = false
			end
		end
		local ct = workspace:GetAttribute("QAClock")
		if ct then
			game.Lighting.ClockTime = ct
		end
	end
end)
