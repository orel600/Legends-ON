--!strict
-- Puts a kit's armour set (ArmorSetConfig) on a character's RIGGED visual at spawn. Visual only.
-- Each piece is a clone of ServerStorage.Models.ArmorSets.<Set>.<Piece>, made non-colliding, Massless
-- and query-free, placed at its Bone's rest pose x Offset, and welded to a BoneMount proxy:
--   a rigid piece -> a RigidConstraint to its Bone;
--   a Follow piece (shoulder cap) -> a client-driven weld (ArmorCapFollow re-poses it every frame).
-- A missing template / bone skips that piece (one warning, live servers too); never an error.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ArmorSetConfig = require(ReplicatedStorage.Shared.Config.ArmorSetConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local BoneMount = require(script.Parent.BoneMount)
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

local function setFolder(setName: string): Instance?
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
	rigOrigin: CFrame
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
	if piece.Offset then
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
function ArmorMount.attach(character: Model, kitName: string, visual: Model?)
	local setName = ArmorSetConfig.Worn[kitName]
	if not setName or not visual or visual:GetAttribute(ModelSwapConfig.RiggedAttribute) ~= true then
		return
	end
	if character:FindFirstChild(ArmorSetConfig.ContainerName) then
		return
	end
	local set = ArmorSetConfig.Sets[setName]
	local folder = setFolder(setName)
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
			if mountPiece(character, visual, folder, container, piece, set.RigOrigin) then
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

return ArmorMount
