--!strict
-- Class skills that unlock with the hero level (Gauche 4, Nir 30.11). THE ONE FILE TO EDIT:
-- every skill's level, name, icon, timing, damage, cooldown and logic numbers live here.
--
-- How it works for the player:
--   * Every class gets a new skill at level 5, 15 and 30 (UnlockLevels).
--   * There are 2 skill buttons (Slots). The player picks what goes on them in the Skills screen
--     (Menu -> Skills on a phone, K or the Skills button on PC): any unlocked class skill, or the
--     equipped Armory weapon's skill ("Weapon", e.g. Ember Slash). Empty buttons fill themselves.
--   * Phone: one big Attack button + at most 4 small icons (Special, Guard or Dodge, Skill 1,
--     Skill 2). Nothing else is added.
--
-- Each skill is a normal ActionDef (the server times, validates and resolves it like any attack;
-- field meanings: CombatConfig.ActionDef) plus Effects: small, named rules ClassSkillService runs.
-- Effects you can mix on any skill (all optional):
--   Expose    {Seconds, DamageTaken}            hit monsters take x DamageTaken from every player
--   Mark      {Seconds, DamageTaken, JumpRadius, MaxJumps}  Expose that jumps on when the target dies
--   VsExposed {Multiplier}                     bonus on Exposed (or marked) monsters
--   VsStatus  {Statuses, Multiplier}            bonus on monsters that are slowed, frozen...
--   Execute   {Below, Multiplier}               bonus on monsters under Below of their health
--   ResetOnKill = true                          a kill with this skill makes it ready again
--   PointBlank {Within, Multiplier}             bonus on monsters within Within studs of you
--   Shield    {Base, PerEnemy, MaxEnemies, Radius, Seconds, Thorns}  a barrier that soaks damage
--   Buff      {Seconds, DamageMultiplier, ExtendPerHit, MaxSeconds, Radius, StaggerSeconds}
--   HealPerHit {Amount, CapPerCast}             heal yourself for every monster hit
--   Pulses    {Count, Interval, Radius, Damage} extra hits around you after the first one
--   Lashes    {Times, Radius, Damage}           hits around you DURING the windup, at Times (s from the start)
--   Pull      {Studs}                           each hit drags the monster toward the area centre
--   CoreBonus {Radius, Multiplier}              bonus near the centre of a ground area
--   Burn      {Ticks, Interval, Damage}         keeps burning after the hit
--   BurnGround {Ticks, Interval, Damage, Radius} the ground area keeps burning: every tick hits each monster
--                                               standing in it (walking in counts, walking out stops it)
--   Status    {Status, Seconds}                 a timed status on every hit (area skills)
--   Ambush    {Seconds, Multiplier}             your NEXT hit with anything else deals x Multiplier
--   Poison    {AddStacks, MaxStacks, Seconds, TickSeconds, DamagePerStack, BasicHitsAdd, SpreadRadius}
--   VsPoison  {PerStack}                        +PerStack damage for each poison stack on the target
-- Rules for every effect (Kat 30.11): capped, no stun-lock (bosses ignore stagger/launch/pull),
-- statuses in their own colour, impacts short and small on a phone.
--
-- Arena: class skills are open-world only (ArenaToo = false) so Orel's arena balance stays as is.
-- All numbers are PROPOSALS: tune after a playtest.

local CombatConfig = require(script.Parent.CombatConfig)

type ActionDef = CombatConfig.ActionDef

export type Effects = {
	Expose: { Seconds: number, DamageTaken: number }?,
	Mark: { Seconds: number, DamageTaken: number, JumpRadius: number, MaxJumps: number }?,
	VsExposed: { Multiplier: number }?,
	VsStatus: { Statuses: { string }, Multiplier: number }?,
	Execute: { Below: number, Multiplier: number }?,
	ResetOnKill: boolean?,
	PointBlank: { Within: number, Multiplier: number }?,
	Shield: {
		Base: number,
		PerEnemy: number,
		MaxEnemies: number,
		Radius: number,
		Seconds: number,
		Thorns: number,
	}?,
	Buff: {
		Seconds: number,
		DamageMultiplier: number,
		ExtendPerHit: number,
		MaxSeconds: number,
		Radius: number,
		StaggerSeconds: number,
	}?,
	HealPerHit: { Amount: number, CapPerCast: number }?,
	Pulses: { Count: number, Interval: number, Radius: number, Damage: number }?,
	Lashes: { Times: { number }, Radius: number, Damage: number }?,
	Pull: { Studs: number, NotActive: boolean? }?,
	CoreBonus: { Radius: number, Multiplier: number }?,
	Burn: { Ticks: number, Interval: number, Damage: number }?,
	BurnGround: { Ticks: number, Interval: number, Damage: number, Radius: number }?,
	Status: { Status: string, Seconds: number }?,
	Ambush: { Seconds: number, Multiplier: number }?,
	Poison: {
		AddStacks: number,
		MaxStacks: number,
		Seconds: number,
		TickSeconds: number,
		DamagePerStack: number,
		BasicHitsAdd: number,
		SpreadRadius: number,
	}?,
	VsPoison: { PerStack: number }?,
}

export type SkillDef = {
	Id: string, -- also its ActionId (unique across the game)
	Class: string, -- Tank | Warrior | Archer | Mage | Assassin
	Level: number, -- hero level that unlocks it
	DisplayName: string, -- player-facing, English
	Icon: string, -- the button's face: one emoji
	Description: string, -- one short line for the Skills screen
	Color: Color3, -- main colour of its effects and its card
	Action: ActionDef,
	Effects: Effects,
}

local Skills: { SkillDef } = {
	-- ===================== TANK: the wall that opens monsters up =====================
	{
		Id = "ClassTankQuake",
		Class = "Tank",
		Level = 5,
		DisplayName = "Quake Stomp",
		Icon = "🌋", -- (💥 is the heavy-hit button)
		Description = "Stomp: cracks the ground around you. Hit monsters are EXPOSED (+25% damage taken).",
		Color = Color3.fromRGB(255, 170, 70),
		Action = {
			DisplayName = "Quake Stomp",
			Windup = 0.35,
			Active = 0.1,
			Recovery = 0.35,
			Cooldown = 8,
			Damage = 14,
			Range = 10, -- AreaBox: Range is only the server's distance check, keep it >= half the box
			MaxTargets = 8,
			Shape = { Kind = "AreaBox", Size = Vector3.new(18, 8, 18) },
			Guardable = true,
			LockOn = false,
			MoveSpeedMultiplier = 0,
			StatusOnHit = { Status = "Staggered", Seconds = 0.5 },
		},
		Effects = {
			Expose = { Seconds = 5, DamageTaken = 1.25 },
		},
	},
	{
		Id = "ClassTankBulwark",
		Class = "Tank",
		Level = 15,
		DisplayName = "Iron Bulwark",
		Icon = "🏰", -- (🪨 drew as an empty box on phones; 🛡️ is the Guard button)
		Description = "A stone barrier: bigger the more monsters are around you. Attackers get hurt back.",
		Color = Color3.fromRGB(150, 200, 255),
		Action = {
			DisplayName = "Iron Bulwark",
			Windup = 0.15,
			Active = 0.05,
			Recovery = 0.2,
			Cooldown = 14,
			Damage = 0,
			Range = 0,
			MaxTargets = 0,
			Guardable = true,
			LockOn = false,
		},
		Effects = {
			Shield = { Base = 25, PerEnemy = 10, MaxEnemies = 5, Radius = 14, Seconds = 6, Thorns = 6 },
		},
	},
	{
		Id = "ClassTankTitan",
		Class = "Tank",
		Level = 30,
		DisplayName = "Titan Slam",
		Icon = "🔨",
		Description = "Leap and slam: knocks monsters down. EXPOSED monsters take +50% on top.",
		Color = Color3.fromRGB(255, 120, 40),
		Action = {
			DisplayName = "Titan Slam",
			-- Orel 12-04 ("the jump is disappointing too"): a higher leap with hang time. +0.15 windup,
			-- within the L30 long-cooldown cap (clip-hit-timing.md: +0.15 max, cooldown >= 15 s).
			Windup = 0.7,
			Active = 0.1,
			Recovery = 0.45,
			Cooldown = 18,
			-- 5 hits (MAX 3.12, ARI's clip): 4 one-handed lashes in the spinning leap (Effects.Lashes) and
			-- the landing. Same total as the old single 30: 4 x 6 + 6. (Damage_legacy = 30.)
			Damage = 6,
			Range = 12, -- AreaBox: the server's distance check, >= half the box
			MaxTargets = 8,
			Shape = { Kind = "AreaBox", Size = Vector3.new(20, 10, 20) },
			Guardable = true,
			LockOn = false,
			-- CombatantPadding -1: QUINN 12-04, the default 2 stopped the leap 9.9 studs into a 16-stud
			-- target (the cast meets the target's front ~4 studs before its centre); now it lands against
			-- them (~13 studs, bodies touching), never inside their collider.
			Movement = {
				Kind = "Leap",
				Distance = 16,
				Duration = 0.6,
				Height = 10,
				StartDelay = 0.08,
				Hang = 3.5,
				CombatantPadding = -1,
			},
			Knockdown = 1.0,
			TellSeconds = 0.7,
		},
		Effects = {
			VsExposed = { Multiplier = 1.5 },
			-- the clip's "Hit" markers in the windup (Tank_Skill_TitanSlam_Windup frames 10, 16, 22, 28)
			Lashes = { Times = { 0.167, 0.267, 0.367, 0.467 }, Radius = 10, Damage = 6 },
		},
	},

	-- ===================== WARRIOR: keeps swinging, keeps standing =====================
	{
		Id = "ClassWarriorWhirl",
		Class = "Warrior",
		Level = 5,
		DisplayName = "Whirlwind",
		Icon = "🌀",
		Description = "Spin with your blade: 3 hits around you, and every monster hit heals you.",
		Color = Color3.fromRGB(200, 235, 255),
		Action = {
			DisplayName = "Whirlwind",
			Windup = 0.12,
			Active = 0.5,
			Recovery = 0.25,
			Cooldown = 8,
			Damage = 7,
			Range = 0,
			MaxTargets = 8,
			Shape = { Kind = "Sphere", Radius = 9 },
			Guardable = true,
			LockOn = false,
			MoveSpeedMultiplier = 0.55,
		},
		Effects = {
			Pulses = { Count = 2, Interval = 0.22, Radius = 9, Damage = 7 },
			HealPerHit = { Amount = 2, CapPerCast = 24 },
		},
	},
	{
		Id = "ClassWarriorCry",
		Class = "Warrior",
		Level = 15,
		DisplayName = "Battle Cry",
		Icon = "📯",
		Description = "Roar: nearby monsters flinch, you deal +30% damage. Every hit keeps the fury going.",
		Color = Color3.fromRGB(255, 70, 60),
		Action = {
			DisplayName = "Battle Cry",
			Windup = 0.2,
			Active = 0.05,
			Recovery = 0.25,
			Cooldown = 16,
			Damage = 0,
			Range = 0,
			MaxTargets = 0,
			Guardable = true,
			LockOn = false,
			MoveSpeedMultiplier = 0.5,
		},
		Effects = {
			Buff = {
				Seconds = 6,
				DamageMultiplier = 1.3,
				ExtendPerHit = 0.4,
				MaxSeconds = 10,
				Radius = 10,
				StaggerSeconds = 0.5,
			},
		},
	},
	{
		Id = "ClassWarriorSkyfall",
		Class = "Warrior",
		Level = 30,
		DisplayName = "Skyfall Blade",
		Icon = "🗡️",
		Description = "Leap onto a monster with a blade of light. Double damage on monsters under 30% health.",
		Color = Color3.fromRGB(255, 235, 150),
		Action = {
			DisplayName = "Skyfall Blade",
			Windup = 0.6,
			Active = 0.1,
			Recovery = 0.4,
			Cooldown = 16,
			Damage = 32,
			Range = 22,
			MaxTargets = 6,
			Shape = { Kind = "AreaBox", Size = Vector3.new(14, 10, 14) },
			Guardable = true,
			LockOn = true,
			Movement = { Kind = "Leap", Distance = 22, Duration = 0.5, Height = 9, ToTarget = true },
			StatusOnHit = { Status = "Staggered", Seconds = 0.6 },
			TellSeconds = 0.6,
		},
		Effects = {
			Execute = { Below = 0.3, Multiplier = 2 },
		},
	},

	-- ===================== ARCHER: mark it, then rain on it =====================
	{
		Id = "ClassArcherFan",
		Class = "Archer",
		Level = 5,
		DisplayName = "Fan Volley",
		Icon = "🏹", -- (🪶 drew as an empty box on phones)
		Description = "Five arrows in a fan that slow. Monsters close to you take +50%.",
		Color = Color3.fromRGB(170, 255, 140),
		Action = {
			DisplayName = "Fan Volley",
			Windup = 0.2,
			Active = 0.05,
			Recovery = 0.3,
			Cooldown = 7,
			Damage = 11,
			Range = 20,
			MaxTargets = 6,
			Shape = { Kind = "Cone", AngleDegrees = 70 },
			Guardable = true,
			LockOn = false,
			MoveSpeedMultiplier = 0.4,
			StatusOnHit = { Status = "Slowed", Seconds = 1.5 },
		},
		Effects = {
			PointBlank = { Within = 8, Multiplier = 1.5 },
		},
	},
	{
		Id = "ClassArcherMark",
		Class = "Archer",
		Level = 15,
		DisplayName = "Hunter's Mark",
		Icon = "🎯",
		Description = "A long shot that MARKS a monster: +35% damage from everyone. When it dies the mark jumps on.",
		Color = Color3.fromRGB(255, 60, 90),
		Action = {
			DisplayName = "Hunter's Mark",
			Windup = 0.25,
			Active = 0.05,
			Recovery = 0.3,
			Cooldown = 12,
			Damage = 10,
			Range = 40,
			MaxTargets = 1,
			Shape = { Kind = "Ray" },
			Guardable = true,
			LockOn = false,
			MoveSpeedMultiplier = 0.4,
		},
		Effects = {
			Mark = { Seconds = 8, DamageTaken = 1.35, JumpRadius = 20, MaxJumps = 2 },
		},
	},
	{
		Id = "ClassArcherStorm",
		Class = "Archer",
		Level = 30,
		DisplayName = "Arrow Storm",
		Icon = "🌧️",
		Description = "Arrows rain on an area for 2 seconds. Double damage on EXPOSED or marked monsters.",
		Color = Color3.fromRGB(140, 230, 255),
		Action = {
			DisplayName = "Arrow Storm",
			Windup = 0.45, -- L30 telegraph (+0.15, option d, clip-hit-timing.md)
			Active = 0.1,
			Recovery = 0.35,
			Cooldown = 18,
			Damage = 6,
			Range = 22,
			MaxTargets = 10,
			AreaPulses = { Range = 22, Radius = 9, Delay = 0.45, Pulses = 6, Interval = 0.3, ToNearest = true },
			Guardable = true,
			LockOn = false,
			MoveSpeedMultiplier = 0.4,
		},
		Effects = {
			VsExposed = { Multiplier = 2 },
			Status = { Status = "Slowed", Seconds = 0.6 },
		},
	},

	-- ===================== MAGE: pull them in, then drop the sky =====================
	{
		Id = "ClassMageMissiles",
		Class = "Mage",
		Level = 5,
		DisplayName = "Arcane Missiles",
		Icon = "🔮",
		Description = "Three seeking missiles. +60% on monsters that are slowed, stunned or frozen.",
		Color = Color3.fromRGB(190, 120, 255),
		Action = {
			DisplayName = "Arcane Missiles",
			Windup = 0.25,
			Active = 0.05,
			Recovery = 0.3,
			Cooldown = 7,
			Damage = 12,
			Range = 22,
			MaxTargets = 3,
			Shape = { Kind = "Box", Width = 5, Height = 6 },
			Guardable = true,
			LockOn = false,
			MoveSpeedMultiplier = 0.4,
		},
		Effects = {
			VsStatus = { Statuses = { "Slowed", "Staggered", "Frozen", "Rooted" }, Multiplier = 1.6 },
		},
	},
	{
		Id = "ClassMageWell",
		Class = "Mage",
		Level = 15,
		DisplayName = "Gravity Well",
		Icon = "🌌",
		Description = "A vortex that pulls monsters together and slows them. Perfect before a Meteor.",
		Color = Color3.fromRGB(120, 90, 255),
		Action = {
			DisplayName = "Gravity Well",
			Windup = 0.3,
			Active = 0.05,
			Recovery = 0.3,
			Cooldown = 14,
			Damage = 4,
			Range = 16,
			MaxTargets = 8,
			AreaPulses = { Range = 16, Radius = 9, Delay = 0.3, Pulses = 5, Interval = 0.35, ToNearest = true },
			Guardable = false,
			LockOn = false,
			MoveSpeedMultiplier = 0.4,
		},
		Effects = {
			-- per pulse (AreaPulses.Pulses = 5); NotActive: Idle, Windup and Recovery targets are pulled,
			-- never one in its own Active (DANA 12-04)
			Pull = { Studs = 3, NotActive = true },
			Status = { Status = "Slowed", Seconds = 0.6 },
		},
	},
	-- MG9 Rune Prison (coordinator 12-05: a 4th pickable Mage skill, in the Skills-screen pool next to
	-- Gravity Well; no new button, kit A stays 5). No DANA numbers for MG9 in docs/concept: mirrors the
	-- other L15 Mage skill (Gravity Well: cooldown 14, ~20 damage over its pulses, not guardable). Six
	-- pulses on the sample's six rune strikes (MageFXData MG9 hits 1.0 -> 3.75 s), each re-roots.
	{
		Id = "ClassMagePrison",
		Class = "Mage",
		Level = 15,
		DisplayName = "Rune Prison",
		Icon = "🔷",
		Description = "A cage of frost runes: monsters inside are rooted in place and chipped.",
		Color = Color3.fromRGB(150, 220, 255),
		Action = {
			DisplayName = "Rune Prison",
			Windup = 0.3,
			Active = 0.05,
			Recovery = 0.3,
			Cooldown = 14,
			Damage = 3, -- per pulse: 18 over 6 (Gravity Well: 4 x 5 = 20)
			Range = 16,
			MaxTargets = 8,
			AreaPulses = { Range = 16, Radius = 6, Delay = 0.3, Pulses = 6, Interval = 0.55, ToNearest = true },
			Guardable = false,
			LockOn = false,
			MoveSpeedMultiplier = 0.4,
		},
		Effects = {
			Status = { Status = "Rooted", Seconds = 0.7 }, -- per pulse, so held for the prison's ~3 s
		},
	},
	{
		Id = "ClassMageMeteor",
		Class = "Mage",
		Level = 30,
		DisplayName = "Meteor",
		Icon = "☄️",
		Description = "Call a blazing meteor: +40% in the centre, SHATTERS frozen or rooted monsters (+50%), the ground burns.",
		Color = Color3.fromRGB(255, 110, 40),
		Action = {
			DisplayName = "Meteor",
			Windup = 0.5, -- L30 telegraph (+0.15, option d, clip-hit-timing.md)
			Active = 0.05,
			Recovery = 0.35,
			Cooldown = 20,
			Damage = 40,
			Range = 22,
			MaxTargets = 10,
			AreaPulses = { Range = 22, Radius = 8, Delay = 1.0, Pulses = 1, Interval = 0.1, ToNearest = true },
			Guardable = true,
			LockOn = false,
			MoveSpeedMultiplier = 0.4,
		},
		Effects = {
			CoreBonus = { Radius = 3.5, Multiplier = 1.4 },
			-- SHATTER (Nir 12-09, fire + ice): Rune Prison roots, the Mage's cold freezes -> the meteor breaks
			-- them. A direct hit on a Frozen monster also ends the freeze (CoopService shatter).
			VsStatus = { Statuses = { "Frozen", "Rooted" }, Multiplier = 1.5 },
			-- the fire left in the crater burns whoever stands in it (Nir 12-11: "the fire that stays does DoT to
			-- monsters in range"); replaces the 4 x 4 burn on the hit targets only. MeteorFXConfig.BurnSeconds matches.
			BurnGround = { Ticks = 6, Interval = 0.5, Damage = 4, Radius = 8 },
			Status = { Status = "Staggered", Seconds = 0.8 },
		},
	},

	-- ===================== ASSASSIN: poison, vanish, finish =====================
	{
		Id = "ClassAssassinStep",
		Class = "Assassin",
		Level = 5,
		DisplayName = "Shadow Step",
		Icon = "🌑",
		Description = "Dash through a monster. Your next hit within 3 seconds is an AMBUSH: +60%.",
		Color = Color3.fromRGB(160, 90, 255),
		Action = {
			DisplayName = "Shadow Step",
			Windup = 0.18,
			Active = 0.05,
			Recovery = 0.2,
			Cooldown = 7,
			Damage = 14,
			Range = 14,
			MaxTargets = 1,
			Guardable = true,
			LockOn = false,
			Lunge = { Distance = 14, Seconds = 0.18, PathWidth = 4 },
		},
		Effects = {
			Ambush = { Seconds = 3, Multiplier = 1.6 },
		},
	},
	{
		Id = "ClassAssassinVenom",
		Class = "Assassin",
		Level = 15,
		DisplayName = "Venom Fan",
		Icon = "🧪",
		Description = "Throw poisoned knives. Poison stacks (max 5); your hits add more; it spreads when they die.",
		Color = Color3.fromRGB(120, 255, 90),
		Action = {
			DisplayName = "Venom Fan",
			Windup = 0.15,
			Active = 0.05,
			Recovery = 0.25,
			Cooldown = 10,
			Damage = 5,
			Range = 12,
			MaxTargets = 6,
			Shape = { Kind = "Cone", AngleDegrees = 100 },
			Guardable = true,
			LockOn = false,
			MoveSpeedMultiplier = 0.5,
		},
		Effects = {
			Poison = {
				AddStacks = 2,
				MaxStacks = 5,
				Seconds = 5,
				TickSeconds = 1,
				DamagePerStack = 2,
				BasicHitsAdd = 1,
				SpreadRadius = 10,
			},
		},
	},
	{
		Id = "ClassAssassinReaper",
		Class = "Assassin",
		Level = 30,
		DisplayName = "Death Mark",
		Icon = "💀",
		Description = "Blink to a monster and strike: x3 under 35% health, +15% per poison. A kill resets it.",
		Color = Color3.fromRGB(255, 40, 70),
		Action = {
			DisplayName = "Death Mark",
			Windup = 0.45, -- L30 telegraph (+0.15, option d, clip-hit-timing.md)
			Active = 0.05,
			Recovery = 0.3,
			Cooldown = 16,
			Damage = 22,
			Range = 18,
			MaxTargets = 1,
			Shape = { Kind = "Box", Width = 5, Height = 6 },
			Guardable = true,
			LockOn = true,
			Movement = { Kind = "Dash", Distance = 18, Duration = 0.2, Height = 0, ToTarget = true },
		},
		Effects = {
			Execute = { Below = 0.35, Multiplier = 3 },
			VsPoison = { PerStack = 0.15 },
			ResetOnKill = true,
		},
	},
}

local ClassSkillConfig = {
	Skills = Skills,
	UnlockLevels = { 5, 15, 30 }, -- shown in the Skills screen as "Lv 5 / 15 / 30"
	Slots = 2, -- skill buttons; with Special + Guard/Dodge that is the phone's 4 small icons
	WeaponSlotId = "Weapon", -- a slot holding this = the equipped Armory weapon's skill (WeaponSkillConfig)
	ArenaToo = false, -- false: class skills only outside Orel's arena (like the Armory powers)
	ArenaHalfWidth = 300, -- studs around ArenaConfig.Origin.X that count as the arena (GearService rule)

	-- Keys: slot 1, slot 2 (PC and gamepad). Slot 1 keeps the old weapon skill key R / L1.
	Keys = { Enum.KeyCode.R, Enum.KeyCode.T },
	GamepadButtons = { Enum.KeyCode.ButtonL1, Enum.KeyCode.DPadUp },
	OpenScreenKey = Enum.KeyCode.K, -- PC: open / close the Skills screen

	-- Saved data: PlayerData.SkillLoadout = { V = SaveVersion, ByClass = { [class] = { slot1, slot2 } } }.
	-- Bump SaveVersion and add a step in ClassSkillService.migrate when this shape changes.
	SaveVersion = 1,

	-- Status attributes the server writes on monsters (clients draw them)
	ExposedStatus = "Exposed", -- StatusService status: attribute ExposedUntil
	MarkedAttribute = "HunterMarked", -- true while Hunter's Mark sits on it
	PoisonAttribute = "PoisonStacks",
	ShieldAttribute = "SkillShield", -- on the player's character: shield points left
	BuffAttribute = "SkillBuffUntil", -- on the player's character: server time the buff ends
	AmbushAttribute = "SkillAmbushUntil", -- on the player's character

	-- Client look (all effects stay small on a phone: no ground disc wider than MaxGroundStuds)
	Fx = {
		MaxGroundStuds = 6,
		ExposedColor = Color3.fromRGB(255, 170, 70),
		MarkColor = Color3.fromRGB(255, 60, 90),
		PoisonColor = Color3.fromRGB(120, 255, 90),
		ShieldColor = Color3.fromRGB(150, 200, 255),
		BuffColor = Color3.fromRGB(255, 70, 60),
		NewSkillToastSeconds = 6,
	},
}

-- Sanity: ids unique, every skill on a known unlock level.
local seen: { [string]: boolean } = {}
for _, skill in Skills do
	assert(not seen[skill.Id], `ClassSkillConfig: duplicate skill id {skill.Id}`)
	seen[skill.Id] = true
	assert(table.find(ClassSkillConfig.UnlockLevels, skill.Level), `ClassSkillConfig: {skill.Id} level {skill.Level}`)
end

return table.freeze(ClassSkillConfig)
