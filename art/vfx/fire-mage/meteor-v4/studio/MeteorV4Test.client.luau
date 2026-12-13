-- MeteorV4Test (test place only, StarterPlayerScripts): the film cue "N:<clock>" (or "n:<clock>" for the 8x8 atlas;
-- "M" stays V3's Meteor5 cue on the baseplate, so both can be filmed in one place)
-- on ReplicatedStorage.CrimsonKit casts one V4 meteor from the local Mage: FM5_Meteors on the visible Mage rig
-- (SwappedVisual's Animator) and the MeteorV4 look. CrimsonKit attribute Layer = "" or one layer name (isolated pass;
-- the hero body is hidden for a layer pass). No gameplay: no damage, no remotes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KSP = game:GetService("KeyframeSequenceProvider")

local kit = ReplicatedStorage:WaitForChild("CrimsonKit")
local player = Players.LocalPlayer

local tracks = {}
local function clip(char: Model, name: string)
	-- the game's Mage: the visible rig is SwappedVisual; the daylight baseplate's showcase rig is workspace.MageRig
	local sv = char:FindFirstChild("SwappedVisual") or char
	local ac = sv:FindFirstChildOfClass("AnimationController")
	local animator = ac and ac:FindFirstChildOfClass("Animator")
	local folder = ReplicatedStorage:FindFirstChild("RigAnimations")
	local ks = folder and folder:FindFirstChild(name, true)
	if animator == nil or ks == nil then
		warn("MeteorV4Test: no animator or clip", name)
		return nil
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
	return tracks[key]
end

local function hideBody(char: Model, hidden: boolean)
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

kit:GetAttributeChangedSignal("Cue"):Connect(function()
	local cue = kit:GetAttribute("Cue")
	local move = if typeof(cue) == "string" then string.match(cue, "^(%a)") else nil
	local char = player.Character
	if char == nil or char:FindFirstChild("SwappedVisual") == nil then
		char = workspace:FindFirstChild("MageRig") or char
	end
	if char == nil or (move ~= "N" and move ~= "n") then
		return
	end
	local layer = kit:GetAttribute("Layer") or ""
	if kit:GetAttribute("Sync") then
		-- film sync: a magenta block in the top-right corner of the view for 0.1 s marks the cast's t = 0 in every
		-- take (a part, since the test harness hides every ScreenGui while filming)
		local cam = workspace.CurrentCamera
		local b = Instance.new("Part")
		b.Name = "MV4Sync"
		b.Anchored = true
		b.CanCollide = false
		b.CanQuery = false
		b.CastShadow = false
		b.Material = Enum.Material.Neon
		b.Color = Color3.fromRGB(255, 0, 255)
		b.Size = Vector3.new(0.5, 0.5, 0.05)
		local h = math.tan(math.rad(cam.FieldOfView / 2)) * 2
		local w = h * cam.ViewportSize.X / cam.ViewportSize.Y
		b.CFrame = cam.CFrame * CFrame.new(w - 0.2, h - 0.2, -2)
		b.Parent = workspace
		task.delay(0.1, function()
			b:Destroy()
		end)
	end
	hideBody(char, layer ~= "")
	clip(char, "FM5_Meteors")
	-- looked up per cast so a hot-pushed module takes effect without restarting Play
	local M = require(ReplicatedStorage:WaitForChild("MeteorV4")) :: any
	M.cast(char, { layer = layer, grid8 = move == "n" })
end)
