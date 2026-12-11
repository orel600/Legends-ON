--!nocheck
-- Fire Mage (Orel 12-11): the Inferno kit in the live game (Mage only, client only, presentation only).
--
-- The effects are the vfx-designer kit as built and filmed in the Fire Mage Baseplate (VFX/Inferno/Inferno.luau;
-- sprites load from the LegendsOn group uploads, InfernoAssets; the solids are baked flipbooks). The move recipes
-- live in VFX/Inferno/InfernoMoves.luau, the same file the Baseplate kit films; this module hosts them on the FM_*
-- clips the game itself plays (CharacterAnimator.onPhase hands us the track), so every layer fires on the clip's own
-- KeyframeMarkers, which sit on the server's times (MageKitConfig.Fire, docs/concept/fire-mage-kit.md). The camera
-- (directional kicks, the Solar and Meteor cut-ins) is cutscene-designer's InfernoCine, on the caster's own screen.
--
-- What it never does: deal damage, send anything, change a track's speed, or touch another class. The old Mage
-- looks (MageFX, MageSpellFX, ClassSkillFX, CombatVFX, CombatFeedback's projectile and disc) stand down for every
-- action MageInferno.owns(). Rollback: MageKitConfig.Choices.Kit = "Classic" (the old kit and its looks return).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local InfernoAssets = require(ReplicatedStorage.Shared.Config.InfernoAssets)
local Net = require(ReplicatedStorage.Shared.Net)
local Fx = require(script.Parent.Inferno.Fx)
local Inferno = require(script.Parent.Inferno.Inferno)
local InfernoCine = require(script.Parent.Inferno.InfernoCine)
local InfernoMoves = require(script.Parent.Inferno.InfernoMoves)

local MageInferno = {}
local v = Vector3.new

-- How far away another Mage's spells are still drawn (studs from the camera).
local DRAW_DISTANCE = 160

-- action -> the InfernoMoves move (and the combo step); the charge clip's hold for the held casts
local MOVES: { [string]: { name: string, step: number? } } = {
	MageFireBolt1 = { name = "Combo", step = 1 },
	MageFireBolt2 = { name = "Combo", step = 2 },
	MageFireBolt3 = { name = "Combo", step = 3 },
	MageEruption = { name = "Eruption" },
	MageTsunami = { name = "Tsunami" },
	MageSolar = { name = "Solar" },
	MageStep = { name = "Step" },
	ClassMageVortex = { name = "Vortex" },
	ClassMageBarrier = { name = "Barrier" },
	ClassMageMeteors = { name = "Meteors" },
}
local CHARGES: { [string]: { name: string, hold: number } } = {
	MageEruption = { name = "Eruption", hold = 1.2 }, -- Charge.Max
	MageSolar = { name = "Solar", hold = 1.6 }, -- HoldSeconds
}
local MARKERS = { "Windup", "Release", "Swing", "Hit", "Impact", "Charge", "Pulse" }

-- On while the Fire kit is the built Mage kit (Kits/Mage: Choices.Kit ~= "Classic").
function MageInferno.enabled(): boolean
	return Actions.get("MageFireBolt1") ~= nil
end

-- True for the Fire Mage's actions: the old Mage looks stand down for them.
function MageInferno.owns(_attacker: Instance?, actionId: unknown): boolean
	return type(actionId) == "string" and MOVES[actionId] ~= nil and MageInferno.enabled()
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
-- the Crystal Staff's floating crystal (CrystalStaffBuilder's VFX_CrystalCore hook), else above the right hand
local function crystal(model: Model): Vector3
	local hook = model:FindFirstChild("VFX_CrystalCore", true)
	if hook then
		if hook:IsA("Attachment") then
			return hook.WorldPosition
		elseif hook:IsA("BasePart") then
			return hook.Position
		end
	end
	return (frame(model) * CFrame.new(1.2, 2.5, -1.5)).Position
end

local function isLocal(model: Model): boolean
	return model == Players.LocalPlayer.Character
end
local function near(model: Model): boolean
	local camera = workspace.CurrentCamera
	local r = root(model)
	return camera ~= nil and r ~= nil and (r.Position - camera.CFrame.Position).Magnitude <= DRAW_DISTANCE
end

-- ------------------------------------------------------------------ the aim, as the server picks it
-- AttackStarted gives the cast's aim and lock target; AreaMarker the server's landing point. A recipe that asks
-- before the marker arrives gets the server's own pick (AttackService.resolveArea): the nearest combatant within
-- Range in front (within 60 degrees of the aim), else MissRange, else Range, along the aim.
local casts = setmetatable({}, { __mode = "k" }) -- character -> { actionId, aim, target, at, point }

local function aim(model: Model, reach: number): Vector3
	local c = casts[model]
	if c and c.point and os.clock() - c.at < 6 then
		return c.point
	end
	local r = root(model)
	if r == nil then
		return feet(model)
	end
	local dir = if c and c.aim then c.aim else frame(model).LookVector
	local flat = v(dir.X, 0, dir.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else frame(model).LookVector
	if c and c.target and c.target.Parent then
		return ground(c.target:GetPivot().Position)
	end
	local action = if c then Actions.get(c.actionId) else nil
	local area = action and action.AreaPulses
	local range = if area then area.Range else reach
	local best, bestD = nil, range
	for _, m in CollectionService:GetTagged(CombatConfig.Tag) do
		if m ~= model and m:IsA("Model") and not Players:GetPlayerFromCharacter(m) then
			local off = m:GetPivot().Position - r.Position
			local f = v(off.X, 0, off.Z)
			local d = f.Magnitude
			local cone = if area then 0.5 else 0.9 -- a bolt flies straight: only what is near its line
			if d <= bestD and (d < 0.5 or f.Unit:Dot(flat) >= cone) then
				best, bestD = m, d
			end
		end
	end
	if best then
		return ground(best:GetPivot().Position)
	end
	local miss = if area and area.MissRange then area.MissRange else range
	return ground(r.Position + flat * miss)
end

-- ------------------------------------------------------------------ the camera
local function kick(model: Model, at: Vector3, strength: number, heavy: boolean)
	if isLocal(model) then
		InfernoCine.kick(at, strength, heavy)
	end
end
local function cine(model: Model, name: string, point: Vector3)
	if not isLocal(model) then
		return
	end
	if name == "Solar" then
		-- the release flash plays on the game camera, the cut-in comes in on its tail
		task.delay(0.12, function()
			if model.Parent then
				InfernoCine.solar(model, point, crystal(model))
			end
		end)
	elseif name == "Meteors" then
		task.spawn(InfernoCine.meteors, model, point)
	end
end
-- the Tsunami's camera rides the wave's own timing (InfernoMoves passes the travel time and the path length)
local function cineTsunami(model: Model, point: Vector3, travel: number, len: number)
	if isLocal(model) then
		task.spawn(InfernoCine.tsunami, model, point, travel, len)
	end
end

-- screen-wide post (grade, dim, impact frames) follows only your own casts: another Mage's Solar never darkens you
local localPostUntil = 0
Inferno.allowPost = function(): boolean
	return os.clock() < localPostUntil
end

-- ------------------------------------------------------------------ the sound
-- sfx-designer cues (InfernoAssets.Sounds), placed by the recipes on the beat each one voices. Your own casts play
-- flat (2D) at one level; another Mage's are 3D at the spot. Every play varies pitch and level a little (a repeat
-- that matches the last reads as a machine). Loops (the held charges, the Barrier) return a handle to stop.
local SOUND_VOLUME = 0.9
local SOUND_RANGE = 90
local function sound(name: string, at: Vector3?, model: Model, opts)
	local ids = InfernoAssets.Sounds[name]
	if ids == nil or #ids == 0 then
		return nil
	end
	opts = opts or {}
	local own = isLocal(model)
	local holder: Instance = SoundService
	if not own then
		local r = root(model)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
		p.Size = v(0.2, 0.2, 0.2)
		p.CFrame = CFrame.new(at or (if r then r.Position else model:GetPivot().Position))
		p.Name = "FireMageSound"
		p.Parent = workspace
		holder = p
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = ids[math.random(1, #ids)]
	s.Volume = SOUND_VOLUME * (opts.volume or 1) * (10 ^ ((math.random() * 2 - 1) * 0.75 / 20))
	s.PlaybackSpeed = (opts.speed or 1) * (1 + (math.random() * 2 - 1) * 0.03)
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMaxDistance = SOUND_RANGE
	s.Looped = opts.loop == true
	if opts.from then
		s.TimePosition = opts.from
	end
	local group = SoundService:FindFirstChild("CombatSFX")
	if group and group:IsA("SoundGroup") then
		s.SoundGroup = group
	end
	s.Parent = holder
	s:Play()
	local h = {}
	local done = false
	local function finish()
		if done then
			return
		end
		done = true
		if holder ~= SoundService then
			holder:Destroy()
		else
			s:Destroy()
		end
	end
	function h:stop(fade: number?)
		if done then
			return
		end
		local t0, v0, f = os.clock(), s.Volume, fade or 0.1
		local conn
		conn = RunService.Heartbeat:Connect(function()
			local x = (os.clock() - t0) / f
			if x >= 1 then
				conn:Disconnect()
				finish()
			else
				s.Volume = v0 * (1 - x)
			end
		end)
	end
	if not s.Looped then
		s.Ended:Once(finish)
		task.delay(8, finish)
	else
		task.delay(12, function()
			h:stop(0.3) -- a loop nobody stopped (the cast was cancelled away from its handle)
		end)
	end
	return h
end

local Moves = InfernoMoves.new({
	sound = sound,
	frame = frame,
	feet = feet,
	crystal = crystal,
	aim = aim,
	kick = kick,
	-- a slow pull of the caster's own camera (Tsunami): InfernoCine.drift, never someone else's view
	drift = function(model: Model, push: Vector3, pitch: number, fov: number, rise: number, hold: number, fall: number)
		if isLocal(model) then
			InfernoCine.drift(push, pitch, fov, rise, hold, fall)
		end
	end,
	cine = cine,
	cineTsunami = cineTsunami,
	hitstop = function() end, -- the game's hit-stop stays in HitFeedback
	isLocal = isLocal,
	dash = function() end, -- the server moves the character (MageStep's Dash)
})

local function recipeFor(actionId: string)
	local m = MOVES[actionId]
	if m == nil then
		return nil
	end
	return Moves.make(m.name, m.step)
end

-- ------------------------------------------------------------------ the clock: the track's markers
-- One play per character at a time. Marker connections are made once per track and dispatch to the play that is
-- current, counting each marker's firings from that play's start.
local plays = setmetatable({}, { __mode = "k" }) -- character -> { actionId, track, recipe, counts }
local hooked = setmetatable({}, { __mode = "k" }) -- track -> true

-- Studio check: workspace attribute "InfernoDebug" = true prints every phase and marker this module sees.
local function debug(text: string)
	if workspace:GetAttribute("InfernoDebug") == true then
		print("[Inferno] " .. text)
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
	for _, marker in MARKERS do
		track:GetMarkerReachedSignal(marker):Connect(function()
			fire(character, track, marker)
		end)
	end
end

-- CharacterAnimator.onPhase: phase 1 (the clip starts) arms the markers; phase 0 (stopped early) ends the play.
local function onPhase(character: Model, actionId: string, phase: number, track: AnimationTrack?)
	if phase == 0 then
		plays[character] = nil
		return
	end
	if phase ~= 1 or track == nil or not MageInferno.owns(character, actionId) then
		return
	end
	debug(`phase {phase} {actionId} at {string.format("%.3f", track.TimePosition)}`)
	hook(character, track)
	plays[character] = { actionId = actionId, track = track, recipe = recipeFor(actionId), counts = {} }
	if isLocal(character) then
		localPostUntil = os.clock() + track.Length + 4
	end
end

-- ------------------------------------------------------------------ the held casts (Eruption, Solar)
-- While a Mage is "Charging" one of the held casts, the charge handle (cracks creeping, the sun growing) is fed the
-- hold's progress each frame; leaving the state stops it (released into Windup / Active, or cancelled).
local held = setmetatable({}, { __mode = "k" }) -- character -> { h, t0, hold }

local function stopHeld(character: Model, released: boolean)
	local c = held[character]
	if c then
		held[character] = nil
		-- a tap (the G tap that becomes the Tsunami) can reach the client as Charging -> Windup in one frame: it is a
		-- release only if the hold lasted the server's MinSeconds, else the charge just goes out (no sun burst)
		if released and c.min and os.clock() - c.t0 < c.min then
			released = false
		end
		if c.h then
			c.h:set(if released then 1 else c.k or 0)
			c.h:stop(released)
		end
	end
end

local function onState(character: Model)
	local state = character:GetAttribute(CombatConfig.ActionStateAttribute)
	local actionId = character:GetAttribute(CombatConfig.ChargeActionAttribute)
	if state == "Charging" and type(actionId) == "string" and CHARGES[actionId] and MageInferno.enabled() then
		if held[character] or not near(character) then
			return
		end
		local def = CHARGES[actionId]
		if isLocal(character) then
			localPostUntil = os.clock() + def.hold + 6
		end
		local action = Actions.get(actionId) :: any
		local min = if action and type(action.Charge) == "table" then action.Charge.MinSeconds else 0.3
		held[character] = { h = Moves.charge(def.name, character), t0 = os.clock(), hold = def.hold, k = 0, min = min }
		return
	end
	stopHeld(character, state == "Windup" or state == "Active")
end

local watched = setmetatable({}, { __mode = "k" })
local function watch(character: Model)
	if watched[character] then
		return
	end
	watched[character] = true
	character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
		onState(character)
	end)
	character.Destroying:Connect(function()
		stopHeld(character, false)
	end)
end

local function onCombatEvent(kind: any, payload: any)
	if type(payload) ~= "table" then
		return
	end
	if kind == "AttackStarted" then
		local m = payload.attacker
		if typeof(m) == "Instance" and m:IsA("Model") and MageInferno.owns(m, payload.actionId) then
			casts[m] = {
				actionId = payload.actionId,
				aim = if typeof(payload.aim) == "Vector3" then payload.aim else nil,
				target = if typeof(payload.target) == "Instance" and payload.target:IsA("Model")
					then payload.target
					else nil,
				at = os.clock(),
			}
		end
	elseif kind == "AreaMarker" then
		local m = payload.attacker
		local c = if typeof(m) == "Instance" then casts[m] else nil
		if c and c.actionId == payload.actionId and typeof(payload.position) == "Vector3" then
			c.point = ground(payload.position)
			c.at = os.clock()
		end
	end
end

local started = false
function MageInferno.start()
	if started or not MageInferno.enabled() then
		return
	end
	started = true
	task.spawn(Inferno.prepare)
	local CharacterAnimator = require(script.Parent.Parent.CharacterAnimator)
	CharacterAnimator.onPhase(onPhase)
	Net.getEvent("CombatEvent").OnClientEvent:Connect(onCombatEvent)
	local function onPlayer(player: Player)
		if player.Character then
			watch(player.Character)
		end
		player.CharacterAdded:Connect(watch)
	end
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerAdded:Connect(onPlayer)
	RunService.RenderStepped:Connect(function()
		for _, c in held do
			if c.h then
				c.k = math.clamp((os.clock() - c.t0) / c.hold, 0, 1)
				c.h:set(c.k)
			end
		end
	end)
end

return MageInferno
