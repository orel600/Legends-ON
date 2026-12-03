--!strict
-- The gatherable trees and rocks, built in code (low-poly: flat SmoothPlastic blocks and wedges).
-- Nero 2 (30.11): more variety and a richer look. Three trees (Oak, Pine, Birch) and three rocks
-- (Granite, Mossy, Sandstone), each with small dressing at its foot (roots, grass, pebbles, a mushroom),
-- lighter tops and darker undersides, and a pale cut face on the stump that the notch reveals.
-- The model layout is what GatherService needs (unchanged):
--   Stump : the base that stays
--   Cut   : the pieces that come off, one per hit (always 4)
--   Top   : what falls (trees: Trunk first) or bursts (rocks); must hold a part called "Crown"
-- Dressing sits loose in the model: it never hides, can't be touched and casts no shadow.
-- A part may carry the attribute "Chunk" for the break show (client GatherFx):
--   "Leaf" = breaks into a couple of leafy bits, "Skip" = just vanishes; none = logs (trees) / rubble (rocks).
-- Built at the origin, standing on y = 0; GatherService scales, turns and places copies.
-- Wedge rule (same as TownProps roofs): an unturned wedge is low at its front (-Z), tall at its back (+Z).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)

local Pal = TownConfig.Palette
local C = Color3.fromRGB

local GatherModels = {}

-- ===== Looks (numbers only) =====

local LOOKS = {
	EndGrain = C(214, 176, 122), -- the pale wood a cut reveals
	Grass = { C(98, 152, 60), C(120, 170, 70) },
	Mushroom = { Stem = C(236, 228, 210), Cap = C(196, 64, 52) },
	Oak = {
		-- Nir 3.12: the gathering trunk should read as warm, healthy wood (the scenery's is grey)
		Bark = C(116, 74, 42),
		BarkLight = C(146, 96, 56),
		Groove = C(78, 48, 28),
		Leaves = { Dark = C(46, 128, 44), Mid = C(70, 162, 52), Light = C(132, 204, 70) },
	},
	Pine = {
		Bark = C(108, 68, 42),
		BarkLight = C(136, 90, 56),
		Groove = C(72, 44, 28),
		Leaves = { Dark = C(36, 112, 60), Mid = C(48, 138, 70), Light = C(84, 170, 84) },
	},
	Birch = {
		Bark = C(226, 222, 208),
		BarkLight = C(240, 236, 222),
		Mark = C(52, 48, 46),
		Root = C(128, 116, 100), -- the foot of a birch is grey-brown, not white
		Leaves = { Dark = C(104, 168, 52), Mid = C(140, 196, 60), Light = C(186, 222, 86) },
	},
	Granite = { Light = C(160, 156, 148), Mid = Pal.Stone, Dark = Pal.StoneDark },
	Mossy = { Light = C(140, 142, 128), Mid = C(112, 114, 104), Dark = C(84, 88, 80), Moss = C(88, 136, 58) },
	Sandstone = { Light = C(214, 180, 128), Mid = C(192, 152, 104), Dark = C(158, 118, 80) },
	-- Nir 3.12: gathering trees and rocks must look different from the scenery ones, not wear a sign.
	-- Theirs is vivid and "full of life" (fruit, blossom, cones; ore crystals on rocks); the scenery's
	-- trees are grey-green (TownConfig.Palette.SceneryLeaves). Fruit sits on the leaf blobs, matte and
	-- small (#172 run: two big glowing red ones side by side read as eyes at night).
	Fruit = {
		Oak = { C(196, 78, 60), C(214, 120, 62), C(180, 64, 56) },
		Pine = { C(150, 98, 54), C(128, 84, 46) },
		Birch = { C(246, 210, 222), C(250, 236, 190) },
	},
	FruitCount = { Oak = 10, Pine = 8, Birch = 10 },
	FruitSize = 0.75,
	Ore = { Granite = C(255, 196, 70), Mossy = C(110, 230, 190), Sandstone = C(255, 150, 90) },
	-- How often each look is picked (out of the total).
	TreeOdds = { Oak = 45, Pine = 35, Birch = 20 },
	RockOdds = { Granite = 45, Mossy = 30, Sandstone = 25 },
	ColorJitter = 0.06, -- each node's colours are up to 6% lighter or darker, so no two look the same
	MushroomChance = 0.2,
}

-- ===== Building blocks =====

type Opts = {
	wedge: boolean?,
	deco: boolean?, -- dressing: no collision, no touch, no shadow, can't be clicked
	chunk: string?, -- "Leaf" / "Skip" (see the top)
	wood: boolean?, -- Wood material (bark grain) instead of SmoothPlastic
	stone: boolean?, -- Slate material (a rough, faceted stone face) instead of SmoothPlastic
}

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, o: Opts?): BasePart
	local p: BasePart = if o and o.wedge then Instance.new("WedgePart") else Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = if o and o.wood
		then Enum.Material.Wood
		elseif o and o.stone then Enum.Material.Slate
		else Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if o and o.deco then
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
	end
	if o and o.chunk then
		p:SetAttribute("Chunk", o.chunk)
	end
	p.Parent = parent
	return p
end

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function pick(odds: { [string]: number }, random: Random): string
	local names: { string } = {}
	local total = 0
	for name, weight in odds do
		table.insert(names, name)
		total += weight
	end
	table.sort(names) -- the same order on every server
	local roll = random:NextNumber(0, total)
	for _, name in names do
		roll -= odds[name]
		if roll <= 0 then
			return name
		end
	end
	return names[#names]
end

-- A colour a little lighter or darker.
local function jitter(color: Color3, f: number): Color3
	return Color3.new(math.clamp(color.R * f, 0, 1), math.clamp(color.G * f, 0, 1), math.clamp(color.B * f, 0, 1))
end

-- A tent of two wedges (a ridge along X, `w` wide along Z), standing on `cf`.
local function tent(parent: Instance, name: string, l: number, h: number, w: number, cf: CFrame, color: Color3)
	local o: Opts = { wedge = true, chunk = "Leaf" }
	part(parent, name, Vector3.new(l, h, w / 2), cf * CFrame.new(0, h / 2, -w / 4), color, o)
	part(
		parent,
		name,
		Vector3.new(l, h, w / 2),
		cf * CFrame.new(0, h / 2, w / 4) * CFrame.Angles(0, math.pi, 0),
		color,
		o
	)
end

-- ===== Shared tree parts =====

-- The stump, its pale cut face, the 4 quarters to cut and the roots. Same sizes for every tree, so the
-- hinge and the reach stay as GatherService expects.
local function treeBase(m: Model, bark: Color3, barkLight: Color3, random: Random, root: Color3?)
	part(m, "Stump", Vector3.new(3.4, 1.5, 3.4), CFrame.new(0, 0.75, 0), bark, { wood = true })
	-- Hidden under the quarters until a notch opens; the stump left behind shows fresh wood.
	part(m, "CutFace", Vector3.new(3.1, 0.14, 3.1), CFrame.new(0, 1.52, 0), LOOKS.EndGrain, { deco = true })
	local cut = folder(m, "Cut")
	local q = 0.85
	for i, offset in { Vector3.new(-q, 0, -q), Vector3.new(q, 0, -q), Vector3.new(q, 0, q), Vector3.new(-q, 0, q) } do
		part(
			cut,
			`Quarter{i}`,
			Vector3.new(1.7, 3, 1.7),
			CFrame.new(offset + Vector3.new(0, 3, 0)),
			if i % 2 == 0 then barkLight else bark,
			{ wood = true }
		)
	end
	-- Roots: 4 wedges at the stump's corners, low at the outer end.
	local turn = random:NextNumber(0, math.pi / 2)
	for i = 0, 3 do -- 4 roots, a sturdy foot (Nir 3.12)
		local angle = turn + i * math.pi / 2 + random:NextNumber(-0.25, 0.25)
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local length = random:NextNumber(2.4, 3.2)
		local height = random:NextNumber(1.2, 1.8)
		local at = dir * (1.5 + length / 2) + Vector3.new(0, height / 2, 0)
		part(
			m,
			"Root",
			Vector3.new(random:NextNumber(0.9, 1.2), height, length),
			CFrame.lookAt(at, at + dir),
			root or bark,
			{ wedge = true, deco = true, wood = true }
		)
	end
end

-- Little things at a node's foot: grass tufts and, sometimes, a mushroom.
local function dressing(m: Model, random: Random, radius: number, tufts: number, mushroom: boolean)
	for _ = 1, tufts do
		local angle = random:NextNumber(0, math.pi * 2)
		local at = Vector3.new(math.cos(angle), 0, math.sin(angle)) * (radius + random:NextNumber(0, 1))
		for blade = 1, 2 do
			local h = random:NextNumber(0.9, 1.6)
			local spin = CFrame.Angles(0, random:NextNumber(0, math.pi * 2), random:NextNumber(-0.25, 0.25))
			part(
				m,
				"Grass",
				Vector3.new(0.18, h, 0.6),
				CFrame.new(at + Vector3.new(random:NextNumber(-0.4, 0.4), h / 2, random:NextNumber(-0.4, 0.4))) * spin,
				LOOKS.Grass[1 + blade % 2],
				{ wedge = true, deco = true }
			)
		end
	end
	if mushroom then
		local angle = random:NextNumber(0, math.pi * 2)
		local at = Vector3.new(math.cos(angle), 0, math.sin(angle)) * (radius + 0.3)
		part(
			m,
			"MushroomStem",
			Vector3.new(0.35, 0.7, 0.35),
			CFrame.new(at + Vector3.new(0, 0.35, 0)),
			LOOKS.Mushroom.Stem,
			{
				deco = true,
			}
		)
		part(
			m,
			"MushroomCap",
			Vector3.new(1, 0.4, 1),
			CFrame.new(at + Vector3.new(0, 0.85, 0)) * CFrame.Angles(0, math.rad(45), 0),
			LOOKS.Mushroom.Cap,
			{ deco = true }
		)
	end
end

-- Phone cost (Nero 2 Studio test): only the big shapes cast a shadow; every other part is detail.
local SHADOW_CASTERS = {
	Trunk = true,
	Crown = true,
	CrownL = true,
	CrownR = true,
	Needles1 = true,
	Needles2 = true,
	Peak = true,
	ShellNorth = true,
	ShellEast = true,
	ShellSouth = true,
	ShellWest = true,
}

local function trimShadows(m: Model)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and not SHADOW_CASTERS[p.Name] then
			p.CastShadow = false
		end
	end
end

-- Nir 3.12: bark grooves up the trunk's four faces and a pale chop notch near its foot, so the
-- gathering trunk reads as healthy wood you can cut (the scenery trunks are plain and grey).
local function barkDetail(top: Instance, random: Random, groove: Color3, half: number)
	for face = 0, 3 do
		local around = CFrame.Angles(0, face * math.pi / 2, 0)
		for k = -1, 1, 2 do
			local h = random:NextNumber(8, 13)
			part(
				top,
				"Groove",
				Vector3.new(0.28, h, 0.16),
				around * CFrame.new(k * half * 0.45 + random:NextNumber(-0.15, 0.15), 6 + h / 2, -half - 0.04),
				groove,
				{ chunk = "Skip", deco = true, wood = true }
			)
		end
	end
	part(
		top,
		"Notch",
		Vector3.new(half * 1.2, 0.7, 0.2),
		CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
			* CFrame.new(0, 5.4, -half - 0.05)
			* CFrame.Angles(math.rad(-25), 0, 0),
		LOOKS.EndGrain,
		{ chunk = "Skip", deco = true }
	)
end

-- Fruit, blossom or cones on a gathering tree's crown (soft glow: they read at night too).
-- Fruit on the outside faces of the leaf blobs (never in the air), hanging sides and undersides,
-- spread unevenly over the blobs.
local FACES = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis, -Vector3.yAxis }
local function fruit(top: Instance, random: Random, look: string, crowns: { BasePart })
	local colors = LOOKS.Fruit[look]
	local placed = 0
	for _ = 1, LOOKS.FruitCount[look] * 6 do
		if placed >= LOOKS.FruitCount[look] then
			break
		end
		local blob = crowns[random:NextInteger(1, #crowns)]
		local face = FACES[random:NextInteger(1, #FACES)]
		local half = blob.Size / 2
		local size = LOOKS.FruitSize * random:NextNumber(0.75, 1.2)
		-- a spot on that face, away from its edges, half the fruit sunk in
		local spread = (Vector3.one - face:Abs())
			* Vector3.new(random:NextNumber(-0.7, 0.7), random:NextNumber(-0.7, 0.7), random:NextNumber(-0.7, 0.7))
		local localAt = face * (half + Vector3.one * size * 0.15) + spread * half
		local at = blob.CFrame:PointToWorldSpace(localAt)
		local normal = blob.CFrame:VectorToWorldSpace(face)
		local out = Vector3.new(at.X, 0, at.Z) -- the tree is built at the origin, then moved
		-- only faces that look sideways or down and away from the trunk, so the fruit shows
		if normal.Y < 0.45 and (out.Magnitude < 0.5 or normal:Dot(out.Unit) > 0.1) then
			local p = part(
				top,
				"Fruit",
				Vector3.one * size,
				CFrame.new(at),
				colors[random:NextInteger(1, #colors)],
				{ chunk = "Skip", deco = true }
			)
			p.Shape = Enum.PartType.Ball
			placed += 1
		end
	end
end

-- Cones hang just under a pine tier's flat bottom.
local function cones(top: Instance, random: Random, tiers: { { number } }, yaw: number)
	local colors = LOOKS.Fruit.Pine
	for i = 1, LOOKS.FruitCount.Pine do
		local tier = tiers[random:NextInteger(1, #tiers - 1)]
		local angle = yaw + random:NextNumber(0, math.pi * 2)
		local r = tier[2] / 2 * random:NextNumber(0.45, 0.8)
		local size = LOOKS.FruitSize * random:NextNumber(0.85, 1.15)
		local p = part(
			top,
			"Fruit",
			Vector3.new(size * 0.8, size * 1.3, size * 0.8),
			CFrame.new(math.cos(angle) * r, tier[1] - size * 0.55, math.sin(angle) * r)
				* CFrame.Angles(random:NextNumber(-0.2, 0.2), 0, random:NextNumber(-0.2, 0.2)),
			colors[(i % #colors) + 1],
			{ chunk = "Skip", deco = true }
		)
		p.Shape = Enum.PartType.Ball
	end
end

-- ===== Trees =====

-- A round oak: a thick trunk, one side branch and a cluster of faceted leaf blobs, light on top.
local function oak(m: Model, random: Random, f: number)
	local look = LOOKS.Oak
	local bark, barkLight = jitter(look.Bark, f), jitter(look.BarkLight, f)
	treeBase(m, bark, barkLight, random)
	local top = folder(m, "Top")
	part(top, "Trunk", Vector3.new(3, 16.5, 3), CFrame.new(0, 12.75, 0), bark, { wood = true })
	barkDetail(top, random, jitter(look.Groove, f), 1.5)
	part(top, "Branch", Vector3.new(1.1, 5.5, 1.1), CFrame.new(-2.4, 18, 0.6) * CFrame.Angles(0, 0, math.rad(42)), bark)
	local dark, mid, light = jitter(look.Leaves.Dark, f), jitter(look.Leaves.Mid, f), jitter(look.Leaves.Light, f)
	local leaf: Opts = { chunk = "Leaf" }
	-- stylua: ignore start
	local crowns = {
		part(top, "Crown", Vector3.new(11.5, 9, 11.5), CFrame.new(0, 24, 0) * CFrame.Angles(0.25, 0.35, 0.2), mid, leaf),
		part(top, "CrownL", Vector3.new(7.5, 6.5, 7.5), CFrame.new(-5.2, 21.5, 1.4) * CFrame.Angles(0.5, 0.9, 0.3), dark, leaf),
		part(top, "CrownR", Vector3.new(7, 6, 7), CFrame.new(4.8, 21, -2.2) * CFrame.Angles(-0.4, -0.5, 0.45), dark, leaf),
		part(top, "CrownB", Vector3.new(6.5, 6, 6.5), CFrame.new(0.8, 21.6, 4.6) * CFrame.Angles(0.6, 0.2, -0.3), mid, leaf),
	}
	part(top, "CrownT", Vector3.new(6.5, 5.5, 6.5), CFrame.new(0.6, 29, 0.4) * CFrame.Angles(0.4, 1.1, -0.35), light, leaf)
	part(top, "CrownH", Vector3.new(4.6, 3.6, 4.6), CFrame.new(-2.8, 27.4, -2.6) * CFrame.Angles(0.7, 0.4, 0.6), light, leaf)
	-- stylua: ignore end
	fruit(top, random, "Oak", crowns)
end

-- A tall pine: three crossed tents of needles, darker below, and a dark core.
local function pine(m: Model, random: Random, f: number)
	local look = LOOKS.Pine
	local bark, barkLight = jitter(look.Bark, f), jitter(look.BarkLight, f)
	treeBase(m, bark, barkLight, random)
	local top = folder(m, "Top")
	part(top, "Trunk", Vector3.new(2.6, 16.5, 2.6), CFrame.new(0, 12.75, 0), bark, { wood = true })
	barkDetail(top, random, jitter(look.Groove, f), 1.3)
	local leaves = look.Leaves
	local shades =
		{ jitter(leaves.Dark, f), jitter(leaves.Mid, f), jitter(leaves.Mid, f * 1.06), jitter(leaves.Light, f) }
	-- { base height, width, height }, darker at the bottom
	local tiers = { { 9, 13.5, 7.5 }, { 13.5, 11, 7 }, { 18, 8.5, 6.5 }, { 22.5, 5.5, 6 } }
	local yaw = random:NextNumber(0, math.pi / 2)
	for i, tier in tiers do
		local base = CFrame.new(0, tier[1], 0) * CFrame.Angles(0, yaw + i * math.rad(30), 0)
		tent(top, `Needles{i}`, tier[2], tier[3], tier[2], base, shades[i])
		if i < #tiers then -- the small top tier is one tent, not a cross
			tent(top, `Needles{i}`, tier[2], tier[3], tier[2], base * CFrame.Angles(0, math.pi / 2, 0), shades[i])
		end
	end
	-- The core fills the gaps between the tents' arms; it is the "Crown" the shows aim at.
	part(top, "Crown", Vector3.new(5.5, 5.5, 5.5), CFrame.new(0, 17, 0) * CFrame.Angles(0.6, 0.78, 0.6), shades[1], {
		chunk = "Leaf",
	})
	cones(top, random, tiers, yaw)
end

-- A slim birch: a white trunk with dark marks and a tall, light crown.
local function birch(m: Model, random: Random, f: number)
	local look = LOOKS.Birch
	local bark, barkLight = jitter(look.Bark, f), jitter(look.BarkLight, f)
	treeBase(m, bark, barkLight, random, jitter(look.Root, f))
	local top = folder(m, "Top")
	part(top, "Trunk", Vector3.new(2.6, 16.5, 2.6), CFrame.new(0, 12.75, 0), bark)
	for i = 1, 4 do
		local y = 5 + i * 3.4 + random:NextNumber(-0.5, 0.5)
		local side = random:NextInteger(0, 3) * math.pi / 2 -- the trunk is square: marks sit on a face
		part(
			top,
			"Mark",
			Vector3.new(random:NextNumber(1.1, 1.9), 0.35, 0.2),
			CFrame.new(0, y, 0) * CFrame.Angles(0, side, 0) * CFrame.new(random:NextNumber(-0.4, 0.4), 0, -1.33),
			look.Mark,
			{ chunk = "Skip", deco = true }
		)
	end
	local dark, mid, light = jitter(look.Leaves.Dark, f), jitter(look.Leaves.Mid, f), jitter(look.Leaves.Light, f)
	local leaf: Opts = { chunk = "Leaf" }
	-- stylua: ignore start
	local crowns = {
		part(top, "Crown", Vector3.new(8.5, 11, 8.5), CFrame.new(0, 24, 0) * CFrame.Angles(0.2, 0.5, 0.15), mid, leaf),
		part(top, "CrownL", Vector3.new(6, 7, 6), CFrame.new(-3.4, 20.5, 1) * CFrame.Angles(0.45, 0.8, 0.3), dark, leaf),
		part(top, "CrownR", Vector3.new(5.5, 6.5, 5.5), CFrame.new(3.2, 21.5, -1.4) * CFrame.Angles(-0.35, -0.4, 0.4), dark, leaf),
	}
	part(top, "CrownT", Vector3.new(5, 5.5, 5), CFrame.new(0.4, 29.5, 0.2) * CFrame.Angles(0.6, 0.9, 0.5), light, leaf)
	part(top, "CrownH", Vector3.new(4, 4, 4), CFrame.new(2, 27, 2.2) * CFrame.Angles(0.7, 0.3, 0.6), light, leaf)
	-- stylua: ignore end
	fruit(top, random, "Birch", crowns)
end

local TREES: { [string]: (Model, Random, number) -> () } = { Oak = oak, Pine = pine, Birch = birch }

-- A tall tree (about 6 characters high): 4 trunk quarters to cut, then the trunk and its crown.
-- `random` picks the look (no random: an oak); the model's attribute "Look" names it.
function GatherModels.tree(random: Random?): Model
	local r = random or Random.new(1)
	local look = if random then pick(LOOKS.TreeOdds :: any, r) else "Oak"
	local f = 1 + r:NextNumber(-LOOKS.ColorJitter, LOOKS.ColorJitter)
	local m = Instance.new("Model")
	m.Name = "Tree"
	m:SetAttribute("Look", look)
	TREES[look](m, r, f)
	dressing(m, r, 2.6, 1, r:NextNumber() < LOOKS.MushroomChance)
	trimShadows(m)
	return m
end

-- ===== Rocks =====

-- A big boulder (2 to 2.5 characters high): 4 outer shells to break, then the core bursts.
-- The shapes are the same for every look; the colours and the extras differ.
function GatherModels.rock(random: Random?): Model
	local r = random or Random.new(1)
	local lookName = if random then pick(LOOKS.RockOdds :: any, r) else "Granite"
	local f = 1 + r:NextNumber(-LOOKS.ColorJitter, LOOKS.ColorJitter)
	local look = (LOOKS :: any)[lookName]
	local light, mid, dark = jitter(look.Light, f), jitter(look.Mid, f), jitter(look.Dark, f)
	local m = Instance.new("Model")
	m.Name = "Rock"
	m:SetAttribute("Look", lookName)
	part(
		m,
		"Stump",
		Vector3.new(10, 1.2, 9),
		CFrame.new(0, 0.6, 0, 0.990268, 0, 0.139173, 0, 1, 0, -0.139173, 0, 0.990268),
		dark,
		{ stone = true }
	)
	local cut = folder(m, "Cut")
	-- 4 shells around the core, leaning in at the top and a little twisted, so it reads as a boulder.
	local turn = r:NextNumber(-0.2, 0.2)
	for i, shell in
		{ { "ShellNorth", 7.4, 6.2 }, { "ShellEast", 7, 5.8 }, { "ShellSouth", 7.2, 6 }, { "ShellWest", 6.8, 5.6 } }
	do
		local width, height = shell[2] :: number, shell[3] :: number
		local yaw = turn + (i - 1) * math.pi / 2 + r:NextNumber(-0.12, 0.12)
		part(
			cut,
			shell[1] :: string,
			Vector3.new(width, height, 3.6),
			CFrame.Angles(0, yaw, 0)
				* CFrame.new(0, height / 2 + 0.5, -3.7)
				* CFrame.Angles(0.32, r:NextNumber(-0.18, 0.18), r:NextNumber(-0.08, 0.08)),
			if i % 2 == 1 then mid else dark,
			{ stone = true } -- Nir 3.12: a rough stone face, not plastic
		)
	end
	local top = folder(m, "Top")
	-- stylua: ignore start
	part(top, "Crown", Vector3.new(6.4, 8.4, 6.2),
		CFrame.new(0, 5.3, 0, 0.939693, 0.023858, 0.341187, 0, 0.997564, -0.069756, -0.34202, 0.06555, 0.937404), mid, { stone = true })
	local peakAt = CFrame.new(0.3, 10, -0.2) * CFrame.Angles(0.42, 0.7, 0.32)
	local knobAt = CFrame.new(-1.9, 9.2, 1.6) * CFrame.Angles(-0.35, 0.4, 0.5)
	part(top, "Peak", Vector3.new(5.6, 3.6, 5.2), peakAt, light, { stone = true })
	part(top, "Knob", Vector3.new(3.6, 2.8, 3.6), knobAt, dark, { stone = true })
	-- A second, smaller facet catches the light on the other shoulder.
	part(top, "Facet", Vector3.new(3, 2.4, 3.2),
		CFrame.new(2.4, 9.2, 1.8) * CFrame.Angles(0.35, 0.6, -0.4), light, { stone = true })
	-- stylua: ignore end
	if lookName == "Mossy" then
		-- Moss lying on the peak and on the knob.
		part(top, "Moss", Vector3.new(5.3, 0.6, 4.9), peakAt * CFrame.new(0, 1.9, 0), look.Moss, { chunk = "Leaf" })
		part(
			top,
			"MossSide",
			Vector3.new(3.3, 0.5, 3.3),
			knobAt * CFrame.new(0, 1.5, 0),
			jitter(look.Moss, 0.88),
			{ chunk = "Leaf" }
		)
	end
	-- Ore crystals through the top (Nir 3.12): a gathering rock shows what it holds.
	local ore = LOOKS.Ore[lookName]
	for i, at in
		{
			peakAt * CFrame.new(0.8, 1.6, 0.4) * CFrame.Angles(0.3, 0, 0.4),
			knobAt * CFrame.new(-0.3, 1.3, 0.2) * CFrame.Angles(-0.4, 0.5, -0.3),
			CFrame.new(2.6, 7.6, -2.4) * CFrame.Angles(0.5, 0.2, -0.6),
		}
	do
		local crystal = part(top, "Ore", Vector3.new(0.9, 2.4 - i * 0.3, 0.9), at, ore, { chunk = "Skip", deco = true })
		crystal.Material = Enum.Material.Neon
	end
	-- Nir 3.12: ore veins across the top's faces and dark cracks, so it reads as a rock worth mining
	for i, vein in
		{
			{ peakAt * CFrame.new(-0.6, 1.82, 0.2) * CFrame.Angles(0, 0.5, 0), Vector3.new(3.6, 0.12, 0.35) },
			{ peakAt * CFrame.new(0.4, 0.4, -2.62) * CFrame.Angles(0, 0, 0.6), Vector3.new(3, 0.35, 0.12) },
			{ knobAt * CFrame.new(0.2, 1.42, 0) * CFrame.Angles(0, -0.7, 0), Vector3.new(2.4, 0.12, 0.3) },
		}
	do
		local line = part(top, `Vein{i}`, vein[2], vein[1], ore, { chunk = "Skip", deco = true })
		line.Material = Enum.Material.Neon
		line.Transparency = 0.15
	end
	for i, crack in
		{
			{ peakAt * CFrame.new(1.2, 1.82, -1) * CFrame.Angles(0, -0.9, 0), Vector3.new(2.6, 0.1, 0.18) },
			{ knobAt * CFrame.new(-1.82, 0.2, 0) * CFrame.Angles(0, 0, 1.1), Vector3.new(1.8, 0.18, 0.1) },
		}
	do
		part(top, `Crack{i}`, crack[2], crack[1], jitter(dark, 0.6), { chunk = "Skip", deco = true })
	end
	-- Pebbles around the foot (four now: a little rubble round a working rock).
	for _ = 1, 4 do
		local angle = r:NextNumber(0, math.pi * 2)
		local at = Vector3.new(math.cos(angle), 0, math.sin(angle)) * r:NextNumber(5.6, 6.6)
		local s = r:NextNumber(0.6, 1.3)
		part(
			m,
			"Pebble",
			Vector3.new(s * 1.2, s * 0.7, s),
			CFrame.new(at + Vector3.new(0, s * 0.3, 0))
				* CFrame.Angles(r:NextNumber(-0.4, 0.4), r:NextNumber(0, 6), r:NextNumber(-0.4, 0.4)),
			if r:NextNumber() < 0.5 then mid else dark,
			{ deco = true }
		)
	end
	dressing(m, r, 5.4, 1, false)
	trimShadows(m)
	return m
end

return GatherModels
