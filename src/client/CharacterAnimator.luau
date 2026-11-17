--!strict
-- Mirrored locomotion for RIGGED visual-only character models (docs/tech/rigged-visuals.md, step b).
-- Client only, every client, every character; nothing is sent. For a SwappedVisual the server marked
-- rigged (ModelSwapConfig.RiggedAttribute), every track the hidden R15 avatar's Animator plays (the
-- stock Animate script: idle / walk / run / jump / fall / climb / emotes) is played with the SAME
-- Animation on the visual's Animator: Looped, Priority, speed and weight copied, stopped with it.
-- The Bones are R15-named, so the stock keyframes drive them unchanged. Beyond
-- RiggedAnimateMaxDistance from the camera a visual stops animating (the local player's always runs).
-- Per-attack / state poses (step d) wait for Orel's upload decision: nothing here plays them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)

local CharacterAnimator = {}

local SYNC_SECONDS = 0.1 -- speed / weight re-sync (the Animate script adjusts walk speed in place)
local FADE = 0.1

type Pair = { source: AnimationTrack, mirror: AnimationTrack }
type Rig = {
	character: Model,
	visual: Model,
	sourceAnimator: Animator,
	visualAnimator: Animator,
	pairs: { [AnimationTrack]: Pair }, -- by source track
	loaded: { [string]: AnimationTrack }, -- visual tracks by AnimationId (loaded once)
	near: boolean,
	connections: { RBXScriptConnection },
}

local rigs: { [Model]: Rig } = {} -- by character
-- A character whose visual / Animators have not all replicated yet: host() re-runs as pieces arrive
-- (QUINN: the AnimationController + Animator land a frame AFTER the visual and its attribute).
local pending: { [Model]: RBXScriptConnection } = {}
local PENDING_TIMEOUT = 10 -- seconds; after this a rig that never completes is left (static pose)
local localPlayer = Players.LocalPlayer

local function mirrorTrack(rig: Rig, source: AnimationTrack)
	local animation = source.Animation
	if not animation or rig.pairs[source] then
		return
	end
	local id = animation.AnimationId
	local mirror = rig.loaded[id]
	if not mirror then
		local ok, track = pcall(function(): AnimationTrack
			return rig.visualAnimator:LoadAnimation(animation)
		end)
		if not ok or not track then
			return
		end
		mirror = track
		rig.loaded[id] = track
	end
	local m = mirror :: AnimationTrack
	m.Priority = source.Priority
	m.Looped = source.Looped
	m:Play(FADE, source.WeightTarget, source.Speed)
	local pair: Pair = { source = source, mirror = m }
	rig.pairs[source] = pair
	local stopped: RBXScriptConnection
	stopped = source.Stopped:Connect(function()
		stopped:Disconnect()
		if rig.pairs[source] == pair then
			rig.pairs[source] = nil
			m:Stop(FADE)
		end
	end)
end

local function stopAll(rig: Rig)
	for source, pair in rig.pairs do
		rig.pairs[source] = nil
		pair.mirror:Stop(FADE)
	end
end

local function startAll(rig: Rig)
	for _, track in rig.sourceAnimator:GetPlayingAnimationTracks() do
		mirrorTrack(rig, track)
	end
end

local function unhost(character: Model)
	local waiting = pending[character]
	if waiting then
		waiting:Disconnect()
		pending[character] = nil
	end
	local rig = rigs[character]
	if not rig then
		return
	end
	rigs[character] = nil
	for _, connection in rig.connections do
		connection:Disconnect()
	end
	stopAll(rig)
end

local host: (Model) -> ()

-- Retry host() whenever something replicates into the character (visual parts, its
-- AnimationController / Animator, the humanoid's Animator, the RiggedVisual attribute's model).
-- One listener per character; dropped on success, on timeout and on removal.
local function waitAndHost(character: Model)
	if pending[character] then
		return
	end
	pending[character] = character.DescendantAdded:Connect(function()
		task.defer(host, character)
	end)
	task.delay(PENDING_TIMEOUT, function()
		local connection = pending[character]
		if connection and not rigs[character] then
			connection:Disconnect()
			pending[character] = nil
		end
	end)
end

local function stopWaiting(character: Model)
	local connection = pending[character]
	if connection then
		connection:Disconnect()
		pending[character] = nil
	end
end

function host(character: Model)
	if rigs[character] or not character.Parent then
		return -- hosted once per character (never a second set of mirrors)
	end
	local visual = character:FindFirstChild(ModelSwapConfig.VisualName)
	if not visual or not visual:IsA("Model") then
		return -- no visual yet: ChildAdded (watchCharacter) calls host again
	end
	if visual:GetAttribute(ModelSwapConfig.RiggedAttribute) ~= true then
		-- A static visual stays static; a rigged one whose attribute is late gets a retry.
		waitAndHost(character)
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local sourceAnimator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil
	local controller = visual:FindFirstChildWhichIsA("AnimationController", true) -- ONE (the server reuses the import's)
	local visualAnimator = if controller then controller:FindFirstChildOfClass("Animator") else nil
	if not sourceAnimator or not visualAnimator then
		waitAndHost(character) -- not replicated yet: retry as the pieces arrive
		return
	end
	stopWaiting(character)
	local rig: Rig = {
		character = character,
		visual = visual,
		sourceAnimator = sourceAnimator,
		visualAnimator = visualAnimator,
		pairs = {},
		loaded = {},
		near = true,
		connections = {},
	}
	rigs[character] = rig
	table.insert(
		rig.connections,
		sourceAnimator.AnimationPlayed:Connect(function(track: AnimationTrack)
			if rig.near then
				mirrorTrack(rig, track)
			end
		end)
	)
	table.insert(
		rig.connections,
		visual.AncestryChanged:Connect(function()
			if not visual:IsDescendantOf(character) then
				unhost(character)
			end
		end)
	)
	startAll(rig)
end

local function watchCharacter(character: Model)
	host(character)
	character.ChildAdded:Connect(function(child: Instance)
		if child.Name == ModelSwapConfig.VisualName then
			task.defer(host, character) -- its contents (and the attribute) replicate with it
		end
	end)
	character.AncestryChanged:Connect(function()
		if not character.Parent then
			unhost(character)
		end
	end)
end

local function watchPlayer(player: Player)
	if player.Character then
		watchCharacter(player.Character)
	end
	player.CharacterAdded:Connect(watchCharacter)
end

-- Speed / weight re-sync and distance culling, a few times a second.
local function sync()
	local camera = workspace.CurrentCamera
	for character, rig in rigs do
		local root = character:FindFirstChild("HumanoidRootPart")
		local near = true
		if camera and root and root:IsA("BasePart") and character ~= localPlayer.Character then
			near = (root.Position - camera.CFrame.Position).Magnitude <= ModelSwapConfig.RiggedAnimateMaxDistance
		end
		if near ~= rig.near then
			rig.near = near
			if near then
				startAll(rig)
			else
				stopAll(rig)
			end
		end
		if near then
			for _, pair in rig.pairs do
				if math.abs(pair.mirror.Speed - pair.source.Speed) > 0.01 then
					pair.mirror:AdjustSpeed(pair.source.Speed)
				end
				if math.abs(pair.mirror.WeightTarget - pair.source.WeightTarget) > 0.01 then
					pair.mirror:AdjustWeight(pair.source.WeightTarget, FADE)
				end
			end
		end
	end
end

function CharacterAnimator.start()
	local anyOn = false
	for _, on in ModelSwapConfig.RiggedVisuals do
		anyOn = anyOn or on
	end
	if not anyOn then
		return -- every kit off: nothing to host (main behaves as before)
	end
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed >= SYNC_SECONDS then
			elapsed = 0
			sync()
		end
	end)
end

return CharacterAnimator
