-- ARI 4.12: floor check for every sample clip on Orel's own avatar (the game's heroes are the players' avatars).
-- Spawns one R15 rig from Orel's HumanoidDescription (falls back to the default R15), standing on the Baseplate
-- exactly as a Humanoid would (HRP bottom at HipHeight above the floor), then the client plays every clip in
-- ReplicatedStorage.Clips and logs the feet (FloorCheck.client.luau).
local Players = game:GetService("Players")
Players.CharacterAutoLoads = false
local USER_ID = 11982446898
local ok, desc = pcall(function()
	return Players:GetHumanoidDescriptionFromUserId(USER_ID)
end)
if not ok then
	desc = Instance.new("HumanoidDescription")
end
local rig = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
rig.Name = "Hero"
local hrp = rig.HumanoidRootPart
local hum = rig.Humanoid
hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
rig:PivotTo(CFrame.new(0, hum.HipHeight + hrp.Size.Y / 2, 0) * CFrame.Angles(0, math.rad(150), 0))
hrp.Anchored = true
rig.Parent = workspace
workspace:SetAttribute("HeroHipHeight", hum.HipHeight)
workspace:SetAttribute("HeroFromAvatar", ok)
workspace:SetAttribute("AS6Ready", true)
