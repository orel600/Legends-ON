--!strict
-- Weapon look for kits, welded to the default character. PLACEHOLDER parts until ARI's meshes are in:
-- to swap, put a Model at TankKitConfig.Visuals.TemplatePath (e.g. ReplicatedStorage.Assets.Tank.Rod,
-- rod along its X axis, ball at +X); it is cloned for both rods instead of the placeholder parts.
-- All parts are massless and never collide, touch or block hit queries.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ArmorGradeConfig = require(ReplicatedStorage.Shared.Config.ArmorGradeConfig)
local Bench = require(ReplicatedStorage.Shared.Config.BenchmarkLookConfig)
local TankKitConfig = require(ReplicatedStorage.Shared.Config.TankKitConfig)
local WarriorKitConfig = require(ReplicatedStorage.Shared.Config.WarriorKitConfig)
local ArcherKitConfig = require(ReplicatedStorage.Shared.Config.ArcherKitConfig)
local MageKitConfig = require(ReplicatedStorage.Shared.Config.MageKitConfig)
local AssassinKitConfig = require(ReplicatedStorage.Shared.Config.AssassinKitConfig)

local BoneMount = require(script.Parent.BoneMount)
local ModelSwap = require(script.Parent.ModelSwap)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)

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

local function findAsset(path: { string }): Instance?
	local current: Instance = ReplicatedStorage
	for _, name in path do
		local child = current:FindFirstChild(name)
		if not child then
			return nil
		end
		current = child
	end
	return current
end

local function findTemplate(): Model?
	local found = findAsset(Visuals.TemplatePath)
	return if found and found:IsA("Model") then found else nil
end

-- The look set's colour for a character's player (TankKitConfig.Visuals.Sets).
local function setColor(character: Model): Color3
	-- the armour colourway wins (QUINN 4.12: the ball glow stayed purple on molten / blood), then TankSet
	local player = Players:GetPlayerFromCharacter(character)
	local id: any = character:GetAttribute(Visuals.ColorwayAttribute)
	if id == nil and player then
		id = player:GetAttribute(Visuals.ColorwayAttribute)
	end
	if id == nil and player then
		id = player:GetAttribute(Visuals.SetAttribute)
	end
	local color: Color3? = nil
	if type(id) == "string" then
		for name, c in Visuals.Sets do
			if string.lower(name) == string.lower(id) then
				color = c
			end
		end
	end
	return color or Visuals.Sets[Visuals.DefaultSet]
end

-- Recolour the rods' head glow + emissive tint to the set (no-op on placeholder rods).
local function applySet(character: Model)
	local folder = character:FindFirstChild("KitWeapon")
	if not folder or folder:GetAttribute("TankRods") ~= true then
		return
	end
	local color = setColor(character)
	for _, d in folder:GetDescendants() do
		if d:IsA("ParticleEmitter") and d.Name == "HeadAura" then
			d.Color = ColorSequence.new(color)
		elseif d:IsA("SurfaceAppearance") and d.Name == "RodLook" then
			pcall(function()
				(d :: any).EmissiveTint = color
			end)
		end
	end
end

-- The grade ladder's weapon detail (DANA grades ladder, WeaponDetailFrom): below that grade a graded
-- Tank's rods are plain dark (#1A1620, ArmorGradeConfig.PlainWeaponColor) with the picked checker
-- (RodLook) set aside; from it, the checker. The grade = the Weapon slot's (no loot weapon = Common).
-- Interim until ARI's plain-head rod variant lands (then a template swap instead).
local STASH = "RodLookStash" -- (a SurfaceAppearance renders only as a MeshPart's direct child)
local function applyWeaponGrade(character: Model)
	local folder = character:FindFirstChild("KitWeapon")
	if not folder or folder:GetAttribute("TankRods") ~= true then
		return
	end
	-- (the rods ARE the Tank's: the character's Kit attribute may not be set yet when they are built,
	-- QUINN retake dbd280a: the checker showed at G1-G2)
	local kit = "Tank"
	local spec = if ArmorGradeConfig.covers(kit) then ArmorGradeConfig.Classes[kit] else nil
	local from = if spec then spec.WeaponDetailFrom else nil
	local plain = false
	if from then
		local worn = character:GetAttribute(ArmorGradeConfig.GradeAttributePrefix .. "Weapon")
		local grade = ArmorGradeConfig.grade(worn) or "Common"
		plain = ArmorGradeConfig.Grades[grade].Rank < ArmorGradeConfig.Grades[from].Rank
	end
	for _, d in folder:GetDescendants() do
		if not d:IsA("MeshPart") then
			continue
		end
		local stash = d:FindFirstChild(STASH)
		local look = d:FindFirstChild("RodLook")
		if plain and look then
			if not stash then
				stash = Instance.new("Configuration")
				stash.Name = STASH
				stash.Parent = d
			end
			d:SetAttribute("DetailColor", d.Color)
			d:SetAttribute("DetailMaterial", d.Material.Name)
			look.Parent = stash
			d.Color = ArmorGradeConfig.PlainWeaponColor
			d.Material = Enum.Material.SmoothPlastic
		elseif not plain and stash then
			local kept = stash:FindFirstChild("RodLook")
			if kept then
				kept.Parent = d
			end
			local color, material = d:GetAttribute("DetailColor"), d:GetAttribute("DetailMaterial")
			if typeof(color) == "Color3" then
				d.Color = color
			end
			if type(material) == "string" then
				pcall(function()
					d.Material = (Enum.Material :: any)[material]
				end)
			end
			stash:Destroy()
		end
	end
	if not plain then
		applySet(character) -- (a checker put back gets the set's tint again)
	end
	if RunService:IsStudio() then
		print(
			`[KitVisuals] {character.Name} rods: weapon grade {character:GetAttribute(
				ArmorGradeConfig.GradeAttributePrefix .. "Weapon"
			) or "-"}, detail from {from or "-"} -> {if plain then "plain #1A1620" else "checker"}`
		)
	end
end

-- ARI's body SurfaceAppearance on every body MeshPart of the Tank rig (not the hidden baked weapons).
local function applyBodyLook(visual: Model?)
	local look = findAsset(Visuals.BodyLookPath)
	if not visual or not look or not look:IsA("SurfaceAppearance") then
		return
	end
	local baked = ModelSwapConfig.BakedWeaponParts.Tank or {}
	for _, d in visual:GetDescendants() do
		if d:IsA("MeshPart") and not table.find(baked, d.Name) and not d:FindFirstChildOfClass("SurfaceAppearance") then
			look:Clone().Parent = d
		end
	end
end

-- One rod (along X) with the ball near +X and the grip ring at -X, placed at `cframe`.
local function buildRod(name: string, cframe: CFrame, parent: Instance): Model
	local template = findTemplate()
	if template then
		local rod = template:Clone()
		rod.Name = name
		-- Each part keeps its authored place around the template's origin (the rod's middle), turned by
		-- TemplateTurn: the export's ball end came out at -X (QUINN 12.03: every rod hung flipped, and
		-- the Model's own pivot is its bounding box, ~0.19 off the middle).
		local turn = CFrame.Angles(0, math.rad(Visuals.TemplateTurnDegrees), 0)
		for _, descendant in rod:GetDescendants() do
			if descendant:IsA("BasePart") then
				prepare(descendant)
				descendant.CFrame = cframe * turn * descendant.CFrame
			end
		end
		-- the rod's logical frame (middle, +X = ball) is its pivot: attachTank poses every part from
		-- it (QUINN 12.03: left at the template's old pivot, the fists closed on the ball)
		rod.WorldPivot = cframe
		-- The template's BallGlow (head glow, ball) and Grip attachments were authored in Blender space
		-- (ball +X), but in Roblox the mesh's ball is at -X: the same mirror the 180 turn fixes on the
		-- back (Orel 12.03: the fists held the ball end). Mirrored here until Rod.rbxmx is fixed.
		if Visuals.TemplateAttachmentsMirrored then
			for _, d in rod:GetDescendants() do
				if d:IsA("Attachment") and (d.Name == "BallGlow" or d.Name == "Grip") then
					d.Position = Vector3.new(-d.Position.X, d.Position.Y, d.Position.Z)
				end
			end
		end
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

-- The tank's rods move between the back (out of combat) and the fists (in combat, ARI's v2 clips).
-- Every rod part has ONE Weld whose Part0 / C0 swap between the two holders: the back holder (the
-- torso, or on a rig a proxy on its UpperTorso Bone) and its hand holder (a proxy on the rig's hand
-- Bone at TankKitConfig.Visuals.Hands' grip; plain R15: the hand part).
local ARMED_POSE = "HandC0"
-- (defined further down, with the other weapon mounts; attachTank uses them)
local boneMount: (character: Model, bone: Bone, rest: CFrame, name: string) -> BasePart?
local rigBone: (visual: Model?, name: string?) -> Bone?
local hideBakedWeapons: (visual: Model, kitName: string) -> ()
local BACK_POSE = "BackC0"

-- The rod in the fist, from the template mesh itself (QUINN 12.03: every frame-based guess failed).
-- The rod's reference part carries a "Grip" Attachment at the ring (ARI) and the "BallGlow" one at
-- the ball. Without "Grip", it is placed on the ball axis Visuals.TemplateGripFromPart studs from the
-- part's centre, opposite the ball. Returns the part, the grip's offset in that part, and the ball
-- direction in that part's space; nil for the placeholder rods (they use the plain-parts formula).
local function rodGrip(rod: Model): (BasePart?, CFrame?, Vector3?)
	for _, d in rod:GetDescendants() do
		if d:IsA("Attachment") and d.Name == "BallGlow" and d.Parent and d.Parent:IsA("BasePart") then
			local part = d.Parent :: BasePart
			local grip = part:FindFirstChild("Grip")
			local gripPos = if grip and grip:IsA("Attachment")
				then grip.Position
				else -d.Position.Unit * Visuals.TemplateGripFromPart
			local axis = d.Position - gripPos
			if axis.Magnitude < 0.01 then
				return nil, nil, nil
			end
			return part, CFrame.new(gripPos), axis.Unit
		end
	end
	return nil, nil, nil
end

-- The rotation taking `from` onto +Y (the grip's ball direction, attach-spec.md).
local function toUp(from: Vector3): CFrame
	local dot = math.clamp(from:Dot(Vector3.yAxis), -1, 1)
	local axis = from:Cross(Vector3.yAxis)
	if axis.Magnitude < 1e-4 then
		return if dot > 0 then CFrame.identity else CFrame.Angles(math.pi, 0, 0)
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(dot))
end

local function setTankArmed(character: Model, armed: boolean)
	local folder = character:FindFirstChild("KitWeapon")
	if not folder or folder:GetAttribute("TankRods") ~= true then
		return
	end
	if (character:GetAttribute(Visuals.ArmedAttribute) == true) == armed then
		return
	end
	for _, weld in folder:GetDescendants() do
		if weld:IsA("Weld") and weld.Name == "RodPose" then
			local holder = weld:FindFirstChild(if armed then "HandHolder" else "BackHolder")
			local c0 = weld:GetAttribute(if armed then ARMED_POSE else BACK_POSE)
			if holder and holder:IsA("ObjectValue") and holder.Value and typeof(c0) == "CFrame" then
				weld.Part0 = holder.Value :: BasePart
				weld.C0 = c0
			end
		end
	end
	local chain = folder:FindFirstChild("Chain")
	if chain and chain:IsA("BasePart") then
		chain.Transparency = if armed then 1 else 0
	end
	local rope = folder:FindFirstChild("HandChain")
	if rope and rope:IsA("RopeConstraint") then
		rope.Enabled = armed
		rope.Visible = armed -- (a disabled rope still draws: QUINN 12.03 saw two chains on the back)
	end
	character:SetAttribute(Visuals.ArmedAttribute, if armed then true else nil)
end

-- In combat = any action state but Idle (attacks, guard, skills, charge, stagger); back on the back
-- SheathSeconds after the last one.
local function watchTankCombat(character: Model)
	local stamp = 0
	local function update()
		local state = character:GetAttribute(CombatConfig.ActionStateAttribute)
		if state == "Dead" or state == "Downed" then
			stamp += 1
			setTankArmed(character, false) -- (no rods drawn on a fallen Tank)
			return
		end
		if state ~= nil and state ~= "Idle" then
			stamp += 1
			setTankArmed(character, true)
			return
		end
		stamp += 1
		local mine = stamp
		task.delay(Visuals.SheathSeconds, function()
			if stamp == mine and character.Parent then
				setTankArmed(character, false)
			end
		end)
	end
	local connection = character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(update)
	local gone: RBXScriptConnection
	gone = character.AncestryChanged:Connect(function()
		if not character.Parent then
			connection:Disconnect()
			gone:Disconnect()
		end
	end)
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
	local found = character:FindFirstChild(ModelSwapConfig.VisualName)
	local visual = if found and found:IsA("Model") then found else nil
	local folder = Instance.new("Model")
	folder.Name = "KitWeapon"
	folder:SetAttribute("TankRods", true)
	local base = torso.CFrame
	local function placed(offset: Vector3, rollDegrees: number): CFrame
		return base * CFrame.new(offset) * CFrame.Angles(0, 0, math.rad(rollDegrees))
	end
	-- Both rods on the back (TankKitConfig.Visuals.Mount), crossed, balls up behind the shoulders.
	local rods = {
		Right = buildRod("RodRight", placed(mount.RodRight.Offset, mount.RodRight.RollDegrees), folder),
		Left = buildRod("RodLeft", placed(mount.RodLeft.Offset, mount.RodLeft.RollDegrees), folder),
	}
	-- Chain across the lower back, between the grip rings.
	local chain = newPart(
		"Chain",
		Enum.PartType.Cylinder,
		Vector3.new(mount.Chain.Length, Visuals.ChainThickness, Visuals.ChainThickness),
		Visuals.ChainColor,
		folder
	)
	chain.Material = Visuals.ChainMaterial
	chain.CFrame = placed(mount.Chain.Offset, mount.Chain.RollDegrees)

	-- The back holder: on a rig, a proxy riding its torso Bone (the rods follow the body's animation).
	local back: BasePart = torso
	local torsoBone = rigBone(visual, mount.Attach)
	if torsoBone then
		back = boneMount(character, torsoBone, torso.CFrame, "MountProxy_TankRods") or torso
	end

	local ends: { [string]: Attachment } = {}
	for side, rod in rods do
		local spec = Visuals.Hands[side]
		-- the hand holder and the grip's rest pose (the server never animates: rest = now)
		local hand: BasePart? = nil
		local rest: CFrame? = nil
		local bone = rigBone(visual, spec.Bone)
		if bone then
			rest = bone.WorldCFrame * spec.Grip
			hand = boneMount(character, bone, rest :: CFrame, `GripProxy_TankRod{side}`)
		else
			local part = character:FindFirstChild(spec.Bone)
			if part and part:IsA("BasePart") then
				rest = part.CFrame * spec.Grip
				hand = part
			end
		end
		local pivot = rod:GetPivot() -- the back pose
		-- the frame that `pivot` takes in the fist: grip point at `rest`, ball along rest's +Y
		local gripPart, gripOffset, ballDir = rodGrip(rod)
		local inHand: CFrame? = nil
		if rest and gripPart and gripOffset and ballDir then
			local partInHand = rest * toUp(ballDir) * gripOffset:Inverse()
			inHand = partInHand * gripPart.CFrame:ToObjectSpace(pivot)
		elseif rest then
			inHand = rest * CFrame.new(0, Visuals.GripFromCentre, 0) * CFrame.Angles(0, 0, math.pi / 2)
		end
		for _, part in rod:GetDescendants() do
			if part:IsA("BasePart") then
				local weld = Instance.new("Weld")
				weld.Name = "RodPose"
				weld.Part0 = back
				weld.Part1 = part
				weld.C0 = back.CFrame:ToObjectSpace(part.CFrame)
				weld:SetAttribute(BACK_POSE, weld.C0)
				local backHolder = Instance.new("ObjectValue")
				backHolder.Name = "BackHolder"
				backHolder.Value = back
				backHolder.Parent = weld
				if hand and inHand then
					local world = inHand * pivot:ToObjectSpace(part.CFrame)
					weld:SetAttribute(ARMED_POSE, hand.CFrame:ToObjectSpace(world))
					local handHolder = Instance.new("ObjectValue")
					handHolder.Name = "HandHolder"
					handHolder.Value = hand
					handHolder.Parent = weld
				end
				weld.Parent = part
			end
		end
		-- the chain's end at this rod's grip ring (the mesh's own grip point; placeholder: the far end)
		local holder = gripPart or rod.PrimaryPart or rod:FindFirstChildWhichIsA("BasePart", true)
		if holder then
			local ring = Instance.new("Attachment")
			ring.Name = "ChainEnd"
			if gripPart and gripOffset then
				ring.CFrame = gripOffset
				ring.Parent = holder
			else
				ring.Parent = holder -- (parent first: WorldCFrame on an unparented attachment is local)
				ring.WorldCFrame = pivot * CFrame.new(-Visuals.RodLength / 2, 0, 0)
			end
			ends[side] = ring
		end
	end
	weldAll(chain, back)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = back
	weld.Part1 = chain
	weld.Parent = chain
	-- In the hands: a visible rope between the two rings (slack, or taut at 3.8); off on the back.
	if ends.Right and ends.Left then
		local rope = Instance.new("RopeConstraint")
		rope.Name = "HandChain"
		rope.Attachment0 = ends.Right
		rope.Attachment1 = ends.Left
		rope.Length = Visuals.HandChainLength
		rope.Visible = false
		rope.Thickness = Visuals.HandChainThickness
		rope.Color = BrickColor.new(Visuals.ChainColor)
		rope.Enabled = false
		rope.Parent = folder
	end
	folder.Parent = character
	if visual then
		hideBakedWeapons(visual, "Tank")
	end
	applyBodyLook(visual)
	applySet(character)
	local player = Players:GetPlayerFromCharacter(character)
	if player then
		local function reapply()
			applySet(character)
		end
		local connections = {
			player:GetAttributeChangedSignal(Visuals.SetAttribute):Connect(reapply),
			player:GetAttributeChangedSignal(Visuals.ColorwayAttribute):Connect(reapply),
		}
		character.Destroying:Once(function()
			for _, connection in connections do
				connection:Disconnect()
			end
		end)
	end
	character:GetAttributeChangedSignal(Visuals.ColorwayAttribute):Connect(function()
		applySet(character)
	end)
	applyWeaponGrade(character)
	character:GetAttributeChangedSignal(ArmorGradeConfig.GradeAttributePrefix .. "Weapon"):Connect(function()
		applyWeaponGrade(character)
	end)
	-- the ladder is benchmark-only for the Tank: the live switch re-checks the rods too
	local benchFlip = workspace:GetAttributeChangedSignal(Bench.Attribute):Connect(function()
		applyWeaponGrade(character)
	end)
	character.Destroying:Once(function()
		benchFlip:Disconnect()
	end)
	watchTankCombat(character)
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

-- Weapon mounts on a rigged visual's Bones: BoneMount (shared with the armour), gated by RiggedGrip.
function boneMount(character: Model, bone: Bone, rest: CFrame, name: string): BasePart?
	return BoneMount.mount(character, bone, rest, name)
end

-- The rig's Bone named `name` when the visual is rigged and RiggedGrip is on, else nil.
function rigBone(visual: Model?, name: string?): Bone?
	if ModelSwapConfig.RiggedGrip == "Off" then
		return nil
	end
	return BoneMount.find(visual, name)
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
	local turn = correction * degrees(entry.RigGripRotationDegrees) -- per-weapon rigged grip turn (nil = none)
	local palm = CFrame.new(entry.RigGripPalmOffset or Vector3.zero)
	local rest = if grip then grip.WorldCFrame * palm * turn else bone.WorldCFrame * palm * turn
	local proxy = boneMount(character, bone, rest, `GripProxy_{entry.Hand}_{entry.Weapon}`)
	if not proxy then
		return nil, nil
	end
	-- the proxy stays on the grip; only the weapon shifts (the client's carry hold relies on it)
	return rest * CFrame.new(entry.RigGripOffset or Vector3.zero), proxy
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
				return grip.WorldCFrame * correction * degrees(entry.RigGripRotationDegrees) * CFrame.new(
					entry.RigGripOffset or Vector3.zero
				),
					grip.Parent :: BasePart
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
			-- R15GripRotationDegrees: the correction points +Y up along the hanging arm (into the shoulder).
			local turn = if entry.R15GripRotationDegrees then degrees(entry.R15GripRotationDegrees) else correction
			return grip.WorldCFrame * turn, hand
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
function hideBakedWeapons(visual: Model, kitName: string)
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
		local source = ModelSwap.weaponTemplate(
			entry.Weapon,
			entry.TemplatePath,
			entry.TemplateGrip,
			entry.TemplateGripRotationDegrees
		)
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

-- ARI's bow: the set colour (ArcherKitConfig.BowLook) as the BowLook EmissiveTint and the string's colour.
-- No-op on the placeholder bow (no BowLook there).
local function bowColor(character: Model): Color3
	local look = ArcherKitConfig.BowLook
	local player = Players:GetPlayerFromCharacter(character)
	local id: any = character:GetAttribute(look.ColorwayAttribute)
	if id == nil and player then
		id = player:GetAttribute(look.ColorwayAttribute)
	end
	if type(id) == "string" then
		for name, c in look.Sets do
			if string.lower(name) == string.lower(id) then
				return c
			end
		end
	end
	return look.Sets[look.DefaultSet]
end

local function applyBowLook(character: Model)
	local folder = character:FindFirstChild("KitWeapon")
	if not folder then
		return
	end
	local look = ArcherKitConfig.BowLook
	local color = bowColor(character)
	for _, d in folder:GetDescendants() do
		if d:IsA("SurfaceAppearance") and d.Name == look.LookName then
			pcall(function()
				(d :: any).EmissiveTint = color
			end)
		elseif d:IsA("Beam") and d.Name == look.StringName then
			d.Color = ColorSequence.new(color)
		end
	end
end

-- The bow's string: a Beam between its nock attachments, once (the authored bow has none).
local function addBowString(character: Model)
	local folder = character:FindFirstChild("KitWeapon")
	if not folder then
		return
	end
	local look = ArcherKitConfig.BowLook
	local top = folder:FindFirstChild(look.StringTop, true)
	local bottom = folder:FindFirstChild(look.StringBottom, true)
	if not (top and top:IsA("Attachment") and bottom and bottom:IsA("Attachment")) then
		return
	end
	local holder = top.Parent
	if not holder or holder:FindFirstChild(look.StringName) then
		return
	end
	local beam = Instance.new("Beam")
	beam.Name = look.StringName
	beam.Attachment0 = top
	beam.Attachment1 = bottom
	beam.Width0 = look.StringWidth
	beam.Width1 = look.StringWidth
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.Brightness = look.StringBrightness
	beam.Segments = 1
	beam.Parent = holder
end

-- Archer with ARI's bow: string + set colour now, and again whenever the colourway changes.
local function watchBowLook(character: Model)
	if not character:FindFirstChild(ArcherKitConfig.BowLook.LookName, true) then
		return -- the placeholder bow
	end
	addBowString(character)
	applyBowLook(character)
	local attribute = ArcherKitConfig.BowLook.ColorwayAttribute
	local connections = {
		character:GetAttributeChangedSignal(attribute):Connect(function()
			applyBowLook(character)
		end),
	}
	local player = Players:GetPlayerFromCharacter(character)
	if player then
		table.insert(
			connections,
			player:GetAttributeChangedSignal(attribute):Connect(function()
				applyBowLook(character)
			end)
		)
	end
	character.Destroying:Once(function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end)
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
		if kitName == "Archer" then
			watchBowLook(character)
		end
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
