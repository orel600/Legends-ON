--!strict
-- Real 3D models for the Armory gear (GearConfig.Looks, thread "Henry 3"). Server only.
-- Source: ServerStorage.Models.<GearConfig.ModelsFolder>.<item id>, an imported MeshPart (or a Model
-- holding one) as the importer made it. GearModels.get(id) returns a fresh clone, ready to place:
--   * a Model whose PrimaryPart "Handle" (invisible, tiny) is the pivot,
--   * swords: the pivot is the grip, the blade along +Y (the Stormrend / ModelSwap convention),
--   * shields: the pivot is the centre, the face toward -Z,
--   * scaled so the longest side is Look.Length, every part unanchored, massless, no collision,
--   * the texture's night glow set to Look.Emissive.
-- nil = no model imported for that item (callers fall back to the plain parts).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local GearConfig = require(ReplicatedStorage.Shared.Config.GearConfig)
local GearGrip = require(script.Parent.GearGrip)
local GearLootConfig = require(ReplicatedStorage.Shared.Config.GearLootConfig)
local GearLootLooks = require(ReplicatedStorage.Shared.GearLootLooks)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)

local GearModels = {}

local prepared: { [string]: Model | false } = {}
-- measured grips (GearGrip), filled by GearModels.prewarm at server start
local measured: { [string]: GearGrip.Grip } = {}

local function source(id: string): Instance?
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	local folder = if root then root:FindFirstChild(GearConfig.ModelsFolder) else nil
	return if folder then folder:FindFirstChild(GearConfig.modelKey(id)) else nil
end

local function makeVisual(part: BasePart)
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = true
end

local function setGlow(model: Instance, strength: number)
	for _, d in model:GetDescendants() do
		if d:IsA("SurfaceAppearance") then
			-- newer property: pcall so an older Studio / server never errors
			pcall(function()
				(d :: any).EmissiveStrength = strength
			end)
		end
	end
end

local function component(v: Vector3, i: number): number
	return if i == 1 then v.X elseif i == 2 then v.Y else v.Z
end

-- The rotation that stands the mesh up: its longest side along +Y, its thinnest along Z.
local function upright(size: Vector3, flip: boolean): CFrame
	local order = { 1, 2, 3 }
	table.sort(order, function(a, b)
		return component(size, a) > component(size, b)
	end)
	local long, mid, thin = order[1], order[2], order[3]
	local images: { Vector3 } = { Vector3.zero, Vector3.zero, Vector3.zero }
	images[long] = Vector3.yAxis
	images[mid] = Vector3.xAxis
	images[thin] = Vector3.zAxis
	if images[1]:Dot(images[2]:Cross(images[3])) < 0 then
		images[mid] = -images[mid] -- keep it a rotation, not a mirror
	end
	if flip then
		images[long] = -images[long]
		images[mid] = -images[mid]
	end
	-- images[i] = where the mesh's own axis i points; CFrame.fromMatrix takes those as columns
	local rot = CFrame.fromMatrix(Vector3.zero, images[1], images[2], images[3])
	return rot
end

local function degrees(v: Vector3?): CFrame
	if not v then
		return CFrame.identity
	end
	return CFrame.Angles(math.rad(v.X), math.rad(v.Y), math.rad(v.Z))
end

local function newHandle(parent: Model): Part
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.one * 0.2
	handle.Transparency = 1
	makeVisual(handle)
	handle.CastShadow = false
	handle.Parent = parent
	parent.PrimaryPart = handle
	return handle
end

local function weldAll(model: Model, handle: BasePart)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= handle then
			makeVisual(d)
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = d
			weld.Parent = d
		end
	end
end

-- A glowing point on the blade's axis, height studs above the grip (the pivot sits at the origin here).
local function addEye(part: BasePart, height: number, color: Color3)
	local eye = Instance.new("Attachment")
	eye.Name = "Eye"
	eye.Parent = part
	eye.WorldPosition = Vector3.new(0, height, 0)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = GearConfig.Eye.Range
	light.Brightness = GearConfig.Eye.Brightness
	light.Shadows = false
	light.Parent = eye
	local glint = Instance.new("ParticleEmitter")
	glint.Color = ColorSequence.new(color)
	glint.LightEmission = 1
	glint.Rate = GearConfig.Eye.GlintRate
	glint.Lifetime = NumberRange.new(0.3, 0.5)
	glint.Speed = NumberRange.new(0)
	glint.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.4, GearConfig.Eye.GlintSize),
		NumberSequenceKeypoint.new(1, 0),
	})
	glint.Brightness = GearConfig.Eye.GlintBrightness
	-- the eye sits inside the blade: draw the glint in front of the surface, seen from either side
	glint.ZOffset = math.min(part.Size.X, part.Size.Y, part.Size.Z) / 2 + 0.1
	glint.Parent = eye
end

-- An imported mesh -> the prepared model (no PrimaryPart yet: we stand it up and add the grip).
local function fromMesh(id: string, mesh: MeshPart, look: GearConfig.Look, slot: string, eyeColor: Color3): Model
	local model = Instance.new("Model")
	model.Name = id
	local part = mesh:Clone()
	part.Name = "Mesh"
	for _, child in part:GetChildren() do
		if child:IsA("JointInstance") or child:IsA("WeldConstraint") then
			child:Destroy()
		end
	end
	local size = part.Size
	local longest = math.max(size.X, size.Y, size.Z)
	local scale = if longest > 0 then look.Length / longest else 1
	part.Size = size * scale
	part.Parent = model
	local handle = newHandle(model)
	-- a measured grip (GearGrip) wins over the hand-tuned numbers
	local grip = if slot == "Weapon" then measured[id] else nil
	local flip = if look.Flip ~= nil then look.Flip == true elseif grip and grip.flip ~= nil then grip.flip else false
	local share = if grip then grip.share else (look.GripShare or 0.15)
	local rot = degrees(look.RotationDegrees) * upright(size, flip) -- extra turn in model space
	local lift = 0
	if slot == "Weapon" then
		-- the grip sits `share` of the length up from the pommel; the mesh centre is mid-length
		lift = look.Length / 2 - share * look.Length
	end
	handle.CFrame = CFrame.identity
	part.CFrame = CFrame.new(0, lift, 0) * rot
	if slot == "Weapon" and look.EyeAt then
		addEye(part, (look.EyeAt - share) * look.Length, eyeColor)
	end
	weldAll(model, handle)
	return model
end

-- Already prepared in Studio (PrimaryPart = pivot): only scale and make visual.
local function fromModel(id: string, found: Model, look: GearConfig.Look): Model?
	local model = found:Clone()
	model.Name = id
	local handle = model.PrimaryPart
	if not handle then
		return nil
	end
	local _, extents = model:GetBoundingBox()
	local longest = math.max(extents.X, extents.Y, extents.Z)
	if longest > 0 then
		model:ScaleTo(model:GetScale() * look.Length / longest)
	end
	makeVisual(handle)
	weldAll(model, handle)
	return model
end

local function prepare(id: string): Model?
	local look = GearConfig.lookFor(id)
	local item = GearConfig.Items[id]
	local found = source(id)
	if not look or not item or not found then
		return nil
	end
	local model: Model? = nil
	if found:IsA("Model") and found.PrimaryPart and not look.Raw then
		model = fromModel(id, found, look)
	else
		local mesh = if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart", true)
		if mesh then
			model = fromMesh(id, mesh :: MeshPart, look, item.Slot, look.EyeColor or item.Accent or item.Color)
		end
	end
	if not model then
		warn(`[GearModels] {id}: found {found.ClassName} but no MeshPart / PrimaryPart in it; using plain parts`)
		return nil
	end
	setGlow(model, look.Emissive or 1)
	-- one model per loot base, five tiers: tint the texture by tier (a tint multiplies, so detail stays)
	if item.Base then
		local tint = GearLootConfig.ModelTint[item.Rarity]
		if tint then
			for _, d in (model :: Model):GetDescendants() do
				if d:IsA("SurfaceAppearance") then
					(d :: any).Color = tint
				elseif
					d:IsA("MeshPart")
					and d.TextureID ~= ""
					and not d:FindFirstChildWhichIsA("SurfaceAppearance")
				then
					d.Color = tint -- phase 2 models: a TextureID mesh, tinted by its Color
				end
			end
		end
		-- Legendary: the same soft gold wash the worn pieces get (a tint alone never turns dark metal gold)
		local wash = GearLootConfig.ModelWash[item.Rarity]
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
	end
	return model
end

-- Measure every imported sword's grip from its mesh (GearGrip), once, at server start. Used only for a
-- sword without hand-tuned GripShare (a new one); tuned swords just print the measurement as an
-- audit. Models built before this finishes keep the fallback. "CHECK" marks a line to look at.
function GearModels.prewarm()
	if not GearConfig.AutoGrip.Enabled then
		return
	end
	for id, look in GearConfig.Looks do
		local item = GearConfig.Items[id]
		local found = source(id)
		if item and item.Slot == "Weapon" and found and not (found:IsA("Model") and found.PrimaryPart) then
			local mesh = if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart", true)
			if mesh then
				local grip, why = GearGrip.measure(mesh :: MeshPart, look.Length)
				local tuned = look.GripShare ~= nil
				local old = look.GripShare or 0.15
				if grip and grip.flip == nil and look.Flip == nil then
					why, grip = "can't tell which end is the handle", nil
				end
				if not grip then
					warn(`[GearGrip] {id}: {if tuned then "" else "CHECK, "}kept grip {old}: {why}`)
				elseif tuned then
					-- hand-tuned wins; the measurement is only shown, so we can see how well it agrees
					local turned = grip.flip ~= nil and grip.flip ~= (look.Flip == true)
					print(
						`[GearGrip] {id}: hand-tuned {old} kept (measured {string.format("%.3f", grip.share)}, handle {math.floor(
							grip.handle * 100
						)}%{if turned then ", measured upside down" else ""})`
					)
				else
					measured[id] = grip
					prepared[id] = nil -- rebuild with the measured grip on next use
					print(
						`[GearGrip] {id}: CHECK new sword, measured grip {string.format("%.3f", grip.share)}, handle {math.floor(
							grip.handle * 100
						)}%, guard at {math.floor(grip.guard * 100)}%`
					)
				end
			end
		end
	end
end

-- Once at server start: every GearConfig.ModelAssets model the place lacks is loaded from its group
-- asset into Models.<ModelsFolder> (parallel; waits for all, at most `timeout` seconds). Returns how
-- many were added. A failed load is warned once and that piece keeps its stand-in.
function GearModels.preloadAssets(timeout: number): number
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	if not root then
		local made = Instance.new("Folder")
		made.Name = ModelSwapConfig.RootFolder
		made.Parent = ServerStorage
		root = made
	end
	local folder = (root :: Instance):FindFirstChild(GearConfig.ModelsFolder)
	if not folder then
		local made = Instance.new("Folder")
		made.Name = GearConfig.ModelsFolder
		made.Parent = root
		folder = made
	end
	local target = folder :: Instance
	local pending, added = 0, 0
	for key, asset in GearConfig.ModelAssets do
		if target:FindFirstChild(key) then
			continue
		end
		pending += 1
		task.spawn(function()
			local ok, container = pcall(function()
				return InsertService:LoadAsset(asset)
			end)
			local found = if ok and container
				then container:FindFirstChildWhichIsA("Model") or container:FindFirstChildWhichIsA("MeshPart")
				else nil
			if found and not target:FindFirstChild(key) then
				found.Name = key
				found.Parent = target
				added += 1
			elseif not found then
				warn(`[GearModels] asset {asset} for {key} did not load: the stand-in is used`)
			end
			if ok and container then
				container:Destroy()
			end
			pending -= 1
		end)
	end
	local waited = 0
	while pending > 0 and waited < timeout do
		waited += task.wait(0.25)
	end
	if pending > 0 then
		warn(`[GearModels] {pending} gear models were still loading after {timeout}s`)
	end
	return added
end

-- A fresh copy of the item's model, pivot at the grip (swords) or centre (shields), or nil.
function GearModels.get(id: string): Model?
	local cached = prepared[id]
	if cached == nil then
		local item = GearConfig.Items[id]
		-- loot gear (thread "Gauche 5"): an imported model wins, else the code-built look
		cached = prepare(id) or (if item and item.Base then GearLootLooks.held(id, item) else nil) or false
		prepared[id] = cached
	end
	return if cached then (cached :: Model):Clone() else nil
end

-- true = the item has a real imported model (Models.Gear.<id>), not only a code-built look
function GearModels.imported(id: string): boolean
	return source(id) ~= nil
end

function GearModels.has(id: string): boolean
	if prepared[id] == nil then
		local item = GearConfig.Items[id]
		prepared[id] = prepare(id) or (if item and item.Base then GearLootLooks.held(id, item) else nil) or false
	end
	return prepared[id] ~= false
end

return GearModels
