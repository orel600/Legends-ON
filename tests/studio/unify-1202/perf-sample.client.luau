--!nocheck
-- QUINN 2.12.2026. Client perf sampler (execute_luau, "Client"), used for tests/perf-baseline.md.
-- Set the Device Simulator BEFORE Play (Edit: StudioDeviceSimulatorService:SetDeviceAsync).
-- Busiest scene used: /dbg god, /dbg stage start 1, /dbg spawn W1 20, /dbg spawn W3 8 (28 creatures).
-- Note: Studio caps rendering at 60 fps on this PC, so frame time here is a floor, not a phone number.

local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SECONDS = 10

local frames = {}
local frameConn = RunService.RenderStepped:Connect(function(dt)
	table.insert(frames, dt)
end)
local counts, total = {}, 0
local conns = {}
for _, remote in ReplicatedStorage.CoreRemotes:GetChildren() do
	if remote:IsA("RemoteEvent") then
		table.insert(
			conns,
			remote.OnClientEvent:Connect(function()
				counts[remote.Name] = (counts[remote.Name] or 0) + 1
				total += 1
			end)
		)
	end
end
task.wait(SECONDS)
frameConn:Disconnect()
for _, c in conns do
	c:Disconnect()
end

table.sort(frames)
local sum = 0
for _, dt in frames do
	sum += dt
end
local perRemote = {}
for name, n in counts do
	perRemote[name] = n / SECONDS
end
return {
	secondsSinceClientStart = time(),
	frames = #frames,
	avgMs = sum / #frames * 1000,
	p95Ms = frames[math.ceil(#frames * 0.95)] * 1000,
	maxMs = frames[#frames] * 1000,
	remotesInPerSec = total / SECONDS,
	perRemote = perRemote,
	sendKbps = Stats.DataSendKbps,
	memMb = Stats:GetTotalMemoryUsageMb(),
	workspaceInstances = #workspace:GetDescendants(),
	creatures = #workspace.Creatures:GetChildren(),
	viewport = tostring(workspace.CurrentCamera.ViewportSize),
}
