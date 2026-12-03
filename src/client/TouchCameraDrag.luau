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
local saved: Enum.DevTouchCameraMovementMode? = nil -- the mode to restore after a drag

-- Asta 3 on #175: on touch the default camera is Follow, which turns the yaw straight back the
-- same frame (only pitch stuck). For the length of a drag the camera is Classic, then whatever it
-- was before comes back, so walking still swings the camera behind the hero as it always did.
function TouchCameraDrag.setDragging(on: boolean)
	local player = Players.LocalPlayer
	if on and saved == nil then
		saved = player.DevTouchCameraMode
		pcall(function()
			player.DevTouchCameraMode = Enum.DevTouchCameraMovementMode.Classic
		end)
	elseif not on and saved ~= nil then
		local restore = saved
		saved = nil
		pcall(function()
			player.DevTouchCameraMode = restore
		end)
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
	RunService:BindToRenderStep("TouchCameraDrag", Enum.RenderPriority.Camera.Value - 2, function()
		local delta = pending
		pending = Vector2.zero
		local camera = workspace.CurrentCamera
		if delta == Vector2.zero or not camera or camera.CameraType ~= Enum.CameraType.Custom then
			return
		end
		local focus = camera.Focus.Position
		local cf = camera.CFrame
		-- drag right = look right, drag up = look up (like the mouse and Roblox's own touch camera)
		local yaw = -delta.X * Drag.RadiansPerPixel
		local current = math.asin(math.clamp(cf.LookVector.Y, -1, 1))
		local limit = math.rad(Drag.MaxPitchDegrees)
		local pitch = math.clamp(current - delta.Y * Drag.RadiansPerPixel, -limit, limit) - current
		local around = CFrame.new(focus)
		cf = around * CFrame.fromAxisAngle(Vector3.yAxis, yaw) * around:Inverse() * cf
		if math.abs(pitch) > 1e-4 then
			cf = around * CFrame.fromAxisAngle(cf.RightVector, pitch) * around:Inverse() * cf
		end
		camera.CFrame = cf
	end)
end

return TouchCameraDrag
