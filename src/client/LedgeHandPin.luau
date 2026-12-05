--!strict
-- The Assassin's AS4 Latch: both hands pinned to the ledge edge while ARI's Latch clip plants them
-- (MAX 12-05; QUINN: the hands did not rest). The server climbs the body (MovementService.climbTo, server
-- owned, so every client sees it through replication, a little late) and the clip assumes a 6-stud
-- wall; IK on the clip's own clock keeps the hands on the real edge either way.
-- On AttackStarted with variant "Latch" and the ledge (ledgeTop, ledgeFace): each arm's UpperArm /
-- LowerArm Bones re-turned after the Animator's pose (two-bone IK by hand, PreSimulation) so the Hand
-- reaches a point on the edge, weight ramped in and out by the Latch track's TimePosition
-- (AssassinKitConfig.Escape.HandPin). Ends when the track stops, the window passes or the character
-- goes; never touches the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AnimationConfig = require(ReplicatedStorage.Shared.Config.AnimationConfig)
local AssassinKitConfig = require(ReplicatedStorage.Shared.Config.AssassinKitConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local Net = require(ReplicatedStorage.Shared.Net)

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Escape = AssassinKitConfig.Escape
local Pin = Escape.HandPin
local LATCH_ID = tostring((AnimationConfig.AssetIds :: { [string]: number }).Assassin_AS4_Latch or "")
local SEEK_SECONDS = 1 -- how long to wait for the Latch track to start after AttackStarted

local LedgeHandPin = {}

-- One arm: the three Bones and the edge point its hand is pinned to.
type Arm = { upper: Bone, lower: Bone, hand: Bone, target: Vector3, solvedAt: Vector3?, goal: Vector3? }
type Active = {
	character: Model,
	animators: { Animator },
	arms: { Arm },
	track: AnimationTrack?,
	started: number,
	weight: number,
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
	active[character] = nil -- (the Animator rewrites every Bone.Transform next frame: nothing to undo)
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
	local animators: { Animator } = {}
	for _, d in character:GetDescendants() do
		if d:IsA("Animator") then
			table.insert(animators, d)
		end
	end
	local entry: Active =
		{ character = character, animators = animators, arms = {}, track = nil, started = os.clock(), weight = 0 }
	for _, side in
		{
			{ prefix = "Left", sign = -1 },
			{ prefix = "Right", sign = 1 },
		}
	do
		local upper = findBone(visual, `{side.prefix}UpperArm`)
		local lower = findBone(visual, `{side.prefix}LowerArm`)
		local hand = findBone(visual, `{side.prefix}Hand`)
		if upper and lower and hand then
			table.insert(
				entry.arms,
				{ upper = upper, lower = lower, hand = hand, target = edge + right * Pin.Spread * side.sign }
			)
		end
	end
	if #entry.arms > 0 then
		active[character] = entry
	end
end

-- Turns `bone` (about its own head) so that the world direction `from` points along `to`, on top of
-- the pose the Animator gave it this frame (TransformedWorldCFrame = parent x CFrame x Transform).
local function turnBone(bone: Bone, from: Vector3, to: Vector3)
	if from.Magnitude < 1e-4 or to.Magnitude < 1e-4 then
		return
	end
	local a, b = from.Unit, to.Unit
	local axis = a:Cross(b)
	local angle = math.acos(math.clamp(a:Dot(b), -1, 1))
	if axis.Magnitude < 1e-5 or angle < 1e-4 then
		return
	end
	local world = bone.TransformedWorldCFrame
	local turned = CFrame.new(world.Position) * CFrame.fromAxisAngle(axis.Unit, angle) * world.Rotation
	local parent = bone.Parent
	local parentWorld = if parent and parent:IsA("Bone")
		then parent.TransformedWorldCFrame
		elseif parent and parent:IsA("BasePart") then parent.CFrame
		else CFrame.identity
	bone.Transform = (parentWorld * bone.CFrame):Inverse() * turned
end

-- Two-bone IK by hand (IKControl had no effect on the skinned rig, QUINN AFTER 5d083cb): the elbow
-- stays in the arm's own bend plane; the hand is pulled `weight` of the way to the target.
local function solveArm(arm: Arm, goal: Vector3)
	local s = arm.upper.TransformedWorldCFrame.Position
	local e = arm.lower.TransformedWorldCFrame.Position
	local h = arm.hand.TransformedWorldCFrame.Position
	local a, b = (e - s).Magnitude, (h - e).Magnitude
	local toGoal = goal - s
	if a < 1e-3 or b < 1e-3 or toGoal.Magnitude < 1e-3 then
		return
	end
	local d = math.clamp(toGoal.Magnitude, math.abs(a - b) + 1e-3, a + b - 1e-3)
	local u = toGoal.Unit
	local bend = (e - s) - u * (e - s):Dot(u) -- the elbow's side, kept
	if bend.Magnitude < 1e-4 then
		bend = Vector3.new(0, 1, 0):Cross(u)
		if bend.Magnitude < 1e-4 then
			return
		end
	end
	local cosA = math.clamp((a * a + d * d - b * b) / (2 * a * d), -1, 1)
	local elbow = s + a * (u * cosA + bend.Unit * math.sqrt(1 - cosA * cosA))
	turnBone(arm.upper, e - s, elbow - s)
	local e2 = arm.lower.TransformedWorldCFrame.Position
	local h2 = arm.hand.TransformedWorldCFrame.Position
	turnBone(arm.lower, h2 - e2, goal - e2)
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
		entry.weight = weightAt(t)
	end
end

-- Studio QA log (CombatConfig.Debug.Enabled): per frame while pinned, per arm: the clip time, weight,
-- target, the hand before / after the solve, and at the next pass where the hand was (did the
-- Animator overwrite the solve in between?). Third try (QUINN fb0d573): measure, don't guess.
local DEBUG = RunService:IsStudio() and CombatConfig.Debug.Enabled
local function fmt(v: Vector3?): string
	return if v then string.format("%.2f,%.2f,%.2f", v.X, v.Y, v.Z) else "-"
end

-- Runs twice a frame: after the animation step (PreSimulation: the goal = the clip's hand moved
-- `weight` of the way to the target, kept) and last before the frame is drawn (render step: the SAME
-- kept goal again, so the blend is not applied twice): whichever the engine renders from carries it.
local function solve(pass: string)
	for character, entry in active do
		if entry.weight > 0 then
			for _, arm in entry.arms do
				if arm.upper.Parent and arm.lower.Parent and arm.hand.Parent then
					local before = arm.hand.TransformedWorldCFrame.Position
					local kept = arm.solvedAt
					if pass == "sim" or not arm.goal then
						arm.goal = before:Lerp(arm.target, entry.weight)
					end
					solveArm(arm, arm.goal :: Vector3)
					local after = arm.hand.TransformedWorldCFrame.Position
					arm.solvedAt = after
					if DEBUG then
						print(
							`[HandPin] {character.Name} {pass} {arm.hand.Name} t={string.format(
								"%.3f",
								if entry.track then entry.track.TimePosition else -1
							)} w={string.format("%.2f", entry.weight)} target={fmt(arm.target)} before={fmt(
								before
							)} after={fmt(after)} lastSolved={fmt(kept)} overwritten={if kept
								then tostring((kept - before).Magnitude > 0.05)
								else "-"} miss={string.format("%.2f", (after - arm.target).Magnitude)}`
						)
					end
				end
			end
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
	RunService.PreSimulation:Connect(function()
		solve("sim")
	end)
	RunService:BindToRenderStep("LedgeHandPin", Enum.RenderPriority.Last.Value, function()
		solve("render")
	end)
end

return LedgeHandPin
