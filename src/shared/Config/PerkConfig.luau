--!strict
-- Class perks: two per class, bought once each with coins at the trainer in the start area.
-- A perk works only while you play that class. Effects (PerkService):
--   DamageDealt  x(1 + Value) on your hits to creatures
--   DamageTaken  x(1 - Value) on creature hits to you
--   HealOnKill   heal Value x your max health when your hit finishes a creature
--   Execute      x(1 + Value) on hits to a creature below Threshold of its max health
--   Charged      x(1 + Value) on charged attacks
--   LongRange    x(1 + Value) when the target is at least Threshold studs away
--   Behind       x(1 + Value) when you hit a creature from behind
-- PROPOSAL numbers (Nir 24.11): tune after a real playtest.

export type Perk = {
	Id: string,
	Name: string,
	Text: string, -- player-facing description
	Cost: number,
	Effect: string,
	Value: number,
	Threshold: number?,
}

local PerkConfig = {
	Classes = {
		Tank = {
			{
				Id = "Bulwark",
				Name = "Bulwark",
				Text = "Take 15% less damage",
				Cost = 150,
				Effect = "DamageTaken",
				Value = 0.15,
			},
			{
				Id = "SecondWind",
				Name = "Second Wind",
				Text = "Heal 8% when you finish a creature",
				Cost = 300,
				Effect = "HealOnKill",
				Value = 0.08,
			},
		},
		Warrior = {
			{
				Id = "Bloodlust",
				Name = "Bloodlust",
				Text = "Deal 10% more damage",
				Cost = 150,
				Effect = "DamageDealt",
				Value = 0.1,
			},
			{
				Id = "Executioner",
				Name = "Executioner",
				Text = "+35% damage to creatures under 30% health",
				Cost = 300,
				Effect = "Execute",
				Value = 0.35,
				Threshold = 0.3,
			},
		},
		Archer = {
			{
				Id = "KeenEye",
				Name = "Keen Eye",
				Text = "+15% damage to targets 20+ studs away",
				Cost = 150,
				Effect = "LongRange",
				Value = 0.15,
				Threshold = 20,
			},
			{
				Id = "Scavenger",
				Name = "Scavenger",
				Text = "Heal 6% when you finish a creature",
				Cost = 300,
				Effect = "HealOnKill",
				Value = 0.06,
			},
		},
		Mage = {
			{
				Id = "Overcharge",
				Name = "Overcharge",
				Text = "+20% damage on charged attacks",
				Cost = 150,
				Effect = "Charged",
				Value = 0.2,
			},
			{
				Id = "ManaShield",
				Name = "Mana Shield",
				Text = "Take 12% less damage",
				Cost = 300,
				Effect = "DamageTaken",
				Value = 0.12,
			},
		},
		Assassin = {
			{
				Id = "Backstab",
				Name = "Backstab",
				Text = "+30% damage when you hit from behind",
				Cost = 150,
				Effect = "Behind",
				Value = 0.3,
			},
			{
				Id = "ShadowFeast",
				Name = "Shadow Feast",
				Text = "Heal 8% when you finish a creature",
				Cost = 300,
				Effect = "HealOnKill",
				Value = 0.08,
			},
		},
	} :: { [string]: { Perk } },

	-- Once a session, when your coins first cover a perk (Asta's fresh run 3.12: coins piled up unspent)
	Nudge = "{coins} coins buys {perk} at the Trainer in town",

	Trainer = {
		Position = Vector3.new(18, 0, 12), -- start area, opposite the forge
		PromptDistance = 10,
		PromptHoldSeconds = 0.4,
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

deepFreeze(PerkConfig)
return PerkConfig
