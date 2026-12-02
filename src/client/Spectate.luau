--!strict
-- While a stage run is on and you have no living character (no respawn until the next wave), the
-- camera follows a living teammate. Only changes CameraSubject on the normal Custom camera.

local Players = game:GetService("Players")

local RunView = require(script.Parent.RunView)

local CHECK_SECONDS = 0.5

local localPlayer = Players.LocalPlayer

local Spectate = {}

local function livingHumanoid(player: Player): Humanoid?
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end

function Spectate.start()
	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			local camera = workspace.CurrentCamera
			local state = RunView.state()
			if camera and camera.CameraType == Enum.CameraType.Custom and state ~= nil and state ~= "Idle" then
				if not livingHumanoid(localPlayer) then
					local current = camera.CameraSubject
					local currentHumanoid = if current and current:IsA("Humanoid") then current else nil
					if
						not currentHumanoid
						or currentHumanoid.Health <= 0
						or currentHumanoid.Parent == localPlayer.Character
					then
						for _, other in Players:GetPlayers() do
							-- only a teammate in the same run (never someone out in town)
							local humanoid = if other ~= localPlayer and other:GetAttribute("InRun") == true
								then livingHumanoid(other)
								else nil
							if humanoid then
								camera.CameraSubject = humanoid
								break
							end
						end
					end
				end
			end
		end
	end)
end

return Spectate
