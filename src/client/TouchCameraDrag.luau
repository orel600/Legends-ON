--!strict
-- Nir 3.12: turning the camera with the same finger that holds Attack. Roblox's touch camera skips
-- touches that start on a button, so the Attack button's drag is fed in here and applied to the
-- camera BEFORE the camera scripts run each frame (they build on the current camera.CFrame, so the
-- turn sticks, the same way CameraNudge relies on it). Client only, purely the view.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ControlsConfig = require(ReplicatedStorage.Shared.Config.ControlsConfig)

local Drag = ControlsConfig.Touch.CameraDrag

local TouchCameraDrag = {}

local pending = Vector2.zero -- pixels dragged since the last frame
local started = false
local tracked: Camera? = nil -- the camera switched to Track for the drag in progress

-- Asta 3 on #175: on touch the default camera is Follow, which turns the yaw straight back the
-- same frame (only pitch stuck), and DevTouchCameraMode can't be set from a client. For the length
-- of a drag the camera type is Track (the camera scripts run it as Classic: no swing-back), then
-- Custom again, so walking still swings the camera behind the hero as it always did. Only a camera
-- WE switched, and only while it is still Track, is put back (a cutscene's Scriptable is left alone).
function TouchCameraDrag.setDragging(on: boolean)
	local camera = workspace.CurrentCamera
	if on then
		if not tracked and camera and camera.CameraType == Enum.CameraType.Custom then
			camera.CameraType = Enum.CameraType.Track
			tracked = camera
		end
	elseif tracked then
		local was = tracked
		tracked = nil
		if was.CameraType == Enum.CameraType.Track then
			was.CameraType = Enum.CameraType.Custom
		end
	end
end

function TouchCameraDrag.add(delta: Vector2)
	pending += delta
end

function TouchCameraDrag.start()
	if started then
		return
	end
	started = true
	-- A death or respawn mid-drag must not leave the camera on Track (Spectate, TeleportCamera and
	-- CameraOptions only act on a Custom camera).
	local function watch(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(function()
				TouchCameraDrag.setDragging(false)
			end)
		end
	end
	local player = Players.LocalPlayer
	player.CharacterAdded:Connect(function(character: Model)
		TouchCameraDrag.setDragging(false)
		watch(character)
	end)
	if player.Character then
		task.spawn(watch, player.Character)
	end
	RunService:BindToRenderStep("TouchCameraDrag", Enum.RenderPriority.Camera.Value - 2, function()
		local delta = pending
		pending = Vector2.zero
		local camera = workspace.CurrentCamera
		local kind = if camera then camera.CameraType else nil
		local ours = kind == Enum.CameraType.Custom or kind == Enum.CameraType.Track
		if delta == Vector2.zero or not camera or not ours then
			return
		end
		local focus = camera.Focus.Position
		local cf = camera.CFrame
		-- drag right = look right, drag up = look up (like the mouse and Roblox's own touch camera)
		local yaw = -delta.X * Drag.RadiansPerPixel
		local current = math.asin(math.clamp(cf.LookVector.Y, -1, 1))
		local limit = math.rad(Drag.MaxPitchDegrees)
		local pitch = math.clamp(current - delta.Y * Drag.PitchRadiansPerPixel, -limit, limit) - current
		local around = CFrame.new(focus)
		cf = around * CFrame.fromAxisAngle(Vector3.yAxis, yaw) * around:Inverse() * cf
		if math.abs(pitch) > 1e-4 then
			cf = around * CFrame.fromAxisAngle(cf.RightVector, pitch) * around:Inverse() * cf
		end
		camera.CFrame = cf
	end)
end

return TouchCameraDrag
