--!strict
-- Hit-stop on the TARGET too (Nir 5.12, "hit feel" pass): when YOUR hit lands, the monster you hit
-- freezes for the same few frames as your swing, then carries on. Top action RPGs freeze both sides;
-- before this only the hero's swing paused, so the monster kept moving through the impact and the hit
-- read lighter than it was. Client only, cosmetic, only on YOUR screen; the server never pauses.
--   * Clip-animated models (bosses, keepers, rigged monsters): their playing Animator tracks pause.
--   * Code-animated creatures (WildCreatureAnimator, ZoneMonsterAnimator): they ask isFrozen() each
--     frame and hold their pose (their clocks shift, so a flinch starts AFTER the freeze, not inside it).
-- Numbers: CameraConfig.HitStop (TargetFreeze, TargetTrackSpeed).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)

local Cfg = CameraConfig.HitStop

local HitStopTargets = {}

local frozenUntil: { [Model]: number } = {}

local function playingTracks(model: Model): { AnimationTrack }
	local list = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Animator") then
			for _, track in d:GetPlayingAnimationTracks() do
				table.insert(list, track)
			end
		end
	end
	return list
end

-- Freeze `model` for `seconds` (a second freeze inside the first only extends it to the later end).
function HitStopTargets.freeze(model: Model, seconds: number)
	if not Cfg.Enabled or not Cfg.TargetFreeze or seconds <= 0 or model.Parent == nil then
		return
	end
	local now = os.clock()
	local wasFrozen = (frozenUntil[model] or 0) > now
	frozenUntil[model] = math.max(frozenUntil[model] or 0, now + seconds)
	if wasFrozen then
		return -- its tracks are already held; the restore below runs at the first end, which is fine
	end
	local saved: { [AnimationTrack]: number } = {}
	for _, track in playingTracks(model) do
		-- a track another effect already slowed (a class FX hit-stop) is left to that effect
		if track.Speed > 0.2 then
			saved[track] = track.Speed
			track:AdjustSpeed(Cfg.TargetTrackSpeed)
		end
	end
	task.delay(seconds, function()
		for track, speed in saved do
			if track.IsPlaying and math.abs(track.Speed - Cfg.TargetTrackSpeed) < 1e-3 then
				track:AdjustSpeed(speed)
			end
		end
		if (frozenUntil[model] or 0) <= os.clock() then
			frozenUntil[model] = nil
		end
	end)
end

-- For code animators: is this model held this frame?
function HitStopTargets.isFrozen(model: Model): boolean
	local untilTime = frozenUntil[model]
	if untilTime == nil then
		return false
	end
	if untilTime <= os.clock() then
		frozenUntil[model] = nil
		return false
	end
	return true
end

return HitStopTargets
