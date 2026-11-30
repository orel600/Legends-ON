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

local WeaponSkillConfig = {
	-- Attributes the server writes on monsters (clients draw the flame pips from them).
	StacksAttribute = "ScorchStacks",

	Key = Enum.KeyCode.R,
	GamepadButton = Enum.KeyCode.ButtonL1,

	-- Which skill each Armory weapon id carries (ids from GearConfig.Items; unknown ids are ignored,
	-- so the Cindermaw's Jaw id works once that weapon is in the game).
	ByWeapon = {
		EmberEdge = "EmberSlash",
		Dawnbreaker = "EmberSlash",
		CindermawJaw = "EmberSlash",
	} :: { [string]: string },

	Skills = {
		EmberSlash = {
			ActionId = "SkillEmberSlash",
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
		PipSize = 12, -- pixels: one flame pip over a monster per stack
		PipOffsetY = 4.6, -- studs above the monster's root (over its health bar)
		HudKeyText = "R",
	},
}

return table.freeze(WeaponSkillConfig)
