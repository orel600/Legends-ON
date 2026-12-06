--!strict
-- Stage 1 waves (docs/concept/stage1-waves-v1.md, DANA's format) + Orel's 4 rooms (16.11):
-- waves 1-3 room 1, 4-6 room 2, 7-9 room 3, wave 10 room 4; the next room opens after every 3 waves.
-- Numbers marked "doc" are DANA's first guesses; "tuning-v1" ones are not in the doc (DANA to set).
-- Creature types are neutral behaviour slots W1..W28 (NOVA owns names and looks).
-- Stage 2 (Nir 24.11): waves 11-20 in rooms 5-8, slots W11-W19, see WaveConfig.Stages.

export type Role =
	"SwarmBiter"
	| "Spitter"
	| "Charger"
	| "Flyer"
	| "Splitter"
	| "Armored"
	| "Grabber"
	| "Buffer"
	| "Elite"
	| "Boss"

export type CreaturePhase = {
	AtFraction: number,
	PauseSeconds: number,
	EnableLeap: boolean?,
	EnableCharge: boolean?,
	AttackInterval: number?, -- new swing cooldown from this phase on (the windup never changes)
	-- Stage 2: calls creatures in around itself when this phase starts (counted in the same wave).
	-- CountByPlayers like a spawn group ([n] = the wave's player count, the last entry for more).
	Summon: { Type: string, CountByPlayers: { number } }?,
}

-- A stage = a run of consecutive waves (rooms follow from the waves). A run started on a stage's pad
-- begins at FirstWave; clearing LastWave goes on to the next stage (if the party may enter it) or wins.
export type Stage = {
	Name: string, -- player-facing
	FirstWave: number,
	LastWave: number,
	MinPlayers: number, -- Orel 20.11: stage 2+ only together (>= 2). Studio ignores it (solo tests).
	PadPosition: Vector3, -- its start pad in the lobby
	PadColor: Color3,
	-- true = locked for players with a friendly "coming soon" (pad, HUD line, no auto-continue into
	-- it). Nir 5.12: stages 2-3 stay locked until Orel's W11-W28 monster models replace the boxes.
	-- Set to false (or remove) to open the stage. Studio respects it too, so a phone check sees it.
	ComingSoon: boolean?,
}

export type CreatureType = {
	Role: Role,
	MaxHealth: number,
	Damage: number, -- per attack (Grabber: per second while holding)
	AttackInterval: number, -- = the attack's cooldown
	MoveSpeedScale: number, -- x player walk speed (a spawn group's MoveSpeedScaleByPlayers overrides it)
	AggroRange: number,
	LeashRange: number,
	AttackRange: number, -- studs from its centre to the target's centre
	AttackWindup: number, -- telegraph before the hit
	-- Role extras (nil when unused)
	PreferredRange: number?, -- Spitter keeps about this far away
	ChargeTelegraphSeconds: number?,
	ChargeSpeedScale: number?,
	ChargeDistance: number?,
	ChargeTriggerRange: number?,
	HoverHeight: number?,
	DiveCooldown: number?,
	PostDiveLowSeconds: number?, -- Flyer: stays low (in melee reach) this long after a dive, then rises
	SplitInto: { Type: string, CountByPlayers: { number } }?, -- halves by the wave's player count ([n], last for more)
	ArmorPercent: number?,
	ArmorBreaksOnCharged: boolean?,
	HoldSeconds: number?,
	AuraShieldPercent: number?,
	AuraRadius: number?,
	AuraAffectsOwnTypeOnly: boolean?, -- W8: buffers shield each OTHER (a lone buffer has no shield)
	AuraBreaksOnCharged: boolean?, -- a charged hit on this buffer suppresses its own aura...
	AuraBreakSeconds: number?, -- ...for this long (status "AuraBroken", applied once, no refresh)
	GuardPercent: number?,
	GuardArcDegrees: number?,
	GuardBreakOnChargedSeconds: number?, -- a CHARGED hit on the guard breaks it this long (and lands in full)
	-- Combat-core flags
	CanBeGrabbed: boolean, -- false: no grab, lift or pull (bosses, big creatures)
	CanBeStaggered: boolean, -- false: never "Staggered" (the co-op handle into Frozen)
	CanBeKnockedDown: boolean, -- false: knockdowns do nothing (it never goes down)
	-- Greybox look (replaced later by NOVA/ARI models behind the same slot id)
	BodySize: Vector3, -- the HIT box (rule 1: the body, not wings / quills / arms)
	-- Rule 2 (creature-notes-v1): where the attack starts, from the body centre: (right, up, FORWARD).
	-- Range, reach and the hit shape are measured from here. nil = the body centre.
	AttackOrigin: Vector3?,
	-- A telegraphed leap-in (W9, "jaw jumper": waits high, leaps in, heavy, can be baited).
	Leap: {
		MinRange: number, -- leaps at a target this far...
		MaxRange: number, -- ...up to this far (and visible)
		TellSeconds: number, -- glowing tell before it jumps (the shared tell colour)
		MaxDistance: number, -- longest leap
		Height: number,
		FlightSeconds: number,
		ImpactSize: Vector3, -- WIDE box centred where it lands; one hit per target
		Damage: number,
		KnockdownSeconds: number, -- players only (creature knockdown rules unchanged)
		Cooldown: number,
		WaitSeconds: number, -- waits on its spot (high level) this long for a target in range, then walks
	}?,
	-- A charge as a SECOND attack (boss-phases-v1), for types whose Role is not "Charger" (W3's charge is
	-- its own attack, on the attack cooldown). Telegraph standing still, then run Distance in a straight
	-- line; the hit (Damage, AttackRange box, knockdown) lands at the end. Fires only while the target is
	-- between MinRange and MaxRange: the floor stops a point-blank charge right after a parry push-back.
	-- Run speed = player walk (16) x MoveSpeedScale x SpeedScale. Own cooldown.
	Charge: {
		TelegraphSeconds: number,
		SpeedScale: number,
		Distance: number,
		MinRange: number,
		MaxRange: number,
		Damage: number,
		Cooldown: number,
	}?,
	-- A RANGED POKE as a second (or third) attack, modelled on the Spitter role: a lock-on ray, so it
	-- lands where the target IS when it goes off, not where they were when it started. That is the
	-- whole point of it (DANA archer-kite 2.12: the leap, the charge and the swing all commit to a
	-- point and arrive late, so a target that keeps walking is never hit by any of them). Fires only
	-- between MinRange and MaxRange, with its own cooldown; the target's height does not matter, so it
	-- reaches someone standing on the dais. Not gated by a phase: see W10's own comment.
	Ranged: {
		MinRange: number, -- closer than this it swings instead
		MaxRange: number,
		TellSeconds: number, -- the whole windup, lit with the shared tell before the hit lands
		Damage: number,
		Cooldown: number,
	}?,
	-- Health phases (boss-phases-v1). In order, highest AtFraction first; AtFraction is a fraction of the
	-- max health the creature spawned with (solo 600 -> 396 / 198). Crossing one: the creature finishes
	-- what it is doing, then does nothing for PauseSeconds with the shared windup tell lit, then the phase
	-- starts. Effects add up. One hit crossing several = the lowest one, one pause. A type with phases has
	-- its Leap / Charge closed until a phase opens it (no phases = always open).
	Phases: { CreaturePhase }?,
	-- Leap / Charge are skipped while the target's feet are more than this above the creature's
	-- (QUINN: W10 leapt and charged into the room-4 dais face from the floor); it walks the stairs
	-- instead. nil = no limit (W9 keeps leaping at any height).
	GapCloseMaxRise: number?,
	-- Stage 3 abilities (Stage3Abilities; nil = none):
	OnDeathBlast: { TellSeconds: number, Radius: number, Damage: number }?, -- explodes after dying
	HealPulse: { IntervalSeconds: number, Radius: number, Amount: number }?, -- heals OTHER creatures near it
	-- Behind: reappears Distance behind a target between MinRange and MaxRange. Away: when a target is
	-- within MaxRange, reappears Distance further away from it. A tell first, then the jump.
	Blink: {
		Mode: "Behind" | "Away",
		Cooldown: number,
		TellSeconds: number,
		MinRange: number,
		MaxRange: number,
		Distance: number,
	}?,
	-- A shell at the nearest player's spot: a marked circle, then the hit after DelaySeconds.
	Mortar: { Cooldown: number, Range: number, Radius: number, DelaySeconds: number, Damage: number }?,
	-- Hatches Type next to itself every IntervalSeconds while fewer than MaxAlive of its own are alive.
	Spawner: { Type: string, IntervalSeconds: number, PerPulse: number, MaxAlive: number }?,
	-- Creatures sharing a PartnerGroup in a wave: when one dies the others Enrage (once): faster walk,
	-- harder and faster swings, after a short tell. Stage 3 twin bosses.
	PartnerGroup: string?,
	Enrage: { SpeedScale: number, DamageScale: number, AttackInterval: number, PauseSeconds: number }?,
	HeadSize: number,
	Color: Color3,
}

export type SpawnGroup = {
	Type: string,
	CountByPlayers: { number }, -- index = live players at wave start (1 = solo); above the end = last entry
	-- Optional speed for THIS group only, same index rule (DANA tuning-v1-3: wave-1 solo easing must not
	-- slow the W1 escorts of later waves). nil = the type's MoveSpeedScale.
	MoveSpeedScaleByPlayers: { number }?,
	-- Optional max health for THIS group by player count (stage1-solo-balance round 2). Unlike the counts,
	-- past the end does NOT repeat the last entry: it uses the type's MaxHealth x HealthScalePerExtraPlayer.
	MaxHealthByPlayers: { number }?,
	SpawnPointTag: string,
	DelaySeconds: number, -- after the wave starts
	HealthScalePerExtraPlayer: number, -- max health x (1 + this x (players - 1)); damage never scales
	OnlyIfMixed: boolean?, -- spawns only when WaveConfig.MixedWaves is on (Orel's Q2 = B)
}

export type Wave = {
	Room: number,
	SpawnGroups: { SpawnGroup },
	IsMilestone: boolean,
	MaxAliveOverride: number?,
}

-- A ground point (relative to its room's centre) plus a scatter radius.
export type SpawnPoint = { Offset: Vector3, Radius: number }

local MELEE_WINDUP = 0.45 -- tuning-v1 LOCKED: telegraph before any melee creature hit; QUINN measures it under the real fog
local AGGRO = 400 -- tuning-v1: creatures in an arena always find you
local LEASH = 500 -- tuning-v1: a safety net only; the real leash is the creature's room

local WaveConfig = {
	CreatureTypes = {
		W1 = { -- swarm biter
			Role = "SwarmBiter",
			MaxHealth = 25, -- doc
			Damage = 10, -- doc
			AttackInterval = 0.9, -- doc
			MoveSpeedScale = 1.25, -- doc
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 4, -- tuning-v1
			AttackWindup = 0.25, -- tuning-v1
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true, -- tuning-v1 §0 (split from CanBeStaggered)
			BodySize = Vector3.new(1.6, 1.6, 2.4),
			HeadSize = 1,
			Color = Color3.fromRGB(150, 60, 50),
		},
		W2 = { -- spitter
			Role = "Spitter",
			MaxHealth = 35, -- doc
			Damage = 12, -- doc
			AttackInterval = 2, -- doc
			MoveSpeedScale = 0.5, -- doc
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 40, -- tuning-v1: must stay inside the fog distance (ArenaConfig.Lighting.FogEnd 220)
			AttackWindup = 0.6, -- tuning-v1
			PreferredRange = 25, -- tuning-v1
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true, -- tuning-v1 §0 (split from CanBeStaggered)
			BodySize = Vector3.new(1.5, 1.8, 2.4), -- creature-notes-v1 (was 2 x 2.4 x 2)
			AttackOrigin = Vector3.new(0, 0.5, 1), -- rule 2: the spit leaves the head (top front)
			HeadSize = 1.4,
			Color = Color3.fromRGB(90, 140, 60),
		},
		W3 = { -- charger
			Role = "Charger",
			MaxHealth = 50, -- doc
			Damage = 20, -- doc
			AttackInterval = 3, -- tuning-v1
			MoveSpeedScale = 0.8, -- doc
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 4, -- tuning-v1 (hit box at the end of the charge)
			AttackWindup = 0.1, -- tuning-v1
			ChargeTelegraphSeconds = 0.8, -- tuning-v1
			ChargeSpeedScale = 1.7, -- doc
			ChargeDistance = 20, -- tuning-v1
			ChargeTriggerRange = 18, -- tuning-v1
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true, -- tuning-v1 §0 (split from CanBeStaggered)
			BodySize = Vector3.new(2.4, 2.4, 3.2), -- creature-notes-v1: kept
			AttackOrigin = Vector3.new(0, 0, 1.6), -- rule 2: the charge hits from the horns; behind it is safe
			HeadSize = 1.4,
			Color = Color3.fromRGB(170, 110, 40),
		},
		W4 = { -- flyer
			Role = "Flyer",
			MaxHealth = 45, -- doc
			Damage = 14, -- doc
			AttackInterval = 3, -- tuning-v1 (= DiveCooldown)
			MoveSpeedScale = 1.35, -- doc
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 4, -- tuning-v1 (dive impact radius)
			AttackWindup = 0.6, -- tuning-v1 (dive time)
			HoverHeight = 10, -- DANA: must stay <= 12 above the surface (inside the tank hook range)
			DiveCooldown = 3, -- tuning-v1
			PostDiveLowSeconds = 1.5, -- DANA: melee-only parties can hit it after each dive
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true, -- tuning-v1 §0 (split from CanBeStaggered)
			BodySize = Vector3.new(1.2, 2.6, 1.1), -- creature-notes-v1: the figure only (was 2.6 x 1 x 2; 2.6 wide is wingspan)
			HeadSize = 1,
			Color = Color3.fromRGB(80, 80, 140),
		},
		W5 = { -- splitter
			Role = "Splitter",
			MaxHealth = 90, -- doc
			Damage = 14, -- doc
			AttackInterval = 1.4, -- tuning-v1
			MoveSpeedScale = 0.95, -- doc
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 4.5, -- tuning-v1
			AttackWindup = MELEE_WINDUP,
			SplitInto = { Type = "W5Half", CountByPlayers = { 1, 2 } }, -- doc: 2; MAX 17.11: solo 1 (rooted archer lost W5 3/3)
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true, -- tuning-v1 §0 (split from CanBeStaggered)
			BodySize = Vector3.new(1.4, 1.7, 3), -- creature-notes-v1 (was 2.6 cube); quills and tail are visual
			HeadSize = 1.4,
			Color = Color3.fromRGB(120, 50, 130),
		},
		W5Half = { -- splitter half (not a wave of its own)
			Role = "SwarmBiter",
			MaxHealth = 30, -- doc
			Damage = 8, -- doc
			AttackInterval = 0.9, -- tuning-v1
			MoveSpeedScale = 1.2, -- doc
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 4, -- tuning-v1
			AttackWindup = 0.25, -- tuning-v1
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true, -- tuning-v1 §0 (split from CanBeStaggered)
			BodySize = Vector3.new(1.6, 1.6, 1.6),
			HeadSize = 1,
			Color = Color3.fromRGB(150, 80, 160),
		},
		W6 = { -- armored
			Role = "Armored",
			MaxHealth = 120, -- doc
			Damage = 18, -- doc
			AttackInterval = 1.8, -- tuning-v1
			MoveSpeedScale = 0.65, -- doc
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 5, -- tuning-v1
			AttackWindup = MELEE_WINDUP,
			ArmorPercent = 0.7, -- bug hunt 6.12: 0.85 left Lv13 hits at 2 dmg in Frostfang (doc 0.85)
			ArmorBreaksOnCharged = true, -- doc
			CanBeGrabbed = true,
			CanBeStaggered = true, -- tuning-v1 §0: W6 stumbles (so the mage's cold can freeze it)...
			CanBeKnockedDown = false, -- ...but never goes down
			BodySize = Vector3.new(2, 2.2, 3.6), -- creature-notes-v1: narrow and long (was 3.4 cube)
			HeadSize = 1.8,
			Color = Color3.fromRGB(90, 90, 95),
		},
		W7 = { -- grabber
			Role = "Grabber",
			MaxHealth = 80, -- doc
			Damage = 8, -- doc: per second while holding
			AttackInterval = 6, -- tuning-v1 (time between grab attempts)
			MoveSpeedScale = 0.9, -- doc
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 4.5, -- tuning-v1
			AttackWindup = 0.5, -- tuning-v1
			HoldSeconds = 3, -- doc
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true, -- tuning-v1 §0 (split from CanBeStaggered)
			BodySize = Vector3.new(2.4, 2.8, 1.6), -- creature-notes-v1: hunched (was 2.4 x 3 x 2.4)
			AttackOrigin = Vector3.new(0, 0.4, 0.8), -- rule 2: the 4.5 reach is ARM length, from the body front
			HeadSize = 1.4,
			Color = Color3.fromRGB(60, 110, 100),
		},
		W8 = { -- buffer
			Role = "Buffer",
			MaxHealth = 90, -- doc
			Damage = 10, -- doc
			AttackInterval = 2, -- tuning-v1
			MoveSpeedScale = 0.8, -- doc
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 4.5, -- tuning-v1
			AttackWindup = MELEE_WINDUP,
			AuraShieldPercent = 0.5, -- doc
			AuraRadius = 15, -- doc
			AuraAffectsOwnTypeOnly = true, -- doc (0cd2acb)
			-- stage1-solo-balance (Orel yes 18.11), all player counts: a direct CHARGED hit on a buffer
			-- turns ITS OWN aura off for AuraBreakSeconds (once, no refresh); the hit lands in full.
			AuraBreaksOnCharged = true,
			AuraBreakSeconds = 3,
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true, -- tuning-v1 §0 (split from CanBeStaggered)
			BodySize = Vector3.new(2.4, 3.2, 2.4),
			HeadSize = 1.6,
			Color = Color3.fromRGB(200, 190, 90),
		},
		W9 = { -- elite brute
			Role = "Elite",
			MaxHealth = 300, -- doc
			Damage = 32, -- doc
			AttackInterval = 2.5, -- tuning-v1
			MoveSpeedScale = 0.9, -- doc
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 6, -- tuning-v1
			AttackWindup = 0.6, -- tuning-v1
			GuardPercent = 0.6, -- doc: blocks 60% from the front
			GuardArcDegrees = 120,
			GuardBreakOnChargedSeconds = 2, -- MAX 17.11 (QUINN Stage 1; tunable): bait an attack, break the guard -- tuning-v1
			CanBeGrabbed = true,
			CanBeStaggered = false, -- tuning-v1
			CanBeKnockedDown = false, -- tuning-v1 §0 (split from CanBeStaggered)
			BodySize = Vector3.new(3.4, 1.4, 3.4), -- creature-notes-v1: low and wide (was 3.6 x 4.6 x 3)
			AttackOrigin = Vector3.new(0, 0, 1.7), -- rule 2: the 6 reach comes from the mouth
			Leap = { -- MAX 17.11 (creature-notes-v1 last item); all BOB PLACEHOLDER starting values
				MinRange = 8,
				MaxRange = 18,
				TellSeconds = 0.8, -- DANA balance (mage-signature §8, MAX 17.11): was 0.6
				MaxDistance = 18,
				Height = 5,
				FlightSeconds = 0.5,
				ImpactSize = Vector3.new(7, 3, 7),
				Damage = 20,
				KnockdownSeconds = 1,
				Cooldown = 8,
				WaitSeconds = 6,
			},
			HeadSize = 2,
			Color = Color3.fromRGB(110, 30, 30),
		},
		W10 = { -- boss, three phases (boss-phases-v1, Orel yes 20.11). AttackWindup stays 0.8 in EVERY phase
			Role = "Boss",
			MaxHealth = 1500, -- doc
			Damage = 25, -- doc
			AttackInterval = 2.5, -- tuning-v1
			MoveSpeedScale = 0.7, -- doc
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 8, -- tuning-v1
			AttackWindup = 0.8, -- tuning-v1
			CanBeGrabbed = false, -- doc
			CanBeStaggered = false, -- tuning-v1
			CanBeKnockedDown = false, -- tuning-v1 §0 (split from CanBeStaggered)
			-- Phase 2's leap (W9's mechanic; present from spawn, the phase opens it). WaitSeconds MUST be 0:
			-- anything else freezes the boss in phase 1 while it cannot leap (boss-phases-v1).
			Leap = {
				MinRange = 10, -- boss-phases-v1
				-- 24 -> 30 (DANA archer-kite-fix-options option 1, Orel yes 2.12): every tool the boss
				-- had stopped at 24 studs while it walks at 0.7 (11.2 vs an archer's 16.8), so anyone
				-- who kept walking past 24 could not be touched at all. The tell is NOT shortened and
				-- the walk speed is NOT changed. NOTE: FlightSeconds stays 0.6, so the longest leap now
				-- covers 30 studs in that time instead of 24 - the same warning, a faster flight.
				MaxRange = 30,
				TellSeconds = 0.8, -- the shared tell, do not shorten
				MaxDistance = 30,
				Height = 7, -- boss-phases-v1
				FlightSeconds = 0.6, -- boss-phases-v1
				ImpactSize = Vector3.new(12, 6, 12), -- boss-phases-v1
				Damage = 25, -- boss-phases-v1: = its swing (the lesson is "move")
				KnockdownSeconds = 1, -- boss-phases-v1
				Cooldown = 8, -- boss-phases-v1
				WaitSeconds = 0, -- boss-phases-v1: MUST be 0 (see above)
			},
			-- Phase 3's charge (W3's shape, its own action). Leap is checked first: with both ready the
			-- leap wins and the charge covers the band while the leap cools down (deliberate).
			Charge = {
				TelegraphSeconds = 0.9, -- boss-phases-v1 (W3 0.8)
				-- = ~1.54x walk (16 x MoveSpeedScale 0.7 x 2.2), 30 studs in ~1.2 s. NOTE: coupled to
				-- MoveSpeedScale; changing the walk speed changes the charge (W3's charge has no such coupling)
				SpeedScale = 2.2, -- boss-phases-v1
				Distance = 30, -- boss-phases-v1
				MinRange = 12, -- boss-phases-v1: no point-blank charge after a parry push (4 / 6 studs)
				-- 24 -> 30, with the same reason as the leap above. Internally consistent: the charge
				-- already TRAVELS 30 studs (Distance), so the band it opens in now matches its reach.
				MaxRange = 30,
				Damage = 25, -- boss-phases-v1
				Cooldown = 10, -- boss-phases-v1
			},
			-- Ranged poke (DANA archer-kite 2.12, Orel yes): the boss's other three tools all commit to
			-- a point and arrive late, so 15 attacks missed a moving archer and safety never moved
			-- even after the reach went to 30. This one is a lock-on ray like the spitter's spit: it
			-- lands where the target is, and the 0.7 s tell is the whole windup.
			-- DELIBERATELY NOT PHASE-GATED, unlike the leap (66%) and the charge (33%): in phase 1 the
			-- boss has only its 8-stud swing, which is exactly where the free ride was. Gating it
			-- would fix two thirds of the fight again, which is what the reach change already did.
			-- TUNED DOWN after QUINN's first run (MAX 2.12): at 13 every 3.5 s, 9 of 13 pokes landed
			-- and the kiting archer was DOWN at 40 s - 0 risk became a short fight. 8 every 5 s is
			-- about 1.6 damage a second, so standing exposed costs roughly a minute of a level-5
			-- archer's health: enough that distance is not free, slow enough that breaking line of
			-- sight at the dais pillar is the skill rather than a reflex. The tell did not change.
			-- ROUND 4 (DANA archer-kite-fix-options.md, 3.12): the reach now matches the archer's
			-- charged shot (90), so the 41-60 ring where she stood safe at 40 is closed - standing
			-- off is no longer free anywhere in the room. Damage went down in the same change: 5
			-- every 8 s at the measured ~80% hit rate is ~0.5 a second, about 80 of her 90 HP over
			-- a 164 s fight. Standing exposed now costs her almost everything instead of killing
			-- her, and one pillar cycle or one potion buys the margin. W19 untouched (stage 2 frozen).
			Ranged = {
				MinRange = 10, -- inside this it swings (AttackRange 8) or closes
				MaxRange = 90, -- was 40: the archer's charged-shot range
				TellSeconds = 0.7,
				Damage = 5, -- was 8 (and 13 before that): see above
				Cooldown = 8, -- was 5 (and 3.5 before that)
			},
			GapCloseMaxRise = 3, -- BOB, tunable (QUINN fix/boss-dais-reach: the room-4 dais is 5 up; stairs are 1 per step)
			Phases = {
				{ AtFraction = 0.66, PauseSeconds = 1.0, EnableLeap = true }, -- phase 2
				{ AtFraction = 0.33, PauseSeconds = 1.0, EnableCharge = true, AttackInterval = 2.0 }, -- phase 3
			} :: { CreaturePhase },
			BodySize = Vector3.new(6, 5.5, 4.5), -- creature-notes-v1 (was 6 x 8 x 5)
			HeadSize = 3,
			Color = Color3.fromRGB(40, 60, 40),
		},

		-- ── STAGE 2 (docs/concept/stage2-v1.md, Nir 24.11 "build it"). PROPOSAL numbers, tune after a playtest.
		-- Tougher cousins of the stage 1 slots that COMBINE mechanics players already learned (guard on a
		-- spitter, a leap on a charger or grabber, a charge on an armored one, a buffer that shields
		-- everyone). Until NOVA / ARI make their own models they wear their stage 1 cousin's model
		-- (ModelSwapConfig.CreatureVisualOf), bigger, because the model fits the bigger BodySize.
		W11 = { -- ember swarm: faster, tougher biters
			Role = "SwarmBiter",
			MaxHealth = 40,
			Damage = 12,
			AttackInterval = 0.8, -- >= windup 0.25 + 0.1 + recovery 0.4
			MoveSpeedScale = 1.35,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 4,
			AttackWindup = 0.25,
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true,
			BodySize = Vector3.new(2, 2, 3),
			HeadSize = 1.2,
			Color = Color3.fromRGB(220, 90, 40),
		},
		W12 = { -- shield spitter: a spitter with a front guard (flank it, or break the guard with a charged hit)
			Role = "Spitter",
			MaxHealth = 55,
			Damage = 15,
			AttackInterval = 2.2,
			MoveSpeedScale = 0.55,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 50, -- inside every stage 2 room's fog (FogEnd >= 120)
			AttackWindup = 0.6,
			PreferredRange = 30,
			GuardPercent = 0.6,
			GuardArcDegrees = 120,
			GuardBreakOnChargedSeconds = 2.5,
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true,
			BodySize = Vector3.new(1.9, 2.2, 3),
			AttackOrigin = Vector3.new(0, 0.6, 1.2),
			HeadSize = 1.6,
			Color = Color3.fromRGB(70, 170, 150),
		},
		W13 = { -- leaping charger: leaps in from far, charges from mid range
			Role = "Charger",
			MaxHealth = 80,
			Damage = 22,
			AttackInterval = 3,
			MoveSpeedScale = 0.85,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 4,
			AttackWindup = 0.1,
			ChargeTelegraphSeconds = 0.8,
			ChargeSpeedScale = 1.8,
			ChargeDistance = 22,
			ChargeTriggerRange = 18,
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true,
			BodySize = Vector3.new(2.8, 2.8, 3.8),
			AttackOrigin = Vector3.new(0, 0, 1.9),
			Leap = {
				MinRange = 20, -- beyond the charge's trigger range: far = leap, mid = charge
				MaxRange = 32,
				TellSeconds = 0.8, -- the shared tell
				MaxDistance = 30,
				Height = 6,
				FlightSeconds = 0.6,
				ImpactSize = Vector3.new(8, 4, 8),
				Damage = 18,
				KnockdownSeconds = 1,
				Cooldown = 9,
				WaitSeconds = 0, -- never waits: walks while the leap cools down
			},
			GapCloseMaxRise = 4,
			HeadSize = 1.6,
			Color = Color3.fromRGB(200, 120, 30),
		},
		W14 = { -- storm flyer: tougher, dives more often
			Role = "Flyer",
			MaxHealth = 60,
			Damage = 16,
			AttackInterval = 2.6,
			MoveSpeedScale = 1.45,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 4.5,
			AttackWindup = 0.6,
			HoverHeight = 10, -- <= MaxHoverHeight (tank hook range)
			DiveCooldown = 2.6,
			PostDiveLowSeconds = 1.2,
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true,
			BodySize = Vector3.new(1.4, 3, 1.3),
			HeadSize = 1.1,
			Color = Color3.fromRGB(110, 110, 200),
		},
		W15 = { -- juggernaut: armored (charged hits break the armor) and it charges
			Role = "Armored",
			MaxHealth = 200,
			Damage = 22,
			AttackInterval = 2,
			MoveSpeedScale = 0.7,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 5.5,
			AttackWindup = MELEE_WINDUP,
			ArmorPercent = 0.85,
			ArmorBreaksOnCharged = true,
			Charge = { -- 16 x 0.7 x 2.6 = ~29 studs/s: 24 studs in ~0.8 s after a 1 s tell
				TelegraphSeconds = 1.0,
				SpeedScale = 2.6,
				Distance = 24,
				MinRange = 10,
				MaxRange = 22,
				Damage = 24,
				Cooldown = 9,
			},
			GapCloseMaxRise = 3,
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = false,
			BodySize = Vector3.new(2.4, 2.6, 4.3),
			HeadSize = 2,
			Color = Color3.fromRGB(120, 110, 100),
		},
		W16 = { -- warden: a buffer that shields EVERY creature near it (not only its own kind)
			Role = "Buffer",
			MaxHealth = 110,
			Damage = 12,
			AttackInterval = 2,
			MoveSpeedScale = 0.8,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 4.5,
			AttackWindup = MELEE_WINDUP,
			AuraShieldPercent = 0.4,
			AuraRadius = 18,
			AuraAffectsOwnTypeOnly = false,
			AuraBreaksOnCharged = true,
			AuraBreakSeconds = 3,
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true,
			BodySize = Vector3.new(2.8, 3.6, 2.8),
			HeadSize = 1.8,
			Color = Color3.fromRGB(240, 210, 110),
		},
		W17 = { -- crusher: a grabber that leaps in first
			Role = "Grabber",
			MaxHealth = 140,
			Damage = 11, -- per second while holding
			AttackInterval = 5,
			MoveSpeedScale = 1.0,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 5,
			AttackWindup = 0.5,
			HoldSeconds = 3,
			Leap = {
				MinRange = 12,
				MaxRange = 24,
				TellSeconds = 0.8,
				MaxDistance = 24,
				Height = 5,
				FlightSeconds = 0.5,
				ImpactSize = Vector3.new(6, 3, 6),
				Damage = 14,
				KnockdownSeconds = 0.5, -- short: the grab should still be dodgeable after it
				Cooldown = 10,
				WaitSeconds = 0,
			},
			GapCloseMaxRise = 4,
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true,
			BodySize = Vector3.new(2.9, 3.4, 2),
			AttackOrigin = Vector3.new(0, 0.5, 1),
			HeadSize = 1.7,
			Color = Color3.fromRGB(40, 140, 120),
		},
		W18 = { -- champion: W9's guard and leap, and from half health a charge and faster swings
			Role = "Elite",
			MaxHealth = 420,
			Damage = 30,
			AttackInterval = 2.2,
			MoveSpeedScale = 0.95,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 6,
			AttackWindup = 0.6,
			GuardPercent = 0.6,
			GuardArcDegrees = 120,
			GuardBreakOnChargedSeconds = 2,
			CanBeGrabbed = true,
			CanBeStaggered = false,
			CanBeKnockedDown = false,
			BodySize = Vector3.new(4, 1.7, 4),
			AttackOrigin = Vector3.new(0, 0, 2),
			Leap = {
				MinRange = 8,
				MaxRange = 20,
				TellSeconds = 0.8,
				MaxDistance = 20,
				Height = 5,
				FlightSeconds = 0.5,
				ImpactSize = Vector3.new(8, 3, 8),
				Damage = 22,
				KnockdownSeconds = 1,
				Cooldown = 7,
				WaitSeconds = 3, -- waits on the high spot a little, then walks
			},
			Charge = {
				TelegraphSeconds = 0.9,
				SpeedScale = 2.4,
				Distance = 26,
				MinRange = 12,
				MaxRange = 24,
				Damage = 26,
				Cooldown = 10,
			},
			Phases = {
				{ AtFraction = 0.5, PauseSeconds = 0.8, EnableCharge = true, AttackInterval = 1.8 },
			} :: { CreaturePhase },
			HeadSize = 2.2,
			Color = Color3.fromRGB(150, 30, 60),
		},
		W19 = { -- stage 2 boss: leaps from the start; 66%: charge + calls an ember swarm; 33%: faster + calls leapers
			Role = "Boss",
			MaxHealth = 2000, -- balance pass 24.11: was 2200 (2 players had ~1760 boss HP each vs stage 1's 1200)
			Damage = 30,
			AttackInterval = 2.3,
			MoveSpeedScale = 0.75,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 9,
			AttackWindup = 0.8, -- the shared boss tell, every phase
			CanBeGrabbed = false,
			CanBeStaggered = false,
			CanBeKnockedDown = false,
			Leap = { -- open from spawn (no phase opens it); WaitSeconds MUST be 0 for a boss (see W10)
				MinRange = 12,
				MaxRange = 26,
				TellSeconds = 0.8,
				MaxDistance = 26,
				Height = 8,
				FlightSeconds = 0.65,
				ImpactSize = Vector3.new(13, 6, 13),
				Damage = 28,
				KnockdownSeconds = 1,
				Cooldown = 9,
				WaitSeconds = 0,
			},
			Charge = { -- 16 x 0.75 x 2.2 = ~26 studs/s
				TelegraphSeconds = 0.9,
				SpeedScale = 2.2,
				Distance = 32,
				MinRange = 12,
				MaxRange = 26,
				Damage = 28,
				Cooldown = 9,
			},
			GapCloseMaxRise = 3,
			Phases = {
				{
					AtFraction = 0.66,
					PauseSeconds = 1.2,
					EnableCharge = true,
					Summon = { Type = "W11", CountByPlayers = { 2, 3, 4, 4 } },
				},
				{
					AtFraction = 0.33,
					PauseSeconds = 1.2,
					AttackInterval = 1.7,
					Summon = { Type = "W13", CountByPlayers = { 1, 2, 2, 3 } },
				},
			} :: { CreaturePhase },
			BodySize = Vector3.new(7, 6.5, 5.4),
			HeadSize = 3.5,
			Color = Color3.fromRGB(90, 30, 20),
		},

		-- ── STAGE 3 (docs/concept/stage3-outline.md, Nir 24.11 "build it"). PROPOSAL numbers. New
		-- abilities (Stage3Abilities): OnDeathBlast, HealPulse, Blink, Mortar, Spawner; the twin bosses
		-- share a PartnerGroup and Enrage when the other dies (CreatureService).
		W20 = { -- ember bomb: explodes a second after it dies (kill it away from friends)
			Role = "SwarmBiter",
			MaxHealth = 45,
			Damage = 10,
			AttackInterval = 0.9,
			MoveSpeedScale = 1.3,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 4,
			AttackWindup = 0.25,
			OnDeathBlast = { TellSeconds = 1.0, Radius = 7, Damage = 25 },
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true,
			BodySize = Vector3.new(2, 2, 2.4),
			HeadSize = 1.2,
			Color = Color3.fromRGB(255, 80, 30),
		},
		W21 = { -- mender: weak shots, heals every other creature near it
			Role = "Spitter",
			MaxHealth = 90,
			Damage = 8,
			AttackInterval = 2.5,
			MoveSpeedScale = 0.6,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 40,
			AttackWindup = 0.6,
			PreferredRange = 30,
			HealPulse = { IntervalSeconds = 3, Radius = 20, Amount = 25 },
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true,
			BodySize = Vector3.new(1.8, 2.4, 2.4),
			AttackOrigin = Vector3.new(0, 0.6, 1),
			HeadSize = 1.4,
			Color = Color3.fromRGB(90, 220, 120),
		},
		W22 = { -- shade: vanishes and reappears behind its target (don't stand still)
			Role = "SwarmBiter",
			MaxHealth = 90,
			Damage = 18,
			AttackInterval = 1.4,
			MoveSpeedScale = 1.1,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 4.5,
			AttackWindup = 0.4,
			Blink = { Mode = "Behind", Cooldown = 7, TellSeconds = 0.7, MinRange = 10, MaxRange = 45, Distance = 4 },
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true,
			BodySize = Vector3.new(1.6, 2.2, 2.8),
			HeadSize = 1.3,
			Color = Color3.fromRGB(80, 50, 120),
		},
		W23 = { -- mortar: lobs shells at a marked circle from far away
			Role = "Spitter",
			MaxHealth = 80,
			Damage = 10,
			AttackInterval = 2.5,
			MoveSpeedScale = 0.5,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 30,
			AttackWindup = 0.6,
			PreferredRange = 26,
			Mortar = { Cooldown = 5, Range = 80, Radius = 6, DelaySeconds = 1.5, Damage = 22 },
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true,
			BodySize = Vector3.new(2.6, 2.6, 2.6),
			HeadSize = 1.6,
			Color = Color3.fromRGB(150, 120, 80),
		},
		W24 = { -- bulwark: a wide, strong front guard (go around it, or break it)
			Role = "Elite",
			MaxHealth = 220,
			Damage = 20,
			AttackInterval = 2,
			MoveSpeedScale = 0.7,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 5,
			AttackWindup = MELEE_WINDUP,
			GuardPercent = 0.85,
			GuardArcDegrees = 160,
			GuardBreakOnChargedSeconds = 3,
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = false,
			BodySize = Vector3.new(2.6, 2.6, 4),
			HeadSize = 1.9,
			Color = Color3.fromRGB(100, 100, 120),
		},
		W25 = { -- brood mother: slow and big, keeps hatching broodlings until it dies
			Role = "Elite",
			MaxHealth = 300,
			Damage = 20,
			AttackInterval = 2.2,
			MoveSpeedScale = 0.5,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 6,
			AttackWindup = 0.6,
			GuardPercent = 0.3,
			GuardArcDegrees = 90,
			GuardBreakOnChargedSeconds = 2,
			Spawner = { Type = "W26", IntervalSeconds = 6, PerPulse = 2, MaxAlive = 4 },
			CanBeGrabbed = false,
			CanBeStaggered = false,
			CanBeKnockedDown = false,
			BodySize = Vector3.new(4.4, 2, 4.4),
			AttackOrigin = Vector3.new(0, 0, 2.2),
			HeadSize = 2.2,
			Color = Color3.fromRGB(120, 60, 90),
		},
		W26 = { -- broodling (hatched by W25, not a wave of its own)
			Role = "SwarmBiter",
			MaxHealth = 18,
			Damage = 6,
			AttackInterval = 0.8,
			MoveSpeedScale = 1.4,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 3.5,
			AttackWindup = 0.25,
			CanBeGrabbed = true,
			CanBeStaggered = true,
			CanBeKnockedDown = true,
			BodySize = Vector3.new(1.2, 1.2, 1.6),
			HeadSize = 0.8,
			Color = Color3.fromRGB(170, 90, 130),
		},
		W27 = { -- twin 1, "Ashblade": melee, leaps and charges; enrages when the Seer dies
			Role = "Boss",
			MaxHealth = 1200, -- balance pass 24.11: was 1400 (twins together ~1920 HP per player at 2)
			Damage = 28,
			AttackInterval = 2.2,
			MoveSpeedScale = 0.85,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 8,
			AttackWindup = 0.8,
			CanBeGrabbed = false,
			CanBeStaggered = false,
			CanBeKnockedDown = false,
			Leap = {
				MinRange = 12,
				MaxRange = 24,
				TellSeconds = 0.8,
				MaxDistance = 24,
				Height = 7,
				FlightSeconds = 0.6,
				ImpactSize = Vector3.new(11, 5, 11),
				Damage = 24,
				KnockdownSeconds = 1,
				Cooldown = 9,
				WaitSeconds = 0,
			},
			Charge = {
				TelegraphSeconds = 0.9,
				SpeedScale = 2,
				Distance = 28,
				MinRange = 12,
				MaxRange = 24,
				Damage = 26,
				Cooldown = 10,
			},
			GapCloseMaxRise = 3,
			PartnerGroup = "Twins",
			Enrage = { SpeedScale = 1.3, DamageScale = 1.4, AttackInterval = 1.5, PauseSeconds = 1.2 },
			BodySize = Vector3.new(5, 5.5, 4),
			HeadSize = 2.8,
			Color = Color3.fromRGB(70, 60, 60),
		},
		W28 = { -- twin 2, "Cinder Seer": stays far, mortars, blinks AWAY when you get close;
			-- enrages when Ashblade dies. Role Spitter (ranged), so the boss-wave timeout rule follows Ashblade.
			Role = "Spitter",
			MaxHealth = 850, -- balance pass 24.11: was 1000
			Damage = 18,
			AttackInterval = 2,
			MoveSpeedScale = 0.7,
			AggroRange = AGGRO,
			LeashRange = LEASH,
			AttackRange = 55,
			AttackWindup = 0.7,
			PreferredRange = 35,
			Mortar = { Cooldown = 4, Range = 80, Radius = 8, DelaySeconds = 1.4, Damage = 24 },
			Blink = { Mode = "Away", Cooldown = 9, TellSeconds = 0.8, MinRange = 0, MaxRange = 9, Distance = 28 },
			PartnerGroup = "Twins",
			Enrage = { SpeedScale = 1.2, DamageScale = 1.3, AttackInterval = 1.4, PauseSeconds = 1.2 },
			CanBeGrabbed = false,
			CanBeStaggered = false,
			CanBeKnockedDown = false,
			BodySize = Vector3.new(3, 5, 3),
			AttackOrigin = Vector3.new(0, 1.5, 1.2),
			HeadSize = 2.2,
			Color = Color3.fromRGB(200, 90, 40),
		},
	} :: { [string]: CreatureType },

	-- Ordered: Waves[1]..Waves[30] (stage 1 = 1-10, stage 2 = 11-20, stage 3 = 21-30). Room = which room the wave is fought in.
	Waves = {
		{
			Room = 1,
			IsMilestone = true,
			SpawnGroups = {
				{
					Type = "W1",
					CountByPlayers = { 4, 9, 12, 15 }, -- solo 6 -> 4 (MAX 17.11, QUINN Stage 1; tunable)
					-- solo 1.0 = 16, strictly slower than the archer's 16.8; 2+ players keep W1's 1.25
					-- (two entries: with one, "above the end = last entry" would slow every count).
					MoveSpeedScaleByPlayers = { 1.0, 1.25 },
					SpawnPointTag = "Ring",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0,
				},
			},
		},
		{
			Room = 1,
			IsMilestone = false,
			SpawnGroups = {
				{
					Type = "W2",
					CountByPlayers = { 3, 7, 9, 11 }, -- solo 5 -> 3 (MAX 17.11, QUINN Stage 1; tunable)
					SpawnPointTag = "Far",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0,
				},
			},
		},
		{
			Room = 1,
			IsMilestone = false,
			SpawnGroups = {
				{
					Type = "W3",
					CountByPlayers = { 3, 7, 9, 11 }, -- solo 5 -> 3 (MAX 17.11, QUINN: solo archer and tank lost 4/4 and 2/2; tunable)
					SpawnPointTag = "Ring",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0,
				},
			},
		},
		{
			Room = 2,
			IsMilestone = true,
			SpawnGroups = {
				{
					Type = "W4",
					CountByPlayers = { 3, 7, 8, 10 }, -- solo 5 -> 3 (MAX 17.11, QUINN: solo archer lost wave 4; tunable)
					SpawnPointTag = "Air",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0,
				},
			},
		},
		{
			Room = 2,
			IsMilestone = false,
			SpawnGroups = {
				{
					Type = "W5",
					CountByPlayers = { 1, 4, 5, 6 }, -- solo 3 -> 2 -> 1 (MAX 17.11: solo archer loses the DPS race vs two 90-HP chasers; tunable)
					SpawnPointTag = "Ring",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0,
				},
			},
		},
		{
			Room = 2,
			IsMilestone = false,
			SpawnGroups = {
				{
					Type = "W6",
					CountByPlayers = { 1, 4, 4, 5 }, -- solo 3 -> 2 (MAX 17.11) -> 1 (stage1-solo-balance round 2, Orel yes; tunable)
					SpawnPointTag = "Far",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.4,
				},
			},
		},
		{
			Room = 3,
			IsMilestone = true,
			SpawnGroups = {
				{
					Type = "W7",
					CountByPlayers = { 3, 4, 4, 5 },
					SpawnPointTag = "Edge",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.4,
				},
			},
		},
		{
			Room = 3,
			IsMilestone = false,
			SpawnGroups = {
				{
					Type = "W8", -- pure wave: buffers shield each other (doc 0cd2acb)
					CountByPlayers = { 2, 4, 4, 5 }, -- solo 3 -> 2 (stage1-solo-balance, Orel yes 18.11)
					SpawnPointTag = "Far",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.4,
				},
				{
					Type = "W1",
					CountByPlayers = { 6, 8, 10, 12 },
					SpawnPointTag = "Ring",
					DelaySeconds = 1,
					HealthScalePerExtraPlayer = 0,
					OnlyIfMixed = true, -- W1 escort only when MixedWaves (Q2 = B)
				},
			},
		},
		{
			Room = 3,
			IsMilestone = false,
			SpawnGroups = {
				{
					Type = "W9",
					CountByPlayers = { 1, 2, 3, 3 }, -- solo 2 -> 1 (stage1-solo-balance, Orel yes 18.11)
					SpawnPointTag = "High", -- waits on the high level, then leaps in
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.4,
					MaxHealthByPlayers = { 150 }, -- solo only (docs/concept/w9-warrior-solo.md: 200, then 180, then 150 per DANA 4.12); 2+ unchanged
				},
			},
		},
		{
			Room = 4,
			IsMilestone = true,
			SpawnGroups = {
				{
					Type = "W10",
					CountByPlayers = { 1 },
					MaxHealthByPlayers = { 350 }, -- solo only (was 600, then 500, then 400; DANA 4.12; docs/concept/w10-warrior-solo.md, MAX yes); 2+ = 1500 scaled. If too hard: 500, then 400 (boss-phases-v1)
					SpawnPointTag = "Center",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.6,
				},
			},
		},

		-- ── STAGE 2: waves 11-20, rooms 5-8 (WaveConfig.Stages[2]). Mixed waves on purpose: each wave
		-- pairs a new creature with one the players already know. CountByPlayers = { solo, 2, 3, 4 }.
		{
			Room = 5,
			IsMilestone = true,
			SpawnGroups = {
				{
					Type = "W11",
					CountByPlayers = { 6, 10, 13, 16 },
					SpawnPointTag = "Ring",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0,
				},
			},
		},
		{
			Room = 5,
			IsMilestone = false,
			SpawnGroups = {
				{
					Type = "W12",
					CountByPlayers = { 2, 5, 6, 7 },
					SpawnPointTag = "Far",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.2,
				},
				{
					Type = "W11",
					CountByPlayers = { 3, 5, 6, 8 },
					SpawnPointTag = "Ring",
					DelaySeconds = 4,
					HealthScalePerExtraPlayer = 0,
				},
			},
		},
		{
			Room = 5,
			IsMilestone = false,
			SpawnGroups = {
				{
					Type = "W13",
					CountByPlayers = { 2, 4, 5, 6 },
					SpawnPointTag = "Ring",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.3,
				},
				{
					Type = "W12",
					CountByPlayers = { 1, 2, 3, 3 },
					SpawnPointTag = "Far",
					DelaySeconds = 6,
					HealthScalePerExtraPlayer = 0.2,
				},
			},
		},
		{
			Room = 6,
			IsMilestone = true,
			SpawnGroups = {
				{
					Type = "W14",
					CountByPlayers = { 3, 6, 7, 8 },
					SpawnPointTag = "Air",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.2,
				},
				{
					Type = "W11",
					CountByPlayers = { 0, 4, 5, 6 },
					SpawnPointTag = "Ring",
					DelaySeconds = 5,
					HealthScalePerExtraPlayer = 0,
				},
			},
		},
		{
			Room = 6,
			IsMilestone = false,
			SpawnGroups = {
				{
					Type = "W15",
					CountByPlayers = { 1, 2, 3, 4 }, -- balance pass 24.11: was 1,3,4,4
					SpawnPointTag = "Ring",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.4,
				},
				{
					Type = "W12",
					CountByPlayers = { 1, 3, 3, 4 },
					SpawnPointTag = "Far",
					DelaySeconds = 3,
					HealthScalePerExtraPlayer = 0.2,
				},
			},
		},
		{
			Room = 6,
			IsMilestone = false,
			SpawnGroups = {
				{
					Type = "W16",
					CountByPlayers = { 2, 3, 3, 4 },
					SpawnPointTag = "Edge",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.4,
				},
				{
					Type = "W11",
					CountByPlayers = { 4, 8, 10, 12 },
					SpawnPointTag = "Ring",
					DelaySeconds = 1,
					HealthScalePerExtraPlayer = 0,
				},
				{
					Type = "W13",
					CountByPlayers = { 0, 2, 2, 3 },
					SpawnPointTag = "Ring",
					DelaySeconds = 8,
					HealthScalePerExtraPlayer = 0.3,
				},
			},
		},
		{
			Room = 7,
			IsMilestone = true,
			SpawnGroups = {
				{
					Type = "W17",
					CountByPlayers = { 2, 3, 4, 4 },
					SpawnPointTag = "Edge",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.4,
				},
				{
					Type = "W14",
					CountByPlayers = { 1, 3, 4, 5 },
					SpawnPointTag = "Air",
					DelaySeconds = 5,
					HealthScalePerExtraPlayer = 0.2,
				},
			},
		},
		{
			Room = 7,
			IsMilestone = false,
			SpawnGroups = {
				{
					Type = "W18",
					CountByPlayers = { 1, 1, 2, 2 },
					SpawnPointTag = "High",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.5,
				},
				{
					Type = "W11",
					CountByPlayers = { 2, 6, 8, 10 }, -- balance pass 24.11: solo 3 -> 2 (with the Champion)
					SpawnPointTag = "Ring",
					DelaySeconds = 3,
					HealthScalePerExtraPlayer = 0,
				},
			},
		},
		{
			Room = 7,
			IsMilestone = false,
			SpawnGroups = { -- the gauntlet: one of each, arriving in turns
				{
					Type = "W15",
					CountByPlayers = { 1, 2, 2, 3 },
					SpawnPointTag = "Far",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.4,
				},
				{
					Type = "W16",
					CountByPlayers = { 1, 2, 2, 3 },
					SpawnPointTag = "Edge",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.4,
				},
				{
					Type = "W13",
					CountByPlayers = { 1, 3, 3, 4 },
					SpawnPointTag = "Ring",
					DelaySeconds = 5,
					HealthScalePerExtraPlayer = 0.3,
				},
				{
					Type = "W12",
					CountByPlayers = { 1, 2, 3, 3 },
					SpawnPointTag = "Far",
					DelaySeconds = 10,
					HealthScalePerExtraPlayer = 0.2,
				},
			},
		},
		{
			Room = 8,
			IsMilestone = true,
			SpawnGroups = {
				{
					Type = "W19",
					CountByPlayers = { 1 },
					MaxHealthByPlayers = { 900 }, -- solo (Studio tests); 2+ players = 2200 scaled
					SpawnPointTag = "Center",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.6,
				},
			},
		},

		-- ── STAGE 3: waves 21-30, rooms 9-12 (WaveConfig.Stages[3]). Rooms 9, 10 and 12 have hazards
		-- (HazardConfig). CountByPlayers = { solo, 2, 3, 4 }.
		{
			Room = 9,
			IsMilestone = true,
			SpawnGroups = {
				{
					Type = "W20",
					CountByPlayers = { 5, 8, 10, 12 },
					SpawnPointTag = "Ring",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.2, -- balance pass 24.11: was 0 (got easier per player)
				},
				{
					Type = "W11",
					CountByPlayers = { 2, 4, 5, 6 },
					SpawnPointTag = "Ring",
					DelaySeconds = 4,
					HealthScalePerExtraPlayer = 0,
				},
			},
		},
		{
			Room = 9,
			IsMilestone = false,
			SpawnGroups = {
				{
					Type = "W21",
					CountByPlayers = { 1, 2, 2, 3 },
					SpawnPointTag = "Far",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.3,
				},
				{
					Type = "W15",
					CountByPlayers = { 1, 2, 3, 3 },
					SpawnPointTag = "Ring",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.4,
				},
			},
		},
		{
			Room = 9,
			IsMilestone = false,
			SpawnGroups = {
				{
					Type = "W22",
					CountByPlayers = { 2, 4, 5, 6 },
					SpawnPointTag = "Ring",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.3,
				},
				{
					Type = "W20",
					CountByPlayers = { 2, 4, 5, 6 },
					SpawnPointTag = "Ring",
					DelaySeconds = 6,
					HealthScalePerExtraPlayer = 0,
				},
			},
		},
		{
			Room = 10,
			IsMilestone = true,
			SpawnGroups = {
				{
					Type = "W23",
					CountByPlayers = { 2, 3, 4, 4 },
					SpawnPointTag = "Far",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.3,
				},
				{
					Type = "W11",
					CountByPlayers = { 3, 6, 8, 10 },
					SpawnPointTag = "Ring",
					DelaySeconds = 2,
					HealthScalePerExtraPlayer = 0,
				},
			},
		},
		{
			Room = 10,
			IsMilestone = false,
			SpawnGroups = {
				{
					Type = "W24",
					CountByPlayers = { 1, 2, 3, 3 },
					SpawnPointTag = "Ring",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.4,
				},
				{
					Type = "W23",
					CountByPlayers = { 1, 2, 2, 3 },
					SpawnPointTag = "Far",
					DelaySeconds = 4,
					HealthScalePerExtraPlayer = 0.3,
				},
				{
					Type = "W21",
					CountByPlayers = { 0, 1, 1, 2 },
					SpawnPointTag = "Far",
					DelaySeconds = 8,
					HealthScalePerExtraPlayer = 0.3,
				},
			},
		},
		{
			Room = 10,
			IsMilestone = false,
			SpawnGroups = {
				{
					Type = "W25",
					CountByPlayers = { 1, 1, 2, 2 },
					SpawnPointTag = "Center",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.5,
				},
				{
					Type = "W22",
					CountByPlayers = { 1, 2, 3, 3 },
					SpawnPointTag = "Ring",
					DelaySeconds = 6,
					HealthScalePerExtraPlayer = 0.3,
				},
			},
		},
		{
			Room = 11,
			IsMilestone = true,
			SpawnGroups = {
				{
					Type = "W24",
					CountByPlayers = { 1, 2, 2, 3 },
					SpawnPointTag = "Edge",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.4,
				},
				{
					Type = "W22",
					CountByPlayers = { 2, 3, 4, 4 },
					SpawnPointTag = "Ring",
					DelaySeconds = 3,
					HealthScalePerExtraPlayer = 0.3,
				},
				{
					Type = "W23",
					CountByPlayers = { 1, 2, 2, 3 },
					SpawnPointTag = "Far",
					DelaySeconds = 6,
					HealthScalePerExtraPlayer = 0.3,
				},
			},
		},
		{
			Room = 11,
			IsMilestone = false,
			SpawnGroups = {
				{
					Type = "W25",
					CountByPlayers = { 1, 2, 2, 2 },
					SpawnPointTag = "Far",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.5,
				},
				{
					Type = "W21",
					CountByPlayers = { 1, 1, 2, 2 },
					SpawnPointTag = "Edge",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.3,
				},
				{
					Type = "W20",
					CountByPlayers = { 2, 4, 5, 6 },
					SpawnPointTag = "Ring",
					DelaySeconds = 5,
					HealthScalePerExtraPlayer = 0,
				},
			},
		},
		{
			Room = 11,
			IsMilestone = false,
			SpawnGroups = { -- the gauntlet
				{
					Type = "W18",
					CountByPlayers = { 1, 1, 2, 2 },
					SpawnPointTag = "High",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.5,
				},
				{
					Type = "W21",
					CountByPlayers = { 1, 2, 2, 2 },
					SpawnPointTag = "Far",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.3,
				},
				{
					Type = "W20",
					CountByPlayers = { 2, 5, 6, 8 }, -- balance pass 24.11: solo 3 -> 2
					SpawnPointTag = "Ring",
					DelaySeconds = 4,
					HealthScalePerExtraPlayer = 0,
				},
				{
					Type = "W23",
					CountByPlayers = { 1, 2, 2, 3 },
					SpawnPointTag = "Far",
					DelaySeconds = 8,
					HealthScalePerExtraPlayer = 0.3,
				},
			},
		},
		{
			Room = 12,
			IsMilestone = true,
			SpawnGroups = { -- the twins: bring them down together (the survivor enrages)
				{
					Type = "W27",
					CountByPlayers = { 1 },
					MaxHealthByPlayers = { 550 }, -- solo (Studio tests); 2+ players = 1400 scaled
					SpawnPointTag = "Center",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.6,
				},
				{
					Type = "W28",
					CountByPlayers = { 1 },
					MaxHealthByPlayers = { 400 },
					SpawnPointTag = "Far",
					DelaySeconds = 0,
					HealthScalePerExtraPlayer = 0.6,
				},
			},
		},
	} :: { Wave },

	-- Stage 1 = waves 1-10 (rooms 1-4), 2 = 11-20 (rooms 5-8), 3 = 21-30 (rooms 9-12). Order matters.
	Stages = {
		{
			Name = "Stage 1",
			FirstWave = 1,
			LastWave = 10,
			MinPlayers = 1,
			PadPosition = Vector3.new(0, 0.5, 30), -- = Run.StartPadPosition (the hub's portal frames it)
			PadColor = Color3.fromRGB(120, 40, 40),
		},
		{
			Name = "Stage 2",
			FirstWave = 11,
			LastWave = 20,
			MinPlayers = 2, -- Orel 20.11 (stage-access-rule.md); "friends only vs anyone" still open
			PadPosition = Vector3.new(26, 0.5, 30),
			PadColor = Color3.fromRGB(200, 90, 30),
			ComingSoon = true, -- Nir 5.12: until Orel's stage 2 monster models arrive
		},
		{
			Name = "Stage 3",
			FirstWave = 21,
			LastWave = 30,
			MinPlayers = 2, -- open question 1 (recommended: same as stage 2)
			PadPosition = Vector3.new(40, 0.5, 30),
			PadColor = Color3.fromRGB(200, 40, 40),
			ComingSoon = true, -- Nir 5.12: until Orel's stage 3 monster models arrive
		},
	} :: { Stage },

	-- Player-facing hint under the wave banner the FIRST time each of these creatures appears, per
	-- player, once per run (client only; MAX 17.11). English.
	-- Player-facing lines for a ComingSoon stage (English; {name} = the stage's Name).
	ComingSoonPadLabel = "{name}: coming soon",
	ComingSoonMessage = "{name} is coming soon! New monsters are on the way.",
	ComingSoonPadColor = Color3.fromRGB(70, 66, 62), -- a dim stone pad instead of the bright stage colour

	CreatureHints = {
		W2 = "Spitters outrange you — rush them. Your guard only covers one direction.",
		W3 = "Chargers: step aside or guard.",
		W4 = "Flyers dive at you. Move out of the glow!",
		W6 = "Armored! Charged attacks break armor.",
		W8 = "Cores shield each other. A charged hit breaks the link.",
		W9 = "Hit its back, or use a charged attack to break its guard.",
		W12 = "Shield spitters block from the front. Flank them or use a charged hit.",
		W13 = "Leapers jump in from far away. Watch the glow and dodge.",
		W14 = "Storm flyers dive more often. Keep moving!",
		W15 = "Juggernauts charge! Charged attacks break their armor.",
		W16 = "Wardens shield EVERY creature near them. Kill them first.",
		W17 = "Crushers leap in, then grab. Hit them hard to break free.",
		W18 = "The Champion charges when hurt. Break its guard from behind.",
		W19 = "The Tyrant calls help when hurt. Clear the adds, then strike.",
		W20 = "Ember bombs explode when they die. Kill them away from your friends!",
		W21 = "Menders heal the others. Kill them first.",
		W22 = "Shades appear behind you. Keep moving!",
		W23 = "Mortars shell the red circles. Get out of them.",
		W24 = "Bulwarks block almost everything from the front. Go around.",
		W25 = "The Brood Mother keeps hatching. Focus her down.",
		W27 = "The Twins: bring them down together. The survivor goes berserk.",
	} :: { [string]: string },
	CreatureHintSeconds = 4,

	-- Spawn points by tag; the same tags exist in every room, offsets are from the room's centre.
	SpawnPoints = {
		Ring = {
			{ Offset = Vector3.new(0, 0, -45), Radius = 8 },
			{ Offset = Vector3.new(45, 0, 0), Radius = 8 },
			{ Offset = Vector3.new(-45, 0, 0), Radius = 8 },
			{ Offset = Vector3.new(0, 0, 45), Radius = 8 },
		},
		Far = {
			{ Offset = Vector3.new(-40, 0, -50), Radius = 6 },
			{ Offset = Vector3.new(40, 0, -50), Radius = 6 },
		},
		Air = {
			{ Offset = Vector3.new(-30, 0, -30), Radius = 10 },
			{ Offset = Vector3.new(30, 0, -30), Radius = 10 },
		},
		Edge = {
			{ Offset = Vector3.new(-60, 0, 0), Radius = 4 },
			{ Offset = Vector3.new(60, 0, 0), Radius = 4 },
		},
		-- Four points, not one (QUINN 2.12): with a single 2-stud point at the room centre, a player
		-- standing near it blocked the spawn for as long as they stood there - wave 26 spawned nothing
		-- for 274.9 s and cleared 2 s before the run-losing timeout. A ring of candidates means
		-- "in the middle" no longer means "exactly here", and pickSpawn's last-resort fallback
		-- (WaveDirector) covers even the case where a player stands on all four.
		Center = {
			{ Offset = Vector3.new(0, 0, -20), Radius = 4 },
			{ Offset = Vector3.new(-16, 0, -20), Radius = 4 },
			{ Offset = Vector3.new(16, 0, -20), Radius = 4 },
			{ Offset = Vector3.new(0, 0, -36), Radius = 4 },
		},
		-- On the raised levels (room 3: the two top platforms, 8 up). The ground probe finds the top.
		High = {
			{ Offset = Vector3.new(-62, 0, -20), Radius = 3 },
			{ Offset = Vector3.new(62, 0, 20), Radius = 3 },
		},
	} :: { [string]: { SpawnPoint } },

	BetweenWaves = {
		PauseSeconds = 15, -- doc
		SkipWhenAllReady = true, -- doc
		HealPercentPerWave = 0.2, -- doc
		RoomTransitionPauseSeconds = 25, -- doc: the pause before the first wave of a new room
		FullHealAfterWaves = { 3, 6, 9, 10, 13, 16, 19, 20, 23, 26, 29 }, -- doc: the room transitions (10: into stage 2)
		SoloFullHealAfterWaves = { 3, 5, 6, 8, 9, 10, 12, 13, 15, 16, 18, 19, 20, 22, 23, 25, 26, 28, 29 }, -- stage1-solo-balance (Orel yes 18.11; round 2 adds 5): solo starts each room's last wave at full health
		ReviveDownedAtWaveEnd = true, -- doc: Downed players get up when the wave ends (bleedout stopped)
		DeadReturnHealthPercent = 0.5, -- doc: the Dead come back at the next wave start with this
		ResetCooldownsOnWaveStart = true, -- doc
	},

	Limits = {
		MaxAliveTotal = 24, -- doc
		MaxSpawnsPerTick = 3, -- doc
		SpawnTickSeconds = 0.5, -- tuning-v1
		MinSpawnDistanceFromPlayer = 20, -- doc
		CorpseDespawnSeconds = 3, -- tuning-v1
		-- doc: safety net. A wave still running after this is LOST (no payout, no clear) and the run
		-- retries from its last milestone - for a boss wave and for every other wave alike.
		WaveTimeoutSeconds = 300,
		StuckDespawnSeconds = 15, -- doc: a creature that makes no progress this long despawns
		StuckMoveStuds = 2, -- tuning-v1: "progress" = moved at least this far
		PlayerFallDamage = 10, -- doc
		FallDepth = 12, -- tuning-v1: this far below the room floor (or outside the arena) = fallen
	},

	-- Orel's Q2 (stage1-waves): false = every wave is one type (A); true = mixed from W5 (B).
	MixedWaves = false,

	Run = {
		-- Orel's Q2 (first-playable-v1) still open. "Milestone" = DANA's proposal: back to the last
		-- milestone wave (the first wave of its room: 1, 4, 7, 10). "Restart" = back to wave 1.
		RetryMode = "Milestone",
		LoseDelaySeconds = 3, -- tuning-v1: DISPLAY ONLY - the loss is decided the instant nobody is living; this is the pause before the retry
		WinReturnSeconds = 10, -- tuning-v1: after wave 10, back to the lobby
		ReadyKey = Enum.KeyCode.Y, -- tuning-v1 (doc says E; E is a Studio test key)
		-- true = a run takes in EVERYONE in the server (one-server design); false = only the players on
		-- the start pad when it begins (others stay in the lobby and respawn normally).
		PullAllPlayersIntoRun = false, -- audit 2.12 (Nir): only the players on the pad go in; the open world keeps running
		LoseGraceSeconds = 3, -- no "everyone is down" check this soon after a wave starts (respawns loading)
		StartPadPosition = Vector3.new(0, 0.5, 30), -- lobby pad: stand on it; a countdown then starts the run
		StartPadSize = Vector3.new(10, 1, 10),
		-- Height of the Stage 1 pad's "stand here" text above the pad (other pads: 4). Asta 4.12: at 4
		-- it sat across the Town Hall door behind the portal; 11 puts it under the portal's sign.
		StartPadLabelHeight = 8, -- 11 sat at the top edge behind the compass on phones (go-live run 2); 4 hid behind the hero
		-- Stage 2: after a stage's last wave the run goes straight on to the next stage when the party
		-- may enter it (MinPlayers); the pause before it is this long. Otherwise the run is won as before.
		ContinueToNextStage = true,
		StageTransitionPauseSeconds = 30,
	},

	-- Nir 4.12: open-world leash (camps, zone monsters, world bosses; room ids above the arena's).
	-- A monster that leaves its area or its LeashRange no longer pops back to its spawn: it turns
	-- around and RUNS home, healing on the way and ignoring hits ("Evade"), like top RPGs. Arena
	-- waves keep their old rules. Fallen through the floor = still put back at once.
	LeashReturn = {
		SpeedScale = 1.4, -- runs home this much faster than it walks
		ArriveStuds = 5, -- this close to its spawn = home: full health, may pick a target again
		RegenSeconds = 3, -- heals from where it is to full over this long while it runs
		Immune = true, -- hits do nothing on the way home (an "Evade" pops instead)
		EvadeTextEverySeconds = 0.6, -- at most one "Evade" per creature this often
		StuckSeconds = 6, -- no progress home for this long = stuck...
		OutOfViewStuds = 70, -- ...and is put home only when no player is this close (no visible pop)
		MaxSeconds = 30, -- the walk home takes longer than this: put home once nobody is close
		HardMaxSeconds = 60, -- safety net: put home after this even if someone is watching
	},

	-- Creature AI timing (one loop for all creatures).
	Ai = {
		TickSeconds = 0.2, -- tuning-v1: decision rate
		PathRecomputeSeconds = 1, -- tuning-v1
		DirectChaseRange = 40, -- skip pathfinding when the target is this close, on the same level and visible
		WaypointReachStuds = 3,
		-- SwarmRingRadius is no longer read: the chase ring below spreads EVERY ground melee
		-- creature, not only biters, and at every distance rather than only beyond twice its reach.
		-- Kept because DANA's swarm notes cite it.
		SwarmRingRadius = 3,
		-- THE CHASE RING (DANA stage23-balance-notes, Orel yes 2.12). A ground melee creature does not
		-- walk at its target's feet: it takes a slot on a ring around it and stops there.
		--   ring = clamp(AttackRange x RangeShare, BodySize.X / 2 + BodyGap, AttackRange - RangeSlack)
		-- The lower bound is the body: nothing stands closer than its own half-width plus some air.
		-- The upper bound keeps the ring INSIDE its reach, so a creature standing on its ring can
		-- always attack from there - the formula would be useless otherwise.
		-- W19 (reach 9, half-body 3.0) stops at 5.5; W10 the same; W16 (reach 4.5, half-body 1.4) 3.9.
		ChaseRingRangeShare = 0.6,
		ChaseRingBodyGap = 2.5,
		ChaseRingRangeSlack = 0.5,
		-- The re-approach band: it stops inside the ring and chases again only once the target is
		-- past ring + this. Without the band it shivers between "stop" and "chase" every tick (at
		-- TickSeconds 0.2 and a player at 16.8 studs/s one tick is 3.4 studs, so 2 is responsive
		-- without the shiver).
		ChaseReapproachStuds = 2,
		-- Closer than ring - this (a leap or charge lands on the target's feet): it walks back out to
		-- its slot before it swings again. Below 1 it would re-trigger on ordinary jostling. BOB's number.
		ChaseStepOutStuds = 1.5,
		-- The hard minimum a body needs: half its width plus the player's own half-width. The
		-- preferred gap above may give way to a short reach (small biters stand a little closer);
		-- only a creature that cannot even keep this much is a config error (Validator). BOB's number.
		ChaseRingMinGap = 1,
		-- FOUR slots on the inner ring at any player count; everyone else waits a ring further out.
		-- Four and not six because a warrior's guard covers ONE direction: with four the player can
		-- face one, two at the sides and one behind - a perimeter you can read, learn and answer with
		-- your back to a wall (a wall removes two). At six, guarding is decoration.
		-- Four of the twelve angles the reposition picker already uses: every third one.
		ChaseInnerSlots = 4,
		ChaseOuterRingStuds = 3,
		-- A creature waiting on the outer ring CIRCLES at this rate instead of standing frozen: a
		-- frozen body reads as a broken game, and the flyers already hover for that reason. BOB's
		-- number, not DANA's - slow enough to read as menace rather than a dance.
		ChaseOuterCircleRadians = 0.5,
		FlyerDiveTriggerRange = 12, -- tuning-v1: horizontal distance that starts a dive
		MaxHoverHeight = 12, -- DANA: flyers never hover higher above the surface (tank hook range)
		FlyerRingRadius = 6, -- BOB: flyers hover around the target on a ring this wide, not all on one point
		FlyerDiveRingRadius = 2.5, -- BOB: and dive to their own spot this far from it (inside the dive hit radius 4)
		-- MAX 17.11 fairness rule (all player counts): only ONE flyer dives at a target at a time; the
		-- others hover until that dive ends, plus this gap, so each sidestep is not into the next dive.
		-- By the wave's player count, like CountByPlayers ([n], the last entry for more): solo 1.5 s.
		FlyerDiveGapSecondsByPlayers = { 1.5, 0.4 },
		FlyerLowCentreHeight = 3.5, -- creature-notes-v1: in the dive / low phase a flyer's CENTRE is at most 4 up (5-stud melee height)
		SplitSpawnOffset = 1.3, -- creature-notes-v1: W5 halves spawn this far to each side (not inside each other)
		JumpHeight = 7.2, -- tuning-v1 (Roblox default): what creatures can jump up. Greybox check: platforms are 4-8 up and all have stairs, so creatures can reach every one
		-- UNREACHABLE (QUINN stage 1: two W6 stood on the room-2 bridge right above a player, wave stuck at
		-- "2 left"). A ground melee creature whose target is within UnreachableFlatRange horizontally but at
		-- least UnreachableHeight above / below it, and out of its reach, is "unreachable". After
		-- UnreachableRepathSeconds of that its path is thrown away and recomputed (try the stairs again);
		-- after UnreachableRepositionSeconds it is moved to clear ground at the target's level, on a ring
		-- of RepositionRadius around the target (in sight of it). Spitters (ranged) are exempt.
		UnreachableFlatRange = 10, -- BOB, tunable
		UnreachableHeight = 4, -- BOB, tunable (studs between creature and target roots)
		UnreachableRepathSeconds = 2, -- BOB, tunable
		UnreachableRepositionSeconds = 5, -- BOB, tunable
		RepositionRadius = 8, -- BOB, tunable
		RepositionAngles = 12, -- BOB: spots tried on that ring
		-- STEP-UP (QUINN: W6s stood at the foot of the room-2 terrace stairs and never climbed). Creatures
		-- are legless boxes floating HipHeight 0.2 over the ground, so a 1-stud stair riser is a wall to
		-- the Humanoid. A walking creature whose way is blocked by a ledge no higher than StepMaxHeight
		-- (probed StepProbeStuds past its body edge) does a small hop of StepJumpHeight; one hop clears
		-- 1-2 steps. Path "Jump" waypoints still use the full JumpHeight.
		StepMaxHeight = 1.6, -- BOB, tunable: stair rise is 1 (ArenaConfig); terrace edges (4-8) never hop
		StepProbeStuds = 1, -- BOB, tunable
		StepJumpHeight = 2.2, -- BOB, tunable
		-- QUINN: W10 (6 wide) never climbed the room-4 dais. Its pathfinding agent was radius 3 on 8-wide
		-- flights: after the navmesh erodes 3 studs from each side no stair is left, the path fails and it
		-- walked straight at the dais wall. The agent radius is capped here (the body still fits a flight).
		PathAgentRadiusMax = 2, -- BOB, tunable (flights are 6-8 wide)
		-- MAX 4.12: creatures climbed low arena cover (Room1.Block) instead of walking round it. On: each
		-- path is first computed without jumps; the jumping path is the fallback when no walk exists.
		PathPreferWalk = true,
		-- Leap / non-Charger charge: skipped (the creature walks its path instead) when a wall or step would
		-- cut the move to less than this (QUINN fix/boss-dais-reach: W10 leapt and charged into the dais
		-- stairs, cut to 0 each time). Same sweep the move itself uses (MovementService.wallClearance).
		-- A gap-closer shortened by the ring (RingLimit.maxTravel) below this is not worth doing: a
		-- 3-stud charge is a stumble, not a charge, and the creature is better off walking. Above it
		-- the move simply travels less far than its config says.
		GapCloseMinUsefulStuds = 6,
		GapCloseMinClearStuds = 2, -- BOB, tunable
		-- DANA archer-kite-fix-options option 3, the companion to the doorway shutters: a BOSS in an
		-- arena room that has NO target holds its ground instead of walking back to its spawn. Walking
		-- home is what turned "no target" into a 90-stud shooting gallery - the boss retreated to its
		-- dais while a ranged player shot it from the doorway. A leash recall still walks it home, and
		-- open-world camp creatures (their own room ids) keep Nir's behaviour.
		BossHoldsGroundMidWave = true,
		-- WAYPOINT STALL (QUINN fix/walk-path-timing: W10's 6-wide body wedged on the side of the room-4
		-- stair foot; the navmesh plans for a 4-wide agent, every replan gave the same path, 15 s lost).
		-- A ground creature following a path that reaches no waypoint for WaypointStallSeconds (replans
		-- do not reset it) walks StallBackoffStuds back, away from where the path is heading, for up to
		-- StallBackoffSeconds, then plans a fresh path from there.
		WaypointStallSeconds = 2.5, -- BOB, tunable
		StallBackoffStuds = 4, -- BOB, tunable
		StallBackoffSeconds = 0.8, -- BOB, tunable
		-- LOOP GUARD (QUINN fix/stall-polish: wedge -> back off -> re-wedge every ~4.4 s, and each back-off
		-- counted as movement, so the stuck rule never fired). A stall within StallRepeatRadius of the last
		-- stall's spot (no waypoint reached in between) does NOT back off again: the stuck rule's reposition
		-- (beside the target) acts at once instead.
		StallRepeatRadius = 6, -- BOB, tunable
	},
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end

deepFreeze(WaveConfig)

return WaveConfig
