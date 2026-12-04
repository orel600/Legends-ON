--!strict
-- Zone monsters (server): a creature of a world-zone camp gets a rigged monster as its LOOK when the
-- place has the template (ServerStorage.Models.Creatures.<Template>, ZoneMonsterConfig). Looks only:
-- the creature's root box keeps doing physics, hits and pathing; the monster is welded on, massless,
-- and never collides, touches or blocks queries. No template = nothing happens.
-- The bones are posed by each client (ZoneMonsterAnimator); the server only places the model and
-- records the model frame the poses are written in.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local WildMotionConfig = require(ReplicatedStorage.Shared.Config.WildMotionConfig)
local ZoneMonsterConfig = require(ReplicatedStorage.Shared.Config.ZoneMonsterConfig)
local CreatureService = require(script.Parent.CreatureService)

local ZoneMonsterService = {}

local campIdByRoom: { [number]: string } = {}

local function template(name: string): Model?
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	local folder = if root then root:FindFirstChild(ModelSwapConfig.CreaturesFolder) else nil
	local found = if folder then folder:FindFirstChild(name) else nil
	return if found and found:IsA("Model") then found else nil
end

-- The part the whole visual hangs from: its PrimaryPart, else any part.
local function visualRoot(visual: Model): BasePart?
	local primary = visual.PrimaryPart
	if primary then
		return primary
	end
	return visual:FindFirstChildWhichIsA("BasePart", true)
end

local function findBone(visual: Model, name: string): Bone?
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("Bone") and descendant.Name == name then
			return descendant
		end
	end
	return nil
end

-- The nearest of the six axis directions (imports are turned in steps of 90 degrees).
local function snap(direction: Vector3): Vector3
	local x, y, z = math.abs(direction.X), math.abs(direction.Y), math.abs(direction.Z)
	if x >= y and x >= z then
		return Vector3.new(math.sign(direction.X), 0, 0)
	elseif y >= z then
		return Vector3.new(0, math.sign(direction.Y), 0)
	end
	return Vector3.new(0, 0, math.sign(direction.Z))
end

-- The rig's own frame (its left, up and front) in the space of the visual's pivot, read from the
-- skeleton itself, so it does not matter how the import turned the model. nil = not a usable rig.
local function rigFrame(visual: Model): CFrame?
	local hips, head = findBone(visual, "Hips"), findBone(visual, "Head")
	local leftArm, rightArm = findBone(visual, "LeftArm"), findBone(visual, "RightArm")
	if not hips or not head or not leftArm or not rightArm then
		return nil
	end
	local pivot = visual:GetPivot()
	local left = snap(pivot:VectorToObjectSpace(leftArm.WorldPosition - rightArm.WorldPosition))
	local up = snap(pivot:VectorToObjectSpace(head.WorldPosition - hips.WorldPosition))
	if math.abs(left:Dot(up)) > 0.5 then
		return nil
	end
	return CFrame.fromMatrix(Vector3.zero, left, up, left:Cross(up))
end

-- Dresses `model` as zone monster `monsterId` (ZoneMonsterConfig.Monsters key), `height` studs
-- tall. Answers whether it did (false = no template in the place, or no rig bones).
local function wear(model: Model, monsterId: string, height: number): boolean
	local monster = ZoneMonsterConfig.Monsters[monsterId]
	local root = model:FindFirstChild("HumanoidRootPart")
	if not monster or not root or not root:IsA("BasePart") then
		return false
	end
	local source = template(monster.Template)
	if not source then
		return false
	end
	if not rigFrame(source) then -- checked before the old look is taken off
		warn(`ZoneMonsterService: template {monster.Template} has no Hips / Head / LeftArm / RightArm bones`)
		return false
	end

	-- Whatever look the creature got first (its wave model or the forest skin) makes way.
	local old = model:FindFirstChild(ModelSwapConfig.VisualName)
	if old then
		old:Destroy()
	end
	local skin = model:FindFirstChild("ForestSkin")
	if skin then
		skin:Destroy()
	end
	-- ...and so does its forest animator (it would look for the old model's skeleton)
	CollectionService:RemoveTag(model, WildMotionConfig.Tag)

	local visual = source:Clone()
	visual.Name = ModelSwapConfig.VisualName
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = false
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
			descendant.Massless = true
		elseif descendant:IsA("Humanoid") or descendant:IsA("AnimationController") then
			descendant:Destroy() -- on the runtime clone only: nothing may fight the code-driven bones
		end
	end
	local hang = visualRoot(visual)
	if not hang then
		visual:Destroy()
		return false
	end

	-- Turn its front to the creature's facing (Roblox faces -Z; the poses are written for a model
	-- frame with front +Z, up +Y, left +X), fit the height, stand it on the bottom of the body box.
	local frame = rigFrame(visual)
	if not frame then
		visual:Destroy()
		return false
	end
	local modelFrame = root.CFrame.Rotation * CFrame.Angles(0, math.pi, 0)
	visual:PivotTo(modelFrame * frame:Inverse() + visual:GetPivot().Position)
	local _, size = visual:GetBoundingBox()
	if size.Y > 0.01 then
		visual:ScaleTo(visual:GetScale() * height / size.Y)
	end
	local box, scaled = visual:GetBoundingBox()
	local feet = (root.CFrame * CFrame.new(0, -root.Size.Y / 2, 0)).Position
	visual:PivotTo(visual:GetPivot() + (feet + Vector3.new(0, scaled.Y / 2, 0) - box.Position))

	-- ONE weld from the creature's root to the visual's root; the rig's own joints stay, so the
	-- Bones deform freely. Parts with no joint at all are held to the visual root.
	local jointed: { [BasePart]: boolean } = { [hang] = true }
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("JointInstance") or descendant:IsA("WeldConstraint") then
			if descendant.Part0 then
				jointed[descendant.Part0] = true
			end
			if descendant.Part1 then
				jointed[descendant.Part1] = true
			end
		end
	end
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("BasePart") and not jointed[descendant] then
			local hold = Instance.new("WeldConstraint")
			hold.Part0 = hang
			hold.Part1 = descendant
			hold.Parent = descendant
		end
	end
	-- Hit box: the creature's own root is smaller than the dressed model, so shots at the head or
	-- arms would pass through. One invisible part that only answers hit queries.
	local fitted, fittedSize = visual:GetBoundingBox()
	local hitBox = Instance.new("Part")
	hitBox.Name = ZoneMonsterConfig.HitBoxName
	hitBox.Size = Vector3.new(
		fittedSize.X * ZoneMonsterConfig.HitBoxWidthScale,
		fittedSize.Y * ZoneMonsterConfig.HitBoxHeightScale,
		fittedSize.Z * ZoneMonsterConfig.HitBoxWidthScale
	)
	hitBox.CFrame = fitted -- same orientation as the box, so the size axes line up
	hitBox.Transparency = 1
	hitBox.Anchored = false
	hitBox.CanCollide = false
	hitBox.CanTouch = false
	hitBox.CanQuery = true
	hitBox.Massless = true
	hitBox.CastShadow = false
	local hold = Instance.new("WeldConstraint")
	hold.Part0 = root
	hold.Part1 = hitBox
	hold.Parent = hitBox
	hitBox.Parent = model

	local weld = Instance.new("WeldConstraint")
	weld.Name = "ZoneMonsterWeld"
	weld.Part0 = root
	weld.Part1 = hang
	weld.Parent = hang

	-- The model frame the poses are written in (front +Z, up +Y, the monster's left +X), stored in
	-- the space of each part that owns Bones, so clients never depend on where the creature stands.
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:FindFirstChildWhichIsA("Bone", true) then
			descendant:SetAttribute(ZoneMonsterConfig.FrameAttribute, descendant.CFrame.Rotation:Inverse() * modelFrame)
		end
	end

	local glow = monster.Glow
	if glow then
		local bone = findBone(visual, glow.Bone)
		if bone then
			local light = Instance.new("PointLight")
			light.Name = "ZoneMonsterGlow"
			light.Color = glow.Color
			light.Brightness = glow.Brightness
			light.Range = glow.Range
			light.Shadows = false
			light.Parent = bone -- a Bone is an Attachment: the light follows the posed bone
		end
	end

	local flame = monster.Flame
	if flame then
		local bone = findBone(visual, flame.Bone)
		if bone then
			-- an Attachment under the bone, placed once from the rest pose, so the fire follows the bone
			local spot = Instance.new("Attachment")
			spot.Name = "ZoneMonsterFlame"
			spot.Parent = bone
			local offset = modelFrame:VectorToWorldSpace(flame.At * height)
			-- upright at rest: the Meshy head bone's up axis points backwards, which blew the fire sideways
			spot.WorldCFrame = CFrame.new(bone.TransformedWorldCFrame.Position + offset) * modelFrame.Rotation
			local fire = Instance.new("ParticleEmitter")
			fire.Name = "Flame"
			fire.Texture = "rbxasset://textures/particles/fire_main.dds"
			fire.Color = ColorSequence.new(flame.Color, Color3.fromRGB(255, 210, 120))
			fire.LightEmission = 0.9
			fire.LightInfluence = 0
			fire.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, flame.Size),
				NumberSequenceKeypoint.new(1, 0),
			})
			fire.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.2),
				NumberSequenceKeypoint.new(1, 1),
			})
			fire.Lifetime = NumberRange.new(0.4, 0.7)
			fire.Speed = NumberRange.new(1.5, 3)
			fire.SpreadAngle = Vector2.new(12, 12)
			fire.EmissionDirection = Enum.NormalId.Top
			fire.Acceleration = Vector3.new(0, 4, 0)
			fire.Rate = 16 -- light on phones
			fire.Parent = spot
		end
	end

	visual.Parent = model
	root.Transparency = 1
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		head.Transparency = 1
	end
	model:SetAttribute("DisplayName", monster.DisplayName)
	model:SetAttribute(ZoneMonsterConfig.HeightAttribute, height)
	-- The health bar floats over the monster's head, not over the (lower) hit box.
	model:SetAttribute(ZoneMonsterConfig.BarOffsetAttribute, height - root.Size.Y / 2 + ZoneMonsterConfig.BarGap)
	model:SetAttribute(ZoneMonsterConfig.MonsterAttribute, monsterId)
	model:SetAttribute("WindupFillTransparency", ZoneMonsterConfig.WindupFillTransparency)
	CollectionService:AddTag(model, ZoneMonsterConfig.Tag)
	return true
end

local function dress(model: Model)
	local room = model:GetAttribute("Room")
	local typeId = model:GetAttribute("Creature")
	local campId = if type(room) == "number" then campIdByRoom[room] else nil
	if not campId or type(typeId) ~= "string" then
		return
	end
	local byType = ZoneMonsterConfig.Camps[campId]
	local entry = if byType then byType[typeId] else nil
	local monster = if entry then ZoneMonsterConfig.Monsters[entry.Monster] else nil
	if entry and monster then
		wear(model, entry.Monster, monster.Height * entry.Scale)
	end
end

-- Other systems (the world boss, WorldBossService) dress their own creatures as a zone monster at
-- any height. Call it after the creature is parented (and after ModelSwap.applyCreature).
function ZoneMonsterService.wear(model: Model, monsterId: string, height: number): boolean
	return wear(model, monsterId, height)
end

function ZoneMonsterService.start()
	for i, def in WildConfig.Camps do
		if ZoneMonsterConfig.Camps[def.Id] then
			campIdByRoom[WildConfig.FirstRoomId + i] = def.Id
		end
	end
	-- CreatureService.start() makes this folder and runs before us (server/init.server), and the name
	-- comes from CreatureService itself: ModelSwapConfig.CreaturesFolder names the TEMPLATE folder in
	-- ServerStorage, which only happens to be spelled the same. A plain WaitForChild would wait for
	-- ever if the order ever changed, and because start() is called straight through, every service
	-- after this one would never start - gear, gather, shop, story, pets, errands, the lot.
	local name = CreatureService.FOLDER_NAME
	local creatures = workspace:WaitForChild(name, ZoneMonsterConfig.FolderWaitSeconds)
	if not creatures then
		warn(
			`[ZoneMonster] no workspace.{name} after {ZoneMonsterConfig.FolderWaitSeconds}s:`
				.. " zone monsters keep the placeholder look (CreatureService must start first)"
		)
		return
	end
	creatures.ChildAdded:Connect(function(child: Instance)
		if child:IsA("Model") then
			task.defer(function() -- after ModelSwap.applyCreature (same frame as parenting)
				if child.Parent then
					dress(child)
				end
			end)
		end
	end)
end

return ZoneMonsterService
