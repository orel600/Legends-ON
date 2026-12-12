local AS = game:GetService("AssetService")
local RS = game:GetService("ReplicatedStorage")
local f = RS:FindFirstChild("Meteor5Assets") or Instance.new("Folder")
f.Name = "Meteor5Assets"; f.Parent = RS
local old = f:FindFirstChild("FM_Meteor") if old then old:Destroy() end
local p = AS:CreateMeshPartAsync(Content.fromUri("rbxassetid://97382480658651"), { CollisionFidelity = Enum.CollisionFidelity.Box })
p.Name = "FM_Meteor"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
p.Size = p.Size * (7 / p.Size.X)
local sa = Instance.new("SurfaceAppearance")
sa.ColorMapContent = Content.fromUri("rbxassetid://117122738213107")
sa.NormalMapContent = Content.fromUri("rbxassetid://138772674496449")
sa.RoughnessMapContent = Content.fromUri("rbxassetid://103196247664051")
sa.EmissiveMaskContent = Content.fromUri("rbxassetid://112572324801705")
sa.EmissiveTint = Color3.fromRGB(255, 150, 60); sa.EmissiveStrength = 3
sa.Parent = p
p.Parent = f
return "ok " .. p.MeshId .. " " .. tostring(p.Size)
