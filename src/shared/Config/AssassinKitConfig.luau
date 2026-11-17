--!strict
-- ASSASSIN kit (docs/concept/assassin-kit-v1.md). Everything is a proposal until Orel decides.
--
-- OREL'S 4 PICKS = the 4 lines in Choices. Each answer is a one-line change:
--   Q1 Combo     : "FourStabs" (4 quick stabs)  | "LatchFourth" (the 4th latches on and lands you behind)
--   Q2 Smoke     : "Vanish" (creatures lose YOU)  | "Blind" (creatures inside the cloud lose their target)
--   Q3 Escape    : "Dash"  | "Latch" (a dash that grabs a ledge at its end and climbs up to 8)
--   Q4 Fragility : "Sharp" (70 HP, grabs hurt x2)  | "Softened" (85 HP, grabs hurt x1.5)
-- Defaults (BOB, per "make decisions if needed", documented): FourStabs, Vanish, Latch, Sharp.
-- DANA warns that LatchFourth + Latch together put the 60-damage backstab on tap; one is enough,
-- so the default takes the ledge latch (it is what the curved blades and the vertical rooms are for)
-- and keeps the plain combo. Vanish = the personal escape this fragile role needs.
-- "doc" = DANA's table; "BOB PLACEHOLDER" = not in the doc. No guard: the escape is the defence.

export type Combo = "FourStabs" | "LatchFourth"
export type Smoke = "Vanish" | "Blind"
export type Escape = "Dash" | "Latch"
export type Fragility = "Sharp" | "Softened"

local AssassinKitConfig = {
	Choices = {
		Combo = "FourStabs" :: Combo, -- Q1
		Smoke = "Vanish" :: Smoke, -- Q2
		Escape = "Latch" :: Escape, -- Q3
		Fragility = "Sharp" :: Fragility, -- Q4
	},

	Options = {
		Combo = { "FourStabs", "LatchFourth" },
		Smoke = { "Vanish", "Blind" },
		Escape = { "Dash", "Latch" },
		Fragility = { "Sharp", "Softened" },
	},

	Fragility = {
		Sharp = { MaxHealth = 70, GrabDamageMultiplier = 2 }, -- doc
		Softened = { MaxHealth = 85, GrabDamageMultiplier = 1.5 }, -- doc
	},
	WalkSpeedMultiplier = 1.15, -- doc

	Combo = {
		WindowSeconds = 0.6, -- tuning-v1 (same as every kit)
		Width = 3, -- doc
		Height = 4, -- doc
		Range = 5, -- doc
		FourStabs = { Damage = { 6, 6, 6, 6 } }, -- doc
		LatchFourth = { Damage = { 5, 5, 5, 6 } }, -- doc
		-- doc: 0.25 s between stabs = windup + 0.1 + recovery
		Windup = 0.1, -- BOB PLACEHOLDER
		Recovery = 0.05, -- BOB PLACEHOLDER
		BehindDistance = 2.5, -- BOB PLACEHOLDER: where the latching 4th hit puts you behind the target
		RepositionSeconds = 0.2, -- BOB PLACEHOLDER
	},

	Backstab = {
		FrontDamage = 15, -- doc
		BehindDamage = 60, -- doc
		ArcDegrees = 100, -- doc: behind = this arc behind the target, measured at the hit
		ChargeSeconds = 0.6, -- doc
		Range = 5, -- doc
		Recovery = 0.5, -- doc
		Cooldown = 4, -- doc
		Width = 3, -- BOB PLACEHOLDER (same as the stabs)
		Windup = 0.1, -- BOB PLACEHOLDER
		WeakPointSeconds = 4, -- doc
		WeakPointMultiplier = 1.5, -- doc: another player's charged hit consumes it for x1.5
	},

	Smoke = {
		Radius = 10, -- doc
		Seconds = 2, -- doc
		Cooldown = 12, -- doc
		Windup = 0.1, -- BOB PLACEHOLDER
		Recovery = 0.2, -- BOB PLACEHOLDER
	},

	Escape = {
		Distance = 10, -- doc
		Cooldown = 3, -- doc
		LatchMaxRise = 8, -- doc
		Seconds = 0.2, -- BOB PLACEHOLDER
		ClimbSeconds = 0.25, -- BOB PLACEHOLDER
		Recovery = 0.1, -- BOB PLACEHOLDER
	},

	-- Placeholder look: two curved blades on the back (NOVA/ARI replace them).
	Visuals = {
		BladeLength = 2.2,
		Color = Color3.fromRGB(70, 70, 75), -- graphite
		AccentColor = Color3.fromRGB(110, 25, 35), -- bordeaux
		Offset = Vector3.new(0, -0.2, 0.7),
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

deepFreeze(AssassinKitConfig)

return AssassinKitConfig
