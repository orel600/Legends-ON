--!strict
-- Weapon skills (Gauche 3, Nir 30.11: "skills that look great AND have logic behind them, not flat
-- damage"). A crafted Armory weapon (GearConfig.Items, slot Weapon) can carry ONE active skill on its
-- own button (key R, phone "Skill" button, gamepad L1). Each skill is a normal ActionDef (the server
-- times, validates and resolves it like any attack) plus its own rules in WeaponSkillService.
-- New skills (ice, lightning) = one more entry in Skills + ByWeapon, and their rules/FX.
-- All numbers are PROPOSALS: tune after a playtest.

local CombatConfig = require(script.Parent.CombatConfig)

type ActionDef = CombatConfig.ActionDef

export type EmberSlashDef = {
	ActionId: string,
	DisplayName: string,
	Icon: string, -- the phone Skill button's face
	Action: ActionDef,
	-- Scorch: every direct hit with a fire weapon adds a stack (max MaxStacks) to that monster.
	-- Stacks fade after StackSeconds without a new one. The skill CONSUMES them:
	MaxStacks: number,
	StackSeconds: number,
	BonusPerStack: number, -- extra damage per consumed stack
	-- At MaxStacks the slash IGNITES the monster: an explosion around it that hits other monsters
	-- and gives each of them SpreadStacks (fire spreads through a pack).
	IgniteDamage: number,
	IgniteRadius: number,
	IgniteMaxTargets: number,
	SpreadStacks: number,
	-- Every monster the slash hits keeps burning: AfterburnTicks x AfterburnDamage.
	AfterburnTicks: number,
	AfterburnTickSeconds: number,
	AfterburnDamage: number,
	-- Look (client)
	CoreColor: Color3,
	EdgeColor: Color3,
	EmberColor: Color3,
}

export type FrostLanceDef = {
	ActionId: string,
	DisplayName: string,
	Icon: string, -- the phone Skill button's face
	Action: ActionDef,
	-- Chill: every direct hit with an ice weapon adds a stack (max MaxStacks); the lance adds LanceStacks.
	-- At MaxStacks the monster FREEZES (rooted + staggered) for FreezeSeconds. After it thaws it
	-- cannot be chilled again for ImmuneSeconds (no stun-lock; Kat's rule 2).
	MaxStacks: number,
	StackSeconds: number,
	LanceStacks: number,
	SlowSeconds: number, -- each chill also slows this long
	FreezeSeconds: number,
	ImmuneSeconds: number,
	-- SHATTER: the lance (or an Ember Slash) hitting a FROZEN monster breaks the ice: x ShatterMultiplier
	-- damage on it, and ice shards hit monsters within ShardRadius for ShardDamage. Ends the freeze.
	ShatterMultiplier: number,
	ShardDamage: number,
	ShardRadius: number,
	ShardMaxTargets: number,
	CoreColor: Color3,
	EdgeColor: Color3,
}

export type ChainBoltDef = {
	ActionId: string,
	DisplayName: string,
	Icon: string, -- the phone Skill button's face
	Action: ActionDef,
	-- The bolt hits the first monster in front, then JUMPS to up to MaxJumps more (each within
	-- JumpRadius of the last), BURNING (scorched) monsters first; a jump onto a burning monster deals
	-- x BurningMultiplier. Each jump deals JumpShare of the hit.
	MaxJumps: number,
	JumpRadius: number,
	JumpShare: number,
	BurningMultiplier: number,
	-- Static: every direct hit with a storm weapon adds a stack (max MaxStacks). At MaxStacks the next
	-- bolt OVERLOADS it: a shock around it (OverloadDamage within OverloadRadius) and a short stagger,
	-- then OverloadImmuneSeconds before it can be staggered by this again.
	MaxStacks: number,
	StackSeconds: number,
	OverloadDamage: number,
	OverloadRadius: number,
	OverloadStaggerSeconds: number,
	OverloadImmuneSeconds: number,
	CoreColor: Color3,
	EdgeColor: Color3,
}

local WeaponSkillConfig = {
	-- Attributes the server writes on monsters (clients draw the pips from them): one per element.
	StacksAttribute = "ScorchStacks", -- fire
	ChillAttribute = "ChillStacks", -- ice
	StaticAttribute = "StaticStacks", -- storm
	FrozenAttribute = "SkillFrozenUntil", -- server time the ice block melts (client draws the ice)

	Key = Enum.KeyCode.R,
	GamepadButton = Enum.KeyCode.ButtonL1,

	-- Which skill each Armory weapon id carries (ids from GearConfig.Items; unknown ids are ignored,
	-- so the Cindermaw's Jaw id works once that weapon is in the game).
	ByWeapon = {
		EmberEdge = "EmberSlash",
		Dawnbreaker = "EmberSlash",
		CindermawJaw = "EmberSlash",
		Frostbite = "FrostLance",
		RimeclawHeart = "FrostLance", -- the ice showcase weapon, once it is in the game
		Stormcaller = "ChainBolt",
	} :: { [string]: string },

	Skills = {
		EmberSlash = {
			ActionId = "SkillEmberSlash",
			Icon = "🔥",
			DisplayName = "Ember Slash",
			Action = {
				DisplayName = "Ember Slash",
				Windup = 0.22,
				Active = 0.1,
				Recovery = 0.3,
				Cooldown = 6,
				Damage = 18,
				Range = 11,
				MaxTargets = 6,
				Shape = { Kind = "Cone", AngleDegrees = 160 },
				Guardable = true,
				LockOn = false,
				MoveSpeedMultiplier = 0.4,
			} :: ActionDef,
			MaxStacks = 3,
			StackSeconds = 6,
			BonusPerStack = 8,
			IgniteDamage = 22,
			IgniteRadius = 11,
			IgniteMaxTargets = 6,
			SpreadStacks = 2,
			AfterburnTicks = 3,
			AfterburnTickSeconds = 0.6,
			AfterburnDamage = 3,
			CoreColor = Color3.fromRGB(255, 236, 160),
			EdgeColor = Color3.fromRGB(255, 96, 20),
			EmberColor = Color3.fromRGB(255, 150, 40),
		} :: EmberSlashDef,

		FrostLance = {
			ActionId = "SkillFrostLance",
			Icon = "❄️",
			DisplayName = "Frost Lance",
			Action = {
				DisplayName = "Frost Lance",
				Windup = 0.25,
				Active = 0.1,
				Recovery = 0.3,
				Cooldown = 6,
				Damage = 14,
				Range = 15,
				MaxTargets = 5,
				Shape = { Kind = "Box", Width = 4, Height = 5 }, -- a straight line of ice spikes
				Guardable = true,
				LockOn = false,
				MoveSpeedMultiplier = 0.4,
			} :: ActionDef,
			MaxStacks = 3,
			StackSeconds = 6,
			LanceStacks = 2,
			SlowSeconds = 2,
			FreezeSeconds = 1.6,
			ImmuneSeconds = 4,
			ShatterMultiplier = 2,
			ShardDamage = 14,
			ShardRadius = 9,
			ShardMaxTargets = 5,
			CoreColor = Color3.fromRGB(235, 250, 255),
			EdgeColor = Color3.fromRGB(110, 200, 255),
		} :: FrostLanceDef,

		ChainBolt = {
			ActionId = "SkillChainBolt",
			Icon = "⚡",
			DisplayName = "Chain Bolt",
			Action = {
				DisplayName = "Chain Bolt",
				Windup = 0.15,
				Active = 0.1,
				Recovery = 0.3,
				Cooldown = 5,
				Damage = 16,
				Range = 18,
				MaxTargets = 1,
				Shape = { Kind = "Box", Width = 5, Height = 6 },
				Guardable = true,
				LockOn = false,
			} :: ActionDef,
			MaxJumps = 4,
			JumpRadius = 12,
			JumpShare = 0.7,
			BurningMultiplier = 1.5,
			MaxStacks = 3,
			StackSeconds = 6,
			OverloadDamage = 12,
			OverloadRadius = 8,
			OverloadStaggerSeconds = 0.6,
			OverloadImmuneSeconds = 3,
			CoreColor = Color3.fromRGB(250, 250, 255),
			EdgeColor = Color3.fromRGB(170, 140, 255),
		} :: ChainBoltDef,
	},

	-- Client look + HUD (BOB PLACEHOLDER / tunable)
	Fx = {
		ArcRadius = 8, -- studs: the flame crescent's distance from you
		ArcSegments = 16,
		SweepSeconds = 0.16, -- the crescent draws across this long
		FadeSeconds = 0.35,
		IgniteRingSeconds = 0.45,
		ScreenFlashSeconds = 0.25, -- your own slash: a short warm tint of the screen
		ScreenTint = Color3.fromRGB(255, 200, 150),
		PipSize = 14, -- pixels: one pip over a monster per stack
		PipAboveBarStuds = 1.1, -- studs above the monster's health bar
		GroundRingMaxStuds = 6, -- Asta pass 3: no skill ring on the ground wider than this
		IceBlockMaxStuds = 7, -- the frozen ice block is never wider than this
		HudKeyText = "R",
	},
}

return table.freeze(WeaponSkillConfig)
