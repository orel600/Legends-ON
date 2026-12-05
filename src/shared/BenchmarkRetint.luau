--!strict
-- The benchmark weapon recolour (BenchmarkLookConfig.WeaponRetint), shared by the server (the weapon
-- model, BenchmarkWeapon) and the client (the weapon's own effects, StormrendFX). A colour is first
-- matched exactly (Exact), then by hue: any colour in the purple band with enough saturation becomes
-- Dark (if it is dark) or Light (DANA 12-05: no purple left on the sword, a 4th hue).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bench = require(ReplicatedStorage.Shared.Config.BenchmarkLookConfig)

local BenchmarkRetint = {}

local CLOSE = 2 / 255 -- (exact colours are compared per channel within this)

local function same(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) <= CLOSE and math.abs(a.G - b.G) <= CLOSE and math.abs(a.B - b.B) <= CLOSE
end

-- The recoloured colour for a kit, or nil when it stays (also: always nil with the switch off).
function BenchmarkRetint.map(kit: string, color: Color3): Color3?
	local rules = if Bench.onFor(kit) then Bench.WeaponRetint[kit] else nil
	if not rules then
		return nil
	end
	for _, rule in rules.Exact do
		if same(color, rule.From) then
			return rule.To
		end
	end
	local band = rules.Band
	local h, s, v = color:ToHSV()
	if h >= band.HueMin and h <= band.HueMax and s >= band.SatMin then
		return if v < band.DarkBelow then band.Dark else band.Light
	end
	return nil
end

-- The colour as it should show now (the original when nothing maps).
function BenchmarkRetint.color(kit: string, color: Color3): Color3
	return BenchmarkRetint.map(kit, color) or color
end

-- A ColorSequence with every mapped keypoint recoloured, or nil when none maps.
function BenchmarkRetint.sequence(kit: string, sequence: ColorSequence): ColorSequence?
	local changed = false
	local points = {}
	for _, point in sequence.Keypoints do
		local to = BenchmarkRetint.map(kit, point.Value)
		changed = changed or to ~= nil
		table.insert(points, ColorSequenceKeypoint.new(point.Time, to or point.Value))
	end
	return if changed then ColorSequence.new(points) else nil
end

return BenchmarkRetint
