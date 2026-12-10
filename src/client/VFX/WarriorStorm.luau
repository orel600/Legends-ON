--!nocheck
-- Warrior AAA phase 8: the Stormforged kit in the live game (Warrior only, client only, presentation only).
--
-- The effects are the vfx-designer kit as built and approved in the Baseplate (VFX/Storm/Storm.luau, ported 1:1:
-- sprites and static meshes now load from the LegendsOn group uploads, StormAssets). This module is the game's
-- version of the kit's KitWarrior.luau: the same move recipes, driven by the WAAA clips the game itself plays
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

-- the swing plane for a crescent: the hero's chest, rolled by `roll` degrees (0 = flat, 90 = vertical)
local function plane(model: Model, roll: number, ahead: number?)
	return frame(model) * CFrame.new(0, 0.6, -(ahead or 0.4)) * CFrame.Angles(0, 0, math.rad(roll))
end

-- The kick for a viewer who is NOT the attacker (your own hits kick from HitFeedback with the hit-stop).
local function kick(model: Model, at: Vector3, heavy: boolean)
	if Cfg.Kicks == false or isLocal(model) then
		return
	end
	local r = root(model)
	WarriorCamera.kick(at, if r then r.Position else at, if heavy then 1 else 0.35, heavy, 60)
end

-- ------------------------------------------------------------------ the blade's live charge (pick 3A)
local charges = setmetatable({}, { __mode = "k" })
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
	h = { blade = b, handle = Storm.crackle(b, { k = 0.25, life = 1e6 }) }
	charges[model] = h
	return h
end
local function charge(model: Model, k: number, secs: number)
	local h = chargeHandle(model)
	if h then
		h.handle:set(k)
		task.delay(secs, function()
			if charges[model] == h then
				h.handle:set(0.25)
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
		if skip > 0.01 then
			local waited = 0
			while not s.IsLoaded and waited < 0.5 do
				waited += task.wait()
			end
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

-- ------------------------------------------------------------------ the moves (KitWarrior, on the game's tracks)
-- Each recipe: marker name -> list of functions, the n-th firing of that marker in this play calls the n-th.
type Recipe = { [string]: { (model: Model) -> () } }

local function comboRecipe(n: number): Recipe
	local fin = n == 3
	local roll = ({ 35, -35, 90 })[n]
	local dir = ({ 1, -1, 1 })[n]
	local scale = if fin then 1.4 else 1
	return {
		Windup = {
			function(model)
				charge(model, 1, 0.25)
			end,
		},
		Swing = {
			function(model)
				Storm.crescent(
					plane(model, roll, if roll >= 60 then 2.2 else nil),
					4.2 * scale,
					{ dir = dir, life = 0.24 * scale, spin = 60, roll = roll }
				)
			end,
		},
		Hit = {
			function(model)
				local at = target(model, 12)
				Storm.impact(at, if fin then 1.5 else 1, { big = fin })
				Storm.rune(ground(at), if fin then 3 else 1.6, { big = false, life = if fin then 1.1 else 0.75 })
				if fin then
					Storm.ground(ground(at), 1.4, { dust = 8 })
					Storm.chips(ground(at), 9, 1, frame(model).LookVector)
				end
				kick(model, at, fin)
			end,
		},
	}
end

local RECIPES: { [string]: Recipe } = {
	WarriorCombo1 = comboRecipe(1),
	WarriorCombo2 = comboRecipe(2),
	WarriorCombo3 = comboRecipe(3),
	-- X: Piercing Lunge
	WarriorSpecial = {
		Windup = {
			function(model)
				charge(model, 1, 0.3)
				Storm.gather(function()
					return CFrame.new(tip(model))
				end, 0.22, 6, 3)
				Storm.rune(feet(model), 1.4, { life = 0.6, spin = 90, layer = "L1" })
			end,
		},
		Swing = {
			function(model)
				local cf = frame(model)
				local from = tip(model)
				local to = from + cf.LookVector * 11
				Storm.streak(from, to, { width = 0.7, life = 0.26, bright = 4 })
				for i = 1, 3 do
					local off = cf.RightVector * rng:NextNumber(-0.6, 0.6) + cf.UpVector * rng:NextNumber(-0.5, 0.5)
					Storm.streak(
						from + off,
						to + off * 1.4,
						{ width = 0.14, color = Storm.BLUE, life = 0.16 + i * 0.03 }
					)
				end
			end,
		},
		Hit = {
			function(model)
				local at = target(model, 14)
				Storm.impact(at, 1.5, { big = true })
				Storm.rune(ground(at), 2.6, {})
				Storm.chips(ground(at), 5, 0.8, frame(model).LookVector)
				Storm.ground(ground(at), 0.8, { dust = 4, life = 1.4 })
				kick(model, at, true)
			end,
		},
	},
	-- C: Charge Spin, the release (the held charge: WarriorStorm.chargeState)
	WarriorCharge = {
		Hit = {
			function(model)
				local at = feet(model) + v(0, 1.4, 0)
				local cf = CFrame.new(at) * CFrame.Angles(0, frame(model):ToEulerAnglesYXZ(), 0)
				Storm.crescent(cf, 5, { dir = 1, life = 0.3, spin = 200 })
				task.delay(0.04, function()
					Storm.crescent(cf * CFrame.Angles(0, math.pi, 0), 5.3, { dir = 1, life = 0.3, spin = 200 })
				end)
				Storm.impact(at, 1.4, { big = true })
				Storm.ground(feet(model), 1.6, { dust = 8, life = 1.6 })
				Storm.chips(feet(model), 8, 1)
				kick(model, at, true)
			end,
		},
	},
	-- V: Whirlwind = the blade field (pick 6A)
	ClassWarriorWhirl = {
		Windup = {
			function(model)
				charge(model, 1, 1.2)
				Storm.rune(feet(model), 7, { big = true, life = 1.8, spin = 25, layer = "L1" })
			end,
		},
		Swing = {
			function(model)
				Storm.crescent(CFrame.new(feet(model) + v(0, 1.4, 0)), 5.5, { dir = 1, life = 0.3, spin = 220 })
			end,
			function(model)
				local cf = CFrame.new(feet(model) + v(0, 1.2, 0)) * CFrame.Angles(0, math.pi, 0)
				Storm.crescent(cf, 6.2, { dir = 1, life = 0.3, spin = 220 })
			end,
		},
		Hit = {
			function(model)
				Storm.field(feet(model), 3, 6.5, 12, 0.12, 0.42, 3.6)
				kick(model, feet(model), false)
			end,
		},
		Pulse = {
			function(model)
				local centre = feet(model)
				Storm.field(centre, 6, 9.5, 16, 0.12, 0.2, 4.4)
				Storm.impact(centre + v(0, 1.2, 0), 1.6, { big = true })
				Storm.ground(centre, 2, { dust = 10, life = 1.8 })
				kick(model, centre, true)
				task.delay(0.5, function()
					Storm.cool(centre, 6, 1.2)
				end)
			end,
		},
	},
	-- B: Battle Cry
	ClassWarriorCry = {
		Windup = {
			function(model)
				local r = root(model)
				if r == nil then
					return
				end
				Storm.bodyForks(r, 0.25, 5.5)
				Storm.rune(feet(model), 1.6, { life = 0.4, spin = 120, layer = "L1" })
				Storm.gather(function()
					return r.CFrame
				end, 0.17, 6)
			end,
		},
		Hit = {
			function(model)
				local r = root(model)
				if r == nil then
					return
				end
				local at = feet(model)
				Storm.rune(at, 5, { big = true, life = 1.6, spin = -30, layer = "L1" })
				Storm.risingRings(at, 2, 2)
				Storm.impact(r.Position + v(0, 1, 0), 0.9, { big = false })
				Storm.bodyForks(r, 1.5, 5.5)
				charge(model, 0.8, 1.5)
				Storm.cool(at, 3, 1.4)
				kick(model, at, true)
			end,
		},
	},
	-- G: Skyfall Blade = the sky-fall (pick 6A)
	ClassWarriorSkyfall = {
		Windup = {
			function(model)
				local at = ground(target(model, 26))
				model:SetAttribute("StormSkyfallAt", at)
				charge(model, 1, 0.8)
				Storm.pillar(at, 60, 0.7)
				Storm.rune(at, 1.6, { life = 0.7, layer = "L1" })
				if isLocal(model) then -- the dark beat before the biggest hit: the caster's own screen only
					task.delay(0.12, function()
						Storm.dim(0.18, 0.75, 2.2)
					end)
				end
				task.delay(0.17, function()
					Storm.skyRing(at + v(0, 26, 0), 6, 0.9)
				end)
				-- the falling sword lands on the Hit marker (0.60 s; this marker is at 0.025 s)
				task.delay(0.22, function()
					Storm.lightSword(at + v(0, 25, 0), at, 0.35, 4)
				end)
			end,
		},
		Hit = {
			function(model)
				local saved = model:GetAttribute("StormSkyfallAt")
				local at = if typeof(saved) == "Vector3" then saved else ground(target(model, 26))
				model:SetAttribute("StormSkyfallAt", nil)
				Storm.impact(at + v(0, 1.5, 0), 2.4, { big = true })
				Storm.rune(at, 7.5, { big = true, life = 2, spin = 20, layer = "L1" })
				Storm.ground(at, 3, { dust = 14, life = 2.6 })
				Storm.chips(at, 16, 1.4)
				Storm.shatter(at, 3)
				kick(model, at, true)
				task.delay(0.4, function()
					Storm.cool(at, 5, 1.8)
				end)
			end,
		},
	},
}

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
	return RECIPES[actionId] ~= nil
end

-- ------------------------------------------------------------------ the clock: the track's markers
-- One play per character at a time. Marker connections are made once per track and dispatch to the play that is
-- current, counting each marker's firings from that play's start.
local plays = setmetatable({}, { __mode = "k" }) -- character -> { actionId, track, counts, sound }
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
	local recipe = RECIPES[play.actionId]
	local list = recipe and recipe[marker]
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
	if phase ~= 1 or track == nil or RECIPES[actionId] == nil then
		return
	end
	hook(character, track)
	local old = plays[character]
	if old and old.sound and old.sound.Parent and old.actionId ~= actionId then
		old.sound.Volume *= 0.5 -- (the next combo cut brings its own part of the same file)
	end
	plays[character] = { actionId = actionId, track = track, counts = {} }
	local r = root(character)
	local name = SOUNDS[actionId]
	if r and name and near(character) then
		local action = Actions.get(actionId)
		local fadeAfter = if action and action.ComboNext then 0.75 else nil
		plays[character].sound = playSound(name, r, track.TimePosition, fadeAfter)
	end
end

-- The held charge of the Charge Spin (the "Charging" state): rune, gather, the blade at full charge, the charge loop.
local held = setmetatable({}, { __mode = "k" })
function WarriorStorm.chargeState(character: Model, charging: boolean)
	local h = held[character]
	if not charging then
		if h then
			held[character] = nil
			h.alive = false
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
	local hold = 0.8
	charge(character, 1, 3)
	Storm.rune(feet(character), 2.4, { life = hold + 0.6, spin = 60, layer = "L1" })
	Storm.gather(function()
		return CFrame.new(tip(character))
	end, hold, 6)
	h.sound = playSound("warrior-c-charge", r)
end

-- F: Parry (CombatEvent "Parried", as the parry clip starts; its Hit marker sits at 0.117 s)
function WarriorStorm.parry(character: Model)
	if not near(character) then
		return
	end
	charge(character, 1, 0.35)
	Storm.gather(function()
		return CFrame.new(tip(character))
	end, 0.12, 3)
	local r = root(character)
	if r then
		playSound("warrior-f-parry", r)
	end
	task.delay(0.117, function()
		local p = tip(character)
		local b = WarriorStorm.blade(character)
		if b then
			Storm.crescent(
				CFrame.lookAt(b.Position, b.Position + frame(character).LookVector) * CFrame.Angles(0, 0, math.rad(90)),
				1.8,
				{ dir = 1, life = 0.16, spin = 60, bright = 1.6 }
			)
		end
		Storm.impact(p, 0.6, { big = false })
		Storm.rune(feet(character), 1.5, {})
		kick(character, p, false)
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
				h.handle:set(0.25)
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
