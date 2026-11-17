--!strict
-- Weapon look for kits, welded to the default character. PLACEHOLDER parts until ARI's meshes are in:
-- to swap, put a Model at TankKitConfig.Visuals.TemplatePath (e.g. ReplicatedStorage.Assets.Tank.Rod,
-- rod along its X axis, ball at +X); it is cloned for both rods instead of the placeholder parts.
-- All parts are massless and never collide, touch or block hit queries.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TankKitConfig = require(ReplicatedStorage.Shared.Config.TankKitConfig)
local WarriorKitConfig = require(ReplicatedStorage.Shared.Config.WarriorKitConfig)
local ArcherKitConfig = require(ReplicatedStorage.Shared.Config.ArcherKitConfig)
local MageKitConfig = require(ReplicatedStorage.Shared.Config.MageKitConfig)
local AssassinKitConfig = require(ReplicatedStorage.Shared.Config.AssassinKitConfig)

local ModelSwap = require(script.Parent.ModelSwap)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)

local Visuals = TankKitConfig.Visuals
local TORSO_WAIT_SECONDS = 5 -- a new character's torso may still be loading

local KitVisuals = {}

local function prepare(part: BasePart)
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
end

local function newPart(name: string, shape: Enum.PartType, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	prepare(part)
	part.Parent = parent
	return part
end

local function findTemplate(): Model?
	local current: Instance = ReplicatedStorage
	for _, name in Visuals.TemplatePath do
		local child = current:FindFirstChild(name)
		if not child then
			return nil
		end
		current = child
	end
	return if current:IsA("Model") then current else nil
end

-- One rod (along X) with the ball near +X and the grip ring at -X, placed at `cframe`.
local function buildRod(name: string, cframe: CFrame, parent: Instance): Model
	local template = findTemplate()
	if template then
		local rod = template:Clone()
		rod.Name = name
		for _, descendant in rod:GetDescendants() do
			if descendant:IsA("BasePart") then
				prepare(descendant)
			end
		end
		rod:PivotTo(cframe)
		rod.Parent = parent
		return rod
	end

	local rod = Instance.new("Model")
	rod.Name = name
	local half = Visuals.RodLength / 2
	local shaft = newPart(
		"Shaft",
		Enum.PartType.Cylinder,
		Vector3.new(Visuals.RodLength, Visuals.RodThickness, Visuals.RodThickness),
		Visuals.RodColor,
		rod
	)
	shaft.CFrame = cframe
	local ball = newPart("Ball", Enum.PartType.Ball, Vector3.one * Visuals.BallDiameter, Visuals.BallColor, rod)
	ball.CFrame = cframe * CFrame.new(half - Visuals.BallDiameter / 2, 0, 0)
	local ring = newPart(
		"Ring",
		Enum.PartType.Cylinder,
		Vector3.new(Visuals.RingThickness, Visuals.RingDiameter, Visuals.RingDiameter),
		Visuals.RodColor,
		rod
	)
	ring.CFrame = cframe * CFrame.new(-half, 0, 0)
	rod.PrimaryPart = shaft
	rod.Parent = parent
	return rod
end

local function weldAll(model: Instance, to: BasePart)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = to
			weld.Part1 = descendant
			weld.Parent = descendant
		end
	end
end

local function attachTank(character: Model)
	local mount = Visuals.Mount
	local torso = ModelSwap.characterAttachPart(character)
		or character:FindFirstChild(mount.Attach)
		or character:FindFirstChild("Torso")
		or character:WaitForChild(mount.Attach, TORSO_WAIT_SECONDS)
	if not torso or not torso:IsA("BasePart") or character.Parent == nil then
		return
	end
	local folder = Instance.new("Model")
	folder.Name = "KitWeapon"
	local base = torso.CFrame
	local function placed(offset: Vector3, rollDegrees: number): CFrame
		return base * CFrame.new(offset) * CFrame.Angles(0, 0, math.rad(rollDegrees))
	end
	-- Both rods on the back (TankKitConfig.Visuals.Mount), crossed, balls up behind the shoulders.
	buildRod("RodRight", placed(mount.RodRight.Offset, mount.RodRight.RollDegrees), folder)
	buildRod("RodLeft", placed(mount.RodLeft.Offset, mount.RodLeft.RollDegrees), folder)
	-- Chain across the lower back, between the grip rings.
	local chain = newPart(
		"Chain",
		Enum.PartType.Cylinder,
		Vector3.new(mount.Chain.Length, Visuals.ChainThickness, Visuals.ChainThickness),
		Visuals.ChainColor,
		folder
	)
	chain.Material = Enum.Material.Metal
	chain.CFrame = placed(mount.Chain.Offset, mount.Chain.RollDegrees)
	weldAll(folder, torso)
	folder.Parent = character
end

-- Sword fighter placeholder: a two-handed sword diagonally on the back (blade up), from
-- WarriorKitConfig.Visuals (ARI's model replaces it later).
local function attachWarrior(character: Model)
	local look = WarriorKitConfig.Visuals
	local torso = ModelSwap.characterAttachPart(character)
		or character:FindFirstChild("UpperTorso")
		or character:FindFirstChild("Torso")
		or character:WaitForChild("UpperTorso", TORSO_WAIT_SECONDS)
	if not torso or not torso:IsA("BasePart") or character.Parent == nil then
		return
	end
	local folder = Instance.new("Model")
	folder.Name = "KitWeapon"
	local base = torso.CFrame * CFrame.new(look.Offset) * CFrame.Angles(0, 0, math.rad(look.RollDegrees))
	local blade =
		newPart("Blade", Enum.PartType.Block, Vector3.new(look.BladeLength, look.BladeWidth, 0.12), look.Color, folder)
	blade.Material = Enum.Material.Metal
	blade.CFrame = base * CFrame.new(look.BladeLength / 2 - 0.6, 0, 0)
	local hilt =
		newPart("Hilt", Enum.PartType.Cylinder, Vector3.new(look.HiltLength, 0.25, 0.25), look.HiltColor, folder)
	hilt.CFrame = base * CFrame.new(-0.6 - look.HiltLength / 2, 0, 0)
	local guard = newPart("Guard", Enum.PartType.Block, Vector3.new(0.2, 1.1, 0.2), look.HiltColor, folder)
	guard.CFrame = base * CFrame.new(-0.6, 0, 0)
	weldAll(folder, torso)
	folder.Parent = character
end

-- Archer placeholder: a bow (two angled limbs) and its string, on the back (ARI/NOVA replace it).
local function attachArcher(character: Model)
	local look = ArcherKitConfig.Visuals
	local torso = ModelSwap.characterAttachPart(character)
		or character:FindFirstChild("UpperTorso")
		or character:FindFirstChild("Torso")
		or character:WaitForChild("UpperTorso", TORSO_WAIT_SECONDS)
	if not torso or not torso:IsA("BasePart") or character.Parent == nil then
		return
	end
	local folder = Instance.new("Model")
	folder.Name = "KitWeapon"
	local base = torso.CFrame * CFrame.new(look.Offset) * CFrame.Angles(0, 0, math.rad(look.RollDegrees))
	local half = look.BowLength / 2
	for _, side in { -1, 1 } do
		local limb = newPart("Limb", Enum.PartType.Block, Vector3.new(half, 0.2, 0.15), look.Color, folder)
		limb.CFrame = base * CFrame.new(side * half / 2, 0.25, 0) * CFrame.Angles(0, 0, math.rad(side * 12))
	end
	local bowString = newPart(
		"String",
		Enum.PartType.Block,
		Vector3.new(look.BowLength, 0.05, 0.05),
		Color3.new(0.9, 0.9, 0.85),
		folder
	)
	bowString.CFrame = base * CFrame.new(0, -0.05, 0)
	weldAll(folder, torso)
	folder.Parent = character
end

-- Mage placeholder: a staff with a crystal on top, on the back (NOVA/ARI replace it).
local function attachMage(character: Model)
	local look = MageKitConfig.Visuals
	local torso = ModelSwap.characterAttachPart(character)
		or character:FindFirstChild("UpperTorso")
		or character:FindFirstChild("Torso")
		or character:WaitForChild("UpperTorso", TORSO_WAIT_SECONDS)
	if not torso or not torso:IsA("BasePart") or character.Parent == nil then
		return
	end
	local folder = Instance.new("Model")
	folder.Name = "KitWeapon"
	local base = torso.CFrame * CFrame.new(look.Offset) * CFrame.Angles(0, 0, math.rad(look.RollDegrees))
	local staff =
		newPart("Staff", Enum.PartType.Cylinder, Vector3.new(look.StaffLength, 0.25, 0.25), look.StaffColor, folder)
	staff.CFrame = base
	local crystal = newPart("Crystal", Enum.PartType.Ball, Vector3.one * 0.7, look.CrystalColor, folder)
	crystal.Material = Enum.Material.Neon
	crystal.CFrame = base * CFrame.new(look.StaffLength / 2 + 0.3, 0, 0)
	weldAll(folder, torso)
	folder.Parent = character
end

-- Assassin placeholder: two curved blades crossed low on the back (NOVA/ARI replace them).
local function attachAssassin(character: Model)
	local look = AssassinKitConfig.Visuals
	local torso = ModelSwap.characterAttachPart(character)
		or character:FindFirstChild("UpperTorso")
		or character:FindFirstChild("Torso")
		or character:WaitForChild("UpperTorso", TORSO_WAIT_SECONDS)
	if not torso or not torso:IsA("BasePart") or character.Parent == nil then
		return
	end
	local folder = Instance.new("Model")
	folder.Name = "KitWeapon"
	for _, side in { -1, 1 } do
		local base = torso.CFrame * CFrame.new(look.Offset) * CFrame.Angles(0, 0, math.rad(90 + side * 35))
		local blade = newPart("Blade", Enum.PartType.Block, Vector3.new(look.BladeLength, 0.3, 0.1), look.Color, folder)
		blade.Material = Enum.Material.Metal
		blade.CFrame = base * CFrame.new(look.BladeLength / 2, 0, 0)
		local hook = newPart("Hook", Enum.PartType.Block, Vector3.new(0.5, 0.25, 0.1), look.AccentColor, folder)
		hook.CFrame = base * CFrame.new(look.BladeLength, 0.2, 0) * CFrame.Angles(0, 0, math.rad(40))
	end
	weldAll(folder, torso)
	folder.Parent = character
end

-- Adds the kit's weapon look to a fresh character (nothing for kits without one).
-- Real weapon models (ServerStorage.Models.Weapons), per ModelSwapConfig.WeaponAttach.
-- Returns true if at least one was attached (then no placeholder weapons are used).
local function degrees(v: Vector3?): CFrame
	local d = v or Vector3.zero
	return CFrame.Angles(math.rad(d.X), math.rad(d.Y), math.rad(d.Z))
end

-- A grip attachment on `model`: the configured name or its short form ("RightGripAttachment" -> "RightGrip").
local function findGrip(model: Instance, grip: string?): Attachment?
	if not grip or grip == "" then
		return nil
	end
	for _, name in { grip, (string.gsub(grip, "Attachment$", "")) } do
		local found = model:FindFirstChild(name, true)
		if found and found:IsA("Attachment") and found.Parent and found.Parent:IsA("BasePart") then
			return found
		end
	end
	return nil
end

-- The visible model's feet (bounding-box bottom centre, world Y from the box corners) in the
-- character's facing frame (the root's rotation: upright, forward = -Z).
local function bodyFrame(visual: Model, character: Model): CFrame?
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local box, size = visual:GetBoundingBox()
	local lowest = math.huge
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			for _, z in { -1, 1 } do
				local corner = box * Vector3.new(x * size.X / 2, y * size.Y / 2, z * size.Z / 2)
				lowest = math.min(lowest, corner.Y)
			end
		end
	end
	return CFrame.new(box.Position.X, lowest, box.Position.Z) * root.CFrame.Rotation
end

local function bodyPart(visual: Model): BasePart?
	if visual.PrimaryPart then
		return visual.PrimaryPart
	end
	return visual:FindFirstChildWhichIsA("BasePart", true)
end

-- A weapon mount riding a rigged visual's BONE (ModelSwapConfig.RiggedGrip): an invisible proxy part
-- at `rest` (the world pose the weapon should have while the rig is at rest), held on the Bone with
-- the rest offset bone:ToObjectSpace(rest). The weapon welds to the proxy (so a swing weld still
-- works on top). "Constraint" (Plan A, verified): a RigidConstraint proxy -> Bone. "Follow" (Plan B,
-- dormant): a Weld from the character root re-posed every frame by the client (RigGripFollow).
local function boneMount(character: Model, bone: Bone, rest: CFrame, name: string): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local offset = bone.WorldCFrame:ToObjectSpace(rest) -- the server never animates: the rest pose
	local proxy = Instance.new("Part")
	proxy.Name = name
	proxy.Size = Vector3.new(0.2, 0.2, 0.2)
	proxy.Transparency = 1
	proxy.CanCollide = false
	proxy.CanTouch = false
	proxy.CanQuery = false
	proxy.Massless = true
	proxy.CFrame = rest
	if ModelSwapConfig.RiggedGrip == "Constraint" then
		local attachment = Instance.new("Attachment")
		attachment.Name = "BoneGrip"
		attachment.CFrame = offset:Inverse() -- proxy * this = the bone
		attachment.Parent = proxy
		local constraint = Instance.new("RigidConstraint")
		constraint.Name = "BoneGripConstraint"
		constraint.Attachment0 = attachment
		constraint.Attachment1 = bone
		constraint.Parent = proxy
	else
		local weld = Instance.new("Weld")
		weld.Name = "GripFollowWeld"
		weld.Part0 = root
		weld.Part1 = proxy
		weld.C0 = root.CFrame:ToObjectSpace(rest)
		weld:SetAttribute("BoneName", bone.Name)
		weld:SetAttribute("BoneOffset", offset)
		weld.Parent = proxy
		CollectionService:AddTag(weld, ModelSwapConfig.RiggedGripFollowTag)
	end
	proxy.Parent = character
	return proxy
end

-- The rig's Bone named `name` when the visual is rigged and RiggedGrip is on, else nil.
local function rigBone(visual: Model?, name: string?): Bone?
	if
		not visual
		or not name
		or ModelSwapConfig.RiggedGrip == "Off"
		or visual:GetAttribute(ModelSwapConfig.RiggedAttribute) ~= true
	then
		return nil
	end
	local found = visual:FindFirstChild(name, true)
	return if found and found:IsA("Bone") then found else nil
end

-- A rigged visual's hand weapon on the hand BONE: the rest pose = the bone x the grip offset (the
-- import's RightGrip / LeftGrip sit on the root, so they are only measured at rest), else the bone x
-- the grip correction. nil = no such bone (the old path).
local function boneGrip(
	entry: ModelSwapConfig.WeaponEntry,
	character: Model,
	visual: Model,
	correction: CFrame
): (CFrame?, BasePart?)
	local bone = rigBone(visual, entry.Hand)
	if not bone then
		return nil, nil
	end
	local grip = findGrip(visual, entry.Grip)
	local rest = if grip then grip.WorldCFrame * correction else bone.WorldCFrame * correction
	local proxy = boneMount(character, bone, rest, `GripProxy_{entry.Hand}_{entry.Weapon}`)
	if not proxy then
		return nil, nil
	end
	return rest, proxy
end

-- Where a weapon goes and what it welds to, or nil.
local function placement(entry: ModelSwapConfig.WeaponEntry, character: Model, visual: Model?): (CFrame?, BasePart?)
	local correction = degrees(ModelSwapConfig.GripCorrectionDegrees)
	if entry.Hand then
		if visual then
			-- A RIGGED visual with RiggedGrip on: the hand Bone (via a grip proxy).
			local cframe, proxy = boneGrip(entry, character, visual, correction)
			if cframe and proxy then
				return cframe, proxy
			end
			-- A rigged model: its own grip attachment, or its own hand part.
			local grip = findGrip(visual, entry.Grip)
			if grip then
				return grip.WorldCFrame * correction, grip.Parent :: BasePart
			end
			local hand = visual:FindFirstChild(entry.Hand, true)
			if hand and hand:IsA("BasePart") then
				return hand.CFrame, hand
			end
			-- The static model (today): an offset from its feet, welded to its body.
			local frame = bodyFrame(visual, character)
			local body = bodyPart(visual)
			if frame and body then
				return frame * CFrame.new(entry.BodyOffset or Vector3.zero) * degrees(entry.BodyRotationDegrees), body
			end
			return nil, nil
		end
		-- No swapped model: the (visible) R15 hand.
		local hand = character:FindFirstChild(entry.Hand)
		if not hand or not hand:IsA("BasePart") then
			return nil, nil
		end
		local grip = findGrip(hand, entry.Grip)
		if grip then
			return grip.WorldCFrame * correction, hand
		end
		return hand.CFrame, hand
	end
	-- Part-mounted (the quiver): unchanged.
	local attachName = entry.Attach
	if not attachName then
		return nil, nil
	end
	-- On a rig the name is a Bone, not a part: the hidden avatar's part of that name gives the tuned
	-- position (exactly as today), and a proxy then rides the Bone from there (back items: the
	-- quiver, the tank's maces follow the torso's animation).
	local visualPart = if visual then visual:FindFirstChild(attachName, true) else nil
	local holder = if visualPart and visualPart:IsA("BasePart")
		then visualPart
		else character:FindFirstChild(attachName)
	if not holder or not holder:IsA("BasePart") then
		return nil, nil
	end
	-- A rigged visual's body differs from the hidden R15 the Offset was tuned on: its own numbers.
	local rigged = visual ~= nil and visual:GetAttribute(ModelSwapConfig.RiggedAttribute) == true
	local offset = if rigged and entry.RiggedOffset then entry.RiggedOffset else entry.Offset
	local rotation = if rigged and entry.RiggedRotationDegrees
		then entry.RiggedRotationDegrees
		else entry.RotationDegrees
	local cframe = holder.CFrame * CFrame.new(offset or Vector3.zero) * degrees(rotation)
	local bone = rigBone(visual, attachName)
	if bone then
		local proxy = boneMount(character, bone, cframe, `MountProxy_{attachName}_{entry.Weapon}`)
		if proxy then
			return cframe, proxy
		end
	end
	return cframe, holder
end

-- Weapon parts baked into the character model (ModelSwapConfig.BakedWeaponParts): hidden on this
-- character's visual (a fresh clone per spawn) once its real weapons are attached. Never deleted.
local function hideBakedWeapons(visual: Model, kitName: string)
	local names = ModelSwapConfig.BakedWeaponParts[kitName]
	if not ModelSwapConfig.HideBakedWeapons or not names then
		return
	end
	for _, item in visual:GetDescendants() do
		if table.find(names, item.Name) then
			local targets = item:GetDescendants()
			table.insert(targets, item)
			for _, target in targets do
				if target:IsA("BasePart") then
					target.Transparency = 1
					target.CastShadow = false
				elseif target:IsA("Decal") then -- Textures too (a Texture is a Decal)
					target.Transparency = 1
				end
			end
		end
	end
end

-- Real weapon models (ServerStorage.Models.Weapons), per ModelSwapConfig.WeaponAttach.
-- Returns true if at least one was attached (then no placeholder weapons are used).
local function attachWeaponModels(character: Model, kitName: string): boolean
	local entries = (ModelSwapConfig.WeaponAttach :: { [string]: { ModelSwapConfig.WeaponEntry } })[kitName]
	if not entries then
		return false
	end
	local folder = Instance.new("Model")
	folder.Name = "KitWeapon"
	local found = character:FindFirstChild(ModelSwapConfig.VisualName)
	local visual = if found and found:IsA("Model") then found else nil
	local attached = 0
	for _, entry in entries do
		local source = ModelSwap.weaponTemplate(entry.Weapon)
		if not source then
			continue
		end
		local base, holder = placement(entry, character, visual)
		if not base or not holder then
			continue
		end
		local weapon = source:Clone()
		for _, part in weapon:GetDescendants() do
			if part:IsA("BasePart") then
				prepare(part)
			end
		end
		weapon:PivotTo(base) -- the weapon's pivot is its grip, the weapon along +Y
		weapon.Parent = folder
		local grip = weapon.PrimaryPart
		if entry.Swing and grip then
			-- One joint the client can animate (its other parts are welded to the grip part).
			local weld = Instance.new("Weld")
			weld.Name = "WeaponGrip"
			weld.Part0 = holder
			weld.Part1 = grip
			weld.C0 = holder.CFrame:ToObjectSpace(grip.CFrame)
			weld.C1 = CFrame.identity
			weld.Parent = grip
		else
			for _, part in weapon:GetDescendants() do
				if part:IsA("BasePart") then
					local weld = Instance.new("WeldConstraint")
					weld.Part0 = holder
					weld.Part1 = part
					weld.Parent = part
				end
			end
		end
		attached += 1
	end
	if attached == 0 then
		folder:Destroy()
		return false
	end
	folder.Parent = character
	if visual then
		hideBakedWeapons(visual, kitName)
	end
	return true
end

-- The mage's Collapse hook points (VFX Studio effects attach here later; MAX 17.11): Attachments on
-- her HumanoidRootPart, per MageKitConfig.Collapse.Hooks. Server-made, so every client sees them.
local function addCollapseHooks(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	for _, hook in MageKitConfig.Collapse.Hooks do
		if not root:FindFirstChild(hook.Name) then
			local attachment = Instance.new("Attachment")
			attachment.Name = hook.Name
			attachment.Position = hook.Offset
			attachment.Parent = root
		end
	end
end

-- noPlaceholders: the visual carries its own weapons; attach real weapon models only.
function KitVisuals.attach(character: Model, kitName: string, noPlaceholders: boolean?)
	if kitName == "Mage" then
		addCollapseHooks(character)
	end
	if character:FindFirstChild("KitWeapon") then
		return
	end
	if attachWeaponModels(character, kitName) then
		return -- real weapon models in the place; no placeholders
	end
	if noPlaceholders then
		return
	end
	if kitName == "Tank" then
		attachTank(character)
	elseif kitName == "Warrior" then
		attachWarrior(character)
	elseif kitName == "Archer" then
		attachArcher(character)
	elseif kitName == "Mage" then
		attachMage(character)
	elseif kitName == "Assassin" then
		attachAssassin(character)
	end
end

return KitVisuals
