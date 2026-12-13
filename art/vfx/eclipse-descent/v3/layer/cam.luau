-- cam.luau (ours): a fixed film camera like film.luau's (same caster/dummy framing rule), for views the skill has no
-- preset for. Run after `film.py camera <any>` (which hides the GUI and moves the player out of shot).
-- __VIEW__ = gameplay (Legends ON's camera: behind the caster, zoom 20, FOV 70) | rear | elevated
local VIEW = "__VIEW__"
local RunService = game:GetService("RunService")
local camera = workspace.CurrentCamera
pcall(function() RunService:UnbindFromRenderStep("CrimsonFilm") end)
local d = workspace:WaitForChild("TrainingDummy"):GetPivot().Position
local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
local c = Vector3.new(if spawn then spawn.Position.X else 0, d.Y, (if spawn then spawn.Position.Z else 0) - 16)
local fwd = (d - c).Unit
local right = fwd:Cross(Vector3.yAxis).Unit
local up = Vector3.yAxis
local views = {
	gameplay = { pos = c - fwd * 19 + right * 1.5 + up * 8, look = c + fwd * 12 + up * 5, fov = 70 },
	rear = { pos = c - fwd * 30 - right * 6 + up * 6, look = c:Lerp(d, 0.6) + up * 9, fov = 60 },
	elevated = { pos = c:Lerp(d, 0.5) + right * 30 - fwd * 20 + up * 40, look = c:Lerp(d, 0.55) + up * 4, fov = 55 },
}
local v = views[VIEW]
camera.CameraType = Enum.CameraType.Scriptable
local cf = CFrame.lookAt(v.pos, v.look)
RunService:BindToRenderStep("CrimsonFilm", Enum.RenderPriority.Camera.Value - 1, function()
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = cf
	camera.FieldOfView = v.fov
end)
return "cam " .. VIEW
