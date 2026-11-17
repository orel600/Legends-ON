--!strict
-- Plan B of the rigged-visual grip spike (ModelSwapConfig.RiggedGrip = "Follow"; docs/tech/
-- rigged-visuals.md step c). Client only, every client, purely visual; nothing is sent.
-- The server welds each hand weapon to an invisible grip proxy whose "GripFollowWeld" (tagged
-- RiggedGripFollowTag) joins it to the character root at the hand Bone's REST pose. Every frame this
-- re-poses that weld to the Bone's ANIMATED pose (TransformedWorldCFrame x the rest grip offset), so
-- the weapon (and any swing on its own weld, e.g. Stormrend) rides the animated hand.
-- Characters farther than RiggedAnimateMaxDistance are skipped (their visuals do not animate anyway).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)

local RigGripFollow = {}

local localPlayer = Players.LocalPlayer

type Follow = { weld: Weld, bone: Bone?, offset: CFrame, character: Model? }
local follows: { [Weld]: Follow } = {}

local function track(instance: Instance)
	if not instance:IsA("Weld") or follows[instance] then
		return
	end
	local offset = instance:GetAttribute("BoneOffset")
	follows[instance] = {
		weld = instance,
		bone = nil,
		offset = if typeof(offset) == "CFrame" then offset else CFrame.identity,
		character = nil,
	}
end

-- The weld's character and its visual's hand bone (looked up once, again if it went away).
local function resolve(follow: Follow): Bone?
	local bone = follow.bone
	if bone and bone.Parent then
		return bone
	end
	local weld = follow.weld
	local character = weld:FindFirstAncestorWhichIsA("Model")
	while character and not character:FindFirstChildOfClass("Humanoid") do
		character = character:FindFirstAncestorWhichIsA("Model")
	end
	if not character then
		return nil
	end
	follow.character = character
	local visual = character:FindFirstChild(ModelSwapConfig.VisualName)
	local name = weld:GetAttribute("BoneName")
	follow.bone = nil
	if visual and type(name) == "string" then
		for _, descendant in visual:GetDescendants() do -- Bones only (same-named Attachments exist)
			if descendant:IsA("Bone") and descendant.Name == name then
				follow.bone = descendant
				break
			end
		end
	end
	return follow.bone
end

local function step()
	local camera = workspace.CurrentCamera
	for weld, follow in follows do
		if not weld.Parent then
			follows[weld] = nil
			continue
		end
		local root = weld.Part0
		local bone = resolve(follow)
		if not root or not bone then
			continue
		end
		if camera and follow.character ~= localPlayer.Character then
			local distance = (root.Position - camera.CFrame.Position).Magnitude
			if distance > ModelSwapConfig.RiggedAnimateMaxDistance then
				continue
			end
		end
		weld.C0 = root.CFrame:ToObjectSpace(bone.TransformedWorldCFrame * follow.offset)
	end
end

function RigGripFollow.start()
	if ModelSwapConfig.RiggedGrip ~= "Follow" then
		return -- Off / Constraint: nothing to do on the client
	end
	for _, instance in CollectionService:GetTagged(ModelSwapConfig.RiggedGripFollowTag) do
		track(instance)
	end
	CollectionService:GetInstanceAddedSignal(ModelSwapConfig.RiggedGripFollowTag):Connect(track)
	CollectionService:GetInstanceRemovedSignal(ModelSwapConfig.RiggedGripFollowTag):Connect(function(instance: Instance)
		if instance:IsA("Weld") then
			follows[instance] = nil
		end
	end)
	RunService.RenderStepped:Connect(step)
end

return RigGripFollow
