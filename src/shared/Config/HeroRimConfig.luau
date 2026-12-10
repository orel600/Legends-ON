--!strict
-- Rim lights on the LOCAL hero, per class (generalised from TankLookConfig.Rims; Benchmark A,
-- docs/art/benchmark-a-warrior.md step 7). SpotLights behind the HumanoidRootPart aimed at the torso,
-- created on this client only (HeroRim.luau): other players and the server never see them.
-- Budget: 2 rims per hero, 1 at low graphics (a rim with LowDrop = true is dropped there).

export type Rim = { Color: Color3, Brightness: number, Side: number, LowDrop: boolean? }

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
		-- correction pass v4 (12-10): 3 / 1.6 washed the new steel armour cyan; lowered so the metal reads as steel
		-- v5 redesign (12-10): rims 1.3 / 0.7 -> 0.35 / 0.2 so the forged steel and the face read without cyan wash
		Warrior = {
			{ Color = Color3.fromHex("4DE8FF"), Brightness = 0.35, Side = 1 },
			{ Color = Color3.fromHex("4DE8FF"), Brightness = 0.2, Side = -1, LowDrop = true },
		},
	} :: { [string]: { Rim } },
	-- classes whose rims are part of the Benchmark look: only while workspace "BenchmarkLook" is on
	-- (BenchmarkLookConfig); off = the old look (the Tank's rims were there before)
	BenchmarkOnly = { Warrior = true } :: { [string]: boolean },
}

return HeroRimConfig
