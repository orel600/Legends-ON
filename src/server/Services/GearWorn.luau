--!strict
-- Worn legend-set pieces (thread "Luck 5", 30.11): helmet, chest and cape that visibly change the
-- hero. GearService calls GearWorn.dress after every equip change and spawn.
--   * Rigged heroes (all 5 classes): each piece rides a rig Bone through a BoneMount proxy (the
--     same RigidConstraint path the weapons and the tank armour use), so it follows the animation.
--   * No rig: welded to the hidden R15 part (Head / UpperTorso).
--   * The cape hangs from a hinge Weld the client swings back as you move (CapeSway).
--   * Model: ServerStorage.Models.Gear.<id> (the MeshPart as imported, GearConfig.WornLooks).
--     No model yet = a plain stand-in built from parts in the set's colours, so it never breaks.
-- Everything goes in one Model (GearConfig.WornFolder) inside the character: CameraOptions hides
-- it in first person, and a re-dress destroys it whole. Visual only: no collision, no queries.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GearConfig = require(ReplicatedStorage.Shared.Config.GearConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local BoneMount = require(script.Parent.BoneMount)
local GearLootConfig = require(ReplicatedStorage.Shared.Config.GearLootConfig)
local GearLootLooks = require(ReplicatedStorage.Shared.GearLootLooks)

type Item = GearConfig.Item

local GearWorn = {}

local V3 = Vector3.new
local WORN_SLOTS = { "Helmet", "Armor", "Cape", "Amulet" } -- Amulet: loot only (thread "Gauche 5")
local FANG = Color3.fromRGB(230, 220, 195)

local function makeVisual(part: BasePart, anchored: boolean)
	part.Anchored = anchored
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
end

local function degrees(v: Vector3?): CFrame
	if not v then
		return CFrame.identity
	end
	return CFrame.Angles(math.rad(v.X), math.rad(v.Y), math.rad(v.Z))
end

-- ===== The piece itself (a Model with an invisible PrimaryPart "Handle" = its pivot) =====
-- Pivot: helmet and chest = their centre; cape = the middle of its top edge (the hinge).

local function newModel(id: string): (Model, Part)
	local model = Instance.new("Model")
	model.Name = id
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.one * 0.2
	handle.Transparency = 1
	handle.CastShadow = false
	makeVisual(handle, false)
	handle.CFrame = CFrame.identity
	handle.Parent = model
	model.PrimaryPart = handle
	return model, handle
end

local function block(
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
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.CastShadow = false -- phone: worn pieces never cast shadows
	makeVisual(p, false)
	p.Parent = model
	return p
end

local function wedge(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.CastShadow = false
	makeVisual(p, false)
	p.Parent = model
	return p
end

-- Plain stand-ins: few parts, each set keeps one silhouette cue (antlers, horns, ice crown, wings).
local function standIn(id: string, item: Item, set: GearConfig.Set?): Model
	local model, _ = newModel(id)
	local color = item.Color
	local accent = item.Accent or item.Color
	local glow = if set then set.Glow else accent
	local kind = item.Set or ""
	local size = GearConfig.WornSizes[item.Slot] or 1.5
	if item.Slot == "Helmet" then
		local w = size
		block(
			model,
			"Dome",
			V3(w * 0.72, w * 0.6, w * 0.72),
			CFrame.new(0, 0.05, 0.02),
			color,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball
		)
		block(
			model,
			"Brow",
			V3(w * 0.7, w * 0.14, w * 0.2),
			CFrame.new(0, -0.08, -w * 0.3),
			accent,
			Enum.Material.Metal
		)
		for _, x in { -1, 1 } do
			block(
				model,
				"Eye",
				V3(0.12, 0.08, 0.06),
				CFrame.new(x * w * 0.15, 0.05, -w * 0.37),
				glow,
				Enum.Material.Neon
			)
			if kind == "Gnarlhorn" then
				-- antlers: a tall beam out and up with one tine
				local base = CFrame.new(x * w * 0.3, w * 0.3, 0.05) * CFrame.Angles(0, 0, math.rad(-x * 35))
				block(
					model,
					"Antler",
					V3(0.14, w * 0.75, 0.14),
					base * CFrame.new(0, w * 0.35, 0),
					color,
					Enum.Material.SmoothPlastic
				)
				block(
					model,
					"Tine",
					V3(0.11, w * 0.35, 0.11),
					base
						* CFrame.new(0, w * 0.45, 0)
						* CFrame.Angles(0, 0, math.rad(x * 50))
						* CFrame.new(0, w * 0.15, 0),
					color,
					Enum.Material.SmoothPlastic
				)
			elseif kind == "Cindermaw" then
				-- horns swept back
				local base = CFrame.new(x * w * 0.3, w * 0.22, 0.05) * CFrame.Angles(math.rad(55), 0, math.rad(-x * 30))
				wedge(
					model,
					"Horn",
					V3(0.18, w * 0.55, 0.3),
					base * CFrame.new(0, w * 0.25, 0),
					color,
					Enum.Material.Slate
				)
				block(
					model,
					"Fang",
					V3(0.09, 0.3, 0.09),
					CFrame.new(x * w * 0.18, -0.25, -w * 0.36),
					FANG,
					Enum.Material.SmoothPlastic
				)
			elseif kind == "Warden" then
				-- small stone wings at the temples
				wedge(
					model,
					"Wing",
					V3(0.12, w * 0.4, w * 0.5),
					CFrame.new(x * w * 0.4, w * 0.12, 0.1) * CFrame.Angles(0, 0, math.rad(-x * 20)),
					color,
					Enum.Material.Slate
				)
			end
		end
		if kind == "Rimeclaw" then
			for i = -2, 2 do
				block(
					model,
					"Crystal",
					V3(0.14, 0.3 + (2 - math.abs(i)) * 0.12, 0.14),
					CFrame.new(i * w * 0.1, w * 0.36, 0) * CFrame.Angles(0, math.rad(45), math.rad(i * 8)),
					glow,
					Enum.Material.Ice
				)
			end
		elseif kind == "Warden" then
			block(model, "Crest", V3(w * 0.3, w * 0.4, w * 0.3), CFrame.new(0, w * 0.45, 0), color, Enum.Material.Slate)
		end
	elseif item.Slot == "Armor" then
		local w = size
		block(model, "Plate", V3(w * 0.72, w * 0.72, 0.3), CFrame.new(0, 0, -0.42), color, Enum.Material.Slate)
		block(model, "Back", V3(w * 0.7, w * 0.66, 0.2), CFrame.new(0, 0.03, 0.42), color, Enum.Material.Slate)
		block(
			model,
			"Heart",
			V3(0.36, 0.36, 0.12),
			CFrame.new(0, 0.12, -0.6),
			glow,
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		for _, x in { -1, 1 } do
			local pad = CFrame.new(x * w * 0.43, w * 0.32, 0) * CFrame.Angles(0, 0, math.rad(-x * 20))
			block(model, "Pauldron", V3(w * 0.32, 0.32, w * 0.42), pad, accent, Enum.Material.Metal)
			if kind == "Rimeclaw" and x < 0 then
				block(
					model,
					"IceCluster",
					V3(0.3, 0.9, 0.3),
					pad * CFrame.new(0, 0.45, 0) * CFrame.Angles(0, 0, math.rad(15)),
					glow,
					Enum.Material.Ice
				)
			elseif kind == "Cindermaw" or kind == "Gnarlhorn" then
				block(
					model,
					"Spike",
					V3(0.12, 0.45, 0.12),
					pad * CFrame.new(x * 0.15, 0.3, 0) * CFrame.Angles(0, 0, math.rad(-x * 30)),
					FANG,
					Enum.Material.SmoothPlastic
				)
			elseif kind == "Warden" then
				wedge(
					model,
					"Wing",
					V3(0.14, 0.7, 0.6),
					pad * CFrame.new(x * 0.1, 0.35, 0.1),
					color,
					Enum.Material.Slate
				)
			end
		end
	else -- Cape: hangs DOWN from its pivot (top edge), behind the hero (+Z)
		local h = size
		block(model, "Cloth", V3(1.5, h, 0.08), CFrame.new(0, -h / 2, 0.05), color, Enum.Material.Fabric)
		block(
			model,
			"Hem",
			V3(1.52, 0.18, 0.1),
			CFrame.new(0, -h + 0.09, 0.05),
			accent,
			if kind == "Cindermaw" then Enum.Material.Neon else Enum.Material.Fabric
		)
		block(model, "Collar", V3(1.6, 0.22, 0.3), CFrame.new(0, -0.05, 0), accent, Enum.Material.Fabric)
		if kind == "Warden" then
			block(
				model,
				"Crest",
				V3(0.6, 0.8, 0.04),
				CFrame.new(0, -h * 0.45, 0.1),
				accent,
				Enum.Material.SmoothPlastic
			)
		end
	end
	return model
end

local function source(id: string): Instance?
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	local folder = if root then root:FindFirstChild(GearConfig.ModelsFolder) else nil
	return if folder then folder:FindFirstChild(GearConfig.modelKey(id)) else nil
end

-- The imported model, turned, scaled and pivoted. nil = none imported.
local function fromImport(id: string, item: Item): Model?
	local found = source(id)
	if not found then
		return nil
	end
	local mesh = if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart", true)
	if not mesh then
		warn(`[GearWorn] {id}: found {found.ClassName} but no MeshPart in it; using the stand-in`)
		return nil
	end
	local look = GearConfig.WornLooks[GearConfig.modelKey(id)]
	local size = if look then look.Size else (GearConfig.WornSizes[item.Slot] or 1.5)
	local model, _ = newModel(id)
	local part = (mesh :: MeshPart):Clone()
	part.Name = "Mesh"
	for _, child in part:GetChildren() do
		if child:IsA("JointInstance") or child:IsA("WeldConstraint") then
			child:Destroy()
		end
	end
	-- phase 2 models are MeshParts with a TextureID (no SurfaceAppearance): MeshPart.Color tints them
	if item.Base and not part:FindFirstChildWhichIsA("SurfaceAppearance", true) then
		part.Color = GearLootConfig.ModelTint[item.Rarity] or Color3.new(1, 1, 1)
	end
	local turn = degrees(if look then look.RotationDegrees else nil)
	-- the turned box: its X width (helmet / chest) or Y height (cape) becomes `size`
	local turned = turn:VectorToWorldSpace(part.Size)
	local extent = if item.Slot == "Cape" then math.abs(turned.Y) else math.abs(turned.X)
	local scale = if extent > 0 then size / extent else 1
	part.Size *= scale
	local top = if item.Slot == "Cape" then math.abs(turned.Y) * scale / 2 else 0
	part.CFrame = CFrame.new(0, -top, 0) * turn -- capes hang below the hinge
	part.CastShadow = false
	makeVisual(part, false)
	part.Parent = model
	for _, d in part:GetDescendants() do
		if d:IsA("SurfaceAppearance") then
			-- The CreativeClaw GLBs are "unlit" exports: the importer turns their only texture into an
			-- emissive mask pointing at a missing asset, so the whole SurfaceAppearance fails (flat brown
			-- by day, white at night). Clearing the mask fixes it (Asta 3, 01.12); Emissive opts back in.
			pcall(function()
				(d :: any).EmissiveMaskContent = (Content :: any).none
			end)
			if item.Base then
				-- one model per base, five tiers: tint the texture by tier
				(d :: any).Color = GearLootConfig.ModelTint[item.Rarity] or Color3.new(1, 1, 1)
			end
			if look and look.Emissive then
				pcall(function()
					(d :: any).EmissiveStrength = look.Emissive
				end)
			end
		end
	end
	-- a tint only multiplies, so dark metal never turns gold: Legendary gets a soft gold wash on top
	-- (one Highlight per piece; the engine draws a limited number, extra ones just do not show)
	local wash = if item.Base then GearLootConfig.ModelWash[item.Rarity] else nil
	if wash then
		local highlight = Instance.new("Highlight")
		highlight.Name = "TierWash"
		CollectionService:AddTag(highlight, GearConfig.WashTag)
		highlight.FillColor = wash.Color
		highlight.FillTransparency = wash.FillTransparency
		highlight.OutlineTransparency = 1
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.Adornee = model
		highlight.Parent = model
	end
	return model
end

local function glowLight(model: Model, at: Vector3?, color: Color3, rarity: string)
	local handle = model.PrimaryPart
	if not handle then
		return
	end
	local a = Instance.new("Attachment")
	a.Name = "GearGlow"
	a.Position = at or Vector3.zero
	a.Parent = handle
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 5
	light.Brightness = if rarity == "Legendary" then 1.2 else 0.9
	light.Shadows = false
	light.Parent = a
end

-- A fresh, unanchored copy of the piece (imported model or stand-in), pivot at its Handle.
function GearWorn.piece(id: string): Model?
	local item = GearConfig.Items[id]
	if not item then
		return nil
	end
	local set = if item.Set then GearConfig.Sets[item.Set] else nil
	-- loot gear (thread "Gauche 5") is built in code by GearLootLooks unless a model was imported
	local model = fromImport(id, item)
		or (if item.Base then GearLootLooks.worn(id, item) else nil)
		or standIn(id, item, set)
	-- one soft light per set on the chest (the heart / eye): a single light per hero on phones
	if item.Slot == "Armor" and set then
		local look = GearConfig.WornLooks[GearConfig.modelKey(id)]
		glowLight(model, if look and look.GlowAt then look.GlowAt else V3(0, 0.1, -0.7), set.Glow, set.Rarity)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= model.PrimaryPart then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = model.PrimaryPart
			weld.Part1 = d
			weld.Parent = d
		end
	end
	return model
end

-- ===== On the hero =====

-- Rest pose of a slot's pivot: the anchor point in the hero's facing frame, scaled per class.
local function fitFor(kit: string?, slot: string, loot: boolean?): (number, Vector3)
	local fits = GearConfig.Fits[kit or ""] or GearConfig.Fits.Default
	if kit == nil then
		-- no hero body: the plain Roblox avatar (code-built loot pieces have their own avatar fit)
		fits = if loot then GearLootConfig.AvatarFits :: any else GearConfig.Fits.Avatar
	end
	local fit = fits[slot]
	local scale = if fit and fit.Scale then fit.Scale else 1
	local offset = if fit and fit.Offset then fit.Offset else Vector3.zero
	return scale, offset
end

local function scaleModel(model: Model, scale: number)
	if math.abs(scale - 1) > 1e-3 then
		model:ScaleTo(model:GetScale() * scale)
	end
end

local function visualOf(character: Model): Model?
	local visual = character:FindFirstChild(ModelSwapConfig.VisualName)
	if visual and visual:IsA("Model") and visual:GetAttribute(ModelSwapConfig.RiggedAttribute) == true then
		return visual
	end
	return nil
end

-- Puts one piece on the hero. Returns the proxy / host it is held by, or nil if skipped.
local function wearOne(character: Model, container: Model, id: string, item: Item, kit: string?)
	local anchor = GearConfig.Anchors[item.Slot]
	local root = character:FindFirstChild("HumanoidRootPart")
	if not anchor or not root or not root:IsA("BasePart") then
		return
	end
	local visual = visualOf(character)
	local bone = BoneMount.find(visual, anchor.Bone)
	if bone and GearConfig.HeroWearsImportedOnly and not source(id) then
		return -- a hero body wears real models only (no block stand-ins over Orel's characters)
	end
	local model = GearWorn.piece(id)
	if not model then
		return
	end
	-- on a hero body: that class's fit; on the plain avatar (no hero bodies in the place): Avatar
	local scale, nudge = fitFor(if bone then kit or "Default" else nil, item.Slot, item.Base ~= nil)
	local look = GearConfig.WornLooks[GearConfig.modelKey(id)]
	local extra = if look and look.Offset then look.Offset else Vector3.zero
	if not bone and look and look.AvatarOffset then
		extra += look.AvatarOffset
	end
	-- phase 2 pieces carry their own per-class fit: scale, and the TOTAL offset from the bone
	local classFit = if bone and look and look.ClassFits then look.ClassFits[kit or "Default"] else nil
	if classFit then
		scale = classFit.Scale
	end
	scaleModel(model, scale)
	if classFit and (classFit.ScaleX or classFit.ScaleZ) then
		local sx, sz = classFit.ScaleX or 1, classFit.ScaleZ or 1
		for _, d in model:GetDescendants() do
			if d:IsA("MeshPart") then
				d.Size *= Vector3.new(sx, 1, sz) -- width / depth only (a cape or a shell on a body)
			end
		end
	end
	local facing = root.CFrame.Rotation
	local rest: CFrame
	local host: BasePart?
	if bone then
		local offset = if classFit then classFit.Offset + extra else anchor.Offset * scale + nudge + extra
		rest = CFrame.new(bone.WorldPosition) * facing * CFrame.new(offset)
		host = BoneMount.mount(character, bone, rest, `WornProxy_{item.Slot}`, "Constraint")
	else
		local part = character:FindFirstChild(anchor.Part)
		if part and part:IsA("BasePart") then
			rest = CFrame.new(part.Position) * facing * CFrame.new(anchor.PartOffset * scale + nudge + extra)
			host = part
		else
			rest = root.CFrame
		end
	end
	if not host then
		model:Destroy()
		return
	end
	if host.Name == `WornProxy_{item.Slot}` then
		host.Parent = container -- destroyed with the container on the next dress
	end
	local handle = model.PrimaryPart :: BasePart
	model:PivotTo(rest)
	if item.Slot == "Cape" then
		-- a hinge the client swings (CapeSway): C0 = rest relative to the host, C1 = identity
		local hinge = Instance.new("Weld")
		hinge.Name = "CapeHinge"
		hinge.Part0 = host
		hinge.Part1 = handle
		hinge.C0 = host.CFrame:ToObjectSpace(rest)
		hinge:SetAttribute("RestC0", hinge.C0)
		hinge.Parent = handle
		CollectionService:AddTag(hinge, GearConfig.CapeTag)
	else
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = host
		weld.Part1 = handle
		weld.Parent = handle
	end
	model.Parent = container
end

-- Rebuilds the worn helmet / chest / cape. `ids` = slot -> equipped item id. Only legend-set
-- pieces are dressed here (old chest pieces keep GearService's plate look).
function GearWorn.dress(character: Model, ids: { [string]: string? }, kit: string?)
	local old = character:FindFirstChild(GearConfig.WornFolder)
	if old then
		old:Destroy()
	end
	local container = Instance.new("Model")
	container.Name = GearConfig.WornFolder
	local any = false
	for _, slot in WORN_SLOTS do
		local id = ids[slot]
		local item = if id then GearConfig.Items[id] else nil
		if id and item and (item.Set or item.Base) then
			wearOne(character, container, id, item, kit)
			any = true
		end
	end
	if any then
		container.Parent = character
	else
		container:Destroy()
	end
	-- the plain avatar's hair / hats hid most helmets (Asta 3, 01.12): hide them under a helmet
	local helmetId = ids.Helmet
	local helmet = if helmetId then GearConfig.Items[helmetId] else nil
	local hide = helmet ~= nil and (helmet.Set ~= nil or helmet.Base ~= nil) and visualOf(character) == nil
	for _, accessory in character:GetChildren() do
		if accessory:IsA("Accessory") then
			local kind = accessory.AccessoryType
			local onHead = kind == Enum.AccessoryType.Hair or kind == Enum.AccessoryType.Hat
			local handle = accessory:FindFirstChild("Handle")
			if onHead and handle and handle:IsA("BasePart") then
				local saved = handle:GetAttribute("GearHairT")
				if hide and saved == nil then
					handle:SetAttribute("GearHairT", handle.Transparency)
					handle.Transparency = 1
				elseif not hide and type(saved) == "number" then
					handle.Transparency = saved
					handle:SetAttribute("GearHairT", nil)
				end
			end
		end
	end
end

-- ===== On the Armory stand =====
-- A wooden mannequin the size of a 5.5-stud hero wearing the whole set, anchored. `base` = the
-- ground point, facing -Z. Uses the same anchors with a virtual skeleton (neck 0.85, chest 0.64).
function GearWorn.dressStand(parent: Instance, base: CFrame, setId: string): BasePart?
	local set = GearConfig.Sets[setId]
	if not set then
		return nil
	end
	local stand = Instance.new("Model")
	stand.Name = `Stand_{setId}`
	local wood = Color3.fromRGB(120, 88, 58)
	local function prop(name: string, size: Vector3, cf: CFrame, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = base * cf
		p.Color = wood
		p.Material = Enum.Material.Wood
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		if shape then
			p.Shape = shape
		end
		p.Parent = stand
		return p
	end
	local height = 5.5
	local neck = height * 0.85
	local chest = height * 0.64
	prop("Post", V3(0.3, chest, 0.3), CFrame.new(0, chest / 2, 0))
	local body = prop("Body", V3(1.3, 1.5, 0.7), CFrame.new(0, chest + 0.35, 0))
	prop("Head", V3(0.75, 0.8, 0.75), CFrame.new(0, neck + 0.42, 0), Enum.PartType.Ball)
	local bones = { Head = neck, UpperTorso = chest }
	for _, slot in WORN_SLOTS do
		local id = (set.Pieces :: any)[slot] :: string?
		local anchor = GearConfig.Anchors[slot]
		local model = if id then GearWorn.piece(id) else nil
		if model and anchor then
			local look = GearConfig.WornLooks[GearConfig.modelKey(model.Name)]
			local extra = if look and look.Offset then look.Offset else Vector3.zero
			local at = base * CFrame.new(V3(0, bones[anchor.Bone] or chest, 0) + anchor.Offset + extra)
			if slot == "Cape" then
				at *= CFrame.Angles(math.rad(-GearConfig.Cape.RestTilt), 0, 0)
			end
			model:PivotTo(at)
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
				end
			end
			model.Parent = stand
		end
	end
	stand.Parent = parent
	return body
end

return GearWorn
