--!strict
-- Builds the ARCHER kit from a set of choices (normally ArcherKitConfig.Choices).
-- No numbers here: they all come from ArcherKitConfig.

local Config = script.Parent.Parent.Config
local ArcherKitConfig = require(Config.ArcherKitConfig)
local CombatConfig = require(Config.CombatConfig)

type ActionDef = CombatConfig.ActionDef
type KitDef = CombatConfig.KitDef

export type Choices = {
	Combo: string,
	Special: string,
	Escape: string,
	Ammo: string,
}

local Archer = {}

local Arrow = ArcherKitConfig.Arrow

local function arrow(range: number, pierce: number, net: number?): CombatConfig.ProjectileDef
	return {
		Speed = Arrow.Speed,
		Range = range,
		Pierce = pierce,
		SpawnOffset = Arrow.SpawnOffset,
		MaxInFlight = Arrow.MaxInFlight,
		Net = net,
	}
end

function Archer.build(Choices: Choices): KitDef
	local actions: { [string]: ActionDef } = {}

	-- Q1: 3 shots standing still, or 2 shots while walking.
	local moving = Choices.Combo == "TwoMoving"
	local combo = if moving then ArcherKitConfig.Combo.TwoMoving else ArcherKitConfig.Combo.Three
	local steps = #combo.Damage
	for step = 1, steps do
		local isLast = step == steps
		actions[`ArcherShot{step}`] = {
			DisplayName = `Quick Shot {step}`,
			Windup = combo.Windup[step],
			Active = 0.1,
			Recovery = combo.Recovery[step],
			Cooldown = 0,
			Damage = combo.Damage[step],
			Range = Arrow.Range,
			MaxTargets = 1,
			Guardable = true,
			LockOn = false,
			Projectile = arrow(Arrow.Range, 0, nil),
			MoveSpeedMultiplier = combo.MoveSpeedMultiplier,
			ComboNext = if isLast then nil else `ArcherShot{step + 1}`,
			ComboWindow = if isLast then nil else ArcherKitConfig.Combo.WindowSeconds,
			UsesAmmo = true,
		}
	end

	-- Charged piercing arrow: through up to 3 enemies, each Marked (the assassin's opener).
	local Piercing = ArcherKitConfig.Piercing
	actions.ArcherPierce = {
		DisplayName = "Piercing Arrow",
		Windup = Piercing.Windup,
		Active = 0.1,
		Recovery = Piercing.Recovery,
		Cooldown = Piercing.Cooldown,
		Damage = Piercing.Damage,
		Range = Piercing.Range,
		MaxTargets = Piercing.Pierce,
		Guardable = true,
		LockOn = false,
		Charge = {
			MinSeconds = Piercing.ChargeSeconds,
			MaxSeconds = Piercing.ChargeSeconds,
			DamageCurve = { { Fraction = 0, Multiplier = 1 }, { Fraction = 1, Multiplier = 1 } },
		},
		Projectile = arrow(Piercing.Range, Piercing.Pierce - 1, nil),
		StatusOnHit = { Status = "Marked", Seconds = Piercing.MarkSeconds },
		MoveSpeedMultiplier = 0,
		UsesAmmo = true,
	}

	-- Q2: a net (roots one enemy; a netted flyer comes down) or arrow rain on an area.
	if Choices.Special == "Rain" then
		local Rain = ArcherKitConfig.Rain
		actions.ArcherSpecial = {
			DisplayName = "Arrow Rain",
			Windup = Rain.Windup,
			Active = 0.1,
			Recovery = Rain.Recovery,
			Cooldown = Rain.Cooldown,
			Damage = Rain.DamagePerPulse,
			Range = Rain.Range,
			MaxTargets = 20,
			Guardable = true,
			LockOn = false,
			AreaPulses = {
				Range = Rain.Range,
				Radius = Rain.Radius,
				Delay = Rain.LandDelaySeconds,
				Pulses = Rain.Pulses,
				Interval = Rain.IntervalSeconds,
				-- QUINN 12-05: without these the rain always landed 50 studs ahead (no hits, nothing on
				-- screen). The picked AR4 rains on the enemy in front, like the storm.
				ToNearest = true,
				MissRange = Rain.MissRange,
			},
			UsesAmmo = true,
		}
	else
		local Net = ArcherKitConfig.Net
		actions.ArcherSpecial = {
			DisplayName = "Net Shot",
			Windup = Net.Windup,
			Active = 0.1,
			Recovery = Net.Recovery,
			Cooldown = Net.Cooldown,
			Damage = 0,
			Range = Net.Range,
			MaxTargets = 1,
			Guardable = false,
			LockOn = false,
			Projectile = arrow(Net.Range, 0, Net.RootSeconds),
			UsesAmmo = true,
		}
	end

	-- Q3: escape backwards (4 s) or in any direction (6 s). Server-applied movement.
	local Escape = ArcherKitConfig.Escape
	local anyDirection = Choices.Escape == "AnyDirection"
	actions.ArcherEscape = {
		DisplayName = if anyDirection then "Roll" else "Backflip",
		Windup = Escape.Seconds,
		Active = 0,
		Recovery = Escape.Recovery,
		-- MAX 17.11 (decision a): her escape answers a dive mid-shot; it cancels her own shot windup /
		-- active / recovery (a shot cancelled in Windup is not fired; in Active the arrow is already
		-- out), never a stun / freeze / grab / Downed.
		CancelsOwnStates = { "Windup", "Active", "Recovery" },
		Cooldown = if anyDirection then Escape.AnyDirectionCooldown else Escape.BackCooldown,
		Damage = 0,
		Range = 0,
		MaxTargets = 0,
		Guardable = false,
		LockOn = false,
		Movement = {
			Kind = "Dash",
			Distance = Escape.Distance,
			Duration = Escape.Seconds,
			Height = 0,
			Direction = if anyDirection then "Aim" else "Backward",
		},
		Trap = if Escape.Trap.Enabled
			then {
				Delay = Escape.Trap.Delay,
				Radius = Escape.Trap.Radius,
				Damage = Escape.Trap.Damage,
				RootSeconds = Escape.Trap.RootSeconds,
			}
			else nil,
	}

	local loadout = {}
	for id in actions do
		table.insert(loadout, id)
	end
	table.sort(loadout)

	-- No guard (doc): CanGuard = false makes the server refuse the guard key; Guard is only filled
	-- because every kit carries a GuardDef.
	local kit: KitDef = {
		Name = "Archer",
		MaxHealth = ArcherKitConfig.MaxHealth,
		WalkSpeedMultiplier = ArcherKitConfig.WalkSpeedMultiplier,
		Guard = CombatConfig.Guard,
		Actions = actions,
		Loadout = loadout,
		Bindings = {
			Basic = "ArcherShot1",
			Charge = "ArcherPierce",
			Special = "ArcherSpecial",
			Throw = nil,
			Escape = "ArcherEscape",
		},
		Ammo = if Choices.Ammo == "Limited" then ArcherKitConfig.Ammo.MaxArrows else nil,
		CanGuard = false, -- doc: no shield and no guard; her defence is the escape
	}
	return kit
end

return Archer
