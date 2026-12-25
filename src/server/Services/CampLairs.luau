--!strict
-- Camp lairs (Yuno 2, Nir 1.12): dresses every WildService camp model (workspace.WildLands.<CampId>)
-- so it reads as a real monster lair with a story, plus a raised leader's dais. Look only: nothing
-- here spawns, moves or hurts a creature (packs and leaders: WildPackService, Lucky 2).
-- Numbers, themes and stories: CampLairConfig. Runs once after WildService.start().
--   * low-poly parts, no shadows on small pieces, no PointLights (torches glow at night through the
--     client's TownNightGlow tag), at most one small ParticleEmitter per zone camp
--   * nothing collidable inside CampLairConfig.FightRing; low clutter where the idle pack roams
--     (6..16 studs) is non-collidable; only tents, torch posts, the dais and a few big pieces are
--     solid there, with open ground around each, so creatures and players never get trapped
--   * leader's spot contract (Lucky 2): camp Model attribute LeaderSpot (Vector3, top of the dais) and
--     a dais Part tagged "CampLeaderSpot" (attribute CampId). WildPackService sets LeaderRarity on it
--     at each wake; the glow ring takes that tier's colour (RarityConfig if present, else our table).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CampLairConfig = require(ReplicatedStorage.Shared.Config.CampLairConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local TownProps = require(script.Parent.TownProps)

local Cfg = CampLairConfig
local P = Cfg.Palette
-- Roblox forces a Ball part to a uniform size, so an egg / skull / snow drift would turn into a big
-- sphere: a non-uniform "Ball" is built as a block with a sphere SpecialMesh (an ellipsoid) instead.
local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	o: TownProps.PartOpts?
): BasePart
	if o and o.shape == Enum.PartType.Ball and (size.X ~= size.Y or size.Y ~= size.Z) then
		local flat = table.clone(o)
		flat.shape = nil
		local p = TownProps.part(parent, name, size, cframe, color, material, flat)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		return p
	end
	return TownProps.part(parent, name, size, cframe, color, material, o)
end
local cylinder = TownProps.cylinder
local nightGlow = TownProps.nightGlow

-- decor = no shadow, touch or query; LOW = also walk-through (inside the roam ring)
local SOLID: TownProps.PartOpts = { decor = true }
local LOW: TownProps.PartOpts = { decor = true, collide = false }

local M = Enum.Material

local CampLairs = {}

local function C3(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- ── helpers ────────────────────────────────────────────────────────────

type Ctx = {
	m: Model, -- the lair model (child of the camp model)
	g: Vector3, -- camp centre (ground)
	rng: Random,
	def: WildConfig.Camp,
	lair: CampLairConfig.Lair,
}

-- a ground point at angle (degrees) and radius around the camp centre
local function rawAt(ctx: Ctx, yaw: number, r: number, y: number?): Vector3
	local a = math.rad(yaw)
	return ctx.g + Vector3.new(math.cos(a) * r, y or 0, math.sin(a) * r)
end

-- Story pieces keep out of the two tents (yaw TentYaws, r 9..17): a spot inside one slides sideways
-- past the tent's edge, so no prop pokes through a tent roof (review 1.12).
local TENT_YAWS = { 35, 160 }
local TENT_R = 12.5
local function at(ctx: Ctx, yaw: number, r: number, y: number?): Vector3
	if r > TENT_R - 4 and r < TENT_R + 4.5 then
		for _, ty in TENT_YAWS do
			local d = ((yaw - ty + 180) % 360) - 180
			if math.abs(d) < 24 then
				yaw = ty + (if d >= 0 then 26 else -26)
			end
		end
	end
	return rawAt(ctx, yaw, r, y)
end

-- a frame standing at p, facing the camp centre
local function facing(ctx: Ctx, p: Vector3): CFrame
	local look = Vector3.new(ctx.g.X, p.Y, ctx.g.Z)
	if (look - p).Magnitude < 0.01 then
		return CFrame.new(p)
	end
	return CFrame.lookAt(p, look)
end

local function opts(ctx: Ctx, p: Vector3, tall: boolean?): TownProps.PartOpts
	-- collidable only out past the roam ring, or when tall enough to read as a wall
	local r = (Vector3.new(p.X, 0, p.Z) - Vector3.new(ctx.g.X, 0, ctx.g.Z)).Magnitude
	if r >= 17 or (tall and r >= Cfg.FightRing) then
		return SOLID
	end
	return LOW
end

-- A boulder of four overlapping chunks turned on all axes (one big core, three smaller pushed into
-- it), in slightly different greys: the corners poke out at different angles, so it reads as a
-- faceted low-poly rock and not a tilted box (Noelle 4 sweep, 1.12). Only the core collides.
local function rock(ctx: Ctx, p: Vector3, s: number, color: Color3?, material: Enum.Material?)
	local c = color or P.Stone
	local mat = material or M.Slate
	local function turn(k: number): CFrame
		return CFrame.Angles(ctx.rng:NextNumber(-k, k), ctx.rng:NextNumber(0, math.pi * 2), ctx.rng:NextNumber(-k, k))
	end
	part(
		ctx.m,
		"Rock",
		Vector3.new(s * 1.1, s * 0.75, s * 0.9),
		CFrame.new(p + Vector3.new(0, s * 0.28, 0)) * turn(0.35),
		c,
		mat,
		opts(ctx, p, s * 0.75 > 3)
	)
	local yaw = ctx.rng:NextNumber(0, math.pi * 2)
	for i, k in { 0.8, 0.65, 0.5 } do
		local a = yaw + i * 2.1
		local off = Vector3.new(math.cos(a) * s * 0.3, s * (0.15 + (i % 2) * 0.2), math.sin(a) * s * 0.3)
		part(
			ctx.m,
			"RockChunk",
			Vector3.new(s * k, s * k * 0.8, s * k * 0.85),
			CFrame.new(p + off + Vector3.new(0, s * k * 0.2, 0)) * turn(0.7),
			c:Lerp(if i % 2 == 1 then Color3.new(1, 1, 1) else Color3.new(0, 0, 0), 0.05 + i * 0.03),
			mat,
			LOW
		)
	end
end

local function bone(ctx: Ctx, p: Vector3, len: number, color: Color3?)
	local cf = CFrame.new(p + Vector3.new(0, 0.18, 0))
		* CFrame.Angles(0, ctx.rng:NextNumber(0, math.pi * 2), ctx.rng:NextNumber(-0.15, 0.15))
	local c = color or P.Bone
	part(ctx.m, "Bone", Vector3.new(0.28, 0.28, len), cf, c, M.SmoothPlastic, LOW)
	-- knobbed ends
	for _, x in { 0 } do
		part(ctx.m, "BoneEnd", Vector3.new(0.44, 0.44, 0.44), cf * CFrame.new(x, 0, len / 2), c, M.SmoothPlastic, {
			decor = true,
			collide = false,
			shape = Enum.PartType.Ball,
		})
	end
	for _, x in { 0 } do
		part(ctx.m, "BoneEnd", Vector3.new(0.44, 0.44, 0.44), cf * CFrame.new(x, 0, -len / 2), c, M.SmoothPlastic, {
			decor = true,
			collide = false,
			shape = Enum.PartType.Ball,
		})
	end
end

local function skull(ctx: Ctx, cf: CFrame, s: number, color: Color3?): BasePart
	local c = color or P.Bone
	local head = part(
		ctx.m,
		"Skull",
		Vector3.new(s, s * 0.9, s * 1.1),
		cf,
		c,
		M.SmoothPlastic,
		{ decor = true, collide = false, shape = Enum.PartType.Ball }
	)
	part(
		ctx.m,
		"Jaw",
		Vector3.new(s * 0.7, s * 0.3, s * 0.6),
		cf * CFrame.new(0, -s * 0.42, -s * 0.25),
		c,
		M.SmoothPlastic,
		LOW
	)
	-- two dark eye holes facing -Z of the frame
	for _, x in { -0.22, 0.22 } do
		part(
			ctx.m,
			"Eye",
			Vector3.new(s * 0.22, s * 0.22, s * 0.1),
			cf * CFrame.new(x * s, s * 0.05, -s * 0.52),
			Color3.fromRGB(30, 24, 20),
			M.SmoothPlastic,
			LOW
		)
	end
	return head
end

-- a ribcage lying on its side: spine + curved ribs (two angled sticks each)
local function ribcage(ctx: Ctx, p: Vector3, yaw: number, s: number, color: Color3?)
	local c = color or P.BoneOld
	local base = CFrame.new(p) * CFrame.Angles(0, math.rad(yaw), 0)
	part(
		ctx.m,
		"Spine",
		Vector3.new(0.4 * s, 0.4 * s, 5 * s),
		base * CFrame.new(0, 0.2 * s, 0),
		c,
		M.SmoothPlastic,
		LOW
	)
	for i = -2, 2 do
		local z = i * 0.95 * s
		local h = (2.4 - math.abs(i) * 0.35) * s
		for _, side in { -1, 1 } do
			local rib = base * CFrame.new(side * 0.55 * s, 0.2 * s, z) * CFrame.Angles(0, 0, side * math.rad(-28))
			part(
				ctx.m,
				"Rib",
				Vector3.new(0.22 * s, h, 0.22 * s),
				rib * CFrame.new(0, h / 2, 0),
				c,
				M.SmoothPlastic,
				LOW
			)
		end
	end
end

local function bonePile(ctx: Ctx, p: Vector3, n: number)
	for _ = 1, n do
		local o = Vector3.new(ctx.rng:NextNumber(-1.6, 1.6), 0, ctx.rng:NextNumber(-1.6, 1.6))
		bone(ctx, p + o, ctx.rng:NextNumber(1.2, 2.2), if ctx.rng:NextNumber() < 0.5 then P.Bone else P.BoneOld)
	end
	skull(ctx, facing(ctx, p + Vector3.new(0, 0.55, 0)) * CFrame.Angles(math.rad(-15), 0, math.rad(12)), 1.1)
end

-- a totem pole: stacked blocks, a crossbar with hides in the camp colour, a skull on top
local function totem(ctx: Ctx, p: Vector3, height: number, color: Color3, topper: Color3?)
	local o = opts(ctx, p, true)
	local cf = facing(ctx, p)
	cylinder(ctx.m, "TotemPole", height, 0.8, cf * CFrame.new(0, height / 2, 0), P.WoodDark, M.Wood, o)
	-- carved bands
	for i = 1, 3 do
		cylinder(ctx.m, "Band", 0.35, 1.05, cf * CFrame.new(0, height * i / 4, 0), P.Wood, M.Wood, LOW)
	end
	part(ctx.m, "Crossbar", Vector3.new(3.4, 0.35, 0.35), cf * CFrame.new(0, height * 0.82, 0), P.WoodDark, M.Wood, LOW)
	for _, x in { -1.2, 1.2 } do
		part(
			ctx.m,
			"Hide",
			Vector3.new(0.9, 1.6, 0.08),
			cf * CFrame.new(x, height * 0.82 - 0.95, -0.25) * CFrame.Angles(math.rad(6), 0, 0),
			color,
			M.Fabric,
			LOW
		)
	end
	skull(ctx, cf * CFrame.new(0, height + 0.5, 0), 1.2, topper)
	-- horns on the skull
	for _, x in { -1, 1 } do
		part(
			ctx.m,
			"Horn",
			Vector3.new(0.25, 1.3, 0.25),
			cf * CFrame.new(x * 0.6, height + 1.1, 0) * CFrame.Angles(0, 0, x * math.rad(-35)),
			P.BoneOld,
			M.SmoothPlastic,
			LOW
		)
	end
end

-- a torch on a post; the head glows at night (no light: phones)
local function torch(ctx: Ctx, p: Vector3, night: Color3?)
	local cf = CFrame.new(p)
	cylinder(ctx.m, "TorchPost", 4, 0.4, cf * CFrame.new(0, 2, 0), P.WoodDark, M.Wood, opts(ctx, p, true))
	cylinder(ctx.m, "TorchWrap", 0.5, 0.6, cf * CFrame.new(0, 3.9, 0), P.Leather, M.Fabric, LOW)
	-- Bug hunt 6.12: a box head turned into a flat bright-yellow square at night. A tall egg (sphere
	-- mesh) reads as a flame; deeper orange so Neon does not wash it out to yellow.
	local head = part(
		ctx.m,
		"TorchHead",
		Vector3.new(0.55, 0.95, 0.55),
		cf * CFrame.new(0, 4.55, 0),
		C3(90, 60, 40),
		M.Slate,
		{ decor = true, collide = false, shape = Enum.PartType.Ball }
	)
	nightGlow(head, night or Cfg.TorchNight)
end

-- a nest: a ring of angled sticks, straw floor, eggs
local function nest(ctx: Ctx, p: Vector3, r: number, eggColor: Color3, eggs: number, glow: boolean?)
	cylinder(ctx.m, "NestFloor", 0.3, r * 2, CFrame.new(p + Vector3.new(0, 0.15, 0)), P.Straw, M.Grass, LOW)
	local sticks = 10
	for i = 1, sticks do
		local a = (i / sticks) * math.pi * 2
		local sp = p + Vector3.new(math.cos(a) * r, 0.45, math.sin(a) * r)
		part(
			ctx.m,
			"Stick",
			Vector3.new(0.3, 0.3, r * 1.2),
			CFrame.lookAt(sp, p + Vector3.new(0, 0.45, 0))
				* CFrame.Angles(0, math.rad(90), math.rad(ctx.rng:NextNumber(-25, 25))),
			if i % 2 == 0 then P.Wood else P.WoodDark,
			M.Wood,
			LOW
		)
	end
	for i = 1, eggs do
		local a = (i / eggs) * math.pi * 2 + 0.4
		local ep = p + Vector3.new(math.cos(a) * r * 0.4, 0.75, math.sin(a) * r * 0.4)
		local egg = part(
			ctx.m,
			"Egg",
			Vector3.new(0.9, 1.2, 0.9),
			CFrame.new(ep) * CFrame.Angles(ctx.rng:NextNumber(-0.3, 0.3), 0, ctx.rng:NextNumber(-0.3, 0.3)),
			eggColor,
			if glow then M.Neon else M.SmoothPlastic,
			{ decor = true, collide = false, shape = Enum.PartType.Ball }
		)
		if glow then
			egg.Transparency = 0.15
		end
	end
end

-- the hoard beside the leader: coin heap, a chest with an open lid, a dropped sword
local function loot(ctx: Ctx, p: Vector3)
	local cf = facing(ctx, p)
	for i = 1, 9 do
		local o = Vector3.new(ctx.rng:NextNumber(-1.4, 1.4), 0, ctx.rng:NextNumber(-1.4, 1.4))
		cylinder(
			ctx.m,
			"Coins",
			0.25 + (i % 3) * 0.2,
			ctx.rng:NextNumber(0.8, 1.5),
			CFrame.new(p + o + Vector3.new(0, 0.15, 0))
				* CFrame.Angles(ctx.rng:NextNumber(-0.2, 0.2), 0, ctx.rng:NextNumber(-0.2, 0.2)),
			P.Gold,
			M.Metal,
			LOW
		)
	end
	part(ctx.m, "CoinHeap", Vector3.new(2, 0.9, 2), CFrame.new(p + Vector3.new(0, 0.3, 0)), P.Gold, M.Metal, {
		decor = true,
		collide = false,
		shape = Enum.PartType.Ball,
	})
	local chest = cf * CFrame.new(1.8, 0, 1)
	part(ctx.m, "Chest", Vector3.new(2, 1.2, 1.3), chest * CFrame.new(0, 0.6, 0), P.Wood, M.Wood, LOW)
	part(ctx.m, "ChestBand", Vector3.new(2.05, 0.2, 1.35), chest * CFrame.new(0, 0.9, 0), P.Iron, M.Metal, LOW)
	part(
		ctx.m,
		"ChestLid",
		Vector3.new(2, 0.25, 1.3),
		chest * CFrame.new(0, 1.55, 0.55) * CFrame.Angles(math.rad(-70), 0, 0),
		P.WoodDark,
		M.Wood,
		LOW
	)
	part(ctx.m, "ChestGold", Vector3.new(1.8, 0.2, 1.1), chest * CFrame.new(0, 1.2, 0), P.Gold, M.Metal, LOW)
	-- a fallen hero's sword stuck in the heap
	local sword = cf * CFrame.new(-1.5, 0, -0.6) * CFrame.Angles(math.rad(12), 0, math.rad(-10))
	part(ctx.m, "Blade", Vector3.new(0.18, 3, 0.5), sword * CFrame.new(0, 1.2, 0), C3(190, 196, 206), M.Metal, LOW)
	part(ctx.m, "Guard", Vector3.new(0.3, 0.25, 1.4), sword * CFrame.new(0, 2.8, 0), P.Iron, M.Metal, LOW)
	part(ctx.m, "Grip", Vector3.new(0.25, 0.9, 0.25), sword * CFrame.new(0, 3.35, 0), P.Leather, M.Fabric, LOW)
end

-- ── leader's dais ──────────────────────────────────────────────────────

local function rarityColor(tier: string): Color3?
	local mod = ReplicatedStorage.Shared.Config:FindFirstChild("RarityConfig")
	if mod and mod:IsA("ModuleScript") then
		local ok, cfg = pcall(require, mod)
		if ok and type(cfg) == "table" and type((cfg :: any).Tiers) == "table" then
			local t = (cfg :: any).Tiers[tier]
			if type(t) == "table" and typeof(t.Color) == "Color3" then
				return t.Color
			end
		end
	end
	return Cfg.RarityColors[tier]
end

local function dais(ctx: Ctx, campModel: Model)
	local theme = ctx.lair.Theme
	local stone = if theme == "Frost" then P.IceDeep elseif theme == "Lava" then P.Obsidian else P.StoneDark
	local cap = if theme == "Frost" then P.Snow elseif theme == "Lava" then P.Ash else P.Stone
	local mat = if theme == "Frost" then M.Glacier elseif theme == "Lava" then M.Basalt else M.Slate
	local p = at(ctx, ctx.lair.LeaderYaw, Cfg.LeaderRadius)
	local cf = facing(ctx, p)
	local h = Cfg.DaisHeight
	local d = Cfg.DaisDiameter
	-- two low steps (collidable: the leader stands on top)
	cylinder(ctx.m, "DaisBase", h * 0.5, d, cf * CFrame.new(0, h * 0.25, 0), stone, mat, SOLID)
	local top = cylinder(ctx.m, "DaisTop", h * 0.5, d * 0.72, cf * CFrame.new(0, h * 0.75, 0), cap, mat, SOLID)
	-- the glow ring around the top step: camp colour, a leader's tier colour while one is up
	local ring = cylinder(
		ctx.m,
		"LeaderRing",
		0.08,
		d * 0.8,
		cf * CFrame.new(0, h * 0.51, 0),
		ctx.def.Color,
		M.Neon,
		{ decor = true, collide = false, transparency = Cfg.RingTransparency }
	)
	top:SetAttribute("CampId", ctx.def.Id)
	CollectionService:AddTag(top, "CampLeaderSpot")
	top:GetAttributeChangedSignal("LeaderRarity"):Connect(function()
		local tier = top:GetAttribute("LeaderRarity")
		ring.Color = (if type(tier) == "string" then rarityColor(tier) else nil) or ctx.def.Color
	end)
	campModel:SetAttribute("LeaderSpot", p + Vector3.new(0, h, 0))

	-- the seat back: a standing slab behind the leader (away from the fire) with the camp's banner
	local back = cf * CFrame.new(0, 0, d * 0.45)
	-- the seat back is a fan of five pieces, tallest in the middle (no flat slab, Noelle 4 sweep):
	-- forest = lashed logs between two piled-stone pillars, frost = ice shards, lava = obsidian shards
	for i = -2, 2 do
		local hgt = 6.4 * (1 - math.abs(i) * 0.16)
		local tilt = math.rad(i * -9)
		local piece = back * CFrame.new(i * 0.82, 0, 0) * CFrame.Angles(math.rad(-6), 0, tilt)
		if theme == "Forest" then
			cylinder(
				ctx.m,
				if i == 0 then "ThroneBack" else "ThroneLog",
				hgt,
				0.8,
				piece * CFrame.new(0, hgt / 2, 0),
				if i % 2 == 0 then P.Wood else P.WoodDark,
				M.Wood,
				if i == 0 then SOLID else LOW
			)
			-- sharpened tip
			part(
				ctx.m,
				"LogTip",
				Vector3.new(0.55, 0.55, 0.55),
				piece * CFrame.new(0, hgt + 0.1, 0) * CFrame.Angles(0, math.rad(45), math.rad(45)),
				P.Wood,
				M.Wood,
				LOW
			)
		else
			local shard = part(
				ctx.m,
				if i == 0 then "ThroneBack" else "ThroneShard",
				Vector3.new(0.9, hgt, 0.7),
				piece * CFrame.new(0, hgt / 2, 0) * CFrame.Angles(0, math.rad(20 + i * 15), 0),
				if theme == "Frost" then (if i % 2 == 0 then P.IceDeep else P.Ice) else P.Obsidian,
				if theme == "Frost" then M.Glass else M.Basalt,
				if i == 0 then SOLID else LOW
			)
			if theme == "Frost" then
				shard.Transparency = 0.15
			end
			part(
				ctx.m,
				"ShardTip",
				Vector3.new(0.6, 0.9, 0.5),
				piece * CFrame.new(0, hgt + 0.2, 0) * CFrame.Angles(0, math.rad(45), math.rad(40)),
				if theme == "Frost" then P.Ice else P.Obsidian,
				M.Glass,
				LOW
			)
			if theme == "Lava" and i ~= 0 then
				part(
					ctx.m,
					"Seam",
					Vector3.new(0.08, hgt * 0.55, 0.2),
					piece * CFrame.new(0.42, hgt * 0.35, -0.2),
					P.Ember,
					M.Neon,
					LOW
				)
			end
		end
	end
	if theme == "Forest" then
		-- lashing rope and two piled-stone pillars
		part(
			ctx.m,
			"Lashing",
			Vector3.new(4.4, 0.25, 0.9),
			back * CFrame.new(0, 3.6, 0),
			C3(150, 130, 90),
			M.Fabric,
			LOW
		)
		for _, x in { -1, 1 } do
			for k = 0, 2 do
				local sz = 1.5 - k * 0.25
				part(
					ctx.m,
					"PillarStone",
					Vector3.new(sz, sz * 0.8, sz),
					back
						* CFrame.new(x * 2.6, 0.4 + k * 1.05, 0)
						* CFrame.Angles(0, math.rad(k * 37 + x * 20), math.rad(k * 5)),
					stone:Lerp(Color3.new(1, 1, 1), k * 0.06),
					mat,
					LOW
				)
			end
		end
	end
	part(
		ctx.m,
		"ThroneBanner",
		Vector3.new(2.6, 3.6, 0.12),
		back * CFrame.new(0, 3.2, -0.62),
		ctx.def.Color,
		M.Fabric,
		LOW
	)
	skull(ctx, back * CFrame.new(0, 5.6, -0.75), 1.3)
	-- tusks / horns flanking the seat
	for _, x in { -1, 1 } do
		part(
			ctx.m,
			"Tusk",
			Vector3.new(0.5, 4.5, 0.5),
			back * CFrame.new(x * 2.9, 2.6, -0.4) * CFrame.Angles(math.rad(-12), 0, x * math.rad(-14)),
			if theme == "Lava" then P.Obsidian else P.Bone,
			if theme == "Lava" then M.Glass else M.SmoothPlastic,
			LOW
		)
	end
	-- two torches (frost: pale-blue glow) at the front corners
	local night = if theme == "Frost" then Cfg.FrostNight else Cfg.TorchNight
	for _, x in { -1, 1 } do
		local tp = (cf * CFrame.new(x * (d * 0.55 + 0.6), 0, -1)).Position
		torch(ctx, Vector3.new(tp.X, ctx.g.Y, tp.Z), night)
	end
	if ctx.lair.Loot then
		local lp = at(ctx, ctx.lair.LeaderYaw + 32, Cfg.LeaderRadius + 1)
		loot(ctx, lp)
	end
end

-- ── stories ───────────────────────────────────────────────────────────

local Stories: { [string]: (ctx: Ctx) -> () } = {}

-- Biter Den: the pack's den is a hollow log, the bones of their meals are piled up, a straw nest
Stories.Den = function(ctx)
	local logAt = at(ctx, 100, 17)
	local cf = facing(ctx, logAt) * CFrame.Angles(0, math.rad(90), 0)
	-- the hollow log: a ring of planks round a dark inside
	cylinder(
		ctx.m,
		"LogDark",
		7.6,
		3.2,
		cf * CFrame.new(0, 2, 0) * CFrame.Angles(math.rad(90), 0, 0),
		C3(30, 24, 20),
		M.Wood,
		SOLID
	)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		part(
			ctx.m,
			"LogStave",
			Vector3.new(1.4, 0.5, 8),
			cf * CFrame.new(math.cos(a) * 1.9, 2 + math.sin(a) * 1.9, 0) * CFrame.Angles(0, 0, a + math.pi / 2),
			if i % 2 == 0 then P.Wood else P.WoodDark,
			M.Wood,
			SOLID
		)
	end
	-- moss on top
	part(ctx.m, "Moss", Vector3.new(2.4, 0.3, 6), cf * CFrame.new(0, 4.05, 0), P.Moss, M.Grass, LOW)
	bonePile(ctx, at(ctx, 200, 13.5), 7)
	bonePile(ctx, at(ctx, 60, 15), 5)
	ribcage(ctx, at(ctx, 250, 18), 30, 1)
	nest(ctx, at(ctx, 135, 14.5), 2.2, P.Straw, 0)
	-- claw-scratched stump
	local st = at(ctx, 340, 17)
	cylinder(ctx.m, "Stump", 2.2, 2.6, CFrame.new(st + Vector3.new(0, 1.1, 0)), P.Wood, M.Wood, SOLID)
	for i = -1, 1 do
		part(
			ctx.m,
			"Scratch",
			Vector3.new(0.15, 1.4, 0.08),
			facing(ctx, st) * CFrame.new(i * 0.35, 1.2, -1.3) * CFrame.Angles(0, 0, math.rad(20)),
			C3(196, 170, 130),
			M.Wood,
			LOW
		)
	end
	totem(ctx, at(ctx, 25, 18), 6, ctx.def.Color)
end

-- Spitter Bog: green pools, reeds, glowing spore mushrooms, a clutch of spitter eggs
Stories.Bog = function(ctx)
	for _, s in { { 80, 15, 7 }, { 200, 16, 6 }, { 15, 17, 5 } } do
		local p = at(ctx, s[1], s[2])
		cylinder(ctx.m, "BogPool", 0.12, s[3], CFrame.new(p + Vector3.new(0, 0.16, 0)), P.BogWater, M.Glass, {
			decor = true,
			collide = false,
			transparency = 0.15,
		})
		cylinder(ctx.m, "PoolRim", 0.1, s[3] + 1.2, CFrame.new(p + Vector3.new(0, 0.12, 0)), C3(60, 48, 34), M.Mud, LOW)
		for _ = 1, 6 do
			local a = ctx.rng:NextNumber(0, math.pi * 2)
			local rp = p + Vector3.new(math.cos(a) * s[3] * 0.55, 0, math.sin(a) * s[3] * 0.55)
			local hgt = ctx.rng:NextNumber(1.6, 3)
			part(
				ctx.m,
				"Reed",
				Vector3.new(0.15, hgt, 0.15),
				CFrame.new(rp + Vector3.new(0, hgt / 2, 0))
					* CFrame.Angles(ctx.rng:NextNumber(-0.2, 0.2), 0, ctx.rng:NextNumber(-0.2, 0.2)),
				C3(110, 130, 60),
				M.Grass,
				LOW
			)
		end
	end
	-- spore mushrooms: caps glow green at night
	for _, s in { { 120, 13 }, { 140, 18 }, { 250, 15 }, { 340, 14 }, { 55, 19 } } do
		local p = at(ctx, s[1], s[2])
		local hgt = ctx.rng:NextNumber(0.8, 1.6)
		cylinder(
			ctx.m,
			"Stalk",
			hgt,
			0.4,
			CFrame.new(p + Vector3.new(0, hgt / 2, 0)),
			C3(220, 214, 190),
			M.SmoothPlastic,
			LOW
		)
		local capPart = part(
			ctx.m,
			"Cap",
			Vector3.new(1.6, 0.7, 1.6),
			CFrame.new(p + Vector3.new(0, hgt + 0.15, 0)),
			C3(90, 150, 80),
			M.SmoothPlastic,
			{ decor = true, collide = false, shape = Enum.PartType.Ball }
		)
		nightGlow(capPart, P.Spore)
	end
	nest(ctx, at(ctx, 165, 15), 2.4, C3(140, 190, 90), 5, true)
	bonePile(ctx, at(ctx, 230, 18), 4)
	-- a sunk wagon wheel of someone who lost the road
	local wp = at(ctx, 30, 19)
	cylinder(
		ctx.m,
		"SunkWheel",
		0.35,
		3.6,
		CFrame.new(wp + Vector3.new(0, 0.9, 0)) * CFrame.Angles(math.rad(70), 0, math.rad(10)),
		P.WoodDark,
		M.Wood,
		LOW
	)
	totem(ctx, at(ctx, 320, 19), 5.5, ctx.def.Color)
end

-- Charger Ridge: a merchant cart the chargers rammed: tipped bed, a broken wheel, spilled crates
Stories.Caravan = function(ctx)
	local cp = at(ctx, 110, 16.5)
	local cf = facing(ctx, cp) * CFrame.Angles(0, math.rad(80), 0)
	local bed = cf * CFrame.new(0, 0.95, 0) * CFrame.Angles(0, 0, math.rad(18))
	part(ctx.m, "CartBed", Vector3.new(4, 0.4, 7), bed, P.Wood, M.WoodPlanks, SOLID)
	part(ctx.m, "CartSide", Vector3.new(0.3, 1.2, 7), bed * CFrame.new(1.9, 0.8, 0), P.WoodDark, M.WoodPlanks, SOLID)
	part(ctx.m, "CartSide", Vector3.new(0.3, 1.2, 7), bed * CFrame.new(-1.9, 0.8, 0), P.WoodDark, M.WoodPlanks, SOLID)
	cylinder(
		ctx.m,
		"Wheel",
		0.4,
		3,
		cf * CFrame.new(2.3, 1.5, 2) * CFrame.Angles(0, 0, math.rad(90)),
		P.WoodDark,
		M.Wood,
		SOLID
	)
	-- the other wheel lies flat, snapped
	cylinder(ctx.m, "BrokenWheel", 0.4, 3, cf * CFrame.new(-3.6, 0.2, -1.5), P.WoodDark, M.Wood, LOW)
	part(
		ctx.m,
		"Shaft",
		Vector3.new(0.3, 0.3, 4.5),
		cf * CFrame.new(0.5, 0.3, -5.5) * CFrame.Angles(0, math.rad(25), 0),
		P.Wood,
		M.Wood,
		LOW
	)
	-- spilled crates and a barrel, one split open with apples
	for i, s in { { 140, 14, 1.6 }, { 152, 15.5, 1.3 }, { 95, 13, 1.4 } } do
		local p = at(ctx, s[1], s[2])
		part(
			ctx.m,
			"Crate",
			Vector3.new(s[3], s[3], s[3]),
			CFrame.new(p + Vector3.new(0, s[3] / 2, 0))
				* CFrame.Angles(0, ctx.rng:NextNumber(0, 1.5), if i == 2 then math.rad(30) else 0),
			C3(150, 116, 74),
			M.WoodPlanks,
			LOW
		)
	end
	local bp = at(ctx, 128, 12.5)
	cylinder(
		ctx.m,
		"Barrel",
		2,
		1.4,
		CFrame.new(bp + Vector3.new(0, 0.7, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		P.Wood,
		M.Wood,
		LOW
	)
	for i = 1, 4 do
		part(
			ctx.m,
			"Apple",
			Vector3.new(0.45, 0.45, 0.45),
			CFrame.new(bp + Vector3.new(1.2 + i * 0.4, 0.22, ctx.rng:NextNumber(-0.6, 0.6))),
			C3(190, 40, 40),
			M.SmoothPlastic,
			{ decor = true, collide = false, shape = Enum.PartType.Ball }
		)
	end
	-- the ridge itself: a wall of boulders on the far side, with tusk trophies
	for i = 0, 4 do
		rock(ctx, at(ctx, 190 + i * 18, 17.5 + (i % 2)), 3 + (i % 3) * 0.8, P.StoneDark)
	end
	for _, yaw in { 205, 240 } do
		local p = at(ctx, yaw, 17)
		for _, x in { -1, 1 } do
			part(
				ctx.m,
				"TuskArch",
				Vector3.new(0.6, 5, 0.6),
				facing(ctx, p) * CFrame.new(x * 1.2, 2.2, 0) * CFrame.Angles(0, 0, x * math.rad(-22)),
				P.Bone,
				M.SmoothPlastic,
				LOW
			)
		end
	end
	ribcage(ctx, at(ctx, 30, 16), 70, 1.2)
	totem(ctx, at(ctx, 350, 19), 6.5, ctx.def.Color)
end

-- Rotting Grove: a dead tree with a hanging cage, purple rune stones, sickly fungi, old graves
Stories.Ritual = function(ctx)
	local tp = at(ctx, 120, 17)
	local cf = CFrame.new(tp)
	cylinder(
		ctx.m,
		"DeadTrunk",
		11,
		1.8,
		cf * CFrame.new(0, 5.5, 0) * CFrame.Angles(0, 0, math.rad(4)),
		C3(70, 60, 56),
		M.Wood,
		SOLID
	)
	local branches = { { 30, 8, 55 }, { 200, 9.5, 50 }, { 110, 7, 65 }, { 300, 10, 40 } }
	for _, b in branches do
		local bcf = cf
			* CFrame.new(0, b[2], 0)
			* CFrame.Angles(0, math.rad(b[1]), 0)
			* CFrame.Angles(0, 0, math.rad(b[3]))
		part(ctx.m, "Branch", Vector3.new(0.5, 4.5, 0.5), bcf * CFrame.new(0, 2.2, 0), C3(70, 60, 56), M.Wood, LOW)
	end
	-- the cage on a rope from the longest branch, toward the camp
	local hang = (facing(ctx, tp) * CFrame.new(0, 0, -3.3)).Position
	-- the branch the cage hangs from: from the trunk out over the rope (toward the camp)
	local from = tp + Vector3.new(0, 7.6, 0)
	local to = hang + Vector3.new(0, 9.2, 0)
	part(
		ctx.m,
		"CageBranch",
		Vector3.new(0.45, 0.45, (to - from).Magnitude + 0.6),
		CFrame.lookAt((from + to) / 2, to),
		C3(70, 60, 56),
		M.Wood,
		LOW
	)
	part(
		ctx.m,
		"Rope",
		Vector3.new(0.12, 3, 0.12),
		CFrame.new(hang + Vector3.new(0, 7.5, 0)),
		C3(150, 130, 90),
		M.Fabric,
		LOW
	)
	local cage = CFrame.new(hang + Vector3.new(0, 4.6, 0)) * CFrame.Angles(0, math.rad(20), math.rad(6))
	part(ctx.m, "CageTop", Vector3.new(2.2, 0.25, 2.2), cage * CFrame.new(0, 1.4, 0), P.Iron, M.Metal, LOW)
	part(ctx.m, "CageFloor", Vector3.new(2.2, 0.25, 2.2), cage * CFrame.new(0, -1.4, 0), P.Iron, M.Metal, LOW)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		part(
			ctx.m,
			"Bar",
			Vector3.new(0.14, 2.8, 0.14),
			cage * CFrame.new(math.cos(a) * 1, 0, math.sin(a) * 1),
			P.Iron,
			M.Metal,
			LOW
		)
	end
	skull(ctx, cage * CFrame.new(0, -0.9, 0), 0.8)
	-- ritual circle of rune stones; the runes glow purple at night
	local rc = at(ctx, 210, 16)
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2
		local sp = rc + Vector3.new(math.cos(a) * 2.8, 0, math.sin(a) * 2.8)
		local stoneCf = CFrame.lookAt(sp, rc) * CFrame.new(0, 1.3, 0) * CFrame.Angles(math.rad(-6), 0, 0)
		part(ctx.m, "RuneStone", Vector3.new(1.2, 2.6, 0.6), stoneCf, P.StoneDark, M.Slate, LOW)
		local rune = part(
			ctx.m,
			"Rune",
			Vector3.new(0.5, 0.8, 0.05),
			stoneCf * CFrame.new(0, 0.3, -0.33),
			C3(90, 70, 110),
			M.SmoothPlastic,
			LOW
		)
		nightGlow(rune, P.Rune)
	end
	local altar = part(
		ctx.m,
		"Altar",
		Vector3.new(1.6, 0.6, 1.6),
		CFrame.new(rc + Vector3.new(0, 0.3, 0)),
		P.StoneDark,
		M.Slate,
		LOW
	)
	nightGlow(altar, P.Rune)
	-- graves of those who came before
	for i, yaw in { 60, 80 } do
		local gp = at(ctx, yaw, 18 + i)
		-- headstone with a rounded top, leaning a little, on a heaped earth mound
		local stone = facing(ctx, gp) * CFrame.Angles(math.rad(-8 * i), 0, math.rad(6))
		local grey = C3(140, 138, 130)
		part(ctx.m, "Grave", Vector3.new(1.6, 1.8, 0.45), stone * CFrame.new(0, 0.9, 0), grey, M.Slate, SOLID)
		part(
			ctx.m,
			"GraveTop",
			Vector3.new(0.45, 1.6, 1.6),
			stone * CFrame.new(0, 1.8, 0) * CFrame.Angles(0, math.rad(90), 0),
			grey,
			M.Slate,
			{ decor = true, collide = false, shape = Enum.PartType.Cylinder }
		)
		part(
			ctx.m,
			"Mound",
			Vector3.new(2, 1.2, 3),
			facing(ctx, gp) * CFrame.new(0, 0.3, -1.7),
			C3(92, 72, 50),
			M.Ground,
			{ decor = true, collide = false, shape = Enum.PartType.Ball }
		)
	end
	for _, s in { { 160, 13 }, { 340, 15 }, { 20, 18 } } do
		local p = at(ctx, s[1], s[2])
		local f = part(
			ctx.m,
			"Fungus",
			Vector3.new(1.4, 0.6, 1.4),
			CFrame.new(p + Vector3.new(0, 0.3, 0)),
			C3(120, 80, 140),
			M.SmoothPlastic,
			{ decor = true, collide = false, shape = Enum.PartType.Ball }
		)
		nightGlow(f, P.Rune)
	end
	bonePile(ctx, at(ctx, 250, 13), 4)
end

-- Brute's Hollow: the brute's fighting pit: standing stones, a chain post, shields of fallen heroes
Stories.Arena = function(ctx)
	for i = 0, 6 do
		local yaw = 60 + i * 30
		if math.abs(((yaw - ctx.lair.LeaderYaw + 180) % 360) - 180) > 30 then
			local p = at(ctx, yaw, 19.5)
			local hgt = 6 + (i % 3) * 1.5
			-- a menhir: a wide rough base, a narrower upper stone set a little askew, a slanted top.
			-- Light grey and no green cap (Studio 1.12: dark slabs with moss read as tree trunks).
			local base = facing(ctx, p)
				* CFrame.Angles(math.rad(ctx.rng:NextNumber(-4, 4)), 0, math.rad(ctx.rng:NextNumber(-5, 5)))
			local grey = P.Stone:Lerp(Color3.new(1, 1, 1), 0.08 * (i % 3))
			part(
				ctx.m,
				"StandingStone",
				Vector3.new(2.8, hgt * 0.6, 1.9),
				base * CFrame.new(0, hgt * 0.3, 0),
				grey,
				M.Slate,
				LOW
			)
			part(
				ctx.m,
				"StoneUpper",
				Vector3.new(2.1, hgt * 0.45, 1.5),
				base * CFrame.new(0.15, hgt * 0.75, 0) * CFrame.Angles(0, math.rad(12), math.rad(4)),
				grey:Lerp(Color3.new(0, 0, 0), 0.06),
				M.Slate,
				LOW
			)
			part(
				ctx.m,
				"StoneTop",
				Vector3.new(1.7, 0.9, 1.3),
				base * CFrame.new(-0.1, hgt * 0.98, 0) * CFrame.Angles(0, math.rad(30), math.rad(20)),
				grey,
				M.Slate,
				LOW
			)
			rock(ctx, p + (facing(ctx, p).RightVector * 1.8), 1.1)
		end
	end
	-- the chain post where prisoners were made to fight
	local cp = at(ctx, 150, 14)
	cylinder(ctx.m, "ChainPost", 5, 0.9, CFrame.new(cp + Vector3.new(0, 2.5, 0)), P.WoodDark, M.Wood, LOW)
	for i = 1, 5 do
		part(
			ctx.m,
			"Chain",
			Vector3.new(0.3, 0.12, 0.6),
			CFrame.new(cp + Vector3.new(0.45 + i * 0.45, 3.8 - i * 0.7, 0))
				* CFrame.Angles(0, math.rad(i * 90), math.rad(-50)),
			P.Iron,
			M.Metal,
			LOW
		)
	end
	part(ctx.m, "Shackle", Vector3.new(0.7, 0.2, 0.7), CFrame.new(cp + Vector3.new(2.8, 0.15, 0)), P.Iron, M.Metal, LOW)
	-- shields of fallen heroes leaning on the stones
	for i, yaw in { 75, 120, 180, 230 } do
		local p = at(ctx, yaw, 18)
		local col = ({ C3(150, 40, 40), C3(50, 80, 150), C3(200, 170, 60), C3(70, 110, 60) })[i]
		local scf = facing(ctx, p)
			* CFrame.new(0, 1.1, 0)
			* CFrame.Angles(math.rad(-18), 0, math.rad(ctx.rng:NextNumber(-10, 10)))
		cylinder(ctx.m, "Shield", 0.2, 2.2, scf * CFrame.Angles(math.rad(90), 0, 0), col, M.Wood, LOW)
		cylinder(
			ctx.m,
			"Boss",
			0.25,
			0.6,
			scf * CFrame.new(0, 0, -0.15) * CFrame.Angles(math.rad(90), 0, 0),
			P.Iron,
			M.Metal,
			LOW
		)
	end
	-- the brute's club, too big for anyone else
	local kp = at(ctx, 200, 13)
	part(
		ctx.m,
		"Club",
		Vector3.new(1, 1, 6),
		CFrame.new(kp + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, math.rad(30), math.rad(6)),
		P.Wood,
		M.Wood,
		LOW
	)
	part(
		ctx.m,
		"ClubHead",
		Vector3.new(1.8, 1.8, 2),
		CFrame.new(kp + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, math.rad(30), 0) * CFrame.new(0, 0, 3),
		P.WoodDark,
		M.Wood,
		LOW
	)
	ribcage(ctx, at(ctx, 100, 14.5), 10, 1.4)
	bonePile(ctx, at(ctx, 30, 15), 6)
	bonePile(ctx, at(ctx, 250, 15.5), 5)
end

-- frost pieces ---------------------------------------------------------

local function crystal(ctx: Ctx, p: Vector3, s: number)
	local n = 3 + ctx.rng:NextInteger(0, 2)
	for i = 1, n do
		local hgt = s * ctx.rng:NextNumber(1.2, 2.6) * (if i == 1 then 1.3 else 1)
		local tilt = if i == 1 then 0 else math.rad(ctx.rng:NextNumber(15, 35))
		local cf = CFrame.new(p) * CFrame.Angles(0, math.rad(i * 360 / n + ctx.rng:NextNumber(-20, 20)), tilt)
		part(
			ctx.m,
			"Crystal",
			Vector3.new(s * 0.7, hgt, s * 0.7),
			cf * CFrame.new(0, hgt / 2, 0) * CFrame.Angles(0, math.rad(45), 0),
			if i % 2 == 0 then P.Ice else P.IceDeep,
			M.Glass,
			if i == 1 then opts(ctx, p, hgt > 3) else LOW
		).Transparency =
			0.2
		-- pointed tip
		part(
			ctx.m,
			"Tip",
			Vector3.new(s * 0.5, s * 0.8, s * 0.5),
			cf * CFrame.new(0, hgt + s * 0.25, 0) * CFrame.Angles(0, math.rad(45), math.rad(45)),
			P.Ice,
			M.Glass,
			LOW
		).Transparency =
			0.2
	end
end

local function drift(ctx: Ctx, p: Vector3, s: number)
	part(
		ctx.m,
		"Drift",
		Vector3.new(s * 2, s * 0.6, s * 1.4),
		CFrame.new(p) * CFrame.Angles(0, ctx.rng:NextNumber(0, math.pi), 0),
		P.Snow,
		M.Snow,
		{ decor = true, collide = false, shape = Enum.PartType.Ball }
	)
end

-- a frame of poles with hides stretched to dry: pelts of what the pack hunted
local function hideRack(ctx: Ctx, p: Vector3, color: Color3)
	local cf = facing(ctx, p)
	for _, x in { -1.6, 1.6 } do
		part(ctx.m, "RackPole", Vector3.new(0.3, 4, 0.3), cf * CFrame.new(x, 2, 0), P.WoodDark, M.Wood, LOW)
	end
	part(ctx.m, "RackBar", Vector3.new(3.8, 0.3, 0.3), cf * CFrame.new(0, 3.8, 0), P.WoodDark, M.Wood, LOW)
	-- a stretched pelt: body plus four leg flaps tied to the frame, so it reads as a hide, not a sign
	part(ctx.m, "Pelt", Vector3.new(1.8, 2.2, 0.1), cf * CFrame.new(0, 2.4, 0), color, M.Fabric, LOW)
	for _, x in { -1, 1 } do
		for _, yy in { 1, -1 } do
			part(
				ctx.m,
				"PeltLeg",
				Vector3.new(0.9, 0.35, 0.08),
				cf * CFrame.new(x * 1.15, 2.4 + yy * 0.9, 0) * CFrame.Angles(0, 0, math.rad(x * yy * 30)),
				color,
				M.Fabric,
				LOW
			)
		end
	end
	part(ctx.m, "PeltSnow", Vector3.new(3.9, 0.2, 0.5), cf * CFrame.new(0, 4, 0), P.Snow, M.Snow, LOW)
end

local function snowAir(ctx: Ctx)
	-- a faint glitter of ice in the air over the lair (one small emitter)
	local anchor = part(
		ctx.m,
		"FrostAir",
		Vector3.new(30, 1, 30),
		CFrame.new(ctx.g + Vector3.new(0, 7, 0)),
		P.Snow,
		M.SmoothPlastic,
		{
			decor = true,
			collide = false,
			transparency = 1,
		}
	)
	local e = Instance.new("ParticleEmitter")
	e.Name = "LairGlitter"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(P.Ice)
	e.LightEmission = 0.6
	e.Size = NumberSequence.new(0.25, 0)
	e.Transparency = NumberSequence.new(0.2, 1)
	e.Lifetime = NumberRange.new(2, 3.5)
	e.Rate = 6
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -1, 0)
	e.Parent = anchor
end

-- Icehowl Pack: their hunting camp: ice crystals, bones frozen in ice, hide racks, snow drifts
Stories.IcePack = function(ctx)
	for _, s in { { 70, 18, 1.4 }, { 200, 19, 1.8 }, { 240, 16, 1.1 }, { 15, 19, 1.5 } } do
		crystal(ctx, at(ctx, s[1], s[2]), s[3])
	end
	-- a frozen kill: a ribcage half-buried in a block of ice
	local fp = at(ctx, 120, 15.5)
	ribcage(ctx, fp, 40, 1.1, P.Bone)
	part(
		ctx.m,
		"IceBlock",
		Vector3.new(5, 2.2, 3.4),
		CFrame.new(fp + Vector3.new(0, 1.1, 0)) * CFrame.Angles(0, math.rad(40), 0),
		P.Ice,
		M.Glass,
		{
			decor = true,
			collide = false,
			transparency = 0.45,
		}
	)
	hideRack(ctx, at(ctx, 100, 18.5), P.Fur)
	hideRack(ctx, at(ctx, 140, 19), C3(150, 130, 110))
	bonePile(ctx, at(ctx, 220, 13.5), 6)
	for _, s in { { 50, 14, 1.6 }, { 175, 17, 2 }, { 330, 16, 1.4 }, { 260, 20, 2.2 } } do
		drift(ctx, at(ctx, s[1], s[2]), s[3])
	end
	totem(ctx, at(ctx, 345, 19), 6.5, ctx.def.Color, P.Snow)
	snowAir(ctx)
end

-- Frozen Spire: a great ice spire grew over a hero who came for the hoard: he is still in there
Stories.Spire = function(ctx)
	local sp = at(ctx, 120, 17.5)
	-- the spire: stacked, twisting ice shards
	for i = 0, 4 do
		local s = 4.2 - i * 0.7
		local hgt = 4 + i * 0.5
		part(
			ctx.m,
			"SpireShard",
			Vector3.new(s, hgt, s),
			CFrame.new(sp + Vector3.new(0, 2 + i * 3.6, 0))
				* CFrame.Angles(0, math.rad(i * 22), math.rad(if i % 2 == 0 then 4 else -4)),
			if i % 2 == 0 then P.IceDeep else P.Ice,
			M.Glass,
			if i == 0 then SOLID else LOW
		).Transparency =
			0.15
	end
	part(
		ctx.m,
		"SpireTip",
		Vector3.new(1.2, 3, 1.2),
		CFrame.new(sp + Vector3.new(0, 20.5, 0)) * CFrame.Angles(0, math.rad(45), math.rad(45)),
		P.Ice,
		M.Glass,
		LOW
	).Transparency =
		0.15
	-- the frozen hero: a blocky figure with a raised sword inside a clear ice block
	local hp = at(ctx, 200, 16)
	local hcf = facing(ctx, hp)
	local body = C3(70, 90, 140)
	part(ctx.m, "HeroLegs", Vector3.new(1.4, 2, 0.8), hcf * CFrame.new(0, 1, 0), C3(60, 60, 70), M.SmoothPlastic, LOW)
	part(ctx.m, "HeroTorso", Vector3.new(1.8, 2, 1), hcf * CFrame.new(0, 3, 0), body, M.SmoothPlastic, LOW)
	part(ctx.m, "HeroHead", Vector3.new(1, 1, 1), hcf * CFrame.new(0, 4.5, 0), C3(220, 190, 160), M.SmoothPlastic, LOW)
	part(
		ctx.m,
		"HeroArm",
		Vector3.new(0.6, 2, 0.6),
		hcf * CFrame.new(1.2, 4.2, 0) * CFrame.Angles(0, 0, math.rad(-20)),
		body,
		M.SmoothPlastic,
		LOW
	)
	part(
		ctx.m,
		"HeroSword",
		Vector3.new(0.15, 3, 0.4),
		hcf * CFrame.new(1.6, 6.4, 0) * CFrame.Angles(0, 0, math.rad(-20)),
		C3(200, 206, 216),
		M.Metal,
		LOW
	)
	part(ctx.m, "HeroShield", Vector3.new(0.2, 1.8, 1.4), hcf * CFrame.new(-1.1, 3, -0.3), C3(170, 40, 40), M.Wood, LOW)
	part(
		ctx.m,
		"IcePrison",
		Vector3.new(4, 8, 3),
		hcf * CFrame.new(0.3, 4, 0) * CFrame.Angles(0, math.rad(8), math.rad(3)),
		P.Ice,
		M.Glass,
		{
			decor = true,
			transparency = 0.55,
		}
	)
	for _, s in { { 15, 18, 1.6 }, { 250, 15, 1.2 }, { 160, 19, 1.4 }, { 340, 18, 1.8 } } do
		crystal(ctx, at(ctx, s[1], s[2]), s[3])
	end
	for _, s in { { 275, 15, 1.8 }, { 220, 19, 2.2 }, { 10, 15, 1.5 } } do
		drift(ctx, at(ctx, s[1], s[2]), s[3])
	end
	bonePile(ctx, at(ctx, 300, 13.5), 5)
	snowAir(ctx)
end

-- lava pieces -----------------------------------------------------------

local function spike(ctx: Ctx, p: Vector3, hgt: number)
	local cf = CFrame.new(p)
		* CFrame.Angles(
			math.rad(ctx.rng:NextNumber(-12, 12)),
			ctx.rng:NextNumber(0, math.pi),
			math.rad(ctx.rng:NextNumber(-12, 12))
		)
	-- a shard that tapers in three steps, each a little thinner and twisted (low-poly obsidian)
	local w = hgt * 0.2
	local y = 0
	for i, frac in { 0.5, 0.32, 0.18 } do
		local seg = hgt * frac
		local width = w * (1 - (i - 1) * 0.3)
		part(
			ctx.m,
			"Obsidian",
			Vector3.new(width, seg, width * 0.8),
			cf * CFrame.new(0, y + seg / 2, 0) * CFrame.Angles(0, math.rad(i * 25), 0),
			P.Obsidian,
			M.Basalt,
			if i == 1 then opts(ctx, p, hgt > 3) else LOW
		)
		y += seg * 0.92
	end
	part(
		ctx.m,
		"ObsidianTip",
		Vector3.new(w * 0.35, w * 0.9, w * 0.35),
		cf * CFrame.new(0, y + w * 0.3, 0) * CFrame.Angles(0, math.rad(45), math.rad(20)),
		P.Obsidian,
		M.Glass,
		LOW
	)
	-- a hot seam up one face
	part(ctx.m, "Seam", Vector3.new(0.08, hgt * 0.5, 0.2), cf * CFrame.new(w * 0.5, hgt * 0.3, 0), P.Ember, M.Neon, LOW)
end

-- glowing cracks in the ground (look only: real lava is WorldZonesService's, this never burns)
local function cracks(ctx: Ctx, p: Vector3, n: number)
	local a = ctx.rng:NextNumber(0, math.pi * 2)
	local cur = p
	for _ = 1, n do
		local len = ctx.rng:NextNumber(1.5, 3)
		a += ctx.rng:NextNumber(-0.7, 0.7)
		local nxt = cur + Vector3.new(math.cos(a) * len, 0, math.sin(a) * len)
		local mid = (cur + nxt) / 2
		part(
			ctx.m,
			"Crack",
			Vector3.new(0.35, 0.06, len + 0.2),
			CFrame.lookAt(mid + Vector3.new(0, 0.14, 0), nxt + Vector3.new(0, 0.14, 0)),
			P.Ember,
			M.Neon,
			LOW
		)
		cur = nxt
	end
end

-- a stone bowl of embers on a skull post
local function brazier(ctx: Ctx, p: Vector3)
	local cf = CFrame.new(p)
	cylinder(ctx.m, "BrazierPost", 3, 0.6, cf * CFrame.new(0, 1.5, 0), P.Obsidian, M.Basalt, opts(ctx, p, true))
	skull(ctx, facing(ctx, p) * CFrame.new(0, 2.3, -0.35), 0.8, P.BoneOld)
	cylinder(ctx.m, "Bowl", 0.7, 2.2, cf * CFrame.new(0, 3.3, 0), P.Iron, M.Metal, LOW)
	part(
		ctx.m,
		"Coals",
		Vector3.new(1.8, 0.5, 1.8),
		cf * CFrame.new(0, 3.75, 0),
		P.EmberHot,
		M.Neon,
		{ decor = true, collide = false, shape = Enum.PartType.Ball }
	)
end

local function emberAir(ctx: Ctx, at: Vector3)
	local anchor = part(
		ctx.m,
		"EmberAir",
		Vector3.new(14, 1, 14),
		CFrame.new(at + Vector3.new(0, 1, 0)),
		P.Ember,
		M.SmoothPlastic,
		{
			decor = true,
			collide = false,
			transparency = 1,
		}
	)
	local e = Instance.new("ParticleEmitter")
	e.Name = "LairEmbers"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(P.EmberHot, P.Ember)
	e.LightEmission = 1
	e.Size = NumberSequence.new(0.3, 0)
	e.Transparency = NumberSequence.new(0, 1)
	e.Lifetime = NumberRange.new(1.5, 3)
	e.Rate = 8
	e.Speed = NumberRange.new(2, 4)
	e.SpreadAngle = Vector2.new(25, 25)
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = anchor
end

-- Cinder Nest: the flyers nest in a ring of obsidian; their eggs glow in the coals
Stories.Cinder = function(ctx)
	for _, s in { { 60, 18, 5 }, { 85, 19.5, 7 }, { 200, 18.5, 6 }, { 230, 20, 8 }, { 345, 19, 5.5 }, { 160, 20, 6.5 } } do
		spike(ctx, at(ctx, s[1], s[2]), s[3])
	end
	local np = at(ctx, 130, 15)
	-- the nest: black rock ring, coal floor, glowing eggs
	cylinder(ctx.m, "CoalBed", 0.3, 5.2, CFrame.new(np + Vector3.new(0, 0.15, 0)), C3(40, 30, 28), M.Basalt, LOW)
	for i = 0, 8 do
		local a = i / 9 * math.pi * 2
		rock(ctx, np + Vector3.new(math.cos(a) * 2.6, 0, math.sin(a) * 2.6), 1, P.Obsidian, M.Basalt)
	end
	for i = 1, 4 do
		local a = i / 4 * math.pi * 2
		part(
			ctx.m,
			"FireEgg",
			Vector3.new(1, 1.35, 1),
			CFrame.new(np + Vector3.new(math.cos(a) * 1, 0.8, math.sin(a) * 1))
				* CFrame.Angles(ctx.rng:NextNumber(-0.3, 0.3), 0, ctx.rng:NextNumber(-0.3, 0.3)),
			P.EmberHot,
			M.Neon,
			{ decor = true, collide = false, shape = Enum.PartType.Ball }
		)
	end
	cracks(ctx, at(ctx, 100, 13), 4)
	cracks(ctx, at(ctx, 250, 14), 5)
	cracks(ctx, at(ctx, 20, 15), 3)
	-- charred bones of what wandered in
	bonePile(ctx, at(ctx, 190, 13.5), 5)
	ribcage(ctx, at(ctx, 40, 15), 120, 1, C3(90, 80, 70))
	brazier(ctx, at(ctx, 320, 17))
	emberAir(ctx, np)
end

-- Magma Throne: the warlord's throne room: lava runnels, skull braziers, a wall of obsidian
Stories.Throne = function(ctx)
	for i = 0, 8 do
		local yaw = 40 + i * 30
		if math.abs(((yaw - ctx.lair.LeaderYaw + 180) % 360) - 180) > 35 then
			spike(ctx, at(ctx, yaw, 19.5 + (i % 2)), 6 + (i % 3) * 2)
		end
	end
	-- lava runnels flowing from the throne toward the fire (look only)
	for _, off in { -18, 18 } do
		local a = at(ctx, ctx.lair.LeaderYaw + off, 12.5)
		local b = at(ctx, ctx.lair.LeaderYaw + off * 0.4, 5.5)
		local mid = (a + b) / 2
		local len = (b - a).Magnitude
		part(
			ctx.m,
			"Runnel",
			Vector3.new(0.8, 0.08, len),
			CFrame.lookAt(mid + Vector3.new(0, 0.14, 0), b + Vector3.new(0, 0.14, 0)),
			P.Ember,
			M.Neon,
			LOW
		)
		part(
			ctx.m,
			"RunnelEdge",
			Vector3.new(1.6, 0.05, len + 0.4),
			CFrame.lookAt(mid + Vector3.new(0, 0.12, 0), b + Vector3.new(0, 0.12, 0)),
			P.Obsidian,
			M.Basalt,
			LOW
		)
	end
	for _, yaw in { 230, 350, 150 } do
		brazier(ctx, at(ctx, yaw, 16.5))
	end
	-- war trophies: broken weapons on a rack
	local rp = at(ctx, 110, 17)
	local rcf = facing(ctx, rp)
	part(ctx.m, "RackBeam", Vector3.new(4.5, 0.4, 0.4), rcf * CFrame.new(0, 2.6, 0), P.Obsidian, M.Basalt, LOW)
	for _, x in { -2, 2 } do
		part(ctx.m, "RackLeg", Vector3.new(0.4, 2.8, 0.4), rcf * CFrame.new(x, 1.4, 0), P.Obsidian, M.Basalt, LOW)
	end
	for i, x in { -1.3, 0, 1.3 } do
		part(
			ctx.m,
			"TrophyBlade",
			Vector3.new(0.15, 2.6 - (i % 2) * 0.8, 0.45),
			rcf * CFrame.new(x, 1.6, -0.3) * CFrame.Angles(0, 0, math.rad((i - 2) * 8)),
			C3(150, 150, 160),
			M.Metal,
			LOW
		)
	end
	cracks(ctx, at(ctx, 180, 13), 5)
	cracks(ctx, at(ctx, 60, 14), 4)
	bonePile(ctx, at(ctx, 200, 15), 6)
	ribcage(ctx, at(ctx, 80, 13.5), 160, 1.3, C3(90, 80, 70))
	emberAir(ctx, at(ctx, ctx.lair.LeaderYaw, Cfg.LeaderRadius))
end

-- ── build ─────────────────────────────────────────────────────────────

-- A real A-frame tent (Nir 1.12: the old single wedge read as a "weird triangle"): two sloped hide
-- panels over a ridge pole, end poles, a dark doorway facing the fire, a flap pulled aside, pegs.
local function tent(ctx: Ctx, base: CFrame, color: Color3)
	-- base: ground frame at the tent centre, -Z (LookVector) toward the fire
	local w, h, len = 5.4, 3.8, 5.6
	local half = w / 2
	local slope = math.sqrt(half * half + h * h)
	local ang = math.atan2(h, half)
	local dark = color:Lerp(Color3.new(0, 0, 0), 0.25)
	for _, side in { -1, 1 } do
		part(
			ctx.m,
			"TentPanel",
			Vector3.new(slope + 0.2, 0.18, len),
			base * CFrame.new(side * half / 2, h / 2, 0) * CFrame.Angles(0, 0, side * -ang),
			if side == 1 then color else dark,
			M.Fabric,
			SOLID
		)
	end
	-- front and back gables: two wedges each (a wedge's tall face is its +Z, so turn +Z to the middle)
	for _, z in { -len / 2, len / 2 } do
		for _, side in { -1, 1 } do
			part(
				ctx.m,
				"TentGable",
				Vector3.new(0.2, h, half),
				base * CFrame.new(side * half / 2, h / 2, z) * CFrame.Angles(0, side * math.rad(-90), 0),
				if z < 0 then color else dark,
				M.Fabric,
				{ decor = true, wedge = true }
			)
		end
	end
	-- a dark doorway in the front gable
	part(
		ctx.m,
		"TentDoor",
		Vector3.new(1.5, 2.3, 0.1),
		base * CFrame.new(0, 1.15, -len / 2 - 0.13),
		C3(36, 28, 22),
		M.SmoothPlastic,
		LOW
	)
	-- ridge pole sticking out both ends, a pole at the back
	part(ctx.m, "Ridge", Vector3.new(0.3, 0.3, len + 1), base * CFrame.new(0, h + 0.05, 0), P.WoodDark, M.Wood, LOW)
	part(
		ctx.m,
		"TentPole",
		Vector3.new(0.25, h + 0.4, 0.25),
		base * CFrame.new(0, (h + 0.4) / 2, len / 2 + 0.2),
		P.WoodDark,
		M.Wood,
		LOW
	)
	-- pegs and guy ropes at the four corners
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local peg = base * CFrame.new(x * (half + 0.7), 0.25, z * (len / 2 - 0.4))
			part(ctx.m, "Peg", Vector3.new(0.2, 0.5, 0.2), peg, P.Wood, M.Wood, LOW)
		end
	end
	-- a bedroll and a pot at the door: someone (something) lives here
	part(
		ctx.m,
		"Bedroll",
		Vector3.new(1.2, 0.6, 2.2),
		base * CFrame.new(1.5, 0.3, -len / 2 - 1.1) * CFrame.Angles(0, math.rad(20), 0),
		P.Leather,
		M.Fabric,
		LOW
	)
end

-- Replace WildService's single-wedge tents and flat fire stones with proper ones (runtime, so
-- WildService itself stays untouched). The old parts are kept but hidden (no deletes).
local function rebuildCampsite(ctx: Ctx, campModel: Model, theme: CampLairConfig.Theme)
	local t = (Cfg.Retint :: any)[theme]
	local tentColors = {}
	for _, child in campModel:GetChildren() do
		if child:IsA("BasePart") then
			if child.Name == "Clearing" and t then
				child.Color = t.Clearing
				child.Material = t.ClearingMaterial
			elseif child.Name == "Tent" or child.Name == "Stone" then
				if child.Name == "Tent" then
					table.insert(tentColors, if t then t.Tent else child.Color)
				end
				child.Transparency = 1
				child.CanCollide = false
				child.CanQuery = false
				child.CastShadow = false
				child.Name = "Old" .. child.Name
			end
		end
	end
	-- the fire's ember bed was a flat square slab: round it into a low glowing mound (keeps its Fire)
	local embers = campModel:FindFirstChild("Embers")
	if embers and embers:IsA("BasePart") and not embers:FindFirstChildOfClass("SpecialMesh") then
		embers.Size = Vector3.new(2, 0.5, 2)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = embers
	end
	-- the same two directions WildService used (yaw 35 and 160), pushed out from 9 to 12.5 studs so
	-- the spawn ring (r 9) stays clear, doors facing the fire
	for i, yaw in TENT_YAWS do
		local p = rawAt(ctx, yaw, TENT_R)
		local base = facing(ctx, p)
		tent(ctx, base, tentColors[i] or (if i == 1 then C3(120, 100, 76) else C3(98, 84, 66)))
	end
	-- fire ring: round, grey, varied stones (were flat tan slabs)
	local stoneColor = if theme == "Frost" then C3(120, 128, 140) elseif theme == "Lava" then P.Obsidian else P.StoneDark
	for i = 1, 9 do
		local a = (i / 9) * math.pi * 2
		local s = ctx.rng:NextNumber(0.9, 1.3)
		part(
			ctx.m,
			"FireStone",
			Vector3.new(s * 1.1, s * 0.75, s),
			CFrame.new(ctx.g + Vector3.new(math.cos(a) * 2.1, s * 0.3, math.sin(a) * 2.1)) * CFrame.Angles(0, -a, 0),
			if i % 3 == 0 then stoneColor:Lerp(Color3.new(1, 1, 1), 0.15) else stoneColor,
			M.Slate,
			{ decor = true, shape = Enum.PartType.Ball }
		)
	end
	-- soot under the fire
	cylinder(ctx.m, "Soot", 0.1, 3.4, CFrame.new(ctx.g + Vector3.new(0, 0.2, 0)), C3(34, 28, 24), M.Ground, LOW)
	-- log seats round the fire, between the tents
	for _, yaw in { 95, 250 } do
		local p = at(ctx, yaw, 5)
		part(ctx.m, "LogSeat", Vector3.new(3.2, 1, 1), facing(ctx, p) * CFrame.new(0, 0.5, 0), P.Wood, M.Wood, {
			decor = true,
			collide = false,
			shape = Enum.PartType.Cylinder,
		})
	end
	-- a spit over the fire
	for _, x in { -1.7, 1.7 } do
		part(
			ctx.m,
			"SpitPost",
			Vector3.new(0.2, 2.6, 0.2),
			CFrame.new(ctx.g + Vector3.new(x, 1.3, 0)),
			P.WoodDark,
			M.Wood,
			LOW
		)
	end
	part(
		ctx.m,
		"Spit",
		Vector3.new(3.8, 0.15, 0.15),
		CFrame.new(ctx.g + Vector3.new(0, 2.5, 0)),
		P.WoodDark,
		M.Wood,
		LOW
	)
	part(
		ctx.m,
		"Roast",
		Vector3.new(1.4, 0.8, 0.8),
		CFrame.new(ctx.g + Vector3.new(0, 2.3, 0)),
		C3(120, 64, 34),
		M.SmoothPlastic,
		{
			decor = true,
			collide = false,
			shape = Enum.PartType.Ball,
		}
	)
end

local function dress(campModel: Model, def: WildConfig.Camp)
	if campModel:FindFirstChild("Lair") then
		return
	end
	local lair: CampLairConfig.Lair = Cfg.Camps[def.Id] or { Theme = "Forest", Story = { "Den" }, LeaderYaw = 290 }
	local m = Instance.new("Model")
	m.Name = "Lair"
	local ctx: Ctx = { m = m, g = def.Position, rng = Random.new(#def.Id * 131 + 7), def = def, lair = lair }
	rebuildCampsite(ctx, campModel, lair.Theme)
	dais(ctx, campModel)
	for _, story in lair.Story do
		local build = Stories[story]
		if build then
			local ok, err = pcall(build, ctx)
			if not ok then
				warn(`CampLairs: story {story} failed at {def.Id}: {err}`)
			end
		else
			warn(`CampLairs: unknown story "{story}" for camp {def.Id}`)
		end
	end
	m.Parent = campModel -- parent last: one replication burst, WorldPerf picks up the parts
end

-- WorldZonesService scatters crystals (as close as 15 studs to a camp centre), basalt pillars and
-- dead trees at random: clear the ones standing inside a lair (Studio 1.12: red slabs leaning into
-- Cinder Nest / Magma Throne). Same names WorldDiscoveryService clears at its landmarks.
local CLEARABLE =
	{ Pine = true, BurntTree = true, Rock = true, RockCap = true, Crystal = true, Basalt = true, Vent = true }

local function clearZoneProps()
	local zones = workspace:FindFirstChild("WorldZones")
	if not zones then
		return
	end
	local removed = 0
	for _, zoneFolder in zones:GetChildren() do
		for _, child in zoneFolder:GetChildren() do
			if CLEARABLE[child.Name] then
				local pos = if child:IsA("Model")
					then child:GetPivot().Position
					elseif child:IsA("BasePart") then child.Position
					else nil
				if pos then
					for _, def in WildConfig.Camps do
						if
							Vector3.new(pos.X - def.Position.X, 0, pos.Z - def.Position.Z).Magnitude
							< Cfg.MaxRadius + 3
						then
							child:Destroy()
							removed += 1
							break
						end
					end
				end
			end
		end
	end
	if removed > 0 then
		print(`[CampLairs] cleared {removed} zone props from the camp lairs`)
	end
end

function CampLairs.start()
	clearZoneProps()
	local folder = workspace:FindFirstChild(WildConfig.FolderName)
	if not folder then
		warn("CampLairs: no WildLands folder (start after WildService)")
		return
	end
	for _, def in WildConfig.Camps do
		local campModel = folder:FindFirstChild(def.Id)
		if campModel and campModel:IsA("Model") then
			dress(campModel, def)
		end
	end
end

return CampLairs
