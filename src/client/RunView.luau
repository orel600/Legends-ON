--!strict
-- The arena run as THIS player sees it (audit 2.12 #1/#2). A run only concerns the players who
-- went in from the pad (player attribute InRun, set by WaveDirector); everyone else keeps playing
-- the open world, so for them the stage state reads "Idle".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunView = {}

local player = Players.LocalPlayer

function RunView.inRun(): boolean
	local state = ReplicatedStorage:GetAttribute("Stage_State")
	return state ~= nil and state ~= "Idle" and player:GetAttribute("InRun") == true
end

-- Stage_State while this player takes part in the run, "Idle" otherwise.
function RunView.state(): any
	if player:GetAttribute("InRun") ~= true then
		return "Idle"
	end
	return ReplicatedStorage:GetAttribute("Stage_State")
end

-- Calls `callback` whenever RunView.state() may have changed.
function RunView.onChanged(callback: () -> ())
	ReplicatedStorage:GetAttributeChangedSignal("Stage_State"):Connect(callback)
	player:GetAttributeChangedSignal("InRun"):Connect(callback)
end

return RunView
