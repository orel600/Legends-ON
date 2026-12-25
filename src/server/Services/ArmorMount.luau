--!strict
-- Puts a kit's armour set (ArmorSetConfig) on a character's RIGGED visual at spawn. Visual only.
-- Each piece is a clone of ServerStorage.Models.ArmorSets.<Set>.<Piece>, made non-colliding, Massless
-- and query-free, placed at its Bone's rest pose x Offset, and welded to a BoneMount proxy:
--   a rigid piece -> a RigidConstraint to its Bone;
--   a Follow piece (shoulder cap) -> a client-driven weld (ArmorCapFollow re-poses it every frame).
-- A missing template / bone skips that piece (one warning, live servers too); never an error.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ArmorSetConfig = require(ReplicatedStorage.Shared.Config.ArmorSetConfig)
local Bench = require(ReplicatedStorage.Shared.Config.BenchmarkLookConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local BoneMount = require(script.Parent.BoneMount)
local HeroSurface = require(script.Parent.HeroSurface)
local ModelInventory = require(script.Parent.ModelInventory)

local ArmorMount = {}

-- A missing piece is said once, on live servers too: the armour silently not being worn is
-- exactly the quiet downgrade of CLAUDE.md rule 13.
local function note(message: string)
	ModelInventory.note(`armor:{message}`, `[ArmorMount] {message}`)
end

local function prepare(instance: Instance)
	local parts: { BasePart } = {}
	local all = instance:GetDescendants()
	table.insert(all, instance)
	for _, item in all do
		if item:IsA("BasePart") then
			item.Anchored = false
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
			item.Massless = true
			table.insert(parts, item)
		end
	end
	return parts
end

local function asId(id: string): string
	return if string.find(id, "^%d+$") then `rbxassetid://{id}` else id
end

-- A set with Build (ArmorSetConfig): its pieces made once per server, at start (never on the spawn
-- path: the mesh loads yield), from their mesh ids (AssetService:CreateMeshPartAsync), at their
-- rig-space positions, with the shared SurfaceAppearance. A spawn before it is ready wears nothing.
local built: { [string]: Folder } = {}
local function buildSet(setName: string, build: ArmorSetConfig.Build)
	local folder = Instance.new("Folder")
	folder.Name = setName
	for name, spec in build.Pieces do
		if spec.MeshId == "" then
			note(`{setName}.{name}: no MeshId yet (ArmorSetConfig Build)`)
			continue
		end
		local ok, part = pcall(function()
			return AssetService:CreateMeshPartAsync((Content :: any).fromUri(asId(spec.MeshId)))
		end)
		if not ok or not part then
			note(`{setName}.{name}: mesh {spec.MeshId} did not load ({part})`)
			continue
		end
		local piece = part :: MeshPart
		piece.Name = name
		piece.Size = spec.Size
		piece.CFrame = CFrame.new(spec.Position)
		-- base look first: dark, matte (what shows if no texture can be set at runtime)
		piece.Color = build.FallbackColor
		piece.Material = Enum.Material.SmoothPlastic
		-- a piece may name its own template (sets baked into several texture atlases); else the shared one
		local authored = HeroSurface.template(spec.Surface or build.SurfaceTemplate)
		if authored then
			local surface = authored:Clone()
			pcall(function()
				(surface :: any).EmissiveStrength = build.EmissiveStrength;
				(surface :: any).EmissiveTint = build.EmissiveTint
			end)
			surface.Parent = piece
		elseif build.ColorMap ~= "" then
			local surface = Instance.new("SurfaceAppearance")
			local applied, why = pcall(function()
				(surface :: any).ColorMapContent = (Content :: any).fromUri(asId(build.ColorMap))
				if build.EmissiveMask ~= "" then
					(surface :: any).EmissiveMaskContent = (Content :: any).fromUri(asId(build.EmissiveMask));
					(surface :: any).EmissiveStrength = build.EmissiveStrength;
					(surface :: any).EmissiveTint = build.EmissiveTint
				end
			end)
			if applied then
				surface.Parent = piece
			else
				surface:Destroy()
				local textured = pcall(function()
					piece.TextureID = asId(build.ColorMap) -- (no runtime SurfaceAppearance: the colours at least)
				end)
				note(
					`{setName}: SurfaceAppearance refused at runtime ({why}); {if textured
						then "TextureID palette, no emissive seams"
						else "plain dark colour"}`
				)
			end
		end
		piece.Parent = folder
	end
	built[setName] = folder
end

local function setFolder(setName: string): Instance?
	local set = ArmorSetConfig.Sets[setName]
	if set and set.Build then
		local ready = built[setName]
		if not ready then
			note(`{setName}: pieces still loading (built at server start)`)
		end
		return ready
	end
	-- a set that is a model file in the repo (Rojo, ServerStorage.ArmorSetTemplates) first, then the
	-- place's own imports (ServerStorage.Models.ArmorSets, Studio only)
	local templates = ServerStorage:FindFirstChild(ArmorSetConfig.TemplatesFolder)
	local fromRepo = if templates then templates:FindFirstChild(setName) else nil
	if fromRepo then
		return fromRepo
	end
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	local sets = if root then root:FindFirstChild(ArmorSetConfig.Folder) else nil
	return if sets then sets:FindFirstChild(setName) else nil
end

-- One piece: clone, place at rest, mount, weld. Returns false if it was skipped.
-- The spawned visual's root Part (the one ModelSwap welded to the character: VisualRootWeld.Part1).
local function rigRoot(visual: Model): BasePart?
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("Weld") and descendant.Name == "VisualRootWeld" then
			return descendant.Part1
		end
	end
	return nil
end

local function mountPiece(
	character: Model,
	visual: Model,
	folder: Instance,
	container: Model,
	piece: ArmorSetConfig.Piece,
	rigOrigin: CFrame,
	build: ArmorSetConfig.Build?
): boolean
	local template = folder:FindFirstChild(piece.Model)
	if not template or not (template:IsA("Model") or template:IsA("BasePart")) then
		note(`piece "{piece.Model}" not found in {folder:GetFullName()}`)
		return false
	end
	local bone = BoneMount.find(visual, piece.Bone)
	if not bone then
		note(`bone "{piece.Bone}" not found on the rig for "{piece.Model}"`)
		return false
	end
	-- The rest pose (the server never animates): a per-piece Offset from its Bone, else the
	-- template's rig-space pivot carried onto the spawned visual through its root Part.
	local rest: CFrame
	local scale = 1
	local spec = if build then build.Pieces[piece.Model] else nil
	local head = if build then build.BoneHeads[piece.Bone] else nil
	if build and spec and head then
		-- a Build set: from the Bone's live position, the authored bone-to-piece offset x the rig's
		-- scale (ModelSwap scales the hosted rig, RiggedVisualScale), turned with the rig's facing
		local visualRoot = rigRoot(visual)
		local facing = if visualRoot then visualRoot.CFrame.Rotation else CFrame.identity
		scale = visual:GetScale() * build.ScaleTune
		rest = CFrame.new(bone.WorldPosition) * facing * CFrame.new((spec.Position - head) * scale)
		if build.BindRelative and visualRoot then
			-- the replicated animation already poses the server's Bones at spawn: place the piece from the
			-- Bone's bind pose (its CFrame chain, which animation never writes), then carry that offset
			-- onto the Bone as it is posed now, so a hand piece sits on the hand in any pose
			local function bindWorld(b: Instance): CFrame
				local parent = b.Parent
				local base = if parent and parent:IsA("Bone")
					then bindWorld(parent)
					elseif parent and parent:IsA("BasePart") then parent.CFrame
					else CFrame.identity
				return base * (b :: Bone).CFrame
			end
			local atBind = visualRoot.CFrame * CFrame.new(spec.Position * scale)
			rest = bone.WorldCFrame * bindWorld(bone):ToObjectSpace(atBind)
		end
	elseif piece.Offset then
		rest = bone.WorldCFrame * piece.Offset
	else
		local visualRoot = rigRoot(visual)
		if not visualRoot then
			note(`no visual root for "{piece.Model}" (VisualRootWeld missing)`)
			return false
		end
		local pivot = if template:IsA("Model") then template:GetPivot() else (template :: BasePart).CFrame
		rest = visualRoot.CFrame * rigOrigin:Inverse() * pivot
	end
	local follow = piece.Follow
	local proxy: BasePart?
	if follow then
		local torso = BoneMount.find(visual, follow.Torso)
		local arm = BoneMount.find(visual, follow.Arm)
		if not torso or not arm then
			note(`follow bones missing for "{piece.Model}"`)
			return false
		end
		local torsoRest = torso.WorldCFrame
		proxy = BoneMount.clientDriven(character, rest, `ArmorProxy_{piece.Model}`, ArmorSetConfig.CapFollowTag, {
			TorsoBone = follow.Torso,
			ArmBone = follow.Arm,
			Scale = follow.Scale,
			-- the shoulder joint in torso space: ARI's measured CapPivot, else the arm Bone's head
			Joint = follow.CapPivot or torsoRest:PointToObjectSpace(arm.WorldPosition),
			ArmRest = torsoRest:ToObjectSpace(arm.WorldCFrame), -- the arm relative to the torso at rest
			PieceRest = torsoRest:ToObjectSpace(rest), -- the cap relative to the torso at rest
		})
	else
		proxy = BoneMount.mount(character, bone, rest, `ArmorProxy_{piece.Model}`, "Constraint")
	end
	if not proxy then
		return false
	end
	local clone: Instance = template:Clone()
	-- the piece's own Scale: a number (all axes) or a Vector3 (per axis; Y 1 keeps the height)
	local own: any = if spec then spec.Scale else nil
	local size: Vector3 = Vector3.one * scale * (if type(own) == "number" then own else 1)
	if typeof(own) == "Vector3" then
		size *= own
	end
	if size ~= Vector3.one and clone:IsA("BasePart") then
		clone.Size *= size -- (a Build piece is one MeshPart: its mesh scales with Size, about its centre)
	end
	local parts = prepare(clone)
	if clone:IsA("Model") then
		clone:PivotTo(rest)
	elseif clone:IsA("BasePart") then
		clone.CFrame = rest
	end
	for _, part in parts do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = proxy
		weld.Part1 = part
		weld.Parent = part
	end
	clone.Parent = container
	return true
end

-- At spawn, after the visual and weapons: the kit's worn set, on a rigged visual only.
-- The set a kit wears now: BenchmarkWorn while the benchmark look is on, else Worn. A Build set is
-- placed bone-relative and scaled to the hosted rig, so it fits either body.
-- LO-STAGE0: the benchmark look is live by default, so a kit with a benchmark body (ModelSwapConfig.
-- BenchmarkRigs) wears its benchmark set ON THAT BODY ONLY. A visual built from the normal rig (the
-- benchmark rig not loaded yet at spawn, or its load failed) keeps the normal set: never V6 armour on
-- the old body. A body change needs a respawn, so after a live flip the set follows at the respawn.
local function wornSet(kitName: string, visual: Model): string?
	local benchSet = ArmorSetConfig.BenchmarkWorn[kitName]
	if Bench.on() and benchSet then
		local benchRig = ModelSwapConfig.BenchmarkRigs[kitName]
		if not benchRig or visual:GetAttribute(ModelSwapConfig.BenchmarkRigAttribute) == benchRig.Name then
			return benchSet
		end
	end
	return ArmorSetConfig.Worn[kitName]
end

function ArmorMount.attach(character: Model, kitName: string, visual: Model?)
	local setName = if visual then wornSet(kitName, visual) else nil
	if not setName or not visual or visual:GetAttribute(ModelSwapConfig.RiggedAttribute) ~= true then
		return
	end
	if character:FindFirstChild(ArmorSetConfig.ContainerName) then
		return
	end
	local set = ArmorSetConfig.Sets[setName]
	local folder = setFolder(setName)
	if set and set.Build and not folder then
		return -- (still building: dressed when it is ready, see start)
	end
	if not set or not folder then
		note(`armour set "{setName}" not found (config or ServerStorage.Models.{ArmorSetConfig.Folder})`)
		return
	end
	local container = Instance.new("Model")
	container.Name = ArmorSetConfig.ContainerName
	local mounted = 0
	for _, itemName in set.Equip do
		local pieces: { ArmorSetConfig.Piece } = set.Items[itemName] or {}
		for _, piece in pieces do
			if mountPiece(character, visual, folder, container, piece, set.RigOrigin, set.Build) then
				mounted += 1
			end
		end
	end
	if mounted == 0 then
		container:Destroy()
		return
	end
	container.Parent = character
end

-- Takes a character's armour off: its pieces and their proxies.
function ArmorMount.detach(character: Model)
	local container = character:FindFirstChild(ArmorSetConfig.ContainerName)
	if container then
		container:Destroy()
	end
	for _, child in character:GetChildren() do
		if child:IsA("BasePart") and string.sub(child.Name, 1, 11) == "ArmorProxy_" then
			child:Destroy()
		end
	end
end

-- Re-dresses every character whose kit has a BenchmarkWorn set (missingOnly: only those wearing none).
local function redress(missingOnly: boolean)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local kit = if character then character:GetAttribute("Kit") else nil
		if character and type(kit) == "string" and ArmorSetConfig.BenchmarkWorn[kit] then
			local visual = character:FindFirstChild(ModelSwapConfig.VisualName)
			local wearing = character:FindFirstChild(ArmorSetConfig.ContainerName) ~= nil
			if visual and visual:IsA("Model") and not (missingOnly and wearing) then
				ArmorMount.detach(character)
				ArmorMount.attach(character, kit, visual)
			end
		end
	end
end

-- Builds the Build sets (StormguardV2) once, off the spawn path; a character that spawned while one
-- was still building is dressed when it is ready. Re-dresses on a live flip.
function ArmorMount.start()
	for setName, set in ArmorSetConfig.Sets do
		local build = set.Build
		if build then
			task.spawn(function()
				buildSet(setName, build)
				redress(true)
			end)
		end
	end
	-- Live A/B (attach never yields: the Build sets are prebuilt; one not ready yet wears nothing)
	workspace:GetAttributeChangedSignal(Bench.Attribute):Connect(function()
		redress(false)
	end)
end

return ArmorMount
