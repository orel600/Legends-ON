--!strict
-- Combat sound effects (Orel 17.11). CLIENT playback only, driven by the server's existing CombatEvents
-- (AttackStarted / Projectile / ProjectileEnd / Hit): no new remotes, no server changes, no uploads.
-- Ids are free Roblox library audio. Each event lists CANDIDATE ids in order: the first one that loads
-- is used; if none load, the event is silent (never an error).
-- All numbers BOB PLACEHOLDER / tunable. Ids per QUINN's audition 17.11 (all 13 candidates load).

export type SoundDef = {
	Ids: { number }, -- candidates, in order
	Volume: number,
	RollOffMaxDistance: number, -- studs; silent beyond this
	PlaybackSpeed: { number }, -- { min, max }: a random pitch in this range each play
	Cooldown: number, -- seconds between two plays of THIS event (anyone's), against spam
	MaxDuration: number?, -- seconds; a longer sound is faded out and stopped here
	FadeOut: number?, -- seconds of that fade (default 0.25)
	-- Per-candidate overrides, used when THAT id is the one that loaded.
	Overrides: { [number]: { Volume: number?, MaxDuration: number? } }?,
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
	-- A "Hit" this close (studs) to a tracked archer arrow's current point is THAT arrow's hit: it plays
	-- ArrowHit there instead of HitConfirm (one sound per hit, MAX 17.11).
	ArrowHitMatchRadius = 6,

	Events = {
		Swing = { -- warrior Storm Slash (combo steps)
			Ids = { 137628815514180, 125132253621935 },
			Volume = 0.6,
			RollOffMaxDistance = 80,
			PlaybackSpeed = { 0.95, 1.08 },
			Cooldown = 0.08,
		},
		Zap = { -- Stormrend: Thunder Lunge, Arc Cyclone
			Ids = { 97096310054904, 92090867642655 }, -- first: punchy, 0.89 s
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
			MaxDuration = 2.0, -- 9120016241 is 11.8 s long
			FadeOut = 0.3,
			Overrides = { [9120018172] = { Volume = 1.0 } }, -- the fallback is quieter
		},
		Slam = { -- tank charged Earth Breaker
			Ids = { 74149238738530, 91288569991875 },
			Volume = 0.8,
			RollOffMaxDistance = 120,
			PlaybackSpeed = { 0.92, 1.04 },
			Cooldown = 0.3,
		},
		ArrowRelease = { -- archer shots (at the bow)
			-- PLACEHOLDER whoosh: the 3 arrow ids (9113166206/-361/-362) are a click then silence.
			Ids = { 125132253621935 },
			Volume = 0.6,
			RollOffMaxDistance = 70,
			PlaybackSpeed = { 1.6, 1.8 },
			Cooldown = 0.06,
		},
		ArrowHit = { -- an archer arrow stopping on something (where it stopped)
			Ids = { 125132253621935 }, -- PLACEHOLDER whoosh, same as ArrowRelease
			Volume = 0.6,
			RollOffMaxDistance = 60,
			PlaybackSpeed = { 1.6, 1.8 },
			Cooldown = 0.06,
		},
		MageCast = { -- mage casts (combo, wall, cold)
			Ids = { 93989620006639, 74295042381271 },
			Volume = 0.55,
			RollOffMaxDistance = 80,
			PlaybackSpeed = { 0.95, 1.08 },
			Cooldown = 0.1,
			Overrides = { [74295042381271] = { MaxDuration = 1.5 } }, -- loud and long
		},
		HitConfirm = { -- any damage landing (at the target)
			Ids = { 92090867642655 }, -- PLACEHOLDER: the zap as a short impact tick
			Volume = 0.35,
			RollOffMaxDistance = 60,
			PlaybackSpeed = { 1.4, 1.4 },
			Cooldown = 0.07,
		},
	} :: { [string]: SoundDef },

	-- AttackStarted -> sound, first matching rule wins (ids: src/shared/Kits).
	ActionRules = {
		-- Gauche 4 class skills (ClassSkillConfig ids); existing sounds only, no uploads.
		{ Pattern = "^ClassTankQuake$", Sound = "Slam", AtStrike = true },
		{ Pattern = "^ClassTankTitan$", Sound = "Slam", AtStrike = true },
		{ Pattern = "^ClassTankBulwark$", Sound = "Zap", AtStrike = true },
		{ Pattern = "^ClassWarriorWhirl$", Sound = "Swing", AtStrike = true },
		{ Pattern = "^ClassWarriorCry$", Sound = "Thunder", AtStrike = true },
		{ Pattern = "^ClassWarriorSkyfall$", Sound = "Thunder", AtStrike = true },
		{ Pattern = "^ClassArcher", Sound = "ArrowRelease", AtStrike = true },
		{ Pattern = "^ClassMage", Sound = "MageCast", AtStrike = false },
		{ Pattern = "^ClassAssassin", Sound = "Swing", AtStrike = true },
		{ Pattern = "^WarriorCombo%d+$", Sound = "Swing", FinisherSound = "Thunder", AtStrike = true },
		{ Pattern = "^WarriorSpecial$", Sound = "Zap", AtStrike = true },
		{ Pattern = "^WarriorCharge$", Sound = "Zap", AtStrike = true },
		{ Pattern = "^TankEarthBreaker$", Sound = "Slam", AtStrike = true },
		-- stage1-solo-balance (Orel yes 18.11): the tank's basic combo was the only silent attack.
		-- Watch: Slam is also Earth Breaker's sound; if they read the same, change the finisher's sample.
		{ Pattern = "^TankCombo%d+$", Sound = "Swing", FinisherSound = "Slam", AtStrike = true },
		{ Pattern = "^MageBlink$", Sound = "" }, -- the escape: no cast sound
		{ Pattern = "^Mage", Sound = "MageCast", AtStrike = false },
	} :: { ActionRule },

	-- Projectile -> release sound, by the projectile's action id. Arrow hits use ArrowHit.
	ProjectileRules = {
		{ Pattern = "^Archer", Sound = "ArrowRelease" },
	} :: { { Pattern: string, Sound: string } },
}

return SoundConfig
