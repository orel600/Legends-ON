--!strict
-- Rim lights on the LOCAL hero, per class (generalised from TankLookConfig.Rims; Benchmark A,
-- docs/art/benchmark-a-warrior.md step 7). SpotLights behind the HumanoidRootPart aimed at the torso,
-- created on this client only (HeroRim.luau): other players and the server never see them.
-- Budget: 2 rims per hero, 1 at low graphics (a rim with LowDrop = true is dropped there).

export type Rim = { Color: Color3, Brightness: number, Side: number, LowDrop: boolean? }
-- Open-world (not in an arena run) values for a class: its rims there + the rig numbers (the shared
-- Back / Up / Range / Angle otherwise).
export type Town = { Rims: { Rim }, Range: number, Angle: number, Back: number, Up: number }

local HeroRimConfig = {
	Enabled = true,
	-- shared placement (studs, relative to the root part)
	Back = 3, -- behind the root part
	Up = 2,
	Side = 1.5, -- to each side (x Rim.Side: 1 = right, -1 = left)
	AimUp = 0.5, -- aim point above the root part's centre
	Range = 12,
	Angle = 70,
	-- saved graphics level 1..LowQuality (or a touch-only device on Automatic): LowDrop rims are dropped
	LowQuality = 3,
	-- the local hero's Class attribute -> its rims (a class not listed has none)
	ByClass = {
		-- Tank look sample (LOOK_SPEC.md): purple right, red left
		Tank = {
			{ Color = Color3.fromHex("8A2BFF"), Brightness = 3, Side = 1 },
			{ Color = Color3.fromHex("FF1A2E"), Brightness = 2, Side = -1, LowDrop = true },
		},
		-- Warrior Benchmark A: cyan #4DE8FF (WarriorFXConfig Edge), stronger right, softer left
		Warrior = {
			{ Color = Color3.fromHex("4DE8FF"), Brightness = 3, Side = 1 },
			{ Color = Color3.fromHex("4DE8FF"), Brightness = 1.6, Side = -1, LowDrop = true },
		},
	} :: { [string]: { Rim } },
	-- classes whose rims are part of the Benchmark look: only while workspace "BenchmarkLook" is on
	-- (BenchmarkLookConfig); off = the old look (the Tank's rims were there before)
	-- (a class joining the benchmark: its rims above + true here, so the old look keeps none)
	-- Per class, outside an arena run (RunView.inRun() false): daylight needs much brighter rims (DANA
	-- Tank AFTER 5d083cb, T3.1: no rim edge showed in town; 8/5 still invisible -> 12/8, the last try:
	-- if still invisible, the value separation passes). In a run: ByClass + the shared numbers.
	Town = {
		Tank = {
			Rims = {
				{ Color = Color3.fromHex("8A2BFF"), Brightness = 12, Side = 1 },
				{ Color = Color3.fromHex("FF1A2E"), Brightness = 8, Side = -1, LowDrop = true },
			},
			Range = 14,
			Angle = 90,
			Back = 2.5,
			Up = 2,
		},
	} :: { [string]: Town },
	BenchmarkOnly = { Warrior = true } :: { [string]: boolean },
}

return HeroRimConfig
