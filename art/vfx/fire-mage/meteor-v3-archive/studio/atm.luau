local L = game.Lighting
local a = L:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
a.Density = 0.3; a.Offset = 0.1; a.Color = Color3.fromRGB(199, 170, 150); a.Decay = Color3.fromRGB(106, 90, 80); a.Glare = 0; a.Haze = 1.2
a.Parent = L
return "atm"
