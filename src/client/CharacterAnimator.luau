--!strict
-- Mirrored locomotion for RIGGED visual-only character models (docs/tech/rigged-visuals.md, step b).
-- Client only, every client, every character; nothing is sent. For a SwappedVisual the server marked
-- rigged (ModelSwapConfig.RiggedAttribute), every track the hidden R15 avatar's Animator plays (the
-- stock Animate script: idle / walk / run / jump / fall / climb / emotes) is played with the SAME
-- Animation on the visual's Animator: Looped, Priority, speed and weight copied, stopped with it.
-- The Bones are R15-named, so the stock keyframes drive them unchanged. Beyond
-- RiggedAnimateMaxDistance from the camera a visual stops animating (the local player's always runs).
-- Attack and state clips (step d, AnimationConfig): on AttackStarted the action's windup / strike /
-- recover clips play back to back, each fitted to the action's Windup / Active / Recovery; Charging and
-- Guarding play an entry clip then a loop. Clip ids: uploaded AssetIds, or in STUDIO ONLY ARI's
-- KeyframeSequences registered locally (KeyframeSequenceProvider). No id / not loaded = no clip, and
-- the caller's fallback runs (StormrendFX's grip-weld swing asks playsAttack / playsState).

local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local AnimationConfig = require(ReplicatedStorage.Shared.Config.AnimationConfig)
local ArmorSetConfig = require(ReplicatedStorage.Shared.Config.ArmorSetConfig)
local SampleMovePaths = require(ReplicatedStorage.Shared.Config.SampleMovePaths)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local Net = require(ReplicatedStorage.Shared.Net)

local CharacterAnimator = {}

local animLog: () -> ()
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
	clips: { [string]: AnimationTrack }, -- attack / state clips by clip name (loaded once)
	attackToken: number, -- bumps on every new attack / interrupt (a running chain stops)
	attackTrack: AnimationTrack?, -- the phase clip playing now
	fadingTrack: AnimationTrack?, -- the last attack's clip, still fading out after its chain ended
	-- A combo step's clip held on its last frame for CarryHoldSeconds, because the next step is cut
	-- from the same clip and starts there (FullClip Start = this End): that step carries straight on.
	heldTrack: AnimationTrack?,
	carrySeek: number, -- the held / playing step's recovery span (clip s): how far a carry may seek
	attackActionId: string?, -- what played last, so a chained combo step can hand over with no fade
	attackSpeed: number,
	stopDebt: number, -- hit-stop seconds the attack chain still has to wait out
	stateName: string?, -- the ActionState the state clips were last set for
	stateToken: number,
	stateTracks: { AnimationTrack },
	plain: boolean, -- the plain R15 avatar itself (no visual): clips play on its own Animator, no mirroring
	stoppedToken: number, -- the attack chain that already took its hit-stop (one per swing)
	attackStartedAt: number, -- os.clock() of the last AttackStarted (Studio "/dbg animlog")
}

local rigs: { [Model]: Rig } = {} -- by character
-- A character whose visual / Animators have not all replicated yet: host() re-runs as pieces arrive
-- (QUINN: the AnimationController + Animator land a frame AFTER the visual and its attribute).
local pending: { [Model]: RBXScriptConnection } = {}
local PENDING_TIMEOUT = 10 -- seconds; after this a rig that never completes is left (static pose)
local localPlayer = Players.LocalPlayer

local clipIds: { [string]: string } = {} -- clip name -> AnimationId (filled once at start)

-- The kit's own loop for a stock Animate track (AnimationConfig Kits.<kit>.Locomotion, by the
-- Animate script's StringValue name: idle / walk / run), as an Animation, or nil (the stock one).
-- LocomotionWhen names a character attribute that must be true for it (the Tank: only while his
-- rods are in his fists, KitVisuals' "WeaponDrawn"; the stock walk otherwise).
local function locomotionFor(character: Model, animation: Animation): Animation?
	-- Studio A/B of other run clips (AnimationConfig.RunClipTestAttribute): a number = a run AnimationId
	-- played for every hero's run, over the kit's own and the stock one. Never set in the live game.
	local test = workspace:GetAttribute(AnimationConfig.RunClipTestAttribute)
	local testHolder = animation.Parent
	if type(test) == "number" and test > 0 and testHolder and testHolder.Name == "run" then
		local clip = Instance.new("Animation")
		clip.Name = "RunClipTest"
		clip.AnimationId = `rbxassetid://{math.floor(test)}`
		return clip
	end
	local player = Players:GetPlayerFromCharacter(character)
	local kit = if player then player:GetAttribute("Class") else nil
	local config = if type(kit) == "string" then (AnimationConfig.Kits :: any)[kit] else nil
	-- a kit with its own run (Kits.<kit>.OwnRun) skips the shared one
	local ownRun = config ~= nil and config.OwnRun == true
	if AnimationConfig.RunClip > 0 and not ownRun and testHolder and testHolder.Name == "run" then
		local clip = Instance.new("Animation")
		clip.Name = "HeroRun"
		clip.AnimationId = `rbxassetid://{AnimationConfig.RunClip}`
		return clip
	end
	local when = if config then config.LocomotionWhen else nil
	if type(when) == "string" and character:GetAttribute(when) ~= true then
		return nil
	end
	local holder = animation.Parent
	local name = if config and config.Locomotion and holder then config.Locomotion[holder.Name] else nil
	local id = if type(name) == "string" then clipIds[name] else nil
	if not id then
		return nil
	end
	local own = Instance.new("Animation")
	own.Name = name :: string
	own.AnimationId = id
	return own
end

-- The stock Animate loop a source track belongs to ("idle" / "walk" / "run"), or nil.
local LOCO = { idle = true, walk = true, run = true }
local function locoName(source: AnimationTrack): string?
	local animation = source.Animation
	local holder = if animation then animation.Parent else nil
	return if holder and LOCO[holder.Name] then holder.Name else nil
end

-- Playback multiplier for a mirrored walk / run (AnimationConfig.Stride): the kit's stride vs the ground.
local function strideFor(rig: Rig, source: AnimationTrack): number
	local name = locoName(source)
	if name ~= "walk" and name ~= "run" then
		return 1
	end
	local player = Players:GetPlayerFromCharacter(rig.character)
	local kit = if player then player:GetAttribute("Class") else nil
	if type(kit) ~= "string" then
		return AnimationConfig.Stride.Default
	end
	local live = workspace:GetAttribute(AnimationConfig.Stride.AttributePrefix .. kit)
	if type(live) == "number" and live > 0 and live < 3 then
		return live
	end
	local walk = (AnimationConfig.Stride :: any).WalkKits
	if name == "walk" and walk and walk[kit] then
		return walk[kit]
	end
	return AnimationConfig.Stride.Kits[kit] or AnimationConfig.Stride.Default
end

local function fadeFor(source: AnimationTrack): number
	return if locoName(source) then AnimationConfig.LocomotionFade else FADE
end

local function mirrorTrack(rig: Rig, source: AnimationTrack)
	local animation = source.Animation
	if rig.plain or not animation or rig.pairs[source] then
		return
	end
	local own = locomotionFor(rig.character, animation)
	local played = own or animation
	-- (one track per stock Animation: the two idle variants never share, and so never stop each other)
	local id = if own and animation.Parent
		then `{own.AnimationId}#{animation.Parent.Name}#{animation.Name}`
		else played.AnimationId
	local mirror = rig.loaded[id]
	if not mirror then
		local ok, track = pcall(function(): AnimationTrack
			return rig.visualAnimator:LoadAnimation(played)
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
	m:Play(fadeFor(source), source.WeightTarget, source.Speed * strideFor(rig, source))
	local pair: Pair = { source = source, mirror = m }
	rig.pairs[source] = pair
	local stopped: RBXScriptConnection
	stopped = source.Stopped:Connect(function()
		stopped:Disconnect()
		if rig.pairs[source] == pair then
			rig.pairs[source] = nil
			m:Stop(fadeFor(source))
		end
	end)
end

local function stopAll(rig: Rig)
	for source, pair in rig.pairs do
		rig.pairs[source] = nil
		pair.mirror:Stop(FADE)
	end
end

-- The kit's locomotion switched (LocomotionWhen): re-mirror only the stock idle / walk / run tracks.
local function relocomote(rig: Rig)
	local player = Players:GetPlayerFromCharacter(rig.character)
	local kit = if player then player:GetAttribute("Class") else nil
	local config = if type(kit) == "string" then (AnimationConfig.Kits :: any)[kit] else nil
	local names = if config then config.Locomotion else nil
	if type(names) ~= "table" then
		names = { idle = true, walk = true, run = true } -- (the run clip test: the stock loops too)
	end
	local again: { AnimationTrack } = {}
	for source in rig.pairs do
		local animation = source.Animation
		local holder = if animation then animation.Parent else nil
		if holder and names[holder.Name] ~= nil then
			table.insert(again, source)
		end
	end
	for _, source in again do -- (not while iterating rig.pairs)
		local pair = rig.pairs[source]
		rig.pairs[source] = nil
		pair.mirror:Stop(FADE)
		mirrorTrack(rig, source)
	end
end

local function startAll(rig: Rig)
	for _, track in rig.sourceAnimator:GetPlayingAnimationTracks() do
		mirrorTrack(rig, track)
	end
end

-- ── attack / state clips ───────────────────────────────────────────────

-- Uploaded ids first; then, in Studio only, ARI's KeyframeSequences registered on THIS client.
local function registerClips()
	for name, id in AnimationConfig.AssetIds do
		clipIds[name] = `rbxassetid://{id}`
	end
	if AnimationConfig.UseWarriorClipsV2 then
		for name, id in AnimationConfig.WarriorClipIds_v2 do
			clipIds[name] = `rbxassetid://{id}` -- v2 over the legacy id of the same name
		end
	end
	if not (RunService:IsStudio() and AnimationConfig.StudioLocalClips) then
		return -- a live server registers nothing: no id, no clip, the fallback plays
	end
	local count = 0
	for _, folderName in AnimationConfig.StudioClipsFolders do
		local folder = ReplicatedStorage:FindFirstChild(folderName)
		if not folder then
			continue -- a kit whose clips are not mounted yet
		end
		for _, child in folder:GetChildren() do
			if
				child:IsA("KeyframeSequence")
				and (AnimationConfig.StudioPreferLocalClips or not clipIds[child.Name])
			then
				local ok, id = pcall(function(): string
					return KeyframeSequenceProvider:RegisterKeyframeSequence(child)
				end)
				if ok and type(id) == "string" and id ~= "" then
					clipIds[child.Name] = id
					count += 1
				end
			end
		end
	end
	print(`[Anim] Studio: {count} local clips registered (not uploaded)`)
end

-- The rig's loaded track for clip `name`, or nil (no id, or not loaded yet: Length 0).
local function clipTrack(rig: Rig, name: string): AnimationTrack?
	local track = rig.clips[name]
	if not track then
		local id = clipIds[name]
		if not id then
			return nil
		end
		local animation = Instance.new("Animation")
		animation.Name = name -- (named for "/dbg animlog")
		animation.AnimationId = id
		local ok, loaded = pcall(function(): AnimationTrack
			return rig.visualAnimator:LoadAnimation(animation)
		end)
		if not ok or not loaded then
			return nil
		end
		loaded.Priority = Enum.AnimationPriority.Action
		rig.clips[name] = loaded
		track = loaded
	end
	local t = track :: AnimationTrack
	return if t.Length > 0 then t else nil
end

local function preloadClips(rig: Rig)
	for name in clipIds do
		clipTrack(rig, name)
	end
end

local function kitOfAction(actionId: string): string?
	for kit: string in AnimationConfig.Kits :: { [string]: any } do
		-- (the class skills are Class<Kit>..., e.g. ClassWarriorWhirl)
		if string.sub(actionId, 1, #kit) == kit or string.sub(actionId, 1, 5 + #kit) == `Class{kit}` then
			return kit
		end
	end
	return nil
end

-- The attack clips for `actionId` under the kit's live picks, or nil.
local function rawAttackClips(actionId: string): AnimationConfig.AttackAnim?
	local kit = kitOfAction(actionId)
	if not kit then
		return nil
	end
	local config = (AnimationConfig.Kits :: any)[kit]
	local choices = Kits.choicesFor(kit)
	-- Kits name their combo differently: WarriorCombo1, TankCombo1, but ArcherShot1 and
	-- AssassinStab1. ComboId is that prefix when it is not "<Kit>Combo".
	local comboId = config.ComboId or `{kit}Combo`
	local digits = string.match(actionId, `^{comboId}(%d+)$`)
	local step = if digits then tonumber(digits) else nil
	if step then
		local combo = config.Combo[choices.Combo]
		return if combo then combo[step] else nil
	end
	-- Actions with their own id (the Tank's EarthBreaker / Hook / Throw): their clips directly, or
	-- by the pick that changes the swing.
	local byAction = if config.ByAction then config.ByAction[actionId] else nil
	if byAction then
		local pick = (byAction :: any).Pick
		if type(pick) == "string" then
			return (byAction :: any).ByChoice[(choices :: any)[pick]]
		end
		return byAction :: AnimationConfig.AttackAnim
	end
	if actionId == `{kit}Special` then
		return config.Special[choices.Special]
	elseif actionId == `{kit}Charge` then
		return config.Charge[choices.Charge]
	end
	return nil
end

-- A SampleClip cut at its clip's own markers (SampleMovePaths), as the FullClip it plays; anything
-- else as it is. A marker the clip does not have: nil (the action falls back), with one warning.
local warnedSamples: { [string]: boolean } = {}
-- The server windup of `actionId` (0 when unknown).
local function serverWindup(actionId: string?): number
	local action = if actionId then Actions.get(actionId) else nil
	return if action and type(action.Windup) == "number" then action.Windup else 0
end

local function resolveSample(entry: AnimationConfig.AttackAnim?, actionId: string?): AnimationConfig.AttackAnim?
	local sample = if entry then (entry :: any).Sample else nil
	if type(sample) ~= "string" then
		return entry
	end
	local clip = entry :: AnimationConfig.SampleClip
	local path = SampleMovePaths[sample]
	local hit = if path then path.Hits[clip.Hit] else nil
	local stop = if path and clip.EndAt then path.Windups[clip.EndAt] else nil
	if not path or not hit or (clip.EndAt and not stop) then
		if not warnedSamples[sample] then
			warnedSamples[sample] = true
			warn(`[Anim] {sample}: no marker for Hit {clip.Hit} / EndAt {clip.EndAt}; the action falls back`)
		end
		return nil
	end
	local start = if clip.Hit == 1 and not clip.FromWindup then 0 else path.Windups[clip.Hit] or 0
	-- plan d: never faster than 1x before the hit. A cut starts no earlier than its server windup
	-- before its Hit, and a combo step hands over where the next step's windup starts (the server's
	-- spacing, clip-hit-timing.md), so each windup plays at the clip's own pace.
	local windup = serverWindup(actionId)
	if windup > 0 then
		start = math.max(start, hit - windup)
	end
	local action = if actionId then Actions.get(actionId) else nil
	local nextWindup = serverWindup(if action then action.ComboNext else nil)
	if stop and clip.EndAt and nextWindup > 0 then
		local nextHit = path.Hits[clip.EndAt]
		if nextHit then
			stop = math.max(stop, nextHit - nextWindup)
		end
	end
	local finish = stop or path.Length
	local full: AnimationConfig.FullClip = {
		Full = sample,
		Start = math.min(start, hit),
		WindupEnd = hit,
		ActiveEnd = hit + math.min(AnimationConfig.SampleActiveSeconds, (finish - hit) / 2),
		End = stop,
		Tail = stop == nil,
		Root = if clip.Root ~= false and path.X then sample else nil,
	}
	return full
end

local function attackClips(actionId: string): AnimationConfig.AttackAnim?
	return resolveSample(rawAttackClips(actionId), actionId)
end

local function stateClips(character: Model, state: string): AnimationConfig.StateClips?
	local player = Players:GetPlayerFromCharacter(character)
	local kit = if player then player:GetAttribute("Class") else nil
	local config = if type(kit) == "string" then (AnimationConfig.Kits :: any)[kit] else nil
	local entry = if config then config.States[state] else nil
	if not entry or type(kit) ~= "string" then
		return nil
	end
	-- By the pick that owns the state, or the clips directly when the state has no pick to key on
	-- (the archer's charge is always Piercing).
	if type(entry.Pick) == "string" then
		return entry.ByChoice[Kits.choicesFor(kit)[entry.Pick]]
	end
	return entry :: AnimationConfig.StateClips
end

-- Called as each attack phase starts (1 windup, 2 strike, 3 recover) with the track that plays it, so
-- an effect can sync to the clip itself (WarriorFX: the strike's "Hit" KeyframeMarker) instead of a
-- timer; phase 0 (actionId "", no track) when an attack clip is stopped early. Purely a
-- notification: it changes nothing about how the clip plays.
type PhaseListener = (character: Model, actionId: string, phase: number, track: AnimationTrack?) -> ()
local phaseListeners: { PhaseListener } = {}

function CharacterAnimator.onPhase(listener: PhaseListener)
	table.insert(phaseListeners, listener)
end

-- The local hero's root drive (driveRoot below), ended by any stop of the attack.
local rootDrive: { [Model]: RBXScriptConnection } = setmetatable({}, { __mode = "k" }) :: any

local function stopAttack(rig: Rig, fade: number)
	local drive = rootDrive[rig.character]
	if drive then
		drive:Disconnect()
		rootDrive[rig.character] = nil
	end
	rig.attackToken += 1
	rig.stopDebt = 0
	local track = rig.attackTrack
	rig.attackTrack = nil
	if track then
		track:Stop(fade)
	end
	-- The previous swing's clip may still be fading out (FadeOut) when the next attack starts: stop it
	-- with this fade too, or it stays under the new clip at half weight (Asta 3, #170: hit 1 after a
	-- combo restart turned the forearm 106-114 deg in a frame while hit 3 was still at weight 0.4-0.5).
	local held = rig.heldTrack
	rig.heldTrack = nil
	if held and held ~= track and held.IsPlaying then
		held:Stop(fade)
	end
	local fading = rig.fadingTrack
	rig.fadingTrack = nil
	if fading and fading ~= track and fading.IsPlaying then
		fading:Stop(fade)
	end
	for _, listener in phaseListeners do
		task.spawn(listener, rig.character, "", 0, nil)
	end
end

local function stopState(rig: Rig)
	rig.stateToken += 1
	for _, track in rig.stateTracks do
		track:Stop(AnimationConfig.FadeOut)
	end
	rig.stateTracks = {}
end

local function stopClips(rig: Rig)
	stopAttack(rig, FADE)
	stopState(rig)
	rig.stateName = nil -- a state clip restarts when the rig comes back in range
end

-- One bad pair of split times warns once, not once per swing.
local warnedSplits: { [string]: boolean } = {}

-- What to play for `actionId` on this rig, or nil (not loaded, or the splits do not fit: the caller
-- falls back). `splits` is set only for the one-clip shape: { 0, windupEnd, activeEnd, length } in
-- CLIP seconds, so the player can fit each segment to the action's own seconds.
type Plan = {
	tracks: { AnimationTrack },
	splits: { number }?,
	lead: number?,
	spans: { number }?,
	full: string?,
	tail: boolean?,
	root: string?,
}

-- Where a clip's motion ends: AnimationConfig.ClipEnds for a clip padded with a held last pose (so it
-- never reaches its own end while in use), else its length.
local function clipEnd(name: string, track: AnimationTrack): number
	return AnimationConfig.ClipEnds[name] or track.Length
end

-- Is the rig looping its kit's own idle clip now (Kits.<kit>.Locomotion.idle, LocomotionWhen met,
-- the clip loaded)? The plain avatar never mirrors locomotion clips: false there.
local function idleClipPlays(rig: Rig): boolean
	if rig.plain or not rig.near then
		return false
	end
	local character = rig.character
	local player = Players:GetPlayerFromCharacter(character)
	local kit = if player then player:GetAttribute("Class") else nil
	local config = if type(kit) == "string" then (AnimationConfig.Kits :: any)[kit] else nil
	local names = if config then config.Locomotion else nil
	local idle = if type(names) == "table" then names.idle else nil
	if type(idle) ~= "string" then
		return false
	end
	local when = config.LocomotionWhen
	if type(when) == "string" and character:GetAttribute(when) ~= true then
		return false
	end
	return clipTrack(rig, idle) ~= nil
end

-- Are the bones on the kit's OWN locomotion loops right now (their mirrors' current weight adds up to
-- LoopsHoldWeight)? False while the stock loops still hold them, e.g. the holstered Tank mid-draw.
local function ownLoopsHold(rig: Rig): boolean
	if not idleClipPlays(rig) then
		return false
	end
	local player = Players:GetPlayerFromCharacter(rig.character)
	local kit = if player then player:GetAttribute("Class") else nil
	local config = if type(kit) == "string" then (AnimationConfig.Kits :: any)[kit] else nil
	local names = if config then config.Locomotion else nil
	if type(names) ~= "table" then
		return false
	end
	local own: { [string]: boolean } = {}
	for _, clip in names do
		own[clip] = true
	end
	own.HeroRun = AnimationConfig.RunClip > 0 -- (the shared run replaces the kit's own run)
	local weight = 0
	for _, pair in rig.pairs do
		local animation = pair.mirror.Animation
		if animation and own[animation.Name] and pair.mirror.IsPlaying then
			weight += pair.mirror.WeightCurrent
		end
	end
	return weight >= AnimationConfig.LoopsHoldWeight
end

local function readyAttack(rig: Rig, actionId: string): Plan?
	local clips = attackClips(actionId)
	if not clips or not rig.near then
		return nil
	end
	local full = (clips :: any).Full
	if type(full) == "string" then
		local one = clipTrack(rig, full)
		if not one then
			return nil
		end
		local entry = clips :: AnimationConfig.FullClip
		local splits = { entry.Start or 0, entry.WindupEnd, entry.ActiveEnd, entry.End or clipEnd(full, one) }
		for i = 1, 4 do
			-- Equal is allowed: an action with no active phase at all (the archer's backflip, Active
			-- = 0) has ActiveEnd == WindupEnd, and that segment is simply held. Going BACKWARDS, or
			-- past the end of the clip, is not.
			if (i > 1 and splits[i] < splits[i - 1]) or splits[i] < 0 or splits[i] > one.Length + 1e-3 then
				if not warnedSplits[full] then
					warnedSplits[full] = true
					warn(
						`[Anim] {full}: WindupEnd {entry.WindupEnd} / ActiveEnd {entry.ActiveEnd} do not fit `
							.. `a clip of {string.format("%.2f", one.Length)}s; the action falls back`
					)
				end
				return nil
			end
		end
		return {
			tracks = { one },
			splits = splits,
			lead = entry.Lead,
			full = full,
			tail = entry.Tail,
			root = entry.Root,
		}
	end
	local three = clips :: AnimationConfig.AttackClips
	local windup = clipTrack(rig, three.Windup)
	local strike = clipTrack(rig, three.Strike)
	local recover = clipTrack(rig, three.Recover)
	if windup and strike and recover then
		local spans = { clipEnd(three.Windup, windup), clipEnd(three.Strike, strike), clipEnd(three.Recover, recover) }
		return { tracks = { windup, strike, recover }, lead = three.Lead, spans = spans }
	end
	return nil
end

-- The rest of a SampleClip after the server's Recovery (its follow-through), at the clip's own pace:
-- it is the rig's fading track, so the next attack or an interrupt blends over it (stopAttack). It
-- fades out on its own at `stopAt` (clip s), or as soon as the hero walks.
local function followThrough(rig: Rig, track: AnimationTrack, stopAt: number)
	rig.fadingTrack = track
	local root = rig.character:FindFirstChild("HumanoidRootPart")
	task.spawn(function()
		local finish = math.min(stopAt, track.Length) - AnimationConfig.EndHoldMargin
		while rig.fadingTrack == track and track.IsPlaying do
			-- (the root's own speed: MoveDirection is only set for the local player's character)
			local velocity = if root and root:IsA("BasePart") then root.AssemblyLinearVelocity else Vector3.zero
			local walking = (velocity * Vector3.new(1, 0, 1)).Magnitude > AnimationConfig.TailStopMoveSpeed
			if walking or track.TimePosition >= finish then
				track:AdjustSpeed(0)
				track:Stop(AnimationConfig.FadeOut)
				return
			end
			RunService.Heartbeat:Wait()
		end
	end)
end

-- The local hero's HumanoidRootPart follows `clip`'s root path (SampleMovePaths) while `track` plays
-- it: each frame by the path's step since the last frame, in the facing the attack started with, so
-- anything else that moves the hero (a knockback) adds to it instead of being undone.
local function pathAt(path: any, t: number): (number, number)
	local xs, zs = path.X :: { number }, path.Z :: { number }
	local f = math.clamp(t, 0, path.Length) * path.Fps
	local i = math.clamp(math.floor(f) + 1, 1, #xs)
	local j = math.min(i + 1, #xs)
	local a = f - (i - 1)
	return xs[i] + (xs[j] - xs[i]) * a, zs[i] + (zs[j] - zs[i]) * a
end
local function driveRoot(character: Model, track: AnimationTrack, clip: string)
	local old = rootDrive[character]
	if old then
		old:Disconnect()
	end
	local path = SampleMovePaths[clip]
	local root = character:FindFirstChild("HumanoidRootPart")
	if not path or not path.X or not root or not root:IsA("BasePart") then
		return
	end
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.01 then
		return
	end
	local facing = CFrame.lookAt(Vector3.zero, look.Unit)
	-- (read on the first frame: the track is (re)started and sought after this call)
	local lastX: number?, lastZ: number? = nil, nil
	local connection: RBXScriptConnection
	connection = RunService.PreSimulation:Connect(function()
		if not track.IsPlaying or not root.Parent then
			connection:Disconnect()
			if rootDrive[character] == connection then
				rootDrive[character] = nil
			end
			return
		end
		local x, z = pathAt(path, track.TimePosition)
		local fromX, fromZ = lastX or x, lastZ or z
		local step = facing:VectorToWorldSpace(Vector3.new(x - fromX, 0, z - fromZ))
		lastX, lastZ = x, z
		if step.Magnitude > 1e-4 then
			root.CFrame += step
		end
	end)
	rootDrive[character] = connection
end

-- Does the server move the hero during `action` itself (a dash, a lunge, a blink)? Then the clip's
-- root path is not applied on top of it.
local function movesItself(action: any): boolean
	return action.Movement ~= nil or action.Lunge ~= nil or action.Launch ~= nil or action.RepositionBehind ~= nil
end

local function playAttack(rig: Rig, actionId: string)
	local plan = readyAttack(rig, actionId)
	-- A step that CONTINUES the combo the last one started hands over with no fade at all, so four
	-- stabs cut from one take read as one motion instead of four clips (ARI / DANA 2.12: at 0.25 s a
	-- stab, a 0.06 s fade-in is a quarter of the clip and reads as a stutter). Anything else - a new
	-- chain, another action - still fades in normally.
	local previousAction = Actions.get(rig.attackActionId or "")
	local chained = previousAction ~= nil and previousAction.ComboNext == actionId
	-- A step cut from the same clip as the step before it (FullClip Start/End, Warrior_WB): while that
	-- track still holds the previous step's end it simply carries on - no restart, no blend.
	local first = if plan then plan.tracks[1] else nil
	local carried = if chained
			and plan
			and plan.splits
			and (rig.attackTrack == first or rig.heldTrack == first)
		then first
		else nil
	if carried and not carried.IsPlaying then
		carried = nil
	end
	if carried then
		rig.attackTrack = nil -- (stopAttack below must not stop it)
		rig.heldTrack = nil
	end
	rig.attackActionId = actionId
	rig.attackStartedAt = os.clock()
	local action = Actions.get(actionId)
	-- A combo opener from the kit's idle clip fades in fast; anything else on a rig (skills, Lunge, a
	-- draw from the holstered stock idle) has further to travel and fades in slower (FadeInSlow).
	-- "From the kit's own loops" is read off the tracks actually playing, not WeaponDrawn: the server
	-- draws the Tank's rods in the same frame as the attack, and with deferred signals the attribute
	-- is already true here while its handler (which swaps the loops) has not run yet (QUINN 4.12).
	local quick = rig.plain or (action ~= nil and action.ComboNext ~= nil and ownLoopsHold(rig))
	local fadeIn = if chained
		then AnimationConfig.PhaseFade
		elseif quick then AnimationConfig.FadeIn
		else AnimationConfig.FadeInSlow
	-- any attack (clip or not) ends the previous chain; a new chain cross-fades with what was playing
	stopAttack(rig, fadeIn)
	if not plan or not action then
		return
	end
	-- QUINN: a stun in the same server frame as the attack start reaches the client BEFORE AttackStarted
	-- (the server rejected the attack); already interrupted = no chain.
	local state = rig.character:GetAttribute(CombatConfig.ActionStateAttribute)
	if type(state) == "string" and table.find(AnimationConfig.InterruptStates, state) then
		return
	end
	local token = rig.attackToken
	local seconds = { action.Windup, action.Active, action.Recovery }
	local lead = math.clamp(plan.lead or 0, 0, math.max(action.Windup - AnimationConfig.MinPhaseSeconds, 0))
	seconds[1] -= lead
	seconds[3] += lead
	local splits = plan.splits
	if plan.root and rig.character == Players.LocalPlayer.Character and not movesItself(action) then
		driveRoot(rig.character, plan.tracks[1], plan.root)
	end
	task.spawn(function()
		local previous: AnimationTrack? = nil
		for i = 1, 3 do
			if rig.attackToken ~= token then
				return
			end
			-- One clip: segment i of the same timeline. Three clips: clip i, as before. Either way the
			-- segment is sped to fit the action's own phase seconds, so the strike lands on time.
			local track = if splits then plan.tracks[1] else plan.tracks[i]
			local phase = math.max(seconds[i], AnimationConfig.MinPhaseSeconds)
			local span = if splits then splits[i + 1] - splits[i] else (plan.spans :: { number })[i]
			-- A zero-length segment holds the pose for its phase instead of scrubbing (speed 0); on
			-- the first segment there would be nothing to hold, so it plays at normal speed.
			-- A follow-through (plan.tail) plays at the clip's own pace, not squeezed into Recovery.
			local tail = i == 3 and plan.tail == true
			local speed = if tail then 1 elseif span > 0 then span / phase elseif i == 1 then 1 else 0
			track.Looped = false
			if splits then
				if i == 1 and not carried then
					track:Play(fadeIn, 1, speed)
					-- (always: a later cut of a multi-action clip, or a restart of a clip still fading out)
					track.TimePosition = splits[1]
				else
					track:AdjustSpeed(speed)
				end
				-- Only ever forward, and only by a frame or so: correcting BACKWARD is a visible snap
				-- (QUINN: the backflip ran to 0.27 and jumped back to 0.25), and so is a long forward
				-- seek (QUINN 4.12: Titan Slam, paused by hit-stops at 0.33, was set to 0.55 in one frame,
				-- 89 deg). The phases now wait for the clip's own time, so the gap is normally tiny.
				local gap = splits[i] - track.TimePosition
				local maxSeek = AnimationConfig.MaxSeekSeconds + (if i == 1 and carried then rig.carrySeek else 0)
				if gap > 0 and gap <= maxSeek then
					track.TimePosition = splits[i]
				end
			else
				track:Play(if i == 1 then fadeIn else AnimationConfig.PhaseFade, 1, speed)
				if previous and previous ~= track then
					previous:Stop(AnimationConfig.PhaseFade)
				end
			end
			rig.attackTrack = track
			rig.attackSpeed = speed
			if i == 3 then
				rig.carrySeek = span
			end
			previous = track
			for _, listener in phaseListeners do
				task.spawn(listener, rig.character, actionId, i, track)
			end
			-- Where this phase ends on the clip's OWN timeline. Waiting for the clip to get there (not
			-- for the wall clock) lets every slow-down - our hit-stop, TankFX's, a frame hitch - simply
			-- delay the next phase, with no catch-up seek.
			local phaseEnd = if splits then splits[i + 1] else span
			if i == 3 then
				-- Hold the clip's LAST frame for the fade out: a non-looped clip that reaches its end
				-- stops at once, so Stop(FadeOut) after it faded nothing and the hand snapped 1.3-1.6
				-- studs back to the stock pose in one frame (Asta 3, 3.12).
				phaseEnd -= AnimationConfig.EndHoldMargin * speed
			end
			if speed > 0 and not tail then
				local giveUpAt = os.clock() + phase + AnimationConfig.MaxClipLagSeconds
				while
					rig.attackToken == token
					and track.IsPlaying
					and track.TimePosition < phaseEnd - 1e-3
					and os.clock() < giveUpAt
				do
					RunService.Heartbeat:Wait()
				end
			else
				-- A held (zero-length) segment, or a follow-through (the server's Recovery; the clip
				-- plays on after it): wall time, plus any hit-stop.
				task.wait(phase)
				while rig.stopDebt > 0 and rig.attackToken == token do
					local debt = rig.stopDebt
					rig.stopDebt = 0
					task.wait(debt)
				end
			end
			rig.stopDebt = 0
			if i == 3 and not tail and rig.attackToken == token and track.IsPlaying then
				track:AdjustSpeed(0)
				rig.attackSpeed = 0
			end
		end
		if rig.attackToken == token then
			rig.attackTrack = nil
			-- The next combo step starts where this one ends, in this clip: hold the last frame a
			-- moment for it (its AttackStarted arrives a half round trip after the server's Idle).
			local nextClips: any = if action.ComboNext then attackClips(action.ComboNext) else nil
			local holds = splits ~= nil
				and plan.full ~= nil
				and nextClips ~= nil
				and nextClips.Full == plan.full
				and type(nextClips.Start) == "number"
				and math.abs(nextClips.Start - splits[4]) < 1e-3
			if previous and plan.tail and splits then
				followThrough(rig, previous, splits[4])
			elseif previous and holds then
				local held = previous
				rig.heldTrack = held
				task.delay(AnimationConfig.CarryHoldSeconds, function()
					if rig.heldTrack == held then
						rig.heldTrack = nil
						held:Stop(AnimationConfig.FadeOut)
						rig.fadingTrack = held
					end
				end)
			elseif previous then
				previous:Stop(AnimationConfig.FadeOut)
				rig.fadingTrack = previous
			end
		end
	end)
end

-- A parry landed for this owner: the kit's Parry clip once, over the guard loop (upper body). Pure
-- visual; the stun and push were decided on the server. No clip for the kit = nothing plays.
local function playParry(rig: Rig)
	local player = Players:GetPlayerFromCharacter(rig.character)
	local kit = if player then player:GetAttribute("Class") else nil
	local config = if type(kit) == "string" then (AnimationConfig.Kits :: any)[kit] else nil
	local name = if config then config.Parry else nil
	local track = if type(name) == "string" and rig.near then clipTrack(rig, name) else nil
	if not track then
		return
	end
	track.Priority = Enum.AnimationPriority.Action2 -- over the guard loop (Action)
	track.Looped = false
	track:Play(AnimationConfig.FadeIn)
end

-- Warrior AAA (Phase 2): the kit's own reaction clips (Kits.<kit>.Reactions), played on its rig when
-- something happens TO the hero: Hit, Blocked, Knockback, Stagger, Knockdown, GetUp, Land, Death. Pure
-- presentation: the server already decided the damage, the status and the push. A kit with no
-- Reactions table (every kit but the Warrior) plays nothing, so the other classes do not change.
local function reactionTrack(rig: Rig, key: string): AnimationTrack?
	local player = Players:GetPlayerFromCharacter(rig.character)
	local kit = if player then player:GetAttribute("Class") else nil
	local config = if type(kit) == "string" then (AnimationConfig.Kits :: any)[kit] else nil
	local reactions = if config then config.Reactions else nil
	local name = if type(reactions) == "table" then reactions[key] else nil
	return if type(name) == "string" and rig.near then clipTrack(rig, name) else nil
end

local function playReaction(rig: Rig, key: string, hold: boolean?): boolean
	local track = reactionTrack(rig, key)
	if not track then
		return false
	end
	-- a hit or a landing never cuts the hero's own swing; a stagger, a knockdown or death always does
	local light = key == "Hit" or key == "Land" or key == "Blocked"
	if light and rig.attackTrack and rig.attackTrack.IsPlaying then
		return false
	end
	if not light then
		stopAttack(rig, AnimationConfig.PhaseFade)
	end
	track.Priority = if key == "Blocked" or key == "Hit"
		then Enum.AnimationPriority.Action2
		else Enum.AnimationPriority.Action3
	track.Looped = false
	if key == "GetUp" then -- the get-up starts on the knockdown's held kneel and takes over from it
		local down = reactionTrack(rig, "Knockdown")
		if down and down.IsPlaying then
			down:Stop(0.08)
		end
	end
	track:Play(if key == "Land" then 0.06 elseif key == "GetUp" then 0.08 else 0, 1, 1) -- a reaction starts on its struck pose
	if hold then -- death: held on its last pose until the character is removed
		task.delay(math.max(0, track.Length - 1 / 30), function()
			if track.IsPlaying then
				track:AdjustSpeed(0)
			end
		end)
	end
	return true
end

-- Status attributes (StatusService: "<Status>Until") the rig reacts to, by reaction key.
local STATUS_REACTIONS = { StaggeredUntil = "Stagger", KnockdownUntil = "Knockdown" }

local function hookReactions(rig: Rig)
	local character = rig.character
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	for attribute, key in STATUS_REACTIONS do
		table.insert(
			rig.connections,
			character:GetAttributeChangedSignal(attribute):Connect(function()
				local untilTime = character:GetAttribute(attribute)
				if type(untilTime) ~= "number" then
					if key == "Knockdown" then
						playReaction(rig, "GetUp")
					end
					return
				end
				playReaction(rig, key, key == "Knockdown") -- a knockdown stays down until GetUp
			end)
		)
	end
	if humanoid then
		table.insert(
			rig.connections,
			humanoid.Died:Connect(function()
				playReaction(rig, "Death", true)
			end)
		)
		table.insert(
			rig.connections,
			humanoid.StateChanged:Connect(function(_, new: Enum.HumanoidStateType)
				if new == Enum.HumanoidStateType.Landed then
					playReaction(rig, "Land")
				end
			end)
		)
	end
end

-- plan d: the charge clip of what `character` is charging (its SampleClip's Charge), if loaded.
local function chargeTrack(rig: Rig): AnimationTrack?
	local actionId = rig.character:GetAttribute(CombatConfig.ChargeActionAttribute)
	local entry: any = if type(actionId) == "string" then rawAttackClips(actionId) else nil
	local name = if type(entry) == "table" then entry.Charge else nil
	return if type(name) == "string" then clipTrack(rig, name) else nil
end

-- The owner's ActionState changed: interrupts stop the attack; Charging / Guarding play their clips.
local function updateState(rig: Rig)
	local state = rig.character:GetAttribute(CombatConfig.ActionStateAttribute)
	local name = if type(state) == "string" then state else nil
	if name == rig.stateName then
		return
	end
	rig.stateName = name
	stopState(rig)
	if not name then
		return
	end
	if table.find(AnimationConfig.InterruptStates, name) then
		stopAttack(rig, AnimationConfig.FadeOut)
		return
	end
	if name == "Charging" and rig.near then
		-- the charge part, once at the clip's own pace, then held on its last frame until the release
		local charge = chargeTrack(rig)
		if charge then
			stopAttack(rig, AnimationConfig.PhaseFade)
			local token = rig.stateToken
			charge.Looped = false
			charge:Play(AnimationConfig.FadeIn)
			rig.stateTracks = { charge }
			task.spawn(function()
				task.wait(math.max(0, charge.Length - charge.TimePosition - 1 / 30))
				if rig.stateToken == token and charge.IsPlaying then
					charge:AdjustSpeed(0)
				end
			end)
			return
		end
	end
	local clips = stateClips(rig.character, name)
	if not clips or not rig.near then
		return
	end
	local enter = clipTrack(rig, clips.Enter)
	local loop = clipTrack(rig, clips.Loop)
	if not enter or not loop then
		return
	end
	stopAttack(rig, AnimationConfig.PhaseFade)
	local token = rig.stateToken
	enter.Looped = false
	local fast = rig.plain or table.find(AnimationConfig.FastEntryClips, clips.Enter) ~= nil
	enter:Play(if fast then AnimationConfig.FadeIn else AnimationConfig.FadeInSlow)
	rig.stateTracks = { enter, loop }
	task.delay(enter.Length, function()
		if rig.stateToken == token then
			loop.Looped = true
			loop:Play(AnimationConfig.PhaseFade)
			enter:Stop(AnimationConfig.PhaseFade)
		end
	end)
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
	stopClips(rig)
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

local function newRig(character: Model, visual: Model, source: Animator, target: Animator, plain: boolean): Rig
	return {
		character = character,
		visual = visual,
		sourceAnimator = source,
		visualAnimator = target,
		pairs = {},
		loaded = {},
		near = true,
		connections = {},
		clips = {},
		attackToken = 0,
		attackTrack = nil,
		attackSpeed = 1,
		stopDebt = 0,
		carrySeek = 0,
		stateName = nil,
		stateToken = 0,
		stateTracks = {},
		plain = plain,
		stoppedToken = -1,
		attackStartedAt = 0,
	}
end

-- The plain R15 avatar (no visual: HeroVisuals off, Nir's place). Orel's clips use R15 part names, so
-- they play on the Humanoid's own Animator (Asta 3, 3.12: no twisted limbs). HeroPose steps aside for
-- every attack that has a loaded clip and keeps swinging the rest (Archer / Mage / Assassin).
local function hostPlain(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil
	if not animator then
		waitAndHost(character)
		return
	end
	stopWaiting(character)
	local rig = newRig(character, character, animator, animator, true)
	rigs[character] = rig
	preloadClips(rig)
	table.insert(
		rig.connections,
		character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
			updateState(rig)
		end)
	)
	updateState(rig)
end

-- FootPlant: the visual drops so the lower foot's SOLE (the visible boot bottom) touches the floor.
-- Floor-based (QUINN 12-04: comparing the animated ankle with its rest pose did nothing, because the
-- rig floats at rest too): sole = the worn boot's lowest corner, carried on the foot Bone's animated
-- pose; with no boot, the ankle minus AnkleToSole. drop = the lower sole's height over the floor
-- under the hero, minus Clearance. Client side, per rig: every client does it for every hero it draws
-- (C0 is never sent back).
local footRay = RaycastParams.new()
footRay.FilterType = Enum.RaycastFilterType.Exclude
footRay.RespectCanCollide = true

type Sole = { bone: Bone, boot: Instance?, corners: { Vector3 }? } -- corners: the boot's box in Bone space

-- The worn boot on a foot Bone (ArmorSetConfig piece model on that Bone, in the KitArmor container)
-- and its 8 box corners in the Bone's space. Measured through its proxy, never world poses (the
-- boot is welded to ArmorProxy_<name>, whose BoneGrip satisfies proxy * grip = the Bone), so the
-- result is right even before the constraint has moved it onto the animated Bone.
local function bootCorners(character: Model, boneName: string): (Instance?, { Vector3 }?)
	local container = character:FindFirstChild(ArmorSetConfig.ContainerName)
	local bootName = AnimationConfig.FootPlant.Soles[boneName]
	local boot = if container and bootName then container:FindFirstChild(bootName) else nil
	local proxy = if bootName then character:FindFirstChild("ArmorProxy_" .. bootName) else nil
	local grip = if proxy then proxy:FindFirstChild("BoneGrip") else nil
	if not boot or not proxy or not proxy:IsA("BasePart") or not grip or not grip:IsA("Attachment") then
		return nil, nil
	end
	local cf: CFrame, size: Vector3
	if boot:IsA("Model") then
		cf, size = boot:GetBoundingBox()
	elseif boot:IsA("BasePart") then
		cf, size = boot.CFrame, boot.Size
	else
		return nil, nil
	end
	local toBone = grip.CFrame:Inverse() * proxy.CFrame:Inverse() * cf
	local corners = {}
	for _, x in { -0.5, 0.5 } do
		for _, y in { -0.5, 0.5 } do
			for _, z in { -0.5, 0.5 } do
				table.insert(corners, toBone * (size * Vector3.new(x, y, z)))
			end
		end
	end
	return boot, corners
end

local function plantFeet(rig: Rig)
	local cfg = AnimationConfig.FootPlant
	if rig.plain then
		return
	end
	local visual = rig.visual
	-- (looked up lazily: the visual's weld, Bones and boots can replicate after host runs; QUINN 12-04)
	local rootWeld: Weld? = nil
	local soles: { Sole } = {}
	local booted = false
	local base = CFrame.identity
	local applied = 0
	local written: CFrame? = nil -- the C0 last written here (another writer - MageFX's cast - pauses this)
	local nextLookup = 0
	local function resolve(): boolean
		local ready = rootWeld ~= nil and (rootWeld :: Weld).Parent ~= nil and #soles > 0
		if ready and booted then
			for _, sole in soles do
				if not (sole.boot :: Instance).Parent then
					booted = false -- (taken off or swapped: measured again below)
				end
			end
			if booted then
				return true
			end
		end
		local now = os.clock()
		if now < nextLookup then
			return ready
		end
		nextLookup = now + 0.5
		if not ready then
			rootWeld, soles, applied, written = nil, {}, 0, nil
			for _, descendant in visual:GetDescendants() do
				if descendant:IsA("Weld") and descendant.Name == "VisualRootWeld" then
					rootWeld = descendant
					break
				end
			end
			-- (by class: the rig also carries Attachments with the same names, e.g. "LeftFoot" on the
			-- root part, which a plain FindFirstChild finds first - Asta 3, 6.12)
			for _, name in cfg.Feet do
				for _, found in visual:GetDescendants() do
					if found:IsA("Bone") and found.Name == name then
						table.insert(soles, { bone = found })
						break
					end
				end
			end
			local weld = rootWeld
			if not weld or #soles == 0 then
				rootWeld = nil
				return false
			end
			base = weld.C0
		end
		-- the boots (mounted by the server after the visual): measured while missing, again when swapped
		booted = true
		for _, sole in soles do
			if not sole.boot or not sole.boot:IsDescendantOf(rig.character) then
				sole.boot, sole.corners = bootCorners(rig.character, sole.bone.Name)
				booted = booted and sole.corners ~= nil
			end
		end
		return true
	end
	local function soleY(sole: Sole): number
		local pose = sole.bone.TransformedWorldCFrame
		local corners = sole.corners
		if not corners then
			return pose.Y - cfg.AnkleToSole
		end
		local lowest = math.huge
		for _, corner in corners do
			lowest = math.min(lowest, (pose * corner).Y)
		end
		return lowest
	end
	local function skipped(): boolean
		local track = rig.attackTrack or rig.fadingTrack or rig.heldTrack
		local animation = if track then track.Animation else nil
		return animation ~= nil and table.find(cfg.SkipClips, animation.Name) ~= nil
	end
	-- run lean (AnimationConfig.RunLean): smoothed pitch / roll (degrees), tilted about the feet
	local leanCfg = AnimationConfig.RunLean
	local pitch, roll = 0, 0
	local lastSpeed = 0
	local accel = 0
	local lastLook: Vector3? = nil
	local yawRate = 0
	table.insert(
		rig.connections,
		RunService.PreSimulation:Connect(function(dt: number)
			local flag = workspace:GetAttribute(cfg.Attribute)
			local on = if type(flag) == "boolean" then flag else cfg.Enabled
			local leanFlag = workspace:GetAttribute(leanCfg.Attribute)
			local leanOn = if type(leanFlag) == "boolean" then leanFlag else leanCfg.Enabled
			local tilted = math.abs(pitch) > 1e-3 or math.abs(roll) > 1e-3
			if not on and not leanOn and applied == 0 and not tilted then
				return
			end
			local humanoid = rig.character:FindFirstChildOfClass("Humanoid")
			local hrp = rig.character:FindFirstChild("HumanoidRootPart")
			if not humanoid or not hrp or not hrp:IsA("BasePart") or not resolve() then
				return
			end
			local weld = rootWeld :: Weld
			if written and (weld.C0.Position - written.Position).Magnitude > 1e-3 then
				return -- another system holds the weld (MageFX's cast); it restores this C0 after
			end
			local drop = 0
			local grounded = true
			if not on then
				-- (no FootPlant ray: a nearly still vertical speed counts as on the ground)
				grounded = math.abs(hrp.AssemblyLinearVelocity.Y) < 3
			end
			if on and rig.near and not skipped() then
				footRay.FilterDescendantsInstances = { rig.character }
				local hit = workspace:Raycast(hrp.Position, Vector3.new(0, -(humanoid.HipHeight + 6), 0), footRay)
				-- (in the air - a jump, a leap, a launch - nothing to plant on; from the ray, since
				-- FloorMaterial only updates for Humanoids this client owns)
				local standing = hit ~= nil
					and hrp.Position.Y - hit.Position.Y <= humanoid.HipHeight + hrp.Size.Y / 2 + cfg.GroundTolerance
				grounded = standing
				if hit and standing then
					-- the lower sole over the floor; the Bones already carry the drop applied last
					-- frame (the visual hangs on the current weld), so it is added back
					local lowest = math.huge
					for _, sole in soles do
						lowest = math.min(lowest, soleY(sole))
					end
					drop = math.clamp(lowest + applied - hit.Position.Y - cfg.Clearance, 0, cfg.MaxDrop)
					if math.abs(drop - applied) < cfg.Deadband then
						drop = applied -- (idle sway: left alone)
					end
				end
			end
			-- lean: from the root's flat velocity in its own space, its change, and its turning
			local targetPitch, targetRoll = 0, 0
			local look = hrp.CFrame.LookVector * Vector3.new(1, 0, 1)
			if leanOn and rig.near and not skipped() and humanoid.Health > 0 and dt > 0 then
				local flat = hrp.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
				local speed = flat.Magnitude
				local localVel = hrp.CFrame:VectorToObjectSpace(flat)
				local full = leanCfg.FullSpeed
				local frac = math.clamp(speed / full, 0, 1)
				local forward = -localVel.Z / full
				targetPitch = if forward >= 0
					then math.min(forward, 1) * leanCfg.ForwardDeg
					else math.max(forward, -1) * leanCfg.BackDeg
				targetRoll = math.clamp(localVel.X / full, -1, 1) * leanCfg.SideDeg
				-- speed change (smoothed): a start leans in a little more, a stop settles back
				local rawAccel = (speed - lastSpeed) / dt
				accel += (rawAccel - accel) * math.min(1, dt * 12)
				targetPitch += math.clamp(accel * leanCfg.AccelDegPerUnit, -leanCfg.AccelMaxDeg, leanCfg.AccelMaxDeg)
				lastSpeed = speed
				-- turning (rad/s, + = left): bank into the turn, scaled by speed
				if lastLook and look.Magnitude > 1e-3 and (lastLook :: Vector3).Magnitude > 1e-3 then
					local u, v = (lastLook :: Vector3).Unit, look.Unit
					local turn = math.atan2(u:Cross(v).Y, u:Dot(v)) / dt
					yawRate += (turn - yawRate) * math.min(1, dt * 10)
				end
				targetRoll += -yawRate * leanCfg.BankDegPerRad * frac
				-- (the whole sideways lean capped, so the fastest kit never banks past BankMaxDeg)
				targetRoll = math.clamp(targetRoll, -leanCfg.BankMaxDeg, leanCfg.BankMaxDeg)
				if not grounded then
					targetPitch *= leanCfg.AirScale
					targetRoll *= leanCfg.AirScale
				end
			else
				lastSpeed, accel, yawRate = 0, 0, 0
			end
			lastLook = look
			local k = 1 - math.exp(-leanCfg.Response * math.max(dt, 0))
			pitch += (targetPitch - pitch) * k
			roll += (targetRoll - roll) * k
			if math.abs(pitch) < 0.01 and math.abs(roll) < 0.01 and targetPitch == 0 and targetRoll == 0 then
				pitch, roll = 0, 0
			end
			local leanChanged = math.abs(pitch) > 1e-3 or math.abs(roll) > 1e-3 or tilted
			if math.abs(drop - applied) > 1e-3 or leanChanged then
				applied = drop
				-- tilt about the point under the feet (root space): + pitch = forward (top toward -Z),
				-- + roll = toward +X
				local feet = Vector3.new(0, -(humanoid.HipHeight + hrp.Size.Y / 2), 0)
				local tilt = CFrame.new(feet) * CFrame.Angles(-math.rad(pitch), 0, -math.rad(roll)) * CFrame.new(-feet)
				-- (world down, in the root's space: a tilted root still drops straight down)
				written = CFrame.new(hrp.CFrame:VectorToObjectSpace(Vector3.new(0, -drop, 0))) * tilt * base
				weld.C0 = written :: CFrame
			end
		end)
	)
end

-- Weapon arms swing less while running (AnimationConfig.SteadyArms): each arm Bone is pulled toward
-- its own smoothed pose, so the swing shrinks and the average (the carry) stays. HoldFromIdle kits pull
-- their weapon arms toward the ready-pose recorded from their own idle clip instead.
local function steadyArms(rig: Rig)
	local cfg = AnimationConfig.SteadyArms
	if rig.plain then
		return
	end
	local bones: { Bone } = {}
	local means: { [Bone]: CFrame } = {}
	local holds: { [Bone]: CFrame } = {} -- the idle ready-pose (HoldFromIdle kits)
	local holdKit = false
	local found = false
	local nextLookup = 0
	local weight = 0
	local probe: AnimationTrack? = nil -- the kit's idle clip, loaded, waiting to be read (HoldFromIdle)
	local probeJoints: { [Instance]: CFrame }? = nil -- the pose on screen when the probe started
	local probeFrames = 0
	table.insert(
		rig.connections,
		RunService.PreSimulation:Connect(function(dt: number)
			if not rig.near then
				if probe and probeJoints then -- (out of range mid-probe: stop it, start over when near)
					(probe :: AnimationTrack):Stop(0)
					probeJoints = nil
				end
				return
			end
			if not found then
				local now = os.clock()
				if now < nextLookup then
					return
				end
				nextLookup = now + 1
				local player = Players:GetPlayerFromCharacter(rig.character)
				local kit = if player then player:GetAttribute("Class") else nil
				local sides = if type(kit) == "string" then cfg.Kits[kit] else nil
				if not sides then
					return
				end
				holdKit = cfg.HoldFromIdle[kit :: string] == true
				local wanted: { [string]: boolean } = {}
				for _, side in sides do
					for _, part in (if holdKit then cfg.HoldBones else cfg.Bones) do
						wanted[side .. part] = true
					end
				end
				-- (by class: Attachments share these names)
				for _, descendant in rig.visual:GetDescendants() do
					if descendant:IsA("Bone") and wanted[descendant.Name] then
						table.insert(bones, descendant)
					end
				end
				found = #bones > 0
				if not found then
					return
				end
				if holdKit then
					-- the ready-pose up front, so a hero who runs before ever standing in it (the Tank
					-- right after his first draw - Asta 3, 6.12) is held too: the kit's idle clip is
					-- loaded here and read off below (probe), without ever being seen
					local config = (AnimationConfig.Kits :: any)[kit]
					local names = if config then config.Locomotion else nil
					local idName = if type(names) == "table" then names.idle else nil
					local id = if type(idName) == "string" then clipIds[idName] else nil
					if id then
						task.spawn(function()
							local animation = Instance.new("Animation")
							animation.AnimationId = id
							local ok, track = pcall(function(): AnimationTrack
								return rig.visualAnimator:LoadAnimation(animation)
							end)
							if not ok or not track then
								return
							end
							local waited = 0
							while track.Length <= 0 and waited < 10 do
								waited += task.wait(0.2)
							end
							if track.Length > 0 and rig.visual.Parent then
								probe = track
							else
								track:Destroy()
							end
						end)
					end
				end
			end
			-- The idle probe (Asta 3, 6.12: the arms popped into another pose for 1-2 frames at spawn,
			-- because the probe clip was SHOWN over everything while it was read). Now every joint is
			-- put back each probe frame to the pose drawn just before it, so the probe never shows.
			local track = probe
			if track then
				if not probeJoints then
					-- start: remember the pose on screen now, then play the clip frozen on its first pose
					local saved: { [Instance]: CFrame } = {}
					for _, d in rig.visual:GetDescendants() do
						if d:IsA("Bone") or d:IsA("Motor6D") then
							saved[d] = (d :: any).Transform
						end
					end
					probeJoints = saved
					probeFrames = 0
					track.Priority = Enum.AnimationPriority.Action4
					track:Play(0, 1, 0)
				else
					probeFrames += 1
					-- (read on the 2nd frame at the latest, as before: the pose is in by then)
					local applied = track.IsPlaying and (track.WeightCurrent > 0.99 or probeFrames >= 2)
					if applied then
						for _, bone in bones do
							if not holds[bone] then
								holds[bone] = bone.Transform
							end
						end
					end
					for joint, pose in probeJoints :: { [Instance]: CFrame } do
						if joint.Parent then
							(joint :: any).Transform = pose
						end
					end
					if applied or probeFrames >= 6 then
						track:Stop(0)
						track:Destroy()
						probe = nil
						probeJoints = nil
					end
					return -- this frame shows the restored pose: no steadying on top of it
				end
			end
			local hrp = rig.character:FindFirstChild("HumanoidRootPart")
			local speed = if hrp and hrp:IsA("BasePart")
				then (hrp.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
				else 0
			-- (only clips still PLAYING: a combo's follow-through / carry hold can leave fadingTrack
			-- set after it stopped, which switched this off until a class swap - Asta 3, 6.12)
			local function playing(track: AnimationTrack?): boolean
				return track ~= nil and track.IsPlaying and track.WeightCurrent > 0.05
			end
			local busy = playing(rig.attackTrack) or playing(rig.fadingTrack) or playing(rig.heldTrack)
			for _, track in rig.stateTracks do
				busy = busy or playing(track)
			end
			-- the kit's own loops on (Tank: rods drawn): its idle is the ready-pose, so record it standing
			local own = holdKit and idleClipPlays(rig)
			if own and speed < 0.5 and not busy then
				local record = math.min(1, dt * 5)
				for _, bone in bones do
					local current = bone.Transform
					holds[bone] = (holds[bone] or current):Lerp(current, record)
				end
			end
			local target = if speed >= cfg.MinSpeed and not busy and AnimationConfig.RunClip > 0 then 1 else 0
			weight += (target - weight) * math.min(1, dt * 6)
			local follow = math.min(1, dt * 2.5) -- the average: over about one stride
			for _, bone in bones do
				if bone.Parent then
					local current = bone.Transform
					local mean = (means[bone] or current):Lerp(current, follow)
					means[bone] = mean
					local hold = if own then holds[bone] else nil
					if weight > 0.01 then
						if hold then
							bone.Transform = current:Lerp(hold, cfg.HoldWeight * weight)
						else
							local part = string.gsub(bone.Name, "^%u%l+", "") -- "RightHand" -> "Hand"
							if table.find(cfg.Bones, part) then -- (a hand is only ever held, never damped)
								bone.Transform = current:Lerp(mean, cfg.Damp * weight)
							end
						end
					end
				end
			end
		end)
	)
end

function host(character: Model)
	if rigs[character] or not character.Parent then
		return -- hosted once per character (never a second set of mirrors)
	end
	local visual = character:FindFirstChild(ModelSwapConfig.VisualName)
	if not visual or not visual:IsA("Model") then
		if AnimationConfig.PlainAvatarClips then
			hostPlain(character) -- a visual that arrives later replaces this (watchCharacter)
		end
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
	local rig = newRig(character, visual, sourceAnimator, visualAnimator, false)
	rigs[character] = rig
	preloadClips(rig)
	table.insert(
		rig.connections,
		character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
			updateState(rig)
		end)
	)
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
		workspace:GetAttributeChangedSignal(AnimationConfig.RunClipTestAttribute):Connect(function()
			if rig.near then
				relocomote(rig)
			end
		end)
	)
	for _, attribute in AnimationConfig.LocomotionAttributes do
		-- the loops change with it (the Tank's combat stance): mirror the playing tracks again
		table.insert(
			rig.connections,
			character:GetAttributeChangedSignal(attribute):Connect(function()
				if rig.near then
					relocomote(rig) -- (only the locomotion loops; a jump or emote keeps playing)
				end
			end)
		)
	end
	table.insert(
		rig.connections,
		visual.AncestryChanged:Connect(function()
			if not visual:IsDescendantOf(character) then
				unhost(character)
			end
		end)
	)
	hookReactions(rig)
	plantFeet(rig)
	steadyArms(rig)
	startAll(rig)
	updateState(rig)
end

local function watchCharacter(character: Model)
	host(character)
	character.ChildAdded:Connect(function(child: Instance)
		if child.Name == ModelSwapConfig.VisualName then
			local rig = rigs[character]
			if rig and rig.plain then
				unhost(character) -- the hero model arrived: its rig takes over from the plain avatar
			end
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
				updateState(rig)
			else
				stopAll(rig)
				stopClips(rig)
			end
		end
		if near then
			for _, pair in rig.pairs do
				local speed = pair.source.Speed * strideFor(rig, pair.source)
				if math.abs(pair.mirror.Speed - speed) > 0.01 then
					pair.mirror:AdjustSpeed(speed)
				end
				if math.abs(pair.mirror.WeightTarget - pair.source.WeightTarget) > 0.01 then
					pair.mirror:AdjustWeight(pair.source.WeightTarget, FADE)
				end
			end
		end
	end
end

-- Will `character` play clips for this attack (rigged, in range, all three clips loaded)? StormrendFX
-- skips its grip-weld swing when true (the clips assume no extra swing).
function CharacterAnimator.playsAttack(character: Model, actionId: string): boolean
	local rig = rigs[character]
	return rig ~= nil and readyAttack(rig, actionId) ~= nil
end

-- Does `character`'s rigged visual loop its kit's own idle clip right now (Kits.<kit>.Locomotion.idle,
-- LocomotionWhen met, the clip loaded)? HeroPose then leaves the carry pose (Hold) to that clip: the
-- Hold written over the idle made every combo clip start with a 41-52 degree snap (QUINN, 12-04).
-- The plain R15 avatar never mirrors locomotion clips, so it stays false there.
function CharacterAnimator.playsLocomotion(character: Model): boolean
	local rig = rigs[character]
	return rig ~= nil and idleClipPlays(rig)
end

-- How much of `character`'s rigged visual an attack / skill / state (charge, guard) clip drives right
-- now, 0..1 (the heaviest such track's current weight, so it follows the clips' own fades). 0 = only
-- locomotion. StormrendFX blends the sword from its carry hold to the attack hold by it.
function CharacterAnimator.clipWeight(character: Model): number
	local rig = rigs[character]
	if not rig then
		return 0
	end
	-- An attack chain or a state clip holds it at 1 for its whole length (crossfades between a chain's
	-- clips must not drift toward carry: Asta 3, up to 47 deg); only the LAST clip's fade-out back to
	-- idle (fadingTrack alone) blends it down.
	local attack = rig.attackTrack
	if attack and attack.IsPlaying then
		return 1
	end
	for _, track in rig.stateTracks do
		if track.IsPlaying then
			return 1
		end
	end
	local fading = rig.fadingTrack
	if fading and fading.IsPlaying then
		return math.clamp(fading.WeightCurrent, 0, 1)
	end
	return 0
end

-- Will `character` play a state clip for `state` (Charging / Guarding) under its kit's picks?
function CharacterAnimator.playsState(character: Model, state: string): boolean
	local rig = rigs[character]
	if not rig or not rig.near then
		return false
	end
	if state == "Charging" and chargeTrack(rig) then
		return true
	end
	local clips = stateClips(character, state)
	return clips ~= nil and clipTrack(rig, clips.Enter) ~= nil and clipTrack(rig, clips.Loop) ~= nil
end

-- Hit-stop (HitFeedback): pause this owner's attack clip for `seconds`.
function CharacterAnimator.hitStop(character: Model, seconds: number)
	local rig = rigs[character]
	local track = if rig then rig.attackTrack else nil
	if not rig or not track or not track.IsPlaying then
		return
	end
	-- One freeze per swing: a spin through a pack stacked one per hit (Asta 3, v123).
	if rig.stoppedToken == rig.attackToken then
		return
	end
	rig.stoppedToken = rig.attackToken
	track:AdjustSpeed(0)
	rig.stopDebt += seconds
	local token = rig.attackToken
	task.delay(seconds, function()
		if rig.attackTrack == track and rig.attackToken == token then -- (not a later step on the same clip)
			track:AdjustSpeed(rig.attackSpeed)
		end
	end)
end

-- Studio "/dbg animlog on" (the server sets the player's DebugAnimLog attribute): for
-- AnimLogSeconds after each of the local hero's attacks, one line per frame with every track on the
-- visual's Animator (clip or Animation name, priority, current weight, time). Finds which track takes
-- the bones when a joint jumps (QUINN 4.12: Titan Slam's landing).
function animLog()
	local character = localPlayer.Character
	local rig = if character then rigs[character] else nil
	if not rig or localPlayer:GetAttribute("DebugAnimLog") ~= true then
		return
	end
	local since = os.clock() - rig.attackStartedAt
	if since > AnimationConfig.AnimLogSeconds then
		return
	end
	local parts = {}
	for _, track in rig.visualAnimator:GetPlayingAnimationTracks() do
		local animation = track.Animation
		local name = if animation then animation.Name else "?"
		local id = if animation then string.match(animation.AnimationId, "%d+$") or "local" else "?"
		table.insert(
			parts,
			`{name}#{id} {track.Priority.Name} w{string.format("%.2f", track.WeightCurrent)} t{string.format(
				"%.2f",
				track.TimePosition
			)}`
		)
	end
	print(`[AnimLog] {rig.attackActionId or "-"} +{string.format("%.3f", since)}s | {table.concat(parts, " | ")}`)
end

function CharacterAnimator.start()
	local anyOn = false
	for _, on in ModelSwapConfig.RiggedVisuals do
		anyOn = anyOn or on
	end
	if not anyOn and not AnimationConfig.PlainAvatarClips then
		return -- every kit off: nothing to host (main behaves as before)
	end
	registerClips()
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if kind == "Parried" and type(payload) == "table" then
			local target = payload.target
			local rig = if typeof(target) == "Instance" and target:IsA("Model") then rigs[target] else nil
			if rig then
				playParry(rig)
			end
			-- the one who was parried is pushed back (Warrior AAA reactions; kits with none: nothing)
			local attacker = payload.attacker
			local pushed = if typeof(attacker) == "Instance" and attacker:IsA("Model") then rigs[attacker] else nil
			if pushed then
				playReaction(pushed, "Knockback")
			end
			return
		end
		if (kind == "Hit" or kind == "Guarded") and type(payload) == "table" and not payload.lingering then
			local target = payload.target
			local struck = if typeof(target) == "Instance" and target:IsA("Model") then rigs[target] else nil
			if struck and kind == "Guarded" then
				playReaction(struck, "Blocked") -- (its "Hit", hitType "blocked", follows: not played twice)
			elseif
				struck
				and payload.hitType ~= "blocked"
				and type(payload.health) == "number"
				and payload.health > 0
			then
				playReaction(struck, "Hit")
			end
			return
		end
		if kind ~= "AttackStarted" or type(payload) ~= "table" then
			return
		end
		local attacker, actionId = payload.attacker, payload.actionId
		local rig = if typeof(attacker) == "Instance" and attacker:IsA("Model") then rigs[attacker] else nil
		if rig and type(actionId) == "string" then
			playAttack(rig, actionId)
		end
	end)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed >= SYNC_SECONDS then
			elapsed = 0
			sync()
		end
	end)
	if RunService:IsStudio() then
		RunService.Heartbeat:Connect(animLog)
	end
end

return CharacterAnimator
