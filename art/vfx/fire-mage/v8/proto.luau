local TEX = (function()
return {
	fps = 15,
	A = {
		"rbxassetid://97624526867527",
		"rbxassetid://128631428609563",
		"rbxassetid://113657081852167",
		"rbxassetid://81484486620263",
		"rbxassetid://85363407416383",
		"rbxassetid://77178505855961",
		"rbxassetid://87808975708468",
		"rbxassetid://76842908553194",
		"rbxassetid://115663645196245",
		"rbxassetid://112685339967693",
		"rbxassetid://124891678043517",
		"rbxassetid://138652251721950",
		"rbxassetid://90373292893690",
		"rbxassetid://72246453460795",
		"rbxassetid://95402491063727",
		"rbxassetid://120252734108601",
		"rbxassetid://97780004088877",
		"rbxassetid://97029702150983",
		"rbxassetid://112655556152568",
		"rbxassetid://128926928377981",
		"rbxassetid://84228707879445",
		"rbxassetid://131346430504206",
		"rbxassetid://134739758715887",
		"rbxassetid://95367955113085",
	},
	B = {
		"rbxassetid://137924778991356",
		"rbxassetid://77935725741231",
		"rbxassetid://107013518051318",
		"rbxassetid://136281022059795",
		"rbxassetid://139555582084658",
		"rbxassetid://131071175138403",
		"rbxassetid://129604567741696",
		"rbxassetid://122636606182269",
		"rbxassetid://95643408491338",
		"rbxassetid://88580147066286",
		"rbxassetid://94228492533334",
		"rbxassetid://125869722556614",
		"rbxassetid://121631993178984",
		"rbxassetid://75418878009392",
		"rbxassetid://98592040920384",
		"rbxassetid://113693002433399",
		"rbxassetid://113229790873251",
		"rbxassetid://125647345991056",
		"rbxassetid://88039524348248",
		"rbxassetid://71225104846623",
		"rbxassetid://102034299721777",
		"rbxassetid://84066332880582",
		"rbxassetid://81230181863718",
		"rbxassetid://111981834489558",
	},
	RIM = {
		"rbxassetid://105627906143189",
		"rbxassetid://105171072700847",
		"rbxassetid://123236633678359",
		"rbxassetid://91009684271762",
		"rbxassetid://126656151928415",
		"rbxassetid://95763731311602",
		"rbxassetid://101235929482803",
		"rbxassetid://91426558441900",
		"rbxassetid://71478754880402",
		"rbxassetid://113409327455434",
		"rbxassetid://70641790087263",
		"rbxassetid://117099591712221",
		"rbxassetid://136767879313747",
		"rbxassetid://95846751004362",
		"rbxassetid://117513821746983",
		"rbxassetid://93726021047243",
		"rbxassetid://104892065828008",
		"rbxassetid://131254109586063",
		"rbxassetid://116665897272624",
		"rbxassetid://99356694105540",
		"rbxassetid://123533810806803",
		"rbxassetid://139618575713222",
		"rbxassetid://92976100863883",
		"rbxassetid://83202010958067",
	},
}
end)()
-- V8 prototype: one curved section of the V5 wave (back face, 9 middle lanes, frozen mid-curl), covered by flat
-- curved Beams wearing the simulated flame flipbook (texture swap + two-beam crossfade). Runs for DUR seconds.
local DUR = 75
local RIG = require(game.Players.LocalPlayer.PlayerScripts.Client.VFX.Inferno.WaveRig5)
local v = Vector3.new
local old = workspace:FindFirstChild("V8Proto")
if old then old:Destroy() end
local holder = Instance.new("Part")
holder.Name = "V8Proto" holder.Anchored = true holder.CanCollide = false holder.CanQuery = false holder.Transparency = 1
holder.Size = Vector3.one holder.Parent = workspace
local function pts(stage, lane)
	local a = RIG.stages[stage][lane]
	local o = {}
	for i = 1, 16 do o[i] = v(a[3 * i - 2], a[3 * i - 1], a[3 * i]) / 100 end
	return o
end
local base = CFrame.lookAt(v(3000, 300, 3010), v(3000, 300, 2990)) * CFrame.new(0, 0, -16)
holder.CFrame = base
local NL = #RIG.stages[1]
local W = 22 / (NL - 1)
local beams = {}
local rng = Random.new(7)
local function mk(p0, p1, t0, t1, width, set, off, rate, fin)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	local R = holder.CFrame.RightVector
	local side = R
	local side1 = R
	if fin then -- lies in the profile plane: its width runs along the profile's normal (the body's thickness)
		side = t0:Cross(R).Unit
		side1 = t1:Cross(R).Unit
	end
	a0.Parent = holder a1.Parent = holder
	a0.WorldCFrame = CFrame.fromMatrix(p0, t0, side)
	a1.WorldCFrame = CFrame.fromMatrix(p1, t1, side1)
	local pair = {}
	for k = 1, 2 do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a0, a1
		b.FaceCamera = false
		b.Segments = 16
		b.Width0, b.Width1 = width, width * 0.9
		local L = (p1 - p0).Magnitude
		b.CurveSize0, b.CurveSize1 = L * 0.38, L * 0.38
		if fin then -- rim: tongues point out of the surface, the sheet streams along the profile
			b.TextureMode = Enum.TextureMode.Wrap
			b.TextureLength = 2 * width
			b.TextureSpeed = 0.3
			b.Brightness = 0.55
		else
			b.TextureMode = Enum.TextureMode.Stretch
			b.TextureSpeed = 0
		end
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Brightness = 1.6
		b.Color = ColorSequence.new(Color3.new(1, 1, 1))
		b.Transparency = NumberSequence.new(1)
		b.ZOffset = 0
		b.Texture = TEX[set][1]
		b.Parent = holder
		pair[k] = b
	end
	table.insert(beams, { pair = pair, set = set, off = off, rate = rate })
end
local function world(p) return base:PointToWorldSpace(v(p.Z, p.Y, p.X)) end
local stage = tonumber(workspace:GetAttribute("V8Stage")) or 6
for l = 5, 13 do
	local body = (l - 5) % 3 == 1
	local P = pts(stage, l)
	local Wp = {}
	for i = 1, 16 do Wp[i] = world(P[i]) end
	local function tan(i)
		local a, b = Wp[math.max(i - 1, 1)], Wp[math.min(i + 1, 16)]
		return (b - a).Unit
	end
	-- two coordinated surfaces per lane: ground -> shoulder, shoulder -> crest; their flames overlap
	if body then mk(Wp[1], Wp[10], tan(1), tan(10), W * 7.5, (l % 2 == 0) and "A" or "B", rng:NextInteger(0, 23), rng:NextNumber(0.85, 1.15))
	mk(Wp[7], Wp[16], tan(7), tan(16), W * 6.5, (l % 2 == 0) and "B" or "A", rng:NextInteger(0, 23), rng:NextNumber(0.85, 1.15)) end
	if l == 5 or l == 9 or l == 13 then
		mk(Wp[1], Wp[10], tan(1), tan(10), 3.6, "RIM", rng:NextInteger(0, 23), rng:NextNumber(0.85, 1.15), true)
		mk(Wp[7], Wp[16], tan(7), tan(16), 3.6, "RIM", rng:NextInteger(0, 23), rng:NextNumber(0.85, 1.15), true)
	end
end
local function ends(x) -- both ends of every surface fade out: no cut edges
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, x),
		NumberSequenceKeypoint.new(0.85, x),
		NumberSequenceKeypoint.new(1, 1),
	})
end
local CP = game:GetService("ContentProvider")
local all = {}
for _, s in { "A", "B", "RIM" } do for _, id in TEX[s] do table.insert(all, id) end end
CP:PreloadAsync(all)
local t0 = os.clock()
local con
con = game:GetService("RunService").RenderStepped:Connect(function()
	local t = os.clock() - t0
	if t > DUR or not holder.Parent then con:Disconnect() holder:Destroy() return end
	local n = #TEX.A
	for _, b in beams do
		local f = (t * TEX.fps * b.rate + b.off)
		local k = math.floor(f) % n
		local w = f - math.floor(f)
		local A, B = b.pair[1], b.pair[2]
		local ta, tb = TEX[b.set][k + 1], TEX[b.set][(k + 1) % n + 1]
		if A.Texture ~= ta then A.Texture = ta end
		if B.Texture ~= tb then B.Texture = tb end
		A.Transparency = ends(w)
		B.Transparency = ends(1 - w)
	end
end)
return "proto " .. #beams .. " surfaces"
