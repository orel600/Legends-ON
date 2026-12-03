--!strict
-- Room hazards (stage 3, Nir 24.11): the room itself attacks during a wave. Every hit is marked first
-- (a glowing circle, or the ring wall), so the lesson is always "move". Damage ignores guard.
-- Only while a wave is running in that room. PROPOSAL numbers, tune after a playtest.
--   Vents  every EverySeconds, Count circles: some on players (OnPlayersShare), the rest at random
--   Lines  every EverySeconds, a row of circles across the room (east-west) at a player's depth
--   Ring   a wall of fire closing from StartRadius to EndRadius over ShrinkSeconds; outside it hurts

export type Hazard = {
	Kind: "Vents" | "Lines" | "Ring",
	EverySeconds: number?, -- Vents / Lines
	CountByPlayers: { number }?, -- Vents: circles per burst ([n] = players in the room, last for more)
	OnPlayersShare: number?, -- Vents: fraction of the circles aimed at players (0..1)
	Radius: number?, -- Vents / Lines: each circle
	Spacing: number?, -- Lines: centre to centre
	DelaySeconds: number?, -- Vents / Lines: mark -> hit
	Damage: number?, -- Vents / Lines: per circle hit
	StartRadius: number?, -- Ring
	EndRadius: number?,
	ShrinkSeconds: number?,
	DamagePerSecond: number?,
	Centre: Vector3?, -- Ring: offset from the room centre
	Color: Color3,
}

local HazardConfig = {
	-- THE CLOSING RING AND THE CREATURES INSIDE IT (DANA stage23-balance-notes, Orel yes 2.12).
	-- W28's AttackRange is 55 and the ring closes to 28, so the Seer could stand outside the fire
	-- and shoot in: QUINN measured it at 54 studs from the centre with the ring at 28, which left
	-- wave 30 unfinishable for anyone but an archer (a melee player has to leave the ring to reach
	-- it: about 17 s outside at 12 damage a second against 120 health).
	-- So while a ring is up, a creature's movement goal is clamped this far INSIDE it. The Seer
	-- keeps its 55-stud range: it simply has to stand where the fight is.
	RingCreatureMargin = 4,
	-- The ring, published for anything that has to respect it without requiring this service
	-- (CreatureService would be a require cycle: Hazard -> WaveDirector -> Creature). Unset when no
	-- ring is up, which is every room but the last.
	RingCentreAttribute = "Hazard_RingCentre",
	RingRadiusAttribute = "Hazard_RingRadius",
	Enabled = true,
	Rooms = {
		[9] = { -- lava vents
			Kind = "Vents",
			EverySeconds = 3.5,
			CountByPlayers = { 2, 3, 4, 5 },
			OnPlayersShare = 0.5,
			Radius = 6,
			DelaySeconds = 1.6,
			Damage = 18,
			Color = Color3.fromRGB(255, 110, 30),
		},
		[10] = { -- fire lines
			Kind = "Lines",
			EverySeconds = 6,
			Radius = 5,
			Spacing = 10,
			DelaySeconds = 1.8,
			Damage = 20,
			Color = Color3.fromRGB(255, 70, 20),
		},
		[12] = { -- the closing ring (the twins' room)
			Kind = "Ring",
			StartRadius = 62,
			EndRadius = 28,
			ShrinkSeconds = 150,
			DamagePerSecond = 12,
			Centre = Vector3.new(0, 0, -5),
			Color = Color3.fromRGB(255, 90, 30),
		},
	} :: { [number]: Hazard },
	RingSegments = 32, -- wall pieces drawn around the ring
	RingWallHeight = 6,
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end

deepFreeze(HazardConfig)
return HazardConfig
