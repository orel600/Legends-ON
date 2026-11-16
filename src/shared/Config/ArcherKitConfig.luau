--!strict
-- ARCHER kit (docs/concept/archer-kit-v1.md). Everything is a proposal until Orel decides.
--
-- OREL'S 4 PICKS = the 4 lines in Choices. Each answer is a one-line change:
--   Q1 Combo  : "Three" (3 shots, stand still)  | "TwoMoving" (2 shots while walking at 0.8 speed)
--   Q2 Special: "Net" (roots one enemy; a netted flyer is pulled to the floor)  | "Rain" (arrow rain on an area)
--   Q3 Escape : "Back" (jump backwards, 4 s)  | "AnyDirection" (roll where you move, 6 s)
--   Q4 Ammo   : "Unlimited"  | "Limited" (a quiver that refills between waves)
-- Defaults (BOB, per "make decisions if needed"): Three, Net, Back, Unlimited - the doc's own wording
-- for 1.1/1.3/1.4 and no ammo bookkeeping until Orel asks for it.
-- "doc" = DANA's table; "BOB PLACEHOLDER" = not in the doc (DANA to set).
-- The archer has NO guard: her defence is the escape (doc).

export type Combo = "Three" | "TwoMoving"
export type Special = "Net" | "Rain"
export type Escape = "Back" | "AnyDirection"
export type Ammo = "Unlimited" | "Limited"

local ArcherKitConfig = {
	Choices = {
		Combo = "Three" :: Combo, -- Q1
		Special = "Net" :: Special, -- Q2
		Escape = "Back" :: Escape, -- Q3
		Ammo = "Unlimited" :: Ammo, -- Q4
	},

	Options = {
		Combo = { "Three", "TwoMoving" },
		Special = { "Net", "Rain" },
		Escape = { "Back", "AnyDirection" },
		Ammo = { "Unlimited", "Limited" },
	},

	MaxHealth = 90, -- doc
	WalkSpeedMultiplier = 1.05, -- doc

	Arrow = {
		Speed = 120, -- doc: studs per second (straight flight, no drop in v1)
		Range = 60, -- doc: basic shot range (lifetime = range / speed)
		SpawnOffset = Vector3.new(0, 1.5, -2), -- BOB: from the root (up, forward) so it never starts inside her
		MaxInFlight = 8, -- doc: per player; over the cap the oldest is removed
	},

	Combo = {
		WindowSeconds = 0.6, -- tuning-v1 (same as the other kits)
		Three = {
			Damage = { 8, 8, 8 }, -- doc
			-- doc: 0.45 s, 0.45 s, then 0.3 s between shots = windup + 0.1 active + recovery
			Windup = { 0.15, 0.15, 0.1 }, -- BOB PLACEHOLDER (split of the doc's gaps)
			Recovery = { 0.2, 0.2, 0.1 }, -- BOB PLACEHOLDER
			MoveSpeedMultiplier = 0, -- doc: stands still while shooting
		},
		TwoMoving = {
			Damage = { 7, 7 }, -- doc
			Windup = { 0.15, 0.15 }, -- BOB PLACEHOLDER (doc: 0.5 s between shots)
			Recovery = { 0.25, 0.25 }, -- BOB PLACEHOLDER
			MoveSpeedMultiplier = 0.8, -- doc
		},
	},

	Piercing = {
		Damage = 35, -- doc
		ChargeSeconds = 1, -- doc
		Pierce = 3, -- doc: passes through up to 3 enemies, each hit once
		Range = 90, -- doc
		Recovery = 0.5, -- doc
		MarkSeconds = 5, -- doc: leaves "Marked" (the assassin's opener)
		Windup = 0.1, -- BOB PLACEHOLDER
		Cooldown = 1, -- BOB PLACEHOLDER
	},

	Net = {
		RootSeconds = 1.5, -- doc: the target can't move but still attacks
		Range = 40, -- doc
		Cooldown = 10, -- doc
		Windup = 0.2, -- BOB PLACEHOLDER
		Recovery = 0.3, -- BOB PLACEHOLDER
	},

	Rain = {
		DamagePerPulse = 10, -- doc
		Pulses = 3, -- doc: 3 hits over 2 s
		IntervalSeconds = 1, -- doc (3 pulses over 2 s = at 0, 1, 2 s)
		Radius = 8, -- doc
		Range = 50, -- doc
		Cooldown = 10, -- doc
		LandDelaySeconds = 0.6, -- BOB PLACEHOLDER: shot goes up, lands this much later
		Windup = 0.2, -- BOB PLACEHOLDER
		Recovery = 0.3, -- BOB PLACEHOLDER
	},

	Escape = {
		Distance = 12, -- doc
		BackCooldown = 4, -- doc
		AnyDirectionCooldown = 6, -- doc
		Seconds = 0.25, -- BOB PLACEHOLDER
		Recovery = 0.15, -- BOB PLACEHOLDER
	},

	Ammo = {
		MaxArrows = 40, -- BOB PLACEHOLDER (only with Ammo = "Limited")
	},

	-- Placeholder look: a bow on the back (ARI/NOVA replace it).
	Visuals = {
		BowLength = 4,
		Color = Color3.fromRGB(110, 95, 55), -- olive / leather
		Offset = Vector3.new(0, 0.2, 0.7), -- torso space (+Z = backwards)
		RollDegrees = 75,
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

deepFreeze(ArcherKitConfig)

return ArcherKitConfig
