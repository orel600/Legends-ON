--!strict
-- Shoulder-cap follow for armour on rigged visuals (ArmorSetConfig Follow pieces; ARI's FIT_NOTES REV
-- D3 "Cap mount for BOB"). Client only, every client, purely visual; nothing is sent.
-- Each frame: the cap follows the torso Bone fully, plus the upper arm's rotation RELATIVE to the
-- torso (vs. rest), as axis-angle scaled per torso axis (X lateral 0.30, Y vertical 0.40, Z front
-- 0.85), applied about the shoulder joint:
--   delta = (torso^-1 * arm).Rotation * armRest.Rotation^-1      (torso frame)
--   cap   = torso * T(joint) * scaled(delta) * T(-joint) * pieceRest
-- Run after the frame's animation step (PreSimulation), so it reads the pose being rendered (the
-- RenderStepped follow of the grip spike lagged / mixed poses: QUINN's Plan B measurement).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ArmorSetConfig = require(ReplicatedStorage.Shared.Config.ArmorSetConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)

local ArmorCapFollow = {}

local localPlayer = Players.LocalPlayer

type Cap = {
	weld: Weld,
	torso: Bone?,
	arm: Bone?,
	character: Model?,
	scale: Vector3,
	joint: Vector3,
	armRest: CFrame,
	pieceRest: CFrame,
}
local caps: { [Weld]: Cap } = {}

local function attr<T>(weld: Weld, name: string, kind: string, default: T): T
	local value = weld:GetAttribute(name)
	return if typeof(value) == kind then value :: any else default
end

local function track(instance: Instance)
	if not instance:IsA("Weld") or caps[instance] then
		return
	end
	caps[instance] = {
		weld = instance,
		torso = nil,
		arm = nil,
		character = nil,
		scale = attr(instance, "Scale", "Vector3", Vector3.zero),
		joint = attr(instance, "Joint", "Vector3", Vector3.zero),
		armRest = attr(instance, "ArmRest", "CFrame", CFrame.identity),
		pieceRest = attr(instance, "PieceRest", "CFrame", CFrame.identity),
	}
end

local function bone(visual: Instance, name: unknown): Bone?
	if type(name) ~= "string" then
		return nil
	end
	for _, descendant in visual:GetDescendants() do -- Bones only (same-named Attachments exist)
		if descendant:IsA("Bone") and descendant.Name == name then
			return descendant
		end
	end
	return nil
end

local function resolve(cap: Cap): boolean
	if cap.torso and cap.torso.Parent and cap.arm and cap.arm.Parent then
		return true
	end
	local character = cap.weld:FindFirstAncestorWhichIsA("Model")
	while character and not character:FindFirstChildOfClass("Humanoid") do
		character = character:FindFirstAncestorWhichIsA("Model")
	end
	local visual = if character then character:FindFirstChild(ModelSwapConfig.VisualName) else nil
	if not character or not visual then
		return false
	end
	cap.character = character
	cap.torso = bone(visual, cap.weld:GetAttribute("TorsoBone"))
	cap.arm = bone(visual, cap.weld:GetAttribute("ArmBone"))
	return cap.torso ~= nil and cap.arm ~= nil
end

local function step()
	local camera = workspace.CurrentCamera
	for weld, cap in caps do
		if not weld.Parent then
			caps[weld] = nil
			continue
		end
		local root = weld.Part0
		if not root or not resolve(cap) then
			continue
		end
		if camera and cap.character ~= localPlayer.Character then
			if (root.Position - camera.CFrame.Position).Magnitude > ModelSwapConfig.RiggedAnimateMaxDistance then
				continue
			end
		end
		local torso = (cap.torso :: Bone).TransformedWorldCFrame
		local arm = (cap.arm :: Bone).TransformedWorldCFrame
		local delta = torso:ToObjectSpace(arm).Rotation * cap.armRest.Rotation:Inverse()
		local axis, angle = delta:ToAxisAngle()
		local scaled = axis * angle * cap.scale
		local rotation = if scaled.Magnitude > 1e-5
			then CFrame.fromAxisAngle(scaled.Unit, scaled.Magnitude)
			else CFrame.identity
		local pivot = CFrame.new(cap.joint)
		local world = torso * pivot * rotation * pivot:Inverse() * cap.pieceRest
		weld.C0 = root.CFrame:ToObjectSpace(world)
	end
end

function ArmorCapFollow.start()
	local any = false
	for _, set in ArmorSetConfig.Worn do
		any = any or set ~= nil
	end
	if not any then
		return -- no kit wears armour: nothing to follow
	end
	for _, instance in CollectionService:GetTagged(ArmorSetConfig.CapFollowTag) do
		track(instance)
	end
	CollectionService:GetInstanceAddedSignal(ArmorSetConfig.CapFollowTag):Connect(track)
	CollectionService:GetInstanceRemovedSignal(ArmorSetConfig.CapFollowTag):Connect(function(instance: Instance)
		if instance:IsA("Weld") then
			caps[instance] = nil
		end
	end)
	RunService.PreSimulation:Connect(step)
end

return ArmorCapFollow
