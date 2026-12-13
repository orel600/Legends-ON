-- probe (no filming): how long Eclipse.inkFrames' EclipseInk lives, and the frame times around it, for cue V and cue B
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local kit = RS.CrimsonKit
local L = game.Lighting
local res = {}
local function one(move)
	local added, removed, dts = nil, nil, {}
	local c1 = L.ChildAdded:Connect(function(c) if c.Name == "EclipseInk" then added = os.clock() end end)
	local c2 = L.ChildRemoved:Connect(function(c) if c.Name == "EclipseInk" then removed = os.clock() end end)
	local c3 = RunService.RenderStepped:Connect(function(dt) if added and not removed then table.insert(dts, math.floor(dt * 10000) / 10) end end)
	kit:SetAttribute("Loop", false)
	kit:SetAttribute("Cue", move .. ":" .. tostring(os.clock()))
	task.wait(7)
	c1:Disconnect() c2:Disconnect() c3:Disconnect()
	table.insert(res, ("%s ink %.1f ms, %d renders, max dt %.1f ms"):format(move, ((removed or 0) - (added or 0)) * 1000, #dts,
		(function() local m = 0 for _, d in dts do m = math.max(m, d) end return m end)()))
end
for _ = 1, 3 do one("V") one("B") end
return table.concat(res, " | ")
