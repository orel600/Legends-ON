--!strict
-- Combat core settings and the action (ability) definition format.
-- Every number here is a PLACEHOLDER until DANA's approved kits arrive; kits drop in as new Actions entries.
--
-- Action timeline (seconds): Windup -> Active -> Recovery. The attacker is busy for the whole timeline.
-- The hit is resolved once, on the server, when Active starts. Cooldown starts when the action starts.
--
-- Hit shapes (all measured from the attacker's HumanoidRootPart, along the aim direction):
--   Box    : a box Width x Height, reaching Range studs forward (aim is flattened to horizontal).
--   Sphere : a ball of Radius, centred Range studs along the aim.
--   Ray    : a straight line of length Range; hits the first combatant, walls block it.

export type HitShape =
	{ Kind: "Box", Width: number, Height: number }
	| { Kind: "Sphere", Radius: number }
	| { Kind: "Ray" }

export type ActionDef = {
	DisplayName: string, -- player-facing, English
	Windup: number,
	Active: number,
	Recovery: number,
	Cooldown: number,
	Damage: number,
	Range: number,
	MaxTargets: number, -- nearest first
	Shape: HitShape,
}

local CombatConfig = {
	-- Replication names (server writes, clients read).
	Tag = "Combatant", -- CollectionService tag on every model that has health
	HealthAttribute = "Health",
	MaxHealthAttribute = "MaxHealth",
	-- "Idle" | "Windup" | "Active" | "Recovery" | "Stunned" | "Dead", on every combatant model.
	ActionStateAttribute = "ActionState",
	-- Cooldown_<ActionId> = server time (workspace:GetServerTimeNow()) when the action is ready again.
	CooldownAttributePrefix = "Cooldown_",

	AimUnitTolerance = 0.05, -- aim from the client must be a unit vector within this much

	PlayerMaxHealth = 100, -- PLACEHOLDER
	PlayerRespawnSeconds = 5, -- PLACEHOLDER
	CharacterLoadSeconds = 10, -- how long the server waits for a new character's Humanoid

	FriendlyFire = false, -- co-op: players never damage players (arenas will change this per match)
	RangeTolerance = 4, -- extra studs allowed between attacker and target centre (big models, latency)
	LineOfSightHeight = 1.5, -- LOS rays start this far above the attacker's root

	-- Actions every player may use until kits exist.
	StarterLoadout = { "TestStrike" },

	Actions = {
		-- The ONE dummy action for testing the pipeline. Not a class move.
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
		} :: ActionDef,
	} :: { [string]: ActionDef },

	-- Test helpers. Everything here works ONLY in Studio; live servers ignore it even if Enabled = true.
	Debug = {
		Enabled = true,
		ShowHitShapes = true, -- briefly show each hit query as a red see-through shape
		HitShapeSeconds = 0.25,
		LogHits = true, -- one server output line per hit or rejection
		-- Chat commands (type in Studio chat):
		--   /dbg dummy            spawn a training dummy 10 studs in front of you
		--   /dbg hp <n>           set your health
		--   /dbg dummyhp <n>      set every NPC's health
		--   /dbg god              toggle your god mode (no damage)
		--   /dbg tp <x> <y> <z>   teleport yourself
		--   /dbg stun <seconds>   stun yourself (interrupts your current action)
		CommandAlias = "/dbg",
		DummyType = "TrainingDummy",
		DummySpawnDistance = 10,
		MaxStunSeconds = 10,
	},

	-- Placeholder client feedback and test input. Real controls are an open design question.
	Client = {
		TestActionId = "TestStrike",
		TestAttackKeys = { Enum.KeyCode.F },
		TestAttackInputTypes = { Enum.UserInputType.MouseButton1 },

		FlashSeconds = 0.15,
		FlashColor = Color3.fromRGB(255, 80, 80),
		DamageNumberSeconds = 0.8,
		DamageNumberRise = 3, -- studs
		DamageNumberColor = Color3.fromRGB(255, 230, 120),

		BarWidth = 100, -- pixels, overhead bar
		BarHeight = 10,
		BarOffsetY = 3.5, -- studs above the model's root part
		BarMaxDistance = 120,
		BarFillColor = Color3.fromRGB(90, 220, 110),
		BarBackColor = Color3.fromRGB(40, 40, 40),

		ScreenBarWidth = 260, -- pixels, own bar at the bottom of the screen
		ScreenBarHeight = 22,
		ScreenBarBottomOffset = 90,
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

deepFreeze(CombatConfig)

return CombatConfig
