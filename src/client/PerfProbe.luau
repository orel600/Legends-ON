--!strict
-- Real-device performance numbers (Lucky 3). Studio on a PC can't show how the game runs on a
-- phone, so each client measures itself: frames per second (average and the slowest 5% of frames),
-- stutters, memory, and the graphics quality the player's device picked. One small sample per
-- window goes to the server (PerfProbeService), which logs it and keeps the newest in a DataStore.
-- Cost: one Heartbeat that stores a number; the sort runs once a minute. Numbers: PerfConfig.Probe.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local PerfConfig = require(ReplicatedStorage.Shared.Config.PerfConfig)

local Cfg = PerfConfig.Probe

local PerfProbe = {}

local function qualityLevel(): number
	-- 0 = Automatic (Roblox picks), 1-10 = the player's own slider
	local ok, level = pcall(function(): number
		local settings = UserSettings():GetService("UserGameSettings")
		return settings.SavedQualityLevel.Value
	end)
	return if ok and type(level) == "number" then level else -1
end

local function read(fn: () -> number): number
	local ok, value = pcall(fn)
	return if ok and type(value) == "number" then value else -1
end

function PerfProbe.start()
	if not Cfg.Enabled then
		return
	end
	local remote = Net.getEvent("PerfSample")
	local frames: { number } = {}
	local counted = 0 -- seconds of play in this window (pauses left out)
	local hitches = 0
	local warmup = Cfg.FirstAfterSeconds -- the join (loading, world building) is not measured
	local windowLeft = Cfg.WindowSeconds

	local function send()
		local n = #frames
		if n < 30 or counted <= 0 then
			return -- the app was in the background most of the window
		end
		table.sort(frames) -- shortest first
		local slowest = frames[math.max(1, math.floor(n * 0.95))]
		local camera = workspace.CurrentCamera
		local view = if camera then camera.ViewportSize else Vector2.zero
		local sample = {
			fps = n / counted,
			low = 1 / math.max(slowest, 1 / 240),
			hitches = hitches,
			memory = read(function()
				return Stats:GetTotalMemoryUsageMb()
			end),
			parts = read(function()
				return (Stats :: any).PrimitivesCount
			end),
			quality = qualityLevel(),
			touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled,
			width = math.floor(view.X),
			height = math.floor(view.Y),
		}
		if RunService:IsStudio() then
			print(
				string.format(
					"[PerfProbe] client %.0f fps (5%% low %.0f), %d hitches, %.0f MB, %d parts",
					sample.fps,
					sample.low,
					sample.hitches,
					sample.memory,
					sample.parts
				)
			)
		end
		remote:FireServer(sample)
	end

	RunService.Heartbeat:Connect(function(dt: number)
		if warmup > 0 then
			warmup -= dt
			return
		end
		windowLeft -= dt
		if dt <= Cfg.PauseSeconds then
			table.insert(frames, dt)
			counted += dt
			if dt > Cfg.HitchSeconds then
				hitches += 1
			end
		end
		if windowLeft <= 0 then
			send()
			table.clear(frames)
			counted = 0
			hitches = 0
			windowLeft = Cfg.WindowSeconds
		end
	end)
end

return PerfProbe
