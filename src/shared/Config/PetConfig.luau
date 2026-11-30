--!strict
-- Pets (Nir 30.11, idea #4): eggs at the Pet Nest on the fountain square, bought with coins or wood + stone.
-- An egg hatches one pet by rarity weight. The equipped pet follows its owner (client-side, cosmetic)
-- and gives a small bonus: more coins, XP or gathered wood / stone (server, via Boosts).
-- Saved in PlayerData: Pets = { [PetId] = count hatched }, Pet = equipped id ("" = none).
-- Models: a template at ServerStorage.Models.Pets.<PetId> is used when present (real 3D later);
-- otherwise a simple placeholder built from parts (PetService). 3D models (hyper3d-lowpoly, 30.11) are
-- scaled to Height, their pivot moved to the bottom centre and turned by ModelYaw (a GLB faces +Z). All numbers are PROPOSALS: tune after playtests.

export type Bonus = { Coins: number?, Xp: number?, Gather: number? } -- extra share, 0.1 = +10%

export type Pet = {
	Name: string, -- player-facing
	Rarity: string, -- key of Rarities
	Home: string, -- where it comes from (story line on hatch)
	Bonus: Bonus,
	Look: string, -- placeholder builder: "Mossling" | "Rimepup" | "Cinderkit" | "Gnarlet"
	Color: Color3, -- main body colour
	Accent: Color3, -- leaf / ears / glow / horns
	Hover: number, -- studs above the ground (0 = walks on it)
	Height: number, -- 3D model only: scaled to this many studs tall
	Glow: Color3?, -- 3D model only: a soft light on the pet (the placeholders have their own)
}

export type Egg = {
	Label: string,
	Coins: number?, -- price in coins, or
	Resources: { [string]: number }?, -- price in gathered items ({ Wood = 30, Stone = 15 })
	Weights: { [string]: number }, -- [PetId] = chance weight
	Color: Color3,
	Spots: Color3,
	Slot: number, -- 1, 2 on the nest
}

local C = Color3.fromRGB

local PetConfig = {
	-- The nest stands on the fountain square, opposite the notice board, facing the fountain.
	Nest = { Position = Vector3.new(-11, 0, -40), Yaw = -48, Sign = "Pet Nest" },
	ModelYaw = 180, -- degrees added to an imported pet model so its face looks forward (check in Studio)
	SlotSpacing = 3, -- between egg pedestals, along the nest front
	PromptDistance = 8,
	PromptHoldSeconds = 0.6,
	HatchCooldown = 1.5, -- seconds between two hatches for one player (no prompt spam)
	DuplicateCoins = 25, -- a pet you already have gives these coins back
	-- Pity: after this many hatches in a row without a pet of this rarity (or rarer), the next egg
	-- gives one for sure. Saved per player in PetPity. Weights alone give Gnarlet ~1 in 100.
	Pity = { Epic = 25, Legendary = 80 },
	PityHintBelow = 10, -- say "Legendary in N hatches!" once this few are left
	-- Coin rewards with these reasons never get a pet bonus (refunds, quests, selling already-boosted wood).
	NoBoostReasons = { quest = true, refund = true, ["armory refund"] = true, trade = true },

	Rarities = {
		Common = { Order = 1, Color = C(200, 200, 200) },
		Rare = { Order = 2, Color = C(80, 150, 255) },
		Epic = { Order = 3, Color = C(180, 90, 240) },
		Legendary = { Order = 4, Color = C(255, 190, 40) },
	},

	Pets = {
		Mossling = {
			Name = "Mossling",
			Rarity = "Common",
			Home = "sprouted from a mossy stump in the forest",
			Bonus = { Gather = 0.15 },
			Look = "Mossling",
			Color = C(98, 150, 70),
			Accent = C(170, 220, 90),
			Hover = 0,
			Height = 2.2,
		} :: Pet,
		Rimepup = {
			Name = "Rimepup",
			Rarity = "Rare",
			Home = "a fox pup lost in the snows of Frostfang Peaks",
			Bonus = { Xp = 0.1 },
			Look = "Rimepup",
			Color = C(236, 242, 250),
			Accent = C(120, 190, 240),
			Hover = 0,
			Height = 2.4,
		} :: Pet,
		Cinderkit = {
			Name = "Cinderkit",
			Rarity = "Epic",
			Home = "a fire newt warmed by the lava of the Ember Wastes",
			Bonus = { Coins = 0.15 },
			Look = "Cinderkit",
			Color = C(60, 44, 40),
			Accent = C(255, 120, 30),
			Hover = 0,
			Height = 1.5, -- long and low: bigger so it reads on a phone
			Glow = C(255, 120, 30),
		} :: Pet,
		Gnarlet = {
			Name = "Gnarlet",
			Rarity = "Legendary",
			Home = "a baby Gnarlhorn, the world boss's own calf",
			Bonus = { Coins = 0.1, Xp = 0.1, Gather = 0.1 },
			Look = "Gnarlet",
			Color = C(120, 84, 58),
			Accent = C(235, 220, 180),
			Hover = 0,
			Height = 2.6,
			Glow = C(255, 190, 40),
		} :: Pet,
	} :: { [string]: Pet },

	Eggs = {
		TownEgg = {
			Label = "Town Egg",
			Coins = 120,
			Weights = { Mossling = 60, Rimepup = 29, Cinderkit = 10, Gnarlet = 1 },
			Color = C(244, 232, 200),
			Spots = C(214, 170, 90),
			Slot = 1,
		} :: Egg,
		ForestEgg = {
			Label = "Forest Egg",
			Resources = { Wood = 30, Stone = 15 },
			Weights = { Mossling = 70, Rimepup = 22, Cinderkit = 7, Gnarlet = 1 },
			Color = C(150, 190, 110),
			Spots = C(90, 120, 60),
			Slot = 2,
		} :: Egg,
	} :: { [string]: Egg },

	-- Client follow (PetFollow): where the pet trots relative to its owner, and how it moves.
	Follow = {
		Offset = Vector3.new(2.6, 0, 3.2), -- right of and behind the owner (owner front = -Z)
		Smoothing = 8, -- higher = snappier catch-up
		TurnSmoothing = 10,
		HopHeight = 0.55, -- studs, while moving
		HopSpeed = 11, -- hops per ~second scale
		IdleBob = 0.12, -- studs, standing still
		IdleBobSpeed = 2.4,
		GroundLift = 0.2, -- studs above the ground under the pet (feet stay out of the grass)
		GroundRayLength = 12, -- how far below the owner's feet the ground ray looks
		MovingSpeed = 1.5, -- studs/s above which the pet hops
		SnapDistance = 60, -- teleport next to the owner when farther than this
		DrawDistance = 160, -- pets farther than this from the camera are not animated
		PhoneDrawDistance = 90,
		NameDistance = 35, -- the name tag shows within this many studs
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

deepFreeze(PetConfig)
return PetConfig
