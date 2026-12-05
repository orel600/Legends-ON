--!strict
-- Mounting things on a RIGGED visual's Bones (weapons: KitVisuals; armour: ArmorMount).
-- A mount is an invisible proxy Part at `rest` (the world pose while the rig is at rest; the server
-- never animates, so bone.WorldCFrame IS the rest pose), held on the Bone at the rest offset. The
-- mounted model welds to the proxy, so its own joints (a weapon's swing weld) still work on top.
--   "Constraint" (Plan A, verified on owner + 2nd client): a RigidConstraint proxy -> Bone.
--   "Follow" (Plan B, dormant): a Weld from the character root, re-posed by the client every frame.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)

local BoneMount = {}

local function proxyPart(name: string, rest: CFrame): Part
	local proxy = Instance.new("Part")
	proxy.Name = name
	proxy.Size = Vector3.new(0.2, 0.2, 0.2)
	proxy.Transparency = 1
	proxy.CanCollide = false
	proxy.CanTouch = false
	proxy.CanQuery = false
	proxy.Massless = true
	proxy.CFrame = rest
	return proxy
end

-- A proxy riding `bone` (mode defaults to ModelSwapConfig.RiggedGrip; "Off" counts as Constraint).
function BoneMount.mount(character: Model, bone: Bone, rest: CFrame, name: string, mode: string?): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local offset = bone.WorldCFrame:ToObjectSpace(rest)
	local proxy = proxyPart(name, rest)
	if (mode or ModelSwapConfig.RiggedGrip) ~= "Follow" then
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

-- `part` (already at its rest pose) held on `bone` at that offset by its own RigidConstraint: the
-- proxy's job without the proxy (ArmorMount's one-MeshPart pieces, ArmorSetConfig.DirectMount).
function BoneMount.attachDirect(part: BasePart, bone: Bone)
	local attachment = Instance.new("Attachment")
	attachment.Name = "BoneGrip"
	attachment.CFrame = part.CFrame:ToObjectSpace(bone.WorldCFrame) -- part * this = the bone
	attachment.Parent = part
	local constraint = Instance.new("RigidConstraint")
	constraint.Name = "BoneGripConstraint"
	constraint.Attachment0 = attachment
	constraint.Attachment1 = bone
	constraint.Parent = part
end

-- A proxy on a Weld from the character root at `rest`, for a client to re-pose every frame (the
-- armour's shoulder caps). `tag` + `attributes` tell the client how. Returns the proxy.
function BoneMount.clientDriven(
	character: Model,
	rest: CFrame,
	name: string,
	tag: string,
	attributes: { [string]: any }
): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local proxy = proxyPart(name, rest)
	local weld = Instance.new("Weld")
	weld.Name = "ClientDrivenWeld"
	weld.Part0 = root
	weld.Part1 = proxy
	weld.C0 = root.CFrame:ToObjectSpace(rest)
	for key, value in attributes do
		weld:SetAttribute(key, value)
	end
	weld.Parent = proxy
	CollectionService:AddTag(weld, tag)
	proxy.Parent = character
	return proxy
end

-- The Bone named `name` in a RIGGED visual, else nil.
function BoneMount.find(visual: Model?, name: string?): Bone?
	if not visual or not name or visual:GetAttribute(ModelSwapConfig.RiggedAttribute) ~= true then
		return nil
	end
	-- Bones ONLY: the import also carries short-named Attachments ("LeftFoot", "RightFoot", "Root",
	-- "Neck", ...) that a plain recursive FindFirstChild returns first (QUINN: the boots).
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("Bone") and descendant.Name == name then
			return descendant
		end
	end
	return nil
end

return BoneMount
