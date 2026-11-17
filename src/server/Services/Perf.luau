--!strict
-- Opt-in server profiler (Studio debug): os.clock timing of the hot paths, printed every
-- CombatConfig.Debug.Perf.ReportSeconds. Off by default: when off, start() returns 0 and stop()
-- returns at once (no allocation). Turn on with `/dbg perf on`, off with `/dbg perf off`.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)

type Stat = { total: number, max: number, count: number }

local Perf = {}

local enabled = false
local stats: { [string]: Stat } = {}
local gauges: { [string]: () -> number } = {}
local windowStart = os.clock()
local reporting = false

function Perf.isEnabled(): boolean
	return enabled
end

function Perf.start(): number
	return if enabled then os.clock() else 0
end

function Perf.stop(label: string, started: number)
	if not enabled then
		return
	end
	local spent = os.clock() - started
	local stat = stats[label]
	if not stat then
		stat = { total = 0, max = 0, count = 0 }
		stats[label] = stat
	end
	stat.total += spent
	stat.count += 1
	if spent > stat.max then
		stat.max = spent
	end
end

-- A number printed with each report (e.g. live creatures, shots in flight).
function Perf.gauge(label: string, read: () -> number)
	gauges[label] = read
end

local function report()
	local window = os.clock() - windowStart
	if window <= 0 then
		return
	end
	local names = {}
	for name in stats do
		table.insert(names, name)
	end
	table.sort(names)
	local gaugeText = {}
	for name, read in gauges do
		local ok, value = pcall(read)
		table.insert(gaugeText, `{name}={if ok then value else "?"}`)
	end
	table.sort(gaugeText)
	print(`[Perf] {string.format("%.1f", window)} s window | {table.concat(gaugeText, " ")}`)
	for _, name in names do
		local stat = stats[name]
		-- ms/s = milliseconds of server time spent per second (16.7 = one whole 60 Hz frame budget).
		print(
			string.format(
				"[Perf]   %-14s %7.2f ms/s  calls/s %7.1f  avg %.3f ms  max %.3f ms",
				name,
				stat.total * 1000 / window,
				stat.count / window,
				stat.total * 1000 / stat.count,
				stat.max * 1000
			)
		)
	end
	table.clear(stats)
	windowStart = os.clock()
end

function Perf.setEnabled(on: boolean)
	enabled = on
	table.clear(stats)
	windowStart = os.clock()
	if on and not reporting then
		reporting = true
		task.spawn(function()
			while enabled do
				task.wait(CombatConfig.Debug.Perf.ReportSeconds)
				if enabled then
					report()
				end
			end
			reporting = false
		end)
	end
end

return Perf
