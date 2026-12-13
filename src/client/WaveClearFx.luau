--!strict
-- Arena wave cleared: plays the library's WaveClear effect (src/shared/VFXLibrary/UI/WaveClear.luau) at your
-- own hero's feet when the server announces StageEvent "WaveCleared" (sent only to the run's players).
-- Client only, cosmetic, never sends anything. Numbers: VFXLibraryConfig.WaveClear.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cfg = require(ReplicatedStorage.Shared.Config.VFXLibraryConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local VfxLibrary = require(script.Parent.VFX.Library.VfxLibrary)

local WaveClearFx = {}

local function feet(): Vector3?
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return root.Position - Vector3.yAxis * (root.Size.Y / 2 + humanoid.HipHeight)
end

function WaveClearFx.play()
	local at = feet()
	if at then
		local c = Cfg.WaveClear
		VfxLibrary.Play(c.Effect, at, { Color = c.Palette, Scale = c.Scale })
	end
end

function WaveClearFx.start()
	Net.getEvent("StageEvent").OnClientEvent:Connect(function(kind: any)
		if kind == "WaveCleared" then
			task.delay(Cfg.WaveClear.Delay, WaveClearFx.play)
		end
	end)
end

return WaveClearFx
