--!nocheck
-- Warrior AAA phase 8: the Stormforged kit in the live game (Warrior only, client only, presentation only).
--
-- The effects are the vfx-designer kit as built and filmed in the Baseplate (VFX/Storm/Storm.luau; sprites and static
-- meshes load from the LegendsOn group uploads, StormAssets). The move recipes live in VFX/Storm/StormMoves.luau,
-- the same file the Baseplate kit films (one identity per move); this module hosts them, driven by the WAAA clips the game itself plays
-- (CharacterAnimator.onPhase hands us the track), so every layer fires on the clip's own KeyframeMarkers
-- (Windup / Swing / Hit / Pulse), and the move's sound (sfx-designer, real recordings) starts on the clip's clock.
--
-- What it never does: deal damage, send anything, change a track's speed (the game's hit-stop stays in
-- HitFeedback), or touch another class. WarriorFX calls in here only for actions WarriorFX.owns() (a Warrior on
-- the new look), and only while WarriorFXConfig.Storm is on (the rollback switch: false = the previous look).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local Cfg = require(ReplicatedStorage.Shared.Config.WarriorFXConfig)
local StormAssets = require(ReplicatedStorage.Shared.Config.StormAssets)
local StormrendConfig = require(ReplicatedStorage.Shared.Config.StormrendConfig)
local Fx = require(script.Parent.Storm.Fx)
local Storm = require(script.Parent.Storm.Storm)
local StormMoves = require(script.Parent.Storm.StormMoves)
local WarriorCamera = require(script.Parent.WarriorCamera)

local WarriorStorm = {}
local v = Vector3.new
local rng = Random.new()

-- How far away another Warrior's moves are still drawn (studs from the camera).
local DRAW_DISTANCE = 160

function WarriorStorm.enabled(): boolean
	return Cfg.Storm == true
end

-- ------------------------------------------------------------------ where things are
local function root(model: Model): BasePart?
	local r = model:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end
local function frame(model: Model): CFrame
	local r = root(model)
	if r == nil then
		return model:GetPivot()
	end
	local look = r.CFrame.LookVector
	look = v(look.X, 0, look.Z)
	look = if look.Magnitude > 1e-3 then look.Unit else v(0, 0, -1)
	return CFrame.lookAt(r.Position, r.Position + look)
end
local function ground(p: Vector3): Vector3
	return v(p.X, Fx.floorY(p), p.Z)
end
local function feet(model: Model): Vector3
	return ground(frame(model).Position)
end

-- The greatsword's blade: the biggest part of the Stormrend (KitWeapon), else of the hero's visual.
local blades = setmetatable({}, { __mode = "k" })
function WarriorStorm.blade(model: Model): BasePart?
	local b = blades[model]
	if b and b.Parent and b:IsDescendantOf(model) then
		return b
	end
	local weapons = model:FindFirstChild("KitWeapon")
	local sword = if weapons then weapons:FindFirstChild(StormrendConfig.ModelName) else nil
	local best, size = nil, 0
	for _, d in (if sword then sword:GetDescendants() else {}) do
		if d:IsA("BasePart") and d.Size.Magnitude > size then
			best, size = d, d.Size.Magnitude
		end
	end
	blades[model] = best
	return best
end
local function tip(model: Model): Vector3
	local b = WarriorStorm.blade(model)
	if b then
		-- the blade's long axis, toward the far end from the hand
		local s = b.Size
		local axis = if s.Y >= s.X and s.Y >= s.Z
			then b.CFrame.UpVector * s.Y
			elseif s.X >= s.Z then b.CFrame.RightVector * s.X
			else b.CFrame.LookVector * s.Z
		local r = root(model)
		local a, c = b.Position + axis * 0.48, b.Position - axis * 0.48
		if r and (c - r.Position).Magnitude > (a - r.Position).Magnitude then
			a = c
		end
		return a
	end
	return (frame(model) * CFrame.new(1.5, 1.5, -3)).Position
end

-- The nearest other character in front within `reach` (a cheap box query, no world walk), else 6 studs ahead.
local function target(model: Model, reach: number?): Vector3
	local cf = frame(model)
	reach = reach or 26
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model, workspace:FindFirstChild("WarriorStormFx") }
	local best, bestD = nil, reach
	for _, p in workspace:GetPartBoundsInRadius(cf.Position, reach, params) do
		if p.Name == "HumanoidRootPart" and p.Parent and p.Parent:FindFirstChildOfClass("Humanoid") then
			local d = (p.Position - cf.Position).Magnitude
			local ahead = (p.Position - cf.Position):Dot(cf.LookVector) > -1
			if ahead and d < bestD then
				best, bestD = p, d
			end
		end
	end
	if best then
		return best.Position
	end
	return (cf * CFrame.new(0, 0, -6)).Position
end

local function isLocal(model: Model): boolean
	return model == Players.LocalPlayer.Character
end

local function near(model: Model): boolean
	local camera = workspace.CurrentCamera
	local r = root(model)
	return camera ~= nil and r ~= nil and (r.Position - camera.CFrame.Position).Magnitude <= DRAW_DISTANCE
end

-- the blade's two ends: hilt (the end near the hero) and tip
local function ends(model: Model): (Vector3, Vector3)
	local b = WarriorStorm.blade(model)
	if b == nil then
		local f = frame(model)
		return (f * CFrame.new(0.8, 0.6, -1)).Position, tip(model)
	end
	local t = tip(model)
	return b.Position * 2 - t, t
end

-- The kick for a viewer who is NOT the attacker (your own hits kick from HitFeedback with the hit-stop).
local function kick(model: Model, at: Vector3, strength: number, heavy: boolean)
	if Cfg.Kicks == false or isLocal(model) then
		return
	end
	local r = root(model)
	WarriorCamera.kick(at, if r then r.Position else at, strength, heavy, 60)
end

-- ------------------------------------------------------------------ the blade's live charge (pick 3A)
local charges = setmetatable({}, { __mode = "k" })
local IDLE = StormrendConfig.Forged.CrackleIdle or 0.25 -- the blade's resting crackle level
local function chargeHandle(model: Model)
	local h = charges[model]
	if h and h.blade and h.blade.Parent and h.blade:IsDescendantOf(model) then
		return h
	end
	if h then
		h.handle:stop()
	end
	local b = WarriorStorm.blade(model)
	if b == nil then
		charges[model] = nil
		return nil
	end
	local span = StormrendConfig.Forged.CrackleSpan
	h = {
		blade = b,
		handle = Storm.crackle(b, {
			k = IDLE,
			life = 1e6,
			from = if span and b.Name == "ForgedBlade" then span[1] else nil,
			to = if span and b.Name == "ForgedBlade" then span[2] else nil,
		}),
	}
	charges[model] = h
	return h
end
local function charge(model: Model, k: number, secs: number)
	local h = chargeHandle(model)
	if h then
		h.handle:set(k)
		task.delay(secs, function()
			if charges[model] == h then
				h.handle:set(IDLE)
			end
		end)
	end
end

-- The idle crackle on every Warrior in range (and off out of range): called a few times a second.
function WarriorStorm.keepCharges(warriors: { Model })
	local want = {}
	for _, m in warriors do
		if near(m) then
			want[m] = true
			chargeHandle(m)
		end
	end
	for m, h in charges do
		if not want[m] then
			h.handle:stop()
			charges[m] = nil
		end
	end
end

-- Stormrend's old arcs stand down on a blade that carries the Storm crackle.
function WarriorStorm.ownsBlade(model: Model): boolean
	return WarriorStorm.enabled() and charges[model] ~= nil
end

-- ------------------------------------------------------------------ sound (sfx-designer, one file per move)
-- The file starts at clip frame 0 (phase7-sync-map.md), so it is started at the track's own position: a combo step
-- that plays a cut of the clip hears its own part. Three takes per file, never the same twice in a row.
local SOUND_VOLUME = 1.6
local lastTake: { [string]: number } = {}
local group: SoundGroup? = nil
local function soundGroup(): SoundGroup?
	if group == nil or group.Parent == nil then
		local g = SoundService:FindFirstChild("CombatSFX")
		group = if g and g:IsA("SoundGroup") then g else nil
	end
	return group
end

-- One silent, never-played Sound per take stays loaded in SoundService: while it lives, a new Sound with the same
-- id is loaded at once (measured: ~0.25 s without it, which skipped the early hits of the Parry and Charge Spin).
task.defer(function()
	local cache = Instance.new("Folder")
	cache.Name = "WarriorStormSoundCache"
	for name, takes in StormAssets.Sounds do
		for k, id in takes do
			local s = Instance.new("Sound")
			s.Name = name .. "_" .. k
			s.SoundId = id
			s.Volume = 0
			s.Parent = cache
		end
	end
	cache.Parent = SoundService
end)

local function playSound(name: string, at: Instance, from: number?, fadeAfter: number?): Sound?
	local takes = StormAssets.Sounds[name]
	if takes == nil or at == nil then
		return nil
	end
	local n = #takes
	local i = rng:NextInteger(1, n)
	if n > 1 and i == lastTake[name] then
		i = (i % n) + 1
	end
	lastTake[name] = i
	local s = Instance.new("Sound")
	s.Name = "Storm_" .. name
	s.SoundId = takes[i]
	s.Volume = SOUND_VOLUME * 10 ^ (rng:NextNumber(-1.5, 1.5) / 20)
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 10
	s.RollOffMaxDistance = 140
	s.SoundGroup = soundGroup()
	s.Parent = at
	local skip = math.max(from or 0, 0)
	task.spawn(function()
		-- if it still has to load (cache not ready yet), start it that far in, so its layers stay on the clip's
		-- markers instead of landing late
		local waited = 0
		while not s.IsLoaded and waited < 0.5 do
			waited += task.wait()
		end
		if skip + waited > 0.01 then
			s.TimePosition = skip + waited
		end
		s:Play()
	end)
	s.Ended:Once(function()
		s:Destroy()
	end)
	task.delay(8, function()
		if s.Parent then
			s:Destroy()
		end
	end)
	if fadeAfter then
		task.delay(fadeAfter, function()
			if s.Parent == nil then
				return
			end
			local v0 = s.Volume
			for k = 1, 8 do
				task.wait(0.03)
				s.Volume = v0 * (1 - k / 8)
			end
			s:Destroy()
		end)
	end
	return s
end

-- ------------------------------------------------------------------ the moves (StormMoves, on the game's tracks)
-- The host's helpers for StormMoves. The game's hit-stop stays in HitFeedback, so hitstop is nothing here.
local Moves = StormMoves.new({
	frame = frame,
	feet = feet,
	root = root,
	tip = tip,
	ends = ends,
	target = target,
	ground = ground,
	charge = function(model: Model, k: number, secs: number)
		charge(model, k, secs)
	end,
	kick = kick,
	hitstop = function() end,
	isLocal = isLocal,
})

-- action -> the StormMoves move (and the combo step). A fresh recipe is made for every play (onPhase), so a move's
-- own state (Skyfall's mark, the Whirlwind's centre) never leaks between plays or characters.
local MOVES: { [string]: { name: string, step: number? } } = {
	WarriorCombo1 = { name = "Combo", step = 1 },
	WarriorCombo2 = { name = "Combo", step = 2 },
	WarriorCombo3 = { name = "Combo", step = 3 },
	WarriorSpecial = { name = "Lunge" }, -- X: Piercing Lunge
	WarriorCharge = { name = "Release" }, -- C: the Charge Spin's release (the hold is chargeState)
	ClassWarriorWhirl = { name = "Whirl" }, -- V
	ClassWarriorCry = { name = "Cry" }, -- B
	ClassWarriorSkyfall = { name = "Skyfall" }, -- G
}
local function recipeFor(actionId: string)
	local m = MOVES[actionId]
	if m == nil then
		return nil
	end
	if m.name == "Combo" then
		local action = Actions.get(actionId)
		return Moves.make("Combo", m.step, action == nil or action.ComboNext == nil)
	end
	return Moves.make(m.name)
end

-- the move's sound file (phase 7 sync map); the combo's first two cuts fade out where the next cut would start
local SOUNDS: { [string]: string } = {
	WarriorCombo1 = "warrior-z-combo",
	WarriorCombo2 = "warrior-z-combo",
	WarriorCombo3 = "warrior-z-combo",
	WarriorSpecial = "warrior-x-lunge",
	WarriorCharge = "warrior-c-release",
	ClassWarriorWhirl = "warrior-v-whirlwind",
	ClassWarriorCry = "warrior-b-battlecry",
	ClassWarriorSkyfall = "warrior-g-skyfall",
}

function WarriorStorm.handles(actionId: string): boolean
	return MOVES[actionId] ~= nil
end

-- ------------------------------------------------------------------ the clock: the track's markers
-- One play per character at a time. Marker connections are made once per track and dispatch to the play that is
-- current, counting each marker's firings from that play's start.
local plays = setmetatable({}, { __mode = "k" }) -- character -> { actionId, track, recipe, counts, sound }
local hooked = setmetatable({}, { __mode = "k" }) -- track -> true

-- Studio check: workspace attribute "StormDebug" = true prints every phase and marker this module sees.
local function debug(text: string)
	if workspace:GetAttribute("StormDebug") == true then
		print("[Storm] " .. text)
	end
end

local function fire(character: Model, track: AnimationTrack, marker: string)
	local play = plays[character]
	debug(
		`marker {marker} at {string.format("%.3f", track.TimePosition)} ({if play then play.actionId else "no play"})`
	)
	if play == nil or play.track ~= track then
		return
	end
	local list = play.recipe and play.recipe[marker]
	if list == nil then
		return
	end
	local n = (play.counts[marker] or 0) + 1
	play.counts[marker] = n
	local fn = list[n]
	if fn and near(character) then
		task.spawn(fn, character)
	end
end

local function hook(character: Model, track: AnimationTrack)
	if hooked[track] then
		return
	end
	hooked[track] = true
	for _, marker in { "Windup", "Swing", "Hit", "Pulse" } do
		track:GetMarkerReachedSignal(marker):Connect(function()
			fire(character, track, marker)
		end)
	end
end

-- CharacterAnimator.onPhase, for an action WarriorFX owns: phase 1 (the clip starts) arms the markers and starts
-- the sound; phase 0 (stopped early) ends the play.
function WarriorStorm.onPhase(character: Model, actionId: string, phase: number, track: AnimationTrack?)
	debug(`phase {phase} {actionId} at {if track then string.format("%.3f", track.TimePosition) else "-"}`)
	if phase == 0 then
		plays[character] = nil
		return
	end
	if phase ~= 1 or track == nil or MOVES[actionId] == nil then
		return
	end
	hook(character, track)
	local old = plays[character]
	if old and old.sound and old.sound.Parent and old.actionId ~= actionId then
		old.sound.Volume *= 0.5 -- (the next combo cut brings its own part of the same file)
	end
	plays[character] = { actionId = actionId, track = track, recipe = recipeFor(actionId), counts = {} }
	local r = root(character)
	local name = SOUNDS[actionId]
	if r and name and near(character) then
		local action = Actions.get(actionId)
		local fadeAfter = if action and action.ComboNext then 0.75 else nil
		plays[character].sound = playSound(name, r, track.TimePosition, fadeAfter)
	end
end

-- The held charge of the Charge Spin (the "Charging" state): helix arcs crawl up the blade, sparks drawn in, the
-- blade at full charge, the charge loop (StormMoves M.charge; it stops on release).
local held = setmetatable({}, { __mode = "k" })
function WarriorStorm.chargeState(character: Model, charging: boolean)
	local h = held[character]
	if not charging then
		if h then
			held[character] = nil
			h.alive = false
			if h.stop then
				h.stop()
			end
			if h.sound and h.sound.Parent then
				local s = h.sound
				task.spawn(function()
					local v0 = s.Volume
					for k = 1, 5 do
						task.wait(0.02)
						s.Volume = v0 * (1 - k / 5)
					end
					s:Destroy()
				end)
			end
		end
		return
	end
	if h or not near(character) then
		return
	end
	local r = root(character)
	if r == nil then
		return
	end
	h = { alive = true }
	held[character] = h
	h.stop = Moves.charge(character)
	h.sound = playSound("warrior-c-charge", r)
end

-- F: Parry (CombatEvent "Parried", as the parry clip starts; its Hit marker sits at 0.117 s)
function WarriorStorm.parry(character: Model)
	if not near(character) then
		return
	end
	local recipe = Moves.make("Parry")
	for _, fn in recipe.Start do
		task.spawn(fn, character)
	end
	local r = root(character)
	if r then
		playSound("warrior-f-parry", r)
	end
	task.delay(0.117, function()
		if character.Parent then
			for _, fn in recipe.Hit do
				fn(character)
			end
		end
	end)
end

-- Guard (the Guarding state): the blade's crackle rises and holds while he guards, a small rune under him and
-- the guard sound as it goes up. Off = the crackle falls back to its idle level.
local guarding = setmetatable({}, { __mode = "k" })
function WarriorStorm.guardState(character: Model, on: boolean)
	if not on then
		if guarding[character] then
			guarding[character] = nil
			local h = charges[character]
			if h then
				h.handle:set(IDLE)
			end
		end
		return
	end
	if guarding[character] or not near(character) then
		return
	end
	guarding[character] = true
	local h = chargeHandle(character)
	if h then
		h.handle:set(0.6)
	end
	Storm.rune(feet(character), 1.3, { life = 0.45 })
	local r = root(character)
	if r then
		playSound("warrior-guard", r)
	end
end

-- A hit taken on the guard (GuardService): the block sound, a small ray star and chips where it struck,
-- a light kick toward the hitter. Nothing about the block itself changes.
function WarriorStorm.guarded(defender: Model, at: Vector3, toward: Vector3)
	if not near(defender) then
		return
	end
	charge(defender, 1, 0.2)
	Storm.impact(at, 0.45, { big = false })
	local flat = Vector3.new(toward.X, 0, toward.Z)
	Storm.chips(at, 3, 0.6, if flat.Magnitude > 1e-3 then -flat.Unit else nil)
	local r = root(defender)
	if r then
		playSound("warrior-block", r)
	end
	kick(defender, at, false)
end

-- Body sounds (sfx-designer): guard raise, a blocked hit, dodge, land. Played at the hero.
function WarriorStorm.bodySound(character: Model, name: string)
	local r = root(character)
	if r and near(character) then
		playSound(name, r)
	end
end

local prepared = false
function WarriorStorm.start()
	if prepared or not WarriorStorm.enabled() then
		return
	end
	prepared = true
	task.spawn(Storm.prepare)
end

return WarriorStorm
