--!strict
-- SWORD FIGHTER kit (docs/concept/warrior-kit-v1.md). Everything is a proposal until Orel decides.
--
-- OREL'S 5 PICKS = the 5 lines in Choices. Each answer is a one-line change:
--   Q1 Combo   : "Three" (3 hits)  | "Four" (4th hit = a stab with a step forward)
--   Q2 Charge  : "Spin" (hits everyone around)  | "Overhead" (one target, breaks armor AND guard)
--   Q3 Special : "Lunge" (dash THROUGH one enemy, leaves it Staggered)  | "Launcher" (knocks one enemy into the air)
--   Q4 Guard   : "Partial" (50% blocked, can still move)  | "Heavy" (80% blocked, almost no movement)
--   Q5 CoopRule: "StateBased" (a move creates a state on the enemy; anyone who can use it closes) -
--                assumed, as the doc asks; it is the rule the combat core already follows.
--
-- Numbers marked "doc" come from the doc's table; "BOB PLACEHOLDER" ones are not in the doc (DANA).

export type Combo = "Three" | "Four"
export type Charge = "Spin" | "Overhead"
export type Special = "Lunge" | "Launcher"
export type GuardStyle = "Partial" | "Heavy"

local WarriorKitConfig = {
	Choices = {
		Combo = "Three" :: Combo, -- Q1
		Charge = "Spin" :: Charge, -- Q2
		Special = "Lunge" :: Special, -- Q3
		Guard = "Partial" :: GuardStyle, -- Q4
		CoopRule = "StateBased", -- Q5 (only this rule exists in code)
	},

	-- Allowed values per pick (Studio "/dbg kit warrior <Pick> <value>" checks against these).
	Options = {
		Combo = { "Three", "Four" },
		Charge = { "Spin", "Overhead" },
		Special = { "Lunge", "Launcher" },
		Guard = { "Partial", "Heavy" },
	},

	MaxHealth = 120, -- doc
	WalkSpeedMultiplier = 1, -- doc
	StaggerSeconds = 1, -- doc: "Staggered" lasts this long

	Combo = {
		WindowSeconds = 0.6, -- BOB PLACEHOLDER (same as the tank's)
		Height = 5, -- doc
		Range = 8, -- doc
		Three = {
			Damage = { 10, 10, 16 }, -- doc
			Width = { 4, 4, 6 }, -- doc (third hit wider)
			Windup = { 0.15, 0.15, 0.25 }, -- BOB PLACEHOLDER
			Recovery = { 0.15, 0.15, 0.35 }, -- BOB PLACEHOLDER
		},
		Four = {
			Damage = { 8, 8, 10, 16 }, -- doc
			Width = { 4, 4, 4, 6 }, -- doc ("same shapes"; the finisher wide)
			Windup = { 0.15, 0.15, 0.15, 0.25 }, -- BOB PLACEHOLDER
			Recovery = { 0.15, 0.15, 0.15, 0.4 }, -- BOB PLACEHOLDER
			StabStepStuds = 3, -- BOB PLACEHOLDER: the 4th hit's step forward
		},
		Active = 0.1, -- BOB PLACEHOLDER
	},

	Spin = {
		Damage = 30, -- doc
		ChargeSeconds = 0.8, -- doc
		Radius = 7, -- doc
		Recovery = 0.5, -- doc
		Windup = 0.1, -- BOB PLACEHOLDER
		Cooldown = 1, -- BOB PLACEHOLDER
	},

	Overhead = {
		Damage = 45, -- doc
		ChargeSeconds = 1, -- doc
		Width = 3, -- doc
		Range = 9, -- doc
		Recovery = 0.7, -- doc
		GuardBreakSeconds = 3, -- doc
		Cooldown = 6, -- doc: its own cooldown, so W9 still guards about half the time
		Windup = 0.15, -- BOB PLACEHOLDER
	},

	Lunge = {
		Damage = 20, -- doc
		Distance = 14, -- doc
		Cooldown = 8, -- doc
		Seconds = 0.25, -- BOB PLACEHOLDER: travel time
		PathWidth = 3, -- BOB PLACEHOLDER: how wide the path is when picking the one target to pass through
		Recovery = 0.3, -- BOB PLACEHOLDER
	},

	Launcher = {
		Damage = 18, -- doc
		LiftSeconds = 1.2, -- doc
		Cooldown = 8, -- doc
		LiftHeight = 4, -- BOB PLACEHOLDER
		Range = 6, -- BOB PLACEHOLDER
		Width = 4, -- BOB PLACEHOLDER
		Windup = 0.2, -- BOB PLACEHOLDER
		Recovery = 0.4, -- BOB PLACEHOLDER
	},

	Guard = {
		Partial = { DamageMultiplier = 0.5, MoveSpeedMultiplier = 0.5 }, -- doc: 50% blocked, half speed
		Heavy = { DamageMultiplier = 0.2, MoveSpeedMultiplier = 0.2 }, -- doc 80% blocked; speed BOB PLACEHOLDER
		ArcDegrees = 140, -- doc
		RaiseSeconds = 0.15, -- doc
		ParryWindowSeconds = 0.2, -- doc (the generic window)
		ParryStunSeconds = 1, -- doc
		ParryKnockbackStuds = 4, -- doc
		ParryKnockbackSeconds = 0.2, -- BOB PLACEHOLDER
	},

	-- Placeholder look: a two-handed sword on the back (ARI's model replaces it).
	Visuals = {
		BladeLength = 4.5,
		BladeWidth = 0.35,
		HiltLength = 1.2,
		Color = Color3.fromRGB(170, 170, 180),
		HiltColor = Color3.fromRGB(70, 50, 35),
		Offset = Vector3.new(0, 0.3, 0.75), -- torso space (+Z = backwards)
		RollDegrees = 60,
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

deepFreeze(WarriorKitConfig)

return WarriorKitConfig
