--!strict
-- Stage 2 creature "dressing" (Nir 24.11): low-poly pieces built in code and welded onto a creature
-- (horns, spikes, shields, crowns, glow) so each stage 2 slot reads as its own creature while it still
-- wears its stage 1 cousin's model (ModelSwapConfig.CreatureVisualOf). LOOK ONLY: nothing here
-- collides, is queried, has mass or changes the hit box. When ARI / NOVA deliver a real model for a
-- slot (ServerStorage.Models.Creatures.<slot>), set that slot's Enabled to false.
--
-- Every size and offset is a FRACTION of the creature's BodySize (x right, y up, z FORWARD), measured
-- from the body centre, so the pieces scale with the body. Rotation in degrees (x, y, z).
-- BOB PLACEHOLDER look, tune in Studio.

export type Piece = {
	Shape: "Block" | "Wedge" | "Ball" | "Cylinder",
	Size: Vector3, -- x BodySize
	Offset: Vector3, -- x BodySize (z forward)
	Rotation: Vector3?, -- degrees
	Color: Color3,
	Material: Enum.Material?, -- default SmoothPlastic
	Mirror: boolean?, -- also place a copy mirrored on the other side (x -> -x)
}

export type Dressing = {
	Enabled: boolean,
	Pieces: { Piece },
	-- Optional glow (a PointLight on the body). Kept to a few slots: lights cost on phones.
	Light: { Color: Color3, Range: number, Brightness: number }?,
	-- Only when the place has no real model for this slot (a greybox body). The model wins.
	OnlyWithoutModel: boolean?,
}

local EMBER = Color3.fromRGB(255, 120, 40)
local IRON = Color3.fromRGB(70, 70, 78)
local GOLD = Color3.fromRGB(240, 200, 90)
local BONE = Color3.fromRGB(215, 205, 180)

local CreatureDressingConfig = {
	Enabled = true, -- master switch
	Slots = {
		W4 = { -- Swooper (1.12, Secre 3): an ice-feathered shell over the bare purple greybox flyer, so
			-- the Frozen Spire flyers stop reading as floating pills. Places with a real W4 model keep it.
			Enabled = true,
			OnlyWithoutModel = true,
			Pieces = {
				{ -- feathered body shell (covers the body box)
					Shape = "Ball",
					Size = Vector3.new(1.3, 1.08, 1.3),
					Offset = Vector3.new(0, 0, 0),
					Color = Color3.fromRGB(205, 232, 250),
					Material = Enum.Material.Ice,
				},
				{ -- hood over the head
					Shape = "Ball",
					Size = Vector3.new(1.05, 0.47, 1.1),
					Offset = Vector3.new(0, 0.5, 0.05),
					Color = Color3.fromRGB(225, 242, 255),
					Material = Enum.Material.Ice,
				},
				{ -- beak
					Shape = "Wedge",
					Size = Vector3.new(0.22, 0.1, 0.4),
					Offset = Vector3.new(0, 0.47, 0.6),
					Color = Color3.fromRGB(60, 105, 165),
				},
				{ -- glowing eyes
					Shape = "Ball",
					Size = Vector3.new(0.14, 0.055, 0.14),
					Offset = Vector3.new(0.2, 0.55, 0.48),
					Color = Color3.fromRGB(120, 230, 255),
					Material = Enum.Material.Neon,
					Mirror = true,
				},
				{ -- ice crest
					Shape = "Wedge",
					Size = Vector3.new(0.08, 0.22, 0.45),
					Offset = Vector3.new(0, 0.78, 0),
					Color = Color3.fromRGB(150, 210, 250),
					Material = Enum.Material.Ice,
				},
				{ -- wings
					Shape = "Wedge",
					Size = Vector3.new(0.1, 0.45, 1.4),
					Offset = Vector3.new(0.95, 0.15, -0.05),
					Rotation = Vector3.new(0, 0, -65),
					Color = Color3.fromRGB(150, 205, 245),
					Material = Enum.Material.Ice,
					Mirror = true,
				},
				{ -- tail fan
					Shape = "Wedge",
					Size = Vector3.new(0.45, 0.08, 0.55),
					Offset = Vector3.new(0, -0.38, -0.62),
					Rotation = Vector3.new(180, 0, 0),
					Color = Color3.fromRGB(150, 205, 245),
					Material = Enum.Material.Ice,
				},
			},
			Light = { Color = Color3.fromRGB(140, 220, 255), Range = 6, Brightness = 0.6 },
		},
		W11 = { -- ember swarm: a row of glowing back spikes
			Enabled = true,
			Pieces = {
				{
					Shape = "Wedge",
					Size = Vector3.new(0.18, 0.45, 0.25),
					Offset = Vector3.new(0, 0.6, 0.15),
					Color = EMBER,
					Material = Enum.Material.Neon,
				},
				{
					Shape = "Wedge",
					Size = Vector3.new(0.18, 0.38, 0.22),
					Offset = Vector3.new(0, 0.56, -0.1),
					Color = EMBER,
					Material = Enum.Material.Neon,
				},
				{
					Shape = "Wedge",
					Size = Vector3.new(0.18, 0.3, 0.2),
					Offset = Vector3.new(0, 0.52, -0.32),
					Color = EMBER,
					Material = Enum.Material.Neon,
				},
			},
		},
		W12 = { -- shield spitter: a tall iron plate in front (the guard you have to get around)
			Enabled = true,
			Pieces = {
				{
					Shape = "Block",
					Size = Vector3.new(1.1, 0.9, 0.08),
					Offset = Vector3.new(0, 0.05, 0.58),
					Rotation = Vector3.new(-10, 0, 0),
					Color = IRON,
					Material = Enum.Material.Metal,
				},
				{
					Shape = "Block",
					Size = Vector3.new(0.7, 0.08, 0.1),
					Offset = Vector3.new(0, 0.3, 0.62),
					Rotation = Vector3.new(-10, 0, 0),
					Color = Color3.fromRGB(70, 200, 180),
					Material = Enum.Material.Neon,
				},
			},
		},
		W13 = { -- leaping charger: long forward horns and a back fin
			Enabled = true,
			Pieces = {
				{
					Shape = "Wedge",
					Size = Vector3.new(0.12, 0.2, 0.5),
					Offset = Vector3.new(0.3, 0.35, 0.6),
					Rotation = Vector3.new(0, 0, 0),
					Color = BONE,
					Mirror = true,
				},
				{
					Shape = "Wedge",
					Size = Vector3.new(0.08, 0.35, 0.5),
					Offset = Vector3.new(0, 0.6, -0.15),
					Color = Color3.fromRGB(230, 150, 40),
					Material = Enum.Material.Neon,
				},
			},
		},
		W14 = { -- storm flyer: blade wings that glow blue
			Enabled = true,
			Pieces = {
				{
					Shape = "Wedge",
					Size = Vector3.new(0.08, 0.5, 1.2),
					Offset = Vector3.new(0.9, 0.2, -0.1),
					Rotation = Vector3.new(0, 0, -70),
					Color = Color3.fromRGB(120, 170, 255),
					Material = Enum.Material.Neon,
					Mirror = true,
				},
			},
			Light = { Color = Color3.fromRGB(120, 170, 255), Range = 8, Brightness = 1 },
		},
		W15 = { -- juggernaut: shoulder plates and a battering ram
			Enabled = true,
			Pieces = {
				{
					Shape = "Ball",
					Size = Vector3.new(0.45, 0.45, 0.3),
					Offset = Vector3.new(0.5, 0.45, 0.2),
					Color = IRON,
					Material = Enum.Material.Metal,
					Mirror = true,
				},
				{
					Shape = "Block",
					Size = Vector3.new(0.8, 0.5, 0.12),
					Offset = Vector3.new(0, 0, 0.55),
					Color = IRON,
					Material = Enum.Material.Metal,
				},
				{
					Shape = "Wedge",
					Size = Vector3.new(0.15, 0.25, 0.25),
					Offset = Vector3.new(0.25, 0.05, 0.68),
					Color = BONE,
					Mirror = true,
				},
			},
		},
		W16 = { -- warden: a floating gold halo (the one to kill first)
			Enabled = true,
			Pieces = {
				{
					Shape = "Cylinder",
					Size = Vector3.new(0.9, 0.06, 0.9),
					Offset = Vector3.new(0, 0.85, 0),
					Color = GOLD,
					Material = Enum.Material.Neon,
				},
				{
					Shape = "Ball",
					Size = Vector3.new(0.22, 0.22, 0.22),
					Offset = Vector3.new(0, 0.2, 0.52),
					Color = GOLD,
					Material = Enum.Material.Neon,
				},
			},
			Light = { Color = GOLD, Range = 10, Brightness = 1.2 },
		},
		W17 = { -- crusher: huge stone fists
			Enabled = true,
			Pieces = {
				{
					Shape = "Ball",
					Size = Vector3.new(0.45, 0.4, 0.55),
					Offset = Vector3.new(0.6, -0.1, 0.45),
					Color = Color3.fromRGB(90, 100, 96),
					Material = Enum.Material.Slate,
					Mirror = true,
				},
			},
		},
		W18 = { -- champion: a spiked crown and a red cape
			Enabled = true,
			Pieces = {
				{
					Shape = "Wedge",
					Size = Vector3.new(0.08, 0.5, 0.12),
					Offset = Vector3.new(0.18, 0.75, 0.3),
					Color = GOLD,
					Material = Enum.Material.Neon,
					Mirror = true,
				},
				{
					Shape = "Wedge",
					Size = Vector3.new(0.08, 0.65, 0.12),
					Offset = Vector3.new(0, 0.82, 0.3),
					Color = GOLD,
					Material = Enum.Material.Neon,
				},
				{
					Shape = "Block",
					Size = Vector3.new(0.7, 0.06, 0.8),
					Offset = Vector3.new(0, 0.52, -0.35),
					Rotation = Vector3.new(15, 0, 0),
					Color = Color3.fromRGB(150, 20, 40),
					Material = Enum.Material.Fabric,
				},
			},
		},
		W19 = { -- the stage 2 boss: a burning crown, shoulder horns, red glow
			Enabled = true,
			Pieces = {
				{
					Shape = "Wedge",
					Size = Vector3.new(0.06, 0.35, 0.08),
					Offset = Vector3.new(0.22, 0.65, 0.2),
					Color = Color3.fromRGB(255, 70, 40),
					Material = Enum.Material.Neon,
					Mirror = true,
				},
				{
					Shape = "Wedge",
					Size = Vector3.new(0.06, 0.45, 0.08),
					Offset = Vector3.new(0, 0.7, 0.22),
					Color = Color3.fromRGB(255, 70, 40),
					Material = Enum.Material.Neon,
				},
				{
					Shape = "Wedge",
					Size = Vector3.new(0.1, 0.4, 0.15),
					Offset = Vector3.new(0.5, 0.55, 0),
					Rotation = Vector3.new(0, 0, -25),
					Color = BONE,
					Mirror = true,
				},
				{
					Shape = "Ball",
					Size = Vector3.new(0.3, 0.25, 0.3),
					Offset = Vector3.new(0.48, 0.35, 0),
					Color = Color3.fromRGB(60, 30, 26),
					Material = Enum.Material.Basalt,
					Mirror = true,
				},
			},
			Light = { Color = Color3.fromRGB(255, 70, 40), Range = 16, Brightness = 1.5 },
		},
		-- ── stage 3
		W20 = { -- ember bomb: a glowing core and a fuse
			Enabled = true,
			Pieces = {
				{
					Shape = "Ball",
					Size = Vector3.new(0.6, 0.6, 0.6),
					Offset = Vector3.new(0, 0.45, -0.1),
					Color = EMBER,
					Material = Enum.Material.Neon,
				},
				{
					Shape = "Cylinder",
					Size = Vector3.new(0.12, 0.35, 0.12),
					Offset = Vector3.new(0, 0.8, -0.1),
					Color = Color3.fromRGB(40, 30, 30),
				},
			},
			Light = { Color = EMBER, Range = 7, Brightness = 1 },
		},
		W21 = { -- mender: a green halo and a staff gem
			Enabled = true,
			Pieces = {
				{
					Shape = "Cylinder",
					Size = Vector3.new(0.9, 0.06, 0.9),
					Offset = Vector3.new(0, 0.8, 0),
					Color = Color3.fromRGB(90, 230, 120),
					Material = Enum.Material.Neon,
				},
			},
			Light = { Color = Color3.fromRGB(90, 230, 120), Range = 10, Brightness = 1 },
		},
		W22 = { -- shade: dark smoke wisps (purple blades)
			Enabled = true,
			Pieces = {
				{
					Shape = "Wedge",
					Size = Vector3.new(0.08, 0.6, 0.5),
					Offset = Vector3.new(0.45, 0.4, -0.2),
					Rotation = Vector3.new(0, 0, -30),
					Color = Color3.fromRGB(150, 80, 255),
					Material = Enum.Material.Neon,
					Mirror = true,
				},
			},
		},
		W23 = { -- mortar: a barrel on its back
			Enabled = true,
			Pieces = {
				{
					Shape = "Cylinder",
					Size = Vector3.new(0.4, 0.6, 0.4),
					Offset = Vector3.new(0, 0.7, -0.15),
					Rotation = Vector3.new(-30, 0, 0),
					Color = IRON,
					Material = Enum.Material.Metal,
				},
				{
					Shape = "Ball",
					Size = Vector3.new(0.25, 0.25, 0.25),
					Offset = Vector3.new(0, 1.0, -0.05),
					Color = Color3.fromRGB(255, 60, 40),
					Material = Enum.Material.Neon,
				},
			},
		},
		W24 = { -- bulwark: a tower shield as wide as it is
			Enabled = true,
			Pieces = {
				{
					Shape = "Block",
					Size = Vector3.new(1.3, 1.2, 0.08),
					Offset = Vector3.new(0, 0.1, 0.58),
					Color = IRON,
					Material = Enum.Material.DiamondPlate,
				},
				{
					Shape = "Block",
					Size = Vector3.new(0.12, 1.0, 0.1),
					Offset = Vector3.new(0, 0.1, 0.62),
					Color = GOLD,
					Material = Enum.Material.Neon,
				},
			},
		},
		W25 = { -- brood mother: egg sacs on the back
			Enabled = true,
			Pieces = {
				{
					Shape = "Ball",
					Size = Vector3.new(0.35, 0.35, 0.35),
					Offset = Vector3.new(0.25, 0.6, -0.25),
					Color = Color3.fromRGB(230, 140, 190),
					Material = Enum.Material.Neon,
					Mirror = true,
				},
				{
					Shape = "Ball",
					Size = Vector3.new(0.3, 0.3, 0.3),
					Offset = Vector3.new(0, 0.65, 0.05),
					Color = Color3.fromRGB(230, 140, 190),
					Material = Enum.Material.Neon,
				},
			},
		},
		W27 = { -- Ashblade: two blades on its back, a black crown
			Enabled = true,
			Pieces = {
				{
					Shape = "Wedge",
					Size = Vector3.new(0.06, 0.9, 0.15),
					Offset = Vector3.new(0.25, 0.55, -0.4),
					Rotation = Vector3.new(0, 0, -20),
					Color = Color3.fromRGB(220, 220, 230),
					Material = Enum.Material.Metal,
					Mirror = true,
				},
				{
					Shape = "Wedge",
					Size = Vector3.new(0.06, 0.3, 0.08),
					Offset = Vector3.new(0, 0.62, 0.2),
					Color = Color3.fromRGB(30, 30, 34),
					Material = Enum.Material.Metal,
				},
			},
		},
		W28 = { -- Cinder Seer: a burning orb above it
			Enabled = true,
			Pieces = {
				{
					Shape = "Ball",
					Size = Vector3.new(0.4, 0.4, 0.4),
					Offset = Vector3.new(0, 0.85, 0),
					Color = Color3.fromRGB(255, 140, 40),
					Material = Enum.Material.Neon,
				},
				{
					Shape = "Cylinder",
					Size = Vector3.new(0.8, 0.05, 0.8),
					Offset = Vector3.new(0, 0.6, 0),
					Color = Color3.fromRGB(255, 90, 30),
					Material = Enum.Material.Neon,
				},
			},
			Light = { Color = Color3.fromRGB(255, 120, 40), Range = 14, Brightness = 1.4 },
		},
	} :: { [string]: Dressing },
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end

deepFreeze(CreatureDressingConfig)

return CreatureDressingConfig
