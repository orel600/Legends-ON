--!nocheck
-- EclipseDescentDriver v3 (ours; same as v2 plus Layer.prepare at load and the flip count in Perf; StarterPlayerScripts in the scratch benchmark/daylight places only).
-- On the kit's own film cue "V" (tools/cast.luau), when ReplicatedStorage.EclipseDescent.Enabled is true, plays the
-- EclipseDescentLayer over the UNMODIFIED Eclipse V of the CrimsonCaster: it reads where the kit will land (the same
-- target rule as KitEclipse, via the kit's own Body.feet) and follows the kit's sun part; it never calls the kit's
-- move functions. With Enabled false it only measures (frame time, landing point), so A and B run the same driver.
-- Clock: Body.play's (PreSimulation, dt clamped 1/240..1/20) from the cue, like the kit's own beats.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local kit = RS:WaitForChild("CrimsonKit")
local cfgFolder = RS:WaitForChild("EclipseDescent")
local Layer = require(cfgFolder:WaitForChild("EclipseDescentLayer"))
Layer.bind(kit)
task.spawn(function()
	local ok = Layer.prepare()
	cfgFolder:SetAttribute("Prepared", ok)
end)
local Body = require(kit:WaitForChild("Body"))
local Fx = require(kit:WaitForChild("Fx"))

local SUN_R = 5.2

local function clock(fn)
	local t = 0
	local conn
	conn = RunService.PreSimulation:Connect(function(dt)
		t += math.clamp(dt, 1 / 240, 1 / 20)
		local ok, finished = pcall(fn, t)
		if not ok then warn("[EclipseDescent] " .. tostring(finished)) end
		if not ok or finished then conn:Disconnect() end
	end)
end

-- KitEclipse.luau:75-94 target(), reproduced read-only (nearest humanoid in front -> ground point)
local function landing(character)
	local S = Body.feet(character)
	if not S then return nil end
	local best, bestD = nil, 40
	for _, m in workspace:GetDescendants() do
		if m:IsA("Humanoid") and m.Parent ~= character and m.Parent:IsA("Model") then
			local root = m.Parent:FindFirstChild("HumanoidRootPart")
			if root then
				local rel = S:PointToObjectSpace(root.Position)
				if rel.Z < -2 and rel.Magnitude < bestD and math.abs(rel.X) < -rel.Z * 1.2 then
					best, bestD = m.Parent, rel.Magnitude
				end
			end
		end
	end
	local rel = if best then S:PointToObjectSpace(best.HumanoidRootPart.Position) * Vector3.new(1, 0, 1) else Vector3.new(0, 0, -20)
	return S * Vector3.new(rel.X, 0, math.clamp(rel.Z, -30, -12)), S
end
-- KitEclipse.luau:123 sunAt = (S * CFrame.new(0, SUN_UP, 1)).Position, SUN_UP 18 (read-only copy of the rule);
-- the drop ends at ground + (0, 1.5, 0) (KitEclipse.luau:175)
local SUN_UP = 18

-- the kit's sun: the "Eclipse" holder carrying a PointLight of range r * 2.2 (Eclipse.luau:276-278)
local function findSun(after)
	for _, p in Fx.folder():GetChildren() do
		if p:IsA("BasePart") and p.Name == "Eclipse" and (p:GetAttribute("EDSeen") or 0) >= 0 then
			local l = p:FindFirstChildOfClass("PointLight")
			if l and math.abs(l.Range - SUN_R * 2.2) < 0.05 and (p:GetAttribute("EDBorn") or after) >= after then
				return p
			end
		end
	end
	return nil
end
Fx.folder().ChildAdded:Connect(function(p) p:SetAttribute("EDBorn", os.clock()) end)

local function onV(t0)
	local caster = CollectionService:GetTagged("CrimsonCaster")[1]
	if not caster then return end
	local G, S = landing(caster)
	if not G then return end
	local A = (S * CFrame.new(0, SUN_UP, 1)).Position
	local enabled = Layer.enabled()
	cfgFolder:SetAttribute("Ground", G)
	cfgFolder:SetAttribute("LastEnabled", enabled)
	Layer.resetStats()
	local sun = nil
	local done = {}
	-- frame-time and live-particle sampler over the move (both A and B)
	local frames, sum, maxDt, peak, peakT, last = 0, 0, 0, 0, 0, os.clock()
	local rs = RunService.RenderStepped:Connect(function(dt)
		frames += 1
		sum += dt
		maxDt = math.max(maxDt, dt)
		local l = Layer.liveEstimate()
		if l > peak then peak, peakT = l, os.clock() - t0 end
	end)
	task.delay(6.5, function()
		rs:Disconnect()
		local s = Layer.stats
		cfgFolder:SetAttribute("Perf", ("enabled=%s frames=%d avgMs=%.2f maxMs=%.2f layerEmitters=%d layerBeams=%d layerLights=%d layerFlips=%d layerBursts=%d layerParts=%d layerPeakLiveEst=%d@%.2fs fxChildrenPeak=%d")
			:format(tostring(enabled), frames, sum / math.max(frames, 1) * 1000, maxDt * 1000, s.emitters, s.beams, s.lights,
				s.flips, s.bursts, s.parts, math.floor(peak + 0.5), peakT, cfgFolder:GetAttribute("FxPeak") or 0))
	end)
	local fxPeak = 0
	clock(function(t)
		fxPeak = math.max(fxPeak, #Fx.folder():GetChildren())
		cfgFolder:SetAttribute("FxPeak", fxPeak)
		if sun == nil and t > 0.38 then sun = findSun(t0) end
		if not enabled then return t > 6.4 end
		if not done.sky and t >= Layer.T.sky then
			done.sky = true
			task.spawn(Layer.sky, A, G, Layer.T.fall - Layer.T.sky)
		end
		if not done.fall and t >= Layer.T.pillar then
			done.fall = true
			local s = sun
			if s then A = s.Position end   -- the sun where it actually waits (same point, measured)
			task.spawn(Layer.pillar, A, G, function()
				return if s and s.Parent then s.Position else nil
			end, Layer.T.hit - Layer.T.pillar, Layer.T.fall - Layer.T.pillar, SUN_R)
		end
		if not done.col and t >= Layer.T.hit - Layer.T.collapseLead then
			done.col = true
			task.spawn(Layer.collapse, A, G)
		end
		if not done.hit and t >= Layer.T.hit then
			done.hit = true
			cfgFolder:SetAttribute("HitAt", math.floor(t * 1000 + 0.5) / 1000)
			task.delay(0.35, function() cfgFolder:SetAttribute("AliveAtHit035", Layer.alive()) end)
			task.delay(0.6, function() cfgFolder:SetAttribute("AliveAtHit060", Layer.alive()) end)
		end
		return t > 6.4
	end)
end

kit:GetAttributeChangedSignal("Cue"):Connect(function()
	local cue = kit:GetAttribute("Cue")
	local move = if typeof(cue) == "string" then string.match(cue, "^(%a)") else nil
	if move == "V" then onV(os.clock()) end
end)
