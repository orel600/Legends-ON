task.spawn(function()
	local function set(s) workspace:SetAttribute("QACam", s) end
	set(workspace:GetAttribute("QASide")) task.wait(3)
	set(workspace:GetAttribute("QA34")) task.wait(3)
	set(workspace:GetAttribute("QABehind")) task.wait(3)
	local c = Vector3.new(3000, 305, 2994)
	local t0 = os.clock()
	while os.clock() - t0 < 10 do
		local a = math.rad(90) + (os.clock() - t0) / 10 * math.pi * 2 -- starts behind the caster (+Z)
		local p = c + Vector3.new(math.cos(a) * 0 + math.sin(a - math.rad(90)) * 0, 0, 0)
		local x, z = c.X + 34 * math.cos(a), c.Z + 34 * math.sin(a)
		set(string.format("%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,64", x, 313, z, c.X, c.Y, c.Z))
		task.wait(1 / 30)
	end
	set(workspace:GetAttribute("QABehind"))
end)
return "orbit"
