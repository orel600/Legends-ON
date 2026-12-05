--!strict
-- The Assassin's AS4 Latch: both hands pinned to the ledge edge while ARI's Latch clip plants them
-- (MAX 12-05; QUINN: the hands did not rest). The server climbs the body (MovementService.climbTo, server
-- owned, so every client sees it through replication, a little late) and the clip assumes a 6-stud
-- wall; IK on the clip's own clock keeps the hands on the real edge either way.
-- On AttackStarted with variant "Latch" and the ledge (ledgeTop, ledgeFace): an IKControl per hand
-- (UpperArm -> Hand Bones of the rigged visual) aimed at a client-only Attachment on the edge, its
-- weight ramped in and out by the Latch track's TimePosition (AssassinKitConfig.Escape.HandPin). Ends
-- when the track stops, the window passes or the character goes; never touches the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AnimationConfig = require(ReplicatedStorage.Shared.Config.AnimationConfig)
local AssassinKitConfig = require(ReplicatedStorage.Shared.Config.AssassinKitConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local Net = require(ReplicatedStorage.Shared.Net)

local Escape = AssassinKitConfig.Escape
local Pin = Escape.HandPin
local LATCH_ID = tostring((AnimationConfig.AssetIds :: { [string]: number }).Assassin_AS4_Latch or "")
local SEEK_SECONDS = 1 -- how long to wait for the Latch track to start after AttackStarted

local LedgeHandPin = {}

type Active = {
	character: Model,
	animators: { Animator },
	controls: { IKControl },
	targets: { Attachment },
	track: AnimationTrack?,
	started: number,
}
local active: { [Model]: Active } = {}

local function findBone(visual: Instance, name: string): Bone?
	for _, item in visual:GetDescendants() do -- Bones only (same-named Attachments exist)
		if item:IsA("Bone") and item.Name == name then
			return item
		end
	end
	return nil
end

local function stop(character: Model)
	local entry = active[character]
	if not entry then
		return
	end
	active[character] = nil
	for _, control in entry.controls do
		control:Destroy()
	end
	for _, target in entry.targets do
		target:Destroy()
	end
end

local function latchTrack(entry: Active): AnimationTrack?
	for _, animator in entry.animators do
		if animator.Parent then
			for _, track in animator:GetPlayingAnimationTracks() do
				local id = string.match(track.Animation and track.Animation.AnimationId or "", "%d+$")
				if id == LATCH_ID then
					return track
				end
			end
		end
	end
	return nil
end

local function begin(character: Model, top: Vector3, face: Vector3)
	stop(character)
	local visual = character:FindFirstChild(ModelSwapConfig.VisualName)
	if not visual or visual:GetAttribute(ModelSwapConfig.RiggedAttribute) ~= true then
		return
	end
	local flat = Vector3.new(face.X, 0, face.Z)
	if flat.Magnitude < 0.01 then
		return
	end
	local inward = flat.Unit
	local right = Vector3.new(-inward.Z, 0, inward.X) -- (looking along inward)
	-- the edge: the top point back to the face (LedgeInset), EdgeIn onto the top, Up above it
	local edge = top - inward * (Escape.LedgeInset - Pin.EdgeIn) + Vector3.yAxis * Pin.Up
	-- the IKControls live on the rig's Humanoid / AnimationController (the Animator's parent)
	local animators: { Animator } = {}
	for _, d in character:GetDescendants() do
		if d:IsA("Animator") then
			table.insert(animators, d)
		end
	end
	local host: Instance? = nil
	for _, d in visual:GetDescendants() do
		if d:IsA("Humanoid") or d:IsA("AnimationController") then
			host = d
			break
		end
	end
	host = host or character:FindFirstChildOfClass("Humanoid")
	if not host then
		return
	end
	local entry: Active =
		{ character = character, animators = animators, controls = {}, targets = {}, track = nil, started = os.clock() }
	for _, side in
		{
			{ hand = "LeftHand", root = "LeftUpperArm", sign = -1 },
			{ hand = "RightHand", root = "RightUpperArm", sign = 1 },
		}
	do
		local hand = findBone(visual, side.hand)
		local chainRoot = findBone(visual, side.root)
		if not hand or not chainRoot then
			continue
		end
		local target = Instance.new("Attachment")
		target.Name = `LedgeHandPin_{side.hand}`
		target.WorldPosition = edge + right * Pin.Spread * side.sign
		target.Parent = workspace.Terrain
		table.insert(entry.targets, target)
		local ok, control = pcall(function()
			local ik = Instance.new("IKControl")
			ik.Name = `LedgeHandPin_{side.hand}`
			ik.Type = Enum.IKControlType.Position
			ik.ChainRoot = chainRoot
			ik.EndEffector = hand
			ik.Target = target
			ik.Weight = 0
			ik.SmoothTime = 0
			ik.Parent = host
			return ik
		end)
		if ok and control then
			table.insert(entry.controls, control)
		end
	end
	if #entry.controls == 0 then
		for _, target in entry.targets do
			target:Destroy()
		end
		return
	end
	active[character] = entry
end

-- The weight at clip time t: 0 -> 1 over Ramp before In, 1 to Out, 1 -> 0 over Ramp after.
local function weightAt(t: number): number
	local ramp = math.max(Pin.Ramp, 1e-3)
	if t < Pin.In - ramp or t > Pin.Out + ramp then
		return 0
	elseif t < Pin.In then
		return (t - (Pin.In - ramp)) / ramp
	elseif t > Pin.Out then
		return 1 - (t - Pin.Out) / ramp
	end
	return 1
end

local function step()
	for character, entry in active do
		if not character.Parent then
			stop(character)
			continue
		end
		local track = entry.track
		if not track or not track.IsPlaying then
			track = latchTrack(entry)
			if not track then
				if entry.track or os.clock() - entry.started > SEEK_SECONDS then
					stop(character) -- (the clip ended, or never came)
				end
				continue
			end
			entry.track = track
		end
		local t = track.TimePosition
		if t > Pin.Out + Pin.Ramp then
			stop(character)
			continue
		end
		local weight = weightAt(t)
		for _, control in entry.controls do
			control.Weight = weight
		end
	end
end

function LedgeHandPin.start()
	if not Pin.Enabled or LATCH_ID == "" then
		return
	end
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if kind ~= "AttackStarted" or type(payload) ~= "table" or payload.variant ~= "Latch" then
			return
		end
		local attacker, top, face = payload.attacker, payload.ledgeTop, payload.ledgeFace
		if
			typeof(attacker) == "Instance"
			and attacker:IsA("Model")
			and typeof(top) == "Vector3"
			and typeof(face) == "Vector3"
		then
			begin(attacker, top, face)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		if player.Character then
			stop(player.Character)
		end
	end)
	RunService.RenderStepped:Connect(step)
end

return LedgeHandPin
