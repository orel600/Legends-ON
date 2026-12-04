--!strict
-- After a teleport (arena start, the next room, a waystone), swing the camera behind your hero so you
-- look where the hero faces, not back at its face (playtest 3.12). Keeps the zoom; first person and
-- scripted cameras are left alone. Numbers: CameraConfig.TeleportSnap.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)

local Cfg = CameraConfig.TeleportSnap

local TeleportCamera = {}

function TeleportCamera.start()
	local player = Players.LocalPlayer
	local lastRoot: BasePart? = nil
	local lastPosition: Vector3? = nil
	RunService:BindToRenderStep("TeleportCamera", Enum.RenderPriority.Camera.Value + 1, function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local camera = workspace.CurrentCamera
		if not (root and root:IsA("BasePart") and camera) then
			lastRoot, lastPosition = nil, nil
			return
		end
		local position = root.Position
		local jumped = root == lastRoot and lastPosition ~= nil and (position - lastPosition).Magnitude > Cfg.Distance
		lastRoot, lastPosition = root, position
		-- Track = a phone camera drag in progress (TouchCameraDrag): still the player's own camera
		local kind = camera.CameraType
		if not jumped or (kind ~= Enum.CameraType.Custom and kind ~= Enum.CameraType.Track) then
			return
		end
		local zoom = (camera.CFrame.Position - camera.Focus.Position).Magnitude
		if zoom < 1 then -- first person: the camera already looks where the hero does
			return
		end
		local flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if flat.Magnitude < 0.01 then
			return
		end
		local pitch = math.rad(Cfg.PitchDegrees)
		local back = -flat.Unit * math.cos(pitch) + Vector3.yAxis * math.sin(pitch)
		local focus = camera.Focus.Position
		camera.CFrame = CFrame.lookAt(focus + back * zoom, focus)
	end)
end

return TeleportCamera
