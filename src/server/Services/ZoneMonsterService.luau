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
local ZoneMonsterConfig = require(ReplicatedStorage.Shared.Config.ZoneMonsterConfig)

local ZoneMonsterService = {}

local campIdByRoom: { [number]: string } = {}

local function template(name: string): Model?
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	local folder = if root then root:FindFirstChild(ModelSwapConfig.CreaturesFolder) else nil
	local found = if folder then folder:FindFirstChild(name) else nil
	return if found and found:IsA("Model") then found else nil
end

-- The part the whole visual hangs from: the one that owns the Bones' skin joint if there is one,
-- else the PrimaryPart, else any part.
local function visualRoot(visual: Model): BasePart?
	local primary = visual.PrimaryPart
	if primary then
		return primary
	end
	return visual:FindFirstChildWhichIsA("BasePart", true)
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
	local root = model:FindFirstChild("HumanoidRootPart")
	if not entry or not monster or not root or not root:IsA("BasePart") then
		return
	end
	local source = template(monster.Template)
	if not source or not source:FindFirstChildWhichIsA("Bone", true) then
		return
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
		return
	end

	-- Turn its front to the creature's facing, fit the height, stand it on the bottom of the body box.
	local facing = root.CFrame.Rotation * CFrame.Angles(0, math.rad(monster.FacingYawDegrees), 0)
	local height = monster.Height * entry.Scale
	visual:PivotTo(facing + visual:GetPivot().Position)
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
		if descendant:IsA("JointInstance") then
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
	local weld = Instance.new("WeldConstraint")
	weld.Name = "ZoneMonsterWeld"
	weld.Part0 = root
	weld.Part1 = hang
	weld.Parent = hang

	-- The model frame the poses are written in (front +Z, up +Y, the monster's left +X), stored in
	-- the space of each part that owns Bones, so clients never depend on where the creature stands.
	local modelFrame = root.CFrame.Rotation * CFrame.Angles(0, math.pi, 0)
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:FindFirstChildWhichIsA("Bone", true) then
			descendant:SetAttribute(ZoneMonsterConfig.FrameAttribute, descendant.CFrame.Rotation:Inverse() * modelFrame)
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
	model:SetAttribute(ZoneMonsterConfig.MonsterAttribute, entry.Monster)
	CollectionService:AddTag(model, ZoneMonsterConfig.Tag)
end

function ZoneMonsterService.start()
	for i, def in WildConfig.Camps do
		if ZoneMonsterConfig.Camps[def.Id] then
			campIdByRoom[WildConfig.FirstRoomId + i] = def.Id
		end
	end
	local creatures = workspace:WaitForChild("Creatures")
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
