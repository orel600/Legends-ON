--!strict
-- Builders for WorldRoadsService (WorldRoadsConfig): milestones, border rocks and stumps, and the
-- roadside landmarks. Server only, anchored low-poly parts in the town's style (TownProps helpers).
-- Every landmark gets a CFrame on the ground (y = 0.1) whose front (-Z) faces the road; the arch and
-- the bridge get one lying along the road instead (-Z = the road's direction).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cfg = require(ReplicatedStorage.Shared.Config.WorldRoadsConfig)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local TownProps = require(script.Parent.TownProps)

local part = TownProps.part
local cylinder = TownProps.cylinder
local Pal = TownConfig.Palette
local C = Color3.fromRGB

local DECOR: TownProps.PartOpts = { decor = true }
local NC: TownProps.PartOpts = { decor = true, collide = false }
local WEDGE_NC: TownProps.PartOpts = { decor = true, collide = false, wedge = true }

local WOOD = C(118, 86, 58)
local WOOD_DARK = C(78, 56, 40)
local CHAR = C(38, 32, 30)
local CHAR_LIGHT = C(64, 52, 44)
local STONE = C(132, 128, 122)
local STONE_DARK = C(98, 94, 90)
local MOSS = C(88, 124, 54)
local SNOW = C(240, 246, 252)
local ICE = C(168, 208, 236)
local CANVAS = C(214, 196, 160)
local EMBER = C(255, 120, 40)

local WorldRoadsProps = {}

-- Half the bridge's length along the trail: the trail leaves this gap for it.
WorldRoadsProps.BRIDGE_HALF = 8

local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- A block from a to b (long side Z).
local function beam(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	thick: Vector2,
	color: Color3,
	material: Enum.Material,
	opts: TownProps.PartOpts?
): BasePart
	return part(
		parent,
		name,
		Vector3.new(thick.X, thick.Y, (b - a).Magnitude),
		CFrame.lookAt((a + b) / 2, b),
		color,
		material,
		opts
	)
end

-- A text face on a board (both sides when back = true).
local function label(board: BasePart, text: string, color: Color3, faces: { Enum.NormalId })
	for _, face in faces do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 1
		gui.Parent = board
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(0.9, 0.8)
		t.Position = UDim2.fromScale(0.05, 0.1)
		t.BackgroundTransparency = 1
		t.Text = text
		t.Font = Enum.Font.Fantasy
		t.TextScaled = true
		t.TextColor3 = color
		t.Parent = gui
	end
end

-- ── small pieces ───────────────────────────────────────────────────────

-- A Warden milestone: a leaning granite stone with a rune that glows Warden blue after dusk.
function WorldRoadsProps.milestone(parent: Instance, face: CFrame, rng: Random)
	local m = model(parent, "Milestone")
	local cf = face * CFrame.Angles(math.rad(rng:NextNumber(-4, 4)), 0, 0)
	part(m, "Footing", Vector3.new(1.8, 0.4, 1.3), face * CFrame.new(0, 0.2, 0), STONE_DARK, Enum.Material.Slate, NC)
	part(m, "Stone", Vector3.new(1.2, 3, 0.8), cf * CFrame.new(0, 1.7, 0), STONE, Enum.Material.Slate)
	-- a pointed top: a block turned 45 degrees, half sunk into the stone
	part(
		m,
		"Top",
		Vector3.new(0.85, 0.85, 0.8),
		cf * CFrame.new(0, 3.2, 0) * CFrame.Angles(0, 0, math.rad(45)),
		STONE,
		Enum.Material.Slate,
		NC
	)
	-- the Warden rune, carved on both faces and standing proud of the stone so it reads from the road
	-- (Studio 1.12: the first thin rune was lost in the grey); Warden blue by day, glowing after dusk
	for _, side in { -1, 1 } do
		local face = cf * CFrame.new(0, 1.9, side * 0.44) * CFrame.Angles(0, if side < 0 then 0 else math.pi, 0)
		local bits = {
			{ Vector3.new(0.3, 1.6, 0.1), CFrame.new() },
			{ Vector3.new(0.8, 0.24, 0.1), CFrame.new(0, 0.42, -0.015) * CFrame.Angles(0, 0, 0.5) },
			{ Vector3.new(0.8, 0.24, 0.1), CFrame.new(0, -0.42, -0.015) * CFrame.Angles(0, 0, -0.5) },
			{ Vector3.new(0.5, 0.5, 0.1), CFrame.new(0, 0, -0.03) * CFrame.Angles(0, 0, math.rad(45)) },
		}
		for _, b in bits do
			local rune = part(m, "Rune", b[1], face * b[2], Cfg.Milestone.RuneDay, Enum.Material.SmoothPlastic, NC)
			TownProps.nightGlow(rune, Cfg.Milestone.RuneNight)
		end
	end
	part(
		m,
		"Moss",
		Vector3.new(1.0, 0.14, 0.6),
		cf * CFrame.new(0.1, 3.0, 0.05) * CFrame.Angles(0, 0, 0.3),
		MOSS,
		Enum.Material.Grass,
		NC
	)
end

function WorldRoadsProps.frostRock(parent: Instance, at: Vector3, rng: Random)
	local s = Vector3.new(rng:NextNumber(2, 4), rng:NextNumber(1.2, 2.4), rng:NextNumber(2, 3.5))
	local cf = CFrame.new(at + Vector3.new(0, s.Y * 0.35, 0))
		* CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0, 6.28), rng:NextNumber(-0.2, 0.2))
	part(parent, "FrostRock", s, cf, C(128, 136, 150), Enum.Material.Slate, DECOR)
	part(
		parent,
		"RockSnow",
		Vector3.new(s.X * 0.85, 0.3, s.Z * 0.8),
		cf * CFrame.new(0, s.Y / 2 + 0.1, 0),
		SNOW,
		Enum.Material.Snow,
		NC
	)
end

function WorldRoadsProps.charredStump(parent: Instance, at: Vector3, rng: Random)
	local h = rng:NextNumber(1.4, 3.2)
	local d = rng:NextNumber(1.1, 1.8)
	local cf = CFrame.new(at) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	cylinder(parent, "Stump", h, d, cf * CFrame.new(0, h / 2, 0), CHAR, Enum.Material.Wood, DECOR)
	-- a jagged snapped top
	part(
		parent,
		"Snap",
		Vector3.new(d * 0.5, 1, d * 0.6),
		cf * CFrame.new(d * 0.15, h + 0.4, 0),
		CHAR_LIGHT,
		Enum.Material.Wood,
		WEDGE_NC
	)
	if rng:NextNumber() < 0.4 then
		part(
			parent,
			"Ember",
			Vector3.new(0.4, 0.2, 0.4),
			cf * CFrame.new(0, h + 0.05, -d * 0.2),
			EMBER,
			Enum.Material.Neon,
			NC
		)
	end
end

-- ── the crossroads signpost ────────────────────────────────────────────

local function arrowBoard(parent: Instance, from: Vector3, dir: Vector3, length: number, text: string)
	local a = from + dir * 0.35
	local b = a + dir * length
	local board = beam(parent, "Arrow", a, b, Vector2.new(0.3, 1.5), WOOD, Enum.Material.Wood, DECOR)
	-- the point: a block turned 45 degrees about the board's thin axis
	local tip = CFrame.lookAt(b, b + dir) * CFrame.Angles(math.rad(45), 0, 0)
	part(parent, "ArrowTip", Vector3.new(0.3, 1.06, 1.06), tip, WOOD, Enum.Material.Wood, NC)
	label(board, text, Pal.Gold, { Enum.NormalId.Left, Enum.NormalId.Right })
end

function WorldRoadsProps.Crossroads(parent: Instance, cf: CFrame, _rng: Random)
	local m = model(parent, "Crossroads")
	local text = Cfg.Text.Crossroads
	-- a cairn of stones round the foot
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2
		part(
			m,
			"Cairn",
			Vector3.new(1.6, 1.1, 1.3),
			cf * CFrame.new(math.cos(a) * 1.1, 0.5, math.sin(a) * 1.1) * CFrame.Angles(0.2, a, 0.15),
			if i % 2 == 0 then STONE else STONE_DARK,
			Enum.Material.Slate,
			DECOR
		)
	end
	part(m, "Post", Vector3.new(0.8, 11, 0.8), cf * CFrame.new(0, 5.5, 0), WOOD_DARK, Enum.Material.Wood)
	part(m, "PostCap", Vector3.new(1.3, 0.4, 1.3), cf * CFrame.new(0, 11.1, 0), WOOD, Enum.Material.Wood, NC)
	part(
		m,
		"PostPeak",
		Vector3.new(0.8, 0.8, 0.8),
		cf * CFrame.new(0, 11.6, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
		WOOD_DARK,
		Enum.Material.Wood,
		NC
	)
	local base = cf.Position
	local up = Vector3.yAxis
	arrowBoard(m, base + up * 9.6, Vector3.new(-1, 0, 0), 5.4, text.West)
	arrowBoard(m, base + up * 8.0, Vector3.new(1, 0, 0), 5.6, text.East)
	arrowBoard(m, base + up * 6.5, Vector3.new(0.94, 0, -0.34).Unit, 5.2, text.EastLow)
	arrowBoard(m, base + up * 5.0, Vector3.new(0, 0, 1), 3.6, text.North)
	-- a WANTED notice nailed on the side the town road sees
	local notice = part(
		m,
		"Notice",
		Vector3.new(1.5, 1.9, 0.05),
		cf * CFrame.new(0, 2.2, -0.44) * CFrame.Angles(0, 0, math.rad(4)), -- below the TOWN arrow
		C(222, 204, 160),
		Enum.Material.SmoothPlastic,
		NC
	)
	label(notice, text.Notice, C(80, 40, 26), { Enum.NormalId.Front })
	-- a lantern on an iron arm (lit at night)
	local armA = cf * CFrame.new(0, 10.4, 0)
	local armB = cf * CFrame.new(0, 10.4, -2.4)
	beam(m, "LanternArm", armA.Position, armB.Position, Vector2.new(0.2, 0.2), Pal.Iron, Enum.Material.Metal, NC)
	part(m, "LanternCap", Vector3.new(0.9, 0.3, 0.9), armB * CFrame.new(0, -0.6, 0), Pal.Iron, Enum.Material.Metal, NC)
	local glow = part(
		m,
		"Glow",
		Vector3.new(0.7, 0.9, 0.7),
		armB * CFrame.new(0, -1.25, 0),
		C(150, 120, 80),
		Enum.Material.SmoothPlastic,
		NC
	)
	TownProps.nightGlow(glow, Pal.WindowNight)
	TownProps.addLight(glow, TownConfig.Lamp.Range, TownConfig.Lamp.Brightness, TownConfig.Lamp.Color, true)
end

-- ── the Travelers' Rest ────────────────────────────────────────────────

function WorldRoadsProps.Rest(parent: Instance, cf: CFrame, rng: Random)
	local m = model(parent, "TravelersRest")
	-- fire ring
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		part(
			m,
			"RingStone",
			Vector3.new(0.9, 0.6, 0.7),
			cf * CFrame.new(math.cos(a) * 1.8, 0.3, math.sin(a) * 1.8) * CFrame.Angles(0, -a, rng:NextNumber(-0.2, 0.2)),
			if i % 2 == 0 then STONE else STONE_DARK,
			Enum.Material.Slate,
			NC
		)
	end
	for i = 0, 2 do
		local a = i / 3 * math.pi
		cylinder(
			m,
			"FireLog",
			2.6,
			0.45,
			cf * CFrame.new(0, 0.35, 0) * CFrame.Angles(0, a, 0) * CFrame.Angles(0, 0, math.rad(90)),
			CHAR_LIGHT,
			Enum.Material.Wood,
			NC
		)
	end
	local coals =
		part(m, "Coals", Vector3.new(1.8, 0.25, 1.8), cf * CFrame.new(0, 0.2, 0), EMBER, Enum.Material.Neon, NC)
	local fire = Instance.new("Fire")
	fire.Size = 4
	fire.Heat = 7
	fire.Color = C(255, 150, 60)
	fire.SecondaryColor = C(255, 70, 20)
	fire.Parent = coals
	TownProps.smoke(coals)
	TownProps.addLight(coals, 22, 2.2, C(255, 150, 70), true)
	-- tripod and pot over the fire
	local top = cf * CFrame.new(0, 3.6, 0)
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2
		local foot = cf * CFrame.new(math.cos(a) * 1.9, 0.1, math.sin(a) * 1.9)
		beam(m, "Tripod", foot.Position, top.Position, Vector2.new(0.2, 0.2), WOOD_DARK, Enum.Material.Wood, NC)
	end
	cylinder(m, "Pot", 0.9, 1.1, top * CFrame.new(0, -1.9, 0), C(52, 50, 54), Enum.Material.Metal, NC)
	-- two log benches
	for k = -1, 1, 2 do
		local seat = cf * CFrame.new(k * 3.8, 0.5, 0.6) * CFrame.Angles(0, math.rad(90 + k * 10), 0)
		cylinder(m, "Bench", 4, 1, seat * CFrame.Angles(0, 0, math.rad(-90)), WOOD, Enum.Material.Wood, DECOR)
	end
	-- a lean-to behind the fire (away from the road)
	local tent = cf * CFrame.new(0, 0, 5.5)
	for k = -1, 1, 2 do
		part(
			m,
			"Canvas",
			Vector3.new(0.12, 4.4, 4.6),
			tent * CFrame.new(k * 1.5, 1.6, 0) * CFrame.Angles(0, 0, k * math.rad(38)),
			if k < 0 then CANVAS else C(196, 176, 140),
			Enum.Material.Fabric,
			DECOR
		)
		part(
			m,
			"TentPole",
			Vector3.new(0.2, 3.6, 0.2),
			tent * CFrame.new(0, 1.8, k * 2.2),
			WOOD_DARK,
			Enum.Material.Wood,
			NC
		)
	end
	part(m, "Ridge", Vector3.new(0.2, 0.2, 4.8), tent * CFrame.new(0, 3.4, 0), WOOD_DARK, Enum.Material.Wood, NC)
	cylinder(
		m,
		"Bedroll",
		2.6,
		0.8,
		tent * CFrame.new(0.2, 0.45, 0.4) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(90)),
		C(120, 46, 40),
		Enum.Material.Fabric,
		NC
	)
	TownProps.crate(m, cf * CFrame.new(-3.2, 0, 4.2) * CFrame.Angles(0, 0.4, 0), 1.4)
	part(
		m,
		"Sack",
		Vector3.new(1.1, 1.3, 0.9),
		cf * CFrame.new(-2.1, 0.65, 4.8) * CFrame.Angles(0.1, 0.6, 0.1),
		C(170, 146, 104),
		Enum.Material.Fabric,
		NC
	)
	-- a little sign on a stake toward the road
	local stake = cf * CFrame.new(3.2, 0, -3.6)
	part(m, "Stake", Vector3.new(0.3, 2.6, 0.3), stake * CFrame.new(0, 1.3, 0), WOOD_DARK, Enum.Material.Wood, NC)
	local sign = part(
		m,
		"RestSign",
		Vector3.new(3.4, 1.1, 0.2),
		stake * CFrame.new(0, 2.4, -0.2) * CFrame.Angles(0, 0, math.rad(-5)),
		WOOD,
		Enum.Material.Wood,
		NC
	)
	label(sign, Cfg.Text.Rest, Pal.Gold, { Enum.NormalId.Front, Enum.NormalId.Back })
end

-- ── the merchant's cart (the beasts got to it) ─────────────────────────

function WorldRoadsProps.Cart(parent: Instance, cf: CFrame, rng: Random)
	local m = model(parent, "BrokenCart")
	-- the cart lies tipped onto its side in the ditch, front toward the road
	local bed = cf * CFrame.new(0, 1.75, 1.2) * CFrame.Angles(math.rad(-68), 0, 0)
	part(m, "CartBed", Vector3.new(6, 0.4, 3.2), bed, WOOD, Enum.Material.WoodPlanks)
	for k = -1, 1, 2 do
		part(
			m,
			"CartSide",
			Vector3.new(6, 1.2, 0.25),
			bed * CFrame.new(0, 0.7, k * 1.5),
			WOOD_DARK,
			Enum.Material.WoodPlanks,
			DECOR
		)
	end
	part(
		m,
		"CartEnd",
		Vector3.new(0.25, 1.2, 3.2),
		bed * CFrame.new(2.9, 0.7, 0),
		WOOD_DARK,
		Enum.Material.WoodPlanks,
		NC
	)
	-- claw marks raked across the side the road sees
	for i = -1, 1 do
		part(
			m,
			"Claw",
			Vector3.new(2.4, 0.12, 0.05),
			bed * CFrame.new(i * 0.45 - 0.6, 0.75, -1.65) * CFrame.Angles(0, 0, math.rad(-35)),
			C(30, 22, 18),
			Enum.Material.SmoothPlastic,
			NC
		)
	end
	-- one wheel still on (up in the air), one torn off and lying flat
	cylinder(
		m,
		"Wheel",
		0.35,
		2.8,
		bed * CFrame.new(-1.6, -0.5, -1.75) * CFrame.Angles(math.rad(90), 0, 0),
		WOOD_DARK,
		Enum.Material.Wood,
		NC
	)
	cylinder(m, "Wheel", 0.35, 2.8, cf * CFrame.new(-3.4, 0.25, -1.4), WOOD_DARK, Enum.Material.Wood, NC)
	cylinder(m, "Hub", 0.5, 0.7, cf * CFrame.new(-3.4, 0.45, -1.4), Pal.Iron, Enum.Material.Metal, NC)
	beam(
		m,
		"BrokenShaft",
		(cf * CFrame.new(3.2, 0.2, 0.2)).Position,
		(cf * CFrame.new(5.8, 0.15, -1.2)).Position,
		Vector2.new(0.3, 0.3),
		WOOD_DARK,
		Enum.Material.Wood,
		NC
	)
	-- the torn cover
	part(
		m,
		"Cover",
		Vector3.new(3.4, 0.08, 2.6),
		cf * CFrame.new(1.8, 0.4, -1.6) * CFrame.Angles(0.15, 0.4, 0.2),
		CANVAS,
		Enum.Material.Fabric,
		NC
	)
	-- spilled goods
	TownProps.crate(m, cf * CFrame.new(1.2, 0, -2.6) * CFrame.Angles(0, 0.5, 0), 1.3)
	TownProps.crate(m, cf * CFrame.new(-0.6, 0, -3.1) * CFrame.Angles(0, -0.3, 0), 1.0)
	part(
		m,
		"Plank",
		Vector3.new(1.4, 0.12, 0.35),
		cf * CFrame.new(0.2, 0.15, -4) * CFrame.Angles(0, 0.9, 0),
		WOOD,
		Enum.Material.Wood,
		NC
	)
	part(
		m,
		"Plank",
		Vector3.new(1.2, 0.12, 0.35),
		cf * CFrame.new(-1.6, 0.15, -3.8) * CFrame.Angles(0, -0.4, 0),
		WOOD,
		Enum.Material.Wood,
		NC
	)
	cylinder(
		m,
		"Barrel",
		1.8,
		1.4,
		cf * CFrame.new(2.6, 0.7, -3.4) * CFrame.Angles(0, math.rad(70), math.rad(90)),
		Pal.Wood,
		Enum.Material.Wood,
		NC
	)
	part(
		m,
		"Sack",
		Vector3.new(1.2, 0.9, 1),
		cf * CFrame.new(-2.4, 0.45, -3.2) * CFrame.Angles(0, 0.8, 0.2),
		C(170, 146, 104),
		Enum.Material.Fabric,
		NC
	)
	for _ = 1, 6 do
		part(
			m,
			"Apple",
			Vector3.new(0.4, 0.4, 0.4),
			cf * CFrame.new(rng:NextNumber(-1.5, 3), 0.3, rng:NextNumber(-5.2, -3.2)),
			C(196, 40, 34),
			Enum.Material.SmoothPlastic,
			{ decor = true, collide = false, shape = Enum.PartType.Ball }
		)
	end
end

-- ── the burnt watchpost at the edge of the wastes ──────────────────────

function WorldRoadsProps.Watchpost(parent: Instance, cf: CFrame, rng: Random)
	local m = model(parent, "BurntWatchpost")
	local post = cf * CFrame.new(0, 0, 3)
	-- two corner posts still stand, two snapped short
	local heights = { 10, 9.2, 3.4, 2.2 }
	local corners = { Vector2.new(-2, -2), Vector2.new(2, -2), Vector2.new(2, 2), Vector2.new(-2, 2) }
	for i, c in corners do
		local h = heights[i]
		part(
			m,
			"Post",
			Vector3.new(0.7, h, 0.7),
			post * CFrame.new(c.X, h / 2, c.Y) * CFrame.Angles(0, 0, rng:NextNumber(-0.04, 0.04)),
			CHAR,
			Enum.Material.Wood
		)
		part(
			m,
			"Snap",
			Vector3.new(0.6, 0.8, 0.7),
			post * CFrame.new(c.X, h + 0.35, c.Y),
			CHAR_LIGHT,
			Enum.Material.Wood,
			WEDGE_NC
		)
	end
	-- the platform hangs off the two tall posts, slumped to the ground on the broken side
	part(
		m,
		"Platform",
		Vector3.new(4.8, 0.35, 5),
		post * CFrame.new(0, 4.6, 0.6) * CFrame.Angles(math.rad(42), 0, 0),
		CHAR_LIGHT,
		Enum.Material.WoodPlanks
	)
	part(m, "Rail", Vector3.new(4.8, 0.3, 0.3), post * CFrame.new(0, 8.3, -2), CHAR, Enum.Material.Wood, NC)
	-- a fallen ladder
	local la = (post * CFrame.new(3.6, 0.15, -3.4)).Position
	local lb = (post * CFrame.new(5.2, 0.15, 2.6)).Position
	for k = -1, 1, 2 do
		beam(
			m,
			"Ladder",
			la + Vector3.new(k * 0.5, 0, 0),
			lb + Vector3.new(k * 0.5, 0, 0),
			Vector2.new(0.2, 0.2),
			CHAR_LIGHT,
			Enum.Material.Wood,
			NC
		)
	end
	-- a scorched banner, torn
	part(
		m,
		"Banner",
		Vector3.new(1.6, 2.6, 0.08),
		post * CFrame.new(-2, 7.6, -2.4) * CFrame.Angles(0, 0, 0.08),
		C(92, 30, 26),
		Enum.Material.Fabric,
		NC
	)
	part(
		m,
		"BannerTear",
		Vector3.new(0.8, 1, 0.08),
		post * CFrame.new(-2.3, 5.9, -2.4) * CFrame.Angles(0, 0, 0.35),
		C(70, 24, 22),
		Enum.Material.Fabric,
		WEDGE_NC
	)
	-- embers still glowing in the wreck, and a wisp of smoke
	for _ = 1, 4 do
		part(
			m,
			"Ember",
			Vector3.new(0.5, 0.2, 0.4),
			post
				* CFrame.new(rng:NextNumber(-2, 2), 0.2, rng:NextNumber(-1, 3))
				* CFrame.Angles(0, rng:NextNumber(0, 3), 0),
			EMBER,
			Enum.Material.Neon,
			NC
		)
	end
	local smokeAt = part(
		m,
		"SmokeSource",
		Vector3.new(0.5, 0.2, 0.5),
		post * CFrame.new(0.6, 0.3, 1.6),
		CHAR,
		Enum.Material.Wood,
		NC
	)
	TownProps.smoke(smokeAt)
	-- the warning, nailed to a post by the road
	local stake = cf * CFrame.new(-3.4, 0, -2.4)
	part(m, "Stake", Vector3.new(0.35, 3.6, 0.35), stake * CFrame.new(0, 1.8, 0), CHAR, Enum.Material.Wood, NC)
	local sign = part(
		m,
		"Warning",
		Vector3.new(3.6, 1.8, 0.2),
		stake * CFrame.new(0, 3.1, -0.25) * CFrame.Angles(0, 0, math.rad(6)),
		C(96, 72, 52),
		Enum.Material.WoodPlanks,
		NC
	)
	label(sign, Cfg.Text.Watchpost, C(220, 70, 40), { Enum.NormalId.Front, Enum.NormalId.Back })
end

-- ── the broken Warden arch on the old road ─────────────────────────────

function WorldRoadsProps.Arch(parent: Instance, cf: CFrame, rng: Random)
	local m = model(parent, "WardenArch")
	local span = 6.8 -- pillar centres from the road's middle (old road half width 4)
	local drum = 2.4
	-- left pillar whole (3 drums), right pillar broken after 2
	for k = -1, 1, 2 do
		local drums = if k < 0 then 4 else 2
		for i = 1, drums do
			local g = rng:NextInteger(120, 138)
			part(
				m,
				"Pillar",
				Vector3.new(2.8, drum, 2.8),
				cf
					* CFrame.new(k * span + rng:NextNumber(-0.08, 0.08), (i - 0.5) * drum, 0)
					* CFrame.Angles(0, rng:NextNumber(-0.06, 0.06), 0),
				Color3.fromRGB(g, g - 2, g - 10),
				Enum.Material.Slate
			)
		end
		part(
			m,
			"Plinth",
			Vector3.new(3.4, 0.6, 3.4),
			cf * CFrame.new(k * span, 0.3, 0),
			STONE_DARK,
			Enum.Material.Slate,
			NC
		)
	end
	-- the arch springs from the whole pillar: 3 of 6 stones still in place
	local center = cf * CFrame.new(0, 4 * drum, 0)
	for i = 0, 3 do
		local a = math.rad(180 - (i + 0.5) * 30)
		local p = center * CFrame.new(math.cos(a) * span, math.sin(a) * span, 0)
		part(
			m,
			"Voussoir",
			Vector3.new(2.8, 3.2, 2.6),
			p * CFrame.Angles(0, 0, a - math.rad(90)),
			STONE,
			Enum.Material.Slate
		)
	end
	-- the fallen stones, and the keystone with the Warden rune lying by the road
	for i = 1, 3 do
		part(
			m,
			"Fallen",
			Vector3.new(2.2, 2, 2.4),
			cf
				* CFrame.new(span + 1.8 + i * 0.6, 0.9, -2 + i * 1.7)
				* CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 3), rng:NextNumber(-0.4, 0.4)),
			STONE_DARK,
			Enum.Material.Slate,
			DECOR
		)
	end
	local key = cf * CFrame.new(span + 2.4, 0.7, -4.6) * CFrame.Angles(math.rad(-70), 0.4, 0)
	part(m, "Keystone", Vector3.new(1.8, 2.4, 1.2), key, STONE, Enum.Material.Slate, DECOR)
	local rune = part(
		m,
		"Rune",
		Vector3.new(0.25, 1.4, 0.06),
		key * CFrame.new(0, 0, -0.62),
		Cfg.Milestone.RuneDay,
		Enum.Material.SmoothPlastic,
		NC
	)
	TownProps.nightGlow(rune, Cfg.Milestone.RuneNight)
	local ring = part(
		m,
		"Rune",
		Vector3.new(1.1, 0.2, 0.06),
		key * CFrame.new(0, 0.2, -0.62),
		Cfg.Milestone.RuneDay,
		Enum.Material.SmoothPlastic,
		NC
	)
	TownProps.nightGlow(ring, Cfg.Milestone.RuneNight)
	-- ivy down the whole pillar
	for i = 1, 4 do
		part(
			m,
			"Ivy",
			Vector3.new(1.4, 1.8, 0.1),
			cf
				* CFrame.new(-span + rng:NextNumber(-0.4, 0.4), i * 2.2, -1.46)
				* CFrame.Angles(0, 0, rng:NextNumber(-0.4, 0.4)),
			if i % 2 == 0 then MOSS else C(70, 108, 46),
			Enum.Material.Grass,
			NC
		)
	end
end

-- ── the frozen stream and its plank bridge ─────────────────────────────

-- Points along the stream's middle, across the trail (local X), wandering a little.
function WorldRoadsProps.streamPath(cf: CFrame): { Vector3 }
	local out = {}
	for x = -46, 56, 6 do
		local z = math.sin(x / 13) * 3.2 + math.sin(x / 5.3) * 0.8
		local p = cf * CFrame.new(x, 0, z)
		table.insert(out, Vector3.new(p.X, 0, p.Z))
	end
	return out
end

function WorldRoadsProps.FrozenStream(parent: Instance, cf: CFrame, rng: Random)
	local m = model(parent, "FrozenStream")
	local path = WorldRoadsProps.streamPath(cf)
	for i = 1, #path - 1 do
		local a, b = path[i], path[i + 1]
		local mid = (a + b) / 2
		local look = CFrame.lookAt(Vector3.new(mid.X, 0.12, mid.Z), Vector3.new(b.X, 0.12, b.Z))
		local len = (b - a).Magnitude + 0.8
		part(
			m,
			"Ice",
			Vector3.new(5, 0.06, len),
			look,
			if i % 2 == 0 then ICE else C(150, 196, 228),
			Enum.Material.Ice,
			NC
		)
		-- the icy middle, a darker vein
		part(
			m,
			"IceVein",
			Vector3.new(1.4, 0.04, len),
			look * CFrame.new(rng:NextNumber(-0.6, 0.6), 0.03, 0),
			C(120, 170, 210),
			Enum.Material.Glass,
			NC
		)
		-- snow banks heaped along both sides
		if i % 2 == 1 then
			for k = -1, 1, 2 do
				part(
					m,
					"Bank",
					Vector3.new(1.4, rng:NextNumber(0.5, 0.9), len * 2 - 0.4),
					look * CFrame.new(k * 3.1, 0.2, len / 2) * CFrame.Angles(0, 0, k * 0.25),
					SNOW,
					Enum.Material.Snow,
					NC
				)
			end
		end
	end
	-- the bridge: a plank deck a stud up with ramps, rails with snow on them, icicles below
	local deckY = 1.0
	local deckLen = 7
	local width = 6.4
	local planks = 7
	for i = 0, planks - 1 do
		local z = -deckLen / 2 + (i + 0.5) * deckLen / planks
		part(
			m,
			"Plank",
			Vector3.new(width, 0.35, deckLen / planks - 0.08),
			cf * CFrame.new(0, deckY - 0.175, z) * CFrame.Angles(0, rng:NextNumber(-0.02, 0.02), 0),
			if i % 2 == 0 then WOOD else C(104, 76, 52),
			Enum.Material.WoodPlanks
		)
	end
	for k = -1, 1, 2 do
		-- ramps down to the trail at both ends (no jumping in this game)
		part(
			m,
			"Ramp",
			Vector3.new(width, deckY, 4),
			cf * CFrame.new(0, deckY / 2, k * (deckLen / 2 + 2)) * CFrame.Angles(0, if k < 0 then 0 else math.pi, 0),
			WOOD,
			Enum.Material.WoodPlanks,
			{ wedge = true }
		)
		-- rails
		local x = k * (width / 2 - 0.2)
		for _, z in { -deckLen / 2, 0, deckLen / 2 } do
			part(
				m,
				"RailPost",
				Vector3.new(0.35, 2.4, 0.35),
				cf * CFrame.new(x, deckY + 1.2, z),
				WOOD_DARK,
				Enum.Material.Wood,
				NC
			)
		end
		part(
			m,
			"Rail",
			Vector3.new(0.3, 0.3, deckLen + 0.4),
			cf * CFrame.new(x, deckY + 2.2, 0),
			WOOD_DARK,
			Enum.Material.Wood,
			NC
		)
		part(
			m,
			"RailSnow",
			Vector3.new(0.4, 0.18, deckLen),
			cf * CFrame.new(x, deckY + 2.42, 0),
			SNOW,
			Enum.Material.Snow,
			NC
		)
		-- icicles under the deck edge
		for j = -1, 1 do
			part(
				m,
				"Icicle",
				Vector3.new(0.3, 0.8, 0.3),
				cf * CFrame.new(k * (width / 2 - 0.1), deckY - 0.75, j * 2.2) * CFrame.Angles(math.pi, 0, 0),
				ICE,
				Enum.Material.Ice,
				WEDGE_NC
			)
		end
	end
	part(
		m,
		"DeckSnow",
		Vector3.new(1.8, 0.12, 2.4),
		cf * CFrame.new(-1.8, deckY + 0.05, 1.2),
		SNOW,
		Enum.Material.Snow,
		NC
	)
end

return WorldRoadsProps
