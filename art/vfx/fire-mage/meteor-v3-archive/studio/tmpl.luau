local AS = game:GetService("AssetService")
local RS = game:GetService("ReplicatedStorage")
local f = RS:FindFirstChild("Meteor5Assets") or Instance.new("Folder")
f.Name = "Meteor5Assets"; f.Parent = RS
local old = f:FindFirstChild("FM_Meteor") if old then old:Destroy() end
local p = AS:CreateMeshPartAsync(Content.fromUri("rbxassetid://71615538973323"), { CollisionFidelity = Enum.CollisionFidelity.Box })
p.Name = "FM_Meteor"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
p.Size = p.Size * (7 / p.Size.X)
local sa = Instance.new("SurfaceAppearance")
sa.ColorMapContent = Content.fromUri("rbxassetid://118810730604974")
sa.NormalMapContent = Content.fromUri("rbxassetid://102058717879651")
sa.RoughnessMapContent = Content.fromUri("rbxassetid://113005084992620")
sa.EmissiveMaskContent = Content.fromUri("rbxassetid://93985496671354")
sa.EmissiveTint = Color3.fromRGB(255, 150, 60); sa.EmissiveStrength = 3
sa.Parent = p
p.Parent = f
return "ok " .. p.MeshId .. " " .. tostring(p.Size)
