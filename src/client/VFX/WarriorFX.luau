--!strict
-- The Warrior's rebuilt effects and sounds (Phase 2 of Orel's brief, 3.12.2026). Client only: no
-- instance is made on the server, nothing is replicated per frame, nothing is sent back.
--
--   * Swing   : at the strike of each combo cut - the clip's "Hit" KeyframeMarker when the clip has
--               one, else the moment the strike phase starts (CharacterAnimator.onPhase), which is the
--               same frame (the marker sits at frame 0 of *_Strike). No timers.
--               The local player's whoosh plays on input (WarriorFX.predict, from CombatInput).
--   * Impact  : on the server's confirm (CombatEvent "Hit"), at its hitPos, by its hitType.
--   * Blocked : CombatEvent "Guarded" (a guard took a hit, even one a barrier then took to 0).
--   * Parried : CombatEvent "Parried" for a Warrior who parried; a 0.1 s post pulse for that player only.
-- Budgets (WarriorFXConfig.Budget): particles per effect and for the whole kit, one light per effect
-- and none at low quality, three sound layers per action and six Warrior sounds at once.
-- With UseNew off (default on since 4.12; Studio "/dbg wfx old" forces it off) this module does nothing at all, and the
-- legacy path (StormrendFX, CombatVFX, SoundFX) plays as before.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local Kits = require(ReplicatedStorage.Shared.Kits)
local Cfg = require(ReplicatedStorage.Shared.Config.WarriorFXConfig)
local LibraryBound = require(ReplicatedStorage.Shared.VFXLibrary.Bound)
local AnimationConfig = require(ReplicatedStorage.Shared.Config.AnimationConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local CharacterAnimator = require(script.Parent.Parent.CharacterAnimator)
local HeroPose = require(script.Parent.Parent.HeroPose)
local HitMarkers = require(script.Parent.Parent.HitMarkers)
local Flipbook = require(script.Parent.WarriorFlipbook)
local FlipCfg = require(ReplicatedStorage.Shared.Config.WarriorFlipbookConfig)
local Layers = require(script.Parent.WarriorLayers)
local Bench = require(ReplicatedStorage.Shared.Config.BenchmarkLookConfig)
local Bindings = require(script.Parent.Library.Bindings)

-- WN1's flipbooks -> the cut number WarriorLayers draws (3 = the finisher)
local WN1_CUTS: { [string]: number } = { WN1_Cut1 = 1, WN1_Cut2 = 2, WN1_Finisher = 3 }
local WB_CUTS: { [string]: number } = { WB_Cut1 = 1, WB_Cut2 = 2, WB_Finisher = 3 }
local Settings = require(script.Parent.Parent.Settings)

local WarriorFX = {}

local USE_NEW_ATTRIBUTE = "WarriorFXUseNew" -- Studio override (the /dbg wfx harness)
local TIME_SCALE_ATTRIBUTE = "WarriorFXTimeScale" -- Studio: 1 or 0.25
local LOG_ATTRIBUTE = "WarriorFXLog" -- Studio: print counts per effect
local DEMO_ATTRIBUTE = "WarriorDemo" -- Studio: the "/dbg wfx demo" look (music low)

local liveParticles = 0 -- this client, all Warriors
local liveSounds = 0
local liveLights = 0
local lastVariant: { [string]: string } = {}
local trails: { [Model]: Trail } = setmetatable({}, { __mode = "k" }) :: any
local markerHooked: { [AnimationTrack]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local predictedAt: number? = nil -- os.clock() of the local player's whoosh on input
local currentAction: { [Model]: string } = setmetatable({}, { __mode = "k" }) :: any -- strike in progress
-- A FromWindup flipbook started with the clip's windup, waiting for the clip's hit (onStrike syncs it)
type Prestart = { actionId: string, name: string, sync: { hitClock: number? }, stop: () -> () }
local prestarted: { [Model]: Prestart } = setmetatable({}, { __mode = "k" }) :: any
-- The local player's windup take, started on input (WarriorFX.predict): its flipbook and start time
local takeOnInput: { name: string, at: number }? = nil
-- Until when a Warrior's last combo cut can still be followed by the next one (so a press is not cut 1)
local comboOpenUntil: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local flipbookAction: { [Model]: string } = setmetatable({}, { __mode = "k" }) :: any -- its concept flipbook plays
local stopCharge: (character: Model) -> ()

-- switches ------------------------------------------------------------------

function WarriorFX.useNew(): boolean
	local override = ReplicatedStorage:GetAttribute(USE_NEW_ATTRIBUTE)
	if RunService:IsStudio() and type(override) == "boolean" then
		return override
	end
	return Cfg.UseNew
end

local function timeScale(): number
	local value = ReplicatedStorage:GetAttribute(TIME_SCALE_ATTRIBUTE)
	if RunService:IsStudio() and type(value) == "number" and value > 0 then
		return value
	end
	return 1
end

local function logging(): boolean
	return RunService:IsStudio() and ReplicatedStorage:GetAttribute(LOG_ATTRIBUTE) == true
end

local function kitOf(model: Instance?): string?
	if typeof(model) ~= "Instance" or not model:IsA("Model") then
		return nil
	end
	local kit = model:GetAttribute("Kit")
	return if type(kit) == "string" then kit else nil
end

-- The swing and impact recipes of a Warrior action, or nil when WarriorFX does not play it. The
-- last step of the combo (ComboNext nil: hit 3, or hit 4 with the 4-hit pick) is the finisher.
local function recipesFor(actionId: unknown): (string?, string?)
	if type(actionId) ~= "string" then
		return nil, nil
	end
	for _, rule in Cfg.Actions do
		if string.match(actionId, rule.Pattern) then
			local action = Actions.get(actionId)
			local pick = rule.Pick
			if pick and Kits.choicesFor("Warrior")[pick.Name] ~= pick.Value then
				continue -- this rule is for the other pick (Overhead / Spin, Launcher / Lunge)
			end
			local last = rule.FinisherSwing ~= nil and action ~= nil and action.ComboNext == nil
			if LibraryBound("Warrior", actionId) then
				-- a library effect owns this action's impact (VFXLibraryConfig.Bindings): keep only the swing
				return if last then rule.FinisherSwing else rule.Swing, nil
			end
			return if last then rule.FinisherSwing else rule.Swing,
				if last and rule.FinisherImpact then rule.FinisherImpact else rule.Impact
		end
	end
	return nil, nil
end

-- True when WarriorFX plays this Warrior action, so the legacy modules stay quiet for it. The strike
-- syncs to the clip's phases when one plays here, else to the server's ActionState ("Active").
function WarriorFX.owns(attacker: Instance?, actionId: unknown): boolean
	local swing = recipesFor(actionId)
	return swing ~= nil and kitOf(attacker) == "Warrior" and WarriorFX.useNew()
end

local function clipPlays(character: Model, actionId: string): boolean
	return CharacterAnimator.playsAttack(character, actionId)
end

-- True when WarriorFX plays this CombatEvent "Hit" (the legacy impact and hit sound skip it): an
-- owned Warrior action, or a blocked hit on a Warrior's guard or by an owned action.
function WarriorFX.ownsHit(payload: { [string]: any }): boolean
	if payload.lingering == true then
		-- a damage tick ON a Warrior (burn, wall): WarriorFX's TakenTick flash replaces the generic
		-- HitConfirm (QUINN 4.12). Silent: no existing Warrior take is quiet enough to repeat per tick.
		return kitOf(payload.target) == "Warrior"
			and WarriorFX.useNew()
			and not WarriorFX.owns(payload.attacker, payload.actionId)
	end
	if typeof(payload.hitPos) ~= "Vector3" then
		return false
	end
	if WarriorFX.owns(payload.attacker, payload.actionId) then
		return true
	end
	if kitOf(payload.target) ~= "Warrior" or not WarriorFX.useNew() then
		return false
	end
	-- a blocked hit on his guard, or (since 4.12) any other hit he takes: the "Taken" effect
	return payload.hitType ~= "parried"
end

-- True when WarriorFX draws (or deliberately replaces) the flash for this hit, so CombatFeedback's
-- generic HitFlash stays off (Orel's no-old-VFX rule, QUINN 4.12): every hit ON a Warrior (Taken,
-- TakenTick, or his guard's own effect), and every non-tick hit of an owned Warrior action. A Warrior
-- hit WarriorFX does not play (a gear burn tick, an unowned action) keeps the generic flash.
function WarriorFX.ownsFlash(payload: { [string]: any }): boolean
	if not WarriorFX.useNew() then
		return false
	end
	if kitOf(payload.target) == "Warrior" then
		return true
	end
	return payload.lingering ~= true
		and typeof(payload.hitPos) == "Vector3"
		and WarriorFX.owns(payload.attacker, payload.actionId)
end

local function quality(): (number, boolean)
	-- "Automatic" (0): phones count as the low tier (no lights), other devices as AutomaticQuality.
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
			return tier.Scale, tier.Lights
		end
	end
	return 1, true
end

-- (particle count scale, lights allowed) for this client's graphics quality.
function WarriorFX.quality(): (number, boolean)
	return quality()
end

function WarriorFX.color(name: string): Color3
	return (Cfg.Colors :: any)[name] or Cfg.Colors.Core
end

local function color(name: string): Color3
	return (Cfg.Colors :: any)[name] or Cfg.Colors.Core
end

-- sounds -----------------------------------------------------------------------

local function pickVariant(key: string): string?
	local list = (Cfg.Sounds :: any)[key] :: { string }?
	if (not list or #list == 0) and Cfg.UsePlaceholderSounds then
		list = Cfg.SoundPlaceholders[key] -- PLACEHOLDER until ARI's take for this key lands
	end
	if not list or #list == 0 then
		return nil
	end
	if #list == 1 then
		return list[1]
	end
	local choice = list[math.random(#list)]
	if choice == lastVariant[key] then
		choice = list[(table.find(list, choice) :: number) % #list + 1] -- never the same take twice
	end
	lastVariant[key] = choice
	return choice
end

-- One action's sound layers: the swing, its cast and every hit it lands share SoundLayersPerAction.
-- Opened at the strike, for the rest of the action (its hits arrive after it).
type ActionSounds = { left: number, untilAt: number }
local actionSounds: { [Model]: ActionSounds } = setmetatable({}, { __mode = "k" }) :: any

local function soundBudget(owner: Instance?): ActionSounds?
	local budget = if typeof(owner) == "Instance" and owner:IsA("Model") then actionSounds[owner] else nil
	return if budget and os.clock() <= budget.untilAt then budget else nil
end

-- Up to SoundLayersPerAction layers at `at` (fewer when `owner`'s action already spent some), never
-- above SoundsAtOnce live Warrior sounds.
local function playLayers(keys: { string }, at: Vector3, owner: Instance?, from: number?): number
	local played = 0
	local scale = timeScale()
	local budget = soundBudget(owner)
	local limit = if budget then budget.left else Cfg.Budget.SoundLayersPerAction
	for _, key in keys do
		local exact = Cfg.ExactSounds[key] == true
		if not exact and (played >= limit or liveSounds >= Cfg.Budget.SoundsAtOnce) then
			break
		end
		local id = pickVariant(key)
		if id and id ~= "" then
			local holder = Instance.new("Attachment")
			holder.Name = "WarriorSound"
			holder.Parent = workspace.Terrain
			holder.WorldPosition = at
			local sound = Instance.new("Sound")
			sound.SoundId = id
			sound.Volume = Cfg.SoundVolume * (Cfg.SoundVolumeScale[key] or 1)
			local jitter = if exact then 0 else (math.random() * 2 - 1) * Cfg.PitchJitter
			sound.PlaybackSpeed = (1 + jitter) * scale
			sound.RollOffMode = Enum.RollOffMode.InverseTapered
			sound.RollOffMinDistance = Cfg.SoundRollOff.Min
			sound.RollOffMaxDistance = Cfg.SoundRollOff.Max
			sound.Parent = holder
			if from and from > 0 then
				sound.TimePosition = from -- (joined late: the part already past is skipped)
			end
			liveSounds += 1
			local done = false
			local function finish()
				if not done then
					done = true
					liveSounds -= 1
					holder:Destroy()
				end
			end
			sound.Ended:Once(finish)
			sound.Stopped:Once(finish)
			sound:Play()
			-- Safety net: a sound that never loads still frees its slot.
			Debris:AddItem(holder, 5)
			holder.Destroying:Once(finish)
			if not exact then
				played += 1
			end
		end
	end
	if budget then
		budget.left -= played
	end
	return played
end

-- particles ----------------------------------------------------------------------

type Layer = {
	Count: number,
	Size: number,
	Color: string,
	Color2: string?,
	Speed: number?,
	Rise: number?,
	Emission: number?,
	Flat: boolean?, -- lies flat on the ground under the hit (cracks, scorch, ground rings)
	Grow: number?, -- end size = Size * Grow (default: still layers 1.1, flying ones shrink)
	Lifetime: number,
}

-- Particle layers in play order (the budget fills in this order), with their texture names.
local LAYERS = {
	{ "Flash", "Flash" },
	{ "Star", "StarburstRing" },
	{ "Cross", "ParryX" },
	{ "Ripple", "GuardRipple" },
	{ "Lightning", "LightningFork" },
	{ "Sparks", "Spark" },
	{ "Glints", "Spark" },
	{ "Shards", "Shard" },
	{ "Stars", "Spark" },
	{ "Embers", "Glow" },
	{ "Smoke", "Smoke" },
	{ "Crack", "CrackDecal" },
	{ "Scorch", "Glow" },
	{ "GroundRing", "Ring" },
}
-- Layers that sit still on the hit (a flash, a star, the X) rather than flying out.
local STILL = {
	Flash = true,
	Star = true,
	Cross = true,
	Ripple = true,
	Lightning = true,
	Crack = true,
	Scorch = true,
	GroundRing = true,
}

-- Burst `layer` on `holder`, inside the effect's and the kit's remaining budget. Returns the count.
local function burst(holder: Attachment, name: string, layer: Layer?, textureName: string, room: number): number
	if not layer then
		return 0
	end
	local scale, _ = quality()
	local wanted = math.max(1, math.floor(layer.Count * scale + 0.5))
	local count = math.min(wanted, room, Cfg.Budget.ParticlesWholeKit - liveParticles)
	if count <= 0 then
		return 0
	end
	local ts = timeScale()
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Enabled = false
	emitter.Rate = 0
	local texture = Cfg.Textures[textureName] or ""
	if texture ~= "" then
		emitter.Texture = texture
		if Cfg.Flipbooks[textureName] then
			emitter.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			emitter.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		end
	end
	local c = color(layer.Color)
	emitter.Color = if layer.Color2 then ColorSequence.new(c, color(layer.Color2)) else ColorSequence.new(c)
	-- QUINN 3.12 (bfbcd49): additive red over green grass read cream / gold. Reds and blacks are
	-- drawn as solid colour (no additive glow, unlit so night does not darken them); only the white
	-- and cyan accents keep a little glow.
	emitter.LightEmission = layer.Emission or (Cfg.GlowColors[layer.Color] or 0)
	emitter.LightInfluence = 0
	local still = STILL[name] == true
	local grow = layer.Grow or (if still then 1.1 else 0.2)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if still then layer.Size * 0.6 else layer.Size),
		NumberSequenceKeypoint.new(if still then 0.3 else 0.05, layer.Size),
		NumberSequenceKeypoint.new(1, math.min(layer.Size * grow, 100)),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(if still then 0.5 else 0.6, if still then 0.1 else 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(if still then layer.Lifetime else layer.Lifetime * 0.7, layer.Lifetime)
	local speed = layer.Speed or 0
	emitter.Speed = NumberRange.new(speed * 0.5, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = if still then NumberRange.new(0) else NumberRange.new(-180, 180)
	emitter.Acceleration = Vector3.yAxis * (layer.Rise or 0)
	emitter.Drag = if layer.Rise and layer.Rise > 0 then 1 else 4
	emitter.ZOffset = if still then 1 else 0.5 -- in front of the body it hits
	if layer.Flat then
		-- flat on the ground: the sprite lies across its (upward, almost still) velocity
		emitter.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.SpreadAngle = Vector2.zero
		emitter.Speed = NumberRange.new(0.01)
		emitter.Acceleration = Vector3.zero
		emitter.Drag = 0
		emitter.RotSpeed = NumberRange.new(0)
		emitter.ZOffset = 0
	end
	emitter.TimeScale = ts
	emitter.Parent = holder
	emitter:Emit(count)
	liveParticles += count
	task.delay(layer.Lifetime / ts, function()
		liveParticles -= count
	end)
	return count
end

-- meshes -------------------------------------------------------------------------

-- ARI's meshes as client-side templates, made once (MeshPart.MeshId cannot be set on a new part).
-- A mesh that could not be made stays missing: its recipe plays its plain Ring instead.
local meshTemplates: { [string]: MeshPart } = {}
-- Per mesh, read from the mesh itself (MeshSize), never assumed: which part axis is its thin one
-- (the normal), which is its long one, and the ratio of the third to the long one. QUINN 3.12: the
-- crescent stood up as a card, so the import's axes are not the ones the export named.
type MeshAxes = { thin: number, long: number, other: number, ratio: number, turn: CFrame }
local meshAxes: { [string]: MeshAxes } = {}

local function axesOf(size: Vector3): MeshAxes
	local d = { size.X, size.Y, size.Z }
	local thin = 1
	for k = 2, 3 do
		if d[k] < d[thin] then
			thin = k
		end
	end
	local a, b = thin % 3 + 1, (thin + 1) % 3 + 1
	local long, other = if d[a] >= d[b] then a else b, if d[a] >= d[b] then b else a
	-- the part's axes, turned so that thin -> effect Y (the normal), long -> Z, other -> X
	local image: { Vector3 } = {}
	image[thin], image[long], image[other] = Vector3.yAxis, Vector3.zAxis, Vector3.xAxis
	if image[1]:Cross(image[2]):Dot(image[3]) < 0 then
		image[other] = -Vector3.xAxis -- keep it a rotation (the crescent may mirror: CrescentFlip)
	end
	return {
		thin = thin,
		long = long,
		other = other,
		ratio = if d[long] > 0 then d[other] / d[long] else 1,
		turn = CFrame.fromMatrix(Vector3.zero, image[1], image[2], image[3]), -- part axis i -> image[i]
	}
end

local function loadMeshes()
	for name, entry in Cfg.Meshes do
		local ok, made = pcall(function(): any
			-- Precise: Automatic LOD collapsed the flat crescent to a quad at camera distance (the
			-- grey "boards" in the e013be0 demo)
			return (AssetService :: any):CreateMeshPartAsync(entry.Id, {
				RenderFidelity = Enum.RenderFidelity.Precise,
				CollisionFidelity = Enum.CollisionFidelity.Box,
			})
		end)
		if ok and typeof(made) == "Instance" and made:IsA("MeshPart") then
			made.Anchored = true
			made.CanCollide = false
			made.CanQuery = false
			made.CanTouch = false
			made.CastShadow = false
			made.Material = Enum.Material.Neon
			made.Name = `WarriorMesh_{name}`
			meshTemplates[name] = made
			meshAxes[name] = axesOf(made.MeshSize)
			if RunService:IsStudio() then
				print(`[WarriorFX] mesh {name}: MeshSize {made.MeshSize}`) -- (always in Studio: the QA check)
			end
		elseif RunService:IsStudio() then
			warn(`[WarriorFX] mesh {name} not made ({made}); its recipes use the plain ring`)
		end
	end
end

-- The part Size for a mesh `length` studs along its long side, flat (MeshThickness) on its thin one.
local function meshSize(axes: MeshAxes, length: number): Vector3
	local d = { 0, 0, 0 }
	d[axes.thin] = Cfg.MeshThickness
	d[axes.long] = length
	d[axes.other] = length * axes.ratio
	return Vector3.new(d[1], d[2], d[3])
end

-- A flat mesh part of `name`, its long side `length` studs, laid in `cf`'s XZ plane (normal = cf's
-- Y, long side along cf's Z). nil = not loaded.
local function meshPart(name: string, colorName: string, length: number, cf: CFrame): MeshPart?
	local template = meshTemplates[name]
	local axes = meshAxes[name]
	if not template or not axes then
		return nil
	end
	local part = template:Clone()
	part.Color = color(colorName)
	-- solid colour, not Neon: Neon's bloom turned the reds pink / cream (QUINN 3.12)
	part.Material = if Cfg.GlowColors[colorName] then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Size = meshSize(axes, length)
	part.CFrame = cf * axes.turn
	part.Parent = workspace.Terrain
	return part
end

-- Grow one mesh from its size to `toLength` while it fades, then remove it. `toCf` in effect space.
local function animateMesh(part: MeshPart, toLength: number, seconds: number, start: number, toCf: CFrame?)
	local axes = meshAxes[string.sub(part.Name, 13)] -- (WarriorMesh_<name>)
	part.Transparency = start
	local goal: { [string]: any } = { Transparency = 1 }
	if axes then
		goal.Size = meshSize(axes, toLength)
		if toCf then
			goal.CFrame = toCf * axes.turn
		end
	end
	TweenService:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
	Debris:AddItem(part, seconds + Cfg.Budget.CleanupSlackSeconds)
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

-- The ground under `at` (characters excluded), or 3 studs under it.
local function groundUnder(at: Vector3, ignore: { Instance }): Vector3
	groundParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(at + Vector3.yAxis, Vector3.yAxis * -14, groundParams)
	return if hit then hit.Position else at - Vector3.yAxis * 3
end

-- The mesh layers of a recipe at `at`. Returns how many it made (0 = none loaded: play the Ring).
local function meshes(specs: { any }?, at: Vector3, ignore: { Instance }): number
	if not specs then
		return 0
	end
	local made = 0
	local ts = timeScale()
	local camera = workspace.CurrentCamera
	for _, spec in specs do
		local base: CFrame
		if spec.Face == "Camera" and camera then
			-- the flat mesh (normal +Y) turned to face the viewer, with a random roll
			base = CFrame.lookAt(at, camera.CFrame.Position)
				* CFrame.Angles(math.rad(-90), 0, 0)
				* CFrame.Angles(0, math.random() * math.pi * 2, 0)
		elseif spec.Face == "Ground" then
			base = CFrame.new(groundUnder(at, ignore) + Vector3.yAxis * 0.06)
				* CFrame.Angles(0, math.random() * math.pi * 2, 0)
		else
			base = CFrame.new(at + Vector3.yAxis * (spec.Lift or 0))
		end
		local seconds = spec.Seconds / ts
		local start = spec.Start or 0
		if spec.Outline then
			-- the black edge: the same mesh a little bigger, just behind / under the coloured one
			local back = base * CFrame.new(0, -0.03, 0)
			local outline = meshPart(spec.Mesh, spec.Outline, spec.From * 1.15, back)
			if outline then
				animateMesh(outline, spec.To * 1.15, seconds, start)
			end
		end
		local part = meshPart(spec.Mesh, spec.Color, spec.From, base)
		if part then
			animateMesh(part, spec.To, seconds, start)
			made += 1
		end
	end
	return made
end

local function ringPart(at: Vector3, spec: any, colorName: string, scale: number)
	local ts = timeScale()
	local thick = spec.Thickness or 0.1
	local part = Instance.new("Part")
	part.Name = "WarriorRing"
	part.Shape = Enum.PartType.Cylinder
	part.Material = if Cfg.GlowColors[colorName] then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Color = color(colorName)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = Vector3.new(thick, spec.From * scale, spec.From * scale)
	-- flat on the ground plane, its bottom on `at`
	part.CFrame = CFrame.new(at + Vector3.yAxis * (thick / 2 + 0.05)) * CFrame.Angles(0, 0, math.rad(90))
	part.Transparency = spec.Start or 0.2
	part.Parent = workspace.Terrain
	local seconds = spec.Seconds / ts
	TweenService:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(thick, spec.To * scale, spec.To * scale),
		Transparency = 1,
	}):Play()
	Debris:AddItem(part, seconds + Cfg.Budget.CleanupSlackSeconds)
end

-- A growing ring on the ground; with Outline, a darker one just outside it for contrast.
local function ring(at: Vector3, spec: any)
	if not spec then
		return
	end
	if spec.Outline then
		ringPart(at - Vector3.yAxis * 0.02, spec, spec.Outline, 1.12)
	end
	ringPart(at, spec, spec.Color, 1)
end

local function light(holder: Attachment, spec: any): number
	local _, lightsOn = quality()
	if not spec or not lightsOn or liveLights >= Cfg.Budget.LightsAtOnce then
		return 0 -- (a multi-target hit lights only the first few)
	end
	local seconds = spec.Seconds / timeScale()
	local point = Instance.new("PointLight")
	liveLights += 1
	point.Destroying:Once(function()
		liveLights -= 1
	end)
	point.Color = color(spec.Color)
	point.Brightness = spec.Brightness
	point.Range = spec.Range
	point.Shadows = false
	point.Parent = holder
	TweenService:Create(point, TweenInfo.new(seconds), { Brightness = 0 }):Play()
	return 1
end

-- The parrier's own screen only, short, then gone: never a permanent Lighting change.
local function pulse(spec: any)
	local camera = workspace.CurrentCamera
	if not spec or not camera then
		return
	end
	local seconds = spec.Seconds / timeScale()
	local name = spec.Name or "WarriorParryPulse"
	local old = camera:FindFirstChild(name)
	if old then
		old:Destroy() -- one pulse of a kind at a time: five blows in a frame never darken five times over
	end
	local effect = Instance.new("ColorCorrectionEffect")
	effect.Name = name
	effect.Brightness = spec.Brightness or 0
	effect.Contrast = spec.Contrast
	effect.Saturation = spec.Saturation
	effect.TintColor = Color3.new(1, 1, 1):Lerp(color(spec.TintColor), 0.25)
	effect.Parent = camera
	TweenService:Create(effect, TweenInfo.new(seconds), {
		Brightness = 0,
		Contrast = 0,
		Saturation = 0,
		TintColor = Color3.new(1, 1, 1),
	}):Play()
	Debris:AddItem(effect, seconds + Cfg.Budget.CleanupSlackSeconds)
	if spec.Bloom then -- (12-04 impact pass: the sample's glow blooms over the frame)
		local bloomName = name .. "Bloom"
		local oldBloom = camera:FindFirstChild(bloomName)
		if oldBloom then
			oldBloom:Destroy()
		end
		local bloom = Instance.new("BloomEffect")
		bloom.Name = bloomName
		bloom.Intensity = spec.Bloom
		bloom.Size = 40
		bloom.Threshold = 0.8
		bloom.Parent = camera
		TweenService:Create(bloom, TweenInfo.new(seconds), { Intensity = 0 }):Play()
		Debris:AddItem(bloom, seconds + Cfg.Budget.CleanupSlackSeconds)
	end
end

-- A short FOV punch on THIS screen (12-04 impact pass: the sample's close camera): narrows by
-- spec.Fov degrees (negative = in) and eases back over spec.Seconds. One at a time.
local punchToken = 0
local function punch(spec: any)
	local camera = workspace.CurrentCamera
	if not spec or not camera then
		return
	end
	punchToken += 1
	local token = punchToken
	local seconds = spec.Seconds / timeScale()
	local base = camera.FieldOfView
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - started) / seconds
		if token ~= punchToken or t >= 1 then
			connection:Disconnect()
			if token == punchToken then
				camera.FieldOfView = base
			end
			return
		end
		camera.FieldOfView = base + spec.Fov * (1 - t) * (1 - t)
	end)
end

-- The Neon Toon look's inverted impact frames (FlipCfg.Invert): held for `frames` frames of the
-- sample's clock, then gone. One at a time.
local function invertFrame(frames: number)
	local camera = workspace.CurrentCamera
	local spec = FlipCfg.Invert
	if not camera or not spec then
		return
	end
	local old = camera:FindFirstChild(spec.Name)
	if old then
		old:Destroy()
	end
	local effect = Instance.new("ColorCorrectionEffect")
	effect.Name = spec.Name
	effect.Brightness = spec.Brightness
	effect.Contrast = spec.Contrast
	effect.Saturation = spec.Saturation
	effect.Parent = camera
	-- removed on the render step, not by Debris (Debris can run late: a 1-frame flash must stay 1 frame)
	local endsAt = os.clock() + frames / spec.Fps / timeScale()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		if os.clock() >= endsAt or not effect.Parent then
			connection:Disconnect()
			effect:Destroy()
		end
	end)
end

-- A short camera shake on THIS screen when the local character is within spec.Studs of `at` (the
-- finisher, the spin, the landing). Per frame while it lasts, then unbound: no timer drives an effect.
local SHAKE_STEP = "WarriorFXShake"
local shakeUntil = 0
local shakeStrength = 0
local shakeSeconds = 1

local function nearLocal(at: Vector3, studs: number): boolean
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return root ~= nil and root:IsA("BasePart") and (root.Position - at).Magnitude <= studs
end

local function shake(spec: any, at: Vector3)
	if not spec or not nearLocal(at, spec.Studs) or not Settings.get().Shake then
		return -- (the player's "camera shake" setting off = no shake, as HitFeedback)
	end
	local now = os.clock()
	local fresh = now >= shakeUntil
	shakeSeconds = spec.Seconds / timeScale()
	shakeUntil = now + shakeSeconds
	shakeStrength = math.max(if fresh then 0 else shakeStrength, spec.Strength)
	if not fresh then
		return -- already shaking: the stronger one carries on, from now
	end
	RunService:BindToRenderStep(SHAKE_STEP, Enum.RenderPriority.Camera.Value + 1, function()
		local camera = workspace.CurrentCamera
		local left = shakeUntil - os.clock()
		if left <= 0 or not camera then
			RunService:UnbindFromRenderStep(SHAKE_STEP)
			return
		end
		local amount = shakeStrength * (left / shakeSeconds) * 0.25
		camera.CFrame = camera.CFrame
			* CFrame.new((math.random() - 0.5) * amount, (math.random() - 0.5) * amount, 0)
			* CFrame.Angles(0, 0, math.rad((math.random() - 0.5) * amount * 4))
	end)
end

-- The hit target lights up for a moment (WN2: white; spec.Color for the hit he takes). ONE Highlight
-- per target: a new hit re-arms it (QUINN 4.12: a combo stacked 6 on one dummy).
local flashOf: { [Model]: { highlight: Highlight, tween: Tween?, token: number } } = setmetatable({}, { __mode = "k" }) :: any

local function hitFlash(spec: any, target: Instance?)
	if not spec or typeof(target) ~= "Instance" or not target:IsA("Model") then
		return
	end
	local model = target :: Model
	local seconds = spec.Seconds / timeScale()
	local tint = if spec.Color then color(spec.Color) else Cfg.Colors.Core
	local fill = spec.FillTransparency or 0.2
	-- a Frozen / Staggered / stunned model or a creature's windup tell keeps its marker look, and a
	-- NightFill is flashed through, as CombatFeedback's flash does (no second Highlight over them)
	if HitMarkers.covered(model) or HitMarkers.flashThroughFill(model, tint, fill, seconds) then
		return
	end
	local entry = flashOf[model]
	if not entry or not entry.highlight.Parent then
		local highlight = Instance.new("Highlight")
		highlight.Name = "WarriorHitFlash"
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.Adornee = model
		highlight.Parent = model
		entry = { highlight = highlight, tween = nil, token = 0 }
		flashOf[model] = entry
	end
	local live = entry :: { highlight: Highlight, tween: Tween?, token: number }
	local highlight = live.highlight
	if live.tween then
		live.tween:Cancel()
	end
	highlight.FillColor = tint
	highlight.OutlineColor = tint
	highlight.FillTransparency = fill
	highlight.OutlineTransparency = 0
	local tween =
		TweenService:Create(highlight, TweenInfo.new(seconds), { FillTransparency = 1, OutlineTransparency = 1 })
	live.tween = tween
	live.token += 1
	local token = live.token
	tween:Play()
	task.delay(seconds + Cfg.Budget.CleanupSlackSeconds, function()
		if live.token == token then
			highlight:Destroy()
			if flashOf[model] == live then
				flashOf[model] = nil
			end
		end
	end)
end

type Context = { attacker: Instance?, target: Instance? }

-- Plays one impact recipe at `at`. Returns what it spent, for the harness log.
local function impact(recipeName: string, at: Vector3, forLocal: boolean, ctx: Context?): (number, number, number)
	local recipe = Cfg.Impacts[recipeName]
	if not recipe then
		return 0, 0, 0
	end
	local holder = Instance.new("Attachment")
	holder.Name = `WarriorImpact_{recipeName}`
	holder.Parent = workspace.Terrain
	holder.WorldPosition = at
	local ignore: { Instance } = {}
	for _, who in { if ctx then ctx.attacker else nil, if ctx then ctx.target else nil, Players.LocalPlayer.Character } do
		if typeof(who) == "Instance" then
			table.insert(ignore, who)
		end
	end
	local floor: Attachment? = nil -- the ground under the hit, for Flat layers (made on first use)
	local room = Cfg.Budget.ParticlesPerEffect
	local longest = 0
	for _, entry in LAYERS do
		local layer = recipe[entry[1]]
		if layer then
			local on = holder
			if layer.Flat then
				if not floor then
					local made = Instance.new("Attachment")
					made.Name = `WarriorFloor_{recipeName}`
					made.Parent = workspace.Terrain
					made.WorldPosition = groundUnder(at, ignore) + Vector3.yAxis * 0.1
					floor = made
				end
				on = floor :: Attachment
			end
			room -= burst(on, entry[1], layer, entry[2], room)
			longest = math.max(longest, layer.Lifetime)
		end
	end
	if floor then
		Debris:AddItem(floor, longest / timeScale() + Cfg.Budget.CleanupSlackSeconds)
	end
	local particles = Cfg.Budget.ParticlesPerEffect - room
	local lights = light(holder, recipe.Light)
	local meshCount = meshes(recipe.Meshes, at, ignore)
	if meshCount == 0 then
		ring(at, recipe.Ring) -- the meshes are not loaded (or the recipe has none)
	end
	if forLocal and recipe.Pulse then
		pulse(recipe.Pulse)
	elseif recipe.NearPulse and nearLocal(at, recipe.NearPulse.Studs) then
		pulse(recipe.NearPulse) -- the whole screen answers a heavy blow near you (dark red, brief)
	end
	shake(recipe.Shake, at)
	hitFlash(recipe.HitFlash, if ctx then ctx.target else nil)
	-- (a recipe with SoundsBelowLive stays quiet while the kit is that loud: a swarm hitting the
	-- Warrior never takes the slots of his own swings)
	local quiet = recipe.SoundsBelowLive ~= nil and liveSounds >= recipe.SoundsBelowLive
	local sounds = if quiet then 0 else playLayers(recipe.Sounds or {}, at, if ctx then ctx.attacker else nil)
	Debris:AddItem(holder, longest / timeScale() + Cfg.Budget.CleanupSlackSeconds)
	if logging() then
		print(
			`[WarriorFX] {recipeName}: {particles} particles (kit live {liveParticles}/{Cfg.Budget.ParticlesWholeKit}), `
				.. `{meshCount} meshes, {lights} light, {sounds} sounds (live {liveSounds}/{Cfg.Budget.SoundsAtOnce})`
		)
	end
	return particles, lights, sounds
end

-- the swing ---------------------------------------------------------------------

local function swordOf(character: Model): (Attachment?, Attachment?)
	local folder = character:FindFirstChild("KitWeapon")
	if not folder then
		return nil, nil
	end
	local from = folder:FindFirstChild(Cfg.Trail.From, true)
	local to = folder:FindFirstChild(Cfg.Trail.To, true)
	if from and from:IsA("Attachment") and to and to:IsA("Attachment") then
		return from, to
	end
	return nil, nil
end

local function trailOn(character: Model, swingName: string, on: boolean)
	local existing = trails[character]
	if existing and not existing.Parent then
		trails[character] = nil
		existing = nil
	end
	if not on then
		if existing then
			existing.Enabled = false
		end
		return
	end
	local swing = Cfg.Swings[swingName]
	local from, to = swordOf(character)
	if not swing or not swing.TrailColor or not from or not to or not from.Parent then
		if existing then
			existing.Enabled = false -- this action draws no trail (a roar)
		end
		return
	end
	local trail = existing
	if not trail then
		local made = Instance.new("Trail")
		made.Name = "WarriorTrail"
		made.Attachment0 = from
		made.Attachment1 = to
		made.FaceCamera = true
		made.LightEmission = Cfg.Trail.LightEmission
		made.WidthScale = NumberSequence.new(Cfg.Trail.WidthScale)
		made.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		if Cfg.Trail.Texture ~= "" then
			made.Texture = Cfg.Trail.Texture
		end
		made.Enabled = false
		made.Parent = from.Parent
		trails[character] = made
		trail = made
	end
	local t = trail :: Trail
	t.Lifetime = Cfg.Trail.Lifetime / timeScale()
	-- fresh edge -> body -> a black tail (WN1 / WN4)
	t.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color(swing.TrailTip or swing.TrailColor :: string)),
		ColorSequenceKeypoint.new(0.35, color(swing.TrailColor :: string)),
		ColorSequenceKeypoint.new(1, Cfg.Colors.Dark),
	})
	t.Enabled = true
end

-- Benchmark WB B slash (sample warrior.js swoosh/frozenArc): the cut is a ribbon along the REAL blade
-- (VFX_Blade -> VFX_Tip) while it swings: a black shadow, the red body with a dark core, a cyan (white on
-- the finisher) edge on the outer rim, drawn by Trails so it follows the animation's own arc, position and
-- angle. It runs from `delay` for `seconds` (real time), then the trails fade out on their own.
local function bladeCut(character: Model, cut: number, delay: number, seconds: number)
	local from, to = swordOf(character)
	if not from or not to or not from.Parent or not from.Parent:IsA("BasePart") then
		return
	end
	local part = from.Parent :: BasePart
	local a = part.CFrame:PointToObjectSpace(from.WorldPosition)
	local b = part.CFrame:PointToObjectSpace(to.WorldPosition)
	local mid = a + (b - a) * 0.36 -- (the sample's MID 1.1 of TIP 3.05)
	local d = b - mid
	local scale = timeScale()
	local lifetime = 0.16 / scale -- (short: the ribbon only trails the blade's last few frames)
	local finisher = cut == 3
	-- The ribbon is sampled per render frame from the sword's own attachments (world positions): every
	-- frame one camera-facing stripe along the blade per layer, as wide as the tip travelled since the
	-- last frame, fading out over `lifetime`. (Trail objects drew a detached slab here.)
	local holder = Instance.new("Part")
	holder.Name = "WBBladeRibbon"
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.Parent = workspace
	-- layer: centre (blade lengths from the tip, negative = toward the hilt), band width (blade lengths),
	-- colour, emission, ZOffset, start transparency
	-- (sample style B palette, warrior.js pals: main #19c8ff, hot #bff6ff, acc purple; black core under)
	local sampleMain = Color3.fromRGB(25, 200, 255)
	local sampleHot = Color3.fromRGB(191, 246, 255)
	-- (measured on the sample's video: the cut is a WIDE translucent deep-blue sheet about a blade long that
	-- lingers ~0.25 s, with a thin bright rim on the outer edge and a darker band at its inner edge)
	local layers = {
		{ -0.27, 0.54, { color("Energy"), Color3.fromRGB(30, 110, 235) }, 0.2, 0.1, 0.55 }, -- the blue sheet: the outer half of the blade
		{ 0.04, 0.07, { color("Core"), sampleHot }, 0.5, 0.2, 0.05 }, -- thin bright rim on the outer edge
	}
	-- The ribbon is the SURFACE the blade sweeps (as the sample's world-space trail): per frame pair, one quad
	-- per layer between the previous and the new blade line, built from two thin wedge parts per triangle.
	-- (Camera-facing Beams twisted into a striped curtain when the path turned.) It fades over `lifetime`.
	type Sample = { born: number, tip: Vector3, blade: Vector3, lines: { { Vector3 } } }
	type Quad = { parts: { WedgePart }, born: number, base: number }
	local samples: { Sample } = {}
	local beams: { Quad } = {} -- (the live quads)
	local function wedgeParts(a: Vector3, b: Vector3, c: Vector3, layer: { any }, out: { WedgePart })
		local ab, ac, bc = b - a, c - a, c - b
		local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
		if abd > acd and abd > bcd then
			c, a = a, c
		elseif acd > bcd and acd > abd then
			a, b = b, a
		end
		ab, ac, bc = b - a, c - a, c - b
		local right = ac:Cross(ab)
		if right.Magnitude < 1e-4 or bc.Magnitude < 1e-4 then
			return
		end
		right = right.Unit
		local up = bc:Cross(right).Unit
		local back = bc.Unit
		local height = math.abs(ab:Dot(up))
		local function wedge(at: Vector3, r: Vector3, bk: Vector3, depth: number)
			local w = Instance.new("WedgePart")
			w.Anchored, w.CanCollide, w.CanQuery, w.CanTouch, w.CastShadow = true, false, false, false, false
			w.Material = if layer[4] > 0.3 then Enum.Material.Neon else Enum.Material.SmoothPlastic
			w.Color = layer[3][2]
			w.Size = Vector3.new(0.02, height, math.max(depth, 0.01))
			w.CFrame = CFrame.fromMatrix(at, r, up, bk)
			w.Transparency = layer[6]
			w.Parent = holder
			table.insert(out, w)
		end
		wedge((a + b) / 2, right, back, math.abs(ab:Dot(back)))
		wedge((a + c) / 2, -right, -back, math.abs(ac:Dot(back)))
	end
	local function addSample(blade: Vector3, tip: Vector3, bornAt: number?)
		local dir = tip - blade
		if dir.Magnitude < 0.01 then
			return
		end
		local length = dir.Magnitude * 2.6 -- (the blade's length from the sword's own attachments)
		dir = dir.Unit
		local new: Sample = { born = bornAt or os.clock(), tip = tip, blade = blade, lines = {} }
		for i, l in layers do
			local centre = tip + dir * (l[1] * length)
			local half = math.max(l[2] * length, 0.2) / 2
			new.lines[i] = { centre - dir * half, centre + dir * half }
		end
		local last = samples[#samples]
		if last and new.born - last.born < 0.08 then -- (a stale point from a stopped blade is not bridged)
			for i, l in layers do
				local a0, a1 = last.lines[i][1], last.lines[i][2]
				local b0, b1 = new.lines[i][1], new.lines[i][2]
				local parts: { WedgePart } = {}
				wedgeParts(a0, a1, b0, l, parts)
				wedgeParts(a1, b1, b0, l, parts)
				table.insert(
					beams,
					{ parts = parts, born = last.born, base = l[6], layer = i, newer = new, older = last } :: any
				)
			end
		end
		table.insert(samples, new)
	end
	-- (a fast swing moves the tip several studs per frame: the points between two frames follow a Catmull-Rom
	-- curve through the last real frames, so the ribbon is one smooth arc, not a polyline with corners)
	local frames: { { blade: Vector3, tip: Vector3 } } = {}
	local lastBorn = os.clock()
	local function spline(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
		local t2, t3 = t * t, t * t * t
		return 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t3)
	end
	local function sample()
		local blade, tip = from.WorldPosition, to.WorldPosition
		local n = #frames
		if n >= 1 and (tip - frames[n].tip).Magnitude < 0.2 then
			return -- (a stopped blade adds no points)
		end
		local f1 = { blade = blade, tip = tip }
		if n >= 1 then
			local f0 = frames[n]
			local fm = frames[n - 1] or f0
			local f2 = { blade = blade + (blade - f0.blade), tip = tip + (tip - f0.tip) }
			local steps = math.clamp(math.ceil((tip - f0.tip).Magnitude / 0.9), 2, 10)
			for k = 1, steps - 1 do
				local f = k / steps
				addSample(
					spline(fm.blade, f0.blade, blade, f2.blade, f),
					spline(fm.tip, f0.tip, tip, f2.tip, f),
					lastBorn + f * (os.clock() - lastBorn)
				)
			end
		end
		addSample(blade, tip)
		lastBorn = os.clock()
		table.insert(frames, f1)
		if #frames > 3 then
			table.remove(frames, 1)
		end
	end
	local function fade()
		local now = os.clock()
		local i = 1
		while i <= #beams do
			local item = beams[i] :: any
			local age = math.clamp((now - item.older.born) / lifetime, 0, 1)
			if age >= 1 then
				for _, w in item.parts do
					w:Destroy()
				end
				table.remove(beams, i)
			else
				local pair = layers[item.layer][3]
				local color = pair[2]:Lerp(pair[1], age)
				local tr = item.base + (1 - item.base) * age ^ 2
				for _, w in item.parts do
					w.Transparency = tr
					w.Color = color
				end
				i += 1
			end
		end
		while #samples > 1 and now - samples[1].born > lifetime do
			table.remove(samples, 1)
		end
	end
	-- QA diagnostic (workspace attribute WBDebug): per frame, the blade attachments' world position, the
	-- sword part's and the right hand's, to see whether VFX_Blade / VFX_Tip follow the animated sword
	if workspace:GetAttribute("WBDebug") then
		task.delay(delay, function()
			local hand = character:FindFirstChild("RightHand", true) or character:FindFirstChild("Right Arm", true)
			local frame = 0
			local conn: RBXScriptConnection
			conn = RunService.RenderStepped:Connect(function()
				frame += 1
				if frame > 18 or not part.Parent then
					conn:Disconnect()
					return
				end
				local handPos = if hand and hand:IsA("BasePart") then hand.Position else Vector3.zero
				print(
					string.format(
						"[WBDebug] cut %d f%02d part=%s anchored=%s tip=(%.1f,%.1f,%.1f) blade=(%.1f,%.1f,%.1f) hand=(%.1f,%.1f,%.1f) tipToHand=%.1f",
						cut,
						frame,
						part:GetFullName(),
						tostring(part.Anchored),
						to.WorldPosition.X,
						to.WorldPosition.Y,
						to.WorldPosition.Z,
						from.WorldPosition.X,
						from.WorldPosition.Y,
						from.WorldPosition.Z,
						handPos.X,
						handPos.Y,
						handPos.Z,
						(to.WorldPosition - handPos).Magnitude
					)
				)
			end)
		end)
	end
	-- the sample's brightness pulses (post.bri): a small lift on each cut's hit, a harder white-cyan one on the finisher
	if character == Players.LocalPlayer.Character then
		local hitAt = delay + 0.2 / scale
		local function pulse(at: number, peak: number, secs: number, tint: Color3?)
			task.delay(at, function()
				local camera = workspace.CurrentCamera
				if not camera then
					return
				end
				local grade = Instance.new("ColorCorrectionEffect")
				grade.Name = "WBBladeGrade"
				grade.Brightness = peak
				grade.TintColor = tint or Color3.new(1, 1, 1)
				grade.Parent = camera
				local tween =
					TweenService:Create(grade, TweenInfo.new(secs, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Brightness = 0,
						TintColor = Color3.new(1, 1, 1),
					})
				tween:Play()
				tween.Completed:Once(function()
					grade:Destroy()
				end)
			end)
		end
		if finisher then
			pulse(delay, 0.06, 0.3 / scale, nil) -- the sky bolt striking the raised blade
			pulse(hitAt, 0.12, 0.12 / scale, color("Edge")) -- the slam (a bright pulse, not a white-out)
		else
			pulse(hitAt, 0.05, 0.3 / scale, nil)
		end
	end
	-- the finisher's sky bolt onto the raised blade (sample 1.05-1.32): a jagged forked bolt from above onto the tip
	if finisher then
		task.delay(delay, function()
			local holder = Instance.new("Part")
			holder.Name = "WBSkyBoltTop"
			holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
			holder.Transparency = 1
			holder.Size = Vector3.one * 0.2
			holder.Parent = workspace
			local rng = Random.new(cut * 31 + 7)
			local joints = 7
			local atts: { Attachment } = {}
			local beams: { Beam } = {}
			local tipAtt = Instance.new("Attachment")
			tipAtt.Position = b
			tipAtt.Parent = part
			for i = 1, joints do
				local a = Instance.new("Attachment")
				a.Parent = holder
				atts[i] = a
			end
			atts[joints + 1] = tipAtt
			for i = 1, joints do
				for _, spec in { { "Rim", 1.4 * 1.6 }, { "Core", 1.4 * 0.35 } } do
					local beam = Instance.new("Beam")
					beam.Attachment0, beam.Attachment1 = atts[i], atts[i + 1]
					beam.FaceCamera = true
					beam.Segments = 1
					beam.LightInfluence = 0
					beam.LightEmission = if spec[1] == "Core" then 0.35 else 0.5
					beam.Color = ColorSequence.new(if spec[1] == "Core" then color("Core") else color("Edge"))
					beam.Width0, beam.Width1 = spec[2], spec[2] * 0.8
					beam.Parent = holder
					table.insert(beams, beam)
				end
			end
			local t0 = os.clock()
			local span = (0.22 / scale)
			while os.clock() - t0 < span and part.Parent do
				local top = part.CFrame:PointToWorldSpace(b) + Vector3.new(0.5, 9, 0.4)
				local bottom = part.CFrame:PointToWorldSpace(b)
				for i = 1, joints do
					local k = (i - 1) / joints
					local jitter = if i == 1 then 0 else 0.8
					atts[i].WorldPosition = top:Lerp(bottom, k)
						+ Vector3.new(rng:NextNumber() - 0.5, rng:NextNumber() - 0.5, rng:NextNumber() - 0.5)
							* 2
							* jitter
				end
				local fade = (os.clock() - t0) / span
				for _, beam in beams do
					beam.Transparency = NumberSequence.new(math.clamp(fade * fade, 0, 1))
				end
				task.wait(0.045)
			end
			tipAtt:Destroy()
			holder:Destroy()
		end)
	end
	-- the blade crackle (sample bladeArcs): short jittering cyan arcs along the sword while it charges and cuts
	local crackleFrom = math.max(0, delay - 0.25 / scale)
	local crackleUntil = delay + seconds + 0.05
	task.delay(crackleFrom, function()
		local rng = Random.new(cut * 97 + math.floor(os.clock() * 10))
		local alive = true
		task.delay(crackleUntil - crackleFrom, function()
			alive = false
		end)
		while alive and part.Parent do
			local held: { Instance } = {}
			for _ = 1, if finisher then 2 else 1 do
				-- a thick zig-zag bolt along the whole sword (sample: bladeArcs), a white core inside a cyan sleeve
				local joints = 7
				local pts: { Attachment } = {}
				for j = 0, joints - 1 do
					local k = -0.25 + 1.5 * j / (joints - 1)
					local jitter = if j == 0 or j == joints - 1
						then 0
						else (if j % 2 == 0 then 1 else -1) * (0.12 + rng:NextNumber() * 0.12)
					local side =
						Vector3.new(rng:NextNumber() - 0.5, rng:NextNumber() - 0.5, rng:NextNumber() - 0.5).Unit
					local att = Instance.new("Attachment")
					att.Position = mid + d * k + side * jitter
					att.Parent = part
					pts[j + 1] = att
					table.insert(held, att)
				end
				for j = 1, joints - 1 do
					for _, spec in { { "Edge", 0.46, 0 }, { "Core", 0.18, 0.1 } } do
						local beam = Instance.new("Beam")
						beam.Attachment0, beam.Attachment1 = pts[j], pts[j + 1]
						beam.FaceCamera = true
						beam.Width0, beam.Width1 = spec[2], spec[2]
						beam.Segments = 1
						beam.LightEmission = if spec[1] == "Core" then 0.35 else 0.5
						beam.LightInfluence = 0
						beam.ZOffset = spec[3]
						beam.Color = ColorSequence.new(color(spec[1] :: string))
						beam.Parent = part
						table.insert(held, beam)
					end
				end
			end
			task.wait(0.045)
			for _, item in held do
				item:Destroy()
			end
		end
	end)
	task.delay(delay, function()
		local started = os.clock()
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			if not part.Parent or os.clock() - started > seconds then
				if #beams == 0 or not part.Parent then
					conn:Disconnect()
					holder:Destroy()
					return
				end
			else
				sample()
			end
			fade()
		end)
	end)
end

-- WN1: ARI's slash crescent in front of the Warrior at the strike - a black shadow, the bright edge,
-- the coloured body on top - turning through its sweep as it grows and fades. The combo alternates
-- the tilt every cut. No mesh loaded = the trail alone.
local function crescent(character: Model, actionId: string, spec: any)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not spec or not root or not root:IsA("BasePart") then
		return
	end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	local step = tonumber(string.match(actionId, "(%d+)$")) or 1
	local sign = if step % 2 == 1 then 1 else -1
	local at = root.Position + look * spec.Forward + Vector3.yAxis * spec.Height
	-- mesh X (its short side, the bulge) forward, Y up, Z (its long side) to the right
	local base = CFrame.fromMatrix(at, look, Vector3.yAxis)
	if Cfg.CrescentFlip then
		base *= CFrame.Angles(0, math.pi, 0)
	end
	base *= CFrame.Angles(math.rad(spec.Tilt * sign), 0, 0)
	local sweep = math.rad(spec.Sweep * sign)
	local from = base * CFrame.Angles(0, sweep / 2, 0)
	local to = base * CFrame.Angles(0, -sweep / 2, 0)
	local seconds = spec.Seconds / timeScale()
	for _, layer in
		{
			{ spec.Shadow, 1.25, -0.06 },
			{ spec.Edge, 1.05, -0.03 },
			{ spec.Color, 1, 0 },
		}
	do
		local colorName, size, drop = layer[1], layer[2], layer[3]
		if colorName then
			local offset = CFrame.new(0, drop, 0)
			local part = meshPart("SlashCrescent", colorName, spec.Length * size * 0.7, from * offset)
			if part then
				animateMesh(part, spec.Length * size * 1.1, seconds, 0, to * offset)
			end
		end
	end
end

-- A camera-facing Beam that bends along an arc from `a` to `b` (bulging along `bulge` by `bend`
-- studs), narrowing to nothing over `seconds`. The smear over a cut, the Lunge streak.
local function beamArc(a: Vector3, b: Vector3, bulge: Vector3, bend: number, spec: any, seconds: number)
	local axis = if bulge.Magnitude > 0.01 then bulge.Unit else Vector3.yAxis
	local function point(at: Vector3): Attachment
		local att = Instance.new("Attachment")
		att.Name = "WarriorBeamEnd"
		att.Parent = workspace.Terrain
		-- the attachment's X axis is the beam's curve direction
		att.WorldCFrame = CFrame.fromMatrix(at, axis, if math.abs(axis.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis)
		Debris:AddItem(att, seconds + Cfg.Budget.CleanupSlackSeconds)
		return att
	end
	local a0, a1 = point(a), point(b)
	local beam = Instance.new("Beam")
	beam.Name = "WarriorBeam"
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.FaceCamera = true
	beam.Segments = 16
	beam.CurveSize0 = bend
	beam.CurveSize1 = -bend
	beam.Width0 = spec.Width
	beam.Width1 = spec.Width * (spec.Taper or 1)
	beam.LightEmission = spec.Emission or 0 -- solid red / black, not additive (QUINN 3.12)
	beam.LightInfluence = 0
	beam.Texture = Cfg.Textures[spec.Texture or "Slash"] or ""
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color(spec.Color2 or spec.Color)),
		ColorSequenceKeypoint.new(0.5, color(spec.Color)),
		ColorSequenceKeypoint.new(1, color(spec.Color3 or spec.Color)),
	})
	beam.Transparency = NumberSequence.new(0)
	beam.Parent = a0
	TweenService:Create(beam, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Width0 = 0,
		Width1 = 0,
	}):Play()
end

-- WN1: the smear over a cut, along the crescent's arc (its long side, bulging forward).
local function smear(root: BasePart, actionId: string, spec: any, crescentSpec: any)
	if not spec or not crescentSpec then
		return
	end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	local step = tonumber(string.match(actionId, "(%d+)$")) or 1
	local sign = if step % 2 == 1 then 1 else -1
	local frame = CFrame.fromMatrix(
		root.Position + look * crescentSpec.Forward + Vector3.yAxis * crescentSpec.Height,
		look,
		Vector3.yAxis
	) * CFrame.Angles(math.rad(crescentSpec.Tilt * sign), 0, 0)
	local half = crescentSpec.Length * 0.5
	beamArc(
		(frame * CFrame.new(-half * 0.3, 0, -half)).Position,
		(frame * CFrame.new(-half * 0.3, 0, half)).Position,
		frame.XVector,
		half * 0.9,
		spec,
		spec.Seconds / timeScale()
	)
end

-- WN3: three crescents around the Warrior at 120-degree steps, turning with the spin.
local function whirlRing(root: BasePart, spec: any)
	if not spec then
		return
	end
	local seconds = spec.Seconds / timeScale()
	local center = root.Position + Vector3.yAxis * spec.Height
	local turn = math.rad(spec.Spin)
	for k = 0, spec.Count - 1 do
		local angle = math.rad(360 / spec.Count * k)
		for _, layer in { { spec.Shadow, 1.25, -0.06 }, { spec.Color, 1, 0 } } do
			local colorName, size, drop = layer[1], layer[2], layer[3]
			if colorName then
				local function at(a: number): CFrame
					local out = Vector3.new(math.sin(a), 0, math.cos(a))
					return CFrame.fromMatrix(center + out * spec.Radius, out, Vector3.yAxis) * CFrame.new(0, drop, 0)
				end
				local part = meshPart("SlashCrescent", colorName, spec.Length * size * 0.8, at(angle))
				if part then
					animateMesh(part, spec.Length * size * 1.1, seconds, 0, at(angle + turn))
				end
			end
		end
	end
end

-- WN4: the Lunge - a red streak along the dash and deep red afterimages of the body behind him.
local function lungeTrail(character: Model, root: BasePart, spec: any)
	if not spec then
		return
	end
	local seconds = spec.Seconds / timeScale()
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	local chest = root.Position + Vector3.yAxis * 0.5
	beamArc(chest - look * spec.Length, chest + look * 2, Vector3.yAxis, 0, spec, seconds)
	-- Afterimages (WN4): solid red / black silhouettes of the body behind him. Built from the hidden
	-- R15 body's parts (their CFrames follow the motion; a clone of the skinned hero did not show).
	local count = spec.Afterimages or 0
	if count <= 0 then
		return
	end
	local ghostSeconds = (spec.GhostSeconds or spec.Seconds) / timeScale()
	for k = 1, count do
		local colorName = spec.GhostColors[(k - 1) % #spec.GhostColors + 1]
		local offset = -look * spec.Spacing * k
		for _, limb in character:GetChildren() do
			if limb:IsA("BasePart") and limb.Name ~= "HumanoidRootPart" and limb.Size.Magnitude > 0.3 then
				local ghost = Instance.new("Part")
				ghost.Name = "WarriorAfterimage"
				ghost.Anchored = true
				ghost.CanCollide = false
				ghost.CanQuery = false
				ghost.CanTouch = false
				ghost.CastShadow = false
				ghost.Material = Enum.Material.SmoothPlastic
				ghost.Color = color(colorName)
				ghost.Size = limb.Size * spec.GhostScale
				ghost.CFrame = limb.CFrame + offset
				ghost.Transparency = spec.GhostTransparency + (k - 1) * spec.GhostFadeStep
				ghost.Parent = workspace.Terrain
				TweenService
					:Create(ghost, TweenInfo.new(ghostSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						Transparency = 1,
					})
					:Play()
				Debris:AddItem(ghost, ghostSeconds + Cfg.Budget.CleanupSlackSeconds)
			end
		end
	end
end

-- concept flipbooks (WarriorFlipbook) ----------------------------------------

local function feetOf(character: Model, root: BasePart): Vector3
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return root.Position - Vector3.yAxis * (if humanoid then humanoid.HipHeight + root.Size.Y / 2 else 2.5)
end

local function pivotOf(model: Instance?): BasePart?
	if typeof(model) ~= "Instance" or not model:IsA("Model") then
		return nil
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return model.PrimaryPart
end

local playStars: (attacker: Instance?) -> ()

-- A flipbook's Events at `at`: the concept's sounds (this action's budget), shake, light, the
-- parrier's dim pulse and the stun stars.
local function flipEvents(at: Vector3, owner: Model?, other: Instance?): Flipbook.OnEvent
	local budget = if owner then actionSounds[owner] else nil -- this effect's action, not a later one
	return function(event)
		if event.Sound then
			if owner and budget then
				local current = actionSounds[owner]
				actionSounds[owner] = budget
				playLayers({ event.Sound }, at, owner)
				actionSounds[owner] = current
			else
				playLayers({ event.Sound }, at, owner)
			end
		elseif event.Shake then
			shake(event.Shake, at)
		elseif event.Light then
			local holder = Instance.new("Attachment")
			holder.Name = "WarriorFlipbookLight"
			holder.Position = at
			holder.Parent = workspace.Terrain
			light(holder, event.Light)
			Debris:AddItem(holder, event.Light.Seconds / timeScale() + Cfg.Budget.CleanupSlackSeconds)
		elseif event.Pulse then
			if owner == Players.LocalPlayer.Character then
				pulse(event.Pulse) -- (the owner's own screen only: the parrier, the WB attacker)
			end
		elseif event.Invert then
			if owner == Players.LocalPlayer.Character then
				invertFrame(event.Invert.Frames) -- (the attacker's own screen only)
			end
		elseif event.Punch then
			if owner == Players.LocalPlayer.Character then
				punch(event.Punch) -- (the attacker's own screen only)
			end
		elseif event.Stop then
			if owner then
				CharacterAnimator.hitStop(owner, event.Stop) -- a heavier freeze on the big hit
			end
		elseif event.Stars then
			playStars(other)
		end
	end
end

-- Skyfall under the benchmark look: EnergyImpact (VFX library) owns the landing's screen layer, so
-- the WN2-based base drops its shake and light here (BenchmarkLookConfig.SkyfallDrops).
-- (only while a library binding really covers it: no binding = WarriorFX keeps its whole landing)
local function benchSkyfall(actionId: string): boolean
	return actionId == Bench.SkyfallAction and Bench.on() and Bindings.covers("Warrior", actionId)
end

-- The basic combo under the benchmark look: ThunderCut / ThunderFinisher (VFX library, bound On = "Hit")
-- draw the cut's bolt, flash, rings and sparks natively; the WB sheet then only keeps its clock, sounds and
-- the screen punch (no picture, no second shake or light). Combat overhaul benchmark, Orel 12-05.
local function benchCombo(actionId: string): boolean
	return Bench.on() and string.match(actionId, "^WarriorCombo%d+$") ~= nil and Bindings.covers("Warrior", actionId)
end

local function eventsFor(at: Vector3, owner: Model, actionId: string): Flipbook.OnEvent
	local events = flipEvents(at, owner, nil)
	if benchCombo(actionId) then
		return function(event)
			if event.Shake or event.Light or event.Pulse or event.Invert then
				return
			end
			events(event)
		end
	end
	if not benchSkyfall(actionId) then
		return events
	end
	local drops = Bench.SkyfallDrops
	return function(event)
		if (event.Shake and drops.Shake) or (event.Light and drops.Light) then
			return
		end
		events(event)
	end
end

-- WN6: the stun stars circling over the attacker's head, following him.
playStars = function(attacker: Instance?)
	local part = pivotOf(attacker)
	local name = FlipCfg.Stars
	if not part or not Flipbook.has(name) then
		return
	end
	local spec = FlipCfg.Effects[name]
	Flipbook.play(name, {
		at = part.Position + Vector3.yAxis * (FlipCfg.StarsUp * FlipCfg.KnightStuds),
		timeScale = timeScale(),
		loopFrom = spec.LoopFrom,
		seconds = spec.Seconds,
		follow = part,
	})
end

-- WN3: the held charge (Spin pick) at the feet, looping until the release or a cancel.
local charges: { [Model]: (() -> ())? } = setmetatable({}, { __mode = "k" }) :: any

stopCharge = function(character: Model)
	local stop = charges[character]
	if stop then
		charges[character] = nil
		stop()
	end
end

local function onChargeState(character: Model)
	local charging = character:GetAttribute(CombatConfig.ActionStateAttribute) == "Charging"
	if not charging then
		stopCharge(character)
		return
	end
	local name = Flipbook.chargeEffect()
	local root = character:FindFirstChild("HumanoidRootPart")
	if charges[character] or not name or kitOf(character) ~= "Warrior" or not WarriorFX.useNew() then
		return
	end
	if not root or not root:IsA("BasePart") then
		return
	end
	actionSounds[character] = { left = Cfg.Budget.SoundLayersPerAction, untilAt = os.clock() + 5 }
	local at = feetOf(character, root)
	charges[character] = Flipbook.play(name, {
		at = at,
		timeScale = timeScale(),
		loopFrom = FlipCfg.Effects[name].LoopFrom,
		follow = root,
		onEvent = flipEvents(at, character, nil),
	})
end

-- Where a flipbook goes: its anchor point (the impact on the target in front, the feet, the chest),
-- plus the feet and the flat facing.
local function flipAnchor(character: Model, flipName: string, flipRoot: BasePart): (Vector3, Vector3, Vector3)
	local spec = FlipCfg.Effects[flipName]
	local feet = feetOf(character, flipRoot)
	local flat = flipRoot.CFrame.LookVector * Vector3.new(1, 0, 1)
	local look = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
	local at = feet
	if spec.Anchor == "Impact" then
		local px = Flipbook.studsPerPx(flipName)
		at = feet + look * (FlipCfg.ImpactAheadPx * px) + Vector3.yAxis * (FlipCfg.ImpactUpPx * px)
		-- on the target when there is one in front (QUINN 3.12: straight ahead landed beside the dummy)
		local best = FlipCfg.TargetStuds
		for _, model in CollectionService:GetTagged(CombatConfig.Tag) do
			if model ~= character and model:IsA("Model") then
				local pivot = if model.PrimaryPart then model.PrimaryPart.Position else model:GetPivot().Position
				local offset = pivot - flipRoot.Position
				local distance = offset.Magnitude
				if distance < best and flat:Dot(offset) > 0 then
					best = distance
					at = pivot + Vector3.yAxis * FlipCfg.TargetChestUp
				end
			end
		end
	end
	if spec.Anchor == "Chest" then
		at = feet + Vector3.yAxis * (FlipCfg.KnightStuds * 0.5)
	end
	at += Vector3.yAxis * (spec.Up or 0)
	return at, feet, look
end

local function onStrike(character: Model, actionId: string)
	local swingName = recipesFor(actionId)
	if not swingName then
		return
	end
	if not Layers.legacyOff() then
		trailOn(character, swingName, true)
	end
	local swing = Cfg.Swings[swingName]
	local local_ = character == Players.LocalPlayer.Character
	local action = Actions.get(actionId)
	local budget: ActionSounds = {
		left = Cfg.Budget.SoundLayersPerAction,
		untilAt = os.clock() + (if action then action.Active + action.Recovery else 0.5) / timeScale() + 0.5,
	}
	actionSounds[character] = budget
	-- The approved concept's own frames (WarriorFlipbookConfig), when this action has sheets: they
	-- replace the hand-built swing and impact look.
	local flipped = false
	local flipName = if action then Flipbook.forAction(actionId, action.ComboNext == nil) else nil
	local flipRoot = character:FindFirstChild("HumanoidRootPart")
	local pre = prestarted[character]
	if action and action.ComboWindow then
		comboOpenUntil[character] = os.clock()
			+ (action.Active + action.Recovery + action.ComboWindow) / math.max(timeScale(), 1e-3)
	else
		comboOpenUntil[character] = nil
	end
	if pre and pre.actionId == actionId and pre.name == flipName then
		-- started with the clip's windup (onPhase 1): this is the clip's hit, the recorded hit lands now
		prestarted[character] = nil
		pre.sync.hitClock = os.clock()
		flipped = true
		-- (the benchmark's blade ribbon already runs: prestart() started it with the clip's windup)
	elseif flipName and flipRoot and flipRoot:IsA("BasePart") then
		if pre then -- another action's sheet still waiting for its hit: never two sheets (or takes)
			prestarted[character] = nil
			if not pre.sync.hitClock then
				pre.stop()
			end
		end
		local spec = FlipCfg.Effects[flipName]
		local at, feet, look = flipAnchor(character, flipName, flipRoot)
		stopCharge(character) -- (the Spin release takes over from the held charge)
		-- WN1 pilot (WarriorLayers): the cut from the picked system; the concept's frames then only
		-- keep the clock (sounds, shake, light) unless the Flipbook sample is picked.
		local cut = WN1_CUTS[flipName]
		local layered = cut ~= nil and Layers.enabled()
		local mirrored = Flipbook.goesLeft(flipRoot.Position, flipRoot.Position + look * 5)
		local stop = Flipbook.play(flipName, {
			at = at,
			look = look, -- (a Ground sheet lies on the floor along it)
			timeScale = timeScale(),
			mirrored = mirrored,
			onEvent = eventsFor(at, character, actionId),
			follow = if spec.Follow then flipRoot else nil, -- (WN4 rides the dash)
			hidden = (layered and Layers.wn1Slash() ~= "Flipbook") or benchCombo(actionId),
			-- a FromWindup sheet without its windup start (no clip here): from its hit, which is now
			startAt = if spec.FromWindup then spec.HitAt else nil,
		})
		flipped = stop ~= nil
		if flipped and not layered then
			-- the other systems' layers over this base flipbook (WarriorLayersConfig.Over)
			local dash = if action and action.Lunge then action.Lunge.Distance else 0
			Layers.over(flipName, {
				at = at,
				feet = feet,
				look = look,
				from = feet - look * dash,
				timeScale = timeScale(),
				-- (isLocal gates the grade: Skyfall under the benchmark look leaves it to EnergyImpact)
				isLocal = local_ and not (benchSkyfall(actionId) and Bench.SkyfallDrops.Post),
			})
		end
		if flipped and benchCombo(actionId) then
			bladeCut(character, WB_CUTS[flipName :: string] or 1, 0, 0.14 / timeScale()) -- (no windup start: the tail of the swing)
		end
		if layered and flipped then
			Layers.wn1(cut :: number, {
				feet = feet,
				look = look,
				impactAt = at,
				timeScale = timeScale(),
				mirrored = mirrored,
				isLocal = local_,
			})
		end
	end
	flipbookAction[character] = if flipped then actionId else nil
	if flipped then
		trailOn(character, swingName, false) -- (the concept has no blade trail)
		if flipName and FlipCfg.Effects[flipName].OwnSwingSound then
			swing = nil -- its own whoosh is in the flipbook's events (no recipe whoosh, no cast)
		end
	end
	if swing and not flipped and not Layers.legacyOff() then
		crescent(character, actionId, swing.Crescent)
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			smear(root, actionId, swing.Smear, swing.Crescent)
			whirlRing(root, swing.WhirlRing)
			lungeTrail(character, root, swing.Streak)
		end
	end
	local predicted = predictedAt -- (the server may chain Combo1 into 2 or 3: any cut counts)
	-- The local player heard the whoosh on input already (unless that was long ago, e.g. rejected):
	-- it still counts as this action's first layer.
	if swing and local_ and predicted and os.clock() - predicted < 1 then
		budget.left -= 1
	elseif swing then
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local sounds = playLayers({ swing.Sound }, root.Position, character)
			if logging() then
				print(
					`[WarriorFX] {actionId} swing ({swingName}): trail, {sounds} sounds (live {liveSounds}/{Cfg.Budget.SoundsAtOnce})`
				)
			end
		end
	end
	if swing and swing.Cast and not flipped and not Layers.legacyOff() and not LibraryBound("Warrior", actionId) then
		-- the cast at the Warrior's feet (the spin's ring, the roar, the landing)
		local root = character:FindFirstChild("HumanoidRootPart")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if root and root:IsA("BasePart") then
			local drop = if humanoid then humanoid.HipHeight + root.Size.Y / 2 else 2.5
			impact(swing.Cast, root.Position - Vector3.yAxis * drop, false, { attacker = character })
		end
	end
	if local_ then
		predictedAt = nil
		takeOnInput = nil
	end
end

local function hookMarker(character: Model, track: AnimationTrack)
	if markerHooked[track] then
		return
	end
	markerHooked[track] = true
	track:GetMarkerReachedSignal("Hit"):Connect(function()
		local current = currentAction[character]
		if current then
			currentAction[character] = nil -- once per strike, however many markers the clip has
			onStrike(character, current)
		end
	end)
end

-- The "Hit" marker drives the strike only when the clips that play carry it: ARI's v2 clips (uploaded
-- ids in WarriorClipIds_v2, or Studio's local KeyframeSequences). The legacy uploads have none, so a
-- live game on them strikes at the strike phase start (the same frame) instead.
local function markersOn(): boolean
	if not Cfg.HitMarkers or not AnimationConfig.UseWarriorClipsV2 then
		return false
	end
	local studioLocal = RunService:IsStudio()
		and AnimationConfig.StudioLocalClips
		and AnimationConfig.StudioPreferLocalClips
	return studioLocal or next(AnimationConfig.WarriorClipIds_v2) ~= nil
end

-- The combo plays #170's clips (no "Hit" marker; AnimationConfig.WarriorComboIds_v2_unused): it
-- strikes at the strike phase start, the same frame the marker would sit on.
local function markersFor(actionId: string): boolean
	return markersOn() and string.match(actionId, "^WarriorCombo%d+$") == nil
end

-- Phase 1 (the clip's windup starts): a FromWindup sheet starts so that its recorded hit falls on the
-- clip's hit (now + the action's Windup): at HitAt - Windup into the sheet, or after Windup - HitAt
-- when the windup is the longer one. It holds before its hit until onStrike (the clip's hit) syncs
-- it. Its windup take starts LeadSeconds before that hit, from its first sample (the local player's
-- may already have started on input, WarriorFX.predict).
local function prestart(character: Model, actionId: string)
	local action = Actions.get(actionId)
	local root = character:FindFirstChild("HumanoidRootPart")
	local name = if action then Flipbook.forAction(actionId, action.ComboNext == nil) else nil
	local spec = if name then FlipCfg.Effects[name] else nil
	if not action or not name or not spec or not spec.FromWindup or not root or not root:IsA("BasePart") then
		return
	end
	local old = prestarted[character]
	if old then
		prestarted[character] = nil
		if not old.sync.hitClock then
			old.stop()
		end
	end
	local windup = action.Windup or 0
	local sync: { hitClock: number? } = { hitClock = nil }
	local cancelled = false
	local stopSheet: (() -> ())? = nil
	local entry: Prestart
	local function startSheet()
		if cancelled then
			return
		end
		local at, _, look = flipAnchor(character, name, root)
		stopSheet = Flipbook.play(name, {
			at = at,
			look = look,
			timeScale = timeScale(),
			mirrored = Flipbook.goesLeft(root.Position, root.Position + look * 5),
			hidden = benchCombo(actionId),
			onEvent = eventsFor(at, character, actionId),
			startAt = math.max(0, spec.HitAt - windup),
			sync = sync,
		})
		if not stopSheet and prestarted[character] == entry then
			prestarted[character] = nil -- (no sheet: the strike plays its regular look)
		end
	end
	entry = {
		actionId = actionId,
		name = name,
		sync = sync,
		stop = function()
			cancelled = true
			if stopSheet then
				stopSheet()
			end
		end,
	}
	prestarted[character] = entry
	if benchCombo(actionId) then
		-- the blade's cut: from 0.2 s before the clip's hit until just after it, on the real blade
		local ts = timeScale()
		bladeCut(character, WB_CUTS[name] or 1, math.max(0, windup - 0.2 / ts), 0.26 / ts)
	end
	local delay = windup - spec.HitAt
	if delay > 0 then
		task.delay(delay, startSheet) -- (the clip's hit comes on real time)
	else
		startSheet()
	end
	local take = spec.Windup
	if not take then
		return
	end
	if character == Players.LocalPlayer.Character then
		local onInput = takeOnInput
		takeOnInput = nil
		if onInput and onInput.name == name and os.clock() - onInput.at < 1 then
			return -- (already playing since the press)
		end
	end
	local wait = windup - take.LeadSeconds
	if wait > 0 then
		task.delay(wait, function()
			if not cancelled then
				playLayers({ take.Sound }, root.Position, character)
			end
		end)
	else
		playLayers({ take.Sound }, root.Position, character) -- (late by -wait: never skipped into)
	end
end

local function onPhase(character: Model, actionId: string, phase: number, track: AnimationTrack?)
	if phase == 1 and track and WarriorFX.owns(character, actionId) then
		prestart(character, actionId)
	elseif phase == 0 then
		local pre = prestarted[character]
		if pre and not pre.sync.hitClock then -- (the clip stopped before its hit: a stun, a cancel)
			prestarted[character] = nil
			pre.stop()
		end
	end
	if phase == 1 and markersFor(actionId) and track and WarriorFX.owns(character, actionId) then
		-- Armed from the windup: a one-clip action can reach its marker before phase 2 is announced.
		trailOn(character, "", false)
		currentAction[character] = actionId
		hookMarker(character, track)
		return
	end
	if phase == 3 and markersFor(actionId) and currentAction[character] == actionId then
		-- The strike clip ended and its "Hit" marker never fired (a clip without one, e.g. a legacy
		-- upload): strike now, so the swing is late rather than missing.
		currentAction[character] = nil
		onStrike(character, actionId)
	end
	if phase ~= 2 then
		-- Windup, recovery, or the clip stopped early (0: stun, a cancel): no strike in progress, so no
		-- trail and no pending marker, whatever the flag says now.
		currentAction[character] = nil
		trailOn(character, "", false)
		return
	end
	if not track or not WarriorFX.owns(character, actionId) then
		return
	end
	-- With Cfg.HitMarkers on (ARI's clips carry a "Hit" marker at frame 0 of *_Strike) the marker
	-- drives the swing; without it the strike phase start is that same frame. Never both.
	if markersFor(actionId) then
		hookMarker(character, track) -- (armed at phase 1; a marker already passed has struck)
	else
		onStrike(character, actionId)
	end
end

-- No clip for this action on this client (the skills, an action with no clip for its pick, a far
-- rig): the server's ActionState drives the strike instead - "Active" is the strike, anything after
-- it ends it. Replicated state, not a client timer. One connection per Warrior character.
local pendingState: { [Model]: string } = setmetatable({}, { __mode = "k" }) :: any -- character -> actionId
local stateHooked: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function onStateChanged(character: Model)
	local state = character:GetAttribute(CombatConfig.ActionStateAttribute)
	local actionId = pendingState[character]
	if state == "Active" then
		if actionId then
			onStrike(character, actionId)
		end
	elseif state ~= "Windup" then
		if actionId then
			pendingState[character] = nil
			trailOn(character, "", false)
		end
	end
end

-- An action whose flipbook draws its own streak (HideTrails, the WN4 Lunge): every blade Trail on
-- the Warrior (WarriorTrail, Stormrend's BladeTrail) is off and cleared for the whole action, or the
-- dash stretches them into a line. Those that were on come back after it.
local trailMutes: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local trailsWereOn: { [Model]: { Trail } } = setmetatable({}, { __mode = "k" }) :: any

local function muteTrailsFor(character: Model, actionId: string)
	local action = Actions.get(actionId)
	local name = if action then Flipbook.forAction(actionId, action.ComboNext == nil) else nil
	if not action or not name or not FlipCfg.Effects[name].HideTrails then
		return
	end
	local stamp = (trailMutes[character] or 0) + 1
	trailMutes[character] = stamp
	local wasOn: { Trail } = trailsWereOn[character] or {} -- (a mute over a mute keeps the first list)
	trailsWereOn[character] = wasOn
	local function mute()
		for _, item in character:GetDescendants() do
			if item:IsA("Trail") then
				if item.Enabled and item.Name ~= "WarriorTrail" then
					table.insert(wasOn, item)
				end
				item.Enabled = false
				item:Clear()
			end
		end
	end
	mute()
	local seconds = (action.Windup + action.Active + action.Recovery) / timeScale()
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		-- (held off every frame: another script may enable one mid-dash)
		if trailMutes[character] ~= stamp or os.clock() - started >= seconds or not character.Parent then
			connection:Disconnect()
			if trailMutes[character] == stamp then
				trailMutes[character] = nil
				trailsWereOn[character] = nil
				for _, trail in wasOn do
					if trail.Parent then
						trail.Enabled = true
					end
				end
			end
			return
		end
		for _, item in character:GetDescendants() do
			if item:IsA("Trail") and item.Enabled then
				item.Enabled = false
				item:Clear()
			end
		end
	end)
end

local function onAttackStarted(payload: { [string]: any })
	local attacker, actionId = payload.attacker, payload.actionId
	if typeof(attacker) == "Instance" and attacker:IsA("Model") then
		pendingState[attacker] = nil -- any new action ends the last one's pending strike
	end
	if not WarriorFX.owns(attacker, actionId) then
		return
	end
	local character = attacker :: Model
	muteTrailsFor(character, actionId)
	if clipPlays(character, actionId) then
		pendingState[character] = nil -- the clip's phases drive this one
		return
	end
	pendingState[character] = actionId
	if not stateHooked[character] then
		stateHooked[character] = true
		character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
			onStateChanged(character)
		end)
	end
	if character:GetAttribute(CombatConfig.ActionStateAttribute) == "Active" then
		onStrike(character, actionId) -- the windup was 0 or the state arrived first
	end
end

-- Called by CombatInput right when the local player presses an attack (prediction, the brief).
function WarriorFX.predict(actionId: string)
	local character = Players.LocalPlayer.Character
	local swingName = recipesFor(actionId)
	if not character or not swingName or not WarriorFX.owns(character, actionId) then
		return
	end
	local swing = Cfg.Swings[swingName]
	local root = character:FindFirstChild("HumanoidRootPart")
	local action = Actions.get(actionId)
	local flipName = if action then Flipbook.forAction(actionId, action.ComboNext == nil) else nil
	-- A fresh press (no combo cut open) is cut 1: a windup take that must start earlier than the
	-- action's windup allows (LeadSeconds > Windup) starts now, on input, from its first sample.
	local spec = if flipName then FlipCfg.Effects[flipName] else nil
	local take = if spec and spec.FromWindup then spec.Windup else nil
	local open = comboOpenUntil[character]
	if
		take
		and action
		and (open == nil or os.clock() > open)
		and (action.Windup or 0) < take.LeadSeconds
		and root
		and root:IsA("BasePart")
	then
		takeOnInput = { name = flipName :: string, at = os.clock() }
		playLayers({ take.Sound }, root.Position, character)
	end
	if spec and spec.OwnSwingSound then
		return -- the concept flipbook plays its own whoosh at the strike
	end
	if swing and root and root:IsA("BasePart") then
		predictedAt = os.clock()
		playLayers({ swing.Sound }, root.Position)
	end
end

-- events --------------------------------------------------------------------------

-- The concept flipbook this action plays (decided by the action alone, so a Hit that arrives
-- before the strike does not draw the hand-built impact under it).
local function flipbookFor(actionId: unknown): string?
	if type(actionId) ~= "string" or not WarriorFX.useNew() then
		return nil
	end
	local action = Actions.get(actionId)
	return if action then Flipbook.forAction(actionId, action.ComboNext == nil) else nil
end

local function onHit(payload: { [string]: any })
	local hitPos = payload.hitPos
	if
		payload.lingering == true
		and kitOf(payload.target) == "Warrior"
		and WarriorFX.useNew()
		and not WarriorFX.owns(payload.attacker, payload.actionId)
	then
		hitFlash(Cfg.Impacts.TakenTick.HitFlash, payload.target) -- a damage tick: the flash only
		return
	end
	if not WarriorFX.ownsHit(payload) then
		return
	end
	if payload.hitType == "blocked" then
		return -- the block already played on "Guarded" (also when a barrier then took the rest to 0)
	end
	if not WarriorFX.owns(payload.attacker, payload.actionId) then
		-- a hit the Warrior TAKES (not his own blow): the new "Taken" effect, pulse on his screen only
		local target = payload.target :: Model
		HeroPose.atImpact(payload, function() -- with the attacker's blade, as the generic flash was
			impact(
				"Taken",
				hitPos,
				target == Players.LocalPlayer.Character,
				{ attacker = payload.attacker, target = target }
			)
		end)
		return
	end
	local _, impactName = recipesFor(payload.actionId)
	local recipe = if payload.hitType == "crit" then "Heavy" else impactName
	if LibraryBound("Warrior", payload.actionId) then
		recipe = nil -- the library effect is this action's impact (crits too)
	end
	local attacker = payload.attacker
	if
		recipe
		and typeof(attacker) == "Instance"
		and attacker:IsA("Model")
		and (flipbookAction[attacker] == payload.actionId or flipbookFor(payload.actionId) ~= nil)
	then
		-- the concept flipbook already draws this hit (and plays its sound): only the target's flash
		local spec = Cfg.Impacts[recipe]
		hitFlash(if spec then spec.HitFlash else nil, payload.target)
		return
	end
	if recipe and typeof(hitPos) == "Vector3" and Flipbook.has(FlipCfg.Hit) then
		-- WN2: the concept's hit, on every other Warrior hit (the action keeps its own swing)
		local owner = if typeof(attacker) == "Instance" and attacker:IsA("Model") then attacker else nil
		Flipbook.play(FlipCfg.Hit, { at = hitPos, timeScale = timeScale(), onEvent = flipEvents(hitPos, owner, nil) })
		Layers.over(FlipCfg.Hit, {
			at = hitPos,
			timeScale = timeScale(),
			isLocal = owner ~= nil and owner == Players.LocalPlayer.Character,
		})
		local spec = Cfg.Impacts[recipe]
		hitFlash(if spec then spec.HitFlash else nil, payload.target)
		return
	end
	if recipe and not Layers.legacyOff() then
		impact(recipe, hitPos, false, { attacker = payload.attacker, target = payload.target })
	elseif recipe then
		local spec = Cfg.Impacts[recipe] -- no flipbook loaded: at least the target's flash
		hitFlash(if spec then spec.HitFlash else nil, payload.target)
	end
end

-- A guard took a hit (GuardService, at the guard's decision): a Warrior's guard, or any guard an
-- owned Warrior cut hit. Plays even when nothing got through and no "Hit" follows.
local guardCentreOf: (character: Model, root: BasePart) -> Vector3

local function onGuarded(payload: { [string]: any })
	local guard = pivotOf(payload.target)
	local hitter = pivotOf(payload.attacker)
	if kitOf(payload.target) == "Warrior" and WarriorFX.useNew() and guard and Flipbook.has(FlipCfg.Blocked) then
		-- WN5: what one blocked hit adds to the bubble, on the attacker's side: the sheet's struck
		-- point (HitPx) sits on the rim facing the attacker, drawn over the bubble.
		local target = payload.target :: Model
		local name = FlipCfg.Blocked
		local spec = FlipCfg.Effects[name]
		local px = Flipbook.studsPerPx(name)
		local centre = guardCentreOf(target, guard)
		local toward = if hitter then (hitter.Position - guard.Position) * Vector3.new(1, 0, 1) else Vector3.zero
		local dir = if toward.Magnitude > 0.01 then toward.Unit else guard.CFrame.LookVector
		local hitPx = spec.HitPx or spec.AnchorPx
		local at = centre
			+ dir * (math.abs(hitPx[1] - spec.AnchorPx[1]) * px)
			+ Vector3.yAxis * ((spec.AnchorPx[2] - hitPx[2]) * px)
		actionSounds[target] = { left = Cfg.Budget.SoundLayersPerAction, untilAt = os.clock() + 1 }
		Flipbook.play(name, {
			at = at,
			anchorPx = hitPx,
			nearer = FlipCfg.BlockedNearer,
			timeScale = timeScale(),
			mirrored = hitter ~= nil and Flipbook.goesLeft(guard.Position, hitter.Position),
			follow = guard,
			onEvent = flipEvents(at, target, nil),
		})
		Layers.over(name, { at = at, timeScale = timeScale(), isLocal = false })
		return
	end
	if WarriorFX.ownsHit(payload) then
		if Layers.legacyOff() then
			-- a Warrior cut on someone else's guard: the concept's hit frames (no pre-toolkit recipe)
			if typeof(payload.hitPos) == "Vector3" and Flipbook.has(FlipCfg.Hit) then
				Flipbook.play(FlipCfg.Hit, { at = payload.hitPos, timeScale = timeScale() })
			end
			return
		end
		impact("Blocked", payload.hitPos, false, { attacker = payload.attacker, target = payload.target })
	end
end

-- Studio QA counter (the parry flash is pooled, so new instances can't be counted): the local player's
-- DebugWarriorParryFx attribute counts every Warrior parry effect this client played, plus a line.
local function countParryFx(path: string)
	if not RunService:IsStudio() then
		return
	end
	local player = Players.LocalPlayer
	local n = (tonumber(player:GetAttribute("DebugWarriorParryFx")) or 0) + 1
	player:SetAttribute("DebugWarriorParryFx", n)
	print(`[WarriorFX] parry fx #{n} ({path})`)
end

local function onParried(payload: { [string]: any })
	local target, hitPos = payload.target, payload.hitPos
	if typeof(hitPos) ~= "Vector3" or kitOf(target) ~= "Warrior" or not WarriorFX.useNew() then
		return
	end
	local parrier = pivotOf(target)
	local hitter = pivotOf(payload.attacker)
	if parrier and Flipbook.has(FlipCfg.Parry) then
		-- WN6: dim, X, star ring and sparks between the two, then the stars over the attacker
		local name = FlipCfg.Parry
		local px = Flipbook.studsPerPx(name)
		local toward = if hitter then (hitter.Position - parrier.Position) * Vector3.new(1, 0, 1) else Vector3.zero
		local dir = if toward.Magnitude > 0.01 then toward.Unit else parrier.CFrame.LookVector
		local at = feetOf(target :: Model, parrier)
			+ dir * (FlipCfg.ParryAheadPx * px)
			+ Vector3.yAxis * (FlipCfg.ParryUpPx * px)
		actionSounds[target :: Model] = { left = Cfg.Budget.SoundLayersPerAction, untilAt = os.clock() + 2 }
		Flipbook.play(name, {
			at = at,
			timeScale = timeScale(),
			mirrored = hitter ~= nil and Flipbook.goesLeft(parrier.Position, hitter.Position),
			onEvent = flipEvents(at, target :: Model, payload.attacker),
		})
		Layers.over(name, { at = at, timeScale = timeScale(), isLocal = false })
		local spec = Cfg.Impacts.Parried
		hitFlash(if spec then spec.HitFlash else nil, payload.attacker)
		countParryFx("flipbook")
		return
	end
	if not Layers.legacyOff() then
		impact(
			"Parried",
			hitPos,
			target == Players.LocalPlayer.Character,
			{ attacker = payload.attacker, target = target }
		)
		countParryFx("legacy")
	end
end

-- WN5, the guard bubble: while a Warrior's ActionState is "Guarding", a dark sphere with a red
-- force-field skin, welded to him (client only, no collision, no queries). Gone when the guard drops.
local bubbles: { [Model]: { BasePart } } = setmetatable({}, { __mode = "k" }) :: any

local function bubblePart(root: BasePart, colorName: string, material: Enum.Material, transparency: number): BasePart
	local part = Instance.new("Part")
	part.Name = "WarriorGuardBubble"
	part.Shape = Enum.PartType.Ball
	part.Material = material
	part.Color = color(colorName)
	part.Transparency = transparency
	part.Size = Vector3.one
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = root.CFrame
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
	part.Parent = root.Parent
	local size = Cfg.Guard.Radius * 2
	TweenService:Create(part, TweenInfo.new(Cfg.Guard.GrowSeconds / timeScale(), Enum.EasingStyle.Back), {
		Size = Vector3.new(size, size, size),
	}):Play()
	return part
end

-- WN5 from the concept's frames: the bubble grows, holds while guarding, and shrinks away.
local guardFlips: { [Model]: (() -> ())? } = setmetatable({}, { __mode = "k" }) :: any

guardCentreOf = function(character: Model, root: BasePart): Vector3
	return feetOf(character, root) + Vector3.yAxis * (FlipCfg.GuardCentreUp * FlipCfg.KnightStuds)
end

local function guardFlipbook(character: Model, on: boolean): boolean
	local name = FlipCfg.Guard
	local spec = FlipCfg.Effects[name]
	local root = character:FindFirstChild("HumanoidRootPart")
	if not Flipbook.has(name) or not root or not root:IsA("BasePart") then
		return false
	end
	local running = guardFlips[character]
	if on and not running then
		local at = guardCentreOf(character, root)
		actionSounds[character] = { left = Cfg.Budget.SoundLayersPerAction, untilAt = os.clock() + 1 }
		guardFlips[character] = Flipbook.play(name, {
			at = at,
			timeScale = timeScale(),
			last = spec.Raise[2],
			loopFrom = spec.Raise[2],
			follow = root,
			onEvent = flipEvents(at, character, nil),
		})
	elseif not on and running then
		guardFlips[character] = nil
		running()
		Flipbook.play(name, {
			at = guardCentreOf(character, root),
			timeScale = timeScale(),
			first = spec.Drop[1],
			last = spec.Drop[2],
			follow = root,
		})
	end
	return true
end

local function onGuardState(character: Model)
	local state = character:GetAttribute(CombatConfig.ActionStateAttribute)
	local on = state == "Guarding" and kitOf(character) == "Warrior" and WarriorFX.useNew()
	if guardFlipbook(character, on) then
		return
	end
	local existing = bubbles[character]
	if not on then
		if existing then
			bubbles[character] = nil
			for _, part in existing do
				part:Destroy()
			end
		end
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if existing or not root or not root:IsA("BasePart") or Layers.legacyOff() then
		return
	end
	local guard = Cfg.Guard
	local inner = bubblePart(root, guard.Inner, Enum.Material.SmoothPlastic, guard.InnerTransparency)
	local hex = Cfg.Textures[guard.InnerTexture or ""] or ""
	if hex ~= "" then
		-- the hex cells (WN5): a textured sphere mesh, tinted, fitted to the part as it grows
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.TextureId = hex
		mesh.VertexColor = Vector3.new(inner.Color.R, inner.Color.G, inner.Color.B)
		mesh.Parent = inner
	end
	bubbles[character] = {
		inner,
		bubblePart(root, guard.Skin, Enum.Material.ForceField, guard.SkinTransparency),
	}
	playLayers({ guard.Sound }, root.Position)
end

local function watchGuard(player: Player)
	local function hook(character: Model)
		character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
			onGuardState(character)
			onChargeState(character)
		end)
	end
	if player.Character then
		hook(player.Character)
	end
	player.CharacterAdded:Connect(hook)
end

-- Studio harness: plays a recipe in front of the camera without a server round trip.
function WarriorFX.preview(recipeName: string, at: Vector3): (number, number, number)
	return impact(recipeName, at, recipeName == "Parried")
end

function WarriorFX.start()
	if WarriorFX.useNew() then
		for key, list in Cfg.Sounds do
			if #list == 0 and not (Cfg.UsePlaceholderSounds and Cfg.SoundPlaceholders[key]) then
				warn(`[WarriorFX] no sound ids for "{key}" yet: that layer is silent (the legacy one is off)`)
			end
		end
	end
	task.spawn(loadMeshes) -- (yields: the templates arrive a moment after start)
	-- the concept sheets load once the new effects are on (at start, or when Studio's demo turns them on)
	local function preloadSheets()
		if WarriorFX.useNew() then
			task.spawn(Flipbook.preload) -- (once; keeps every sheet resident)
		end
	end
	ReplicatedStorage:GetAttributeChangedSignal(USE_NEW_ATTRIBUTE):Connect(preloadSheets)
	preloadSheets()
	task.spawn(function()
		local list: { Instance } = {}
		for _, key in FlipCfg.PreloadSounds do
			for _, id in (Cfg.Sounds :: any)[key] or {} do
				local sound = Instance.new("Sound")
				sound.SoundId = id
				sound.Parent = SoundService -- (kept: the content stays resident)
				table.insert(list, sound)
			end
		end
		if #list > 0 then
			game:GetService("ContentProvider"):PreloadAsync(list)
		end
	end)
	-- Studio demo ("/dbg wfx demo"): the music low under the effects while it is on (Orel 3.12: the
	-- music drowned the demo). The SoundGroup only; the player's saved music setting is untouched.
	local function demoMusic()
		local group = SoundService:FindFirstChild("Music")
		if not RunService:IsStudio() or not group or not group:IsA("SoundGroup") then
			return
		end
		if ReplicatedStorage:GetAttribute(DEMO_ATTRIBUTE) == true then
			if group:GetAttribute("DemoSavedVolume") == nil then
				group:SetAttribute("DemoSavedVolume", group.Volume)
			end
			group.Volume = Cfg.DemoMusicVolume
		else
			local saved = group:GetAttribute("DemoSavedVolume")
			if type(saved) == "number" then
				group.Volume = saved
				group:SetAttribute("DemoSavedVolume", nil)
			end
		end
	end
	ReplicatedStorage:GetAttributeChangedSignal(DEMO_ATTRIBUTE):Connect(demoMusic)
	demoMusic()
	for _, player in Players:GetPlayers() do
		watchGuard(player)
	end
	Players.PlayerAdded:Connect(watchGuard)
	CharacterAnimator.onPhase(onPhase)
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "Hit" then
			onHit(payload)
		elseif kind == "AttackStarted" then
			onAttackStarted(payload)
		elseif kind == "Guarded" then
			onGuarded(payload)
		elseif kind == "Parried" then
			onParried(payload)
		end
	end)
end

return WarriorFX
