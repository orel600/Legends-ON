local L = game.Lighting
local kids = {}
for _, c in L:GetChildren() do table.insert(kids, c.ClassName .. ":" .. c.Name) end
return ("ClockTime=%.2f Brightness=%.2f Exposure=%.2f Ambient=%s OutdoorAmbient=%s GlobalShadows=%s | %s"):format(L.ClockTime, L.Brightness,
	L.ExposureCompensation, tostring(L.Ambient), tostring(L.OutdoorAmbient), tostring(L.GlobalShadows), table.concat(kids, ","))
