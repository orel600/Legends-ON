--!strict
-- Townsfolk (Grey 4, 30.11): people, kids and animals who LIVE in the walled town. Client only and
-- cosmetic (client Townsfolk): no network, no server cost, no Humanoids, no collisions.
-- Day: shoppers visit stalls and shop doors, neighbours meet to chat, elders sit on the fountain rim,
-- kids play tag around the fountain with their dog, a cat moves between the fish stall and the
-- tavern, the farmer feeds the hens, two guards patrol the market street, vendors mind the empty stalls
-- and hawk their goods. Dusk: the lamplighter walks the market lamps. Night: most go home (their door),
-- two neighbours stay out with lanterns by the tavern, the patrol carries torches, the dog waits at
-- its family's door.
-- Walkers only move along the street graph below (checked against the town layout), so they never
-- walk through a building. Positions: x/z of the ground point; y is ignored (Ground below).
-- Players can tap anyone to hear their own lines (the town's "TownTalker" bubble).

local Custom = require(script.Parent.CustomAudioIds)

export type Spot = {
	Kind: string, -- "Browse" | "Read" | "Sit" | "Chat" | "Feed" | "Rest" | "Cat"
	At: string, -- the street node it is reached from
	Pos: Vector3,
	Face: Vector3, -- the point the person looks at while there
	Pair: string?, -- Chat: the other half of the conversation spot
}

export type Person = {
	Name: string,
	Role: string, -- "Shopper" | "Gossip" | "Elder" | "Farmer" | "Lamplighter" | "Patrol" | "Kid" | "Vendor"
	Home: string, -- street node of their door (night); Vendors: the stall index instead (TownConfig.Stalls)
	Look: string, -- "Hood" | "Hair" | "Straw" | "Cap" | "Scarf" | "Bald" | "Guard"
	Clothes: Color3,
	Carry: string?, -- "Basket" | "Sack" | "Cane" | "Pole" | "Spear" | "Bread"
	NightSpot: string?, -- Gossip: stays out at this Chat spot at night, holding a lantern
	Phone: boolean?, -- false = not spawned on phones (fewer parts there)
	Lines: { string }, -- what they say when a player taps them
}

local C = Color3.fromRGB
local V = Vector3.new

local TownsfolkConfig = {
	Enabled = true,
	FolderName = "Townsfolk",
	-- Studio only: set this attribute on your Player (command bar) to test without tapping:
	-- "talk" = talk to the nearest townsperson, "hawk" = every stall calls now, "lamps" = the
	-- lamplighter starts his round now. Add a number to run the same test again ("talk2").
	TestAttribute = "TownsfolkTest",
	Ground = 0.15, -- feet height (street top 0.2, grass 0.1)
	Zones = { "Town", "Meadow" }, -- only animated while the local player's Zone is one of these

	Speed = {
		Walk = 5.2,
		Elder = 3.4,
		Patrol = 4.2,
		Kid = 10.5, -- running around the fountain
		KidWalk = 6,
		Dog = 11,
		Cat = 3.2,
		CatRun = 10,
		TurnRate = 7, -- radians per second
	},
	-- Rates: animated (posed) every frame within Near, every FarStep-th frame up to Range.
	Update = {
		Near = 70,
		Range = 220,
		FarStep = 3,
		PhoneRange = 110, -- touch-only devices (Grey 2 phone rules)
	},

	Day = {
		-- Each person has a personal bedtime offset (hours, random in this range): some go home before
		-- dark, some a little after, and they come out in the same order at dawn.
		BedtimeJitter = { -0.7, 0.9 },
		Lamplighter = { From = 17.6, Until = 20.5 }, -- clock hours he may START his round
	},

	Durations = { -- seconds, random in { min, max }
		Browse = { 6, 13 },
		Read = { 5, 9 },
		Sit = { 18, 40 },
		Chat = { 18, 34 },
		ChatWait = { 8, 16 }, -- waiting at a chat spot for someone to come
		Feed = { 10, 18 },
		Rest = { 6, 12 },
		Cat = { 14, 35 },
		Post = 2.2, -- the lamplighter at each lamp
		PatrolPause = { 4, 8 },
	},

	-- Players: people stop when a player stands right in their way and turn their head to anyone close.
	Player = {
		BlockRange = 2.8,
		BlockWait = 2.0, -- then they walk on (nobody collides)
		LookRange = 9,
		CatFleeRange = 4.5,
		DogBarkRange = 8,
		DogBarkCooldown = 18,
	},

	Kids = {
		Center = V(0, 0, -50), -- they play tag around the fountain
		Radius = 11,
		Entry = "FS", -- street node where they join / leave the game
		ReverseEvery = { 3.5, 7 }, -- seconds: the kid who is "it" changes direction
		TagRange = 0.16, -- radians on the ring: caught
		TagPause = 0.8,
		DogLag = 0.32, -- radians the dog runs behind its kid
	},

	-- Ambient speech bubbles (not the tap-to-talk ones): only near the camera, a few at a time.
	Bubbles = {
		Range = 70, -- same as the tap-to-talk bubble (Studio 30.11: none were seen at 45)
		MaxAtOnce = 3,
		Seconds = 3.6,
		ReplyDelay = 2.4,
		ChatEvery = { 7, 13 },
		HawkEvery = { 9, 17 },
		KidEvery = { 10, 18 },
		Size = Vector2.new(6, 1.6), -- studs (wide, tall)
		SmallSize = Vector2.new(2.4, 1.1),
	},

	-- Sound hooks (one-shots, 3D at the speaker). Ids EMPTY = silent: pick free library sounds in
	-- Studio's Toolbox, or our own (Config.CustomAudioIds) once they are uploaded, and paste the numbers.
	Sounds = {
		Hawker = { Ids = {} :: { number }, Volume = 0.5, Range = 50 },
		Laugh = { Ids = {} :: { number }, Volume = 0.4, Range = 40 },
		KidsLaugh = { Ids = {} :: { number }, Volume = 0.45, Range = 45 },
		-- our own (3.12): bark file RMS -13 dB, meow -16 dB; both land ~-27..-30 dB, ~8-10 dB over the beds
		DogBark = { Ids = Custom.list("lo_dog_bark"), Volume = 0.2, Range = 50 },
		Meow = { Ids = Custom.list("lo_cat_meow"), Volume = 0.22, Range = 30 },
		Door = { Ids = {} :: { number }, Volume = 0.4, Range = 35 },
	},

	Lantern = {
		Color = C(255, 190, 110),
		Range = 11,
		Brightness = 1.3,
		PhoneLight = false, -- phones show the glowing lantern without a real light
		MaxLights = 2, -- PC: only the first two lanterns / torches get a real light (town light budget)
	},

	-- Street graph. Every edge was checked against buildings, stalls, keepers, lamps and clutter
	-- (TownConfig 30.11 layout). All nodes stay well inside the Carcassonne wall (TownOutline; tested).
	Nodes = {
		-- forecourt (inside the gate) and the market street spine (gate -> fountain)
		G = V(0, 0, -178),
		S1 = V(0, 0, -134),
		S2 = V(0, 0, -118),
		S3 = V(0, 0, -102),
		S4 = V(0, 0, -86),
		S5 = V(0, 0, -70),
		-- around the fountain
		FS = V(0, 0, -61.5),
		FSE = V(8, 0, -58),
		FE = V(11.5, 0, -50),
		FN = V(0, 0, -38.5),
		FNW = V(-8, 0, -42),
		FW = V(-11.5, 0, -50),
		-- fountain -> plaza on the cobbled street (through the open ends of the training yard, west of
		-- the dummies at x -2..14)
		Y1 = V(-5, 0, -32),
		Y2 = V(-5, 0, -12),
		PW = V(-13, 0, -3),
		PE = V(13, 0, -3),
		-- east lane and farmyard
		FA = V(34, 0, -6),
		FB = V(47, 0, -14),
		-- west lane
		WL1 = V(-28, 0, 0),
		WL2 = V(-48, 0, 1),
		-- shop doors (beside each keeper, not on top of them)
		TV = V(-20, 0, -76), -- The Rusty Tankard
		GG = V(-20, 0, -112), -- General Goods
		PO = V(21, 0, -80), -- Potions & Brews
		BK = V(21, 0, -115), -- The Golden Loaf
		-- behind the market, west and east
		HW = V(-30, 0, -55),
		HX = V(-47, 0, -58),
		HE0 = V(17, 0, -64),
		HE1 = V(46, 0, -66),
		-- house doors
		HD1 = V(-72, 0, -2),
		HD2 = V(-52, 0, -18),
		HD3 = V(-52, 0, -70),
		HD4 = V(-52, 0, -44),
		HD5 = V(-54, 0, 30),
		HD6 = V(52, 0, -72),
		HD7 = V(52, 0, -100),
		HD8 = V(52, 0, 24),
	} :: { [string]: Vector3 },

	Edges = {
		{ "G", "S1" },
		{ "S1", "S2" },
		{ "S2", "S3" },
		{ "S3", "S4" },
		{ "S4", "S5" },
		{ "S5", "FS" },
		{ "FS", "FSE" },
		{ "FSE", "FE" },
		{ "FE", "FN" },
		{ "FN", "FNW" },
		{ "FNW", "FW" },
		{ "FW", "FS" },
		{ "FN", "Y1" },
		{ "Y1", "Y2" },
		{ "Y2", "PW" },
		{ "Y2", "PE" },
		{ "PW", "PE" },
		{ "PE", "FA" },
		{ "FA", "FB" },
		{ "FA", "HD8" },
		{ "PW", "WL1" },
		{ "WL1", "WL2" },
		{ "WL2", "HD1" },
		{ "WL2", "HD2" },
		{ "WL2", "HD5" },
		{ "S4", "TV" },
		{ "S2", "GG" },
		{ "S5", "PO" },
		{ "S3", "BK" },
		{ "FW", "HW" },
		{ "HW", "HX" },
		{ "HX", "HD3" },
		{ "HX", "HD4" },
		{ "PO", "HE0" },
		{ "HE0", "HE1" },
		{ "HE1", "HD6" },
		{ "HE1", "HD7" },
	} :: { { string } },

	Spots = {
		-- stall customers (in front of each counter, on the street edge) and shop doors
		Fruit = { Kind = "Browse", At = "S5", Pos = V(-9.5, 0, -70), Face = V(-14, 0, -70) },
		FishA = { Kind = "Browse", At = "S4", Pos = V(9.5, 0, -87), Face = V(14, 0, -87) },
		FishB = { Kind = "Browse", At = "S4", Pos = V(9.5, 0, -84), Face = V(14, 0, -84) },
		Bread = { Kind = "Browse", At = "S3", Pos = V(-9.5, 0, -102), Face = V(-14, 0, -102) },
		Cloth = { Kind = "Browse", At = "S2", Pos = V(9.5, 0, -115.5), Face = V(14, 0, -115.5) },
		Pottery = { Kind = "Browse", At = "S1", Pos = V(-9.5, 0, -130), Face = V(-14, 0, -130) },
		Flowers = { Kind = "Browse", At = "S1", Pos = V(9.5, 0, -135), Face = V(14, 0, -135) },
		-- the gate market in the forecourt (stalls at x +-17, counters face the road)
		Trophies = { Kind = "Browse", At = "G", Pos = V(-12.2, 0, -176), Face = V(-17, 0, -176) },
		Crystals = { Kind = "Browse", At = "G", Pos = V(12.2, 0, -175), Face = V(17, 0, -175) },
		Herbs = { Kind = "Browse", At = "G", Pos = V(-12.2, 0, -161), Face = V(-17, 0, -161) },
		Supplies = { Kind = "Browse", At = "G", Pos = V(12.2, 0, -159), Face = V(17, 0, -159) },
		Tavern = { Kind = "Browse", At = "TV", Pos = V(-21, 0, -76), Face = V(-30, 0, -76) },
		Goods = { Kind = "Browse", At = "GG", Pos = V(-21, 0, -112), Face = V(-30, 0, -112) },
		Potions = { Kind = "Browse", At = "PO", Pos = V(22, 0, -80), Face = V(30, 0, -80) },
		Bakery = { Kind = "Browse", At = "BK", Pos = V(22, 0, -115), Face = V(30, 0, -115) },
		-- the notice board by the fountain
		Notice = { Kind = "Read", At = "FN", Pos = V(9.2, 0, -41.6), Face = V(11, 0, -40) },
		-- the fountain rim (octagon edge centres SE, NW, E), facing out
		RimSE = { Kind = "Sit", At = "FSE", Pos = V(5.2, 0, -55.2), Face = V(12, 0, -62) },
		RimNW = { Kind = "Sit", At = "FNW", Pos = V(-5.2, 0, -44.8), Face = V(-12, 0, -38) },
		RimE = { Kind = "Sit", At = "FE", Pos = V(7.3, 0, -50), Face = V(15, 0, -50) },
		-- conversation spots (two halves each)
		Well1 = { Kind = "Chat", At = "FW", Pos = V(-13, 0, -46), Face = V(-11, 0, -43.5), Pair = "Well2" },
		Well2 = { Kind = "Chat", At = "FW", Pos = V(-11, 0, -43.5), Face = V(-13, 0, -46), Pair = "Well1" },
		Gate1 = { Kind = "Chat", At = "FS", Pos = V(4, 0, -64.5), Face = V(6.5, 0, -66), Pair = "Gate2" },
		Gate2 = { Kind = "Chat", At = "FS", Pos = V(6.5, 0, -66), Face = V(4, 0, -64.5), Pair = "Gate1" },
		Mid1 = { Kind = "Chat", At = "S4", Pos = V(-6, 0, -92), Face = V(-4, 0, -90.5), Pair = "Mid2" },
		Mid2 = { Kind = "Chat", At = "S4", Pos = V(-4, 0, -90.5), Face = V(-6, 0, -92), Pair = "Mid1" },
		Plaza1 = { Kind = "Chat", At = "PE", Pos = V(5, 0, -7.5), Face = V(7.5, 0, -6), Pair = "Plaza2" },
		Plaza2 = { Kind = "Chat", At = "PE", Pos = V(7.5, 0, -6), Face = V(5, 0, -7.5), Pair = "Plaza1" },
		Inn1 = { Kind = "Chat", At = "S4", Pos = V(-17, 0, -81.5), Face = V(-15, 0, -79.5), Pair = "Inn2" },
		Inn2 = { Kind = "Chat", At = "S4", Pos = V(-15, 0, -79.5), Face = V(-17, 0, -81.5), Pair = "Inn1" },
		-- the farmyard
		Trough = { Kind = "Feed", At = "FB", Pos = V(56, 0, -31), Face = V(56, 0, -36) },
		Fence = { Kind = "Rest", At = "FA", Pos = V(38, 0, -8), Face = V(56, 0, -22) },
		-- the cat's favourite places (fish stall, tavern step, fountain square)
		CatFish = { Kind = "Cat", At = "S4", Pos = V(10.6, 0, -90.6), Face = V(14, 0, -86) },
		CatInn = { Kind = "Cat", At = "TV", Pos = V(-18.5, 0, -73), Face = V(-12, 0, -73) },
		CatSquare = { Kind = "Cat", At = "FE", Pos = V(12.5, 0, -44), Face = V(0, 0, -50) },
	} :: { [string]: Spot },

	-- What each role likes to do next (weights per spot Kind).
	Likes = {
		Shopper = { Browse = 6, Read = 1, Sit = 1.5, Chat = 1.5 },
		Gossip = { Chat = 6, Browse = 2, Sit = 1 },
		Elder = { Sit = 6, Browse = 2, Read = 1 },
		Farmer = { Feed = 3, Rest = 2 },
	} :: { [string]: { [string]: number } },

	Seat = { RimTop = 1.8 }, -- fountain rim top (TownService buildFountain)

	-- The lamplighter's round: the market lamps (TownConfig.LampPosts), standing on the street side.
	LampRound = {
		V(-9, 0, -139),
		V(9, 0, -139),
		V(9, 0, -118),
		V(-9, 0, -118),
		V(-9, 0, -98),
		V(9, 0, -98),
		V(9, 0, -77),
		V(-9, 0, -77),
	},
	LampRoundStart = "S1",
	PatrolRoute = { "G", "FS" }, -- the guard pair walks gate forecourt <-> fountain, side by side

	Palette = {
		Skin = { C(234, 196, 160), C(214, 172, 132), C(198, 150, 110), C(150, 104, 72), C(110, 76, 54) },
		Hair = { C(72, 50, 34), C(40, 32, 28), C(176, 120, 64), C(214, 170, 62), C(150, 70, 40), C(190, 186, 178) },
		Trousers = { C(72, 50, 34), C(84, 76, 68), C(58, 64, 82), C(96, 74, 52) },
		Straw = C(222, 190, 110),
		Basket = C(160, 112, 58),
		Sack = C(196, 170, 120),
		Wood = C(118, 80, 48),
		Iron = C(58, 58, 64),
		Banner = C(152, 30, 40),
		Gold = C(214, 170, 62),
		Bread = C(200, 140, 70),
		Dog = { C(150, 100, 58), C(222, 206, 180) },
		Cat = { C(226, 140, 60), C(240, 236, 226) },
		Flame = C(255, 170, 70),
	},

	-- The people. Order matters on phones: only the ones without Phone = false are spawned there.
	People = {
		{
			Name = "Wren the Tailor",
			Role = "Shopper",
			Home = "HD3",
			Look = "Hair",
			Clothes = C(170, 80, 90),
			Carry = "Basket",
			Lines = { "Ida's wool is the best, but don't tell her I said so.", "Mind the cat, she bites." },
		},
		{
			Name = "Old Tobin",
			Role = "Elder",
			Home = "HD4",
			Look = "Bald",
			Clothes = C(96, 110, 84),
			Carry = "Cane",
			Lines = {
				"When I was young, the Gnarlhorn was just a rumour.",
				"Sit with me a while. The fountain sings if you listen.",
			},
		},
		{
			Name = "Marla",
			Role = "Gossip",
			Home = "HD6",
			Look = "Scarf",
			Clothes = C(70, 110, 150),
			NightSpot = "Inn1",
			Lines = {
				"Did you hear? Something huge walks in the forest at night.",
				"Hilda waters the ale. Everyone knows.",
			},
		},
		{
			Name = "Pell",
			Role = "Gossip",
			Home = "HD2",
			Look = "Cap",
			Clothes = C(150, 120, 60),
			NightSpot = "Inn2",
			Lines = { "Orrin's green potion turned my goat purple.", "A hero! Bring me back a Frostfang crystal?" },
		},
		{
			Name = "Farmer Hob",
			Role = "Farmer",
			Home = "HD8",
			Look = "Straw",
			Clothes = C(110, 130, 70),
			Carry = "Sack",
			Lines = { "Twelve hens, and every one has a name.", "Don't let them out the gate. They never come back." },
		},
		{
			Name = "Sergeant Brask",
			Role = "Patrol",
			Home = "S1",
			Look = "Guard",
			Clothes = C(120, 122, 130),
			Carry = "Spear",
			Lines = {
				"Patrol. Keep moving, citizen... oh, a hero. Carry on.",
				"Bridge goes up at dusk. Don't get caught outside.",
			},
		},
		{
			Name = "Guard Lise",
			Role = "Patrol",
			Home = "S1",
			Look = "Guard",
			Clothes = C(120, 122, 130),
			Carry = "Spear",
			Lines = { "The Brutes in the forest are getting bolder.", "Ember Wastes? Bring water. A lot of water." },
		},
		{
			Name = "Pip",
			Role = "Kid",
			Home = "HD3",
			Look = "Hair",
			Clothes = C(200, 90, 60),
			Lines = { "You're it!", "Can I hold your sword? Please?" },
		},
		{
			Name = "Nessa",
			Role = "Kid",
			Home = "HD4",
			Look = "Hair",
			Clothes = C(90, 150, 200),
			Lines = { "Shh! I'm hiding!", "When I grow up I'll beat the Gnarlhorn." },
		},
		{
			Name = "Baker's Boy Teo",
			Role = "Shopper",
			Home = "HD7",
			Look = "Cap",
			Clothes = C(232, 220, 196),
			Carry = "Bread",
			Lines = { "Mira burnt the first batch again.", "Honey bread! Still warm!" },
		},
		{
			Name = "Vendor Ruth",
			Role = "Vendor",
			Home = "3", -- Stall 3 (Bread)
			Look = "Scarf",
			Clothes = C(232, 196, 72),
			Lines = { "Rye, barley, honey loaf. Pick one, hero.", "Bread keeps you going longer than any potion." },
		},
		{
			Name = "Potter Gil",
			Role = "Vendor",
			Home = "5", -- Stall 5 (Pottery)
			Look = "Bald",
			Clothes = C(62, 140, 90),
			Lines = { "Every pot is made by hand. Most of them hold water.", "This jug survived a Brute. Mostly." },
		},
		{
			Name = "Florist Bea",
			Role = "Vendor",
			Home = "6", -- Stall 6 (Flowers)
			Look = "Hair",
			Clothes = C(214, 110, 150),
			Lines = { "Frostbloom! Picked at the foot of the peaks.", "A flower for luck before you head out?" },
		},
		{
			Name = "Lamplighter Odo",
			Role = "Lamplighter",
			Home = "HD7",
			Look = "Hood",
			Clothes = C(58, 64, 82),
			Carry = "Pole",
			Lines = { "Every lamp, every night. The dark stays outside.", "Fourteen lamps. I've named them too." },
		},
		{
			Name = "Ada the Scribe",
			Role = "Shopper",
			Home = "HD5",
			Look = "Hood",
			Clothes = C(110, 80, 140),
			Phone = false,
			Lines = {
				"I'm writing down every hero who passes. You're number... many.",
				"The notice board is all lies. Mostly.",
			},
		},
		{
			Name = "Bertram",
			Role = "Gossip",
			Home = "HD1",
			Look = "Straw",
			Clothes = C(140, 96, 60),
			Phone = false,
			Lines = { "Cindermaw. I saw its glow from the wall.", "Frostfang's colder every year." },
		},
		{
			Name = "Granny Liesl",
			Role = "Elder",
			Home = "HD5",
			Look = "Scarf",
			Clothes = C(120, 60, 70),
			Carry = "Cane",
			Phone = false,
			Lines = { "Eat something, dear, you look thin.", "My Hob feeds those hens better than he feeds himself." },
		},
		{
			Name = "Jory",
			Role = "Shopper",
			Home = "HD6",
			Look = "Hair",
			Clothes = C(60, 120, 110),
			Carry = "Sack",
			Phone = false,
			Lines = {
				"Fish on Tuesdays, bread on Wednesdays. Today's... a fish day?",
				"Big crowd at the portal today.",
			},
		},
		{
			Name = "Hilde",
			Role = "Gossip",
			Home = "HD1",
			Look = "Hair",
			Clothes = C(180, 120, 70),
			Phone = false,
			Lines = {
				"Did you see the hero with the golden sword?",
				"Don't drink the green one. Orrin warns everyone.",
			},
		},
		{
			Name = "Milo",
			Role = "Kid",
			Home = "HD3",
			Look = "Cap",
			Clothes = C(110, 160, 80),
			Phone = false,
			Lines = { "Race you to the gate!", "My dog can beat a Charger." },
		},
	} :: { Person },

	-- The family dog follows the first kid (and waits at their door at night). The cat roams alone.
	Dog = { Name = "Biscuit", Follows = "Pip" },
	Cat = { Name = "Saffron" },

	-- Ambient conversation: two lines, one from each half of a Chat spot.
	Dialogues = {
		{ "Heard the Gnarlhorn shook the whole forest last night.", "My cousin saw its horns. Big as a cart!" },
		{ "Frostfang's getting colder.", "Then buy one of Ida's cloaks before the heroes take them all." },
		{ "Orrin's green potion turned my goat purple.", "He told you not to touch the green one." },
		{ "Something glows out in the Ember Wastes.", "Cindermaw. Don't go looking." },
		{ "Another hero came through the gate today.", "They all do. Then they meet a Brute." },
		{ "Fresh honey bread at Mira's!", "I know. I've had three." },
		{ "The bridge went up early last night.", "Good. Something was howling past the moat." },
		{ "Have you seen my hen? The brown one.", "Hob has twelve. He'll lend you one." },
	},
	Hawks = { -- stall calls, by TownConfig.Stalls[i].Goods
		Fruit = { "Apples! Crisp apples!", "Pears, sweet as honey!" },
		Fish = { "Fresh from the moat!", "Fish! Big ones, small ones!" },
		Bread = { "Honey loaf, still warm!", "Bread for the road!" },
		Cloth = { "Wool cloaks for the cold peaks!", "Warm scarves, fine wool!" },
		Pottery = { "Pots! Jugs! Barely cracked!", "Handmade, hero-proof!" },
		Flowers = { "Frostbloom, fresh today!", "Flowers for luck!" },
		Trophies = { "Pelts! Horns! Fangs!", "Trophies from the wild!" },
		Crystals = { "Frost shards! Ember stones!", "Straight from the Peaks!" },
		Herbs = { "Moonpetal, picked by moonlight!", "Herbs for every wound!" },
		Supplies = { "Rope and lanterns for the road!", "Maps of the wild lands!" },
	} :: { [string]: { string } },
	KidShouts = { "You're it!", "Can't catch me!", "No fair!", "Biscuit, come on!" },
	DogBark = "Woof!",
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end

deepFreeze(TownsfolkConfig)
return TownsfolkConfig
