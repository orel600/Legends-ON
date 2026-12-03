--!strict
-- Code-built looks for the loot gear (GearLootConfig, thread "Gauche 5"). Every piece is a Model
-- with an invisible PrimaryPart "Handle" = its pivot, built at HERO size (head 0.75 across, chest
-- plate 1.5 wide); GearWorn scales it per body. Few parts per piece (phone), no shadows, visual only.
--   worn(id, item): Helmet (pivot = head centre), Armor (chest centre), Cape (top edge = hinge),
--                   Amulet (the pendant).
--   held(id, item): Weapon (pivot = grip, blade along +Y) and Shield (pivot = centre, front -Z,
--                   the inner face at z = 0 so it never sinks into the back).
-- Silhouette = the base (horns, wings, crown points, fur collar...); the tier sets materials,
-- colours, Neon trim (Epic+) and sparkles (Legendary). Look numbers: GearLootConfig.TierLooks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GearConfig = require(ReplicatedStorage.Shared.Config.GearConfig)
local GearLootConfig = require(ReplicatedStorage.Shared.Config.GearLootConfig)

type Item = GearConfig.Item
type TierLook = GearLootConfig.TierLook

local GearLootLooks = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local R = math.rad
local M = Enum.Material

local H = 0.75 -- hero head
-- Cloth is smooth: Roblox's Fabric texture read as bark / planks at drop size (Asta 3, 2.12)
local CLOTH = M.SmoothPlastic
local BONE = Color3.fromRGB(235, 225, 200)
local LEATHER = Color3.fromRGB(96, 66, 42)

local function visual(p: BasePart)
	p.Anchored = false
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
end

local function newModel(id: string): Model
	local model = Instance.new("Model")
	model.Name = id
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.one * 0.2
	handle.Transparency = 1
	visual(handle)
	handle.CFrame = CFrame.identity
	handle.Parent = model
	model.PrimaryPart = handle
	return model
end

local function part(
	model: Model,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	visual(p)
	p.Parent = model
	return p
end

-- an ellipsoid (a sphere mesh fills the part's box)
-- a round dome / hood: a Ball part (no SpecialMesh, so Model:ScaleTo scales it exactly once).
-- Its diameter = the box's width; the extra height / depth of `size` is ignored.
local function egg(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	return part(model, name, Vector3.one * size.X, cf, color, material, Enum.PartType.Ball)
end

local function wedge(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	visual(p)
	p.Parent = model
	return p
end

-- A flat triangle pointing up (+Y of `cf`), base `w` wide on cf's X, `h` tall, `t` thick (Z).
-- `cf` = the middle of the base. Two mirrored wedges.
local function spike(
	model: Model,
	name: string,
	cf: CFrame,
	w: number,
	h: number,
	t: number,
	color: Color3,
	mat: Enum.Material
)
	wedge(model, name, V3(t, h, w / 2), cf * CF(w / 4, h / 2, 0) * ANG(0, R(-90), 0), color, mat)
	wedge(model, name, V3(t, h, w / 2), cf * CF(-w / 4, h / 2, 0) * ANG(0, R(90), 0), color, mat)
end

local function gemMat(look: TierLook): Enum.Material
	return if look.GemNeon then M.Neon else M.Glass
end

-- trim of low tiers is wood / cloth; Epic+ trim is Neon
local function trimColor(look: TierLook): Color3
	return look.Trim
end

local function sparkle(host: BasePart, color: Color3)
	local a = Instance.new("Attachment")
	a.Name = "LootSparkle"
	a.Parent = host
	local e = Instance.new("ParticleEmitter")
	e.Name = "LootSparkle"
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.Rate = 3
	e.Lifetime = NumberRange.new(0.6, 1)
	e.Speed = NumberRange.new(0.3, 0.8)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0) })
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Parent = a
end

local function lookOf(item: Item): TierLook
	return GearLootConfig.TierLooks[item.Rarity] or GearLootConfig.TierLooks.Common
end

-- ===== Helmets (pivot = head centre) =====

local function dome(model: Model, look: TierLook, color: Color3?, material: Enum.Material?): Part
	return egg(
		model,
		"Dome",
		V3(1.12 * H, 0.8 * H, 1.16 * H),
		CF(0, 0.3 * H, 0.04 * H),
		color or look.Metal,
		material or look.MetalMaterial
	)
end

local function browBand(model: Model, look: TierLook)
	-- a ring of 3 plates round the brow: front + two sides
	local t = trimColor(look)
	part(model, "Brow", V3(0.95 * H, 0.13 * H, 0.12 * H), CF(0, 0.08 * H, -0.5 * H), t, look.TrimMaterial)
	for _, x in { -1, 1 } do
		part(model, "Band", V3(0.12 * H, 0.13 * H, 0.8 * H), CF(x * 0.53 * H, 0.08 * H, 0.04 * H), t, look.TrimMaterial)
	end
end

local function frontGem(model: Model, look: TierLook, y: number, z: number, size: number, color: Color3?)
	if look.Rank >= 2 then
		part(model, "Gem", V3(size, size, size * 0.6), CF(0, y, z) * ANG(0, 0, R(45)), color or look.Gem, gemMat(look))
	end
end

local helmets: { [string]: (Model, Item, TierLook) -> BasePart } = {}

helmets.Cap = function(model, _item, look)
	local top = dome(model, look, if look.Rank <= 2 then LEATHER:Lerp(look.Cloth, 0.4) else look.Cloth, CLOTH)
	part(
		model,
		"Visor",
		V3(0.75 * H, 0.05, 0.32 * H),
		CF(0, 0.12 * H, -0.62 * H) * ANG(R(-12), 0, 0),
		look.Trim,
		look.TrimMaterial
	)
	-- a band round the head (a flat cylinder: its axis is X, turned upright)
	part(
		model,
		"Band",
		V3(0.1 * H, 1.16 * H, 1.16 * H),
		CF(0, 0.12 * H, 0.04 * H) * ANG(0, 0, R(90)),
		look.Trim,
		look.TrimMaterial,
		Enum.PartType.Cylinder
	)
	if look.Rank >= 3 then
		-- a feather: the scout's mark
		spike(
			model,
			"Feather",
			CF(0.4 * H, 0.45 * H, 0.15 * H) * ANG(R(-25), 0, R(-20)),
			0.18 * H,
			0.9 * H,
			0.04,
			look.Gem,
			gemMat(look)
		)
	end
	return top
end

helmets.Nasal = function(model, _item, look)
	local top = dome(model, look)
	browBand(model, look)
	part(model, "Nasal", V3(0.12 * H, 0.42 * H, 0.08 * H), CF(0, -0.1 * H, -0.57 * H), look.Trim, look.TrimMaterial)
	if look.Rank >= 3 then
		-- a crest along the top, front to back
		part(model, "Crest", V3(0.08 * H, 0.22 * H, 0.95 * H), CF(0, 0.72 * H, 0.05 * H), look.Trim, look.TrimMaterial)
	end
	frontGem(model, look, 0.12 * H, -0.58 * H, 0.14 * H)
	return top
end

helmets.Horned = function(model, _item, look)
	local top = dome(model, look)
	browBand(model, look)
	local horn = if look.Rank <= 2 then BONE elseif look.Rank == 5 then look.Metal else BONE:Lerp(look.Metal, 0.5)
	local tip = if look.Rank >= 4 then look.Trim else horn
	local reach = 0.55 + look.Rank * 0.08 -- bigger horns on better tiers
	for _, x in { -1, 1 } do
		local base = CF(x * 0.5 * H, 0.35 * H, 0) * ANG(0, 0, R(-x * 70))
		spike(model, "Horn", base, 0.3 * H, reach * H, 0.22 * H, horn, M.SmoothPlastic)
		local bend = base * CF(0, reach * H * 0.85, 0) * ANG(0, 0, R(x * 75))
		spike(
			model,
			"HornTip",
			bend,
			0.16 * H,
			0.45 * reach * H,
			0.14 * H,
			tip,
			if look.Rank >= 4 then look.TrimMaterial else M.SmoothPlastic
		)
	end
	frontGem(model, look, 0.12 * H, -0.58 * H, 0.14 * H)
	return top
end

helmets.Winged = function(model, _item, look)
	local top = dome(model, look)
	browBand(model, look)
	local wing = if look.Rank <= 2 then Color3.fromRGB(235, 232, 225) else look.Trim
	local mat = if look.Rank <= 2 then M.SmoothPlastic else look.TrimMaterial
	for _, x in { -1, 1 } do
		for i = 0, 2 do
			local cf = CF(x * (0.56 * H), (0.25 + i * 0.12) * H, (0.05 + i * 0.12) * H)
				* ANG(R(-30 - i * 12), 0, R(-x * (55 - i * 8)))
			spike(model, "Feather", cf, 0.2 * H, (0.75 - i * 0.12) * H, 0.05, wing, mat)
		end
	end
	frontGem(model, look, 0.12 * H, -0.58 * H, 0.14 * H)
	return top
end

helmets.Crown = function(model, _item, look)
	-- a circlet with points, no dome: the hair / head shows
	local metal = if look.Rank == 1 then Color3.fromRGB(110, 82, 52) else look.Metal
	local mat = if look.Rank == 1 then M.Wood else look.MetalMaterial
	local band = part(
		model,
		"Band",
		V3(0.16 * H, 1.1 * H, 1.1 * H),
		CF(0, 0.32 * H, 0) * ANG(0, 0, R(90)),
		metal,
		mat,
		Enum.PartType.Cylinder
	)
	local points = 4 + look.Rank
	for i = 1, points do
		local a = (i - 1) / points * math.pi * 2
		local height = if i == 1 then 0.42 * H else 0.28 * H
		spike(
			model,
			"Point",
			CF(0, 0.38 * H, 0) * ANG(0, a, 0) * CF(0, 0, -0.53 * H),
			0.2 * H,
			height,
			0.05,
			metal,
			mat
		)
	end
	frontGem(model, look, 0.36 * H, -0.57 * H, 0.16 * H)
	if look.Rank >= 4 then
		for _, x in { -1, 1 } do
			part(
				model,
				"SideGem",
				V3(0.09 * H, 0.09 * H, 0.06),
				CF(x * 0.3 * H, 0.33 * H, -0.47 * H) * ANG(0, R(x * 30), R(45)),
				look.Gem,
				gemMat(look)
			)
		end
	end
	return band
end

helmets.Hood = function(model, _item, look)
	local cloth = look.Cloth
	local top = egg(model, "Hood", V3(1.28 * H, 1.12 * H, 1.3 * H), CF(0, 0.2 * H, 0.2 * H), cloth, CLOTH)
	-- the pointed back + a drape over the neck
	spike(model, "Point", CF(0, 0.55 * H, 0.62 * H) * ANG(R(-60), 0, 0), 0.5 * H, 0.55 * H, 0.2 * H, cloth, CLOTH)
	part(model, "Drape", V3(0.95 * H, 0.6 * H, 0.18 * H), CF(0, -0.42 * H, 0.5 * H), cloth, CLOTH)
	-- the rim round the face
	part(
		model,
		"Rim",
		V3(1.05 * H, 0.1 * H, 0.1 * H),
		CF(0, 0.5 * H, -0.42 * H) * ANG(R(-20), 0, 0),
		look.Trim,
		look.TrimMaterial
	)
	frontGem(model, look, 0.5 * H, -0.47 * H, 0.13 * H)
	return top
end

-- ===== Chest armor (pivot = chest centre; hero torso about 1.4 wide, 0.8 deep) =====

local armors: { [string]: (Model, Item, TierLook) -> BasePart } = {}

local function shell(model: Model, color: Color3, mat: Enum.Material, long: number?): Part
	local drop = long or 0
	-- 1.1 tall, a bit below the chest centre: clear of the chin (Asta 3, 01.12: 1.3 reached the mouth)
	local front = part(model, "Front", V3(1.45, 1.1 + drop, 0.24), CF(0, -0.1 - drop / 2, -0.4), color, mat)
	part(model, "Back", V3(1.4, 1.08 + drop, 0.2), CF(0, -0.08 - drop / 2, 0.41), color, mat)
	return front
end

local function pauldrons(model: Model, look: TierLook, size: number, color: Color3?, mat: Enum.Material?)
	for _, x in { -1, 1 } do
		local pad = CF(x * 0.88, 0.38, 0) * ANG(0, 0, R(-x * 22))
		part(
			model,
			"Pauldron",
			V3(0.62 * size, 0.3 * size, 0.92 * size),
			pad,
			color or look.Metal,
			mat or look.MetalMaterial
		)
		if look.Rank >= 4 then
			part(
				model,
				"PauldronTrim",
				V3(0.64 * size, 0.06, 0.94 * size),
				pad * CF(0, -0.15 * size, 0),
				look.Trim,
				look.TrimMaterial
			)
		end
	end
end

local function belt(model: Model, look: TierLook, y: number)
	part(model, "Belt", V3(1.5, 0.16, 0.9), CF(0, y, 0), LEATHER, CLOTH)
	part(
		model,
		"Buckle",
		V3(0.24, 0.2, 0.06),
		CF(0, y, -0.47),
		look.Trim,
		if look.Rank >= 3 then look.TrimMaterial else M.Metal
	)
end

armors.Vest = function(model, _item, look)
	local front = shell(model, look.Cloth, CLOTH)
	local shade = look.Cloth:Lerp(Color3.new(0, 0, 0), 0.25)
	-- the back hugs the body: narrower than the front (a full-width back read as a board, Asta 3 2.12)
	local back = model:FindFirstChild("Back") :: BasePart?
	if back then
		back.Size = V3(1.2, back.Size.Y, back.Size.Z)
		-- a touch further out so the torso doesn't show through on a twist or a run (Asta 3, 2.12)
		back.CFrame = back.CFrame * CF(0, 0, 0.05)
	end
	-- slim sides join front and back, set in so nothing sticks out wider than the body
	for _, x in { -1, 1 } do
		part(model, "Side", V3(0.16, 1.0, 0.74), CF(x * 0.62, -0.12, 0.02) * ANG(0, R(x * 8), 0), look.Cloth, CLOTH)
		-- flat shoulder straps hugging the top, front to back
		part(model, "Strap", V3(0.26, 0.08, 0.9), CF(x * 0.46, 0.47, 0), look.Trim, look.TrimMaterial)
	end
	-- the back the player sees most: same seams as the front plus a centre seam
	for i = 0, 1 do
		part(model, "BackPad", V3(1.16, 0.06, 0.05), CF(0, 0.08 - i * 0.28, 0.58), look.Trim, look.TrimMaterial)
	end
	part(model, "BackSeam", V3(0.06, 0.96, 0.04), CF(0, -0.08, 0.58), shade, CLOTH)
	-- a back hem below the panel, flared out a little: the lower torso turns under the vest on a run and
	-- most of all on the Archer's bow shot, and its back corner poked out low on the back (playtest 3.12)
	-- Asta 3 measured (#143): torso back up to z 0.645 at y -0.35..-0.65 on the bow shot, left leg
	-- to z 0.69 at y -0.85 on a run. Thin band, outer face ~0.69 (live-tested at 0.18 thick, clean over
	-- 29 frames), with a trim line on top so it reads as a lower band, not a plate.
	local hem = CF(0, -0.55, 0.65) * ANG(R(-6), 0, 0)
	part(model, "BackHem", V3(1.26, 0.5, 0.08), hem, look.Cloth, CLOTH)
	part(model, "BackHemTrim", V3(1.26, 0.06, 0.05), hem * CF(0, 0.22, 0.035), look.Trim, look.TrimMaterial)
	-- a dark neck opening with a trim edge
	part(model, "Neck", V3(0.5, 0.26, 0.05), CF(0, 0.34, -0.53), shade, CLOTH)
	for _, x in { -1, 1 } do
		part(
			model,
			"NeckEdge",
			V3(0.07, 0.34, 0.06),
			CF(x * 0.27, 0.32, -0.54) * ANG(0, 0, R(x * 18)),
			look.Trim,
			look.TrimMaterial
		)
	end
	-- padded rows
	for i = 0, 1 do
		part(model, "Pad", V3(1.4, 0.06, 0.05), CF(0, 0.08 - i * 0.28, -0.53), look.Trim, look.TrimMaterial)
	end
	belt(model, look, -0.52)
	frontGem(model, look, -0.06, -0.54, 0.16)
	return front
end

-- The vest's closed back (#139, #143) for the other shell() armours that leave it open (Asta 3, 3.12:
-- Scale and Chain were a bare board from behind, open at the sides, with the sweater poking out low on
-- the back and below the panel). Same numbers as the vest: a narrower back set out a touch, slim sides,
-- and the measured back hem with a trim line.
local function closedBack(model: Model, look: TierLook, color: Color3, mat: Enum.Material)
	local back = model:FindFirstChild("Back") :: BasePart?
	if back then
		back.Size = V3(1.2, back.Size.Y, back.Size.Z)
		back.CFrame = back.CFrame * CF(0, 0, 0.05)
	end
	for _, x in { -1, 1 } do
		part(model, "Side", V3(0.16, 1.0, 0.74), CF(x * 0.62, -0.12, 0.02) * ANG(0, R(x * 8), 0), color, mat)
	end
	local hem = CF(0, -0.55, 0.65) * ANG(R(-6), 0, 0)
	part(model, "BackHem", V3(1.26, 0.5, 0.08), hem, color, mat)
	part(model, "BackHemTrim", V3(1.26, 0.06, 0.05), hem * CF(0, 0.22, 0.035), look.Trim, look.TrimMaterial)
end

armors.Chain = function(model, _item, look)
	local front = shell(model, look.Metal, M.DiamondPlate)
	part(model, "Collar", V3(1.0, 0.18, 0.95), CF(0, 0.66, 0), look.Trim, look.TrimMaterial)
	belt(model, look, -0.55)
	closedBack(model, look, look.Metal, M.DiamondPlate)
	pauldrons(model, look, 0.8, look.Metal, M.DiamondPlate)
	return front
end

armors.Scale = function(model, _item, look)
	local body = look.Metal:Lerp(look.Cloth, 0.3)
	local front = shell(model, body, look.MetalMaterial)
	local scale = look.Metal:Lerp(look.Gem, 0.35)
	for row = 0, 2 do
		for col = -2, 2 do
			local x = col * 0.27 + (if row % 2 == 1 then 0.135 else 0)
			if math.abs(x) < 0.66 then
				local cf = CF(x, 0.38 - row * 0.32, -0.54) * ANG(0, 0, R(180))
				spike(model, "Scale", cf, 0.26, 0.3, 0.05, scale, look.MetalMaterial)
			end
		end
	end
	closedBack(model, look, body, look.MetalMaterial)
	-- the back the player sees most: the front's scale rows (the hem below takes the third row's place);
	-- columns inside the narrower back (1.2 wide)
	for row = 0, 1 do
		for col = -2, 2 do
			local x = col * 0.27 + (if row % 2 == 1 then 0.135 else 0)
			if math.abs(x) < 0.56 then
				local cf = CF(x, 0.38 - row * 0.32, 0.59) * ANG(0, R(180), 0) * ANG(0, 0, R(180))
				spike(model, "BackScale", cf, 0.26, 0.3, 0.05, scale, look.MetalMaterial)
			end
		end
	end
	pauldrons(model, look, 0.85)
	return front
end

armors.Plate = function(model, _item, look)
	local front = shell(model, look.Metal, look.MetalMaterial)
	-- a ridge down the middle and a raised breast plate
	part(
		model,
		"Breast",
		V3(1.1, 0.7, 0.1),
		CF(0, 0.25, -0.56),
		look.Metal:Lerp(Color3.new(1, 1, 1), 0.08),
		look.MetalMaterial
	)
	part(model, "Ridge", V3(0.08, 1.1, 0.06), CF(0, 0, -0.62), look.Trim, look.TrimMaterial)
	pauldrons(model, look, 1.15)
	if look.Rank >= 3 then
		part(model, "Heart", V3(0.24, 0.24, 0.1), CF(0, 0.3, -0.64) * ANG(0, 0, R(45)), look.Gem, gemMat(look))
	end
	if look.Rank >= 4 then
		for _, x in { -1, 1 } do
			part(model, "Edge", V3(0.05, 1.2, 0.05), CF(x * 0.7, 0, -0.53), look.Trim, look.TrimMaterial)
		end
	end
	belt(model, look, -0.56)
	return front
end

armors.Robe = function(model, _item, look)
	local front = shell(model, look.Cloth, CLOTH, 0.45)
	-- a sash across the chest and a high collar
	part(model, "Sash", V3(0.22, 1.7, 0.05), CF(0, 0.05, -0.54) * ANG(0, 0, R(32)), look.Trim, look.TrimMaterial)
	part(model, "Collar", V3(1.1, 0.24, 1.0), CF(0, 0.66, 0.02), look.Trim, look.TrimMaterial)
	frontGem(model, look, 0.5, -0.56, 0.18)
	if look.Rank >= 4 then
		-- star dots on the robe
		for i, p in { V3(-0.45, -0.25, 0), V3(0.4, -0.5, 0), V3(-0.25, -0.75, 0), V3(0.5, 0.1, 0) } do
			part(model, `Star{i}`, V3(0.08, 0.08, 0.04), CF(p.X, p.Y, -0.53) * ANG(0, 0, R(45)), look.Gem, M.Neon)
		end
	end
	return front
end

-- ===== Capes (pivot = top edge; hangs down, behind the hero at +Z) =====

local capes: { [string]: (Model, Item, TierLook) -> BasePart } = {}
local CAPE_H = 3.1
local CAPE_W = 1.5

local function cloth(model: Model, look: TierLook, h: number?): Part
	local height = h or CAPE_H
	local c = part(model, "Cloth", V3(CAPE_W, height, 0.08), CF(0, -height / 2, 0.05), look.Cloth, CLOTH)
	-- side drapes folded back and flaring out at the bottom: a cloak, not a flat board
	local shade = look.Cloth:Lerp(Color3.new(0, 0, 0), 0.22)
	for _, x in { -1, 1 } do
		part(
			model,
			"Drape",
			V3(0.42, height * 0.96, 0.07),
			CF(x * (CAPE_W / 2 + 0.1), -height / 2 - 0.02, 0.15) * ANG(0, R(-x * 32), 0) * ANG(0, 0, R(x * 7)),
			shade,
			CLOTH
		)
	end
	part(model, "Collar", V3(1.6, 0.22, 0.3), CF(0, -0.05, 0), look.Trim, look.TrimMaterial)
	return c
end

local function hem(model: Model, look: TierLook, h: number?)
	local height = h or CAPE_H
	part(model, "Hem", V3(CAPE_W + 0.02, 0.16, 0.1), CF(0, -height + 0.08, 0.05), look.Trim, look.TrimMaterial)
end

capes.Cloak = function(model, _item, look)
	local c = cloth(model, look)
	hem(model, look)
	for _, x in { -1, 1 } do
		part(model, "Clasp", V3(0.2, 0.2, 0.08), CF(x * 0.62, -0.08, -0.17) * ANG(0, 0, R(45)), look.Gem, gemMat(look))
	end
	return c
end

capes.Fur = function(model, _item, look)
	local c = cloth(model, look, CAPE_H * 0.9)
	local fur = if look.Rank == 1
		then Color3.fromRGB(150, 120, 90)
		elseif look.Rank == 2 then Color3.fromRGB(140, 140, 145)
		elseif look.Rank == 4 then Color3.fromRGB(40, 36, 44)
		elseif look.Rank == 5 then Color3.fromRGB(250, 228, 170)
		else Color3.fromRGB(240, 238, 232)
	for i = -2, 2 do
		local s = 0.42 - math.abs(i) * 0.04
		part(model, "Fur", V3(s, s, s), CF(i * 0.36, 0.02, 0.06), fur, CLOTH, Enum.PartType.Ball)
	end
	hem(model, look, CAPE_H * 0.9)
	return c
end

capes.Banner = function(model, _item, look)
	local c = cloth(model, look)
	hem(model, look)
	-- the crest: a diamond with a smaller one inside
	part(
		model,
		"Crest",
		V3(0.6, 0.6, 0.04),
		CF(0, -CAPE_H * 0.42, 0.1) * ANG(0, 0, R(45)),
		look.Trim,
		look.TrimMaterial
	)
	part(model, "Crest", V3(0.3, 0.3, 0.04), CF(0, -CAPE_H * 0.42, 0.13) * ANG(0, 0, R(45)), look.Gem, gemMat(look))
	return c
end

capes.Feather = function(model, _item, look)
	local c = cloth(model, look, CAPE_H * 0.85)
	local plume = if look.Rank == 5
		then look.Trim
		elseif look.Rank >= 3 then look.Cloth:Lerp(look.Gem, 0.5)
		else look.Cloth:Lerp(Color3.new(0, 0, 0), 0.25)
	-- a notched hem of long feathers pointing down
	for i = -2, 2 do
		spike(
			model,
			"Feather",
			CF(i * 0.3, -CAPE_H * 0.85 + 0.05, 0.08) * ANG(0, 0, R(180)),
			0.3,
			0.55,
			0.06,
			plume,
			if look.Rank >= 4 then look.TrimMaterial else CLOTH
		)
	end
	-- a feathered collar
	for i = -3, 3 do
		spike(model, "Collar", CF(i * 0.22, -0.1, -0.02) * ANG(R(20), 0, R(i * 10)), 0.22, 0.32, 0.05, plume, CLOTH)
	end
	return c
end

-- ===== Amulets (pivot = the pendant; a cord goes up to the neck) =====

local amulets: { [string]: (Model, Item, TierLook, Color3) -> BasePart } = {}

local function cord(model: Model, look: TierLook)
	local c = if look.Rank >= 3 then look.Metal else LEATHER
	for _, x in { -1, 1 } do
		part(model, "Cord", V3(0.04, 0.5, 0.04), CF(x * 0.13, 0.27, 0.02) * ANG(0, 0, R(x * 27)), c, M.SmoothPlastic)
	end
end

amulets.Tooth = function(model, _item, look, _element)
	cord(model, look)
	local tooth = if look.Rank >= 4 then look.Gem else BONE
	spike(
		model,
		"Tooth",
		CF(0, 0.05, 0) * ANG(0, 0, R(180)),
		0.16,
		0.34,
		0.07,
		tooth,
		if look.Rank >= 4 then M.Neon else M.SmoothPlastic
	)
	return part(model, "Cap", V3(0.14, 0.08, 0.08), CF(0, 0.07, 0), look.Metal, look.MetalMaterial)
end

amulets.Moon = function(model, _item, look, element)
	cord(model, look)
	local glow = element:Lerp(look.Gem, 0.3)
	-- a crescent: 5 small blocks on an arc
	local first: BasePart? = nil
	for i = -2, 2 do
		local a = R(i * 30)
		local p = part(
			model,
			"Moon",
			V3(0.08, 0.1, 0.05),
			CF(math.sin(a) * 0.12, -math.cos(a) * 0.12 + 0.02, 0) * ANG(0, 0, a),
			glow,
			gemMat(look)
		)
		first = first or p
	end
	return first :: BasePart
end

amulets.Sun = function(model, _item, look, element)
	cord(model, look)
	local disc = part(
		model,
		"Sun",
		V3(0.05, 0.22, 0.22),
		CF(0, -0.02, 0) * ANG(0, R(90), 0),
		look.Metal,
		look.MetalMaterial,
		Enum.PartType.Cylinder
	)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		spike(
			model,
			"Ray",
			CF(0, -0.02, 0) * ANG(0, 0, a) * CF(0, 0.1, 0),
			0.07,
			0.09,
			0.03,
			element,
			if look.GemNeon then M.Neon else M.SmoothPlastic
		)
	end
	part(model, "Core", V3(0.1, 0.1, 0.06), CF(0, -0.02, -0.03), look.Gem, gemMat(look), Enum.PartType.Ball)
	return disc
end

amulets.Heart = function(model, _item, look, element)
	cord(model, look)
	part(
		model,
		"Frame",
		V3(0.05, 0.26, 0.26),
		CF(0, -0.02, 0.01) * ANG(0, R(90), 0),
		look.Metal,
		look.MetalMaterial,
		Enum.PartType.Cylinder
	)
	return part(
		model,
		"Heart",
		V3(0.17, 0.17, 0.12),
		CF(0, -0.02, -0.03) * ANG(0, 0, R(45)),
		element:Lerp(look.Gem, 0.4),
		gemMat(look)
	)
end

-- ===== Held: weapons (Warrior's sword) and shields =====

local SWORD_L = 3.8

local function hilt(model: Model, look: TierLook, element: Color3, guardW: number): Part
	local grip = part(model, "Grip", V3(0.16, 0.7, 0.16), CF(0, 0, 0), LEATHER, CLOTH)
	part(model, "Pommel", V3(0.24, 0.24, 0.24), CF(0, -0.42, 0), look.Trim, look.TrimMaterial, Enum.PartType.Ball)
	part(model, "Guard", V3(guardW, 0.14, 0.22), CF(0, 0.4, 0), look.Metal, look.MetalMaterial)
	if look.Rank >= 2 then
		part(model, "GuardGem", V3(0.14, 0.14, 0.1), CF(0, 0.4, -0.1) * ANG(0, 0, R(45)), element, gemMat(look))
	end
	return grip
end

local function blade(
	model: Model,
	look: TierLook,
	w: number,
	from: number,
	to: number,
	t: number,
	color: Color3?,
	mat: Enum.Material?
)
	local len = to - from
	part(model, "Blade", V3(w, len, t), CF(0, from + len / 2, 0), color or look.Metal, mat or look.MetalMaterial)
	spike(model, "Tip", CF(0, to, 0), w, w * 1.3, t, color or look.Metal, mat or look.MetalMaterial)
end

local function edge(model: Model, look: TierLook, element: Color3, x: number, from: number, to: number)
	if look.Rank < 2 then
		return
	end
	part(
		model,
		"Edge",
		V3(0.05, to - from, 0.1),
		CF(x, (from + to) / 2, 0),
		element,
		if look.Rank >= 3 then M.Neon else M.SmoothPlastic
	)
end

local swords: { [string]: (Model, Item, TierLook, Color3) -> BasePart } = {}

swords.Flame = function(model, _item, look, element)
	local grip = hilt(model, look, element, 0.85)
	blade(model, look, 0.42, 0.47, SWORD_L - 0.6, 0.08)
	-- flame licks along both edges
	for i = 0, 3 do
		for _, x in { -1, 1 } do
			local y = 0.9 + i * 0.6
			spike(
				model,
				"Flame",
				CF(x * 0.22, y, 0) * ANG(0, 0, R(-x * 35)),
				0.16,
				0.3,
				0.06,
				element,
				if look.Rank >= 3 then M.Neon else M.SmoothPlastic
			)
		end
	end
	return grip
end

swords.Crystal = function(model, _item, look, element)
	local grip = hilt(model, look, element, 0.7)
	local ice = look.Metal:Lerp(element, 0.55)
	blade(model, look, 0.24, 0.47, SWORD_L - 0.35, 0.1, ice, if look.Rank >= 3 then M.Ice else look.MetalMaterial)
	for _, x in { -1, 1 } do
		spike(
			model,
			"Shard",
			CF(x * 0.3, 0.45, 0) * ANG(0, 0, R(-x * 40)),
			0.14,
			0.45,
			0.1,
			element,
			if look.Rank >= 3 then M.Neon else M.Ice
		)
	end
	edge(model, look, element, 0, 0.6, SWORD_L - 0.6)
	return grip
end

swords.Saber = function(model, _item, look, element)
	local grip = hilt(model, look, element, 0.75)
	-- a curved blade: 4 segments, each turned a little more
	local cf = CF(0, 0.47, 0)
	for _ = 1, 4 do
		local len = 0.78
		cf = cf * ANG(0, 0, R(-6))
		part(model, "Blade", V3(0.3, len, 0.07), cf * CF(0, len / 2, 0), look.Metal, look.MetalMaterial)
		if look.Rank >= 2 then
			part(
				model,
				"Edge",
				V3(0.05, len, 0.09),
				cf * CF(0.15, len / 2, 0),
				element,
				if look.Rank >= 3 then M.Neon else M.SmoothPlastic
			)
		end
		cf = cf * CF(0, len, 0)
	end
	spike(model, "Tip", cf * ANG(0, 0, R(-10)), 0.3, 0.4, 0.07, look.Metal, look.MetalMaterial)
	return grip
end

swords.Jagged = function(model, _item, look, element)
	local grip = hilt(model, look, element, 0.9)
	-- a lightning blade: zig-zag segments
	local y = 0.47
	for i = 1, 5 do
		local len = 0.62
		local x = if i % 2 == 0 then 0.08 else -0.08
		part(
			model,
			"Blade",
			V3(0.32, len, 0.08),
			CF(x, y + len / 2, 0) * ANG(0, 0, R(if i % 2 == 0 then -8 else 8)),
			look.Metal,
			look.MetalMaterial
		)
		y += len - 0.05
	end
	spike(model, "Tip", CF(0, y, 0), 0.32, 0.45, 0.08, look.Metal, look.MetalMaterial)
	edge(model, look, element, 0, 0.6, y - 0.1)
	return grip
end

swords.Serrated = function(model, _item, look, element)
	local grip = hilt(model, look, element, 0.8)
	blade(model, look, 0.34, 0.47, SWORD_L - 0.5, 0.08)
	-- teeth on one edge
	for i = 0, 5 do
		spike(
			model,
			"Tooth",
			CF(0.17, 0.75 + i * 0.42, 0) * ANG(0, 0, R(-70)),
			0.16,
			0.18,
			0.07,
			if look.Rank >= 2 then element else look.Metal,
			if look.Rank >= 3 then M.Neon else look.MetalMaterial
		)
	end
	return grip
end

swords.Cleaver = function(model, _item, look, element)
	local grip = hilt(model, look, element, 1.0)
	local top = SWORD_L - 0.4
	part(model, "Blade", V3(0.72, top - 0.47, 0.12), CF(0.06, (0.47 + top) / 2, 0), look.Metal, look.MetalMaterial)
	wedge(
		model,
		"Tip",
		V3(0.12, 0.35, 0.72),
		CF(0.06, top + 0.175, 0) * ANG(0, R(-90), 0),
		look.Metal,
		look.MetalMaterial
	)
	edge(model, look, element, 0.43, 0.6, top)
	if look.Rank >= 4 then
		part(model, "Rune", V3(0.16, 0.16, 0.14), CF(0.02, 1.4, 0) * ANG(0, 0, R(45)), element, M.Neon)
		part(model, "Rune", V3(0.16, 0.16, 0.14), CF(0.02, 2.2, 0) * ANG(0, 0, R(45)), element, M.Neon)
	end
	return grip
end

local shields: { [string]: (Model, Item, TierLook) -> BasePart } = {}
local SH_T = 0.2 -- board thickness; the board spans z -SH_T..0 (front = -Z)

local function boss(model: Model, look: TierLook, y: number, s: number)
	part(
		model,
		"Boss",
		V3(s, s, 0.14),
		CF(0, y, -SH_T - 0.05),
		look.Trim,
		if look.Rank >= 3 then look.TrimMaterial else M.Metal,
		Enum.PartType.Ball
	)
	if look.Rank >= 3 then
		part(
			model,
			"Gem",
			V3(s * 0.5, s * 0.5, 0.08),
			CF(0, y, -SH_T - 0.12) * ANG(0, 0, R(45)),
			look.Gem,
			gemMat(look)
		)
	end
end

local function board(look: TierLook): (Color3, Enum.Material)
	if look.Rank <= 2 then
		return Color3.fromRGB(130, 92, 56):Lerp(look.Cloth, 0.25), M.WoodPlanks
	end
	return look.Metal, look.MetalMaterial
end

shields.Round = function(model, _item, look)
	local c, m = board(look)
	local disc =
		part(model, "Board", V3(SH_T, 1.9, 1.9), CF(0, 0, -SH_T / 2) * ANG(0, R(90), 0), c, m, Enum.PartType.Cylinder)
	part(
		model,
		"Rim",
		V3(SH_T * 0.6, 2.05, 2.05),
		CF(0, 0, -SH_T * 0.3) * ANG(0, R(90), 0),
		look.Trim,
		look.TrimMaterial,
		Enum.PartType.Cylinder
	)
	boss(model, look, 0, 0.5)
	if look.Rank == 5 then
		for i = 0, 7 do
			spike(
				model,
				"Ray",
				CF(0, 0, -SH_T - 0.02) * ANG(0, 0, i / 8 * math.pi * 2) * CF(0, 0.35, 0),
				0.18,
				0.5,
				0.04,
				look.Gem,
				M.Neon
			)
		end
	end
	return disc
end

shields.Kite = function(model, _item, look)
	local c, m = board(look)
	local top = part(model, "Board", V3(1.5, 1.3, SH_T), CF(0, 0.45, -SH_T / 2), c, m)
	spike(model, "Point", CF(0, -0.2, -SH_T / 2) * ANG(0, 0, R(180)), 1.5, 1.2, SH_T, c, m)
	part(model, "Top", V3(1.58, 0.14, SH_T + 0.04), CF(0, 1.1, -SH_T / 2), look.Trim, look.TrimMaterial)
	part(model, "Stripe", V3(0.2, 2.2, 0.04), CF(0, 0.05, -SH_T - 0.02), look.Trim, look.TrimMaterial)
	boss(model, look, 0.45, 0.36)
	return top
end

shields.Tower = function(model, _item, look)
	local c, m = board(look)
	local main = part(model, "Board", V3(1.5, 2.4, SH_T), CF(0, 0, -SH_T / 2), c, m)
	for _, y in { -1.1, 0, 1.1 } do
		part(model, "Band", V3(1.56, 0.14, SH_T + 0.04), CF(0, y, -SH_T / 2), look.Trim, look.TrimMaterial)
	end
	for _, x in { -1, 1 } do
		part(model, "Side", V3(0.12, 2.42, SH_T + 0.04), CF(x * 0.74, 0, -SH_T / 2), look.Trim, look.TrimMaterial)
	end
	if look.Rank >= 3 then
		part(model, "Slit", V3(0.6, 0.12, 0.05), CF(0, 0.7, -SH_T - 0.02), look.Gem, gemMat(look))
	end
	return main
end

shields.Spiked = function(model, _item, look)
	local disc = shields.Round(model, _item, look)
	local spikes = 5 + look.Rank
	local col = if look.Rank <= 2 then BONE else look.Trim
	for i = 1, spikes do
		local a = (i - 1) / spikes * math.pi * 2
		spike(
			model,
			"Spike",
			CF(0, 0, -SH_T) * ANG(0, 0, a) * CF(0, 0.75, 0) * ANG(R(-80), 0, 0),
			0.16,
			0.42,
			0.16,
			col,
			if look.Rank >= 4 then look.TrimMaterial else M.SmoothPlastic
		)
	end
	spike(model, "Centre", CF(0, 0, -SH_T - 0.08) * ANG(R(-90), 0, 0), 0.3, 0.5, 0.3, col, M.SmoothPlastic)
	return disc
end

shields.Heater = function(model, _item, look)
	local c, m = board(look)
	local top = part(model, "Board", V3(1.7, 1.0, SH_T), CF(0, 0.55, -SH_T / 2), c, m)
	spike(model, "Point", CF(0, 0.05, -SH_T / 2) * ANG(0, 0, R(180)), 1.7, 1.1, SH_T, c, m)
	-- the crest: two halves in the tier cloth colour + an emblem
	part(model, "Field", V3(0.8, 0.95, 0.04), CF(-0.42, 0.55, -SH_T - 0.02), look.Cloth, CLOTH)
	part(
		model,
		"Emblem",
		V3(0.44, 0.44, 0.05),
		CF(0, 0.45, -SH_T - 0.04) * ANG(0, 0, R(45)),
		look.Trim,
		look.TrimMaterial
	)
	if look.Rank >= 3 then
		part(model, "Gem", V3(0.2, 0.2, 0.05), CF(0, 0.45, -SH_T - 0.08) * ANG(0, 0, R(45)), look.Gem, gemMat(look))
	end
	part(model, "Top", V3(1.78, 0.14, SH_T + 0.04), CF(0, 1.05, -SH_T / 2), look.Trim, look.TrimMaterial)
	return top
end

local function weldAll(model: Model)
	local handle = model.PrimaryPart :: BasePart
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= handle then
			local w = Instance.new("WeldConstraint")
			w.Part0 = handle
			w.Part1 = d
			w.Parent = d
		end
	end
end

local function elementOf(item: Item, look: TierLook): Color3
	local base = GearLootConfig.Bases[item.Base or ""]
	return if base and base.Element then base.Element else look.Gem
end

-- A worn piece (Helmet / Armor / Cape / Amulet), NOT welded (GearWorn welds it). nil = no look.
function GearLootLooks.worn(id: string, item: Item): Model?
	local look = lookOf(item)
	local shape = item.Shape or ""
	local model = newModel(id)
	local main: BasePart? = nil
	if item.Slot == "Helmet" and helmets[shape] then
		main = helmets[shape](model, item, look)
	elseif item.Slot == "Armor" and armors[shape] then
		main = armors[shape](model, item, look)
	elseif item.Slot == "Cape" and capes[shape] then
		main = capes[shape](model, item, look)
	elseif item.Slot == "Amulet" and amulets[shape] then
		main = amulets[shape](model, item, look, elementOf(item, look))
	end
	if not main then
		model:Destroy()
		return nil
	end
	if look.Sparkle and (item.Slot == "Helmet" or item.Slot == "Amulet") then
		sparkle(main, look.Gem)
	end
	return model
end

-- A held piece (Weapon = the Warrior's sword, Shield), welded, pivot as GearModels expects.
function GearLootLooks.held(id: string, item: Item): Model?
	local look = lookOf(item)
	local shape = item.Shape or ""
	local model = newModel(id)
	local main: BasePart? = nil
	if item.Slot == "Weapon" and swords[shape] then
		main = swords[shape](model, item, look, elementOf(item, look))
	elseif item.Slot == "Shield" and shields[shape] then
		main = shields[shape](model, item, look)
	end
	if not main then
		model:Destroy()
		return nil
	end
	if look.Sparkle and item.Slot == "Weapon" then
		sparkle(main, look.Gem)
	end
	if item.Slot == "Weapon" then
		-- built flat in X; in the hand that showed the edge to the camera (Asta 3, 01.12: "a thin
		-- skewer" from the front), so turn the blade a quarter round its length
		local turn = ANG(0, R(90), 0)
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d ~= model.PrimaryPart then
				d.CFrame = turn * d.CFrame
			end
		end
	end
	weldAll(model)
	return model
end

-- Any look for the ground drop / previews (rings: a small band with a stone). Welded.
function GearLootLooks.any(id: string, item: Item): Model?
	local held = GearLootLooks.held(id, item)
	if held then
		return held
	end
	local worn = GearLootLooks.worn(id, item)
	if worn then
		weldAll(worn)
		return worn
	end
	if item.Slot == "Ring" then
		local look = lookOf(item)
		local model = newModel(id)
		part(
			model,
			"Band",
			V3(0.08, 0.36, 0.36),
			CF(0, 0, 0) * ANG(0, 0, 0),
			look.Metal,
			look.MetalMaterial,
			Enum.PartType.Cylinder
		)
		part(
			model,
			"Stone",
			V3(0.14, 0.14, 0.14),
			CF(0, 0.2, 0) * ANG(0, 0, R(45)),
			elementOf(item, look),
			gemMat(look)
		)
		weldAll(model)
		return model
	end
	return nil
end

return GearLootLooks
