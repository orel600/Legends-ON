--!strict
-- Shopkeeper looks (server): a town keeper whose name is in KeeperLookConfig gets a rigged 3D model
-- as its LOOK when the place has the template (ServerStorage.Models.Keepers.<Template>). Looks
-- only: the greybox keeper stays (hidden) with its prompt, name and lines. No template = nothing
-- happens. The bones are posed by each client (KeeperAnimator); the server only places the model
-- and records the model frame the poses are written in.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local KeeperLookConfig = require(ReplicatedStorage.Shared.Config.KeeperLookConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)

local KeeperLookService = {}

local function template(name: string): Model?
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	local folder = if root then root:FindFirstChild(KeeperLookConfig.FolderName) else nil
	local found = if folder then folder:FindFirstChild(name) else nil
	return if found and found:IsA("Model") then found else nil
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
-- (Same method as the zone monsters, proven in Studio on Meshy rigs.)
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

local function dress(keeper: Model)
	local look = KeeperLookConfig.Keepers[keeper.Name]
	local body = keeper:FindFirstChild("Body")
	if not look or not body or not body:IsA("BasePart") or keeper:FindFirstChild(KeeperLookConfig.VisualName) then
		return
	end
	local source = template(look.Template)
	if not source then
		return
	end
	if not rigFrame(source) then
		warn(`KeeperLookService: template {look.Template} has no Hips / Head / LeftArm / RightArm bones`)
		return
	end

	if look.StandOffset then
		keeper:PivotTo(body.CFrame * CFrame.new(look.StandOffset) * body.CFrame:ToObjectSpace(keeper:GetPivot()))
	end

	local visual = source:Clone()
	visual.Name = KeeperLookConfig.VisualName
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true -- keepers never move: no welds, no physics
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
		elseif descendant:IsA("Humanoid") or descendant:IsA("AnimationController") then
			descendant:Destroy() -- nothing may fight the code-driven bones
		end
	end

	-- Turn its front to the keeper's facing (Roblox faces -Z; the poses are written for a model
	-- frame with front +Z, up +Y, left +X), fit the height, stand it where the greybox feet were.
	local frame = rigFrame(visual)
	if not frame then
		visual:Destroy()
		return
	end
	local modelFrame = body.CFrame.Rotation * CFrame.Angles(0, math.pi, 0)
	visual:PivotTo(modelFrame * frame:Inverse() + visual:GetPivot().Position)
	local _, size = visual:GetBoundingBox()
	if size.Y > 0.01 then
		visual:ScaleTo(visual:GetScale() * look.Height / size.Y)
	end
	-- By the bounding box, not the pivot: imported pivots can sit off the body.
	local box, scaled = visual:GetBoundingBox()
	local feet = (body.CFrame * CFrame.new(0, -KeeperLookConfig.BodyCenterHeight, 0)).Position
	visual:PivotTo(visual:GetPivot() + (feet + Vector3.new(0, scaled.Y / 2 + look.FootOffset, 0) - box.Position))
	visual:SetAttribute(KeeperLookConfig.FrameAttribute, modelFrame)

	-- Hide the greybox; its Body keeps the prompt (prompts work on invisible parts).
	for _, descendant in keeper:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Transparency = 1
			descendant.CastShadow = false
		elseif descendant:IsA("Decal") then
			descendant.Transparency = 1
		end
	end
	visual.Parent = keeper
	CollectionService:AddTag(keeper, KeeperLookConfig.Tag)
end

function KeeperLookService.start()
	local town = workspace:FindFirstChild(TownConfig.FolderName)
	if not town then
		return
	end
	for _, descendant in town:GetDescendants() do
		if descendant:IsA("Model") and KeeperLookConfig.Keepers[descendant.Name] then
			dress(descendant)
		end
	end
end

return KeeperLookService
