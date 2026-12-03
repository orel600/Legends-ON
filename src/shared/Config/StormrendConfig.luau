--!strict
-- Stormrend, the warrior's sword (Orel 17.11; adapted from an untrusted generated installer: only its
-- part geometry and colours were ported, never its scripts, remote, damage or Lighting).
-- The SERVER builds it into ServerStorage.Models.Weapons.Stormrend at start (pivot at the grip, +Y along
-- the blade); ModelSwapConfig.WeaponAttach.Warrior puts it in the visible right hand. Everything below
-- the model is CLIENT motion (StormrendFX) driven by the server's AttackStarted events. The old
-- sword effects (lights, particles, trail, arcs, bursts, crescent, VFX Studio emitters) were removed
-- with the pre-toolkit VFX (Orel 3.12); the new Warrior effects live in WarriorFX.
-- All numbers BOB PLACEHOLDER / tunable.

local StormrendConfig = {
	ModelName = "Stormrend",
	Scale = 0.8, -- 1.0 = design size 5.7 studs; 0.8 -> 4.56-stud sword, 0.93-stud grip

	Colors = {
		Steel = Color3.fromRGB(107, 122, 146),
		Hilt = Color3.fromRGB(43, 39, 54),
		Leather = Color3.fromRGB(29, 22, 31), -- GLB
		Bolt = Color3.fromRGB(63, 196, 255),
		Plasma = Color3.fromRGB(210, 246, 255), -- GLB
		Core = Color3.fromRGB(154, 61, 255), -- GLB
		White = Color3.fromRGB(225, 248, 255),
	},

	-- Swing of the SWORD itself (its grip weld), in the sword's frame (X right, Y up the blade, -Z
	-- forward). Rotation (degrees) is AROUND THE GRIP, which stays in the hand: Offsets stay tiny
	-- (<= 0.1 stud) because the arm does not move (QUINN: bigger offsets pulled the sword off the hand).
	-- Windup frames play over the action's windup, Strike frames over its active time (at least
	-- StrikeMinSeconds, linear so the blade visibly passes through every frame), then back to rest.
	StrikeMinSeconds = 0.16,
	ReturnSeconds = 0.2,
	Swings = {
		StormSlash = { -- QUINN: was ~56 deg; now ~145 deg across the front: up-right -> forward -> down-left
			Windup = { { Rotation = Vector3.new(25, 0, -60), Offset = Vector3.new(0, 0.05, 0) } },
			Strike = {
				{ Rotation = Vector3.new(-55, 0, 0), Offset = Vector3.zero },
				{ Rotation = Vector3.new(-75, 0, 60), Offset = Vector3.new(0, 0, -0.1) },
			},
			MirrorEveryOther = true, -- alternate combo steps swing the other way
		},
		ThunderLunge = {
			Windup = { { Rotation = Vector3.new(-90, 0, 0), Offset = Vector3.new(0, 0, 0.1) } },
			Strike = { { Rotation = Vector3.new(-95, 0, 0), Offset = Vector3.new(0, 0, -0.1) } },
		},
		ArcCyclone = {
			Windup = { { Rotation = Vector3.new(-90, 0, 0), Offset = Vector3.zero } },
			Strike = { -- a full turn of the blade, flat, around the grip
				{ Rotation = Vector3.new(-90, 90, 0), Offset = Vector3.zero },
				{ Rotation = Vector3.new(-90, 180, 0), Offset = Vector3.zero },
				{ Rotation = Vector3.new(-90, 270, 0), Offset = Vector3.zero },
				{ Rotation = Vector3.new(-90, 360, 0), Offset = Vector3.zero },
			},
		},
		Skybreaker = {
			Windup = { { Rotation = Vector3.new(35, 0, 0), Offset = Vector3.new(0, 0.1, 0) } },
			Strike = {
				{ Rotation = Vector3.new(-40, 0, 0), Offset = Vector3.zero },
				{ Rotation = Vector3.new(-115, 0, 0), Offset = Vector3.new(0, 0, -0.1) },
			},
		},
	},
	-- While a warrior HOLDS the charge (ActionState "Charging"): the blade wound back over the shoulder
	-- so the charge reads; released, Arc Cyclone plays as usual.
	ChargeHold = { Rotation = Vector3.new(45, 0, -30), Offset = Vector3.new(0, 0.05, 0.05), Seconds = 0.15 },
}

return StormrendConfig
