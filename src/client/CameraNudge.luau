--!strict
-- One place that adds short camera effects (hit kicks, shakes) WITHOUT drifting the camera.
-- Roblox's camera scripts build each frame from the current camera.CFrame, so an offset written on
-- top (camera.CFrame *= offset) is kept and piles up: one-sided kicks pitched the camera up a little
-- on every hit until it ended under the ground (Asta 3, 2.12: +52 deg after one camp fight).
-- Here every frame's offset is taken back off BEFORE the camera scripts run, then applied again after.
-- Callers: CameraNudge.add(offset) during RenderStepped / their own render step, every frame they want it.

local RunService = game:GetService("RunService")

local CameraNudge = {}

local pending = CFrame.identity -- this frame's offsets, collected
local applied: CFrame? = nil -- what was added to the camera last frame
local started = false

function CameraNudge.add(offset: CFrame)
	pending *= offset
end

function CameraNudge.start()
	if started then
		return
	end
	started = true
	-- Before the camera scripts: undo last frame's offset so they start from the real camera.
	RunService:BindToRenderStep("CameraNudgeUndo", Enum.RenderPriority.Camera.Value - 1, function()
		local camera = workspace.CurrentCamera
		if applied and camera then
			camera.CFrame *= applied:Inverse()
		end
		applied = nil
	end)
	-- After the camera scripts (and after every nudge source): apply this frame's offsets once.
	RunService:BindToRenderStep("CameraNudgeApply", Enum.RenderPriority.Camera.Value + 10, function()
		local camera = workspace.CurrentCamera
		local offset = pending
		pending = CFrame.identity
		if camera and offset ~= CFrame.identity then
			camera.CFrame *= offset
			applied = offset
		end
	end)
end

return CameraNudge
