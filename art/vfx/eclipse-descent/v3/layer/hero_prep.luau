-- hero_prep.luau (ours; Client, MeteorV4Game test copy, after Title -> Mage -> Play): HUD out of shot, V4 QA clock
local RS=game.ReplicatedStorage local pg=game.Players.LocalPlayer.PlayerGui
local hid=RS:FindFirstChild("QA_HiddenHud") or Instance.new("Folder") hid.Name="QA_HiddenHud" hid.Parent=RS
local n=0 for _,g in pg:GetChildren() do if g:IsA("ScreenGui") then g.Parent=hid n+=1 end end
workspace:SetAttribute("QAClean", true) workspace:SetAttribute("QAClock", 14)
return ("moved %d ScreenGuis, layer prepared=%s"):format(n, tostring(RS.EclipseDescent:GetAttribute("Prepared")))
