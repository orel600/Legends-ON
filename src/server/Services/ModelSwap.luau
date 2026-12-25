--!strict
-- Visual swap: real models from ServerStorage replace placeholder looks, ONLY visually.
-- Gameplay never changes: the creature root box / the player's R15 body keep doing physics, hits and
-- pathing; the clone is welded on, massless, and never collides, touches or blocks queries.
-- Missing models are normal (they live in the place, not in Rojo): then nothing happens.
-- Studio-only "/dbg models on|off" (ReplicatedStorage attribute "ModelsEnabled") compares both.

local CollectionService = game:GetService("CollectionService")
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local Bench = require(ReplicatedStorage.Shared.Config.BenchmarkLookConfig)
local ModelInventory = require(script.Parent.ModelInventory)
local HeroSurface = require(script.Parent.HeroSurface)

local ModelSwap = {}

local function enabled(): boolean
	if RunService:IsStudio() then
		return ReplicatedStorage:GetAttribute("ModelsEnabled") ~= false
	end
	return true
end

local function template(folderName: string, name: string): Model?
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	local folder = if root then root:FindFirstChild(folderName) else nil
	local found = if folder then folder:FindFirstChild(name) else nil
	if found and found:IsA("Model") then
		return found
	end
	-- say it once: a silent fallback is how a vanished model goes unnoticed (CLAUDE.md rule 13)
	local what = if found then `a {found.ClassName}, not a Model` else "missing"
	ModelInventory.note(
		`swap:{folderName}.{name}`,
		`ServerStorage.{ModelSwapConfig.RootFolder}.{folderName}.{name} is {what}: the placeholder look is used instead`
	)
	return nil
end

-- Benchmark body (BenchmarkLook on at spawn): the template ServerStorage.<Root>.<Characters>.<Name>.
-- Never loads on the spawn path; preloadBenchmarkRigs (start) fetches a missing one from the group.
local function benchmarkRig(kitName: string): Model?
	local spec = ModelSwapConfig.BenchmarkRigs[kitName]
	if not spec then
		return nil
	end
	return template(ModelSwapConfig.CharactersFolder, spec.Name)
end

-- Once at server start: each benchmark rig the place lacks is loaded from its group asset and cached
-- as a template (a failed load is said once; that kit then keeps its normal rig).
local function preloadBenchmarkRigs()
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	local folder = if root then root:FindFirstChild(ModelSwapConfig.CharactersFolder) else nil
	for kitName, spec in ModelSwapConfig.BenchmarkRigs do
		local existing = if folder then folder:FindFirstChild(spec.Name) else nil
		if existing and existing:IsA("Model") then
			-- a place copy whose body lost its skinning (an old import) is a statue: the armour on its Bones
			-- moves but the body does not. Keep it aside (renamed) and load the group asset instead.
			local skinned = false
			for _, descendant in existing:GetDescendants() do
				if descendant:IsA("MeshPart") and descendant.HasSkinnedMesh then
					skinned = true
					break
				end
			end
			if skinned then
				continue
			end
			existing.Name = `{spec.Name}_Unskinned`
		end
		if not folder then
			ModelInventory.note(
				`swap:bench.{spec.Name}`,
				`no ServerStorage.{ModelSwapConfig.RootFolder}.{ModelSwapConfig.CharactersFolder}: benchmark rig {spec.Name} not loaded`
			)
			continue
		end
		local ok, container = pcall(function()
			return InsertService:LoadAsset(spec.Asset)
		end)
		local model = if ok and container then container:FindFirstChildWhichIsA("Model") else nil
		if model then
			model.Name = spec.Name
			model.Parent = folder
		else
			ModelInventory.note(
				`swap:bench.{spec.Name}`,
				`benchmark rig {spec.Name} (asset {spec.Asset}, {kitName}) did not load: the normal rig is used`
			)
		end
		if ok and container then
			container:Destroy()
		end
	end
end

-- Purely visual: massless, no collision, no touch, no queries, never anchored (it rides the weld).
local function makeVisual(model: Model)
	for _, descendant in model:GetDescendants() do
		-- looks only: a model never runs code (free store models can hide scripts)
		if descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = false
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
			descendant.Massless = true
		end
	end
end

local function weldTo(model: Model, anchor: BasePart)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = anchor
			weld.Part1 = descendant
			weld.Parent = descendant
		end
	end
end

-- Scales `clone` uniformly so its bounding box FITS inside `fit` (the smallest of the three ratios;
-- use math.huge on an axis to ignore it), faces like `facing`, and puts the bottom of its box at
-- `point` (or its CENTRE at `point` when `centred`).
local function place(clone: Model, facing: CFrame, point: Vector3, fit: Vector3, centred: boolean, noScale: boolean?)
	clone:PivotTo(facing.Rotation + clone:GetPivot().Position)
	local _, size = clone:GetBoundingBox()
	if not noScale and size.X > 0.01 and size.Y > 0.01 and size.Z > 0.01 then
		local scale = math.min(fit.X / size.X, fit.Y / size.Y, fit.Z / size.Z)
		clone:ScaleTo(clone:GetScale() * scale)
	end
	clone:PivotTo(facing.Rotation + clone:GetPivot().Position)
	local box, scaled = clone:GetBoundingBox()
	local target = if centred then point else point + Vector3.new(0, scaled.Y / 2, 0)
	clone:PivotTo(clone:GetPivot() + (target - box.Position))
end

local function setPlaceholderHidden(parts: { BasePart }, hidden: boolean)
	for _, part in parts do
		part.Transparency = if hidden then 1 else 0
	end
end

-- ── creatures ──────────────────────────────────────────────────────────

-- Gives a creature its real model if one exists (root = its body box; role decides standing/centred).
-- templateName / fitOverride (optional): a named template instead of the type's own, fitted into its
-- own box (the wild boss: same W10 body, its own model and size). Returns true when a model was put on.
function ModelSwap.applyCreature(
	model: Model,
	typeId: string,
	role: string,
	root: BasePart,
	templateName: string?,
	fitOverride: Vector3?
): boolean
	if not enabled() or model:FindFirstChild(ModelSwapConfig.VisualName) then
		return false
	end
	local cousin = (ModelSwapConfig.CreatureVisualOf :: { [string]: string })[typeId]
	local source = template(ModelSwapConfig.CreaturesFolder, templateName or typeId)
		or (if cousin then template(ModelSwapConfig.CreaturesFolder, cousin) else nil)
	if not source then
		return false
	end
	local clone = source:Clone()
	clone.Name = ModelSwapConfig.VisualName
	makeVisual(clone)
	local centred = table.find(ModelSwapConfig.CentredRoles, role) ~= nil
	local bottom = (root.CFrame * CFrame.new(0, -root.Size.Y / 2, 0)).Position
	-- ARI's models are made to fit INSIDE the body box (e.g. the W9 toad), so: uniform fit, feet down.
	-- Flyers fit by X/Z only (their box height is just a hitbox thickness, e.g. the W4 siren), centred.
	local visualSize = (ModelSwapConfig.CreatureVisualSize :: { [string]: Vector3 })[typeId]
	local fit = if fitOverride
		then fitOverride
		elseif visualSize then visualSize -- may overhang the hit box (DANA's rule 1)
		elseif role == "Flyer" then Vector3.new(root.Size.X, math.huge, root.Size.Z)
		else root.Size
	place(clone, root.CFrame, if centred then root.Position else bottom, fit, centred)
	weldTo(clone, root)
	clone.Parent = model
	local placeholder: { BasePart } = { root }
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		table.insert(placeholder, head)
	end
	setPlaceholderHidden(placeholder, true)
	return true
end

-- True when the place has this creature template (ServerStorage.Models.Creatures.<name>) and swaps are on.
function ModelSwap.hasCreatureTemplate(name: string): boolean
	return enabled() and template(ModelSwapConfig.CreaturesFolder, name) ~= nil
end

function ModelSwap.removeCreature(model: Model)
	-- a removed visual takes the wild creatures' code-motion tag with it (WildCreatureAnimator)
	CollectionService:RemoveTag(model, "WildRig")
	local visual = model:FindFirstChild(ModelSwapConfig.VisualName)
	if visual then
		visual:Destroy()
		for _, name in { "HumanoidRootPart", "Head" } do
			local part = model:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				part.Transparency = 0
			end
		end
	end
end

-- ── characters ─────────────────────────────────────────────────────────

-- Gives a player's character the kit's real model if one exists: the R15 body is hidden (it still
-- animates and does physics underneath) and the static model is welded to HumanoidRootPart, feet on
-- the ground. Returns the visual model (kit weapons attach to it) or nil.
-- The skinned body (QUINN, ARI's import: the Bones are children of the root PART, not of the body):
-- the MeshPart a Motor6D drives (Part1), else the only / first MeshPart. nil = no MeshPart.
local function skinnedBody(model: Model): MeshPart?
	local firstMesh: MeshPart? = nil
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Motor6D") and descendant.Part1 and descendant.Part1:IsA("MeshPart") then
			return descendant.Part1
		elseif descendant:IsA("MeshPart") and not firstMesh then
			firstMesh = descendant
		end
	end
	return firstMesh
end

-- The part a Motor6D drives the skinned body from (ARI's RootPart, which also carries the Bones).
local function motorRoot(model: Model): BasePart?
	local body = skinnedBody(model)
	if not body then
		return nil
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Motor6D") and descendant.Part1 == body and descendant.Part0 and descendant.Part0 ~= body then
			return descendant.Part0
		end
	end
	return nil
end

-- A rigged visual: any Bone anywhere in the model, plus a MeshPart (the skin).
local function isRigged(model: Model): boolean
	return model:FindFirstChildWhichIsA("Bone", true) ~= nil and skinnedBody(model) ~= nil
end

-- Visual-only rig: its own Humanoid (if any) would fight the real one (states, name / health
-- display, HipHeight, death joints), so it becomes an AnimationController carrying the same Animator;
-- no Animator at all = a new one.
local function toAnimationController(model: Model)
	local humanoid = model:FindFirstChildWhichIsA("Humanoid", true)
	-- QUINN: ARI's import already has an AnimationController (with NO Animator): reuse it, never a
	-- second one (the client would find the empty one and never animate).
	local controller: Instance? = model:FindFirstChildWhichIsA("AnimationController", true)
	if not controller then
		local created = Instance.new("AnimationController")
		created.Name = "AnimationController"
		created.Parent = model
		controller = created
	end
	local animator = model:FindFirstChildWhichIsA("Animator", true)
	if animator then
		animator.Parent = controller
	else
		Instance.new("Animator").Parent = controller
	end
	if humanoid then
		humanoid:Destroy() -- the runtime clone's only (template untouched)
	end
end

-- ONE Weld from the character's root to the visual's root (the rig's own internal joints stay, so
-- its Bones deform freely); parts with no joint at all are held to the visual root.
local function weldRigged(model: Model, anchor: BasePart): boolean
	-- The visual root: its HumanoidRootPart, else the part whose Motor6D drives the skinned body (ARI's
	-- studs import: a root Part + Motor6D root -> body; that Motor6D stays and drives the skin), else
	-- the PrimaryPart, else the skinned body itself.
	local found = model:FindFirstChild("HumanoidRootPart")
		or motorRoot(model)
		or model.PrimaryPart
		or skinnedBody(model)
	if not found or not found:IsA("BasePart") then
		return false
	end
	local visualRoot: BasePart = found
	-- MAX 17.11 (ARI / QUINN pose test): the importer leaves NO joint between the skinned body and a
	-- separate root; such a root is invisible, non-colliding and massless. The body itself is never
	-- hidden when it IS the root.
	visualRoot.CanCollide = false
	visualRoot.Massless = true
	local rootIsBody = skinnedBody(model) == visualRoot
	if not rootIsBody then
		visualRoot.Transparency = 1
	end
	local weld = Instance.new("Weld")
	weld.Name = "VisualRootWeld"
	weld.Part0 = anchor
	weld.Part1 = visualRoot
	weld.C0 = anchor.CFrame:ToObjectSpace(visualRoot.CFrame)
	weld.Parent = visualRoot
	-- Every part with no joint is held to the visual root (makeVisual already made them non-colliding
	-- and massless). "Has a joint" is read from the model's own JointInstances / WeldConstraints
	-- (Part0 / Part1), NOT BasePart:GetJoints(): the clone is not parented yet, so GetJoints() warns
	-- and returns nothing (QUINN: a redundant WeldConstraint beside the import's Motor6D).
	local jointed: { [BasePart]: boolean } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("JointInstance") or descendant:IsA("WeldConstraint") then
			local joint = descendant :: any
			if joint.Part0 then
				jointed[joint.Part0] = true
			end
			if joint.Part1 then
				jointed[joint.Part1] = true
			end
		end
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant ~= visualRoot and not jointed[descendant] then
			local hold = Instance.new("WeldConstraint")
			hold.Part0 = visualRoot
			hold.Part1 = descendant
			hold.Parent = descendant
		end
	end
	return true
end

function ModelSwap.applyCharacter(character: Model, kitName: string): Model?
	if not enabled() then
		return nil
	end
	local existing = character:FindFirstChild(ModelSwapConfig.VisualName)
	if existing and existing:IsA("Model") then
		return existing
	end
	-- Studio only: ReplicatedStorage attribute "HeroVisuals_<Kit>" (the "/dbg wfx demo" switch) wins
	-- over the table, so a test session can wear the hero model without a config change.
	local override = if RunService:IsStudio() then ReplicatedStorage:GetAttribute(`HeroVisuals_{kitName}`) else nil
	local heroOn = if type(override) == "boolean"
		then override
		else (ModelSwapConfig.HeroVisuals :: { [string]: boolean })[kitName] ~= false
	if not heroOn then
		return nil -- this class stays the plain R15 avatar (HeroVisuals)
	end
	local modelName = (ModelSwapConfig.CharacterModelNames :: { [string]: string })[kitName]
	local source = if modelName then template(ModelSwapConfig.CharactersFolder, modelName) else nil
	-- Rig template (flag on): its own name; missing = the static template above.
	local rigName = ModelSwapConfig.RiggedModelNames[kitName]
	local warnRig = ModelSwapConfig.RiggedVisuals[kitName] == true
		and CombatConfig.Debug.Enabled
		and RunService:IsStudio()
	local rigMissing = false
	if ModelSwapConfig.RiggedVisuals[kitName] == true and rigName then
		local rig = template(ModelSwapConfig.CharactersFolder, rigName)
		if rig then
			source = rig
		else
			rigMissing = true
			if warnRig then
				warn(`[ModelSwap] {kitName}: rig template {rigName} not found; using the static path`)
			end
		end
	end
	-- BenchmarkLook at spawn: the benchmark body (its maps fit only its own UVs; a swap needs a respawn)
	local benchName: string? = nil
	if ModelSwapConfig.RiggedVisuals[kitName] == true and Bench.on() then
		local bench = benchmarkRig(kitName)
		if bench then
			source = bench
			benchName = bench.Name
		end
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not source or not root or not root:IsA("BasePart") or not humanoid then
		return nil
	end
	local clone = source:Clone()
	clone.Name = ModelSwapConfig.VisualName
	if benchName then
		clone:SetAttribute(ModelSwapConfig.BenchmarkRigAttribute, benchName)
	end
	local rigged = ModelSwapConfig.RiggedVisuals[kitName] == true and isRigged(clone)
	if warnRig and not rigged and not rigMissing then
		-- Never silently: the flag is on but this template has no Bones + MeshPart (static path used).
		warn(
			`[ModelSwap] {kitName}: RiggedVisuals is ON but "{source.Name}" is not detected as rigged (no Bone + MeshPart); using the static path`
		)
	end
	if rigged then
		toAnimationController(clone)
	end
	makeVisual(clone)
	local feet = root.Position - Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
	local height = (ModelSwapConfig.CharacterVisualHeight :: { [string]: number })[kitName]
		or ModelSwapConfig.CharacterHeight
	local noScale = rigged and not ModelSwapConfig.RiggedScaleToFit
	local extra = if rigged then (ModelSwapConfig.RiggedVisualScale :: { [string]: number })[kitName] else nil
	if extra and extra ~= 1 then
		clone:ScaleTo(clone:GetScale() * extra) -- visual only: placed on the feet below, hit box unchanged
	end
	place(clone, root.CFrame, feet, Vector3.new(math.huge, height, math.huge), false, noScale)
	if rigged and weldRigged(clone, root) then
		clone:SetAttribute(ModelSwapConfig.RiggedAttribute, true)
		HeroSurface.apply(kitName, clone, skinnedBody(clone)) -- PBR maps, only on the body they fit
	else
		weldTo(clone, root) -- static model (today's path)
	end
	clone.Parent = character
	-- Hide the default avatar (body parts, accessories, face), never the kit weapon or the clone.
	for _, descendant in character:GetDescendants() do
		if descendant:IsDescendantOf(clone) then
			continue
		end
		local weapon = character:FindFirstChild("KitWeapon")
		if weapon and descendant:IsDescendantOf(weapon) then
			continue
		end
		local isBodyPart = descendant:IsA("BasePart") and descendant.Name ~= "HumanoidRootPart"
		if isBodyPart or descendant:IsA("Decal") then
			(descendant :: any).Transparency = 1
		end
	end
	return clone
end

-- The part kit weapons should weld to on a swapped character (nil = no swap: use the R15 torso).
function ModelSwap.characterAttachPart(character: Model): BasePart?
	local visual = character:FindFirstChild(ModelSwapConfig.VisualName)
	if not visual or not visual:IsA("Model") then
		return nil
	end
	if visual:GetAttribute(ModelSwapConfig.RiggedAttribute) == true then
		-- A rig's torso is a Bone, not a part: the hidden avatar's torso (rigid, follows the root).
		for _, name in ModelSwapConfig.CharacterAttachPartNames do
			local part = character:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				return part
			end
		end
	end
	for _, name in ModelSwapConfig.CharacterAttachPartNames do
		local part = visual:FindFirstChild(name, true)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	return visual.PrimaryPart or visual:FindFirstChildWhichIsA("BasePart", true)
end

-- Authored weapon models (WeaponEntry.TemplatePath), prepared once: pivot on the grip attachment.
local authored: { [string]: Model } = {}

local function authoredWeapon(path: { string }, gripName: string?, gripTurn: Vector3?): Model?
	local key = `{table.concat(path, ".")}|{gripName or ""}|{tostring(gripTurn or Vector3.zero)}`
	local cached = authored[key]
	if cached then
		return cached
	end
	local current: Instance? = ReplicatedStorage
	for _, name in path do
		current = if current then current:FindFirstChild(name) else nil
	end
	if not current or not current:IsA("Model") then
		return nil
	end
	local model = current:Clone()
	local grip = if gripName then model:FindFirstChild(gripName, true) else nil
	if grip and grip:IsA("Attachment") then
		-- The weapon's pivot is its grip (the weapon along +Y), turned by TemplateGripRotationDegrees.
		-- With a PrimaryPart the model's pivot IS that part's PivotOffset, so it goes there: setting
		-- WorldPivot before PrimaryPart was lost, and the bow sat on its part origin (QUINN 12-04).
		local turn = if gripTurn
			then CFrame.Angles(math.rad(gripTurn.X), math.rad(gripTurn.Y), math.rad(gripTurn.Z))
			else CFrame.identity
		local holder = grip.Parent
		if holder and holder:IsA("BasePart") then
			model.PrimaryPart = holder
			holder.PivotOffset = grip.CFrame * turn
		else
			model.WorldPivot = grip.WorldCFrame * turn
		end
	end
	authored[key] = model
	return model
end

-- A weapon model: the entry's authored model when it exists, else ServerStorage.Models.Weapons, or nil.
function ModelSwap.weaponTemplate(name: string, path: { string }?, gripName: string?, gripTurn: Vector3?): Model?
	if not enabled() then
		return nil
	end
	local model = if path then authoredWeapon(path, gripName, gripTurn) else nil
	return model or template(ModelSwapConfig.WeaponsFolder, name)
end

local function replicatedAssets(): Instance
	local assets = ReplicatedStorage:FindFirstChild(ModelSwapConfig.ReplicatedAssets)
	if not assets then
		assets = Instance.new("Folder")
		assets.Name = ModelSwapConfig.ReplicatedAssets
		assets.Parent = ReplicatedStorage
	end
	return assets :: Instance
end

-- The class picker's hero preview draws each class's weapons (client ClassPreview): a copy of every
-- weapon in ModelSwapConfig.WeaponAttach goes to ReplicatedStorage.<ReplicatedAssets>.<WeaponsFolder>.
-- Runs after the weapon builders (init.server order). A missing weapon is skipped (preview without it).
local function replicateWeapons()
	local folder = Instance.new("Folder")
	folder.Name = ModelSwapConfig.WeaponsFolder
	for _, entries in ModelSwapConfig.WeaponAttach do
		for _, entry in entries do
			if folder:FindFirstChild(entry.Weapon) then
				continue
			end
			local source = ModelSwap.weaponTemplate(
				entry.Weapon,
				entry.TemplatePath,
				entry.TemplateGrip,
				entry.TemplateGripRotationDegrees
			)
			if source then
				local copy = source:Clone()
				copy.Name = entry.Weapon
				copy.Parent = folder
			end
		end
	end
	folder.Parent = replicatedAssets()
end

-- Copies ServerStorage.Models.Projectiles (and the weapons) to ReplicatedStorage so clients can draw them.
function ModelSwap.start()
	HeroSurface.start() -- (the benchmark A/B switch, live)
	task.spawn(preloadBenchmarkRigs)
	local ok, err = pcall(replicateWeapons)
	if not ok then
		warn(`[ModelSwap] weapon copy for the class picker failed: {err}`)
	end
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	local projectiles = if root then root:FindFirstChild(ModelSwapConfig.ProjectilesFolder) else nil
	if not projectiles then
		ModelInventory.note(
			"swap:projectiles-folder",
			`ServerStorage.{ModelSwapConfig.RootFolder}.{ModelSwapConfig.ProjectilesFolder} is missing: clients draw the placeholder projectiles`
		)
		return
	end
	local assets = replicatedAssets()
	local copy = projectiles:Clone()
	copy.Name = ModelSwapConfig.ProjectilesFolder
	copy.Parent = assets
end

function ModelSwap.isEnabled(): boolean
	return enabled()
end

return ModelSwap
