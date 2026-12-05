--!strict
-- The Assassin's Dagger C hold, 1:1 with the sample (DaggerCConfig.Hold, SampleDaggerHold generated from
-- art/vfx/class-preview-3d @1ccd946d). Client only, every client, purely visual; nothing is sent.
-- Every frame, for each rigged hero carrying the daggers: the playing Assassin body clip (highest weight)
-- gives a sample time (its hit markers, SampleMovePaths, map onto the sample's hits); the sample's blade /
-- edge at that time, in the hero's frame, orient each dagger; no clip = the sample's idle hold. The grip
-- sits PastHand along the forearm past the hand bone. The server's grip proxy rides the hand Bone
-- through its RigidConstraint (proxy * BoneGrip = the Bone), so re-posing = rewriting BoneGrip.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AnimationConfig = require(ReplicatedStorage.Shared.Config.AnimationConfig)
local DaggerCConfig = require(ReplicatedStorage.Shared.Config.DaggerCConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local SampleDaggerHold = require(ReplicatedStorage.Shared.Config.SampleDaggerHold)
local SampleMovePaths = require(ReplicatedStorage.Shared.Config.SampleMovePaths)

local Hold = DaggerCConfig.Hold

local DaggerHold = {}

type Side = { hand: string, lower: string, weapon: string, key: "R" | "Left" }
local SIDES: { Side } = {
	{ hand = "RightHand", lower = "RightLowerArm", weapon = DaggerCConfig.RightName, key = "R" },
	{ hand = "LeftHand", lower = "LeftLowerArm", weapon = DaggerCConfig.LeftName, key = "Left" },
}

type Grip = { grip: Attachment, hand: Bone, lower: Bone, key: "R" | "Left", turn: CFrame? }
type Hero = { grips: { Grip }?, animators: { Animator }, nextLook: number }
local heroes: { [Model]: Hero } = {}

-- uploaded clip id -> its name, for the Assassin's attack clips
local clipNames: { [string]: string } = {}
for name, id in AnimationConfig.AssetIds :: { [string]: number } do
	if string.sub(name, 1, 11) == "Assassin_AS" then
		clipNames[tostring(id)] = name
	end
end

local function findBone(visual: Instance, name: string): Bone?
	for _, item in visual:GetDescendants() do -- Bones only (same-named Attachments exist)
		if item:IsA("Bone") and item.Name == name then
			return item
		end
	end
	return nil
end

-- The character's two dagger grips, or nil while it has no rigged visual / proxies yet.
local function resolve(character: Model, hero: Hero): { Grip }?
	local grips = hero.grips
	if grips then
		for _, g in grips do
			if not (g.grip.Parent and g.hand.Parent and g.lower.Parent) then
				hero.grips = nil
				return nil
			end
		end
		return grips
	end
	if os.clock() < hero.nextLook then
		return nil -- (not a dagger hero yet: look again in a second, not every frame)
	end
	hero.nextLook = os.clock() + 1
	if not character:FindFirstChild(`GripProxy_RightHand_{DaggerCConfig.RightName}`) then
		return nil
	end
	local visual = character:FindFirstChild(ModelSwapConfig.VisualName)
	if not visual or visual:GetAttribute(ModelSwapConfig.RiggedAttribute) ~= true then
		return nil
	end
	local found: { Grip } = {}
	for _, side in SIDES do
		local proxy = character:FindFirstChild(`GripProxy_{side.hand}_{side.weapon}`)
		local grip = if proxy then proxy:FindFirstChild("BoneGrip") else nil
		local hand = findBone(visual, side.hand)
		local lower = findBone(visual, side.lower)
		if grip and grip:IsA("Attachment") and hand and lower then
			table.insert(found, { grip = grip, hand = hand, lower = lower, key = side.key, turn = nil })
		end
	end
	if #found == 0 then
		return nil
	end
	hero.grips = found
	hero.animators = {}
	for _, d in character:GetDescendants() do
		if d:IsA("Animator") then
			table.insert(hero.animators, d)
		end
	end
	return found
end

-- clip time -> sample time: piecewise through the clip's hit markers and the sample's hits (rate 1
-- before the first), then TailRate after the last; a _Charge clip spans the sample up to its first hit.
local function sampleTime(name: string, clipT: number, clipLength: number, move: SampleDaggerHold.Move): number
	local sampleHits = move.Hits
	local t: number
	if string.find(name, "_Charge$") then
		t = if clipLength > 0 then clipT / clipLength * sampleHits[1] else 0
	else
		local path = SampleMovePaths[name]
		local clipHits = if path then path.Hits else {}
		local n = math.min(#clipHits, #sampleHits)
		if n == 0 then
			t = clipT
		elseif clipT <= clipHits[1] then
			t = sampleHits[1] - (clipHits[1] - clipT)
		elseif clipT >= clipHits[n] then
			local rate = if clipLength > clipHits[n] then (move.L - sampleHits[n]) / (clipLength - clipHits[n]) else 1
			t = sampleHits[n] + (clipT - clipHits[n]) * math.clamp(rate, Hold.TailRate.Min, Hold.TailRate.Max)
		else
			t = clipT
			for i = 1, n - 1 do
				if clipT <= clipHits[i + 1] then
					local a = (clipT - clipHits[i]) / math.max(clipHits[i + 1] - clipHits[i], 1e-3)
					t = sampleHits[i] + (sampleHits[i + 1] - sampleHits[i]) * a
					break
				end
			end
		end
	end
	return math.clamp(t, 0, move.L)
end

-- The playing Assassin attack clip with the highest weight (and its name), or nil.
local function activeClip(hero: Hero): (AnimationTrack?, string?)
	local best: AnimationTrack? = nil
	local bestName: string? = nil
	for _, animator in hero.animators do
		if not animator.Parent then
			continue
		end
		for _, track in animator:GetPlayingAnimationTracks() do
			local id = string.match(track.Animation and track.Animation.AnimationId or "", "%d+")
			local name = if id then clipNames[id] else nil
			if name and track.WeightCurrent > 0.01 and (not best or track.WeightCurrent > best.WeightCurrent) then
				best, bestName = track, name
			end
		end
	end
	return best, bestName
end

-- The sample's frame for this hand now: (blade, edge) in the hero's frame.
local function frameAt(best: AnimationTrack?, bestName: string?, key: "R" | "Left"): (Vector3, Vector3)
	local f: { number }
	if best and bestName then
		local moveKey = string.match(bestName, "^Assassin_(AS%d)")
		local move = if moveKey then SampleDaggerHold.Moves[moveKey] else nil
		if move then
			local frames = move[key]
			local i = sampleTime(bestName, best.TimePosition, best.Length, move) * SampleDaggerHold.Fps
			local a = frames[math.clamp(math.floor(i) + 1, 1, #frames)]
			local b = frames[math.clamp(math.floor(i) + 2, 1, #frames)]
			local w = i - math.floor(i)
			f = table.create(6, 0)
			for k = 1, 6 do
				f[k] = a[k] + (b[k] - a[k]) * w
			end
		else
			f = SampleDaggerHold.Idle[key]
		end
	else
		f = SampleDaggerHold.Idle[key]
	end
	return Vector3.new(f[1], f[2], f[3]), Vector3.new(f[4], f[5], f[6])
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	local alpha = if Hold.BlendSeconds > 0 then math.clamp(dt / Hold.BlendSeconds, 0, 1) else 1
	for character, hero in heroes do
		if not character.Parent then
			heroes[character] = nil
			continue
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			continue
		end
		if camera and (root.Position - camera.CFrame.Position).Magnitude > Hold.MaxDistance then
			continue
		end
		local grips = resolve(character, hero)
		if not grips then
			continue
		end
		local rootCf = root.CFrame
		local best, bestName = activeClip(hero)
		for _, g in grips do
			local blade, edge = frameAt(best, bestName, g.key)
			if blade.Magnitude < 1e-3 or edge.Magnitude < 1e-3 then
				continue
			end
			local y = blade.Unit
			local x = (edge - y * edge:Dot(y))
			x = if x.Magnitude > 1e-3 then x.Unit else y:Cross(Vector3.zAxis).Unit
			local local_ = CFrame.fromMatrix(Vector3.zero, x, y) -- (z = x cross y, as the sample's basis)
			local turn = if g.turn then g.turn:Lerp(local_, alpha) else local_
			g.turn = turn
			local handCf = g.hand.TransformedWorldCFrame
			local hp = handCf.Position
			local along = hp - g.lower.TransformedWorldCFrame.Position
			local fa = if along.Magnitude > 1e-3 then along.Unit else Vector3.zero
			local proxyCf = CFrame.new(hp + fa * Hold.PastHand) * rootCf.Rotation * turn
			g.grip.CFrame = proxyCf:Inverse() * handCf -- proxy * BoneGrip = the Bone
		end
	end
end

local function watch(character: Model)
	if heroes[character] == nil then
		heroes[character] = { grips = nil, animators = {}, nextLook = 0 }
	end
end

function DaggerHold.start()
	if not (DaggerCConfig.Enabled and Hold.Enabled) or ModelSwapConfig.RiggedGrip ~= "Constraint" then
		return -- the daggers off, or the grip is not a BoneGrip constraint: the server's weld stays
	end
	-- every hero is watched; only one carrying the daggers' grip proxies is re-posed
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(watch)
		if player.Character then
			watch(player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	RunService.RenderStepped:Connect(step)
end

return DaggerHold
