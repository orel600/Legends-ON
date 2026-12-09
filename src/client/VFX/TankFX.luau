--!strict
-- The Tank's attacks, style C for all eight moves (Orel's picks 3.12.2026), ported 1:1 from the approved
-- preview (art/vfx/tank-preview-3d/fx3d.js). Every layer uses one of the five Roblox systems the preview
-- maps to: ParticleEmitter:Emit (+ 4x4 flipbooks), Trail / Beam, Parts tweened with TweenService
-- (rings, rune circles, pillars, orbs, shards), and a local post pulse (ColorCorrection + Bloom) with one
-- PointLight per effect. The look of round 4: each ring, trail, beam and hit has a BLACK core wrapped
-- in the set colour (TankFXConfig.Wraps by the armour colourway).
--
-- Driven by the server's CombatEvents, nothing is sent:
--   AttackStarted (owned Tank action)  -> wind-up orbs on the rod heads, rod trails
--   ActionState -> "Active"            -> the move's strike (plays on a whiff too)
--   Hit                                -> small hits on targets, TN7 counter beams; hit-stop + camera
--   Guarded (a Tank's guard)           -> TN2 rune shields;  Parried (a Tank parried) -> TN3
-- Client only and cosmetic. Budgets: TankFXConfig.Budget, scaled by the graphics tier.

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Cfg = require(ReplicatedStorage.Shared.Config.TankFXConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ClassSkillConfig = require(ReplicatedStorage.Shared.Config.ClassSkillConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local TankKitConfig = require(ReplicatedStorage.Shared.Config.TankKitConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local TankVoid = require(script.Parent.TankRune) -- v4: the picked design 1:1 (TN1-TN8 style C, Neon Toon)

type Wrap = Cfg.Wrap

local TankFX = {}

local folder: Folder? = nil
local lastStrike: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local pending: { [Model]: string } = setmetatable({}, { __mode = "k" }) :: any
local stateHooked: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local soundLed: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- when the lead clip started
local smallSounded: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- last per-swing hit clip
local shake = { amount = 0, zoom = 0, baseFov = nil :: number? }

-- helpers ------------------------------------------------------------------------------------------

local function fxFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "TankFX"
	f.Parent = workspace
	folder = f
	return f
end

local function playerOf(model: Instance?): Player?
	if typeof(model) == "Instance" and model:IsA("Model") then
		return Players:GetPlayerFromCharacter(model)
	end
	return nil
end

local function isTank(model: Instance?): boolean
	local player = playerOf(model)
	return player ~= nil and player:GetAttribute("Class") == "Tank"
end

function TankFX.owns(attacker: Instance?, actionId: unknown): boolean
	return Cfg.Enabled and type(actionId) == "string" and Cfg.Moves[actionId] ~= nil and isTank(attacker)
end

-- True when TankFX plays this "Hit" (the legacy impact and hit sound skip it).
function TankFX.ownsHit(payload: { [string]: any }): boolean
	if not Cfg.Enabled or typeof(payload.hitPos) ~= "Vector3" then
		return false
	end
	-- TN7 thorns arrive as lingering damage (ClassSkillService.extraHit), so they are let through here:
	-- without this the counter never showed (QA 12-09)
	if payload.actionId == Cfg.CounterAction then
		return isTank(payload.attacker)
	end
	if payload.lingering == true then
		return false
	end
	if TankFX.owns(payload.attacker, payload.actionId) then
		return isTank(payload.attacker)
	end
	return payload.hitType == "blocked" and isTank(payload.target)
end

-- the wrap colours from the armour colourway (character, then player, then the default)
function TankFX.wrapFor(model: Instance?): Wrap
	local name: any = nil
	if typeof(model) == "Instance" then
		name = model:GetAttribute(Cfg.ColorwayAttribute)
		local player = playerOf(model)
		if name == nil and player then
			name = player:GetAttribute(Cfg.ColorwayAttribute)
		end
		if name == nil and player then
			name = player:GetAttribute(Cfg.SetAttribute) -- TankSet "Void" / "Molten" / "Blood"
		end
	end
	local wrap = if type(name) == "string" then Cfg.Wraps[string.lower(name)] else nil
	return wrap or Cfg.Wraps[Cfg.DefaultColorway]
end

local function quality(): (number, boolean, boolean)
	local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local level = if phone then Cfg.AutomaticQualityPhone else Cfg.AutomaticQuality
	pcall(function()
		local saved = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		if type(saved) == "number" and saved > 0 then
			level = saved
		end
	end)
	for _, tier in Cfg.Quality do
		if level <= tier.Max then
			return tier.Scale, tier.Lights, tier.Extras
		end
	end
	return 1, true, true
end

local function rootOf(model: Instance?): BasePart?
	if typeof(model) == "Instance" and model:IsA("Model") then
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			return root
		end
	end
	return nil
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

-- the floor under a point (or the point dropped 3 studs)
local function ground(at: Vector3): Vector3
	local ignore: { Instance } = { fxFolder() }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	-- (and every combatant: a dummy or monster beside the moment is not the floor; QUINN 12-04, the
	-- TN8 landing layer stood on the target's parts)
	for _, model in CollectionService:GetTagged(CombatConfig.Tag) do
		table.insert(ignore, model)
	end
	rayParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(at + Vector3.yAxis * 2, Vector3.yAxis * -14, rayParams)
	return if hit then hit.Position + Vector3.yAxis * 0.05 else at - Vector3.yAxis * 3
end

-- Is `character` under an Iron Bulwark shield (ClassSkillService's SkillShield points)?
local function shielded(character: Model): boolean
	local points = character:GetAttribute(ClassSkillConfig.ShieldAttribute)
	return type(points) == "number" and points > 0
end

local function anchoredPart(shape: Enum.PartType, size: Vector3, cframe: CFrame, color: Color3, neon: boolean): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Parent = fxFolder()
	return p
end

-- TRAILS / BEAMS --------------------------------------------------------------------------------------

local function ballAttachments(character: Model): { Attachment }
	local list = {}
	local weapon = character:FindFirstChild("KitWeapon")
	if weapon then
		for _, d in weapon:GetDescendants() do
			if d:IsA("Attachment") and d.Name == "BallGlow" then
				table.insert(list, d)
			end
		end
	end
	return list
end

-- TN5: the model the server just hooked for `character` (GrabbedBy = its name), near it, or nil.
local function hookedBy(character: Model, centre: Vector3): Model?
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local seen: { [Model]: boolean } = {}
	for _, part in workspace:GetPartBoundsInRadius(centre, Cfg.Chain.Radius, params) do
		local model = part:FindFirstAncestorOfClass("Model")
		while model and model.Parent ~= workspace and model.Parent and model.Parent:IsA("Model") do
			model = model.Parent :: Model
		end
		if model and not seen[model] then
			seen[model] = true
			if model:GetAttribute(CombatConfig.GrabbedByAttribute) == character.Name then
				return model
			end
		end
	end
	return nil
end

-- A taut chain (glow + black core beams) from the rod head to the hooked target, attached to both,
-- so it stretches with the yank and the lift; fades when the lift ends or the grab breaks.
-- onCaught(target, targetRoot): once the hooked model is found (the hook's impact: the server sends no
-- "Hit" for the 0-damage hook, QUINN 12-04).
local function tautChain(character: Model, wrap: Wrap, onCaught: ((Model, BasePart) -> ())?)
	local Hook = TankKitConfig.Hook
	local hold = Hook.PullDelay + Hook.PullSeconds + Hook.LiftSeconds
	task.spawn(function()
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local target: Model? = nil
		local searchEnd = os.clock() + Cfg.Chain.FindSeconds
		while not target and os.clock() < searchEnd and character.Parent do
			target = hookedBy(character, root.Position)
			if not target then
				task.wait()
			end
		end
		local targetRoot = target and (target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart) :: BasePart?
		if not target or not targetRoot then
			return
		end
		if onCaught then
			onCaught(target, targetRoot)
		end
		local balls = ballAttachments(character)
		local a0 = balls[1]
		local own: Attachment? = nil
		if not a0 then
			own = Instance.new("Attachment")
			local made = own :: Attachment
			made.Parent = root
			a0 = made
		end
		local a1 = Instance.new("Attachment")
		a1.Parent = targetRoot
		local function make(w: number, color: Color3, light: number, z: number): Beam
			local b = Instance.new("Beam")
			b.Attachment0 = a0
			b.Attachment1 = a1
			b.Width0 = w
			b.Width1 = w
			b.Color = ColorSequence.new(color)
			b.LightEmission = light
			b.LightInfluence = 0
			b.FaceCamera = true
			b.Segments = 1 -- straight: the chain is taut
			b.ZOffset = z
			-- Studio film only: the chain is a beam, so it shows only in the beams solo pass
			local soloKind = if RunService:IsStudio() then ReplicatedStorage:GetAttribute("TankFXSolo") else nil
			b.Enabled = soloKind == nil or soloKind == "" or soloKind == "beams"
			b.Parent = a1
			return b
		end
		local glow = make(Cfg.Chain.Width, wrap.Main, 1, 0)
		local core = make(Cfg.Chain.Width * 0.4, Cfg.Black, 0, 0.1)
		local started = os.clock()
		local fadeAt: number? = nil
		while true do
			task.wait()
			local now = os.clock()
			if
				not fadeAt
				and (
					now - started >= hold
					or target:GetAttribute(CombatConfig.GrabbedByAttribute) ~= character.Name
					or not a1.Parent
				)
			then
				fadeAt = now
			end
			if fadeAt then
				local k = math.clamp((now - fadeAt) / Cfg.Chain.FadeSeconds, 0, 1)
				glow.Transparency = NumberSequence.new(k)
				core.Transparency = NumberSequence.new(k)
				if k >= 1 then
					break
				end
			end
		end
		a1:Destroy()
		if own then
			own:Destroy()
		end
	end)
end

-- POST, LIGHT, CAMERA, HIT-STOP, SOUND -----------------------------------------------------------------

local function near(at: Vector3, range: number): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.Focus.Position - at).Magnitude <= range
end

local function involvesLocal(...: Instance?): boolean
	local me = Players.LocalPlayer.Character
	for _, m in { ... } do
		if m ~= nil and m == me then
			return true
		end
	end
	return false
end

local function cameraKick(at: Vector3, big: boolean, attacker: Instance?, target: Instance?)
	if not involvesLocal(attacker, target) and not near(at, Cfg.Camera.Range) then
		return
	end
	shake.amount = math.max(shake.amount, if big then Cfg.Camera.Shake else Cfg.Camera.ShakeSmall)
	shake.zoom = math.max(shake.zoom, if big then Cfg.Camera.Zoom else Cfg.Camera.ZoomSmall)
end

local function animatorTracks(model: Instance?): { AnimationTrack }
	local list = {}
	if typeof(model) == "Instance" then
		for _, d in model:GetDescendants() do
			if d:IsA("Animator") then
				for _, track in d:GetPlayingAnimationTracks() do
					table.insert(list, track)
				end
			end
		end
	end
	return list
end

-- Hit-stop: the clips of the attacker and the target nearly freeze on contact, then resume.
local function hitStop(big: boolean, ...: Instance?)
	if not Cfg.HitStop.Enabled then
		return
	end
	local seconds = if big then Cfg.HitStop.Big else Cfg.HitStop.Small
	local saved: { [AnimationTrack]: number } = {}
	for _, model in { ... } do
		for _, track in animatorTracks(model) do
			if saved[track] == nil and track.Speed > 0.2 then
				saved[track] = track.Speed
				track:AdjustSpeed(Cfg.HitStop.Speed)
			end
		end
	end
	task.delay(seconds, function()
		for track, speed in saved do
			-- only if nobody set a new speed meanwhile (CharacterAnimator's next phase, its own hit-stop):
			-- restoring the old one played the strike at the windup's speed
			if track.IsPlaying and math.abs(track.Speed - Cfg.HitStop.Speed) < 1e-3 then
				track:AdjustSpeed(speed)
			end
		end
	end)
end

-- The overhaul layers for `key` (TankFXConfig.Layers), on top of the TN clip. `lead` = the strike is
-- SoundLead seconds ahead, so each layer starts that much before its own hit.
local function layers(key: string, at: Vector3, lead: boolean)
	local list = Cfg.Layers[key]
	if not list then
		return
	end
	for _, layer in list do
		if layer.Id <= 0 then
			continue
		end
		local from = layer.Hit - (if lead then Cfg.SoundLead else 0)
		task.delay(math.max(0, -from), function() -- a hit at the file start waits for the strike
			local holder = anchoredPart(Enum.PartType.Block, Vector3.one * 0.1, CFrame.new(at), Color3.new(), false)
			holder.Transparency = 1
			local s = Instance.new("Sound")
			s.SoundId = `rbxassetid://{layer.Id}`
			s.Volume = layer.Volume
			s.RollOffMaxDistance = Cfg.SoundRange
			s.TimePosition = math.max(0, from)
			s.Parent = holder
			s:Play()
			Debris:AddItem(holder, 5.5)
		end)
	end
end

local function sound(moveKey: string, at: Vector3, small: boolean, lead: boolean)
	layers(if small then `{moveKey}_Small` else moveKey, at, lead)
	local id = Cfg.Sounds[moveKey]
	if not id or id <= 0 then
		return
	end
	local holder = anchoredPart(Enum.PartType.Block, Vector3.one * 0.1, CFrame.new(at), Color3.new(), false)
	holder.Transparency = 1
	local s = Instance.new("Sound")
	s.SoundId = `rbxassetid://{id}`
	s.Volume = if small then Cfg.SmallHitVolume else Cfg.SoundVolume
	s.PlaybackSpeed = if small then Cfg.SmallHitPitch else 1
	s.RollOffMaxDistance = Cfg.SoundRange
	s.Parent = holder
	if lead then
		s.TimePosition = 0
	else
		s.TimePosition = Cfg.SoundLead -- the hit already happened: start at the transient
	end
	s:Play()
	Debris:AddItem(holder, 2.2)
end

-- A heavy moment (TankFXConfig.Heavy[name]) at `at`: hit-stop, camera, local post, ring, debris,
-- layered sounds. The post shows only on the attacker's or the target's own screen.
local function heavy(name: string, at: Vector3, _wrap: Wrap, attacker: Instance?, target: Instance?)
	local spec = Cfg.Heavy[name]
	if not spec then
		return
	end
	if spec.Stop and Cfg.HitStop.Enabled then
		local saved: { [AnimationTrack]: number } = {}
		for _, model in { attacker, target } do
			for _, track in animatorTracks(model) do
				if saved[track] == nil and track.Speed > 0.2 then
					saved[track] = track.Speed
					track:AdjustSpeed(Cfg.HitStop.Speed)
				end
			end
		end
		task.delay(spec.Stop, function()
			for track, speed in saved do
				if track.IsPlaying and math.abs(track.Speed - Cfg.HitStop.Speed) < 1e-3 then
					track:AdjustSpeed(speed)
				end
			end
		end)
	end
	if involvesLocal(attacker, target) or near(at, Cfg.Camera.Range) then
		shake.amount = math.max(shake.amount, spec.Shake or 0)
		shake.zoom = math.max(shake.zoom, spec.Zoom or 0)
	end
	-- (the rebuild: the picture of a heavy moment is TankVoid's; here only the stop, camera and sound)
	layers(name, at, false)
	for _, layer in spec.Sounds or {} do
		local id = Cfg.Sounds[layer.Key]
		if id and id > 0 then
			local holder = anchoredPart(Enum.PartType.Block, Vector3.one * 0.1, CFrame.new(at), Color3.new(), false)
			holder.Transparency = 1
			local s = Instance.new("Sound")
			s.SoundId = `rbxassetid://{id}`
			s.Volume = layer.Volume
			s.PlaybackSpeed = layer.Pitch
			s.RollOffMaxDistance = Cfg.SoundRange
			s.TimePosition = Cfg.SoundLead -- the moment is now: from the transient
			s.Parent = holder
			s:Play()
			Debris:AddItem(holder, 3)
		end
	end
end

-- The slam's clip, once per strike: skipped when onAttackStarted already led it in (QUINN 4.12: the lead
-- and the strike both played it, 0.12 s apart).
local function strikeSound(character: Model, moveKey: string, at: Vector3)
	local led = soundLed[character]
	soundLed[character] = nil
	if led and os.clock() - led < 1 then
		return
	end
	sound(moveKey, at, false, false)
end

-- A cue sound (uploaded id), from its start, at `at`.
local function oneShot(id: number, at: Vector3, from: number?)
	local holder = anchoredPart(Enum.PartType.Block, Vector3.one * 0.1, CFrame.new(at), Color3.new(), false)
	holder.Transparency = 1
	local s = Instance.new("Sound")
	s.SoundId = `rbxassetid://{id}`
	s.Volume = Cfg.WindupVolume
	s.RollOffMaxDistance = Cfg.SoundRange
	s.TimePosition = from or 0
	s.Parent = holder
	s:Play()
	Debris:AddItem(holder, 2.5)
end

-- A windup cue (WindupSounds), from its start, on the character.
local function windupSound(moveKey: string, at: Vector3)
	layers(`Windup_{moveKey}`, at, false)
	local id = Cfg.WindupSounds[moveKey]
	if id and id > 0 then
		oneShot(id, at)
	end
end

-- TN1 cuts 1-2: the TN1 clip at the sample's level on every strike, hit or whiff (once per swing).
local function comboCut(at: Vector3, actionId: string)
	layers("Combo", at, false)
	local id = Cfg.Sounds.TN1
	if not id or id <= 0 then
		return
	end
	local holder = anchoredPart(Enum.PartType.Block, Vector3.one * 0.1, CFrame.new(at), Color3.new(), false)
	holder.Transparency = 1
	local s = Instance.new("Sound")
	s.SoundId = `rbxassetid://{id}`
	local step = tonumber(string.match(actionId, "%d+$")) or 1
	s.Volume = Cfg.ComboCutVolumes[step] or Cfg.ComboCutVolumes[#Cfg.ComboCutVolumes]
	s.RollOffMaxDistance = Cfg.SoundRange
	s.TimePosition = Cfg.SoundLead -- the strike is now: start at the transient
	s.Parent = holder
	s:Play()
	Debris:AddItem(holder, 2.2)
end

-- RECIPES ----------------------------------------------------------------------------------------------

-- the strike of each move (ActionState -> Active), at the Tank's feet / forward
-- TN5's catch: the bite on the target (HookConnect, with its Mantaflow layer), then the slam-in when
-- the yank lands at the Tank (TankKitConfig.Hook timing). Once per catch.
local function hookImpact(attacker: Model, target: Instance?, at: Vector3, wrap: Wrap)
	local now = os.clock()
	if (smallSounded[attacker] or 0) >= now - Cfg.DedupeSeconds then
		return
	end
	smallSounded[attacker] = now
	heavy("HookConnect", at, wrap, attacker, target)
	local Hook = TankKitConfig.Hook
	task.delay(Hook.PullDelay, function()
		local root = rootOf(attacker)
		if root then
			TankVoid.sound("ChainPull", root.Position:Lerp(at, 0.5)) -- the chain dragged back
		end
	end)
	task.delay(Hook.PullDelay + Hook.PullSeconds, function()
		local root = rootOf(attacker)
		if root then
			local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
			local front = if look.Magnitude > 0.01 then look.Unit * Hook.HoldDistance else Vector3.zero
			heavy("HookArrive", root.Position + front, wrap, attacker, target)
		end
	end)
end

local function strike(character: Model, actionId: string)
	local move = Cfg.Moves[actionId]
	local root = rootOf(character)
	if not move or not root then
		return
	end
	local now = os.clock()
	if (lastStrike[character] or 0) > now - Cfg.DedupeSeconds then
		return
	end
	lastStrike[character] = now
	local wrap = TankFX.wrapFor(character)
	local function caught(target: Model, targetRoot: BasePart)
		hookImpact(character, target, targetRoot.Position, wrap)
	end
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local forward = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	local pos = root.Position
	local mine = involvesLocal(character)
	local M = Cfg.Rune.Moves
	if move == "TN1_Big" then
		local at = pos + forward * 3.5
		TankVoid.slash(root, 3)
		TankVoid.slam(at, M.Finisher, mine)
		strikeSound(character, "TN1", at)
		cameraKick(at, true, character)
	elseif move == "TN1_Small" then
		TankVoid.slash(root, tonumber(string.match(actionId, "%d+$")) or 1)
		comboCut(pos, actionId)
	elseif move == "TN4" then
		local at = pos + forward * 1.5
		TankVoid.slam(at, M.EarthBreaker, mine)
		strikeSound(character, "TN4", at)
		cameraKick(at, true, character)
	elseif move == "TN5_Hook" then
		local balls = ballAttachments(character)
		local from = if #balls > 0 then balls[1].WorldPosition else pos
		TankVoid.throwLine(from, from + forward * 12)
		sound("TN5", from, true, false)
		tautChain(character, wrap, caught)
	elseif move == "TN5_Throw" then
		local at = pos + forward * 5
		TankVoid.slam(at, M.Throw, mine)
		sound("TN5", at, false, false)
		cameraKick(at, true, character)
	elseif move == "TN6" then
		TankVoid.quake(pos + forward * 1.5, mine)
		strikeSound(character, "TN6", pos)
		cameraKick(pos, true, character)
	elseif move == "TN7" then
		TankVoid.bulwarkCast(root, mine)
		sound("TN7", pos, false, false)
		cameraKick(pos, false, character)
	elseif move == "TN8" then
		TankVoid.slam(pos, M.Titan, mine)
		strikeSound(character, "TN8", pos)
		cameraKick(pos, true, character)
		heavy("TitanLand", pos, wrap, character)
	end
end

-- When each hero's pre-hit cue last started from its charge (os.clock), so AttackStarted adds none.
local preHitPlayed: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function windupSeconds(actionId: string): number
	local kit: any = Kits.get("Tank")
	local action = if kit and kit.Actions then kit.Actions[actionId] else nil
	if action and type(action.Windup) == "number" then
		return action.Windup
	end
	for _, skill in ClassSkillConfig.Skills do
		if skill.Id == actionId and type(skill.Action.Windup) == "number" then
			return skill.Action.Windup
		end
	end
	return 0.3
end

local function onStateChanged(character: Model)
	local actionId = pending[character]
	local state = character:GetAttribute(CombatConfig.ActionStateAttribute)
	-- A hook that CATCHES goes Active and, in the same server frame, Grabbing (resolveHook runs at
	-- activeAt and GrabService.grab begins "Grabbing"), so the client only ever sees Windup -> Grabbing
	-- and the hook's beam + TN5 clip never played (QUINN 4.12: TN5 only at the throw).
	local struck = state == "Active" or (state == "Grabbing" and actionId ~= nil and Cfg.Moves[actionId] == "TN5_Hook")
	if actionId and struck then
		pending[character] = nil
		strike(character, actionId)
	end
end

-- A charged move's pre-hit cue, from the charge start: it ends on the strike of a full charge
-- (release at the charge's MaxSeconds, then its Windup), so it leads in like the sample's with no
-- input lag. Not played when the charge ends before the cue's moment (cancelled).
local function preHitCue(character: Model, actionId: string)
	local move = Cfg.Moves[actionId]
	local preHit = if type(move) == "string" then Cfg.PreHitSounds[move] else nil
	local kit: any = Kits.get("Tank")
	local action = if kit and kit.Actions then kit.Actions[actionId] else nil
	local charge = if action then action.Charge else nil
	if not preHit or preHit.Id <= 0 or not charge or type(charge.MaxSeconds) ~= "number" then
		return
	end
	local startedAt = os.clock()
	task.delay(math.max(0, charge.MaxSeconds + windupSeconds(actionId) - preHit.Lead), function()
		local root = rootOf(character)
		local state = character:GetAttribute(CombatConfig.ActionStateAttribute)
		local still = state == "Charging" or pending[character] == actionId
		local fresh = (preHitPlayed[character] or 0) < startedAt
		if root and still and fresh then
			preHitPlayed[character] = os.clock()
			oneShot(preHit.Id, root.Position)
		end
	end)
end

local function onAttackStarted(payload: { [string]: any })
	local attacker, actionId = payload.attacker, payload.actionId
	if not TankFX.owns(attacker, actionId) then
		return
	end
	local character = attacker :: Model
	local move = Cfg.Moves[actionId]
	local wind = windupSeconds(actionId)
	local heads = ballAttachments(character)
	if move ~= "TN1_Small" and move ~= "TN8" then
		TankVoid.charge(heads, wind)
	end
	if move ~= "TN5_Hook" and move ~= "TN7" and move ~= "TN8" then
		TankVoid.trails(heads, wind + Cfg.Trails.Seconds)
		-- the rods and their chains through the air, peaking on the strike
		local lead = Cfg.Rune.Sfx.Swing.Lead
		task.delay(math.max(0, wind - lead), function()
			local root = rootOf(character)
			if root and pending[character] == actionId then
				local step = tonumber(string.match(actionId, "%d+$")) or 3
				TankVoid.sound(
					"Swing",
					root.Position,
					if move == "TN1_Small" then 0.9 else 1.1,
					1.06 - 0.05 * step,
					math.max(0, lead - wind)
				)
			end
		end)
	end
	if move == "TN1_Big" or move == "TN4" or move == "TN6" or move == "TN8" then
		-- the sound leads: its transient lands on the strike
		task.delay(math.max(0, wind - Cfg.SoundLead), function()
			local root = rootOf(character)
			if root and pending[character] == actionId then
				local key = if move == "TN1_Big" then "TN1" else move
				soundLed[character] = os.clock()
				sound(key, root.Position, false, true)
			end
		end)
	end
	if move == "TN8" then
		local root = rootOf(character)
		if root then
			windupSound("TN8", root.Position)
			TankVoid.titanStart(root, heads, wind)
		end
	end
	-- a pre-hit cue the charge has not already started (preHitCue): from release, trimmed at its
	-- start so its end still lands on the strike (a windup shorter than its Lead never waits)
	local preHit = if type(move) == "string" then Cfg.PreHitSounds[move] else nil
	local cued = preHitPlayed[character]
	if preHit and preHit.Id > 0 and not (cued and os.clock() - cued < preHit.Lead + 0.5) then
		task.delay(math.max(0, wind - preHit.Lead), function()
			local root = rootOf(character)
			if root and pending[character] == actionId then
				oneShot(preHit.Id, root.Position, math.max(0, preHit.Lead - wind))
			end
		end)
	end
	pending[character] = actionId
	if not stateHooked[character] then
		stateHooked[character] = true
		character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
			onStateChanged(character)
		end)
	end
	if character:GetAttribute(CombatConfig.ActionStateAttribute) == "Active" then
		onStateChanged(character)
	end
end

local function onHit(payload: { [string]: any })
	if not TankFX.ownsHit(payload) or payload.hitType == "blocked" then
		return
	end
	local at: Vector3 = payload.hitPos
	local attacker, target = payload.attacker, payload.target
	local wrap = TankFX.wrapFor(attacker)
	local move = Cfg.Moves[payload.actionId]
	local root = rootOf(attacker)
	local normal: Vector3? = nil
	if root then
		local flat = (at - root.Position) * Vector3.new(1, 0, 1)
		normal = if flat.Magnitude > 0.01 then flat.Unit else nil
	end
	if payload.actionId == Cfg.CounterAction then
		-- TN7: a counter beam from the Tank to the attacker who struck him
		if root then
			TankVoid.beam(root.Position + Vector3.yAxis * 1.5, at)
		else
			TankVoid.hit(at, normal, false)
		end
		sound("TN7", at, true, false)
		return
	end
	local big = move == "TN1_Big" or move == "TN4" or move == "TN5_Throw" or move == "TN6" or move == "TN8"
	TankVoid.hit(at, normal, big, involvesLocal(attacker, target))
	if move == "TN6" or move == "TN8" then
		TankVoid.mark(target, 2.1) -- the sample's markAbove: the struck are marked
	end
	if move == "TN5_Hook" then
		hookImpact(attacker, target, at, wrap) -- (a hook that also deals damage)
		return
	end
	hitStop(big, attacker, target)
	cameraKick(at, big, attacker, target)
end

-- TN2 held: the armour charges for the whole guard (TankVoid.hold "Guard": outline + a ring in front of
-- the crossed rods), no bubble.
local guardHolds: { [Model]: TankVoid.Held } = setmetatable({}, { __mode = "k" }) :: any

local function guardShieldState(character: Model)
	if not Cfg.GuardShield.Enabled then
		return
	end
	local guarding = character:GetAttribute(CombatConfig.ActionStateAttribute) == "Guarding" and isTank(character)
	local held = guardHolds[character]
	local root = rootOf(character)
	if guarding and not held and root then
		guardHolds[character] = TankVoid.hold(character, root, "Guard")
		layers("GuardRaise", root.Position, false)
	elseif not guarding and held then
		held.stop()
		guardHolds[character] = nil
	end
end

-- TN2: a guard took the hit: sparks thrown back off the crossed rods, a ring wall.
local function onGuarded(payload: { [string]: any })
	if not TankFX.ownsHit(payload) then
		return
	end
	local defender, at = payload.target, payload.hitPos :: Vector3
	local root = rootOf(defender)
	local toward = Vector3.zAxis
	if root then
		local flat = (at - root.Position) * Vector3.new(1, 0, 1)
		if flat.Magnitude > 0.01 then
			toward = flat.Unit
		end
	end
	TankVoid.guarded(at, toward, defender)
	sound("TN2", at, true, false)
	hitStop(false, payload.attacker, defender)
	cameraKick(at, false, payload.attacker, defender)
end

-- TN3: a perfect parry: a hard ring wall toward the attacker, sparks driven into them.
local function onParried(payload: { [string]: any })
	local parrier, attacker = payload.target, payload.attacker
	if not Cfg.Enabled or not isTank(parrier) or typeof(payload.hitPos) ~= "Vector3" then
		return
	end
	local root = rootOf(parrier)
	local at: Vector3 = payload.hitPos
	if not root then
		return
	end
	local dir = (at - root.Position) * Vector3.new(1, 0, 1)
	dir = if dir.Magnitude > 0.01 then dir.Unit else root.CFrame.LookVector
	local front = root.Position + dir * 2 + Vector3.yAxis * 1.2
	TankVoid.parry(front, dir, involvesLocal(attacker, parrier), attacker)
	sound("TN3", front, false, false)
	hitStop(true, attacker, parrier)
	cameraKick(front, true, attacker, parrier)
end

-- start ------------------------------------------------------------------------------------------------

function TankFX.start()
	if not Cfg.Enabled then
		return
	end
	TankVoid.init({
		folder = fxFolder,
		ground = ground,
		scale = quality,
	})
	-- camera shake and punch zoom, after the camera scripts
	RunService:BindToRenderStep("TankFXCamera", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		if shake.amount > 0.001 then
			local t = os.clock()
			local s = shake.amount
			camera.CFrame *= CFrame.new(math.sin(t * 91) * s, math.sin(t * 73 + 1) * s * 0.7, 0)
			shake.amount *= math.exp(-Cfg.Camera.ShakeDecay * dt)
		else
			shake.amount = 0
		end
		if shake.zoom > 0.001 then
			if shake.baseFov == nil then
				shake.baseFov = camera.FieldOfView
			end
			camera.FieldOfView = (shake.baseFov :: number) * (1 - shake.zoom)
			shake.zoom *= math.exp(-9 * dt)
		elseif shake.baseFov ~= nil then
			camera.FieldOfView = shake.baseFov :: number
			shake.baseFov = nil
			shake.zoom = 0
		end
	end)
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "AttackStarted" then
			onAttackStarted(payload)
		elseif kind == "Hit" then
			onHit(payload)
		elseif kind == "Guarded" then
			onGuarded(payload)
		elseif kind == "Parried" then
			onParried(payload)
		end
	end)
	-- the move sounds loaded up front, so the first strike of a session is not late or silent
	-- (QUINN 12-04: TN1 cut 1 barely audible)
	task.spawn(function()
		local ids: { number } = {}
		for _, id in Cfg.Sounds do
			table.insert(ids, id)
		end
		for _, id in Cfg.WindupSounds do
			table.insert(ids, id)
		end
		for _, cue in Cfg.PreHitSounds do
			table.insert(ids, cue.Id)
		end
		local sounds: { Instance } = {}
		for _, id in ids do
			if id > 0 then
				local probe = Instance.new("Sound")
				probe.SoundId = `rbxassetid://{id}`
				table.insert(sounds, probe)
			end
		end
		pcall(function()
			ContentProvider:PreloadAsync(sounds)
		end)
	end)
	-- The Iron Bulwark shield on every hero it covers, for as long as it is up (no bubble): the armour
	-- charges cyan, a slow ring turns on the floor (TankVoid.hold "Shield").
	local shieldHolds: { [Model]: TankVoid.Held } = setmetatable({}, { __mode = "k" }) :: any
	local function shieldChanged(character: Model)
		local root = rootOf(character)
		local held = shieldHolds[character]
		if shielded(character) and root and not held then
			shieldHolds[character] = TankVoid.hold(character, root, "Shield")
		elseif not shielded(character) and held then
			held.stop()
			shieldHolds[character] = nil
		end
	end
	-- the rebuild's art loaded up front (the first strike of a session is not drawn half-loaded)
	task.spawn(function()
		local probes: { Instance } = {}
		local function add(id: number)
			local d = Instance.new("Decal")
			d.Texture = `rbxassetid://{id}`
			table.insert(probes, d)
		end
		for _, v in Cfg.Rune.Tex do
			if type(v) == "table" then
				for _, id in v do
					add(id)
				end
			else
				add(v)
			end
		end
		pcall(function()
			ContentProvider:PreloadAsync(probes)
		end)
	end)
	local function watch(character: Model)
		local shieldConn = character:GetAttributeChangedSignal(ClassSkillConfig.ShieldAttribute):Connect(function()
			shieldChanged(character)
		end)
		-- TN4: the charge has its own cue from the charge start (the sample's charge_rumble)
		local stateConn = character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
			guardShieldState(character) -- TN2 held for the whole guard
			local root = rootOf(character)
			if
				root
				and character:GetAttribute(CombatConfig.ActionStateAttribute) == "Charging"
				and TankFX.owns(character, "TankEarthBreaker")
			then
				windupSound("TN4", root.Position)
				preHitCue(character, "TankEarthBreaker")
				local kit: any = Kits.get("Tank")
				local action = if kit and kit.Actions then kit.Actions.TankEarthBreaker else nil
				local maxSeconds = if action and action.Charge then action.Charge.MaxSeconds else 1
				local held = TankVoid.earthCharge(root, maxSeconds)
				local conn: RBXScriptConnection? = nil
				conn = character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
					if character:GetAttribute(CombatConfig.ActionStateAttribute) ~= "Charging" then
						held.stop()
						if conn then
							conn:Disconnect()
						end
					end
				end)
			end
		end)
		-- no build-up over respawns, even when old characters are not destroyed
		local goneConn: RBXScriptConnection? = nil
		goneConn = character.AncestryChanged:Connect(function()
			if character.Parent == nil then
				shieldConn:Disconnect()
				stateConn:Disconnect()
				if goneConn then
					goneConn:Disconnect()
				end
			end
		end)
		-- a jump: the armour clanks as he leaves the floor (the landing is Footsteps')
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.StateChanged:Connect(function(_, new: Enum.HumanoidStateType)
				local root = rootOf(character)
				if new == Enum.HumanoidStateType.Jumping and root and isTank(character) then
					TankVoid.sound("JumpOff", root.Position)
				end
			end)
		end
		shieldChanged(character) -- a hero already shielded when watched
		guardShieldState(character) -- (or already guarding)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			watch(player.Character)
		end
		player.CharacterAdded:Connect(watch)
	end
	Players.PlayerAdded:Connect(function(player: Player)
		player.CharacterAdded:Connect(watch)
	end)
end

return TankFX
