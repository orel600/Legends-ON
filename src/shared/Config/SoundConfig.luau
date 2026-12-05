--!strict
-- Combat sound effects (Orel 17.11). CLIENT playback only, driven by the server's existing CombatEvents
-- (AttackStarted / Projectile / ProjectileEnd / Hit): no new remotes, no server changes, no uploads.
-- Ids are free Roblox library audio. Each event lists CANDIDATE ids in order: the first one that loads
-- is used; if none load, the event is silent (never an error).
-- All numbers BOB PLACEHOLDER / tunable. Ids per QUINN's audition 17.11 (all 13 candidates load).

-- Volumes per take: Asta 3's measured loudness (3.12), matched to the event's main take.
export type Variant = { Name: string, Volume: number? }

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
	Custom: string?, -- our own sound (CustomAudioIds name): tried FIRST once its id is filled in
	CustomVolume: number?, -- its volume (default Volume)
	CustomPitch: { number }?, -- its pitch range (default PlaybackSpeed, which is tuned for the placeholder)
	-- More takes of our own (CustomAudioIds names; Volume per take, default CustomVolume; pitch
	-- CustomPitch): each play picks one of Custom + these at random, never the same twice in a row
	-- (spam-tap 3.12: one hit sound on every hit got repetitive). A take whose id is 0 or that fails
	-- to load is skipped.
	Variants: { Variant }?,
}

export type ActionRule = {
	Pattern: string, -- Lua pattern on the action id
	Sound: string, -- an Events key
	FinisherSound: string?, -- played instead when the action is the LAST combo step
	AtStrike: boolean?, -- true = wait the action's windup (the hit moment), false = at once
}

-- Per-weapon impact (Combat feel 2.12): until our own file is uploaded the placeholder tick plays,
-- exactly as before. Pitch ranges differ per weapon so even the placeholder reads a little apart.
local function impact(
	custom: string,
	volume: number,
	customVolume: number,
	pitch: { number },
	more: { Variant }?
): SoundDef
	return {
		Ids = { 92090867642655 }, -- PLACEHOLDER: the zap tick HitConfirm uses
		Volume = volume,
		RollOffMaxDistance = 70,
		PlaybackSpeed = pitch,
		Cooldown = 0.05,
		Custom = custom,
		CustomVolume = customVolume,
		Variants = more,
	}
end

-- Monster pain voice (feel pass 5.12): our own takes only, silent until uploaded (no placeholder:
-- a wrong library growl is worse than none). Each play picks a take, never the same twice in a row.
local function voice(takes: { Variant }, volume: number, pitch: { number }): SoundDef
	return {
		Ids = {},
		Volume = volume,
		RollOffMaxDistance = 70,
		PlaybackSpeed = pitch,
		Cooldown = 0.12, -- per family; each monster also waits MonsterVoice.PerMonsterCooldown
		CustomVolume = volume,
		CustomPitch = pitch,
		Variants = takes,
		-- The takes run 0.4-0.9 s (measured 5.12); a yelp under a fast combo must stay short.
		MaxDuration = 0.5,
		FadeOut = 0.15,
	}
end

local SoundConfig = {
	MaxSimultaneous = 12, -- live combat sounds on this client; more are skipped
	RollOffMinDistance = 8, -- full volume inside this
	MasterVolume = 1, -- the "CombatSFX" SoundGroup's volume
	-- A gentle compressor on the CombatSFX group (Kat 5.12, CompressorSoundEffect docs): stacked hits in a
	-- group fight flatten instead of clipping. Single hits sit under Threshold and pass untouched.
	Compressor = { Threshold = -16, Ratio = 3, Attack = 0.005, Release = 0.15, GainMakeup = 0 },
	-- A "Hit" this close (studs) to a tracked archer arrow's current point is THAT arrow's hit: it plays
	-- ArrowHit there instead of HitConfirm (one sound per hit, MAX 17.11).
	ArrowHitMatchRadius = 6,
	-- Seconds a sound may take to really load before the next candidate is tried.
	LoadTimeout = 6,

	Events = {
		Swing = { -- warrior Storm Slash (combo steps)
			Ids = { 137628815514180, 125132253621935 },
			Volume = 0.6,
			RollOffMaxDistance = 80,
			PlaybackSpeed = { 0.95, 1.08 },
			Cooldown = 0.08,
			-- Our own whooshes (3.12): until they load, the library swing plays as before.
			-- Feel pass 5.12 (Kat's layering, Nir yes): the whoosh measured ~8 dB LOUDER than the hit
			-- (swing -18 dB vs impact -26 dB with their volumes). Halved (-6 dB); then Asta 3 (PR 274, assassin
			-- stabs) still heard takes 1 and 3 level with the softer blade hits: -3 dB more on those two.
			Variants = {
				{ Name = "lo_swing_1", Volume = 0.18 },
				{ Name = "lo_swing_2", Volume = 0.135 }, -- 0.53x swing_1's loudness
				{ Name = "lo_swing_3", Volume = 0.16 }, -- 0.89x (0.05 s of silence up front)
			},
			CustomVolume = 0.18,
			CustomPitch = { 0.94, 1.08 },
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
			-- Our arrow thwack (2.12, Asta 3 v123: Archer hits had no real impact sound).
			Custom = "lo_hit_arrow",
			CustomVolume = 0.5,
			CustomPitch = { 0.95, 1.1 },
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
		-- Our files' volumes are evened out by Asta 3's measured loudness (2.12): blade -22.1 dB, blunt
		-- -9.7 dB (12.4 dB hotter: x0.24, then a touch more weight), magic -23.7 dB (x1.2).
		HitBlade = impact("lo_hit_blade", 0.5, 0.5, { 0.95, 1.1 }, {
			{ Name = "lo_hit_blade_2", Volume = 0.39 },
			{ Name = "lo_hit_blade_3", Volume = 0.15 }, -- 10 dB hotter than lo_hit_blade
			{ Name = "lo_hit_blade_4", Volume = 0.31 },
		}), -- sword / daggers: a meaty slash
		-- lo_hit_blunt_3 (uploaded 3.12) is left out: nearly silent (it would need x14).
		HitBlunt = impact("lo_hit_blunt", 0.6, 0.14, { 0.9, 1.0 }, {
			{ Name = "lo_hit_blunt_2", Volume = 0.31 }, -- 2.2x lo_hit_blunt's volume
		}), -- the tank's maces / fists: a heavy thud
		HitMagic = impact("lo_hit_magic", 0.45, 0.6, { 1.0, 1.1 }), -- mage bolts / bursts: a crackling pop
		-- Third layer of a hit (swing + impact + VOICE): the monster that got hit yelps / grunts.
		-- Pitch range per family: +-8% so the same take never sounds twice the same.
		-- Per-take Volume = 0.1 x 10^((-12 - measured RMS) / 20): every take lands at about -32 dB, 6 dB
		-- under the impact layer (blade/blunt land at -25..-27 dB with their volumes, measured 5.12 the same
		-- way). Kat's layering research 5.12: body loudest, voice 6-10 dB under it.
		VoiceBeast = voice({
			{ Name = "lo_vo_beast_1", Volume = 0.1 }, -- wolf yelp + snarl, RMS -12.4 dB
			{ Name = "lo_vo_beast_2", Volume = 0.095 }, -- grunt-snarl, -11.6
			{ Name = "lo_vo_beast_3", Volume = 0.08 }, -- high yip, -10.1
		}, 0.45, { 0.92, 1.08 }),
		VoiceSlime = voice({
			{ Name = "lo_vo_slime_1", Volume = 0.18 }, -- squelch + croak, -18.8 (x2.2 capped)
			{ Name = "lo_vo_slime_2", Volume = 0.11 }, -- jelly splat, -12.8
			{ Name = "lo_vo_slime_3", Volume = 0.18 }, -- toad croak-groan, -19.1 (capped)
		}, 0.45, { 0.92, 1.1 }),
		VoiceBrute = voice({
			{ Name = "lo_vo_brute_1", Volume = 0.1 }, -- ogre ugh, -10.9
			{ Name = "lo_vo_brute_2", Volume = 0.07 }, -- troll growl, -8.0
			{ Name = "lo_vo_brute_3", Volume = 0.13 }, -- boar squeal-grunt, -13.4
		}, 0.5, { 0.88, 1.0 }),
		VoiceFlyer = voice({
			{ Name = "lo_vo_flyer_1", Volume = 0.075 }, -- bat-bird squawk, -10.7
			{ Name = "lo_vo_flyer_2", Volume = 0.06 }, -- harpy shriek, -9.0
			{ Name = "lo_vo_flyer_3", Volume = 0.09 }, -- insect screech, -11.9
		}, 0.4, { 0.95, 1.12 }),
		VoiceSpirit = voice({
			{ Name = "lo_vo_spirit_1", Volume = 0.15 }, -- ghostly hiss, -16.6
			{ Name = "lo_vo_spirit_2", Volume = 0.055 }, -- shade groan, -7.9
			{ Name = "lo_vo_spirit_3", Volume = 0.085 }, -- ember crackle-growl, -11.5
		}, 0.4, { 0.9, 1.05 }),
	} :: { [string]: SoundDef },

	-- Hit (damage landed) -> impact sound by the ATTACK's action id, first match wins; no match =
	-- HitConfirm. Archer arrows keep ArrowHit (matched by position). Burn / wall ticks (lingering)
	-- stay on the quiet HitConfirm so a DoT never sounds like a swing landing.
	HitRules = {
		{ Pattern = "^ClassWarrior", Sound = "HitBlade" },
		{ Pattern = "^ClassAssassin", Sound = "HitBlade" },
		{ Pattern = "^ClassTank", Sound = "HitBlunt" },
		{ Pattern = "^ClassMage", Sound = "HitMagic" },
		{ Pattern = "^Warrior", Sound = "HitBlade" },
		{ Pattern = "^Assassin", Sound = "HitBlade" },
		{ Pattern = "^Tank", Sound = "HitBlunt" },
		{ Pattern = "^Mage", Sound = "HitMagic" },
	} :: { { Pattern: string, Sound: string } },

	-- Monster pain voices (feel pass 5.12): played at the monster on a damage Hit, on top of the impact.
	-- Not on every hit (a combo of 6 hits = 6 yelps reads as noise): the first hit after a quiet spell
	-- always speaks, later ones only by Chance, and each monster waits PerMonsterCooldown between
	-- voices. DoT ticks (lingering) never speak. Bosses keep their own roars (WildSounds).
	MonsterVoice = {
		Chance = 0.5,
		PerMonsterCooldown = 0.5, -- seconds
		QuietReset = 1.5, -- seconds without a hit: the next hit always speaks
		-- The 3D zone monster look first (ZoneMonsterConfig.MonsterAttribute "ZoneMonster")...
		ByLook = {
			Rimeclaw = "VoiceBeast",
			Cindermaw = "VoiceBeast",
			MossbackBrute = "VoiceBrute",
			ThornhideCharger = "VoiceBrute",
			Bogspitter = "VoiceSlime",
			Warder = "VoiceSpirit",
		} :: { [string]: string },
		-- ...then the creature type ("Creature" attribute, WaveConfig.CreatureTypes); no match = Default.
		ByType = {
			W1 = "VoiceBeast", -- biter (wolf)
			W11 = "VoiceBeast",
			W13 = "VoiceBeast",
			W3 = "VoiceBrute", -- charger
			W2 = "VoiceSlime", -- spitter (toad)
			W5 = "VoiceSlime", -- splitter (blob)
			W5Half = "VoiceSlime",
			W12 = "VoiceSlime",
			W25 = "VoiceSlime",
			W26 = "VoiceSlime",
			W4 = "VoiceFlyer",
			W14 = "VoiceFlyer",
			W6 = "VoiceBrute",
			W7 = "VoiceBrute",
			W9 = "VoiceBrute",
			W15 = "VoiceBrute",
			W17 = "VoiceBrute",
			W18 = "VoiceBrute",
			W24 = "VoiceBrute",
			W27 = "VoiceBrute",
			W8 = "VoiceSpirit",
			W16 = "VoiceSpirit",
			W20 = "VoiceSpirit",
			W21 = "VoiceSpirit",
			W22 = "VoiceSpirit",
			W23 = "VoiceSpirit",
			W28 = "VoiceSpirit",
		} :: { [string]: string },
		Silent = { W10 = true, W19 = true } :: { [string]: boolean }, -- stage bosses: their roar only
		Default = "VoiceBeast",
	},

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
		-- The assassin's basic stabs and backstab had NO whoosh while AssassinFX is off (Asta 3, 5.12).
		-- AssassinFX.owns() still takes them first once it is switched on.
		{ Pattern = "^AssassinStab%d+$", Sound = "Swing", AtStrike = true },
		{ Pattern = "^AssassinBackstab$", Sound = "Swing", AtStrike = true },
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
