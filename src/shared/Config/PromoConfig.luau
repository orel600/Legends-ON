--!strict
-- Promo cinematic (CreativeClaw video, 28.11): a Meshy character walks into town, runs up the market
-- street and dances at the fountain while a scripted camera films it. Studio only, and only when a
-- Model named HeroName is in Workspace. Normal play never sees any of this.
-- Times are seconds from the start of the take. Positions are town coordinates (see TownConfig).

local V = Vector3.new

local PromoConfig = {
	HeroName = "PromoHero", -- the imported model's name (the GLB file is named PromoHero.glb)
	HeroHeight = 5.6, -- studs, about a Roblox character
	YawOffset = 180, -- degrees; the Meshy model faces -Z after import (checked in Studio 29.11)
	ClockTime = 16.8, -- golden hour, held for the whole take (TownClock too)
	ShoulderShare = 0.45, -- part of each upper-arm turn moved to the shoulder (fixes the armpit pinch)
	StartDelay = 4, -- seconds after Play before the take starts (time to start the screen recording)
	LoopGap = 3, -- seconds of black between takes; the take repeats so a retake needs no restart

	-- Smooth filming on any PC (30.11): the take plays slower than real time, and every frame shows its
	-- exact take time as a black/white code strip at the bottom of the screen. The editor reads the code
	-- and rebuilds a perfect 60 fps video, so dropped or uneven frames in the screen recording don't
	-- matter. 1 = normal speed, no strip. Particles and NPC animations are slowed by the same amount.
	TimeScale = 0.125,
	StampCells = 26, -- code strip: white guard, 24 bits (take time in ms), black guard
	StampHeight = 12, -- pixels

	-- Clip names are matched (lower case, "contains") against the imported KeyframeSequences.
	Clips = { Walk = "walk", Run = "run", Dance = "danc" }, -- Dance = Gangnam_Groove FBX, imported as PromoHero_Dance,

	-- The hero's path: each leg moves from A to B with one clip. Speed comes from the times.
	Legs = {
		{ T0 = 0, T1 = 9, A = V(0, 0, -196), B = V(0, 0, -158), Clip = "Walk", ClipSpeed = 1 },
		{ T0 = 9, T1 = 15, A = V(0, 0, -158), B = V(0, 0, -90), Clip = "Run", ClipSpeed = 1 },
		{ T0 = 15, T1 = 17.5, A = V(0, 0, -90), B = V(0, 0, -64), Clip = "Walk", ClipSpeed = 1 },
		{ T0 = 17.5, T1 = 26, A = V(0, 0, -64), B = V(0, 0, -64), Clip = "Dance", ClipSpeed = 1, FaceYaw = 180 },
	},

	-- Camera shots. Facing space: +Z is the way the hero faces, +X is the hero's left.
	-- "Fixed": camera at Pos (town space) looking at the hero + Look (facing space).
	-- "Follow": camera at hero + Offset (facing space), looking at hero + Look.
	-- "Orbit": camera circles the hero at Radius/Height, from AngleA to AngleB degrees (town yaw:
	-- 0 = north of the hero, 180 = south), looking at hero + Look.
	Shots = {
		-- 1. reveal: low behind-right, the hero walks toward the big gate
		{ T0 = 0, T1 = 4.5, Kind = "Fixed", Pos = V(7, 2.2, -205), Look = V(0, 4.5, 0), Fov = 55 },
		-- 2. face: camera backs up in front of him as he crosses the bridge and the gate
		{ T0 = 4.5, T1 = 9, Kind = "Follow", Offset = V(1.6, 3.4, 8.5), Look = V(0, 3.1, 0), Fov = 48 },
		-- 3. run: side tracking up the market street, shops and stalls behind him
		{ T0 = 9, T1 = 15, Kind = "Follow", Offset = V(-9, 2.8, 3.5), Look = V(0, 3, 0), Fov = 45 },
		-- 4. arrival: he slows down into the fountain square
		{ T0 = 15, T1 = 17.5, Kind = "Fixed", Pos = V(9, 3, -60), Look = V(0, 3, 0), Fov = 45 },
		-- 5. dance: slow orbit in front of him, fountain behind
		{
			T0 = 17.5,
			T1 = 26,
			Kind = "Orbit",
			Radius = 11,
			Height = 3.4,
			AngleA = 150,
			AngleB = 210,
			Look = V(0, 3, 0),
			Fov = 42,
		},
	},
}

return PromoConfig
