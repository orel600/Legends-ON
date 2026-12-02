--!strict
-- Wild creature hit feel (client only, cosmetic). Adds to the shared combat feel (flash, damage
-- numbers, hit sounds, telegraphs, charged-hit shake and hit-stop), and only for creatures of the
-- wild camps (attribute Room >= WildConfig.FirstRoomId), so arena fights feel exactly as before:
--   * a small camera nod when YOUR hit lands (a bigger one on the kill)
--   (the death burst, flying coins and kill streaks moved to KillJuice, Magna 7)
-- Driven by the server's CombatEvent "Hit" (target, health, attacker). Numbers in WildConfig.Feel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local CameraNudge = require(script.Parent.CameraNudge)

local Feel = WildConfig.Feel
local localPlayer = Players.LocalPlayer

local WildFeel = {}

local kickUntil = 0
local kickDegrees = 0

local function kick(degrees: number)
	if degrees >= kickDegrees or os.clock() >= kickUntil then
		kickDegrees = degrees
		kickUntil = os.clock() + Feel.KickSeconds
	end
end

local function isWild(model: Instance): boolean
	local room = model:GetAttribute("Room")
	return type(room) == "number" and room >= WildConfig.FirstRoomId
end

function WildFeel.start()
	-- The nod: a short pitch on top of whatever the camera does this frame.
	RunService:BindToRenderStep("WildFeelKick", Enum.RenderPriority.Camera.Value + 2, function()
		local left = kickUntil - os.clock()
		if left <= 0 then
			return
		end
		local camera = workspace.CurrentCamera
		if camera then
			local amount = math.rad(kickDegrees) * (left / Feel.KickSeconds)
			CameraNudge.add(CFrame.Angles(amount, 0, 0)) -- undone next frame (no drift)
		end
	end)

	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if kind ~= "Hit" or type(payload) ~= "table" then
			return
		end
		local target = payload.target
		if typeof(target) ~= "Instance" or not target:IsA("Model") or not isWild(target) then
			return
		end
		local mine = localPlayer.Character ~= nil and payload.attacker == localPlayer.Character
		local dead = type(payload.health) == "number" and payload.health <= 0
		if mine and not payload.lingering then
			kick(if dead then Feel.KillKickDegrees else Feel.KickDegrees)
		end
	end)
end

return WildFeel
