--!nocheck
-- EclipseDescentHero v3 (ours; v2 harness unchanged except Layer.prepare (pillar mesh bakes + sprites) at load; StarterPlayerScripts of the MeteorV4Game TEST COPY only; no Legends ON code is changed).
-- Film cue "E:<clock>" on ReplicatedStorage.CrimsonKit casts, from the local Fire Mage (body, armour, Crystal Staff):
--   FM5_Meteors v2 on the visible rig (the game's own clip, unchanged)
--   the V4 staff-to-sky launch (MeteorV4.cast with layer "launch": its gather + launch only, nothing of the V4 meteor)
--   the UNMODIFIED Eclipse descent: the launched fire becomes the sun (Eclipse.birth + sun), eclipsed by its moon,
--   then thrown onto the target (Eclipse.trail + Eclipse.drop) and the UNMODIFIED Eclipse impact, aftershocks and
--   cooling (the numbers KitEclipse.V passes them)
--   plus the Eclipse Descent layer (sky / pillar / bolts / collapse) when ReplicatedStorage.EclipseDescent.Enabled
-- CrimsonKit attribute Layer = "" (all) or one of: launch, eclipse, sky, pillar, bolts, collapse (isolated pass, body
-- hidden). The kit's screen layer (world dim, ink frames, shake) is NOT used: game lighting stays as it is.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local KSP = game:GetService("KeyframeSequenceProvider")

local cue = RS:WaitForChild("CrimsonKit")
local ek = RS:WaitForChild("EclipseDescentKit")
local cfgFolder = RS:WaitForChild("EclipseDescent")
local Eclipse = require(ek:WaitForChild("Eclipse"))
local Layer = require(cfgFolder:WaitForChild("EclipseDescentLayer"))
Layer.bind(ek)
local player = Players.LocalPlayer
task.spawn(function()
	Eclipse.prepare()
	ek:SetAttribute("Prepared", true)
	cfgFolder:SetAttribute("Prepared", Layer.prepare())
end)

-- beats, seconds from the cue. Launch: FM5_Meteors Cast 0.42 + MeteorV4 launchDur 0.4. The Eclipse impact keeps its own
-- radius 5.2, aftershocks +0.27 / +0.57 and cooling 3.4 s (KitEclipse.luau:24-26, 177-196)
local B = { birth = 0.82, moon = 0.92, sky = 1.0, pillar = 1.42, fall = 1.5, hit = 2.05 }
local SUN_R = 5.2

local tracks = {}
local function clip(char, name)
	local sv = char:FindFirstChild("SwappedVisual") or char
	local ac = sv:FindFirstChildOfClass("AnimationController") or sv:FindFirstChildOfClass("Humanoid")
	local animator = ac and ac:FindFirstChildOfClass("Animator")
	local ks = RS:FindFirstChild("RigAnimations") and RS.RigAnimations:FindFirstChild(name, true)
	if animator == nil or ks == nil then
		warn("EclipseDescentHero: no animator or clip", name)
		return
	end
	local key = animator:GetFullName() .. name
	if tracks[key] == nil then
		local a = Instance.new("Animation")
		a.AnimationId = KSP:RegisterKeyframeSequence(ks)
		local tr = animator:LoadAnimation(a)
		tr.Priority = Enum.AnimationPriority.Action4
		tracks[key] = tr
	end
	tracks[key]:Play(0.12)
end
local function hideBody(char, hidden)
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = if hidden then 1 else 0 end
	end
end
local function clock(fn)
	local t = 0
	local conn
	conn = RunService.PreSimulation:Connect(function(dt)
		t += math.clamp(dt, 1 / 240, 1 / 20)
		local ok, finished = pcall(fn, t)
		if not ok then warn("[EclipseDescentHero] " .. tostring(finished)) end
		if not ok or finished then conn:Disconnect() end
	end)
end

cue:GetAttributeChangedSignal("Cue"):Connect(function()
	local c = cue:GetAttribute("Cue")
	if typeof(c) ~= "string" or string.sub(c, 1, 1) ~= "E" then return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root == nil then return end
	local layer = cue:GetAttribute("Layer") or ""
	local function on(n) return layer == "" or layer == n end
	local ours = { sky = true, pillar = true, bolts = true, collapse = true }
	cfgFolder:SetAttribute("Only", if ours[layer] then layer else (if layer == "" then "" else "none"))
	local layerOn = Layer.enabled() and (layer == "" or ours[layer])
	local frame = root.CFrame
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { char }
	local tgt = frame.Position + frame.LookVector * 24
	local hit = workspace:Raycast(tgt + Vector3.new(0, 20, 0), Vector3.new(0, -80, 0), params)
	local G = if hit then hit.Position else tgt
	-- film sync: a magenta block top-right of the view for 0.1 s marks t = 0 (as the V4 harness)
	local cam = workspace.CurrentCamera
	local sb = Instance.new("Part")
	sb.Name, sb.Anchored, sb.CanCollide, sb.CanQuery, sb.CastShadow = "EDSync", true, false, false, false
	sb.Material, sb.Color, sb.Size = Enum.Material.Neon, Color3.fromRGB(255, 0, 255), Vector3.new(0.5, 0.5, 0.05)
	local h = math.tan(math.rad(cam.FieldOfView / 2)) * 2
	local w = h * cam.ViewportSize.X / cam.ViewportSize.Y
	sb.CFrame = cam.CFrame * CFrame.new(w - 0.2, h - 0.2, -2)
	sb.Parent = workspace
	task.delay(0.1, function() sb:Destroy() end)
	hideBody(char, layer ~= "")
	clip(char, "FM5_Meteors")
	-- the V4 staff-to-sky launch, kept (only its launch layer plays)
	if on("launch") then
		local M = require(RS:WaitForChild("MeteorV4"))
		M.cast(char, { layer = "launch", target = G })
	end
	-- where the launched fire ends: MeteorV4 launch() rises launchRise along a 7 % lean toward the target
	local crystal = char:FindFirstChild("VFX_CrystalCore", true)
	local p0 = if crystal then crystal.WorldPosition else root.Position + Vector3.new(0, 4, 0)
	local up = (Vector3.new(0, 1, 0) * 0.93 + (G - p0) * Vector3.new(1, 0, 1).Unit * 0.07).Unit
	local sunAt = p0 + up * 62
	local sun, moon = nil, nil
	local done = {}
	local rng = Random.new()
	clock(function(t)
		if not done.birth and t >= B.birth then
			done.birth = true
			if on("eclipse") then
				task.spawn(function()
					Eclipse.birth(sunAt, SUN_R)
					sun = Eclipse.sun(sunAt, SUN_R)
				end)
			end
		end
		if not done.moon and t >= B.moon then
			done.moon = true
			if sun then
				Eclipse.sweep(sunAt, SUN_R, 1)
				moon = Eclipse.moon(sun, 0.3)
				task.delay(0.3, function() if sun then Eclipse.corona(sun) end end)
			end
		end
		if layerOn and not done.sky and t >= B.sky then
			done.sky = true
			task.spawn(Layer.sky, sunAt, G, B.fall - B.sky)
		end
		if layerOn and not done.pillar and t >= B.pillar then
			done.pillar = true
			local fallFrom, t0p = sunAt, os.clock()
			task.spawn(Layer.pillar, sunAt, G, function()
				if sun and sun.part.Parent then return sun.part.Position end
				-- isolated pass (no sun drawn): the same path the drop takes
				local x = math.clamp((os.clock() - t0p - (B.fall - B.pillar)) / (B.hit - B.fall), 0, 1)
				return fallFrom:Lerp(G + Vector3.new(0, 1.5, 0), x * x * (0.4 + 0.6 * x))
			end, B.hit - B.pillar, B.fall - B.pillar, SUN_R)
		end
		if not done.fall and t >= B.fall then
			done.fall = true
			if sun then
				Eclipse.trail(sun, B.hit - B.fall)
				Eclipse.drop(sun, sunAt, G + Vector3.new(0, 1.5, 0), B.hit - B.fall)
			end
		end
		if layerOn and not done.col and t >= B.hit - Layer.T.collapseLead then
			done.col = true
			task.spawn(Layer.collapse, sunAt, G)
		end
		if not done.hit and t >= B.hit then
			done.hit = true
			if sun then sun:stop(0.05, true) end
			if moon then moon:destroy() end
			if on("eclipse") then
				Eclipse.impact(G, SUN_R)
				task.delay(0.27, function()
					Eclipse.aftershock(G + Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)), SUN_R * 0.8, "burst")
				end)
				task.delay(0.57, function()
					Eclipse.aftershock(G, SUN_R * 0.7, "pillar")
					Eclipse.cool(G, SUN_R * 0.8, 3.4)
				end)
			end
			return true
		end
	end)
end)
