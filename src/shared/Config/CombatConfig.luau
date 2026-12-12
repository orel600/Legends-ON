--!strict
-- Combat core settings and the action (ability) definition format.
-- Every number here is a PLACEHOLDER until DANA's approved kits arrive; kits drop in as new Actions entries.
-- The Test* actions are NOT class moves: one per core primitive, only so QA can test it.
--
-- Action timeline (seconds): Windup -> Active -> Recovery. The user is busy for the whole timeline.
-- The hit is resolved once, on the server, when Active starts. Cooldown starts when the action starts.
-- Optional parts of an action:
--   Charge   : started with ChargeRequest "Start", fired on "Release" (or automatically at MaxSeconds).
--              Released before MinSeconds = cancelled. Damage x DamageCurve(fraction), fraction 0..1
--              between MinSeconds and MaxSeconds, straight lines between the curve points.
--   Movement : the SERVER moves the user during the windup (Dash = flat, Leap = arc of Height).
--   Grab     : the first target hit is held by the server (see GrabDef).
--   Backstab : damage x DamageMultiplier when the user stands in the target's back arc.
--   LockOn   : the request must name a target that exists, is alive, in Range and visible.
--   Guardable: false = guard and parry do nothing against it.
--   ComboNext: pressing this action again within ComboWindow after it ends runs ComboNext instead.
--   Knockdown: seconds every damaged target spends KnockedDown (can't act).
--   Hook     : resolves at Active start on the lock-on target: Lift (hold it up), PullEnemy (pull it
--              in, then lift) or PullSelf (the user flies to it). The chain itself is only a visual.
--   Throw    : only usable while Grabbing: throws the held target along a wall-checked arc; on landing
--              the thrown target and everyone around it are hit once.
--   OpensCoop: targets it lifts or knocks down open a co-op window (see Coop).
--   StatusOnHit: a timed status on every damaged target (e.g. Staggered), unless it is immune.
--   BreaksGuardSeconds: switches a creature's own front guard off for this long (never players;
--              a running break is not extended).
--   Lunge    : the user dashes THROUGH the first valid enemy on its path (that one enemy only is
--              passed; walls, ledges and other combatants still stop it) and hits it at Active start.
--   Launch   : the first target hit is thrown into the air for Seconds with no holder (state Grabbed,
--              so it cannot act; co-op "Lifted"); honours CannotBeLifted.
--
-- Hit shapes (measured from the user's root part, along the aim direction):
--   Box    : a box Width x Height, reaching Range studs forward (aim is flattened to horizontal).
--   Sphere : a ball of Radius, centred Range studs along the aim (Range 0 = around the user).
--   Ray    : a straight line of length Range; hits the first combatant, walls block it.
--   (no Shape): the action hits nothing (pure movement).

export type HitShape =
	{ Kind: "Box", Width: number, Height: number }
	| { Kind: "Sphere", Radius: number }
	| { Kind: "Ray" }
	| { Kind: "Cone", AngleDegrees: number } -- instant: everything within Range in front, inside the angle
	| { Kind: "AreaBox", Size: Vector3 } -- a box CENTRED on the user (a landing impact)

export type CurvePoint = { Fraction: number, Multiplier: number }

export type ChargeDef = {
	MinSeconds: number,
	MaxSeconds: number,
	DamageCurve: { CurvePoint }, -- sorted by Fraction, first 0, last 1
	MoveMultiplier: number?, -- walk speed x this while charging (players); nil = unchanged
	-- Released before MinSeconds: the server runs THIS action instead (the mage's tap-for-cold on the
	-- held special); nil = a short release just cancels.
	TapAction: string?,
}

export type MovementDef = {
	Kind: "Dash" | "Leap",
	Distance: number, -- studs along the flattened aim (stops short of walls)
	Duration: number, -- seconds; keep Windup >= Duration
	Height: number, -- arc height for Leap, 0 for Dash
	StartDelay: number?, -- seconds into the windup before the move starts (e.g. a charger's telegraph)
	-- Leap only: the arc's shape, height * (1 - |2a - 1| ^ Hang). 2 = a plain parabola (default);
	-- higher = a flatter top (hang time) and a faster drop into the landing.
	Hang: number?,
	-- How far short of a combatant on the path the move stops (CombatConfig Movement.CombatantPadding
	-- when nil). Negative = the landing reaches past the first contact, onto the target (Titan Slam).
	CombatantPadding: number?,
	Direction: ("Aim" | "Backward")?, -- Backward = away from where the user faces (the archer's escape)
	ToTarget: boolean?, -- go to where the lock-on target stood when the action STARTED (baitable), capped at Distance
}

-- A server-simulated projectile (ProjectileService): straight flight, one segment raycast per frame.
export type ProjectileDef = {
	Speed: number,
	Range: number, -- lifetime = Range / Speed
	Pierce: number, -- extra enemies it passes through (0 = stops at the first)
	SpawnOffset: Vector3, -- from the user's root: (right, up, forward is -Z)
	MaxInFlight: number, -- per player; over it the oldest is removed
	Net: number?, -- seconds: the first enemy hit is Rooted (no damage needed); flyers go to the floor
}

-- A delayed area attack at a point along the aim (arrow rain): Pulses hits, one per target per pulse.
export type AreaPulsesDef = {
	Range: number, -- how far along the aim the area lands (or where the aim meets the ground)
	Radius: number,
	Delay: number, -- after the Active start
	Pulses: number,
	Interval: number,
	-- Gauche 4: land on the nearest enemy in front (within Range) instead of always at Range.
	ToNearest: boolean?,
	-- with ToNearest and no enemy in front: land this far along the aim instead of at Range
	MissRange: number?,
}

export type GrabDef = {
	HoldSeconds: number, -- released after this long
	HoldDistance: number, -- studs in front of the holder
	BreakOnHolderDamage: number, -- released when the holder takes at least this much in one hit
	ReleaseRecovery: number, -- holder's recovery after a release
	MaxCarryDistance: number, -- the held target never moves further than this from where it was grabbed
	LiftHeight: number, -- studs above its standing height while held (0 = on the ground)
	PullDelay: number?, -- pull only: the target hangs on the hook this long before the yank starts
	PullArc: number?, -- pull only: studs the target rises mid-pull (sin arc), 0/nil = flat
	-- pull only: the yank's ease-in power (alpha ^ this: it starts slow and slams in); nil = ease in-out
	PullEasePower: number?,
	LiftSeconds: number?, -- pull only: after the pull, rises to LiftHeight over this long (nil = at once)
}

export type HookDef = {
	Mode: "Lift" | "PullEnemy" | "PullSelf",
	PullSeconds: number, -- travel time for PullEnemy / PullSelf
	SelfPullStopDistance: number, -- PullSelf stops this far from the target
	Grab: GrabDef?, -- how the target is held after Lift / PullEnemy
}

export type ThrowDef = {
	TargetDamage: number,
	ImpactDamage: number,
	Distance: number,
	Height: number,
	Seconds: number,
	ImpactRadius: number,
}

-- Per-combatant guard. Combatants without a kit use CombatConfig.Guard.
export type GuardDef = {
	DamageMultiplier: number, -- damage taken from the front arc while guarding
	FrontArcDegrees: number,
	RaiseSeconds: number, -- guard protects (and the parry window opens) only after this
	MoveSpeedMultiplier: number, -- walking speed while guarding
	ParryWindowSeconds: number, -- after the raise
	ParryStunSeconds: number,
	ParryKnockbackStuds: number, -- server pushes the attacker away (0 = none)
	ParryKnockbackSeconds: number,
	MaxRewindSeconds: number,
	ReGuardCooldownSeconds: number,
}

export type BackstabDef = {
	ArcDegrees: number, -- width of the target's back arc
	DamageMultiplier: number,
}

-- ConvertSeconds (Staggered only, DANA tuning-v1-2-mage): from the hit, how long the mage's cold
-- can still turn the target into Frozen ("StaggerConvert" tail; Staggered itself stays Seconds long).
export type StatusOnHitDef = { Status: string, Seconds: number, ConvertSeconds: number? }

export type ActionDef = {
	DisplayName: string, -- player-facing, English
	-- May start during the user's OWN action in one of these states (e.g. { "Windup", "Recovery" }),
	-- cancelling it (a shot cancelled before Active is never fired). Never during a stun, freeze,
	-- grab or Downed: those states are not listed. Server-checked (AttackService.checkStart).
	CancelsOwnStates: { string }?,
	Windup: number,
	Active: number,
	Recovery: number,
	Cooldown: number,
	Damage: number,
	Range: number,
	MaxTargets: number, -- nearest first
	Shape: HitShape?,
	Guardable: boolean,
	LockOn: boolean,
	Charge: ChargeDef?,
	Movement: MovementDef?,
	Grab: GrabDef?,
	Backstab: BackstabDef?,
	ComboNext: string?,
	ComboWindow: number?,
	StatusOnHit: StatusOnHitDef?,
	BreaksGuardSeconds: number?,
	Lunge: { Distance: number, Seconds: number, PathWidth: number }?,
	Launch: { Seconds: number, Height: number }?,
	Projectile: ProjectileDef?, -- fired at Active start instead of a shape query
	AreaPulses: AreaPulsesDef?, -- delayed area hits instead of a shape query
	MoveSpeedMultiplier: number?, -- player walk speed during the whole action (0 = stand still)
	UsesAmmo: boolean?, -- costs one arrow when the kit has limited ammo
	Wall: boolean?, -- mage: at Active start place the mage's wall (MageService; data in MageKitConfig)
	ColdArea: boolean?, -- mage: at Active start the cold burst (slows; Staggered -> Frozen)
	Collapse: boolean?, -- mage: at Active start the Collapse ring (MageService.collapse)
	TrailSlow: boolean?, -- mage blink B: a slowing burst where the user left
	-- archer escape (picked AR5 "starfall"): a trap left where the user took off; after Delay it erupts:
	-- Damage + Rooted for RootSeconds on every enemy within Radius
	Trap: { Delay: number, Radius: number, Damage: number, RootSeconds: number }?,
	-- Fire Mage (FireMageService, docs/concept/fire-mage-kit.md): every direct hit also burns the target (Ticks x
	-- Damage, Interval apart, never guarded); SplashOnHit hits every other enemy within Radius of the struck one;
	-- CoreBonus multiplies a direct AreaPulses hit within Radius of where the area landed; BurnPath leaves the
	-- user's Movement path burning (Damage every Interval to enemies within Width / 2, plus Slowed) for Seconds.
	BurnOnHit: { Ticks: number, Interval: number, Damage: number }?,
	SplashOnHit: { Radius: number, Damage: number }?,
	CoreBonus: { Radius: number, Multiplier: number }?,
	BurnPath: { Seconds: number, Interval: number, Damage: number, Width: number, SlowSeconds: number }?,
	OriginOffset: Vector3?, -- where the hit shape / range start, in the user's aim-facing frame (right, up, -forward)
	TellSeconds: number?, -- client tell length when it differs from Windup (e.g. a leap: tell, then flight)
	RepositionBehind: number?, -- assassin 1.1B: after the hit, the server moves the user this far behind the target
	Smoke: string?, -- assassin: "Vanish" (creatures lose the user) | "Blind" (creatures inside lose their target)
	LedgeLatch: number?, -- assassin 1.4B: at the end of the dash, climb a ledge up to this high (server-found)
	Knockdown: number?,
	-- Inferno Tsunami: the shape is struck as a travelling front (each target after its distance along the aim / Speed,
	-- at most MaxDelay seconds after Active start), so damage lands when the wave visibly reaches it.
	Wave: { Speed: number, Lead: number?, MaxDelay: number }?,
	Hook: HookDef?,
	Throw: ThrowDef?,
	OpensCoop: boolean?,
}

-- A class kit: its actions plus how the character is set up. Kits live in Shared.Kits.
export type KitDef = {
	Name: string,
	MaxHealth: number,
	WalkSpeedMultiplier: number,
	Guard: GuardDef,
	Actions: { [string]: ActionDef },
	Loadout: { string },
	-- SpecialHold: holding the special starts this charge action (a tap is still Special); nil = tap only.
	Bindings: { Basic: string, Charge: string, Special: string, Throw: string?, Escape: string?, SpecialHold: string? },
	Ammo: number?, -- arrows per wave when ammo is limited (nil = unlimited)
	CanGuard: boolean?, -- false = this class has no guard (the archer); nil/true = it guards
	GrabDamageMultiplier: number?, -- damage taken while held by a grabber (the assassin's x2); nil = x1
	-- the kit's own button icons (IconConfig keys) per touch intent; nil = the shared ControlsConfig icon
	Icons: { [string]: string }?,
}

local CombatConfig = {
	-- Replication names (server writes, clients read).
	Tag = "Combatant", -- CollectionService tag on every model that has health
	HealthAttribute = "Health",
	-- Set to the health a parry refund left (GuardService): MoveFx shows no heal sparkles for it.
	QuietHealAttribute = "QuietHealTo",
	MaxHealthAttribute = "MaxHealth",
	-- Idle | Windup | Active | Recovery | Charging | Guarding | Grabbing | Grabbed | Reviving
	-- | Stunned | KnockedDown | Downed | Dead, on every combatant model.
	ActionStateAttribute = "ActionState",
	ChargeActionAttribute = "ChargeAction", -- the action being charged (set at each charge start)
	-- Cooldown_<ActionId> = server time (workspace:GetServerTimeNow()) when the action is ready again.
	CooldownAttributePrefix = "Cooldown_",
	GrabbedByAttribute = "GrabbedBy", -- name of the holder while Grabbed

	AimUnitTolerance = 0.05, -- aim from the client must be a unit vector within this much
	-- Held charges (MAX 17.11: a held-to-max charge fired at its START aim). The client releases by
	-- itself just after MaxSeconds with its current aim; the server's own auto-release waits this
	-- much longer, so that Release (and its aim) arrives first despite jitter. Damage is capped at
	-- full charge, so waiting longer gains nothing. While charging the client also sends throttled
	-- aim updates; the auto-release fallback uses the latest. BOB PLACEHOLDER.
	ChargeReleaseGraceSeconds = 0.15,

	PlayerMaxHealth = 100, -- PLACEHOLDER
	-- tuning-v1 was 5: LOBBY ONLY (in a run nobody respawns on a timer; the wave director owns returns).
	-- Asta's #160 run: after the DOWNED countdown, 5 s plus ~3 s of character loading felt long. 3 s.
	PlayerRespawnSeconds = 3,
	-- The new character takes about this long to load and reach the waystone after RespawnTime (Asta's
	-- #160 run: the wake-up came ~3 s after the countdown hit 0). The client countdown includes it.
	RespawnLoadSeconds = 3,
	CharacterLoadSeconds = 10, -- how long the server waits for a new character's Humanoid

	FriendlyFire = false, -- co-op: players never damage players (Orel decides; arenas may change it per match)
	-- Teams: nobody damages their own team (players only when FriendlyFire is on). Player characters are
	-- "Players", wave creatures "Creatures", training dummies "Training".
	TeamAttribute = "Team",
	-- Physics: creatures never collide with player characters (no riding flyers, no standing on swarms).
	-- Both still collide with the world (Default).
	--
	-- Decor / Shots exist because CanQuery = false does NOT keep a part out of a raycast in this
	-- engine - it only keeps it out of the overlap queries (GetPartBoundsInBox and friends). Every
	-- prop built through TownProps with { decor = true } is CanQuery = false and most are collidable,
	-- so arrows and lines of sight were stopped by tents, log staves and bone piles (QUINN 2.12: an
	-- arrow "stopped by the world" on WildLands.WolfDen.Lair.TentPanel, a part the server reports as
	-- CanQuery false; WildPackService's ground cast had already worked around the same surprise with
	-- RespectCanCollide). So: decor parts join "Decor", combat casts belong to "Shots", and those two
	-- do not collide. Nothing physical uses "Shots", and Decor still collides with Default, so players
	-- walk into tents exactly as before.
	CollisionGroups = { Players = "Players", Creatures = "Creatures", Decor = "Decor", Shots = "Shots" },
	RangeTolerance = 4, -- extra studs allowed between user and target centre (big models, latency)
	-- Gauche 3 (Nir 30.11: "most of the time I felt I wasn't hitting"): PLAYERS' melee box shapes are a
	-- little wider and longer than the kit numbers, so a swing that visibly touches an enemy counts.
	-- Server-side, server positions only (no client trust). Creatures never get this.
	-- Gauche 3 (audit 30.11): a dodge makes a PLAYER untouchable by creatures for its first Seconds
	-- (server-side, from the action's start). Only these escape actions.
	DodgeIFrames = {
		Seconds = 0.25,
		Actions = { "ArcherEscape", "AssassinDash" },
	},
	PlayerHitAssist = {
		BoxExtraWidth = 2, -- studs added to a Box's width (1 each side)
		BoxExtraRange = 1.5, -- studs added to a Box's reach (and to the range check)
	},
	LineOfSightHeight = 1.5, -- LOS rays start this far above the user's root

	-- Default guard for combatants without a kit (kits bring their own GuardDef).
	Guard = {
		DamageMultiplier = 0.5, -- PLACEHOLDER: damage taken while guarding
		FrontArcDegrees = 180, -- guard only covers hits from this front arc
		RaiseSeconds = 0,
		MoveSpeedMultiplier = 1,
		ParryWindowSeconds = 0.2, -- PLACEHOLDER: hit this soon after the raise = parry (no damage)
		ParryStunSeconds = 1, -- PLACEHOLDER: attacker is stunned this long by a parry
		ParryKnockbackStuds = 0,
		ParryKnockbackSeconds = 0,
		MaxRewindSeconds = 0.2, -- late guard presses are credited back at most min(ping, this)
		ReGuardCooldownSeconds = 0.4, -- after a guard ends, a new one waits this long (stops parry spam)
	} :: GuardDef,

	GrabImmunitySeconds = 3, -- doc (tank-kit-v1): a released target cannot be grabbed again this soon
	CannotBeGrabbedAttribute = "CannotBeGrabbed", -- true on bosses / big creatures: no grab, lift or pull
	CannotBeKnockedDownAttribute = "CannotBeKnockedDown", -- true: knockdown effects do nothing
	KnockdownImmunitySeconds = 2, -- tuning-v1.1: a player who gets up can't be knocked down again this soon
	SlowedSpeedMultiplier = 0.6, -- mage-kit-v1: "Slowed" = 40% slower (cold, blink trail, ice wall)
	CannotBeLiftedAttribute = "CannotBeLifted", -- true: launchers do nothing (bosses)
	-- Statuses (timed flags on a model): attribute "<Status>Until" = server time it ends.
	-- A model with the attribute "CannotBe<Status>" (e.g. CannotBeStaggered) never gets it.

	-- Co-op: a target lifted or knocked down by one player's OpensCoop action takes x DamageMultiplier
	-- from a DIFFERENT player's charged action within WindowSeconds. One bonus per window.
	Coop = {
		WindowSeconds = 1.5, -- doc (tank-kit-v1)
		DamageMultiplier = 2, -- doc (tank-kit-v1)
	},

	-- Kit every player gets until class select exists. "" = no kit (test actions only).
	DefaultKit = "Tank",

	Downed = {
		Enabled = true, -- players go Downed at 0 HP instead of dying; NPCs always die
		BleedoutSeconds = 20, -- PLACEHOLDER: Downed this long without a revive = dead
		ReviveSeconds = 3, -- PLACEHOLDER: reviver must keep at it this long
		ReviveRange = 8, -- studs, checked on the server the whole time
		ReviveHealthFraction = 0.3, -- tuning-v1: an ALLY's revive mid-wave (a rescue under fire)
		WaveEndReviveHealthFraction = 0.5, -- tuning-v1: the automatic revive at wave end (a reset)
		CheckSeconds = 0.1, -- how often a revive in progress is re-checked
		-- Open world only: with no standing player within SoloAllyRange, bleed out after this instead
		-- (a solo player is not left frozen for 20 s with nobody to revive them).
		SoloAllyRange = 80,
		SoloBleedoutSeconds = 3,
		ReviveGraceSeconds = 1.5, -- no damage for this long after any revive
	},

	-- Projectiles spawn SpawnOffset ahead; enemies between the shooter's chest and that point (QUINN:
	-- an adjacent creature could not be hit) are hit at once by an overlap box along that stretch,
	-- with the same damage, pierce and team rules. BOB PLACEHOLDER sizes.
	ProjectilePointBlank = {
		Width = 2, -- studs: the box's width and height (about a body's)
		MinLength = 1, -- studs: used when the spawn point was pulled back to the chest (wall in front)
	},

	Movement = {
		WallPadding = 2, -- server movement stops this far before a wall
		CombatantPadding = 2, -- ...and this far before another combatant on its path
		-- Wall check for dash/leap: a character-sized box swept along the path (catches low walls and
		-- overhead beams). Centred CastOffsetY above the root; the box bottom stays above the floor.
		CastSize = Vector3.new(2, 5, 1),
		CastOffsetY = 0.5,
		-- The swept box's BOTTOM sits this far above the ground under the mover (QUINN: W9's root is only
		-- 0.7 up, so a root-relative box scraped the floor and stopped on every step / seam: leap of 0).
		-- 1 = what a player's root-relative box already had. No ground below: the old root-relative box.
		CastFloorClearance = 1,
		GroundCheckDepth = 30, -- studs searched below for ground (grab carry, grab release)
		HolderClearance = 1, -- a held target's body never comes closer than this to the holder's centre
		-- Walking sanity check on players: logs only, never kicks.
		SanityEnabled = true,
		SampleSeconds = 0.5,
		SpeedTolerance = 1.5, -- allowed = WalkSpeed x this + AllowanceStudsPerSecond
		AllowanceStudsPerSecond = 8,
		-- Rising faster than a jump allows: allowed = jump take-off speed x this + allowance (falling is fine).
		-- Rising more per sample than a normal jump's height allows: jumpHeight x this + allowance (studs).
		-- (Ramps and stairs at walking speed stay well under it; falling is never flagged.)
		VerticalTolerance = 1.5,
		VerticalAllowanceStuds = 2,
		-- Off the ground (outside server moves): flagged after this long, or at once when this high and not falling.
		AirMargin = 1.5, -- studs above normal standing height before we call it "in the air"
		MaxAirborneSeconds = 3,
		MaxHeightAboveGround = 25,
		ExemptGraceSeconds = 0.5, -- after server movement, teleports and grabs
		LogCooldownSeconds = 5, -- per player, so a flagged player does not flood the log
	},

	-- Actions every player may use until kits exist.
	StarterLoadout = {
		"TestStrike",
		"TestCharge",
		"TestDash",
		"TestLeap",
		"TestBackstab",
		"TestLockOn",
		"TestGrab",
	},

	Actions = {
		TestStrike = {
			DisplayName = "Test Strike",
			Windup = 0.15,
			Active = 0.1,
			Recovery = 0.25,
			Cooldown = 0.6,
			Damage = 10,
			Range = 7,
			MaxTargets = 3,
			Shape = { Kind = "Box", Width = 5, Height = 5 },
			Guardable = true,
			LockOn = false,
		} :: ActionDef,

		TestCharge = {
			DisplayName = "Test Charge",
			Windup = 0.1,
			Active = 0.1,
			Recovery = 0.4,
			Cooldown = 1,
			Damage = 10,
			Range = 8,
			MaxTargets = 3,
			Shape = { Kind = "Box", Width = 6, Height = 5 },
			Guardable = true,
			LockOn = false,
			Charge = {
				MinSeconds = 0.3,
				MaxSeconds = 1.5,
				DamageCurve = {
					{ Fraction = 0, Multiplier = 1 },
					{ Fraction = 1, Multiplier = 3 },
				},
			},
		} :: ActionDef,

		TestDash = {
			DisplayName = "Test Dash",
			Windup = 0.2,
			Active = 0,
			Recovery = 0.1,
			Cooldown = 1,
			Damage = 0,
			Range = 0,
			MaxTargets = 0,
			Guardable = false,
			LockOn = false,
			Movement = { Kind = "Dash", Distance = 14, Duration = 0.2, Height = 0 },
		} :: ActionDef,

		TestLeap = {
			DisplayName = "Test Leap",
			Windup = 0.5,
			Active = 0.1,
			Recovery = 0.3,
			Cooldown = 2,
			Damage = 12,
			Range = 0,
			MaxTargets = 5,
			Shape = { Kind = "Sphere", Radius = 6 },
			Guardable = true,
			LockOn = false,
			Movement = { Kind = "Leap", Distance = 16, Duration = 0.5, Height = 6 },
		} :: ActionDef,

		TestBackstab = {
			DisplayName = "Test Backstab",
			Windup = 0.1,
			Active = 0.1,
			Recovery = 0.3,
			Cooldown = 0.8,
			Damage = 8,
			Range = 5,
			MaxTargets = 1,
			Shape = { Kind = "Box", Width = 4, Height = 5 },
			Guardable = true,
			LockOn = false,
			Backstab = { ArcDegrees = 90, DamageMultiplier = 2.5 },
		} :: ActionDef,

		TestLockOn = {
			DisplayName = "Test Lock-On Shot",
			Windup = 0.2,
			Active = 0.1,
			Recovery = 0.3,
			Cooldown = 1,
			Damage = 8,
			Range = 40,
			MaxTargets = 1,
			Shape = { Kind = "Ray" },
			Guardable = true,
			LockOn = true,
		} :: ActionDef,

		TestGrab = {
			DisplayName = "Test Grab",
			Windup = 0.2,
			Active = 0.1,
			Recovery = 0.3,
			Cooldown = 3,
			Damage = 5,
			Range = 5,
			MaxTargets = 1,
			Shape = { Kind = "Box", Width = 4, Height = 5 },
			Guardable = true,
			LockOn = false,
			Grab = {
				HoldSeconds = 3,
				HoldDistance = 3,
				BreakOnHolderDamage = 10,
				ReleaseRecovery = 0.3,
				MaxCarryDistance = 4,
				LiftHeight = 0,
			},
		} :: ActionDef,
	} :: { [string]: ActionDef },

	-- Test helpers. Everything here works ONLY in Studio; live servers ignore it even if Enabled = true.
	Debug = {
		Enabled = true,
		Perf = {
			ReportSeconds = 5, -- /dbg perf on: one timing report this often (server output)
		},
		ShowHitShapes = false, -- briefly show each hit query as a red see-through shape (Orel 20.11: off; "/dbg shapes on" or true to debug)
		HitShapeSeconds = 0.25,
		LogHits = true, -- one server output line per hit or rejection
		LogMoveCuts = true, -- one line when a server move is cut short, with the reason (/dbg movelog)
		LogStates = true, -- one server output line per ActionState change
		-- "[Wave] path" timing lines (QUINN: why a walk is slow) for these creature types only:
		-- each path compute (ms, waypoints, replan count and why), each waypoint reached (seconds),
		-- switches to the straight chase. /dbg pathlog <type>|all|off changes it at runtime.
		LogPathTypes = {} :: { [string]: boolean }, -- e.g. { W10 = true }; off by default (MAX)
		-- Chat commands (type in Studio chat):
		--   /dbg dummy                     spawn a training dummy in front of you
		--   /dbg perf on|off               server timing report every Perf.ReportSeconds (AI, hits, shots)
		--   /dbg movelog on|off            a line when a server move (dash, leap, lunge) is cut short, and why
		--   /dbg pathlog <type>|all|off    "[Wave] path" timing lines for that creature type (W10 if
		--                                  none given; any case; it answers what it watches)
		--   /dbg animlog on|off            client lines: every track on your hero's visual, each frame
		--                                  for AnimationConfig.AnimLogSeconds after each attack
		--   /dbg parryall on|off           every guardable front hit on your raised guard parries (pair
		--                                  with /dbg dummyloop <ActionId> <s> to test parry clips)
		--   /dbg players <n>|off           waves scale as if n players (stress test solo); off = real count
		--   /dbg hp <n> | dummyhp <n>      set your health | every NPC's health (0 = Downed for players)
		--   /dbg god                       toggle your god mode (no damage)
		--   /dbg tp <x> <y> <z>            teleport yourself
		--   /dbg stun <seconds>            stun yourself (interrupts your current action)
		--   /dbg revive                    revive yourself from Downed
		--   /dbg dummyguard                toggle Guarding on every NPC
		--   /dbg dummyattack <action>      nearest NPC uses <action> on you once
		--   /dbg dummyloop <action> <s>    nearest NPC uses <action> on you every <s> seconds
		--   /dbg dummystop                 stop all dummy loops
		--   /dbg wfx demo|new|old|speed|log|combo|guard|blocked|parry|special|charge|whirl|cry|skyfall|all   Warrior effects bench
		--   /dbg ping <ms> | ping off      pretend your measured ping is <ms> (tests the guard rewind cap)
		--   /dbg kit <name> | kit none     give yourself a kit (respawns you)
		--   /dbg kit show                  print the tank's 5 picks in force
		--   /dbg stage start [n] | stop    start (stage n, default 1) / end a run (or step on a lobby pad)
		--   /dbg wave <n>                  skip to the pause before wave n
		--   /dbg killall | freeze          remove all creatures | freeze director + creature AI
		--   /dbg spawn <W1..W19> [n]       spawn creatures in the current room
		--   /dbg room <n>                  teleport yourself to room n
		--   /dbg kit <Pick> <value>        change one tank pick for everyone (Studio only, respawns tanks)
		--   /dbg kit <warrior|archer|...> show | kit <kit> <Pick> <value>   same for the other kits
		--   /dbg lag <ms> | lag off        delay your action requests (Studio; tests the archer's no-lag-comp rule)
		--   /dbg shapes on|off             show / hide the red hit-shape overlay
		--   /dbg models on|off             real models from ServerStorage.Models vs placeholders
		--   /dbg run pullall true|false    PullAllPlayersIntoRun for the next run (Studio only)
		--   /dbg select show | select <Pick> <value>   character-select picks (WhenChoose, Duplicates,
		--                                  WhereSwitch, Remember true|false), Studio only
		CommandAlias = "/dbg",
		DummyType = "TrainingDummy",
		DummySpawnDistance = 10,
		MaxStunSeconds = 10,
		MinLoopSeconds = 0.5,
		MaxFakePingMs = 2000,
	},

	-- Placeholder client feedback and test input. Real controls are an open design question.
	Client = {
		-- Tap = press once; Charge = hold and release; LockOn = press, auto-targets what you face.
		TestBindings = {
			{ Key = Enum.KeyCode.F, Action = "TestStrike", Mode = "Tap" },
			{ Key = Enum.KeyCode.C, Action = "TestCharge", Mode = "Charge" },
			{ Key = Enum.KeyCode.Q, Action = "TestDash", Mode = "Tap" },
			-- (E is the talk / pick-up key: no hidden TestLeap on it; Zora 2, Asta's run 2.12)
			{ Key = Enum.KeyCode.R, Action = "TestBackstab", Mode = "Tap" },
			{ Key = Enum.KeyCode.T, Action = "TestLockOn", Mode = "LockOn" },
			{ Key = Enum.KeyCode.G, Action = "TestGrab", Mode = "Tap" },
		},
		TestMouseAction = "TestStrike", -- left mouse button (when you have no kit)
		-- Held charges: send the current aim this often while charging (ChargeRequest "Aim", inside
		-- NetworkConfig's ChargeRequest rate), and release by yourself this long after MaxSeconds.
		ChargeAimUpdatesPerSecond = 8,
		ChargeAutoReleaseAfterMaxSeconds = 0.02,
		-- With a kit these keys run the kit's moves (they win over the test bindings above).
		-- Left mouse = Basic. Special is the throw instead while you hold someone.
		KitKeys = {
			Basic = Enum.KeyCode.F,
			Charge = Enum.KeyCode.C, -- hold
			Special = Enum.KeyCode.G,
			Escape = Enum.KeyCode.Q, -- kits that have an escape (the archer)
		},
		GuardKey = Enum.KeyCode.X, -- hold
		ReviveKey = Enum.KeyCode.V, -- hold near a Downed ally
		LockOnMinFacingDot = 0.5, -- target must be roughly in front of the camera

		-- Gauche 3: soft aim assist + input feel. Client only: it only picks the aim DIRECTION it sends;
		-- the server still decides every hit from its own positions.
		-- Asta's fresh run 3.12 (Icehowl Pack): over a creature whose armor cut YOUR hit. Same words
		-- as the tutorial's heavy hit.
		ArmorHint = {
			TouchText = "ARMOR! Hold 💥 for a heavy hit",
			KeyText = "ARMOR! Hold {key} for a heavy hit",
			-- Asta's #172 run: pale blue vanished on snow, and the text sat under the world boss line.
			-- Orange on a dark pill, low over the creature.
			Color = Color3.fromRGB(255, 170, 60),
			Background = Color3.fromRGB(24, 20, 16),
			EverySeconds = 2.5, -- at most one at a time
			Seconds = 2.2,
			Width = 300,
			Height = 34,
			Above = 5.5, -- studs over the creature's pivot (#172 run: 3.5 touched the hero's head)
		},
		AttackAssist = {
			Enabled = true,
			Range = 14, -- studs: a living enemy this close is auto-aimed (nearest, front preferred)
			ConeDegrees = 150, -- mouse/keyboard: only enemies inside this cone around the camera
			TouchConeDegrees = 360, -- phone: any direction (no camera aiming on a phone)
			BehindPenalty = 0.6, -- score = distance x (1 + penalty x (1 - facing dot)); front wins ties
			FaceAim = true, -- turn your character to the aim at once, so the swing goes where it hits
			FaceHoldExtraSeconds = 0.1, -- keep facing that way this long after the hit moment
			BufferSeconds = 0.35, -- a press while busy runs as soon as you are free (combos chain)
			HoldRepeatSeconds = 0.12, -- holding Attack (button, mouse or F) keeps attacking
			-- Nir 3.12 (basic attack must feel good to press many times): each basic swing steps you a
			-- little toward the assisted enemy, like top action RPGs. Client only (your own character's
			-- physics); the server still decides every hit. Stops at the enemy's edge, never into a
			-- wall or off a ledge; no enemy in Range = no step.
			Step = {
				Classes = { Warrior = true, Tank = true }, -- kits whose Basic swing steps
				MaxStuds = 2.5, -- longest step per swing
				MinStuds = 0.3, -- shorter than this: don't step at all
				Seconds = 0.12, -- the step is over this long, inside the windup
				EdgeGap = 1.6, -- studs left between your centre and the enemy's edge
				WallGap = 1.5, -- studs kept from a wall in front of you
				LedgeDrop = 4, -- studs: no ground this far under the landing spot = no step
				BodyWidth = 2, -- studs: width of the swept box that looks for walls, fences, pillars
				FloorClearance = 0.4, -- studs: the box starts this far above the floor (steps, ramps)
				MaxStepUp = 1.1, -- studs: a stair at most this high is climbed; a 1.2-stud fence is not
				MaxStairs = 3, -- stairs climbed per step at most
			},
			ChargeBufferSeconds = 1.0, -- a slide-up charge waits this long for the swing to end (finger still down)
			MissText = "miss", -- shown when your swing hits nothing while an enemy was close
			MissCheckRadius = 16, -- studs: "close" for the miss text
			MissColor = Color3.fromRGB(235, 235, 235),
		},

		-- Hit flash on the model that was hit (client CombatFeedback; one per model, a new hit re-arms it).
		-- Nir 5.12 hit-feel pass: a monster flashes WHITE and the flash fades out (top RPG look: a hard
		-- white frame, then gone), instead of a flat pale red that blinked off. A hero hit by a monster
		-- keeps the red (you are hurt). Class FX that own their flash (WarriorFX, ArcherFX) are unchanged.
		FlashSeconds = 0.14, -- full white at the hit, faded to nothing by the end
		FlashFillTransparency = 0.15, -- at the hit (0 = solid); it fades to 1
		FlashColor = Color3.fromRGB(255, 255, 255),
		HeroFlashColor = Color3.fromRGB(255, 80, 80), -- a hero being hit (QUINN Stage 1 look)
		HeroFlashFillTransparency = 0.6,
		DamageNumberSeconds = 0.8,
		DamageNumberRise = 3, -- studs
		DamageNumberColor = Color3.fromRGB(255, 230, 120),

		BarWidth = 100, -- pixels, overhead bar
		BarHeight = 10,
		BarOffsetY = 3.5, -- studs above the model's root part
		BarMaxDistance = 120,
		-- Rarity tag above a wild creature's bar (RarityConfig tiers, WildPackService)
		TierTagWidth = 170, -- pixels
		TierTagHeight = 18,
		TierTagGap = 0.9, -- studs above the bar
		-- Asta 30.11 (phone captures): overhead bars and skill pips with AlwaysOnTop never showed, while
		-- the NPC "!" markers (AlwaysOnTop off, LightInfluence 0) always did. Off = drawn in the world.
		OverheadAlwaysOnTop = false,
		BarFillColor = Color3.fromRGB(90, 220, 110),
		BarBackColor = Color3.fromRGB(40, 40, 40),
		StateLabelHeight = 16, -- pixels, ActionState text under the overhead bar (hidden when Idle)
		-- Only states a player can act on are written under the bar (2.12 quality audit: raw words like
		-- "Windup" / "Recovery" showed on every bar and read as debug text). Others stay blank.
		StateLabelText = {
			Guarding = "Guarding",
			Stunned = "Stunned",
			KnockedDown = "Knocked down",
			Frozen = "Frozen",
			Grabbed = "Grabbed",
			Downed = "Downed",
		} :: { [string]: string },

		ScreenBarWidth = 260, -- pixels, own bar at the bottom of the screen
		-- Phones: narrower, so its right end clears the 💥 button (Asta 3 on #175: they touched on iPhone 7)
		CompactScreenBarWidth = 210,
		ScreenBarHeight = 22,
		ScreenBarBottomOffset = 90,
		CompactScreenBarBottomOffset = 14, -- Gauche 3: phones (UiKit.compact): health sits at the very bottom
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

-- Asta 6 (phone test 2.12): out in the open world a hero's HP never came back (24/120 after
-- minutes), so a new player limped on or walked home. Out of combat it now refills slowly.
-- Arena runs are untouched (RestRegen checks ArenaService.isInArena). Potions still matter mid-fight.
CombatConfig.RestRegen = {
	DelaySeconds = 6, -- no damage taken for this long ...
	FractionPerSecond = 0.04, -- ... then this share of max HP per second (full in ~25 s)
	TickSeconds = 1,
}

deepFreeze(CombatConfig)

return CombatConfig
