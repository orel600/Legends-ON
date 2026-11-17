--!strict
-- Combat sound effects (Orel 17.11). CLIENT playback only, driven by the server's existing CombatEvents
-- (AttackStarted / Projectile / ProjectileEnd / Hit): no new remotes, no server changes, no uploads.
-- Ids are free Roblox library audio. Each event lists CANDIDATE ids in order: the first one that loads
-- is used; if none load, the event is silent (never an error).
-- All numbers BOB PLACEHOLDER / tunable; final ids after QUINN's audition (MAX).

export type SoundDef = {
	Ids: { number }, -- candidates, in order
	Volume: number,
	RollOffMaxDistance: number, -- studs; silent beyond this
	PlaybackSpeed: { number }, -- { min, max }: a random pitch in this range each play
	Cooldown: number, -- seconds between two plays of THIS event (anyone's), against spam
}

export type ActionRule = {
	Pattern: string, -- Lua pattern on the action id
	Sound: string, -- an Events key
	FinisherSound: string?, -- played instead when the action is the LAST combo step
	AtStrike: boolean?, -- true = wait the action's windup (the hit moment), false = at once
}

local SoundConfig = {
	MaxSimultaneous = 12, -- live combat sounds on this client; more are skipped
	RollOffMinDistance = 8, -- full volume inside this
	MasterVolume = 1, -- the "CombatSFX" SoundGroup's volume

	Events = {
		Swing = { -- warrior Storm Slash (combo steps)
			Ids = { 137628815514180, 125132253621935 },
			Volume = 0.6,
			RollOffMaxDistance = 80,
			PlaybackSpeed = { 0.95, 1.08 },
			Cooldown = 0.08,
		},
		Zap = { -- Stormrend: Thunder Lunge, Arc Cyclone
			Ids = { 92090867642655, 97096310054904 },
			Volume = 0.6,
			RollOffMaxDistance = 90,
			PlaybackSpeed = { 0.95, 1.05 },
			Cooldown = 0.15,
		},
		Thunder = { -- Stormrend Skybreaker (the combo finisher)
			Ids = { 9120016241, 9120018172 },
			Volume = 0.8,
			RollOffMaxDistance = 140,
			PlaybackSpeed = { 0.95, 1.05 },
			Cooldown = 0.3,
		},
		Slam = { -- tank charged Earth Breaker
			Ids = { 74149238738530, 91288569991875 },
			Volume = 0.8,
			RollOffMaxDistance = 120,
			PlaybackSpeed = { 0.92, 1.04 },
			Cooldown = 0.3,
		},
		ArrowRelease = { -- archer shots (at the bow)
			Ids = { 9113166206, 9113166361, 9113166362 },
			Volume = 0.5,
			RollOffMaxDistance = 70,
			PlaybackSpeed = { 0.95, 1.1 },
			Cooldown = 0.06,
		},
		ArrowHit = { -- an archer arrow stopping on something (where it stopped)
			Ids = { 9113166361, 9113166362, 9113166206 },
			Volume = 0.5,
			RollOffMaxDistance = 60,
			PlaybackSpeed = { 0.9, 1.1 },
			Cooldown = 0.06,
		},
		MageCast = { -- mage casts (combo, wall, cold)
			Ids = { 93989620006639, 74295042381271 },
			Volume = 0.55,
			RollOffMaxDistance = 80,
			PlaybackSpeed = { 0.95, 1.08 },
			Cooldown = 0.1,
		},
		HitConfirm = { -- any damage landing (at the target)
			Ids = { 125132253621935 }, -- BOB PLACEHOLDER until the audition picks a hit sound
			Volume = 0.35,
			RollOffMaxDistance = 60,
			PlaybackSpeed = { 1.1, 1.3 },
			Cooldown = 0.07,
		},
	} :: { [string]: SoundDef },

	-- AttackStarted -> sound, first matching rule wins (ids: src/shared/Kits).
	ActionRules = {
		{ Pattern = "^WarriorCombo%d+$", Sound = "Swing", FinisherSound = "Thunder", AtStrike = true },
		{ Pattern = "^WarriorSpecial$", Sound = "Zap", AtStrike = true },
		{ Pattern = "^WarriorCharge$", Sound = "Zap", AtStrike = true },
		{ Pattern = "^TankEarthBreaker$", Sound = "Slam", AtStrike = true },
		{ Pattern = "^MageBlink$", Sound = "" }, -- the escape: no cast sound
		{ Pattern = "^Mage", Sound = "MageCast", AtStrike = false },
	} :: { ActionRule },

	-- Projectile -> release sound, by the projectile's action id. Arrow hits use ArrowHit.
	ProjectileRules = {
		{ Pattern = "^Archer", Sound = "ArrowRelease" },
	} :: { { Pattern: string, Sound: string } },
}

return SoundConfig
