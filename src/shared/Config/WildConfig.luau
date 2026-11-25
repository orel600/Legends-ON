--!strict
-- Wild lands (Nir 25.11, open world = Nir's area): creature camps in the forest ring outside the
-- town walls. Walk near a camp and its creatures appear; clear it for coins; it comes back later.
-- At night (drawbridge up) camps get extra creatures and pay more: the town is safe, outside is not.
-- Reuses the arena creature types (WaveConfig.CreatureTypes) and the same combat feel, but every camp
-- is its own leash area (a room id from FirstRoomId up): creatures never chase you out of their camp.
-- Positions are ground points (baseplate top y = 0), in the forest ring 26..120 studs beyond the moat.
-- All numbers are PROPOSALS: tune after a phone playtest.

export type Group = { Type: string, Count: number }

export type Camp = {
	Id: string,
	Name: string, -- player-facing (banner + compass label)
	Position: Vector3,
	Groups: { Group },
	NightExtra: Group?, -- added on top at night
	HealthScale: number, -- x the creature type's MaxHealth
	ClearCoins: number, -- paid to every player near the camp when its last creature falls
	Color: Color3, -- the camp's banner
}

local C = Color3.fromRGB

local WildConfig = {
	FolderName = "WildLands",
	RunId = -1, -- creatures of the wild never belong to an arena run (CreatureService skips them in counts)
	Wave = 0,
	FirstRoomId = 100, -- camp i uses leash room FirstRoomId + i (ArenaService.setRegion)

	TickSeconds = 1,
	CampHalfSize = 42, -- leash box half width: leave it and the camp's creatures stop chasing you
	CampHeight = 40,
	ActivateRange = 90, -- a player this close (and alive) wakes a camp
	SleepSeconds = 30, -- a woken camp with nobody near for this long puts its creatures away
	RespawnSeconds = 120, -- a cleared camp comes back after this
	SpawnRadius = 9, -- creatures stand on a ring this wide around the campfire
	KillCoins = 2, -- per creature you finish
	NightCoinScale = 2, -- kill and clear coins at night

	Camps = {
		{
			Id = "WolfDen",
			Name = "Biter Den",
			Position = Vector3.new(-60, 0, -218),
			Groups = { { Type = "W1", Count = 4 } },
			NightExtra = { Type = "W1", Count = 2 },
			HealthScale = 1,
			ClearCoins = 10,
			Color = C(150, 60, 50),
		},
		{
			Id = "Bog",
			Name = "Spitter Bog",
			Position = Vector3.new(178, 0, -60),
			Groups = { { Type = "W2", Count = 2 }, { Type = "W1", Count = 2 } },
			NightExtra = { Type = "W2", Count = 1 },
			HealthScale = 1,
			ClearCoins = 15,
			Color = C(90, 140, 60),
		},
		{
			Id = "Ridge",
			Name = "Charger Ridge",
			Position = Vector3.new(-180, 0, 10),
			Groups = { { Type = "W3", Count = 2 }, { Type = "W1", Count = 2 } },
			NightExtra = { Type = "W3", Count = 1 },
			HealthScale = 1,
			ClearCoins = 20,
			Color = C(170, 110, 40),
		},
		{
			Id = "Grove",
			Name = "Rotting Grove",
			Position = Vector3.new(50, 0, 175),
			Groups = { { Type = "W5", Count = 1 }, { Type = "W2", Count = 2 } },
			NightExtra = { Type = "W5", Count = 1 },
			HealthScale = 1,
			ClearCoins = 25,
			Color = C(120, 70, 140),
		},
		{
			Id = "Hollow",
			Name = "Brute's Hollow",
			Position = Vector3.new(200, 0, 205),
			Groups = { { Type = "W9", Count = 1 }, { Type = "W1", Count = 2 } },
			NightExtra = { Type = "W3", Count = 1 },
			HealthScale = 0.6, -- a solo player can take the brute
			ClearCoins = 60,
			Color = C(60, 60, 70),
		},
	} :: { Camp },

	Text = {
		Cleared = "{name} cleared!  +{coins} coins",
		ClearedNight = "{name} cleared at night!  +{coins} coins",
		Entered = "{name}", -- shown once when you walk into a camp's area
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

deepFreeze(WildConfig)
return WildConfig
