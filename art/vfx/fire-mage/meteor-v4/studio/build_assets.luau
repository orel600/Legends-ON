-- Edit-mode builder (run with execute_luau / studio.mjs luau ... Edit in a TEST place): recreates
-- ReplicatedStorage.MeteorV4Assets from the LegendsOn group uploads. SurfaceAppearance maps can only be set in Edit
-- (plugin capability), so the runtime clones these prebuilt models.
--   MeteorA_ShellCore: rock shell (SurfaceAppearance, AlphaMode Transparency: the fissures are cut) over a Neon core
--   MeteorB_Overlay:   one Neon shell with the maps in AlphaMode Overlay (kept for the A/B and for the thrown chunks)
local InsertService = game:GetService("InsertService")
local RS = game:GetService("ReplicatedStorage")
local MODEL = 116698742200775
local MAPS = {
	color = "rbxassetid://119296388473050",
	normal = "rbxassetid://132180523539239",
	rough = "rbxassetid://117862260272235",
	emit = "rbxassetid://138759693606326",
}
local SIZE = 7.5 -- studs across the shell's longest side (scaled per cast at runtime)
local HOT = Color3.fromRGB(255, 120, 30)

local src = InsertService:LoadAsset(MODEL)
local shell, core
for _, d in src:GetDescendants() do
	if d:IsA("MeshPart") then
		if string.find(d.Name, "Core") then
			core = d
		else
			shell = d
		end
	end
end
assert(shell and core, "meteor model parts not found")
local k = SIZE / math.max(shell.Size.X, shell.Size.Y, shell.Size.Z)

local function sa(alpha: Enum.AlphaMode): SurfaceAppearance
	local s = Instance.new("SurfaceAppearance")
	s.AlphaMode = alpha
	s.ColorMap = MAPS.color
	s.NormalMap = MAPS.normal
	s.RoughnessMap = MAPS.rough
	s.EmissiveMaskContent = Content.fromUri(MAPS.emit)
	s.EmissiveTint = Color3.fromRGB(255, 150, 55)
	s.EmissiveStrength = 4
	return s
end

local function part(from: MeshPart, name: string): MeshPart
	local p = from:Clone()
	p.Name = name
	for _, c in p:GetChildren() do
		c:Destroy()
	end
	p.Size = from.Size * k
	p.Anchored = true
	p.CanCollide = false
	p.CFrame = CFrame.new()
	return p
end

local folder = RS:FindFirstChild("MeteorV4Assets")
if folder then
	folder:Destroy()
end
folder = Instance.new("Folder")
folder.Name = "MeteorV4Assets"

local a = Instance.new("Model")
a.Name = "MeteorA_ShellCore"
local aShell = part(shell, "Shell")
aShell.Material = Enum.Material.SmoothPlastic
sa(Enum.AlphaMode.Transparency).Parent = aShell
aShell.Parent = a
local aCore = part(core, "Core")
aCore.Material = Enum.Material.Neon
aCore.Color = HOT
aCore.Parent = a
a.PrimaryPart = aShell
a.Parent = folder

local b = Instance.new("Model")
b.Name = "MeteorB_Overlay"
local bShell = part(shell, "Shell")
bShell.Material = Enum.Material.Neon
bShell.Color = HOT
sa(Enum.AlphaMode.Overlay).Parent = bShell
bShell.Parent = b
b.PrimaryPart = bShell
b.Parent = folder

folder.Parent = RS
src:Destroy()
return "MeteorV4Assets built: shell " .. tostring(aShell.Size) .. " core " .. tostring(aCore.Size)
