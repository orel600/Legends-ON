--!strict
-- A soft dark disc on the ground under every hero body (Nir 4.12: "the character looks like it's
-- floating"). Asta 3 measured the feet already 0.11 studs into the grass: what is missing is a
-- shadow, which phones at low graphics quality never draw. Two flat discs (a darker core inside a
-- fainter rim) read as a soft blob shadow, the common Roblox RPG trick. Client only, local parts,
-- one short raycast per hero per frame, only for heroes near the camera.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)

local Cfg = ModelSwapConfig.HeroShadow

local HeroShadow = {}

type Blob = { core: Part, rim: Part }

local blobs: { [Model]: Blob } = {}
local folder: Folder
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false

local function disc(diameter: number, transparency: number): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(0.02, diameter, diameter)
	part.Color = Color3.new(0, 0, 0)
	part.Material = Enum.Material.SmoothPlastic
	part.Transparency = transparency
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = folder
	return part
end

local function drop(character: Model)
	local blob = blobs[character]
	if blob then
		blob.core:Destroy()
		blob.rim:Destroy()
		blobs[character] = nil
	end
end

local function step()
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local ignore: { Instance } = { folder }
	local live: { [Model]: BasePart } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if character and root and root:IsA("BasePart") then
			table.insert(ignore, character)
			if
				character:FindFirstChild(ModelSwapConfig.VisualName)
				and (root.Position - eye).Magnitude <= Cfg.MaxDistance
			then
				live[character] = root
			end
		end
	end
	params.FilterDescendantsInstances = ignore
	for character in blobs do
		if not live[character] then
			drop(character)
		end
	end
	for character, root in live do
		local hit = workspace:Raycast(root.Position, Vector3.new(0, -Cfg.MaxDrop, 0), params)
		local blob = blobs[character]
		if not hit then
			if blob then
				blob.core.Transparency, blob.rim.Transparency = 1, 1
			end
			continue
		end
		if not blob then
			blob = { core = disc(Cfg.CoreDiameter, 1), rim = disc(Cfg.RimDiameter, 1) }
			blobs[character] = blob
		end
		-- fainter the higher the hero is above the ground (a jump), gone at MaxDrop
		local fade = math.clamp((root.Position.Y - hit.Position.Y) / Cfg.MaxDrop, 0, 1)
		local at = CFrame.new(hit.Position + hit.Normal * 0.04, hit.Position + hit.Normal * 0.04 + hit.Normal)
			* CFrame.Angles(0, math.rad(90), 0)
		blob.core.CFrame = at
		blob.rim.CFrame = at * CFrame.new(-0.005, 0, 0)
		blob.core.Transparency = Cfg.CoreTransparency + (1 - Cfg.CoreTransparency) * fade
		blob.rim.Transparency = Cfg.RimTransparency + (1 - Cfg.RimTransparency) * fade
	end
end

function HeroShadow.start()
	if not Cfg.Enabled then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "HeroShadowsLocal"
	folder.Parent = workspace
	RunService.RenderStepped:Connect(step)
end

return HeroShadow
