--!strict
-- Weapon look for kits, welded to the default character. PLACEHOLDER parts until ARI's meshes are in:
-- to swap, put a Model at TankKitConfig.Visuals.TemplatePath (e.g. ReplicatedStorage.Assets.Tank.Rod,
-- rod along its X axis, ball at +X); it is cloned for both rods instead of the placeholder parts.
-- All parts are massless and never collide, touch or block hit queries.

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
local function attachWeaponModels(character: Model, kitName: string): boolean
	local entries = (ModelSwapConfig.WeaponAttach :: { [string]: any })[kitName]
	if not entries then
		return false
	end
	local folder = Instance.new("Model")
	folder.Name = "KitWeapon"
	local visual = character:FindFirstChild(ModelSwapConfig.VisualName)
	local attached = 0
	for _, entry in entries do
		local source = ModelSwap.weaponTemplate(entry.Weapon)
		local holder = (if visual then visual:FindFirstChild(entry.Attach, true) else nil)
			or character:FindFirstChild(entry.Attach)
		if source and holder and holder:IsA("BasePart") then
			local grip = if entry.Grip ~= "" then holder:FindFirstChild(entry.Grip) else nil
			local base = if grip and grip:IsA("Attachment") then grip.WorldCFrame else holder.CFrame
			local rotation = entry.RotationDegrees
			local weapon = source:Clone()
			for _, part in weapon:GetDescendants() do
				if part:IsA("BasePart") then
					prepare(part)
				end
			end
			-- Pivot at the grip, weapon along +Y.
			weapon:PivotTo(
				base
					* CFrame.new(entry.Offset)
					* CFrame.Angles(math.rad(rotation.X), math.rad(rotation.Y), math.rad(rotation.Z))
			)
			weapon.Parent = folder
			for _, part in weapon:GetDescendants() do
				if part:IsA("BasePart") then
					local weld = Instance.new("WeldConstraint")
					weld.Part0 = holder
					weld.Part1 = part
					weld.Parent = part
				end
			end
			attached += 1
		end
	end
	if attached == 0 then
		folder:Destroy()
		return false
	end
	folder.Parent = character
	return true
end

function KitVisuals.attach(character: Model, kitName: string)
	if character:FindFirstChild("KitWeapon") then
		return
	end
	if attachWeaponModels(character, kitName) then
		return -- real weapon models in the place; no placeholders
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
