--!strict
-- Promo cinematic, client half (Studio only). Runs only when the server half (PromoStage) prepared the
-- hero and ReplicatedStorage.PromoClips exists. Everything here is local to this player's screen:
-- the hero walks its path, its bones play the imported clips, the camera follows PromoConfig.Shots,
-- the HUD and the player's own character are hidden, and the light is held at golden hour.
-- The take repeats (black gap between takes), so a bad recording only needs a retake, not a restart.
--
-- Clips are sampled by hand from the KeyframeSequences (pose CFrames -> Bone.Transform), so nothing has
-- to be uploaded or registered as an animation asset.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local PromoConfig = require(ReplicatedStorage.Shared.Config.PromoConfig)

local PromoCinematic = {}

type Track = { times: { number }, cfs: { CFrame } }
type Clip = { length: number, tracks: { [string]: Track } }

local function loadClip(kfs: KeyframeSequence): Clip
	local keys = {}
	for _, k in kfs:GetChildren() do
		if k:IsA("Keyframe") then
			table.insert(keys, k)
		end
	end
	table.sort(keys, function(a, b)
		return a.Time < b.Time
	end)
	local tracks: { [string]: Track } = {}
	local length = 0
	for _, k in keys do
		length = math.max(length, k.Time)
		for _, p in k:GetDescendants() do
			if p:IsA("Pose") then
				local tr = tracks[p.Name]
				if not tr then
					tr = { times = {}, cfs = {} }
					tracks[p.Name] = tr
				end
				table.insert(tr.times, k.Time)
				table.insert(tr.cfs, p.CFrame)
			end
		end
	end
	return { length = math.max(length, 1 / 30), tracks = tracks }
end

local function sample(tr: Track, t: number): CFrame
	local times = tr.times
	local n = #times
	if n == 1 or t <= times[1] then
		return tr.cfs[1]
	end
	if t >= times[n] then
		return tr.cfs[n]
	end
	local lo, hi = 1, n
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if times[mid] <= t then
			lo = mid
		else
			hi = mid
		end
	end
	local a = (t - times[lo]) / math.max(times[hi] - times[lo], 1e-6)
	return tr.cfs[lo]:Lerp(tr.cfs[hi], a)
end

local function findClip(folder: Instance, key: string): Clip?
	for _, c in folder:GetChildren() do
		if c:IsA("KeyframeSequence") and string.find(c.Name, key, 1, true) then
			return loadClip(c)
		end
	end
	return nil
end

local function lerpV(a: Vector3, b: Vector3, k: number): Vector3
	return a + (b - a) * k
end

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function run()
	local folder = ReplicatedStorage:WaitForChild("PromoClips", 20)
	local hero = workspace:FindFirstChild(PromoConfig.HeroName)
	if not folder or not hero or not hero:IsA("Model") then
		return
	end
	local scale = (hero:GetAttribute("PromoScale") :: number?) or hero:GetScale()

	local clips: { [string]: Clip } = {}
	for name, key in PromoConfig.Clips do
		local c = findClip(folder, key)
		if c then
			clips[name] = c
		else
			warn("[Promo] no clip matching '" .. key .. "' in ReplicatedStorage.PromoClips")
		end
	end

	local bones: { [string]: Bone } = {}
	for _, d in hero:GetDescendants() do
		if d:IsA("Bone") then
			bones[d.Name] = d
		end
	end

	-- foot offset: distance from the model pivot down to the lowest point, at rest
	local pivot = hero:GetPivot()
	local box, size = hero:GetBoundingBox()
	local footDrop = pivot.Position.Y - (box.Position.Y - size.Y / 2)

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local player = Players.LocalPlayer
	local function groundY(x: number, z: number): number
		local ex: { Instance } = { hero }
		if player.Character then
			table.insert(ex, player.Character)
		end
		rayParams.FilterDescendantsInstances = ex
		local hit = workspace:Raycast(Vector3.new(x, 80, z), Vector3.new(0, -200, 0), rayParams)
		return hit and hit.Position.Y or 0
	end

	local camera = workspace.CurrentCamera
	local black = Instance.new("ScreenGui")
	black.Name = "PromoBlack"
	black.IgnoreGuiInset = true
	black.DisplayOrder = 1000
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.new(0, 0, 0)
	frame.BorderSizePixel = 0
	frame.Parent = black
	black.Parent = player:WaitForChild("PlayerGui")

	-- slow-motion filming with a time-code strip (see PromoConfig.TimeScale)
	local timeScale = math.clamp(PromoConfig.TimeScale or 1, 0.05, 1)
	local stampOn = timeScale < 1
	local stampBits: { Frame } = {}
	local stampGui: ScreenGui? = nil
	if stampOn then
		local g = Instance.new("ScreenGui")
		g.Name = "PromoStamp"
		g.IgnoreGuiInset = true
		g.DisplayOrder = 1001
		local n = PromoConfig.StampCells
		for i = 1, n do
			local c = Instance.new("Frame")
			c.BorderSizePixel = 0
			c.AnchorPoint = Vector2.new(0, 1)
			c.Position = UDim2.new((i - 1) / n, 0, 1, 0)
			c.Size = UDim2.new(1 / n, 1, 0, PromoConfig.StampHeight)
			c.BackgroundColor3 = if i == 1 then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
			c.Parent = g
			if i > 1 and i < n then
				table.insert(stampBits, c)
			end
		end
		g.Parent = player:WaitForChild("PlayerGui")
		stampGui = g

		-- slow the world down by the same amount, so fire, water and NPCs keep their normal speed in the edit
		local slowed: { [Instance]: boolean } = {}
		local function slow(d: Instance)
			if slowed[d] or d:IsDescendantOf(hero) then
				return
			end
			if d:IsA("ParticleEmitter") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") then
				slowed[d] = true
				local e: any = d
				e.TimeScale = e.TimeScale * timeScale
			elseif d:IsA("Beam") then
				slowed[d] = true
				d.TextureSpeed = d.TextureSpeed * timeScale
			elseif d:IsA("Animator") then
				slowed[d] = true
				for _, tr in d:GetPlayingAnimationTracks() do
					tr:AdjustSpeed(tr.Speed * timeScale)
				end
				d.AnimationPlayed:Connect(function(tr: AnimationTrack)
					task.defer(function()
						tr:AdjustSpeed(tr.Speed * timeScale)
					end)
				end)
			elseif d:IsA("Humanoid") and not Players:GetPlayerFromCharacter(d.Parent) then
				slowed[d] = true
				d.WalkSpeed = d.WalkSpeed * timeScale
			end
		end
		for _, d in workspace:GetDescendants() do
			slow(d)
		end
		workspace.DescendantAdded:Connect(slow)
	end

	local legs = PromoConfig.Legs
	local shots = PromoConfig.Shots
	local takeLen = legs[#legs].T1
	local cycle = takeLen + PromoConfig.LoopGap * timeScale -- take time; the black gap stays LoopGap real seconds
	local t0 = os.clock() + PromoConfig.StartDelay
	local yawOff = math.rad(PromoConfig.YawOffset)
	local lastTake = -2

	local function heroState(t: number): (Vector3, number, string, number)
		for _, leg in legs do
			if t < leg.T1 or leg == legs[#legs] then
				local u = math.max(t - leg.T0, 0)
				local k = math.clamp(u / (leg.T1 - leg.T0), 0, 1)
				local pos = lerpV(leg.A, leg.B, k)
				local dir = leg.B - leg.A
				local yaw = if (leg :: any).FaceYaw then math.rad((leg :: any).FaceYaw) else math.atan2(dir.X, dir.Z)
				return pos, yaw, leg.Clip, u * leg.ClipSpeed
			end
		end
		return legs[1].A, 0, legs[1].Clip, 0
	end

	RunService:BindToRenderStep("PromoCinematic", Enum.RenderPriority.Camera.Value + 1, function()
		-- hide the HUD and our own character every frame (other systems may turn things back on)
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
		end)
		for _, g in player.PlayerGui:GetChildren() do
			if (g:IsA("ScreenGui") and g ~= black and g ~= stampGui) or g:IsA("BillboardGui") then
				(g :: any).Enabled = false
			end
		end
		if player.Character then
			for _, d in player.Character:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then
					(d :: any).LocalTransparencyModifier = 1
				end
			end
		end
		Lighting.ClockTime = PromoConfig.ClockTime

		local now = (os.clock() - t0) * timeScale
		if stampOn then
			-- take time in ms, 24 bits, most significant first; negative (before the first take) = 0
			local code = math.max(math.floor(now * 1000 + 0.5), 0)
			for i = #stampBits, 1, -1 do
				stampBits[i].BackgroundColor3 = if code % 2 == 1 then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
				code //= 2
			end
		end
		local t = if now < 0 then -1 else now % cycle
		local take = if now < 0 then -1 else now // cycle
		if take ~= lastTake then
			-- once per take: name tags and talk bubbles in the world would cover the shot
			lastTake = take
			for _, d in workspace:GetDescendants() do
				if d:IsA("BillboardGui") then
					d.Enabled = false
				end
			end
		end
		frame.Visible = t < 0 or t >= takeLen
		if t < 0 or t >= takeLen then
			return
		end

		-- hero: position, facing, clip pose
		local pos, yaw, clipName, ct = heroState(t)
		local gy = groundY(pos.X, pos.Z)
		local facing = CFrame.Angles(0, yaw, 0)
		hero:PivotTo(CFrame.new(pos.X, gy + footDrop, pos.Z) * facing * CFrame.Angles(0, yawOff, 0))
		local clip = clips[clipName]
		if clip then
			local ctl = ct % clip.length
			for bname, tr in clip.tracks do
				local b = bones[bname]
				if b then
					local cf = sample(tr, ctl)
					if bname == "Hips" then
						-- keep the hips over the path: drop forward/sideways drift, keep the bounce
						cf = CFrame.new(0, cf.Position.Y * scale, 0) * cf.Rotation
					else
						cf = CFrame.new(cf.Position * scale) * cf.Rotation
					end
					b.Transform = cf
				end
			end
			-- shoulder fix: Meshy's auto-rig pinches the armpit when an arm goes up, because the
			-- clavicle barely moves. Hand part of each upper-arm rotation to its shoulder bone; the arm
			-- keeps pointing the same way, the shoulder lifts like a real one.
			for _, side in { "Left", "Right" } do
				local sh, arm = bones[side .. "Shoulder"], bones[side .. "Arm"]
				if sh and arm then
					local at = arm.Transform
					local part = CFrame.new():Lerp(at.Rotation, PromoConfig.ShoulderShare)
					local ps = arm.CFrame.Rotation * part * arm.CFrame.Rotation:Inverse()
					sh.Transform = sh.Transform * ps
					arm.Transform = part:Inverse() * at
				end
			end
		end

		-- camera
		local heroCF = CFrame.new(pos.X, gy, pos.Z) * facing
		for _, s in shots do
			if t >= s.T0 and t < s.T1 then
				local sh = s :: any
				local look = heroCF:PointToWorldSpace(sh.Look)
				local camPos: Vector3
				if sh.Kind == "Fixed" then
					camPos = sh.Pos
				elseif sh.Kind == "Follow" then
					camPos = heroCF:PointToWorldSpace(sh.Offset)
				else
					local a = math.rad(sh.AngleA + (sh.AngleB - sh.AngleA) * smooth((t - s.T0) / (s.T1 - s.T0)))
					camPos =
						Vector3.new(pos.X + math.sin(a) * sh.Radius, gy + sh.Height, pos.Z + math.cos(a) * sh.Radius)
				end
				camera.CameraType = Enum.CameraType.Scriptable
				camera.FieldOfView = sh.Fov
				camera.CFrame = CFrame.lookAt(camPos, look)
				break
			end
		end
	end)
	print(
		"[Promo] cinematic armed: take starts in "
			.. PromoConfig.StartDelay
			.. " s, "
			.. takeLen / timeScale
			.. " s long (real time), repeats"
	)
end

function PromoCinematic.start()
	if not RunService:IsStudio() then
		return
	end
	task.spawn(run) -- waits for the server half without holding up the rest of the client
end

return PromoCinematic
