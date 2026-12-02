--!strict
-- Real-device performance numbers (Lucky 3), server side. Each client sends one sample a minute
-- (client PerfProbe). The server checks it, prints one [PerfProbe] line, and keeps the newest
-- samples (PerfConfig.Probe.Keep) in a DataStore, so the cloud smoke test can print them in the
-- save-test-place log ("PHONE" lines). No player names or ids are stored. Studio: print only.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PerfConfig = require(ReplicatedStorage.Shared.Config.PerfConfig)
local Remotes = require(script.Parent.Remotes)

local Cfg = PerfConfig.Probe

local PerfProbeService = {}

export type Sample = {
	t: number, -- os.time()
	v: number, -- place version
	z: string, -- zone
	f: number, -- average fps
	l: number, -- 5% low fps
	h: number, -- hitches in the window
	m: number, -- client memory MB
	p: number, -- parts the client renders
	q: number, -- quality level (0 = automatic)
	d: string, -- "phone" / "tablet" / "pc"
	w: number, -- screen width
	n: number, -- players in the server
}

local pending: { Sample } = {}

local function num(value: any, low: number, high: number): number?
	if type(value) ~= "number" or value ~= value then
		return nil
	end
	return math.clamp(value, low, high)
end

local function validSample(sample: any): boolean
	if type(sample) ~= "table" then
		return false
	end
	for _, key in { "fps", "low", "hitches", "memory", "parts", "quality", "width", "height" } do
		if type(sample[key]) ~= "number" or sample[key] ~= sample[key] then
			return false
		end
	end
	return type(sample.touch) == "boolean"
end

local function round(x: number, places: number): number
	local m = 10 ^ places
	return math.floor(x * m + 0.5) / m
end

local function device(touch: boolean, width: number, height: number): string
	if not touch then
		return "pc"
	end
	-- the short side of the screen in points: phones stay under ~500, tablets are bigger
	return if math.min(width, height) < 500 then "phone" else "tablet"
end

local function onSample(player: Player, sample: any)
	local width = num(sample.width, 0, 10000) :: number
	local height = num(sample.height, 0, 10000) :: number
	local zone = player:GetAttribute("Zone")
	local record: Sample = {
		t = os.time(),
		v = game.PlaceVersion,
		z = if type(zone) == "string" then string.sub(zone, 1, 24) else "?",
		f = round(num(sample.fps, 0, 1000) :: number, 1),
		l = round(num(sample.low, 0, 1000) :: number, 1),
		h = math.floor(num(sample.hitches, 0, 100000) :: number),
		m = math.floor(num(sample.memory, -1, 100000) :: number),
		p = math.floor(num(sample.parts, -1, 10000000) :: number),
		q = math.floor(num(sample.quality, -1, 21) :: number),
		d = device(sample.touch, width, height),
		w = math.floor(width),
		n = #Players:GetPlayers(),
	}
	print(
		`[PerfProbe] {record.d} {record.w}px q{record.q} | {record.f} fps (5% low {record.l}), {record.h} hitches, {record.m} MB, {record.p} parts | {record.z}`
	)
	if not RunService:IsStudio() then
		table.insert(pending, record)
	end
end

local function flush()
	if #pending == 0 then
		return
	end
	local batch = pending
	pending = {}
	local ok, err = pcall(function()
		local store = DataStoreService:GetDataStore(Cfg.StoreName)
		store:UpdateAsync(Cfg.Key, function(old: any): any
			local list = if type(old) == "table" then old else {}
			for _, record in batch do
				table.insert(list, record)
			end
			while #list > Cfg.Keep do
				table.remove(list, 1)
			end
			return list
		end)
	end)
	if not ok then
		warn(`[PerfProbe] could not save {#batch} samples: {err}`)
	end
end

function PerfProbeService.start()
	if not Cfg.Enabled then
		return
	end
	Remotes.onEvent("PerfSample", validSample, onSample)
	task.spawn(function()
		while true do
			task.wait(Cfg.FlushSeconds)
			flush()
		end
	end)
	game:BindToClose(flush)
end

return PerfProbeService
