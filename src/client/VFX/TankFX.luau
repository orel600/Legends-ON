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
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cfg = require(ReplicatedStorage.Shared.Config.TankFXConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ClassSkillConfig = require(ReplicatedStorage.Shared.Config.ClassSkillConfig)
local FlipCfg = require(ReplicatedStorage.Shared.Config.TankFlipbookConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local TankKitConfig = require(ReplicatedStorage.Shared.Config.TankKitConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local CharacterAnimator = require(script.Parent.Parent.CharacterAnimator)
local SampleFlipbook = require(script.Parent.SampleFlipbook)

type Wrap = Cfg.Wrap

local TankFX = {}

local folder: Folder? = nil
local liveParticles = 0
local liveLights = 0
local lastStrike: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local pending: { [Model]: string } = setmetatable({}, { __mode = "k" }) :: any
local stateHooked: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local soundLed: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- when the lead clip started
local smallSounded: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- last per-swing hit clip
local rodTrails: { [Model]: { Trail } } = setmetatable({}, { __mode = "k" }) :: any
local shake = { amount = 0, zoom = 0, baseFov = nil :: number? }
-- while a recorded sample (TankFlipbookConfig) plays for a Tank, its hand-built shapes stay off
-- (per character: which action's recording, until when, and how to stop it when the next one starts)
type FlipState = { key: string, untilAt: number, stop: (() -> ())?, sync: { hitClock: number? }, held: boolean? }
local flips: { [Model]: FlipState } = setmetatable({}, { __mode = "k" }) :: any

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
	if not Cfg.Enabled or payload.lingering == true or typeof(payload.hitPos) ~= "Vector3" then
		return false
	end
	if TankFX.owns(payload.attacker, payload.actionId) or payload.actionId == Cfg.CounterAction then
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

-- The recorded sample (TankFlipbookConfig): is `name` uploaded, and is one playing for `character`?
local function flipSpec(name: string?): any
	local spec = if name and FlipCfg.Enabled then FlipCfg.Effects[name] else nil
	return if SampleFlipbook.ready(spec) then spec else nil
end

-- `name`'s look split into its air half (the billboard) and its floor layers lying flat on the floor
-- (Orel 12-04: TankFlipbookConfig.Split), once both halves are uploaded; else `spec` whole, no floor.
local function splitFor(name: string, spec: any, at: Vector3, flat: Vector3): (any, SampleFlipbook.Ground?)
	local split = FlipCfg.Split[name]
	local airSpec = if split then flipSpec(split.Air) else nil
	local groundSpec = if split then flipSpec(split.Ground) else nil
	if not split or not airSpec or not groundSpec then
		return spec, nil
	end
	return airSpec,
		{ name = split.Ground, spec = groundSpec, at = at, look = flat, turnDegrees = FlipCfg.GroundTurnDegrees }
end

-- Is `key`'s recording (an action id, or a reaction name) playing for `character`?
local function flipping(character: Instance?, key: string?): boolean
	if typeof(character) ~= "Instance" or not character:IsA("Model") then
		return false
	end
	local state = flips[character]
	return state ~= nil and state.key == key and state.untilAt > os.clock()
end

-- The look's white invert frames on this screen (TankFlipbookConfig.Invert), `frames` at its Fps.
-- Removed on the render step, so a 2-frame flash stays 2 frames.
local function invertFrames(frames: number)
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
	local endsAt = os.clock() + frames / spec.Fps
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		if os.clock() >= endsAt or not effect.Parent then
			connection:Disconnect()
			effect:Destroy()
		end
	end)
end

-- Is `character` under an Iron Bulwark shield (ClassSkillService's SkillShield points)?
local function shielded(character: Model): boolean
	local points = character:GetAttribute(ClassSkillConfig.ShieldAttribute)
	return type(points) == "number" and points > 0
end

-- Heroes whose shield look is held right now (one held look each: the cast's, or the watcher's).
local shieldHeld: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function holdingShield(character: Model): boolean
	local still = shielded(character)
	shieldHeld[character] = if still then true else nil
	return still
end

-- Plays `name` at `character`'s feet, so its recorded hit lands `untilHit` seconds from now (a
-- windup longer than the sheet's lead waits the difference). Facing the screen's left: the mirrored
-- sheets. `key` marks whose recording it is (flipping). Returns false when it is not uploaded.
local function playFlip(character: Model, key: string, name: string?, untilHit: number, facing: Vector3?): boolean
	local spec = flipSpec(name)
	local root = rootOf(character)
	if not spec or not root or not name then
		return false
	end
	local look = facing or root.CFrame.LookVector
	local flat = look * Vector3.new(1, 0, 1)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
	local first = SampleFlipbook.firstFor(spec, untilHit)
	local wait = math.max(0, untilHit - (spec.HitAt or 0))
	-- a held look (the Bulwark: its shield's rune circle and pillars) loops while the shield is up
	local hold = if spec.Hold then { from = spec.Hold[1], to = spec.Hold[2] } else nil
	local old = flips[character]
	if old and old.stop and old.key ~= key and not old.held then
		old.stop() -- (the next move takes over; a held shield stays up until the shield ends)
	end
	local sync: { hitClock: number? } =
		{ hitClock = if untilHit <= FlipCfg.ReactLead then os.clock() + untilHit else nil }
	local state: FlipState = {
		key = key,
		untilAt = os.clock() + wait + (spec.Frames - first) / spec.Fps + FlipCfg.MaxHoldSeconds,
		sync = sync,
		held = hold ~= nil,
	}
	flips[character] = state
	local function go()
		if flips[character] ~= state or not root.Parent then
			return
		end
		local at = ground(root.Position)
		local shown, floorLayer = splitFor(name, spec, at, flat)
		state.stop = SampleFlipbook.play(name, shown, {
			at = at,
			knightStuds = FlipCfg.KnightStuds,
			maxDistance = FlipCfg.MaxDistance,
			timeScale = 1,
			mirrored = SampleFlipbook.goesLeft(root.Position, root.Position + flat * 5),
			first = first,
			sync = sync,
			maxHold = FlipCfg.MaxHoldSeconds,
			loop = hold,
			holding = if hold
				then function()
					return holdingShield(character)
				end
				else nil,
			follow = if hold then root else nil,
			ground = floorLayer,
			onStop = if hold
				then function()
					shieldHeld[character] = nil -- ended (early or not): the watcher may show it again
				end
				else nil,
			onEvent = function(event)
				-- the invert on the Tank's own screen only, as the Warrior's (WarriorFX invertFrame)
				if type(event.Invert) == "number" and character == Players.LocalPlayer.Character then
					invertFrames(event.Invert)
				end
			end,
		})
		if hold and state.stop then
			shieldHeld[character] = true -- (the shield watcher adds no second look)
		end
	end
	if wait > 0 then
		task.delay(wait, go)
	else
		go()
	end
	return true
end

-- The clip's hit for `key`'s recording (CharacterAnimator phase 2, or the server's Active when no clip
-- plays it): from now on the recorded hit is now. Once.
local function flipHit(character: Model, key: string)
	local state = flips[character]
	if state and state.key == key and state.sync.hitClock == nil then
		state.sync.hitClock = os.clock()
	end
end

local function tween(instance: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	local t = TweenService:Create(
		instance,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		goal
	)
	t:Play()
	return t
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

-- PARTICLES ----------------------------------------------------------------------------------------

type Burst = {
	count: number,
	color: Color3,
	texture: string,
	size: NumberSequence,
	life: NumberRange,
	speed: NumberRange,
	spread: number?,
	direction: Vector3?,
	accel: Vector3?,
	drag: number?,
	light: number?, -- LightEmission (0 for the black cores)
	transparency: NumberSequence?,
	flipbook: boolean?,
	rotSpeed: NumberRange?,
}

local function emit(at: Vector3, spec: Burst, scale: number)
	local n = math.floor(spec.count * scale + 0.5)
	if n <= 0 or liveParticles + n > Cfg.Budget.Live then
		return
	end
	local holder = anchoredPart(Enum.PartType.Block, Vector3.one * 0.1, CFrame.new(at), Color3.new(), false)
	holder.Transparency = 1
	local dir = spec.direction or Vector3.yAxis
	if dir.Magnitude > 0.01 and math.abs(dir.Unit.Y) < 0.98 then
		holder.CFrame = CFrame.lookAt(at, at + dir) * CFrame.Angles(-math.pi / 2, 0, 0)
	elseif dir.Y < 0 then
		holder.CFrame = CFrame.new(at) * CFrame.Angles(math.pi, 0, 0)
	end
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = spec.texture
	e.Color = ColorSequence.new(spec.color)
	e.Size = spec.size
	e.Lifetime = spec.life
	e.Speed = spec.speed
	e.SpreadAngle = Vector2.new(spec.spread or 180, spec.spread or 180)
	e.Acceleration = spec.accel or Vector3.zero
	e.Drag = spec.drag or 0
	e.LightEmission = spec.light or 1
	e.LightInfluence = 0
	e.Transparency = spec.transparency
		or NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.7, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = spec.rotSpeed or NumberRange.new(-60, 60)
	if spec.flipbook then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	e.Parent = holder
	e:Emit(n)
	liveParticles += n
	local life = spec.life.Max + 0.2
	task.delay(life, function()
		liveParticles -= n
	end)
	Debris:AddItem(holder, life)
end

local function seq(a: number, b: number): NumberSequence
	return NumberSequence.new(a, b)
end

local SPARK = Cfg.FallbackTextures.Sparkle

local function runeTex(): (string, boolean)
	if Cfg.Textures.Runes > 0 then
		return `rbxassetid://{Cfg.Textures.Runes}`, true
	end
	return SPARK, false
end

local function smokeTex(): (string, boolean)
	if Cfg.Textures.Smoke > 0 then
		return `rbxassetid://{Cfg.Textures.Smoke}`, true
	end
	return Cfg.FallbackTextures.Smoke, false
end

-- MESH + TWEEN: black cores wrapped in colour ----------------------------------------------------------

local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- a Cylinder lies along X: stand its axis up

-- A shockwave disc: a coloured neon disc with a black disc over its centre, so only a coloured rim
-- shows (fx3d ring() + its dark twin). Grows from r0 to r1 and fades over `seconds`.
local function darkRing(at: Vector3, r0: number, r1: number, seconds: number, wrap: Wrap, normal: Vector3?)
	local base = if normal
		then CFrame.lookAt(at, at + normal) * CFrame.Angles(0, math.pi / 2, 0)
		else CFrame.new(at) * FLAT
	local rim = anchoredPart(Enum.PartType.Cylinder, Vector3.new(0.06, r0 * 2, r0 * 2), base, wrap.Main, true)
	rim.Transparency = 0.1
	local core = anchoredPart(
		Enum.PartType.Cylinder,
		Vector3.new(0.08, r0 * 1.7, r0 * 1.7),
		base * CFrame.new(0.02, 0, 0),
		Cfg.Black,
		false
	)
	core.Transparency = 0.05
	tween(rim, seconds, { Size = Vector3.new(0.06, r1 * 2, r1 * 2), Transparency = 1 }, Enum.EasingStyle.Cubic)
	tween(core, seconds, { Size = Vector3.new(0.08, r1 * 1.7, r1 * 1.7), Transparency = 1 }, Enum.EasingStyle.Cubic)
	Debris:AddItem(rim, seconds + 0.1)
	Debris:AddItem(core, seconds + 0.1)
end

-- A black orb with a glowing rim (fx3d darkCore(), the sphere with core=1).
local function darkOrb(at: Vector3, size: number, seconds: number, wrap: Wrap)
	local halo = anchoredPart(Enum.PartType.Ball, Vector3.one * size * 0.4, CFrame.new(at), wrap.Main, true)
	halo.Transparency = 0.35
	local core = anchoredPart(Enum.PartType.Ball, Vector3.one * size * 0.33, CFrame.new(at), Cfg.Black, false)
	local grow = seconds * 0.45
	tween(halo, grow, { Size = Vector3.one * size }, Enum.EasingStyle.Cubic)
	tween(core, grow, { Size = Vector3.one * size * 0.84 }, Enum.EasingStyle.Cubic)
	task.delay(grow, function()
		if halo.Parent then
			tween(halo, seconds - grow, { Transparency = 1, Size = Vector3.one * size * 1.1 })
			tween(core, seconds - grow, { Transparency = 1, Size = Vector3.one * size * 0.3 })
		end
	end)
	Debris:AddItem(halo, seconds + 0.1)
	Debris:AddItem(core, seconds + 0.1)
end

-- A light pillar with a black core (fx3d pillar() pair: wide coloured + thin core, here black).
local function pillar(at: Vector3, radius: number, height: number, seconds: number, wrap: Wrap)
	local function column(r: number, color: Color3, neon: boolean, transparency: number): Part
		local p = anchoredPart(
			Enum.PartType.Cylinder,
			Vector3.new(0.2, r * 2, r * 2),
			CFrame.new(at + Vector3.yAxis * 0.1) * FLAT,
			color,
			neon
		)
		p.Transparency = transparency
		local rise = seconds * 0.3
		tween(
			p,
			rise,
			{ Size = Vector3.new(height, r * 2, r * 2), CFrame = CFrame.new(at + Vector3.yAxis * height / 2) * FLAT }
		)
		task.delay(rise, function()
			if p.Parent then
				tween(p, seconds - rise, { Transparency = 1, Size = Vector3.new(height * 1.1, r * 0.6, r * 0.6) })
			end
		end)
		Debris:AddItem(p, seconds + 0.1)
		return p
	end
	column(radius, wrap.Main, true, 0.35)
	column(radius * 0.5, Cfg.Black, false, 0.1)
end

-- The rune circle on a surface (SurfaceGui image, so it glows and blooms); without the texture, a
-- black disc in a coloured rim. Shrinks from r0 to r1, spins, holds, then fades.
local function runeCircle(
	at: Vector3,
	r0: number,
	r1: number,
	seconds: number,
	wrap: Wrap,
	spin: number,
	normal: Vector3?
)
	if Cfg.Textures.RuneCircle <= 0 then
		darkRing(at, r0, r1, seconds, wrap, normal)
		return
	end
	local base = if normal then CFrame.lookAt(at, at + normal) else CFrame.new(at) * CFrame.Angles(-math.pi / 2, 0, 0)
	local p = anchoredPart(Enum.PartType.Block, Vector3.new(r0 * 2, r0 * 2, 0.05), base, Color3.new(), false)
	p.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Face = if normal then Enum.NormalId.Front else Enum.NormalId.Back
	gui.LightInfluence = 0
	gui.Brightness = Cfg.Clean.RuneBrightness
	gui.CanvasSize = Vector2.new(256, 256)
	gui.Parent = p
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.Image = `rbxassetid://{Cfg.Textures.RuneCircle}`
	img.ImageColor3 = wrap.Main
	img.Parent = gui
	tween(p, 0.2, { Size = Vector3.new(r1 * 2, r1 * 2, 0.05) }, Enum.EasingStyle.Cubic)
	tween(img, seconds, { Rotation = spin * 360 / (2 * math.pi) * seconds }, Enum.EasingStyle.Linear)
	task.delay(seconds * 0.6, function()
		if img.Parent then
			tween(img, seconds * 0.4, { ImageTransparency = 1 })
		end
	end)
	Debris:AddItem(p, seconds + 0.1)
end

-- Rock shards thrown out (dark, neon edge = the rim).
local function shards(at: Vector3, count: number, speed: number, wrap: Wrap)
	for i = 1, count do
		local a = (i / count) * math.pi * 2 + math.random() * 0.6
		local s = 0.25 + math.random() * 0.35
		local p = anchoredPart(
			Enum.PartType.Block,
			Vector3.one * s,
			CFrame.new(at) * CFrame.Angles(a, a * 2, a),
			Cfg.Black,
			false
		)
		local edge = Instance.new("SelectionBox")
		edge.Adornee = p
		edge.LineThickness = 0.03
		edge.Color3 = wrap.Main
		edge.SurfaceTransparency = 1
		edge.Parent = p
		local out = Vector3.new(math.cos(a), 0, math.sin(a)) * speed * (0.6 + math.random() * 0.5)
		local up = 2 + math.random() * 3
		local t = 0.55 + math.random() * 0.25
		tween(p, t * 0.5, { CFrame = CFrame.new(at + out * 0.5 + Vector3.yAxis * up) * CFrame.Angles(a * 3, a, 0) })
		task.delay(t * 0.5, function()
			if p.Parent then
				tween(p, t * 0.5, {
					CFrame = CFrame.new(ground(at + out)) * CFrame.Angles(a * 5, a * 2, 0),
					Transparency = 0.6,
				}, Enum.EasingStyle.Quad)
			end
		end)
		Debris:AddItem(p, t + 0.6)
	end
end

-- TRAILS / BEAMS --------------------------------------------------------------------------------------

-- A beam between two points with its black twin over the centre (fx3d beam() + BEAMD).
local function darkBeam(p0: Vector3, p1: Vector3, width: number, seconds: number, wrap: Wrap)
	local holder = anchoredPart(Enum.PartType.Block, Vector3.one * 0.1, CFrame.new(p0), Color3.new(), false)
	holder.Transparency = 1
	local a0 = Instance.new("Attachment")
	a0.Parent = holder
	local a1 = Instance.new("Attachment")
	a1.WorldPosition = p1
	a1.Parent = holder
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
		b.Segments = 2
		b.ZOffset = z
		b.Transparency = NumberSequence.new(0)
		b.Parent = holder
		return b
	end
	local glow = make(width, wrap.Main, 1, 0)
	local core = make(width * 0.4, Cfg.Black, 0, 0.1)
	local start = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local k = math.clamp((os.clock() - start) / seconds, 0, 1)
		glow.Transparency = NumberSequence.new(k)
		core.Transparency = NumberSequence.new(0.05 + 0.95 * k)
		if k >= 1 and conn then
			conn:Disconnect()
		end
	end)
	Debris:AddItem(holder, seconds + 0.1)
end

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

-- Each rod head gets a coloured Trail plus a narrower black one inside it, made once and switched on
-- for each strike (fx3d rodTrails + TRAILD).
local function trailsFor(character: Model, wrap: Wrap): { Trail }
	local existing = rodTrails[character]
	if existing and #existing > 0 and existing[1].Parent then
		for _, t in existing do
			if t:GetAttribute("Core") ~= true then
				t.Color = ColorSequence.new(wrap.Core, wrap.Main)
			end
		end
		return existing
	end
	local list: { Trail } = {}
	for _, glow in ballAttachments(character) do
		local part = glow.Parent :: BasePart
		local function pair(half: number, name: string): (Attachment, Attachment)
			local a = Instance.new("Attachment")
			a.Name = name .. "A"
			a.CFrame = glow.CFrame * CFrame.new(0, half, 0)
			a.Parent = part
			local b = Instance.new("Attachment")
			b.Name = name .. "B"
			b.CFrame = glow.CFrame * CFrame.new(0, -half, 0)
			b.Parent = part
			return a, b
		end
		local a0, a1 = pair(Cfg.Trails.Width / 2, "TankTrail")
		local c0, c1 = pair(Cfg.Trails.CoreWidth / 2, "TankTrailCore")
		local glowTrail = Instance.new("Trail")
		glowTrail.Attachment0 = a0
		glowTrail.Attachment1 = a1
		glowTrail.Lifetime = Cfg.Trails.Lifetime
		glowTrail.Color = ColorSequence.new(wrap.Core, wrap.Main)
		glowTrail.LightEmission = 1
		glowTrail.LightInfluence = 0
		glowTrail.Transparency = NumberSequence.new(0.05, 1)
		glowTrail.Enabled = false
		glowTrail.Parent = part
		local coreTrail = Instance.new("Trail")
		coreTrail.Attachment0 = c0
		coreTrail.Attachment1 = c1
		coreTrail.Lifetime = Cfg.Trails.Lifetime * 0.85
		coreTrail.Color = ColorSequence.new(Cfg.Black)
		coreTrail.LightEmission = 0
		coreTrail.LightInfluence = 0
		coreTrail.Transparency = NumberSequence.new(0.05, 1)
		coreTrail.Enabled = false
		coreTrail:SetAttribute("Core", true)
		coreTrail.Parent = part
		table.insert(list, glowTrail)
		table.insert(list, coreTrail)
	end
	rodTrails[character] = list
	return list
end

local function swingTrails(character: Model, seconds: number, wrap: Wrap)
	local list = trailsFor(character, wrap)
	for _, t in list do
		t.Enabled = true
	end
	task.delay(seconds, function()
		for _, t in list do
			t.Enabled = false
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

local function postPulse(at: Vector3, wrap: Wrap, power: number)
	if not near(at, Cfg.Post.Range) then
		return
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "TankFXPulse"
	cc.Contrast = Cfg.Post.Contrast * power
	cc.Brightness = Cfg.Post.Brightness * power
	cc.TintColor = Color3.new(1, 1, 1):Lerp(wrap.Hot, Cfg.Post.TintAmount * power)
	cc.Parent = Lighting
	tween(cc, Cfg.Post.Seconds, { Contrast = 0, Brightness = 0, TintColor = Color3.new(1, 1, 1) })
	Debris:AddItem(cc, Cfg.Post.Seconds + 0.1)
end

local function flashLight(at: Vector3, wrap: Wrap, brightness: number, range: number, seconds: number)
	local _, lights = quality()
	if not lights or liveLights >= Cfg.Budget.Lights then
		return
	end
	local holder =
		anchoredPart(Enum.PartType.Block, Vector3.one * 0.1, CFrame.new(at + Vector3.yAxis * 1.5), Color3.new(), false)
	holder.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color = wrap.Hot
	light.Brightness = brightness
	light.Range = range
	light.Shadows = false
	light.Parent = holder
	liveLights += 1
	tween(light, seconds, { Brightness = 0 })
	task.delay(seconds, function()
		liveLights -= 1
	end)
	Debris:AddItem(holder, seconds + 0.1)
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
local function heavy(name: string, at: Vector3, wrap: Wrap, attacker: Instance?, target: Instance?)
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
	local post = spec.Post
	if post and involvesLocal(attacker, target) then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "TankFXHeavy"
		cc.Brightness = post.Brightness
		cc.Saturation = post.Saturation
		cc.Contrast = post.Contrast
		cc.Parent = Lighting
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "TankFXHeavyBloom"
		bloom.Intensity = post.Bloom
		bloom.Size = Cfg.Clean.BloomSize
		bloom.Threshold = Cfg.Clean.BloomThreshold
		bloom.Parent = Lighting
		tween(cc, post.Seconds, { Brightness = 0, Saturation = 0, Contrast = 0 })
		tween(bloom, post.Seconds, { Intensity = 0 })
		Debris:AddItem(cc, post.Seconds + 0.1)
		Debris:AddItem(bloom, post.Seconds + 0.1)
	end
	local floor = ground(at)
	-- the Mantaflow flipbook layer for this moment (TankFlipbookConfig.Layers)
	local layer = FlipCfg.Layers[name]
	if layer and SampleFlipbook.ready(layer) then
		SampleFlipbook.play(`Layer_{name}`, layer, {
			at = if layer.Anchor == "Floor" then floor else at,
			knightStuds = FlipCfg.KnightStuds,
			maxDistance = FlipCfg.MaxDistance,
			timeScale = 1,
		})
	end
	if spec.Ring then
		darkRing(floor + Vector3.yAxis * 0.08, spec.Ring.From, spec.Ring.To, spec.Ring.Seconds, wrap)
	end
	if spec.Shards then
		local scale = quality()
		shards(floor + Vector3.yAxis * 0.3, math.max(2, math.floor(spec.Shards * scale)), 14, wrap)
	end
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

-- fx3d smallHit() in style C: flash, rune sparks, a black orb, two rims, black puffs.
local function smallHit(at: Vector3, wrap: Wrap, normal: Vector3?)
	local scale = quality()
	local rune, runeFlip = runeTex()
	local smoke, smokeFlip = smokeTex()
	darkOrb(at, 1.1, 0.32, wrap)
	darkRing(at, 0.2, 1.6, 0.3, wrap, normal)
	emit(at, {
		count = 10,
		color = wrap.Core,
		texture = rune,
		flipbook = runeFlip,
		size = seq(0.35, 0.1),
		life = NumberRange.new(0.3, 0.45),
		speed = NumberRange.new(10, 18),
		direction = normal,
		spread = 70,
		drag = 4,
		accel = Vector3.new(0, -10, 0),
	}, scale)
	emit(at, {
		count = 5,
		color = Cfg.Black,
		texture = smoke,
		flipbook = smokeFlip,
		size = seq(0.6, 1.4),
		life = NumberRange.new(0.3, 0.4),
		speed = NumberRange.new(4, 8),
		direction = normal,
		spread = 80,
		drag = 6,
		light = 0,
	}, scale)
	flashLight(at, wrap, 3, 10, 0.2)
end

-- fx3d impact() in style C: rune circle stamped (outer shrinking, inner counter-rotating), light
-- pillars, rising runes, X beams, shockwave rims, black orbs, black smoke, shards, sparks, post, light.
local function impact(at: Vector3, wrap: Wrap, radius: number, power: number)
	local scale, _, extras = quality()
	local pn = math.min(power, 1)
	local floor = ground(at)
	local rune, runeFlip = runeTex()
	local smoke, smokeFlip = smokeTex()
	runeCircle(floor, radius * 1.35, radius * 0.8, 1.8, wrap, 0.6)
	if extras then
		runeCircle(floor + Vector3.yAxis * 0.03, radius * 0.6, radius * 0.5, 1.4, wrap, -1.6)
	end
	darkRing(floor + Vector3.yAxis * 0.06, 0.5, radius, 0.45, wrap)
	darkRing(floor + Vector3.yAxis * 0.08, 0.3, radius * 1.25, 0.7, wrap)
	darkOrb(floor + Vector3.yAxis * 0.9, 1.6 * power, 0.5, wrap)
	darkOrb(floor + Vector3.yAxis * 0.15, 2.4 * power, 0.7, wrap)
	pillar(floor, 0.9 * power, 9 * power, 0.9, wrap)
	if extras then
		local side = Vector3.new(2.5, 0, 0)
		darkBeam(floor - side + Vector3.yAxis * 3.5, floor + side + Vector3.yAxis * 0.3, 1.1, 0.3, wrap)
		darkBeam(floor - side + Vector3.yAxis * 0.3, floor + side + Vector3.yAxis * 3.5, 1.1, 0.3, wrap)
	end
	emit(floor + Vector3.yAxis * 0.4, {
		count = 12 * pn,
		color = wrap.Core,
		texture = rune,
		flipbook = runeFlip,
		size = seq(0.7, 0.4),
		life = NumberRange.new(1, 1.4),
		speed = NumberRange.new(4 * power, 6 * power),
		spread = 20,
		drag = 1.2,
	}, scale)
	emit(floor + Vector3.yAxis * 0.5, {
		count = 10 * pn,
		color = Color3.new(1, 1, 1),
		texture = SPARK,
		size = seq(0.18, 0.04),
		life = NumberRange.new(0.14, 0.2),
		speed = NumberRange.new(20 * power, 28 * power),
		spread = 80,
		drag = 6,
	}, scale)
	emit(floor + Vector3.yAxis * 0.7, {
		count = 10 * pn,
		color = Cfg.Black,
		texture = smoke,
		flipbook = smokeFlip,
		size = seq(0.9 * power, 2.2 * power),
		life = NumberRange.new(0.5, 0.65),
		speed = NumberRange.new(7 * power, 11 * power),
		spread = 80,
		drag = 5,
		light = 0,
	}, scale)
	emit(floor + Vector3.yAxis * 0.3, {
		count = 6 * pn,
		color = wrap.Hot,
		texture = rune,
		flipbook = runeFlip,
		size = seq(0.18, 0.05),
		life = NumberRange.new(1.8, 2.4),
		speed = NumberRange.new(0.6, 1.2),
		spread = 40,
		accel = Vector3.new(0, 1.2, 0),
	}, scale)
	if extras then
		shards(floor, math.floor(6 * pn + 0.5), 5 * power, wrap)
	end
	postPulse(floor, wrap, power)
	flashLight(floor, wrap, 6 * power, 18, 0.45)
end

-- wind-up: a black orb wrapped in colour gathering on each rod head, plus inward sparks
local function windup(character: Model, seconds: number, wrap: Wrap)
	if seconds <= 0.05 then
		return
	end
	local scale = quality()
	for _, glow in ballAttachments(character) do
		local halo = Instance.new("Part")
		halo.Shape = Enum.PartType.Ball
		halo.Material = Enum.Material.Neon
		halo.Color = wrap.Main
		halo.Transparency = Cfg.Windup.HaloTransparency
		halo.CanCollide = false
		halo.CanQuery = false
		halo.CanTouch = false
		halo.Massless = true
		halo.CastShadow = false
		halo.Size = Vector3.one * 0.3
		local core = halo:Clone()
		core.Material = Enum.Material.SmoothPlastic
		core.Color = Cfg.Black
		core.Transparency = 0
		core.Size = Vector3.one * 0.25
		for _, p in { halo, core } do
			p.CFrame = glow.WorldCFrame
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = p
			weld.Part1 = glow.Parent :: BasePart
			weld.Parent = p
			p.Parent = fxFolder()
		end
		local size = Cfg.Windup.OrbMax
		tween(halo, seconds, { Size = Vector3.one * size }, Enum.EasingStyle.Quad)
		tween(core, seconds, { Size = Vector3.one * size * 0.8 }, Enum.EasingStyle.Quad)
		task.delay(seconds, function()
			if halo.Parent then
				tween(halo, 0.12, { Transparency = 1 })
				tween(core, 0.12, { Transparency = 1 })
			end
		end)
		Debris:AddItem(halo, seconds + 0.2)
		Debris:AddItem(core, seconds + 0.2)
		emit(glow.WorldPosition, {
			count = 6,
			color = wrap.Hot,
			texture = SPARK,
			size = seq(0.14, 0.05),
			life = NumberRange.new(0.3, 0.4),
			speed = NumberRange.new(2, 4),
			spread = 180,
			drag = 2,
		}, scale)
	end
end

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
	if flipping(character, actionId) then
		if not CharacterAnimator.playsAttack(character, actionId) then
			flipHit(character, actionId) -- (no clip here: the server's strike is the hit)
		end
		-- the recorded sample draws this strike: only the sound and the camera here
		local key = if move == "TN1_Big" then "TN1" elseif move == "TN5_Throw" then "TN5" else move
		if move == "TN1_Big" or move == "TN4" or move == "TN6" or move == "TN8" then
			strikeSound(character, key, pos)
			cameraKick(pos, true, character)
		elseif move == "TN1_Small" then
			comboCut(pos, actionId)
		elseif move == "TN5_Hook" then
			sound("TN5", pos, true, false)
			tautChain(character, wrap, caught)
		elseif move == "TN5_Throw" then
			sound("TN5", pos, false, false)
			cameraKick(pos, true, character)
		elseif move == "TN7" then
			sound("TN7", pos, false, false)
			cameraKick(pos, false, character)
		end
		if move == "TN8" then
			heavy("TitanLand", pos, wrap, character)
		end
		return
	end
	if move == "TN1_Big" then
		local at = pos + forward * 3.5
		impact(at, wrap, Cfg.Impact.Big.Radius, Cfg.Impact.Big.Power)
		strikeSound(character, "TN1", at)
		cameraKick(at, true, character)
	elseif move == "TN1_Small" then
		swingTrails(character, Cfg.Trails.Seconds, wrap)
		comboCut(pos, actionId)
	elseif move == "TN4" then
		local at = pos + forward * 1.5
		impact(at, wrap, Cfg.Impact.TN4.Radius, Cfg.Impact.TN4.Power)
		strikeSound(character, "TN4", at)
		cameraKick(at, true, character)
	elseif move == "TN5_Hook" then
		local balls = ballAttachments(character)
		local from = if #balls > 0 then balls[1].WorldPosition else pos
		darkBeam(from, from + forward * 12, 0.7, 0.35, wrap)
		sound("TN5", from, true, false)
		tautChain(character, wrap, caught)
	elseif move == "TN5_Throw" then
		local at = pos + forward * 5
		impact(at, wrap, Cfg.Impact.TN5.Radius, Cfg.Impact.TN5.Power)
		sound("TN5", at, false, false)
		cameraKick(at, true, character)
	elseif move == "TN6" then
		local spec = Cfg.Impact.TN6
		impact(pos, wrap, spec.Radius, spec.Power)
		local floor = ground(pos)
		local _, _, extras = quality()
		if extras then
			for _, c in { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) } do
				pillar(floor + c * 6, 0.5, 7, 1.1, wrap)
			end
		end
		strikeSound(character, "TN6", pos)
		cameraKick(pos, true, character)
	elseif move == "TN7" then
		local spec = Cfg.Impact.TN7
		impact(pos + forward * 1.2, wrap, spec.Radius, spec.Power)
		local floor = ground(pos)
		runeCircle(floor, 4, 3.7, 6, wrap, 0.3)
		local _, _, extras = quality()
		if extras then
			for i = 0, 7 do
				local a = i / 8 * math.pi * 2
				pillar(floor + Vector3.new(math.cos(a), 0, math.sin(a)) * 3.4, 0.25, 4.5, 1.6, wrap)
			end
		end
		sound("TN7", pos, false, false)
		cameraKick(pos, false, character)
	elseif move == "TN8" then
		local spec = Cfg.Impact.TN8
		impact(pos, wrap, spec.Radius, spec.Power)
		local floor = ground(pos)
		local _, _, extras = quality()
		if extras then
			for i = 0, 5 do
				local a = i / 6 * math.pi * 2
				pillar(floor + Vector3.new(math.cos(a), 0, math.sin(a)) * 6, 0.5, 8, 1.1, wrap)
			end
		end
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
	local wrap = TankFX.wrapFor(character)
	local move = Cfg.Moves[actionId]
	local wind = windupSeconds(actionId)
	local kit: any = Kits.get("Tank")
	local action = if kit and kit.Actions then kit.Actions[actionId] else nil
	local isFinisher = action ~= nil and action.ComboWindow == nil and string.match(actionId, "^TankCombo%d+$") ~= nil
	local flipName = if isFinisher then FlipCfg.ComboFinisher else FlipCfg.Actions[actionId]
	if not playFlip(character, actionId, flipName, wind) then
		windup(character, wind, wrap)
		if move ~= "TN5_Hook" and move ~= "TN7" then
			swingTrails(character, wind + Cfg.Trails.Seconds, wrap)
		end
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
		-- TN7: a counter beam from the Tank to the attacker who struck him (the recorded one when uploaded)
		local facing = if root then at - root.Position else nil
		if playFlip(attacker, Cfg.CounterAction, FlipCfg.Counter, FlipCfg.ReactLead, facing) then
			sound("TN7", at, true, false)
			return
		end
		if root then
			darkBeam(root.Position + Vector3.yAxis * 1.5, at, 0.8, 0.3, wrap)
		end
		smallHit(at, wrap, normal)
		sound("TN7", at, true, false)
		return
	end
	local big = move == "TN1_Big" or move == "TN4" or move == "TN5_Throw" or move == "TN6" or move == "TN8"
	if not flipping(attacker, payload.actionId) then
		smallHit(at, wrap, normal)
	end
	if move == "TN5_Hook" then
		hookImpact(attacker, target, at, wrap) -- (a hook that also deals damage)
		return
	end
	hitStop(big, attacker, target)
	cameraKick(at, big, attacker, target)
end

-- TN2 held: the two rune circles stay up in front of the crossed rods for the whole guard (GuardShield).
type GuardDisc = { part: BasePart, image: ImageLabel, spin: number, alpha: number, gap: number }
local guardShields: { [Model]: { discs: { GuardDisc }, started: number, ending: number? } } = setmetatable(
	{},
	{ __mode = "k" }
) :: any

local function guardDisc(radius: number, color: Color3, spin: number, alpha: number, gap: number): GuardDisc?
	if Cfg.Textures.RuneCircle <= 0 then
		return nil
	end
	local p =
		anchoredPart(Enum.PartType.Block, Vector3.new(radius * 2, radius * 2, 0.05), CFrame.new(), Color3.new(), false)
	p.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 2.5
	gui.CanvasSize = Vector2.new(256, 256)
	gui.Parent = p
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.Image = `rbxassetid://{Cfg.Textures.RuneCircle}`
	img.ImageColor3 = color
	img.ImageTransparency = 1
	img.Parent = gui
	return { part = p, image = img, spin = spin, alpha = alpha, gap = gap }
end

local function guardShieldStart(character: Model)
	local spec = Cfg.GuardShield
	local held = guardShields[character]
	if held then
		held.ending = nil -- (re-raised while fading out: keep it)
		return
	end
	local wrap = TankFX.wrapFor(character)
	local discs = {}
	for _, d in
		{
			guardDisc(spec.Outer.Radius, wrap.Main, spec.Outer.Spin, spec.Outer.Alpha, 0),
			guardDisc(spec.Inner.Radius, wrap.Core, spec.Inner.Spin, spec.Inner.Alpha, spec.Inner.Gap),
		}
	do
		table.insert(discs, d)
	end
	local root = rootOf(character)
	if root then
		layers("GuardRaise", root.Position, false)
	end
	if #discs > 0 then
		guardShields[character] = { discs = discs, started = os.clock(), ending = nil }
	end
end

local function guardShieldStep()
	local spec = Cfg.GuardShield
	local now = os.clock()
	for character, held in guardShields do
		local root = rootOf(character)
		local fadeOut = if held.ending then math.clamp((now - held.ending) / spec.FadeOut, 0, 1) else 0
		if not root or character.Parent == nil or fadeOut >= 1 then
			for _, d in held.discs do
				d.part:Destroy()
			end
			guardShields[character] = nil
			continue
		end
		local fadeIn = math.clamp((now - held.started) / spec.FadeIn, 0, 1)
		local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		local n = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
		local centre = root.Position + n * spec.Ahead + Vector3.yAxis * spec.Up
		for _, d in held.discs do
			local at = centre + n * d.gap
			d.part.CFrame = CFrame.lookAt(at, at + n)
			d.image.Rotation = math.deg(d.spin * (now - held.started))
			d.image.ImageTransparency = 1 - d.alpha * fadeIn * (1 - fadeOut)
		end
	end
end

local function guardShieldState(character: Model)
	if not Cfg.GuardShield.Enabled then
		return
	end
	local guarding = character:GetAttribute(CombatConfig.ActionStateAttribute) == "Guarding" and isTank(character)
	local held = guardShields[character]
	if guarding then
		guardShieldStart(character)
	elseif held and not held.ending then
		held.ending = os.clock()
	end
end

-- TN2: a guard took the hit: two rune circles spin up in front of the X, and the block flashes.
local function onGuarded(payload: { [string]: any })
	if not TankFX.ownsHit(payload) then
		return
	end
	local defender, at = payload.target, payload.hitPos :: Vector3
	local wrap = TankFX.wrapFor(defender)
	local root = rootOf(defender)
	local normal: Vector3? = nil
	local recorded = root ~= nil
		and isTank(defender)
		and playFlip(defender, "Guarded", FlipCfg.Guarded, FlipCfg.ReactLead, at - root.Position)
	if root and not recorded and not guardShields[defender] then -- (a held TN2 shield is already up)
		local flat = (at - root.Position) * Vector3.new(1, 0, 1)
		if flat.Magnitude > 0.01 then
			local n = flat.Unit
			normal = n
			local front = root.Position + n * 1.6 + Vector3.yAxis * 1.2
			runeCircle(front, 1.8, 1.6, 0.7, wrap, 3, n)
			runeCircle(front + n * 0.1, 1.1, 1, 0.7, wrap, -4, n)
		end
	end
	if not recorded then
		smallHit(at, wrap, normal)
	end
	sound("TN2", at, true, false)
	hitStop(false, payload.attacker, defender)
	cameraKick(at, false, payload.attacker, defender)
end

-- TN3: a perfect parry: a huge rune circle in the air toward the attacker, runes shot at them.
local function onParried(payload: { [string]: any })
	local parrier, attacker = payload.target, payload.attacker
	if not Cfg.Enabled or not isTank(parrier) or typeof(payload.hitPos) ~= "Vector3" then
		return
	end
	local wrap = TankFX.wrapFor(parrier)
	local root = rootOf(parrier)
	local at: Vector3 = payload.hitPos
	if not root then
		return
	end
	local dir = (at - root.Position) * Vector3.new(1, 0, 1)
	dir = if dir.Magnitude > 0.01 then dir.Unit else root.CFrame.LookVector
	local front = root.Position + dir * 2 + Vector3.yAxis * 1.5
	if playFlip(parrier, "Parried", FlipCfg.Parried, FlipCfg.ReactLead, dir) then
		sound("TN3", front, false, false)
		hitStop(true, attacker, parrier)
		cameraKick(front, true, attacker, parrier)
		return
	end
	runeCircle(front, 3.2, 2.6, 0.9, wrap, 2, dir)
	darkOrb(front, 2.2, 0.45, wrap)
	local rune, runeFlip = runeTex()
	emit(front, {
		count = 14,
		color = wrap.Core,
		texture = rune,
		flipbook = runeFlip,
		size = seq(0.6, 0.3),
		life = NumberRange.new(0.35, 0.5),
		speed = NumberRange.new(18, 26),
		direction = dir,
		spread = 18,
	}, (quality()))
	smallHit(at, wrap, dir)
	postPulse(front, wrap, 1)
	flashLight(front, wrap, 5, 14, 0.35)
	sound("TN3", front, false, false)
	hitStop(true, attacker, parrier)
	cameraKick(front, true, attacker, parrier)
end

-- start ------------------------------------------------------------------------------------------------

function TankFX.start()
	if not Cfg.Enabled then
		return
	end
	RunService.RenderStepped:Connect(guardShieldStep) -- TN2 held shields follow their Tanks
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
	task.spawn(SampleFlipbook.preload, "Tank", FlipCfg.Effects)
	task.spawn(SampleFlipbook.preload, "TankLayers", FlipCfg.Layers)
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
	-- The shield on every hero it covers: the Bulwark's held look for as long as the shield is up
	-- (no bubble: ClassSkillFX draws none since 12-04). The caster's own cast recording already loops.
	local function shieldChanged(character: Model)
		local name = FlipCfg.ShieldHold
		local spec = flipSpec(name)
		local root = rootOf(character)
		if not shielded(character) or shieldHeld[character] or not spec or not spec.Hold or not root or not name then
			return
		end
		shieldHeld[character] = true
		local at = ground(root.Position)
		local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		local shown, floorLayer = splitFor(name, spec, at, if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis)
		SampleFlipbook.play(name, shown, {
			at = at,
			ground = floorLayer,
			knightStuds = FlipCfg.KnightStuds,
			maxDistance = FlipCfg.MaxDistance,
			timeScale = 1,
			first = math.floor(spec.Hold[1] * spec.Fps),
			loop = { from = spec.Hold[1], to = spec.Hold[2] },
			holding = function()
				return holdingShield(character)
			end,
			follow = root,
			onStop = function()
				shieldHeld[character] = nil
			end,
		})
	end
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
	-- the clip's hit (the strike phase starts on the clip's own time) syncs the recording
	CharacterAnimator.onPhase(function(character: Model, actionId: string, phase: number)
		if phase == 2 then
			flipHit(character, actionId)
		end
	end)
end

return TankFX
