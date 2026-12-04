--!strict
-- Wild lands looks (Nir 25.11): low-poly decorations, all plain parts (no assets, no uploads).
--   Creatures: forest skins for the camp creatures (WildService). They only dress the greybox body:
--     a place that has a real creature model (ModelSwap "Visual") keeps that model untouched.
--   Gear: visible pieces a player earns from the hunter's bounties (WildGearService), worn on the
--     R15 body parts.
-- Piece offsets are studs from the part they sit on (creatures: the body box centre; front = -Z,
-- top = +Y). Angles are degrees (X, Y, Z). All numbers are PROPOSALS: tune after a phone look.

export type Piece = {
	Shape: string, -- "Block" | "Ball" | "Wedge" | "Cylinder" (cylinders stand upright)
	Size: Vector3, -- Ball: X only; Cylinder: X = height, Y = diameter
	At: Vector3,
	Angles: Vector3?,
	Color: Color3,
	Material: Enum.Material?,
	Glow: boolean?, -- Neon, no shadow (eyes, gems)
}

export type CreatureLook = {
	Name: string, -- shown on the creature (model name) and in hints
	Body: Color3,
	BodyMaterial: Enum.Material?,
	Head: Color3,
	HideBody: boolean?, -- hide the greybox body and head: the pieces build the whole creature
	-- Optional real model (1.12, free CC0 / CC-BY meshes): ServerStorage.Models.Creatures.<Model>. In the
	-- wild only (the arena keeps its own W look). When the place has it, it replaces the greybox AND the
	-- pieces; when it is missing, the pieces are used as before.
	Model: string?,
	ModelSize: Vector3?, -- the box the model fits in (studs); nil = ModelSwapConfig.CreatureVisualSize / BodySize
	Pieces: { Piece },
}

export type Gear = {
	Name: string, -- player-facing
	Attach: string, -- R15 part name: "UpperTorso" | "Head"
	Pieces: { Piece },
}

local C = Color3.fromRGB
local V = Vector3.new
local BONE = C(232, 224, 200)
local MOSS = C(84, 126, 52)

local function pairX(piece: Piece): { Piece }
	local left = table.clone(piece)
	left.At = V(-piece.At.X, piece.At.Y, piece.At.Z)
	if piece.Angles then
		left.Angles = V(piece.Angles.X, -piece.Angles.Y, -piece.Angles.Z)
	end
	return { piece, left }
end

local function join(...: { Piece }): { Piece }
	local out: { Piece } = {}
	for _, list in { ... } do
		for _, piece in list do
			table.insert(out, piece)
		end
	end
	return out
end

local function legs(size: Vector3, x: number, y: number, zs: { number }, color: Color3): { Piece }
	local out: { Piece } = {}
	for _, z in zs do
		for _, piece in pairX({ Shape = "Block", Size = size, At = V(x, y, z), Color = color }) do
			table.insert(out, piece)
		end
	end
	return out
end

local function eyes(size: number, x: number, y: number, z: number, color: Color3): { Piece }
	return pairX({ Shape = "Ball", Size = V(size, size, size), At = V(x, y, z), Color = color, Glow = true })
end

local WildLooksConfig = {
	Creatures = {
		W1 = { -- biter -> thornfang wolf
			Name = "Thornfang",
			Model = "Thornfang",
			ModelSize = V(2, 2.4, 3.6), -- wolf: a bit over the hit box so it reads at phone size
			Body = C(78, 84, 70),
			Head = C(62, 66, 56),
			Pieces = join(
				legs(V(0.4, 0.4, 0.4), 0.55, -0.95, { -0.8, 0.8 }, C(52, 56, 46)),
				pairX({ Shape = "Wedge", Size = V(0.15, 0.45, 0.35), At = V(0.3, 1.45, -0.6), Color = C(62, 66, 56) }),
				pairX({
					Shape = "Wedge",
					Size = V(0.12, 0.3, 0.12),
					At = V(0.18, 0.45, -1.2),
					Angles = V(0, 0, 180),
					Color = BONE,
				}),
				eyes(0.18, 0.22, 0.95, -1.15, C(255, 214, 80)),
				{
					{
						Shape = "Block",
						Size = V(0.3, 0.3, 1),
						At = V(0, 0.5, 1.5),
						Angles = V(30, 0, 0),
						Color = C(62, 66, 56),
					},
					{ Shape = "Wedge", Size = V(0.1, 0.4, 0.5), At = V(0, 0.95, -0.3), Color = MOSS },
					{ Shape = "Wedge", Size = V(0.1, 0.4, 0.5), At = V(0, 0.95, 0.35), Color = MOSS },
				}
			),
		},
		W2 = { -- spitter -> bog toad
			Name = "Bog Toad",
			Model = "BogToad",
			ModelSize = V(2.6, 2.4, 2.6), -- the W2 hit box is thin: a toad fitted into it came out ~1.5 studs
			Body = C(86, 104, 52),
			Head = C(70, 90, 44),
			Pieces = join(
				legs(V(0.5, 0.4, 0.7), 0.8, -0.75, { -0.6, 0.6 }, C(70, 90, 44)),
				pairX({ Shape = "Ball", Size = V(0.5, 0.5, 0.5), At = V(0.35, 1.55, -0.75), Color = C(200, 190, 80) }),
				eyes(0.22, 0.35, 1.6, -0.98, C(30, 30, 20)),
				{
					{ Shape = "Ball", Size = V(0.8, 0.8, 0.8), At = V(0, 0.2, -1.1), Color = C(214, 200, 120) },
					{ Shape = "Ball", Size = V(0.3, 0.3, 0.3), At = V(0.5, 0.6, 0.3), Color = C(60, 78, 40) },
					{ Shape = "Ball", Size = V(0.3, 0.3, 0.3), At = V(-0.45, 0.7, 0.6), Color = C(60, 78, 40) },
					{ Shape = "Ball", Size = V(0.3, 0.3, 0.3), At = V(0.2, 0.9, 0.8), Color = C(60, 78, 40) },
				}
			),
		},
		W3 = { -- charger -> bark boar
			Name = "Bark Boar",
			Body = C(110, 76, 48),
			BodyMaterial = Enum.Material.Wood,
			Head = C(92, 62, 40),
			Pieces = join(
				legs(V(0.55, 0.5, 0.55), 0.8, -1.3, { -1.1, 1.1 }, C(72, 50, 34)),
				pairX({
					Shape = "Wedge",
					Size = V(0.2, 0.7, 0.2),
					At = V(0.45, 0.9, -1.75),
					Angles = V(-30, 0, 0),
					Color = BONE,
				}),
				eyes(0.2, 0.4, 1.45, -1.5, C(255, 70, 50)),
				{
					{ Shape = "Block", Size = V(0.7, 0.5, 0.4), At = V(0, 1.0, -1.65), Color = C(150, 110, 90) },
					{ Shape = "Wedge", Size = V(0.3, 0.6, 0.8), At = V(0, 1.45, -0.6), Color = MOSS },
					{ Shape = "Wedge", Size = V(0.3, 0.6, 0.8), At = V(0, 1.45, 0.2), Color = MOSS },
					{ Shape = "Wedge", Size = V(0.3, 0.5, 0.8), At = V(0, 1.4, 1.0), Color = MOSS },
				}
			),
		},
		W4 = { -- flyer -> Swooper (Frozen Spire, 1.12 Secre 3): an ice bird; the name matches its Book entry.
			-- The upright greybox is hidden: the pieces build a level bird body with spread wings.
			Name = "Swooper",
			-- 4.12: a real rigged ice raptor (hyper3d-lowpoly, bird rig) with code wing beats (WildMotion
			-- "Bird"). Flyers fit by X/Z: about a 7-stud wingspan. Without the model: the pieces below.
			Model = "Swooper",
			ModelSize = V(7, 3.2, 3.1),
			Body = C(160, 205, 240),
			Head = C(225, 242, 255),
			HideBody = true,
			Pieces = join(
				pairX({ -- spread wings
					Shape = "Wedge",
					Size = V(0.12, 0.7, 2.0),
					At = V(1.15, 0.55, 0.1),
					Angles = V(0, 0, -75),
					Color = C(150, 205, 245),
					Material = Enum.Material.Ice,
				}),
				pairX({ Shape = "Ball", Size = V(0.16, 0.16, 0.16), At = V(0.25, 0.85, -1.35), Color = C(20, 40, 70) }),
				{
					{ Shape = "Block", Size = V(1.0, 0.9, 1.8), At = V(0, 0.3, 0), Color = C(160, 205, 240) }, -- body
					{ Shape = "Block", Size = V(0.8, 0.12, 1.4), At = V(0, -0.2, -0.05), Color = C(235, 245, 255) }, -- belly
					{ Shape = "Block", Size = V(0.75, 0.7, 0.75), At = V(0, 0.75, -1.15), Color = C(225, 242, 255) }, -- head
					{ Shape = "Wedge", Size = V(0.25, 0.2, 0.5), At = V(0, 0.65, -1.75), Color = C(60, 105, 165) }, -- beak
					{
						Shape = "Wedge",
						Size = V(0.1, 0.4, 0.6),
						At = V(0, 1.25, -1.05),
						Color = C(150, 210, 250),
						Material = Enum.Material.Ice,
					}, -- crest
					{
						Shape = "Wedge",
						Size = V(0.8, 0.1, 0.9),
						At = V(0, 0.4, 1.3),
						Angles = V(180, 0, 0),
						Color = C(150, 205, 245),
						Material = Enum.Material.Ice,
					}, -- tail fan
				}
			),
		},
		W5 = { -- splitter -> rot crawler
			Name = "Rot Crawler",
			Model = "RotCrawler",
			ModelSize = V(2.8, 2.6, 2.8), -- round blob: fitted by its width, so give it a wide box
			Body = C(110, 80, 110),
			Head = C(90, 60, 90),
			Pieces = join(
				legs(V(0.3, 0.4, 0.3), 0.55, -0.95, { -1, 0, 1 }, C(70, 50, 70)),
				eyes(0.18, 0.3, 1.0, -1.45, C(140, 255, 90)),
				{
					{ Shape = "Cylinder", Size = V(0.35, 1.6, 1.6), At = V(0, 1.05, 0.5), Color = C(170, 60, 60) },
					{ Shape = "Cylinder", Size = V(0.3, 1, 1), At = V(0, 1.7, -0.8), Color = C(170, 60, 60) },
					{ Shape = "Ball", Size = V(0.25, 0.25, 0.25), At = V(0.4, 1.25, 0.3), Color = BONE },
					{ Shape = "Ball", Size = V(0.25, 0.25, 0.25), At = V(-0.3, 1.25, 0.8), Color = BONE },
					{ Shape = "Ball", Size = V(0.25, 0.25, 0.25), At = V(0.1, 1.25, 1.0), Color = BONE },
				}
			),
		},
		W5Half = {
			Name = "Rot Sprout",
			Model = "RotSprout",
			ModelSize = V(1.7, 1.6, 1.7),
			Body = C(110, 80, 110),
			Head = C(90, 60, 90),
			Pieces = join(eyes(0.15, 0.22, 0.9, -0.75, C(140, 255, 90)), {
				{ Shape = "Cylinder", Size = V(0.3, 1.2, 1.2), At = V(0, 0.95, 0.1), Color = C(170, 60, 60) },
			}),
		},
		W8 = { -- buffer -> lava warder (Magma Throne, 1.12 Secre 3): a hunched basalt golem with lava cracks and
			-- a fire bowl on its back. The crate-shaped greybox is hidden; the pieces build the body.
			-- No glowing eyes: small Neon balls bloom into a yellow blob (Studio 1.12).
			Name = "Warder", -- matches its Legends Book entry
			Body = C(46, 36, 34),
			BodyMaterial = Enum.Material.Basalt,
			Head = C(58, 42, 36),
			HideBody = true,
			Pieces = join(
				pairX({ -- legs
					Shape = "Block",
					Size = V(0.75, 1.0, 0.75),
					At = V(0.6, -1.1, 0.1),
					Color = C(40, 31, 30),
					Material = Enum.Material.Basalt,
				}),
				pairX({ -- arms hanging forward
					Shape = "Block",
					Size = V(0.6, 1.7, 0.6),
					At = V(1.45, -0.15, -0.3),
					Angles = V(-15, 0, 0),
					Color = C(46, 36, 34),
					Material = Enum.Material.Basalt,
				}),
				pairX({ -- shoulder rocks
					Shape = "Ball",
					Size = V(1.0, 1.0, 1.0),
					At = V(1.3, 0.95, 0),
					Color = C(55, 42, 40),
					Material = Enum.Material.Basalt,
				}),
				pairX({ -- horns
					Shape = "Wedge",
					Size = V(0.3, 0.9, 0.4),
					At = V(0.45, 2.0, -0.6),
					Angles = V(0, 0, -25),
					Color = C(30, 25, 25),
				}),
				pairX({ -- lava cracks
					Shape = "Block",
					Size = V(0.12, 1.3, 0.06),
					At = V(0.45, 0.3, -0.83),
					Angles = V(0, 0, 15),
					Color = C(255, 110, 30),
					Glow = true,
				}),
				{
					{
						Shape = "Block",
						Size = V(2.2, 1.8, 1.6),
						At = V(0, 0.3, 0),
						Angles = V(12, 0, 0),
						Color = C(46, 36, 34),
						Material = Enum.Material.Basalt,
					}, -- hunched torso
					{
						Shape = "Block",
						Size = V(1.0, 0.85, 1.0),
						At = V(0, 1.45, -0.75),
						Color = C(58, 42, 36),
						Material = Enum.Material.Basalt,
					}, -- head
					{
						Shape = "Block",
						Size = V(0.7, 0.12, 0.06),
						At = V(0, 1.55, -1.26),
						Color = C(255, 110, 30),
						Glow = true,
					}, -- eye slit
					{ Shape = "Cylinder", Size = V(0.4, 1.1, 1.1), At = V(0, 1.4, 0.75), Color = C(60, 40, 35) }, -- fire bowl
					{
						Shape = "Ball",
						Size = V(0.45, 0.45, 0.45),
						At = V(0, 1.65, 0.75),
						Color = C(200, 70, 30),
					}, -- embers (no Neon: Bloom made a dome)
				}
			),
		},
		W9 = { -- elite -> moss brute
			Name = "Moss Brute",
			Body = C(80, 84, 78),
			BodyMaterial = Enum.Material.Slate,
			Head = C(66, 70, 64),
			Pieces = join(
				legs(V(0.8, 0.9, 0.8), 1.7, -0.4, { -1.2 }, C(66, 70, 64)),
				legs(V(0.8, 0.9, 0.8), 1.5, -0.5, { 1.2 }, C(66, 70, 64)),
				pairX({
					Shape = "Wedge",
					Size = V(0.35, 1.2, 0.5),
					At = V(0.7, 2.1, -0.7),
					Angles = V(0, 0, -20),
					Color = BONE,
				}),
				eyes(0.35, 0.5, 1.5, -1.55, C(140, 255, 90)),
				{
					{
						Shape = "Block",
						Size = V(2.4, 0.4, 2.2),
						At = V(0, 0.85, 0.4),
						Color = MOSS,
						Material = Enum.Material.Grass,
					},
					{ Shape = "Ball", Size = V(0.8, 0.8, 0.8), At = V(0.8, 1.0, 1.2), Color = C(98, 94, 90) },
					{ Shape = "Ball", Size = V(0.8, 0.8, 0.8), At = V(-0.9, 1.0, 0.9), Color = C(98, 94, 90) },
				}
			),
		},
	} :: { [string]: CreatureLook },

	Gear = {
		FangNecklace = {
			Name = "Fang Necklace",
			Attach = "UpperTorso",
			-- a V of cord resting on the collar (two angled halves), fangs hanging at the bottom of the V
			Pieces = {
				{
					Shape = "Block",
					Size = V(0.7, 0.1, 0.1),
					At = V(-0.3, 0.6, -0.5),
					Angles = V(0, 0, -28),
					Color = C(72, 50, 34),
				},
				{
					Shape = "Block",
					Size = V(0.7, 0.1, 0.1),
					At = V(0.3, 0.6, -0.5),
					Angles = V(0, 0, 28),
					Color = C(72, 50, 34),
				},
				{
					Shape = "Wedge",
					Size = V(0.13, 0.3, 0.1),
					At = V(-0.2, 0.36, -0.52),
					Angles = V(0, 0, 165),
					Color = BONE,
				},
				{
					Shape = "Wedge",
					Size = V(0.15, 0.38, 0.1),
					At = V(0, 0.27, -0.52),
					Angles = V(0, 0, 180),
					Color = BONE,
				},
				{
					Shape = "Wedge",
					Size = V(0.13, 0.3, 0.1),
					At = V(0.2, 0.36, -0.52),
					Angles = V(0, 0, 195),
					Color = BONE,
				},
			},
		},
		TuskPauldrons = {
			Name = "Tusk Pauldrons",
			Attach = "UpperTorso",
			Pieces = join(
				pairX({
					Shape = "Block",
					Size = V(0.9, 0.35, 1.1),
					At = V(1.05, 0.75, 0),
					Angles = V(0, 0, -15),
					Color = C(110, 76, 48),
					Material = Enum.Material.Wood,
				}),
				pairX({ Shape = "Wedge", Size = V(0.18, 0.6, 0.18), At = V(1.2, 1.15, -0.2), Color = BONE })
			),
		},
		NightCape = {
			Name = "Night Cape",
			Attach = "UpperTorso",
			Pieces = {
				{
					Shape = "Block",
					Size = V(1.7, 2.6, 0.12),
					At = V(0, -0.55, 0.62),
					Angles = V(8, 0, 0),
					Color = C(34, 38, 70),
					Material = Enum.Material.Fabric,
				},
				{ Shape = "Block", Size = V(1.8, 0.25, 0.4), At = V(0, 0.75, 0.45), Color = C(60, 64, 100) },
			},
		},
		-- The main story's last reward (StoryConfig, chapter 6): stone shoulder guards with the
		-- Wardens' green glow, and a short sash down the back. Sits clear of the Night Cape.
		WardenMantle = {
			Name = "Warden's Mantle",
			Attach = "UpperTorso",
			Pieces = join(
				pairX({
					Shape = "Block",
					Size = V(1, 0.4, 1.15),
					At = V(1.05, 0.82, 0),
					Angles = V(0, 0, -18),
					Color = C(120, 124, 132),
					Material = Enum.Material.Slate,
				}),
				pairX({
					Shape = "Block",
					Size = V(0.95, 0.12, 0.16),
					At = V(1.08, 1.04, -0.5),
					Angles = V(0, 0, -18),
					Color = C(110, 255, 140),
					Glow = true,
				}),
				{
					{
						Shape = "Ball",
						Size = V(0.32, 0.32, 0.32),
						At = V(0, 0.55, -0.58),
						Color = C(110, 255, 140),
						Glow = true,
					},
					{
						Shape = "Block",
						Size = V(0.5, 1.9, 0.1),
						At = V(0.35, -0.2, 0.8),
						Angles = V(6, 0, -6),
						Color = C(46, 92, 60),
						Material = Enum.Material.Fabric,
					},
				}
			),
		},
		BruteCrown = {
			Name = "Brute Crown",
			Attach = "Head",
			Pieces = {
				{
					Shape = "Cylinder",
					Size = V(0.3, 1.35, 1.35),
					At = V(0, 0.55, 0),
					Color = C(214, 170, 62),
					Material = Enum.Material.Metal,
				},
				{ Shape = "Wedge", Size = V(0.2, 0.45, 0.2), At = V(0, 0.9, -0.6), Color = C(214, 170, 62) },
				{
					Shape = "Wedge",
					Size = V(0.2, 0.45, 0.2),
					At = V(0.55, 0.9, -0.2),
					Angles = V(0, -70, 0),
					Color = C(214, 170, 62),
				},
				{
					Shape = "Wedge",
					Size = V(0.2, 0.45, 0.2),
					At = V(-0.55, 0.9, -0.2),
					Angles = V(0, 70, 0),
					Color = C(214, 170, 62),
				},
				{
					Shape = "Wedge",
					Size = V(0.2, 0.45, 0.2),
					At = V(0.35, 0.9, 0.5),
					Angles = V(0, -150, 0),
					Color = C(214, 170, 62),
				},
				{
					Shape = "Wedge",
					Size = V(0.2, 0.45, 0.2),
					At = V(-0.35, 0.9, 0.5),
					Angles = V(0, 150, 0),
					Color = C(214, 170, 62),
				},
				{
					Shape = "Ball",
					Size = V(0.25, 0.25, 0.25),
					At = V(0, 0.55, -0.68),
					Color = C(140, 255, 90),
					Glow = true,
				},
			},
		},
	} :: { [string]: Gear },
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end

deepFreeze(WildLooksConfig)
return WildLooksConfig
