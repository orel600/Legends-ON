--!strict
-- Hidden treasure spots (Rill 4, 2.12; WorldDiscoveryConfig.Secrets with a Build): each builder dresses
-- one hiding place and returns where its chest stands (ground point) and which way the chest faces.
-- Server only, called by WorldDiscoveryService.build. Everything anchored; decor casts no shadow.
-- Local frame of every build: origin = its ground point, front (the way in) = -Z turned by yaw.
-- Low-poly blocks in the game's style; ~30-70 parts each (phones: one light per build, few emitters).

local TownProps = require(script.Parent.TownProps)

local part = TownProps.part
local C = Color3.fromRGB
local DECOR: TownProps.PartOpts = { decor = true }
local GHOST: TownProps.PartOpts = { decor = true, collide = false }
local M = Enum.Material

local TreasureProps = {}

export type Builder = (parent: Instance, ground: Vector3, yaw: number, rng: Random) -> (Vector3, number)

-- ── helpers ────────────────────────────────────────────────────────────

local function rot(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function opts(shape: Enum.PartType?, collide: boolean?, transparency: number?): TownProps.PartOpts
	return { decor = true, shape = shape, collide = collide, transparency = transparency }
end

-- A block from world point a to world point b (long side = Z). Safe for straight-up beams.
local function beam(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	thick: Vector2,
	color: Color3,
	material: Enum.Material,
	o: TownProps.PartOpts?
): BasePart
	local dir = b - a
	local up = if math.abs(dir.Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	return part(
		parent,
		name,
		Vector3.new(thick.X, thick.Y, dir.Magnitude),
		CFrame.lookAt((a + b) / 2, b, up),
		color,
		material,
		o or DECOR
	)
end

-- A flat disc lying on the ground (Roblox cylinders run along X, so turn it up).
local function disc(
	parent: Instance,
	name: string,
	cf: CFrame,
	diameter: number,
	thick: number,
	color: Color3,
	material: Enum.Material,
	collide: boolean?,
	transparency: number?
): BasePart
	return part(
		parent,
		name,
		Vector3.new(thick, diameter, diameter),
		cf * rot(0, 0, 90),
		color,
		material,
		opts(Enum.PartType.Cylinder, collide == true, transparency)
	)
end

local function light(parent: BasePart, range: number, brightness: number, color: Color3)
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color
	l.Shadows = false
	l.Parent = parent
end

-- An invisible anchor for a light or an emitter.
local function anchor(parent: Instance, cf: CFrame, size: Vector3?): BasePart
	return part(parent, "FxAnchor", size or Vector3.one, cf, C(0, 0, 0), M.SmoothPlastic, opts(nil, false, 1))
end

local function emitter(
	parent: BasePart,
	color: Color3,
	rate: number,
	size: NumberSequence,
	speed: NumberRange,
	life: NumberRange,
	transparency: NumberSequence,
	direction: Enum.NormalId?,
	spread: number?,
	accel: Vector3?
): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.Rate = rate
	e.Size = size
	e.Speed = speed
	e.Lifetime = life
	e.Transparency = transparency
	e.EmissionDirection = direction or Enum.NormalId.Top
	e.SpreadAngle = Vector2.new(spread or 10, spread or 10)
	e.Acceleration = accel or Vector3.zero
	e.LightEmission = 0.3
	e.Parent = parent
	return e
end

-- Night glow: the client (WorldLife) turns parts tagged NightGlow to Neon after dark.
local function nightGlow(p: BasePart)
	p:SetAttribute("NightGlow", true)
	p:AddTag("NightGlow")
end

-- A rough rock: a block turned a little at random, with an optional cap (moss, snow, ash crust).
local function rock(
	parent: Instance,
	cf: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	rng: Random,
	cap: Color3?,
	capMaterial: Enum.Material?
): BasePart
	local turned = cf * rot(rng:NextNumber(-6, 6), rng:NextNumber(-25, 25), rng:NextNumber(-6, 6))
	local r = part(parent, "Rock", size, turned, color, material)
	if cap then
		part(
			parent,
			"RockCap",
			Vector3.new(size.X * 1.04, 0.5, size.Z * 1.04),
			turned * CFrame.new(0, size.Y / 2, 0),
			cap,
			capMaterial or M.Grass,
			DECOR
		)
	end
	return r
end

-- A rock mass (cliff face, side wall, den rock): split along its width into a few chunks of
-- different heights and depths, each turned a little, so it reads as rock and not as one box. The
-- front face (-Z) stays roughly where a plain block's would be (chunks only grow back and up), so an
-- alcove in front of it stays clear. cf = the mass's centre, like a part's.
local function crag(
	parent: Instance,
	cf: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	rng: Random,
	cap: Color3?,
	capMaterial: Enum.Material?
)
	local n = math.max(1, math.ceil(size.X / 7))
	local w = size.X / n
	for i = 1, n do
		local h = size.Y * rng:NextNumber(0.78, 1.06)
		local d = size.Z * rng:NextNumber(0.85, 1.15)
		local x = -size.X / 2 + (i - 0.5) * w
		local chunk = cf
			* CFrame.new(x, (h - size.Y) / 2, (d - size.Z) / 2 + rng:NextNumber(0, 0.4))
			* rot(rng:NextNumber(-3, 3), rng:NextNumber(-5, 5), rng:NextNumber(-4, 4))
		local shade = color:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.12))
		part(parent, "Crag", Vector3.new(w * 1.12, h, d), chunk, shade, material)
		-- a smaller block on top, set back (a broken, stepped skyline)
		local th = h * rng:NextNumber(0.12, 0.25)
		local top = chunk
			* CFrame.new(rng:NextNumber(-w / 5, w / 5), h / 2 + th / 2 - 0.2, d * 0.15)
			* rot(rng:NextNumber(-8, 8), rng:NextNumber(-20, 20), rng:NextNumber(-8, 8))
		part(parent, "CragTop", Vector3.new(w * 0.75, th, d * 0.7), top, shade, material, DECOR)
		if cap then
			part(
				parent,
				"CragCap",
				Vector3.new(w * 0.8, 0.6, d * 0.75),
				top * CFrame.new(0, th / 2 + 0.2, 0),
				cap,
				capMaterial or M.Grass,
				DECOR
			)
		end
	end
end

local function scatterCoins(parent: Instance, base: CFrame, center: Vector3, radius: number, count: number, rng: Random)
	for i = 1, count do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(0.5, radius)
		disc(
			parent,
			"Coin",
			base
				* CFrame.new(center + Vector3.new(math.cos(a) * r, 0.08 + i * 0.002, math.sin(a) * r))
				* rot(rng:NextNumber(-8, 8), 0, rng:NextNumber(-8, 8)),
			0.7,
			0.14,
			C(255, 196, 60),
			M.Metal
		)
	end
end

-- ── meadow ─────────────────────────────────────────────────────────────

local STONE = C(158, 154, 142)
local STONE_DARK = C(112, 110, 102)
local MOSS = C(88, 128, 58)
local RUNE = C(120, 220, 255)

-- Warden's Fallen Shrine: a cracked floor, broken pillars, a back wall with a Warden rune, and a
-- stone altar table that fell on one side. The chest hides under its top.
function TreasureProps.Shrine(parent: Instance, ground: Vector3, yaw: number, rng: Random): (Vector3, number)
	local m = model(parent, "WardenShrine")
	local base = CFrame.new(ground) * rot(0, yaw, 0)
	-- cracked floor (top = ground + 0.8)
	part(m, "Floor", Vector3.new(7.2, 0.8, 12), base * CFrame.new(-3.65, 0.4, 0) * rot(0, 0, 1.2), STONE, M.Cobblestone)
	part(m, "Floor", Vector3.new(7.2, 0.8, 12), base * CFrame.new(3.65, 0.35, 0) * rot(-1, 0, 0), STONE, M.Cobblestone)
	part(m, "Step", Vector3.new(13, 0.5, 2.4), base * CFrame.new(0, 0.25, -7.2), STONE_DARK, M.Cobblestone)
	for _, s in { { -2, 4 }, { 4.5, -3 }, { -5.5, -4.5 } } do
		part(
			m,
			"Moss",
			Vector3.new(rng:NextNumber(2, 3.4), 0.12, rng:NextNumber(1.6, 2.8)),
			base * CFrame.new(s[1], 0.84, s[2]) * rot(0, rng:NextNumber(0, 90), 0),
			MOSS,
			M.Grass,
			DECOR
		)
	end
	-- pillars: a whole one, a broken one, a stub, and one that fell across the floor
	local function pillar(x: number, z: number, height: number): CFrame
		part(m, "PillarBase", Vector3.new(2.6, 0.8, 2.6), base * CFrame.new(x, 1.2, z), STONE_DARK, M.Slate)
		part(m, "Pillar", Vector3.new(1.8, height, 1.8), base * CFrame.new(x, 1.6 + height / 2, z), STONE, M.Slate)
		return base * CFrame.new(x, 1.6 + height, z)
	end
	local top1 = pillar(-5, 4, 10.5)
	part(m, "Capital", Vector3.new(2.8, 1, 2.8), top1 * CFrame.new(0, 0.5, 0), STONE_DARK, M.Slate)
	part(m, "Ivy", Vector3.new(0.15, 7, 1.1), top1 * CFrame.new(-0.95, -4, 0.2), MOSS, M.Grass, DECOR)
	local top2 = pillar(5, 4, 6)
	part(
		m,
		"Broken",
		Vector3.new(1.8, 1.2, 1.8),
		top2 * CFrame.new(-0.2, 0.4, 0) * rot(18, 30, 12),
		STONE,
		M.Slate,
		DECOR
	)
	pillar(-5, -4, 1.6)
	pillar(5, -4, 0.6)
	part(m, "Fallen", Vector3.new(1.8, 1.8, 9), base * CFrame.new(8.6, 1, -7.4) * rot(0, 38, 7), STONE, M.Slate)
	part(
		m,
		"FallenCap",
		Vector3.new(2.8, 1, 2.8),
		base * CFrame.new(11.6, 0.5, -11.2) * rot(10, 25, 14),
		STONE_DARK,
		M.Slate
	)
	-- a lintel that slid down off the broken pillar
	part(m, "Lintel", Vector3.new(11.6, 1.2, 2.1), base * CFrame.new(0, 10.4, 4) * rot(0, 0, -24), STONE_DARK, M.Slate)
	-- back wall with a jagged top and a Warden rune (glows at night)
	part(m, "Wall", Vector3.new(12, 6, 1.2), base * CFrame.new(0, 3.8, 6.2), STONE, M.Cobblestone)
	for i, h in { 1.6, 2.6, 0.8, 1.9 } do
		part(
			m,
			"WallTop",
			Vector3.new(2.8, h, 1.2),
			base * CFrame.new(-4.5 + (i - 1) * 3, 6.8 + h / 2, 6.2),
			STONE,
			M.Cobblestone
		)
	end
	local rune = part(
		m,
		"Rune",
		Vector3.new(2, 2, 0.12),
		base * CFrame.new(0, 4.6, 5.56) * rot(0, 0, 45),
		RUNE,
		M.SmoothPlastic,
		GHOST
	)
	nightGlow(rune)
	-- the altar table: one leg shorter, its top tipped over the chest
	part(m, "AltarLeg", Vector3.new(1.4, 6.2, 2.6), base * CFrame.new(-3.3, 0.8 + 3.1, 2.6), STONE, M.Slate)
	part(m, "AltarLeg", Vector3.new(1.4, 5, 2.6), base * CFrame.new(3.3, 0.8 + 2.5, 2.6), STONE, M.Slate)
	part(
		m,
		"Rubble",
		Vector3.new(1.6, 1, 1.4),
		base * CFrame.new(4.4, 1.3, 1) * rot(12, 30, 8),
		STONE_DARK,
		M.Slate,
		DECOR
	)
	part(m, "AltarTop", Vector3.new(8.2, 0.8, 3.6), base * CFrame.new(0, 6.8, 2.6) * rot(0, 0, -9), STONE_DARK, M.Slate)
	-- Noelle 7 (2.12 audit: from behind it was one flat wall): two leaning buttresses, ivy down the
	-- back, a breach of fallen blocks and a rubble heap at its foot. Fixed shapes, no rng draws.
	for _, x in { -4.6, 3.8 } do
		part(
			m,
			"Buttress",
			Vector3.new(1.8, 6.4, 3.4),
			base * CFrame.new(x, 3.2 + 0.4, 6.8 + 1.7) * rot(0, 180, 0),
			STONE_DARK,
			M.Slate,
			{ wedge = true }
		)
	end
	for _, v in { { -2.2, 5.2, 1, 5.5 }, { 1.4, 4.4, 0.9, 7 } } do
		part(m, "Ivy", Vector3.new(v[3], v[4], 0.15), base * CFrame.new(v[1], v[2], 6.85), MOSS, M.Grass, DECOR)
	end
	for _, r in
		{
			{ 0.4, 0.6, 8.6, 2.4, 1.2, 2, 25, 10 },
			{ -1.2, 0.5, 9.6, 1.8, 1, 1.6, -40, -12 },
			{ 1.9, 0.45, 9.8, 1.6, 0.9, 1.4, 70, 8 },
			{ 0.6, 1.5, 8.9, 1.6, 0.9, 1.4, 10, 22 },
			{ 6.6, 0.5, 9, 2.2, 1, 1.4, -15, 0 },
		}
	do
		part(
			m,
			"Rubble",
			Vector3.new(r[4], r[5], r[6]),
			base * CFrame.new(r[1], r[2], r[3]) * rot(r[8], r[7], 6),
			if r[2] > 1 then STONE_DARK else STONE,
			M.Slate,
			DECOR
		)
	end
	part(m, "Moss", Vector3.new(4, 0.14, 2.6), base * CFrame.new(-1.6, 7.3, 2.6) * rot(0, 0, -9), MOSS, M.Grass, DECOR)
	return (base * CFrame.new(0, 0.8, 2.4)).Position, yaw
end

local BARK = C(90, 62, 40)
local BARK_DARK = C(66, 46, 30)
local HEART = C(150, 112, 70)
local BONE = C(226, 214, 186)
local BONE_DARK = C(176, 160, 130)

-- Bram's Old Stump: a giant hollow stump with a doorway, roots, mushrooms, a stag skull over the way in
-- and an old bear trap. The chest is inside.
function TreasureProps.Stump(parent: Instance, ground: Vector3, yaw: number, rng: Random): (Vector3, number)
	local m = model(parent, "HollowStump")
	local base = CFrame.new(ground) * rot(0, yaw, 0)
	local radius = 4.8
	local staves = 14
	for i = 0, staves - 1 do
		local a = i * 360 / staves
		local front = a < 30 or a > 330 -- the doorway (front = -Z)
		if not front then
			local h = rng:NextNumber(5.5, 9)
			local cf = base * rot(0, a, 0) * CFrame.new(0, 0, -radius)
			part(m, "Stave", Vector3.new(2.4, h, 1.3), cf * CFrame.new(0, h / 2, 0) * rot(-4, 0, 0), BARK, M.Wood)
			part(
				m,
				"Rim",
				Vector3.new(2.3, 0.35, 1.2),
				cf * CFrame.new(0, h - 0.1, 0.15) * rot(-4, 0, 0),
				HEART,
				M.WoodPlanks,
				DECOR
			)
		end
	end
	-- the doorway's frame: two thick split staves
	for _, side in { -1, 1 } do
		local cf = base * rot(0, side * 38, 0) * CFrame.new(0, 0, -radius)
		part(
			m,
			"DoorStave",
			Vector3.new(1.6, 7.2, 1.6),
			cf * CFrame.new(0, 3.6, 0) * rot(0, 0, side * 4),
			BARK_DARK,
			M.Wood
		)
	end
	disc(m, "Soil", base * CFrame.new(0, 0.12, 0), radius * 2 - 0.6, 0.2, C(66, 48, 32), M.Ground)
	-- roots
	for _, deg in { 0, 55, 110, 250, 305 } do -- none across the doorway (front = 180 here)
		local a = math.rad(deg)
		local dir = Vector3.new(math.sin(a), 0, math.cos(a))
		local from = (base * CFrame.new(dir * (radius - 0.4) + Vector3.new(0, 1.4, 0))).Position
		local to = (base * CFrame.new(dir * (radius + 3.6) + Vector3.new(0, -0.3, 0))).Position
		beam(m, "Root", from, to, Vector2.new(1.4, 1.1), BARK_DARK, M.Wood)
	end
	-- stag skull over the doorway
	local skullCf = base * CFrame.new(0, 6.9, -radius - 0.9)
	part(m, "Skull", Vector3.new(1.2, 1, 1.8), skullCf * rot(-20, 0, 0), BONE, M.SmoothPlastic, DECOR)
	for _, side in { -1, 1 } do
		local root = (skullCf * CFrame.new(side * 0.5, 0.5, 0.2)).Position
		local mid = (skullCf * CFrame.new(side * 1.6, 1.9, 0.4)).Position
		local tip = (skullCf * CFrame.new(side * 2.2, 3.2, 0.1)).Position
		beam(m, "Antler", root, mid, Vector2.new(0.28, 0.28), BONE_DARK, M.SmoothPlastic)
		beam(m, "Antler", mid, tip, Vector2.new(0.22, 0.22), BONE_DARK, M.SmoothPlastic)
		beam(
			m,
			"Antler",
			mid,
			(skullCf * CFrame.new(side * 2.4, 2.1, -0.4)).Position,
			Vector2.new(0.2, 0.2),
			BONE_DARK,
			M.SmoothPlastic
		)
	end
	-- mushrooms on the bark
	for _, s in { { 120, 2.2 }, { 200, 3.6 }, { 250, 1.4 }, { 95, 4.4 } } do
		local cf = base * rot(0, s[1], 0) * CFrame.new(0, s[2], -radius - 0.9)
		part(m, "Stem", Vector3.new(0.35, 0.5, 0.35), cf, C(236, 226, 206), M.SmoothPlastic, DECOR)
		disc(m, "Cap", cf * CFrame.new(0, 0.3, 0), 1.3, 0.35, C(196, 52, 40), M.SmoothPlastic)
	end
	-- an old bear trap by the way in
	local trap = base * CFrame.new(2.6, 0.18, -radius - 3)
	disc(m, "Trap", trap, 2.2, 0.16, C(82, 74, 68), M.CorrodedMetal)
	for _, side in { -1, 1 } do
		part(
			m,
			"Jaw",
			Vector3.new(2, 0.5, 0.12),
			trap * CFrame.new(0, 0.25, side * 0.55) * rot(side * 25, 0, 0),
			C(96, 86, 78),
			M.CorrodedMetal,
			DECOR
		)
	end
	return (base * CFrame.new(0, 0, 0.8)).Position, yaw
end

local WATER = C(110, 182, 230)
local WATER_LIGHT = C(205, 236, 255)
local MOSSY_ROCK = C(120, 124, 112)
local HILL = C(104, 146, 66) -- the meadow's own grass (TownConfig Ground.Grass)

-- Behind the Mossy Falls: mossy rocks around a little alcove, a waterfall pouring over its mouth into a
-- pond with stones round it. Walk through the falling water to the chest.
function TreasureProps.Falls(parent: Instance, ground: Vector3, yaw: number, rng: Random): (Vector3, number)
	local m = model(parent, "MossyFalls")
	local base = CFrame.new(ground) * rot(0, yaw, 0)
	-- the rock mass (alcove x -4.6..4.6, back wall at z 2.4)
	crag(m, base * CFrame.new(0, 7.5, 6), Vector3.new(18, 15, 7.2), MOSSY_ROCK, M.Slate, rng, MOSS)
	crag(m, base * CFrame.new(-7.8, 5.5, 1) * rot(0, 8, 0), Vector3.new(6.4, 11, 10), MOSSY_ROCK, M.Slate, rng, MOSS)
	crag(m, base * CFrame.new(7.8, 5, 1) * rot(0, -6, 0), Vector3.new(6.4, 10, 10), MOSSY_ROCK, M.Slate, rng, MOSS)
	-- Noelle 7 (2.12 audit: from the sides and back it was a bare wall of rock): the rock mass now sits
	-- in a grassy hill that slopes down behind it (kept inside the meadow's 260 edge), boulders and
	-- bushes on the slope and at its sides (Studio 2.12: side slopes read as flat green triangles). Fixed shapes, no rng draws (the other treasures' random details stay as they were).
	-- a soft dome like the meadow's own hills (Studio 2.12: a wedge read as a flat green triangle); a
	-- deep ellipsoid sunk so only its top 11 studs show. Walk-through: a sphere mesh keeps a box collider.
	local hill =
		part(m, "HillBack", Vector3.new(24, 22, 22), base * CFrame.new(0, 0, 14), HILL, M.Grass, opts(nil, false))
	local dome = Instance.new("SpecialMesh")
	dome.MeshType = Enum.MeshType.Sphere
	dome.Parent = hill
	hill:SetAttribute("NoFade", true) -- client ViewFade: the hill you stand against stays solid
	-- an invisible round wall just inside the dome's foot keeps players out of it (Studio 2.12: walking
	-- in, the dome vanished round you and its boulders hung in the air)
	part(
		m,
		"HillBlocker",
		Vector3.new(12, 23, 23), -- cylinder: X = height, Y/Z = the diameter (the dome is 24 x 22: covers its long side too)
		base * CFrame.new(0, 6, 14) * rot(0, 0, 90),
		HILL,
		M.SmoothPlastic,
		{ shape = Enum.PartType.Cylinder, transparency = 1, decor = true }
	)
	for _, b in
		{
			{ -6, 9.8, 17, 4.2, 3, 3.6, 20 },
			{ 7, 5.6, 21.5, 3.4, 2.6, 3, -35 },
			{ -1, 7.4, 22.5, 2.6, 2, 2.4, 60 },
			{ -12.6, 1.2, 3, 3.6, 2.8, 3.2, 15 },
			{ 12.8, 1, 5.5, 3, 2.4, 2.8, -50 },
			{ -11.8, 0.9, 7.5, 2.4, 1.8, 2.2, 40 },
		}
	do
		part(
			m,
			"Boulder",
			Vector3.new(b[4], b[5], b[6]),
			base * CFrame.new(b[1], b[2], b[3]) * rot(-14, b[7], 6),
			MOSSY_ROCK,
			M.Slate,
			DECOR
		)
	end
	for _, b in
		{
			{ 3, 10.9, 14.5, 3.2 },
			{ -8, 1, 23, 2.6 },
			{ 7, 4.6, 22, 2.8 },
			{ 12.6, 1.2, 1.5, 2.4 },
			{ -13, 1.3, 6, 2.6 },
		}
	do
		part(
			m,
			"Bush",
			Vector3.new(b[4], b[4] * 0.75, b[4]),
			base * CFrame.new(b[1], b[2], b[3]),
			MOSS,
			M.Grass,
			opts(Enum.PartType.Ball, false)
		)
	end
	part(m, "Lip", Vector3.new(13, 2.4, 6.4), base * CFrame.new(0, 13.2, 1.2), MOSSY_ROCK, M.Slate)
	part(m, "LipMoss", Vector3.new(13.4, 0.5, 6.8), base * CFrame.new(0, 14.6, 1.2), MOSS, M.Grass, DECOR)
	rock(m, base * CFrame.new(-5, 17, 4), Vector3.new(7, 5, 6), MOSSY_ROCK, M.Slate, rng, MOSS)
	rock(m, base * CFrame.new(5, 16.5, 5), Vector3.new(6, 4, 5), MOSSY_ROCK, M.Slate, rng, MOSS)
	rock(m, base * CFrame.new(-10.5, 2, -4.5), Vector3.new(5, 4, 5), MOSSY_ROCK, M.Slate, rng, MOSS)
	rock(m, base * CFrame.new(11, 1.5, -3.5), Vector3.new(4, 3, 4), MOSSY_ROCK, M.Slate, rng, MOSS)
	part(m, "AlcoveFloor", Vector3.new(9.4, 0.2, 4.6), base * CFrame.new(0, 0.1, 0.3), C(84, 82, 72), M.Slate, DECOR)
	-- the falls: two sheets of water from the lip to the pond (walk-through)
	local lipWater = part(
		m,
		"Water",
		Vector3.new(7.4, 0.4, 2.2),
		base * CFrame.new(0, 14.5, -1.2),
		WATER,
		M.Glass,
		opts(nil, false, 0.3)
	)
	part(m, "Falls", Vector3.new(7, 13.8, 0.4), base * CFrame.new(0, 7.3, -2.1), WATER, M.Glass, opts(nil, false, 0.35))
	part(
		m,
		"FallsFoam",
		Vector3.new(5.2, 13.8, 0.3),
		base * CFrame.new(0.4, 7.3, -2.45),
		WATER_LIGHT,
		M.Glass,
		opts(nil, false, 0.6)
	)
	emitter(
		lipWater,
		WATER_LIGHT,
		22,
		NumberSequence.new(0.5),
		NumberRange.new(6, 10),
		NumberRange.new(1.1, 1.4),
		NumberSequence.new(0.35, 1),
		Enum.NormalId.Bottom,
		6,
		Vector3.new(0, -12, 0)
	)
	-- the pond in front
	disc(m, "Pond", base * CFrame.new(0, 0.13, -6.4), 13, 0.12, C(72, 140, 190), M.Glass, false, 0.2)
	for i = 2, 10 do -- not the back of the ring (that is the alcove's mouth)
		local a = math.rad(i * 30 + rng:NextNumber(-8, 8))
		local s = rng:NextNumber(1.1, 2)
		part(
			m,
			"PondStone",
			Vector3.new(s, s * 0.6, s),
			base * CFrame.new(math.sin(a) * 6.9, s * 0.25, -6.4 + math.cos(a) * 6.9) * rot(0, rng:NextNumber(0, 90), 0),
			C(136, 136, 128),
			M.Slate,
			DECOR
		)
	end
	for _, s in { { -2.6, -8.6 }, { 2.8, -5.8 } } do
		disc(m, "LilyPad", base * CFrame.new(s[1], 0.22, s[2]), 1.6, 0.06, C(76, 150, 66), M.Grass)
	end
	local mist = anchor(m, base * CFrame.new(0, 0.6, -3.4), Vector3.new(6, 0.5, 2))
	emitter(
		mist,
		Color3.new(1, 1, 1),
		5,
		NumberSequence.new(2.5, 5),
		NumberRange.new(1, 2),
		NumberRange.new(1.6, 2.4),
		NumberSequence.new(0.75, 1),
		Enum.NormalId.Top,
		40
	)
	return (base * CFrame.new(0, 0.2, 0.1)).Position, yaw
end

local BOG = C(58, 78, 44)
local REED = C(104, 132, 62)

-- Sunken Boat: a murky pool at the bog's edge with a half-sunk rowboat in it, reeds, a dead snag and
-- two planks out to the boat. The chest sits in the boat.
function TreasureProps.Bog(parent: Instance, ground: Vector3, yaw: number, rng: Random): (Vector3, number)
	local m = model(parent, "SunkenBoat")
	local base = CFrame.new(ground) * rot(0, yaw, 0)
	local pool = disc(m, "Pool", base * CFrame.new(0, 0.13, 0), 15, 0.12, BOG, M.Glass, false, 0.12)
	emitter(
		pool,
		C(150, 190, 110),
		1.5,
		NumberSequence.new(0.3, 0.6),
		NumberRange.new(0.6, 1),
		NumberRange.new(0.8, 1.2),
		NumberSequence.new(0.3, 1),
		Enum.NormalId.Left, -- the disc lies on its side: Left = up
		60
	)
	for i = 0, 7 do
		local a = math.rad(i * 45 + rng:NextNumber(-12, 12))
		local r = rng:NextNumber(7, 8)
		disc(
			m,
			"Mud",
			base * CFrame.new(math.sin(a) * r, 0.15, math.cos(a) * r),
			rng:NextNumber(3, 4.4),
			0.18,
			C(62, 60, 40),
			M.Mud
		)
	end
	-- the rowboat, nose down a little
	local boat = base * CFrame.new(0, 0.35, 0.5) * rot(-4, 0, 3)
	local plank = C(110, 82, 54)
	part(m, "Hull", Vector3.new(3.8, 0.4, 8), boat, plank, M.WoodPlanks)
	for _, side in { -1, 1 } do
		part(
			m,
			"Side",
			Vector3.new(0.35, 1.4, 7.2),
			boat * CFrame.new(side * 2, 0.6, 0.4) * rot(0, 0, side * -10),
			plank,
			M.WoodPlanks,
			DECOR
		)
		part(
			m,
			"Bow",
			Vector3.new(0.35, 1.4, 2.6),
			boat * CFrame.new(side * 1, 0.6, -4.4) * rot(0, side * -36, 0),
			plank,
			M.WoodPlanks,
			DECOR
		)
	end
	part(m, "Stern", Vector3.new(4, 1.4, 0.35), boat * CFrame.new(0, 0.6, 4), plank, M.WoodPlanks, DECOR)
	part(m, "Oar", Vector3.new(0.25, 0.2, 5), boat * CFrame.new(-3.4, -0.1, 1) * rot(0, 20, 6), plank, M.Wood, DECOR)
	-- planks from the shore
	part(
		m,
		"Plank",
		Vector3.new(1.2, 0.25, 6.4),
		base * CFrame.new(-0.5, 0.35, -7.4) * rot(0, 6, 0),
		C(96, 72, 48),
		M.WoodPlanks
	)
	part(
		m,
		"Plank",
		Vector3.new(1.1, 0.25, 5.6),
		base * CFrame.new(0.8, 0.3, -7.2) * rot(0, -5, 2),
		C(96, 72, 48),
		M.WoodPlanks
	)
	-- reeds with cattails
	for _, c in { { -6, 3 }, { 5.5, 4.5 }, { -4.5, -4 }, { 6, -2.5 } } do
		for _ = 1, 4 do
			local h = rng:NextNumber(2.6, 4.6)
			local cf = base
				* CFrame.new(c[1] + rng:NextNumber(-1, 1), h / 2, c[2] + rng:NextNumber(-1, 1))
				* rot(rng:NextNumber(-10, 10), 0, rng:NextNumber(-10, 10))
			part(m, "Reed", Vector3.new(0.16, h, 0.16), cf, REED, M.Grass, DECOR)
			if rng:NextNumber() < 0.6 then
				part(
					m,
					"Cattail",
					Vector3.new(0.36, 0.9, 0.36),
					cf * CFrame.new(0, h / 2 - 0.3, 0),
					C(96, 62, 36),
					M.SmoothPlastic,
					DECOR
				)
			end
		end
	end
	-- a dead snag leaning over the water
	local snag = (base * CFrame.new(-6.4, 0, 5.4)).Position
	local top = (base * CFrame.new(-3.6, 8.4, 3.6)).Position
	beam(m, "Snag", snag, top, Vector2.new(1.1, 1.1), C(80, 72, 62), M.Wood)
	beam(
		m,
		"Branch",
		(base * CFrame.new(-4.6, 5.6, 4.3)).Position,
		(base * CFrame.new(-2, 6.8, 6.6)).Position,
		Vector2.new(0.4, 0.4),
		C(80, 72, 62),
		M.Wood
	)
	beam(
		m,
		"Branch",
		(base * CFrame.new(-4, 7.4, 4)).Position,
		(base * CFrame.new(-1.2, 8.6, 2.4)).Position,
		Vector2.new(0.3, 0.3),
		C(80, 72, 62),
		M.Wood
	)
	disc(m, "LilyPad", base * CFrame.new(3.4, 0.21, 2.6), 1.5, 0.06, C(76, 140, 66), M.Grass)
	return (boat * CFrame.new(0, 0.2, 0.6)).Position, yaw + 90
end

-- ── Frostfang ──────────────────────────────────────────────────────────

local CLIFF_ICE = C(120, 134, 152)
local SNOW = C(240, 246, 252)
local ICE = C(170, 220, 245)

-- Behind the Frozen Falls: a cliff face with a waterfall frozen into columns of ice over an alcove.
-- One gap at the right side of the ice lets you in. A cold light glows behind the ice.
function TreasureProps.IceFalls(parent: Instance, ground: Vector3, yaw: number, rng: Random): (Vector3, number)
	local m = model(parent, "FrozenFalls")
	local base = CFrame.new(ground) * rot(0, yaw, 0)
	crag(m, base * CFrame.new(0, 15, 7), Vector3.new(24, 30, 8), CLIFF_ICE, M.Slate, rng, SNOW, M.Snow)
	crag(
		m,
		base * CFrame.new(-11.2, 9, 1) * rot(0, 6, 0),
		Vector3.new(8.4, 18, 10),
		CLIFF_ICE,
		M.Slate,
		rng,
		SNOW,
		M.Snow
	)
	crag(
		m,
		base * CFrame.new(11.2, 7.5, 1) * rot(0, -5, 0),
		Vector3.new(8.4, 15, 10),
		CLIFF_ICE,
		M.Slate,
		rng,
		SNOW,
		M.Snow
	)
	part(m, "Lip", Vector3.new(15, 3, 7), base * CFrame.new(0, 23.5, 0.5), CLIFF_ICE, M.Slate)
	part(m, "LipSnow", Vector3.new(15.4, 1, 7.4), base * CFrame.new(0, 25.4, 0.5), SNOW, M.Snow, DECOR)
	part(m, "AlcoveFloor", Vector3.new(13, 0.2, 6.5), base * CFrame.new(0, 0.1, 0), C(150, 170, 190), M.Ice, DECOR)
	-- the frozen falls: ice columns from x -6.4 to about +3; the gap up to the right rock (x 7) is the way in
	local x = -6.4
	while x < 1.4 do -- the last column ends by x 3.5
		local w = rng:NextNumber(1.5, 2.1)
		local cf = base * CFrame.new(x + w / 2, 11, -3 + rng:NextNumber(-0.3, 0.3))
		part(m, "IceColumn", Vector3.new(w, 22, rng:NextNumber(1.2, 1.8)), cf, ICE, M.Glass, opts(nil, true, 0.2))
		x += w * 0.85
	end
	-- icicles over the gap (short: head room to walk under)
	for i = 0, 4 do
		local h = rng:NextNumber(2.5, 7)
		part(
			m,
			"Icicle",
			Vector3.new(0.5, h, 0.5),
			base * CFrame.new(3.3 + i * 0.8, 22 - h / 2, -3) * rot(0, 45, 0),
			ICE,
			M.Glass,
			opts(nil, false, 0.15)
		)
	end
	disc(m, "FrozenPool", base * CFrame.new(-1, 0.13, -8), 12, 0.12, C(205, 235, 250), M.Ice)
	for _ = 1, 6 do
		local a = rng:NextNumber(0, math.pi * 2)
		local s = rng:NextNumber(0.6, 1.4)
		part(
			m,
			"IceShard",
			Vector3.new(s * 0.6, s * 2, s * 0.6),
			base
				* CFrame.new(-1 + math.cos(a) * 6.6, s * 0.7, -8 + math.sin(a) * 6.6)
				* rot(rng:NextNumber(-25, 25), 0, rng:NextNumber(-25, 25)),
			ICE,
			M.Glass,
			opts(nil, false, 0.15)
		)
	end
	local glow = anchor(m, base * CFrame.new(-1, 3, 1.2))
	light(glow, 14, 1.2, C(140, 210, 255))
	return (base * CFrame.new(-1.2, 0.2, 0.4)).Position, yaw
end

local CLOTH = C(176, 62, 50)

-- Lost Climber's Camp: a half-collapsed tent under snow, a dead campfire, an ice axe stuck in the snow,
-- a sled on its side, a snapped flag and footprints leading away. The climber's chest is at the tent.
function TreasureProps.Climber(parent: Instance, ground: Vector3, yaw: number, rng: Random): (Vector3, number)
	local m = model(parent, "LostCamp")
	local base = CFrame.new(ground) * rot(0, yaw, 0)
	local tent = base * CFrame.new(0, 0, 2.6)
	part(m, "Ridge", Vector3.new(0.35, 0.35, 7.6), tent * CFrame.new(0, 5, 0), C(96, 70, 46), M.Wood)
	for _, z in { -3.7, 3.7 } do
		part(m, "Pole", Vector3.new(0.3, 5, 0.3), tent * CFrame.new(0, 2.5, z), C(96, 70, 46), M.Wood, DECOR)
	end
	part(m, "Cloth", Vector3.new(0.2, 6.8, 7.4), tent * CFrame.new(-2.3, 2.5, 0) * rot(0, 0, -40), CLOTH, M.Fabric)
	local torn = CLOTH:Lerp(Color3.new(0, 0, 0), 0.15)
	part(m, "Cloth", Vector3.new(0.2, 5.6, 7), tent * CFrame.new(2.7, 1.3, 0.2) * rot(0, 0, 66), torn, M.Fabric) -- the fallen side
	part(
		m,
		"SnowOnTent",
		Vector3.new(0.6, 4.4, 6.4),
		tent * CFrame.new(-2.1, 3.2, 0.3) * rot(0, 0, -40),
		SNOW,
		M.Snow,
		DECOR
	)
	-- snow drifts
	for _, d in { { -4.5, 4.5, 4 }, { 4.6, 4, 3 }, { -5.5, -2, 2.6 }, { 3.5, -6.5, 2.2 }, { 0, 6.6, 3.4 } } do
		part(
			m,
			"Drift",
			Vector3.new(d[3], d[3] * 0.4, d[3] * 0.8),
			base * CFrame.new(d[1], d[3] * 0.15, d[2]) * rot(0, rng:NextNumber(0, 180), 0),
			SNOW,
			M.Snow
		)
	end
	-- the dead campfire, frozen over
	local fire = base * CFrame.new(-3.6, 0, -4.6)
	for i = 0, 5 do
		local a = math.rad(i * 60)
		part(
			m,
			"FireStone",
			Vector3.new(0.9, 0.6, 0.9),
			fire * CFrame.new(math.cos(a) * 1.4, 0.3, math.sin(a) * 1.4),
			C(96, 98, 104),
			M.Slate,
			DECOR
		)
	end
	for i = 0, 2 do
		part(
			m,
			"Log",
			Vector3.new(0.4, 0.4, 2.4),
			fire * CFrame.new(0, 0.35, 0) * rot(0, i * 60, 0),
			C(36, 30, 28),
			M.Wood,
			DECOR
		)
	end
	disc(m, "Frost", fire * CFrame.new(0, 0.6, 0), 2.6, 0.1, C(215, 238, 250), M.Ice)
	-- ice axe stuck in a drift
	local axe = base * CFrame.new(0.6, 1.4, -6.4) * rot(0, 30, 16)
	part(m, "AxeHandle", Vector3.new(0.24, 3, 0.24), axe, C(110, 80, 50), M.Wood, DECOR)
	part(m, "AxeHead", Vector3.new(1.6, 0.3, 0.24), axe * CFrame.new(0.3, 1.5, 0), C(150, 154, 160), M.Metal, DECOR)
	-- coil of rope
	disc(m, "Rope", base * CFrame.new(-2.6, 0.2, -1.4), 1.6, 0.35, C(170, 140, 90), M.Fabric)
	-- a sled on its side
	local sled = base * CFrame.new(5, 0.8, 1.6) * rot(0, -20, 80)
	part(m, "SledDeck", Vector3.new(1.6, 0.2, 4), sled, C(120, 88, 56), M.WoodPlanks)
	for _, sx in { -0.8, 0.8 } do
		part(m, "Runner", Vector3.new(0.15, 0.5, 4.4), sled * CFrame.new(sx, -0.3, 0.1), C(70, 70, 76), M.Metal, DECOR)
	end
	-- a snapped flag pole
	local pole = base * CFrame.new(-4.2, 2.3, 2.6) * rot(0, 0, 18)
	part(m, "FlagPole", Vector3.new(0.25, 4.6, 0.25), pole, C(96, 70, 46), M.Wood, DECOR)
	part(m, "Flag", Vector3.new(0.08, 1.2, 1.9), pole * CFrame.new(0, 1.7, 1), CLOTH, M.Fabric, GHOST)
	-- footprints leading off (snow dents)
	for i = 1, 6 do
		local side = if i % 2 == 0 then 0.5 else -0.5
		part(
			m,
			"Footprint",
			Vector3.new(0.7, 0.06, 1.1),
			base * CFrame.new(side - i * 0.4, 0.14, -6 - i * 1.6) * rot(0, 14, 0),
			C(196, 210, 226),
			M.Snow,
			GHOST
		)
	end
	return (base * CFrame.new(3.8, 0.1, -2.4)).Position, yaw - 25 -- beside the tent's door
end

-- Icehowl Hoard: a den rock with a snowy overhang, bones and skulls, scattered coins, a lost shield and
-- claw marks. The chest is half under the overhang.
function TreasureProps.Hoard(parent: Instance, ground: Vector3, yaw: number, rng: Random): (Vector3, number)
	local m = model(parent, "WolfHoard")
	local base = CFrame.new(ground) * rot(0, yaw, 0)
	crag(m, base * CFrame.new(0, 4, 5.4), Vector3.new(13, 8, 8), CLIFF_ICE, M.Slate, rng, SNOW, M.Snow)
	part(m, "Overhang", Vector3.new(10, 1.8, 6.4), base * CFrame.new(0.4, 7.6, 1.6) * rot(8, 0, -2), CLIFF_ICE, M.Slate)
	part(
		m,
		"OverSnow",
		Vector3.new(10.4, 0.8, 6.8),
		base * CFrame.new(0.4, 8.7, 1.8) * rot(8, 0, -2),
		SNOW,
		M.Snow,
		DECOR
	)
	part(m, "Brace", Vector3.new(2.2, 6, 2.2), base * CFrame.new(-4.6, 3, 0.6) * rot(0, 20, 4), CLIFF_ICE, M.Slate)
	-- claw marks on the rock
	for i = 0, 2 do
		part(
			m,
			"Claw",
			Vector3.new(0.22, 2.6, 0.1),
			base * CFrame.new(3.4 + i * 0.6, 4, 1.36) * rot(0, 0, 14),
			C(60, 66, 80),
			M.Slate,
			GHOST
		)
	end
	part(m, "Drift", Vector3.new(4.4, 1.5, 3), base * CFrame.new(-4.4, 0.5, -1.4) * rot(0, 22, 0), SNOW, M.Snow)
	-- bones and skulls
	for _ = 1, 8 do
		local x, z = rng:NextNumber(-6, 6), rng:NextNumber(-6, 0)
		part(
			m,
			"Bone",
			Vector3.new(0.35, 0.35, rng:NextNumber(1.6, 2.8)),
			base * CFrame.new(x, 0.25, z) * rot(0, rng:NextNumber(0, 180), rng:NextNumber(-10, 10)),
			BONE,
			M.SmoothPlastic,
			DECOR
		)
	end
	for _, s in { { 4.4, -2.6, 30 }, { -5.4, -4.2, -60 } } do
		local cf = base * CFrame.new(s[1], 0.6, s[2]) * rot(0, s[3], 0)
		part(m, "Skull", Vector3.new(1.2, 1, 1.4), cf, BONE, M.SmoothPlastic, DECOR)
		part(m, "Snout", Vector3.new(0.8, 0.6, 1), cf * CFrame.new(0, -0.15, -1), BONE_DARK, M.SmoothPlastic, DECOR)
		for _, ex in { -0.3, 0.3 } do
			part(
				m,
				"Eye",
				Vector3.new(0.3, 0.25, 0.1),
				cf * CFrame.new(ex, 0.12, -0.7),
				C(30, 30, 36),
				M.SmoothPlastic,
				GHOST
			)
		end
	end
	-- a small rib cage
	for i = 0, 3 do
		for _, side in { -1, 1 } do
			local from = (base * CFrame.new(-1 + i * 0.6, 1.6, -3.8)).Position
			local to = (base * CFrame.new(-1 + i * 0.6, 0.1, -3.8 + side * 1.4)).Position
			beam(m, "Rib", from, to, Vector2.new(0.2, 0.2), BONE, M.SmoothPlastic, GHOST)
		end
	end
	-- a lost shield leaning on the rock
	local shield = base * CFrame.new(5, 1.2, 0.6) * rot(0, -10, 0) * rot(-14, 0, 0)
	part(
		m,
		"Shield",
		Vector3.new(0.3, 2.4, 2.4),
		shield * rot(0, 90, 0),
		C(110, 118, 130),
		M.Metal,
		opts(Enum.PartType.Cylinder)
	)
	part(
		m,
		"Boss",
		Vector3.new(0.6, 0.6, 0.6),
		shield * CFrame.new(0, 0, -0.25),
		C(200, 160, 60),
		M.Metal,
		opts(Enum.PartType.Ball)
	)
	scatterCoins(m, base, Vector3.new(0.6, 0, -2.2), 2.6, 9, rng)
	return (base * CFrame.new(0.6, 0, -0.4)).Position, yaw
end

local CRYSTAL_A = C(150, 210, 255)
local CRYSTAL_B = C(190, 160, 255)

-- Crystal Heart: a ring of tall ice crystals with one narrow gap; inside, a glowing crystal floor and
-- a dais with the chest.
function TreasureProps.Geode(parent: Instance, ground: Vector3, yaw: number, rng: Random): (Vector3, number)
	local m = model(parent, "CrystalHeart")
	local base = CFrame.new(ground) * rot(0, yaw, 0)
	local radius = 7.2
	local gap = 32 -- degrees either side of the front kept open (~3.2 studs between the crystals)
	local count = 10
	for i = 0, count - 1 do
		local a = gap + i * (360 - 2 * gap) / (count - 1)
		local h = rng:NextNumber(9, 15)
		local color = if i % 2 == 0 then CRYSTAL_A else CRYSTAL_B
		local foot = base * rot(0, a, 0) * CFrame.new(0, 0, -radius)
		local spine = foot * rot(-12, 0, rng:NextNumber(-6, 6)) -- lean outward (front = -Z = out)
		part(
			m,
			"Crystal",
			Vector3.new(3.1, h, 3.1),
			spine * CFrame.new(0, h / 2 - 0.5, 0) * rot(0, 45, 0),
			color,
			M.Glass,
			opts(nil, true, 0.12)
		)
		part(
			m,
			"Point",
			Vector3.new(2.2, 2.2, 2.2),
			spine * CFrame.new(0, h - 0.2, 0) * rot(45, 45, 0),
			color,
			M.Glass,
			opts(nil, false, 0.12)
		)
		part(m, "Core", Vector3.new(0.6, h * 0.7, 0.6), spine * CFrame.new(0, h * 0.4, 0), color, M.Neon, GHOST)
	end
	-- small crystals outside the ring (silhouette)
	for i = 1, 6 do
		local a = math.rad(rng:NextNumber(40, 320))
		local h = rng:NextNumber(2.5, 5)
		part(
			m,
			"SmallCrystal",
			Vector3.new(1.3, h, 1.3),
			base
				* CFrame.new(math.sin(a) * 10.5, h / 2 - 0.3, -math.cos(a) * 10.5)
				* rot(rng:NextNumber(-20, 20), 45, rng:NextNumber(-20, 20)),
			if i % 2 == 0 then CRYSTAL_A else CRYSTAL_B,
			M.Glass,
			opts(nil, false, 0.15)
		)
	end
	local floor = disc(
		m,
		"CrystalFloor",
		base * CFrame.new(0, 0.14, 0),
		radius * 2 - 1,
		0.14,
		C(200, 230, 255),
		M.Glass,
		false,
		0.1
	)
	emitter(
		floor,
		CRYSTAL_A,
		4,
		NumberSequence.new(0.25, 0),
		NumberRange.new(1, 2),
		NumberRange.new(1.5, 2.5),
		NumberSequence.new(0.2, 1),
		Enum.NormalId.Left, -- the disc lies on its side: Left = up
		50
	)
	part(m, "Dais", Vector3.new(5.2, 0.6, 5.2), base * CFrame.new(0, 0.4, 0) * rot(0, 45, 0), C(170, 190, 220), M.Ice)
	part(m, "DaisTop", Vector3.new(4.4, 0.5, 4.4), base * CFrame.new(0, 0.95, 0), C(205, 225, 250), M.Ice)
	local glow = anchor(m, base * CFrame.new(0, 5, 0))
	light(glow, 18, 1.5, C(160, 180, 255))
	return (base * CFrame.new(0, 1.2, 0)).Position, yaw
end

-- ── Ember Wastes ───────────────────────────────────────────────────────

local ASH = C(64, 50, 46)

-- Dragon's Ribcage: the bones of a great dragon: skull with an open jaw and horns (embers in its eyes),
-- a neck, a ribcage you can walk into between the ribs, and a long tail. The chest is inside the ribs.
function TreasureProps.Ribs(parent: Instance, ground: Vector3, yaw: number, rng: Random): (Vector3, number)
	local m = model(parent, "DragonRibs")
	local base = CFrame.new(ground) * rot(0, yaw, 0)
	local function w(x: number, y: number, z: number): Vector3
		return (base * CFrame.new(x, y, z)).Position
	end
	local SPINE_Y = 10
	-- spine over the ribcage, then the tail curling down to the ground
	for i = 0, 8 do
		local z = -10 + i * 2.5
		part(m, "Vertebra", Vector3.new(1.8, 1.6, 2), base * CFrame.new(0, SPINE_Y, z), BONE, M.SmoothPlastic, DECOR)
		part(
			m,
			"Spike",
			Vector3.new(0.5, 1.6, 1),
			base * CFrame.new(0, SPINE_Y + 1.4, z) * rot(-20, 0, 0),
			BONE_DARK,
			M.SmoothPlastic,
			DECOR
		)
	end
	local prev = w(0, SPINE_Y, 10)
	for i = 1, 8 do
		local t = i / 8
		local p = w(math.sin(t * 2.4) * 5, SPINE_Y * (1 - t) ^ 1.6 + 0.6, 10 + i * 2.4)
		beam(m, "Tail", prev, p, Vector2.new(1.6 - t, 1.4 - t), BONE, M.SmoothPlastic)
		prev = p
	end
	-- ribs (pairs); the front right one is broken off: that is the easy way in
	for i, z in { -8, -4.6, -1.2, 2.2, 5.6 } do
		for _, side in { -1, 1 } do
			local a = w(side * 0.8, SPINE_Y - 0.2, z)
			local b = w(side * 5.6, SPINE_Y - 1.8, z)
			local c = w(side * 7.2, 4, z)
			local d = w(side * 6.2, 0.2, z + 0.6)
			beam(m, "Rib", a, b, Vector2.new(0.8, 0.9), BONE, M.SmoothPlastic)
			if not (side == 1 and i == 2) then
				beam(m, "Rib", b, c, Vector2.new(0.8, 0.9), BONE, M.SmoothPlastic)
				beam(m, "Rib", c, d, Vector2.new(0.7, 0.8), BONE_DARK, M.SmoothPlastic)
			end
		end
	end
	part(
		m,
		"BrokenRib",
		Vector3.new(0.8, 0.8, 4.6),
		base * CFrame.new(9, 0.45, -6) * rot(0, 30, 4),
		BONE_DARK,
		M.SmoothPlastic
	)
	-- neck up to the skull
	prev = w(0, SPINE_Y, -10)
	for i = 1, 3 do
		local p = w(0, SPINE_Y - i * 1.5, -10 - i * 1.6)
		beam(m, "Neck", prev, p, Vector2.new(1.7, 1.5), BONE, M.SmoothPlastic)
		prev = p
	end
	-- the skull: cranium, snout, an open jaw on the ground, horns, glowing eyes
	local skull = base * CFrame.new(0, 5.2, -16.5) * rot(-6, 0, 0)
	part(m, "Cranium", Vector3.new(5, 3.8, 5.6), skull, BONE, M.SmoothPlastic)
	part(m, "Snout", Vector3.new(3.4, 2.2, 5), skull * CFrame.new(0, -0.6, -5), BONE, M.SmoothPlastic)
	part(m, "Brow", Vector3.new(5.4, 0.8, 1.4), skull * CFrame.new(0, 1.6, -2.4), BONE_DARK, M.SmoothPlastic, DECOR)
	part(
		m,
		"Jaw",
		Vector3.new(3.2, 0.9, 6.4),
		base * CFrame.new(0, 0.9, -19.6) * rot(14, 0, 0),
		BONE_DARK,
		M.SmoothPlastic
	)
	for i = 0, 3 do
		for _, side in { -1, 1 } do
			part(
				m,
				"Tooth",
				Vector3.new(0.4, 1.1, 0.4),
				skull * CFrame.new(side * 1.3, -2.1, -3.4 - i * 1.1),
				BONE,
				M.SmoothPlastic,
				GHOST
			)
		end
	end
	for _, side in { -1, 1 } do
		part(
			m,
			"Eye",
			Vector3.new(0.9, 0.6, 0.2),
			skull * CFrame.new(side * 1.7, 0.7, -2.95),
			C(255, 120, 40),
			M.Neon,
			GHOST
		)
		local h1 = w(side * 2, 7.4, -15.6)
		local h2 = w(side * 3.6, 10, -12.4)
		local h3 = w(side * 3.4, 11.4, -9.6)
		beam(m, "Horn", h1, h2, Vector2.new(0.9, 0.9), C(70, 58, 50), M.Slate)
		beam(m, "Horn", h2, h3, Vector2.new(0.6, 0.6), C(70, 58, 50), M.Slate)
	end
	local ember = anchor(m, skull * CFrame.new(0, 0, 0))
	light(ember, 12, 1.4, C(255, 120, 50))
	-- a big claw bone each side, ash patches under the ribs
	for _, side in { -1, 1 } do
		part(
			m,
			"Leg",
			Vector3.new(1.2, 1.1, 7),
			base * CFrame.new(side * 10.5, 0.55, 2) * rot(0, side * 25, 0),
			BONE_DARK,
			M.SmoothPlastic
		)
		for k = -1, 1 do
			part(
				m,
				"Claw",
				Vector3.new(0.4, 0.5, 1.6),
				base * CFrame.new(side * 11.6 + k * 0.6, 0.3, -1.6) * rot(0, side * 25 + k * 15, 0),
				C(70, 58, 50),
				M.Slate,
				DECOR
			)
		end
	end
	disc(m, "Ash", base * CFrame.new(0, 0.12, 0), 14, 0.1, ASH, M.Slate)
	part(
		m,
		"Sand",
		Vector3.new(4, 0.5, 3),
		base * CFrame.new(3, 0.25, 6) * rot(0, rng:NextNumber(0, 90), 0),
		C(84, 66, 58),
		M.Slate,
		DECOR
	)
	return (base * CFrame.new(0, 0.2, 0)).Position, yaw - 90 -- faces the broken rib (+X)
end

local BASALT = C(52, 40, 38)
local CRUST = C(110, 40, 22)
local LAVA = C(255, 120, 30)

-- Behind the Firefall: dark cliffs with lava pouring off a lip into a glowing pool; a ledge runs
-- behind the fall to an alcove where the chest waits. (The lava here is looks only.)
function TreasureProps.Firefall(parent: Instance, ground: Vector3, yaw: number, rng: Random): (Vector3, number)
	local m = model(parent, "Firefall")
	local base = CFrame.new(ground) * rot(0, yaw, 0)
	crag(m, base * CFrame.new(0, 15, 7), Vector3.new(26, 30, 8), BASALT, M.Basalt, rng, CRUST, M.Basalt)
	crag(m, base * CFrame.new(-11.6, 8.5, 1) * rot(0, 5, 0), Vector3.new(8.2, 17, 10), BASALT, M.Basalt, rng)
	crag(m, base * CFrame.new(11.6, 6, 1) * rot(0, -6, 0), Vector3.new(8.2, 12, 10), BASALT, M.Basalt, rng)
	part(m, "Lip", Vector3.new(16, 3, 7), base * CFrame.new(0, 23.5, 0.5), BASALT, M.Basalt)
	part(m, "AlcoveFloor", Vector3.new(14, 0.2, 6), base * CFrame.new(0, 0.1, 0.4), C(70, 54, 50), M.Basalt, DECOR)
	-- the lava fall on the left half (x -5.6 .. -0.4)
	local lip = part(m, "LavaLip", Vector3.new(5.6, 0.6, 3), base * CFrame.new(-3, 25.2, -1.4), LAVA, M.Neon, GHOST)
	part(m, "LavaFall", Vector3.new(5, 24.4, 0.6), base * CFrame.new(-3, 12.6, -3.2), LAVA, M.Neon, GHOST)
	for _, x in { -5.7, -0.3 } do
		part(m, "Crust", Vector3.new(0.6, 24, 0.8), base * CFrame.new(x, 12.4, -3.2), CRUST, M.Basalt, GHOST)
	end
	emitter(
		lip,
		C(255, 160, 60),
		14,
		NumberSequence.new(0.45, 0.1),
		NumberRange.new(4, 8),
		NumberRange.new(1.2, 1.6),
		NumberSequence.new(0, 1),
		Enum.NormalId.Bottom,
		8,
		Vector3.new(0, -14, 0)
	)
	local pool = disc(m, "LavaPool", base * CFrame.new(-3, 0.16, -6.8), 8, 0.14, LAVA, M.Neon)
	local smoke = Instance.new("Smoke")
	smoke.Color = C(70, 56, 52)
	smoke.Size = 4
	smoke.RiseVelocity = 3
	smoke.Opacity = 0.12
	smoke.Parent = pool
	for i = 0, 8 do
		local a = math.rad(i * 40 + rng:NextNumber(-8, 8))
		local s = rng:NextNumber(1.4, 2.4)
		part(
			m,
			"PoolRock",
			Vector3.new(s, s * 0.7, s),
			base
				* CFrame.new(-3 + math.sin(a) * 4.6, s * 0.3, -6.8 + math.cos(a) * 4.6)
				* rot(0, rng:NextNumber(0, 90), 0),
			BASALT,
			M.Basalt
		)
	end
	-- the ledge stones from the right, round the pool, behind the fall
	for i, s in { { 5.6, -7.6 }, { 4.6, -4.6 }, { 3.6, -1.8 } } do
		part(
			m,
			"Ledge",
			Vector3.new(3.4, 0.5, 2.8),
			base * CFrame.new(s[1], 0.25, s[2]) * rot(0, i * 12, 0),
			C(84, 70, 64),
			M.Basalt,
			DECOR
		)
	end
	local glow = anchor(m, base * CFrame.new(-3, 4, -4.5))
	light(glow, 22, 2, C(255, 130, 50))
	return (base * CFrame.new(-1.6, 0.2, 0.4)).Position, yaw
end

local CHAR = C(46, 36, 30)
local CHAR_LIGHT = C(78, 60, 46)

-- Burnt Caravan: a merchant's wagon tipped on its side and burnt, a wheel lying flat, a broken one
-- leaning, charred crates, a fallen barrel, scorched canvas and smouldering embers. The strongbox
-- (the chest) lies in front of the wreck.
function TreasureProps.Caravan(parent: Instance, ground: Vector3, yaw: number, rng: Random): (Vector3, number)
	local m = model(parent, "BurntCaravan")
	local base = CFrame.new(ground) * rot(0, yaw, 0)
	-- the wagon on its side (its floor stands up at the back)
	part(m, "WagonFloor", Vector3.new(8.4, 4.2, 0.5), base * CFrame.new(0, 2.3, 3) * rot(-10, 0, 0), CHAR, M.WoodPlanks)
	part(
		m,
		"WagonSide",
		Vector3.new(8.4, 0.4, 1.8),
		base * CFrame.new(0, 4.5, 2.2) * rot(-10, 0, 0),
		CHAR_LIGHT,
		M.WoodPlanks,
		DECOR
	)
	part(m, "WagonSide", Vector3.new(8.4, 0.4, 1.8), base * CFrame.new(0, 0.3, 1.9), CHAR_LIGHT, M.WoodPlanks, DECOR)
	for _, x in { -4.2, 4.2 } do
		part(
			m,
			"WagonEnd",
			Vector3.new(0.4, 4.2, 1.8),
			base * CFrame.new(x, 2.3, 2.2) * rot(-10, 0, 0),
			CHAR_LIGHT,
			M.WoodPlanks,
			DECOR
		)
	end
	for _, x in { -2.6, 2.6 } do
		part(
			m,
			"Axle",
			Vector3.new(0.4, 0.4, 2.8),
			base * CFrame.new(x, 2.3, 4.6) * rot(-10, 0, 0),
			C(40, 36, 34),
			M.Metal,
			DECOR
		)
	end
	-- wheels: one up on its axle, one flat on the ground, one broken leaning
	local up = base * CFrame.new(2.6, 2.3, 6.1) * rot(-10, 0, 0)
	part(m, "Wheel", Vector3.new(0.4, 3.2, 3.2), up * rot(0, 90, 0), CHAR_LIGHT, M.Wood, opts(Enum.PartType.Cylinder))
	local flat = base * CFrame.new(-6.4, 0.3, -1.6)
	disc(m, "Wheel", flat, 3.2, 0.4, CHAR_LIGHT, M.Wood, true)
	for i = 0, 1 do
		part(
			m,
			"Spoke",
			Vector3.new(0.25, 0.2, 3),
			flat * CFrame.new(0, 0.25, 0) * rot(0, i * 90 + 20, 0),
			CHAR,
			M.Wood,
			DECOR
		)
	end
	part(
		m,
		"BrokenWheel",
		Vector3.new(0.4, 3.2, 3.2),
		base * CFrame.new(-4.8, 1.6, 4.4) * rot(0, 70, 18),
		CHAR,
		M.Wood,
		opts(Enum.PartType.Cylinder)
	)
	part(
		m,
		"Yoke",
		Vector3.new(0.4, 0.4, 6.4),
		base * CFrame.new(5.4, 0.25, -2.4) * rot(0, -30, 0),
		CHAR_LIGHT,
		M.Wood,
		DECOR
	)
	-- scorched canvas and its hoops
	part(
		m,
		"Canvas",
		Vector3.new(6, 0.12, 3.6),
		base * CFrame.new(-0.6, 0.16, -0.4) * rot(0, 8, 2),
		C(70, 62, 52),
		M.Fabric,
		GHOST
	)
	for i = 0, 2 do
		local x = -2.4 + i * 2.4
		beam(
			m,
			"Hoop",
			(base * CFrame.new(x, 0.2, -2.8)).Position,
			(base * CFrame.new(x + 0.3, 2.2, -1.4)).Position,
			Vector2.new(0.2, 0.2),
			C(30, 26, 24),
			M.Wood,
			GHOST
		)
	end
	-- cargo
	for _, c in { { 3.8, -1.2, 2 }, { 5.2, 1.4, 1.6 }, { -3.6, -3.8, 1.4 } } do
		part(
			m,
			"Crate",
			Vector3.new(c[3], c[3], c[3]),
			base * CFrame.new(c[1], c[3] / 2, c[2]) * rot(0, rng:NextNumber(0, 60), 0),
			CHAR_LIGHT,
			M.WoodPlanks
		)
	end
	part(
		m,
		"Barrel",
		Vector3.new(2.4, 1.8, 1.8),
		base * CFrame.new(-5.8, 0.9, 2.4) * rot(0, 30, 0),
		CHAR_LIGHT,
		M.Wood,
		opts(Enum.PartType.Cylinder, true)
	)
	local ember = part(
		m,
		"Embers",
		Vector3.new(1.6, 0.3, 1.6),
		base * CFrame.new(5.2, 1.6 + 0.15, 1.4),
		C(255, 110, 40),
		M.Neon,
		GHOST
	)
	local fire = Instance.new("Fire")
	fire.Size = 2.5
	fire.Heat = 6
	fire.Color = C(255, 120, 40)
	fire.SecondaryColor = C(120, 40, 20)
	fire.Parent = ember
	local smoke = Instance.new("Smoke")
	smoke.Color = C(60, 52, 50)
	smoke.Size = 2
	smoke.RiseVelocity = 4
	smoke.Opacity = 0.15
	smoke.Parent = ember
	light(ember, 12, 1, C(255, 130, 60))
	scatterCoins(m, base, Vector3.new(-1.4, 0, -3), 2.2, 6, rng)
	return (base * CFrame.new(-1.2, 0.2, -1.6)).Position, yaw
end

local EGG = C(110, 34, 28)

-- Cindermaw Clutch: a nest of charred branches and rocks with huge red eggs glowing through their
-- cracks, one already hatched. The chest sits among the eggs.
function TreasureProps.Clutch(parent: Instance, ground: Vector3, yaw: number, rng: Random): (Vector3, number)
	local m = model(parent, "CinderClutch")
	local base = CFrame.new(ground) * rot(0, yaw, 0)
	disc(m, "Ash", base * CFrame.new(0, 0.13, 0), 11, 0.12, C(58, 40, 36), M.Slate)
	-- two rings of branches, open at the front
	for ring = 0, 1 do
		local r = 5.6 - ring * 0.6
		for i = 0, 13 do
			local a = i * 360 / 14 + ring * 12
			if a > 28 and a < 332 then
				local cf = base * rot(0, a, 0) * CFrame.new(0, 0.45 + ring * 0.55, -r)
				part(
					m,
					"Branch",
					Vector3.new(rng:NextNumber(3.6, 5), 0.6, 0.6),
					cf * rot(rng:NextNumber(-12, 12), rng:NextNumber(-12, 12), rng:NextNumber(-8, 8)),
					if (i + ring) % 2 == 0 then CHAR else CHAR_LIGHT,
					M.Wood,
					DECOR
				)
			end
		end
	end
	for i = 0, 4 do
		local a = math.rad(50 + i * 65)
		local s = rng:NextNumber(1.6, 2.6)
		part(
			m,
			"NestRock",
			Vector3.new(s, s * 0.8, s),
			base * CFrame.new(math.sin(a) * 6.6, s * 0.35, -math.cos(a) * 6.6) * rot(0, rng:NextNumber(0, 90), 0),
			BASALT,
			M.Basalt
		)
	end
	-- eggs round the chest (not in front of it)
	for i, a in { 70, 130, 200, 255, 300 } do
		local cf = base * rot(0, a, 0) * CFrame.new(0, 0, -4.2)
		if i == 3 then
			-- the hatched one: shell shards
			for k = 0, 3 do
				part(
					m,
					"Shell",
					Vector3.new(1.2, 0.9, 0.25),
					cf
						* CFrame.new(math.cos(k * 1.6) * 0.9, 0.45, math.sin(k * 1.6) * 0.9)
						* rot(rng:NextNumber(-40, 40), k * 90, rng:NextNumber(-30, 30)),
					EGG,
					M.Slate,
					DECOR
				)
			end
		else
			part(
				m,
				"Egg",
				Vector3.new(2.8, 2.8, 2.8),
				cf * CFrame.new(0, 1.3, 0),
				EGG,
				M.Slate,
				opts(Enum.PartType.Ball, true)
			)
			part(
				m,
				"EggTop",
				Vector3.new(2.1, 2.1, 2.1),
				cf * CFrame.new(0, 2.4, 0),
				EGG,
				M.Slate,
				opts(Enum.PartType.Ball)
			)
			for k = 0, 1 do
				part(
					m,
					"Crack",
					Vector3.new(0.14, 1.5, 0.14),
					cf * rot(0, k * 140 + 30, 0) * CFrame.new(0, 1.8, -1.32) * rot(0, 0, 20 - k * 40),
					LAVA,
					M.Neon,
					GHOST
				)
			end
		end
	end
	local glow = anchor(m, base * CFrame.new(0, 2.5, 0))
	light(glow, 14, 1.3, C(255, 120, 50))
	return (base * CFrame.new(0, 0.2, 0.2)).Position, yaw
end

return TreasureProps
