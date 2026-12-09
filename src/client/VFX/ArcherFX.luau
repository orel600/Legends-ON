--!strict
-- The Archer's attacks: AR1-AR8 in style B ("starfall") with the anime NEON TOON look, arrow B (Shard), set
-- sapphire (Orel + Nir 4.12, docs/concept/picks-final.md), ported 1:1 from the approved sample code
-- (art/vfx/class-preview-3d/archer.js + engine.js + toon.js + motion.js, branch claude/project-thread-ot3xmq).
--
-- How the port works: the sample draws every move as a pure function of time fx(t). Here each move instance is
-- a SCENE that calls the same fx code every frame with the sample time (the action's windup maps onto the
-- sample's draw, then 1:1), drawing into per-scene pools of Roblox objects (immediate mode, like the sample's
-- own pools). One-shot pieces (particle bursts, sounds, post) fire once when the sample time crosses them.
-- The five systems: ParticleEmitter:Emit with the sample's 4x4 flipbooks, Trails and Beams, Parts / FileMesh
-- volumes moved every frame (bolts, tori, funnels, cel crowns), and post (ColorCorrection pulses + the two
-- inverted frames of the neon toon look) with one PointLight per flash.
--
-- The NEON TOON look (engine look 2): each volume is a glowing band in the set colour around a black core
-- (white-hot edge from Neon), particles in the set colour, no outline; every contact adds the toon impact stack
-- (crown + cup + jagged rings + spikes) and every big hit inverts the screen for 2 frames.
--
-- Driven by the server's CombatEvents (nothing is sent): AttackStarted, the archer's ActionState ("Charging"
-- for the Piercing Arrow), Projectile / ProjectileEnd (ArcherFX draws the archer's arrows), Hit, AreaMarker
-- (arrow rain), SkillFx ClassArea / ClassMark / ClassMarkJump. The MOTION layer (acrobatic hops, flips, slides,
-- afterimages) offsets the root joint on every client. Client only and cosmetic. Numbers: ArcherFXConfig.

local CollectionService = game:GetService("CollectionService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CharacterAnimator = require(script.Parent.Parent.CharacterAnimator)
local Cfg = require(ReplicatedStorage.Shared.Config.ArcherFXConfig)
local ClassSkillConfig = require(ReplicatedStorage.Shared.Config.ClassSkillConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local Net = require(ReplicatedStorage.Shared.Net)

type Wrap = Cfg.Wrap

local ArcherFX = {}

-- MATH (engine.js) -------------------------------------------------------------------------------------------

local TAU = math.pi * 2
local UP = Vector3.yAxis

local function clamp(x: number, a: number?, b: number?): number
	return math.clamp(x, a or 0, b or 1)
end
local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end
local function eo(k: number): number
	return 1 - (1 - k) ^ 3
end
local function ei(k: number): number
	return k * k * k
end
local function eio(k: number): number
	return if k < 0.5 then 4 * k * k * k else 1 - (-2 * k + 2) ^ 3 / 2
end
local function sm(a: number, b: number, x: number): number
	local k = clamp((x - a) / (b - a))
	return k * k * (3 - 2 * k)
end
local function win(t: number, a: number, b: number): boolean
	return t >= a and t < b
end
local EASE: { [string]: (number) -> number } = { eo = eo, ei = ei, eio = eio }
-- kf(t, {{t, v, ease?}, ...}): the engine's keyframe curve (default ease eio)
local function kf(t: number, keys: { { any } }): number
	if t <= keys[1][1] then
		return keys[1][2]
	end
	for i = 2, #keys do
		local k1 = keys[i]
		if t <= k1[1] then
			local k0 = keys[i - 1]
			local ease = EASE[k1[3] or "eio"] or eio
			return lerp(k0[2], k1[2], ease((t - k0[1]) / (k1[1] - k0[1])))
		end
	end
	return keys[#keys][2]
end
-- the sample's xorshift rng, so seeded layouts (cages, rain spirals) match
local function rng(seed: number): () -> number
	local s = math.floor(seed * 2654435761) % 4294967296
	if s == 0 then
		s = 1
	end
	return function(): number
		s = bit32.bxor(s, bit32.lshift(s, 13))
		s = bit32.bxor(s, bit32.rshift(s, 17))
		s = bit32.bxor(s, bit32.lshift(s, 5))
		return s / 4294967296
	end
end

local function unit(v: Vector3, fallback: Vector3?): Vector3
	return if v.Magnitude > 1e-4 then v.Unit else (fallback or Vector3.zAxis)
end
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end
-- a frame whose +Z points along dir (the sample's orient(): bolts, tori, funnels, arrows)
local function alongZ(at: Vector3, dir: Vector3, roll: number?): CFrame
	local d = unit(dir)
	local upHint = if math.abs(d.Y) > 0.98 then Vector3.xAxis else UP
	local cf = CFrame.lookAt(at, at - d, upHint)
	return if roll and roll ~= 0 then cf * CFrame.Angles(0, 0, roll) else cf
end
-- a frame whose +Y points along n (toon.js qFromY)
local function alongY(at: Vector3, n: Vector3, spin: number?): CFrame
	local y = unit(n, UP)
	local hint = if math.abs(y.Y) > 0.98 then Vector3.xAxis else UP
	local x = unit(hint:Cross(y))
	local z = x:Cross(y)
	local cf = CFrame.fromMatrix(at, x, y, z)
	return if spin and spin ~= 0 then cf * CFrame.Angles(0, spin, 0) else cf
end

-- STATE --------------------------------------------------------------------------------------------------------

local folder: Folder? = nil
local liveParticles = 0
local liveLights = 0
local liveParts = 0
local shake = { amount = 0 }

local function fxFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "ArcherFX"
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

local function isArcher(model: Instance?): boolean
	local player = playerOf(model)
	return player ~= nil and player:GetAttribute("Class") == "Archer"
end

-- True when ArcherFX plays this action (the generic / legacy swing, cast and sound paths skip it).
function ArcherFX.owns(attacker: Instance?, actionId: unknown): boolean
	if not Cfg.Enabled or type(actionId) ~= "string" or Cfg.Moves[actionId] == nil or not isArcher(attacker) then
		return false
	end
	if Cfg.Moves[actionId].Move == "AR4" then
		-- the special draws AR4 only while it IS the arrow rain (the Net, a Studio pick, keeps its old look)
		local kit: any = Kits.get("Archer")
		local action = if kit and kit.Actions then kit.Actions[actionId] else nil
		return action ~= nil and action.AreaPulses ~= nil
	end
	return true
end

-- True when ArcherFX plays this "Hit" (the legacy impact, flash streak and hit sound skip it).
function ArcherFX.ownsHit(payload: { [string]: any }): boolean
	return Cfg.Enabled and payload.lingering ~= true and ArcherFX.owns(payload.attacker, payload.actionId)
end

-- True when ArcherFX draws this projectile (an archer's arrow; the net keeps its old look: AR3 was not picked).
function ArcherFX.ownsProjectile(payload: { [string]: any }): boolean
	return Cfg.Enabled and payload.net ~= true and ArcherFX.owns(payload.owner, payload.actionId)
end

-- True when ArcherFX draws this area marker (the archer's arrow rain).
function ArcherFX.drawsArea(payload: { [string]: any }): boolean
	return Cfg.Enabled and ArcherFX.owns(payload.attacker, payload.actionId)
end

-- True when ArcherFX draws the Hunter's Mark (the legacy red ring, burst and dart skip).
function ArcherFX.drawsMarks(): boolean
	return Cfg.Enabled
end

-- the set colours from the armour colourway (character, then player, then the default)
function ArcherFX.wrapFor(model: Instance?): Wrap
	local name: any = nil
	if typeof(model) == "Instance" then
		name = model:GetAttribute(Cfg.ColorwayAttribute)
		local player = playerOf(model)
		if name == nil and player then
			name = player:GetAttribute(Cfg.ColorwayAttribute)
		end
	end
	local wrap = if type(name) == "string" then Cfg.Wraps[string.lower(name)] else nil
	return wrap or Cfg.Wraps[Cfg.DefaultColorway]
end

-- the current tier's budgets (set by quality()); hero layers may use the reserved last share
local budgetParts, budgetLive = 900, 800
local heroLayer = false

local function quality(): (number, boolean, boolean)
	local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local level = if phone then Cfg.AutomaticQualityPhone else Cfg.AutomaticQuality
	pcall(function()
		local saved = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		if type(saved) == "number" and saved > 0 then
			level = saved
		end
	end)
	-- QA hook (Studio only): workspace attribute QAQualityLevel forces the graphics level, since QA can't set
	-- SavedQualityLevel and the Device Simulator stays on the mid tier
	if RunService:IsStudio() then
		local qa = workspace:GetAttribute("QAQualityLevel")
		if type(qa) == "number" and qa > 0 then
			level = qa
		end
	end
	for _, tier in Cfg.Quality do
		if level <= tier.Max then
			budgetParts, budgetLive = tier.Parts, tier.Live
			return tier.Scale, tier.Lights, tier.Extras
		end
	end
	return 1, true, true
end

-- true when this layer may not add a part: low-priority layers stop short of the reserve
local function partsFull(): boolean
	local cap = if heroLayer then budgetParts else budgetParts * (1 - Cfg.Budget.Reserve)
	return liveParts >= cap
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
-- the ignore list is rebuilt once per frame, and a floor point is reused for a short while (hits re-ask
-- for the same fixed points every frame)
local groundFrame = -1
local groundCache: { [Vector3]: Vector3 } = {}
local groundCount = 0
local frameNo = 0
local function ground(at: Vector3): Vector3
	if groundFrame ~= frameNo then
		if frameNo - groundFrame > 15 or groundCount > 256 then
			table.clear(groundCache)
			groundCount = 0
		end
		groundFrame = frameNo
		local ignore: { Instance } = { fxFolder() }
		for _, player in Players:GetPlayers() do
			if player.Character then
				table.insert(ignore, player.Character)
			end
		end
		rayParams.FilterDescendantsInstances = ignore
	end
	local cached = groundCache[at]
	if cached then
		return cached
	end
	local hit = workspace:Raycast(at + UP * 2, UP * -14, rayParams)
	local g = if hit then hit.Position + UP * 0.05 else at - UP * 3
	groundCache[at] = g
	groundCount += 1
	return g
end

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

local function newPart(color: Color3, neon: boolean | string): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = Vector3.one
	p.Color = color
	p.Material = if neon == "ff"
		then Enum.Material.ForceField
		elseif neon then Enum.Material.Neon
		else Enum.Material.SmoothPlastic
	p.Transparency = 1
	p.Parent = fxFolder()
	liveParts += 1
	return p
end

local function freePart(p: Instance)
	if p.Parent then
		liveParts -= 1
		p:Destroy()
	end
end

-- TEXTURES -----------------------------------------------------------------------------------------------------

local SPARK = Cfg.FallbackTextures.Sparkle
local function tex(name: string): (string, boolean)
	local id = (Cfg.Textures :: any)[name]
	if type(id) == "number" and id > 0 then
		return `rbxassetid://{id}`, (name == "Star" or name == "Flash" or name == "Smoke")
	end
	return if name == "Smoke" then Cfg.FallbackTextures.Smoke else SPARK, false
end

-- PARTICLES (engine burst(): one Emit when the sample time crosses t0) ----------------------------------------

type Burst = {
	n: number,
	pos: Vector3,
	dir: Vector3?,
	spread: number?, -- the sample's spread (1 = full sphere / hemisphere)
	hemi: boolean?,
	speed: number,
	drag: number?,
	grav: number?,
	life: number,
	s0: number,
	s1: number?,
	col: Color3,
	col2: Color3?,
	kind: string, -- "Star" | "Flash" | "Smoke" | "Ember" | "Glow"
	light: number?,
	inward: number?, -- converge onto pos from this radius (charge)
	a: number?,
}

-- Studio-only layer solo for the vfx-designer layer grid (ReplicatedStorage attribute ArcherFXSolo =
-- particles | sprites | beams | meshes | post): only that system draws. Never set in a live server.
local solo: string? = nil
local soloForce = false -- the arrows themselves stay in every pass (they are the hero's prop, not a layer)
local function shown(kind: string): boolean
	return solo == nil or solo == kind or (kind == "meshes" and soloForce)
end

local function emit(b: Burst, scale: number)
	if not shown("particles") then
		return
	end
	local n = math.floor(b.n * scale + 0.5)
	local liveCap = if heroLayer then budgetLive else budgetLive * (1 - Cfg.Budget.Reserve)
	if n <= 0 or liveParticles + n > liveCap then
		return
	end
	local holder = newPart(Color3.new(), false)
	holder.Size = if b.inward then Vector3.one * b.inward * 2 else Vector3.one * 0.1
	local dir = b.dir or UP
	holder.CFrame = alongY(b.pos, dir)
	local texture, flip = tex(b.kind)
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = texture
	e.Color = if b.col2 then ColorSequence.new(b.col, b.col2) else ColorSequence.new(b.col)
	local s1 = b.s1 or b.s0
	e.Size = NumberSequence.new(b.s0, s1)
	e.Lifetime = NumberRange.new(b.life * 0.7, b.life * 1.3)
	e.Speed = NumberRange.new(b.speed * 0.5, b.speed * 1.3)
	local spread = math.min(180, (b.spread or 1) * (if b.hemi then 90 else 180))
	e.SpreadAngle = Vector2.new(spread, spread)
	e.Acceleration = Vector3.new(0, b.grav or 0, 0)
	e.Drag = b.drag or 0
	e.LightEmission = if b.kind == "Smoke" then 0 else (b.light or Cfg.Toon.ParticleLight)
	e.LightInfluence = 0
	e.Brightness = math.max(1, b.a or 1) -- the sample's a > 1 (white-hot sparks a: 2) brightens, never fades
	local a = math.clamp(b.a or 1, 0, 1)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1 - a),
		NumberSequenceKeypoint.new(0.6, 1 - a),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-60, 60)
	if b.inward then
		e.Shape = Enum.ParticleEmitterShape.Sphere
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
		e.Speed = NumberRange.new(b.inward / b.life * 0.8, b.inward / b.life * 1.1)
	end
	if flip then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	e.Parent = holder
	e:Emit(n)
	liveParticles += n
	local life = b.life * 1.3 + 0.2
	task.delay(life, function()
		liveParticles -= n
		freePart(holder)
	end)
end

-- POST, LIGHT, CAMERA, HIT-STOP, SOUND --------------------------------------------------------------------------

local function contrastPulse(at: Vector3, power: number)
	if not shown("post") or not near(at, Cfg.Post.Range) then
		return
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "ArcherFXPulse"
	cc.Contrast = Cfg.Post.Contrast * power
	cc.Parent = Lighting
	task.delay(Cfg.Post.Seconds, function()
		cc:Destroy()
	end)
end

-- neon toon: the sample's inverted frames (Cfg.Toon.Invert.Frames, on the scene's sample clock), one
-- effect at a time, extended rather than stacked
local invertUntil = 0
local invertEffect: ColorCorrectionEffect? = nil
local function invertFrames(at: Vector3, attacker: Model?, seconds: number)
	local inv = Cfg.Toon.Invert
	local me = Players.LocalPlayer.Character
	if not shown("post") or not near(at, Cfg.Post.Range) or (inv.OwnOnly and (me == nil or attacker ~= me)) then
		return
	end
	invertUntil = math.max(invertUntil, os.clock() + seconds)
	if invertEffect and invertEffect.Parent then
		return
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "ArcherFXInvert"
	cc.Contrast = inv.Contrast
	cc.Brightness = inv.Brightness
	cc.Saturation = inv.Saturation
	cc.Parent = Lighting
	invertEffect = cc
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		if os.clock() >= invertUntil or not cc.Parent then
			conn:Disconnect()
			cc:Destroy()
			if invertEffect == cc then
				invertEffect = nil
			end
		end
	end)
end

local function flashLight(at: Vector3, color: Color3, brightness: number, range: number, seconds: number)
	local _, lights = quality()
	if not shown("post") or not lights or liveLights >= Cfg.Budget.Lights then
		return
	end
	local holder = newPart(Color3.new(), false)
	holder.CFrame = CFrame.new(at)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness * Cfg.Toon.LightScale
	light.Range = range
	light.Shadows = false
	light.Parent = holder
	liveLights += 1
	local started = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local k = (os.clock() - started) / seconds
		if k >= 1 then
			if conn then
				conn:Disconnect()
			end
			liveLights -= 1
			freePart(holder)
			return
		end
		light.Brightness = brightness * Cfg.Toon.LightScale * (1 - k)
	end)
end

local function cameraKick(at: Vector3, power: number, ...: Instance?)
	if not involvesLocal(...) and not near(at, Cfg.Camera.Range) then
		return
	end
	shake.amount = math.max(shake.amount, Cfg.Camera.Shake * power)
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

-- the sample's warp(): the clips nearly freeze on contact (.1 s big, .05 s small), then resume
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
			if track.IsPlaying and math.abs(track.Speed - Cfg.HitStop.Speed) < 1e-3 then
				track:AdjustSpeed(speed)
			end
		end
	end)
end

-- a sound at a point; `from`/`to` = a slice of the file (the AR1 windup is one file for three shots)
-- `who` = the archer: her own moves play flat (2D) on her screen, at one level like the sample's mix; a
-- positional sound at the rain / storm centre came out up to 7 dB quieter (QUINN 12-05). Others' moves are 3D.
local function playSound(id: number, at: Vector3, from: number?, to: number?, who: Model?)
	if id <= 0 then
		return
	end
	local own = who ~= nil and who == Players.LocalPlayer.Character
	local holder: Instance = if own then SoundService else newPart(Color3.new(), false)
	if holder:IsA("BasePart") then
		holder.CFrame = CFrame.new(at)
	end
	local s = Instance.new("Sound")
	s.SoundId = `rbxassetid://{id}`
	s.Volume = Cfg.SoundVolume
	s.RollOffMaxDistance = Cfg.SoundRange
	if to then
		s.PlaybackRegionsEnabled = true
		s.PlaybackRegion = NumberRange.new(from or 0, to)
	elseif from and from > 0 then
		s.TimePosition = from
	end
	s.Parent = holder
	s:Play()
	task.delay(4, function()
		if holder:IsA("BasePart") then
			freePart(holder)
		else
			s:Destroy()
		end
	end)
end

-- VOLUMES: the sample's 3D meshes in neon toon bands --------------------------------------------------------------

type Shell = { part: Part, mesh: SpecialMesh, kind: string, rel: Vector3, alpha: number, fallback: string? }
type Vol = { shells: { Shell } }

local function meshDef(kind: string): Cfg.MeshDef?
	return (Cfg.Meshes :: any)[kind]
end

-- one shell: the uploaded mesh, or a primitive that stands in (ellipsoid / disc / block)
local function shell(kind: string, color: Color3, neon: boolean | string, rel: Vector3, alpha: number): Shell?
	if partsFull() then
		return nil
	end
	local p = newPart(color, neon)
	local mesh = Instance.new("SpecialMesh")
	local def = meshDef(kind)
	local fallback: string? = nil
	if kind == "Ball" then
		fallback = "ball" -- a true sphere (the sample's sphere(): fresnel rim around a black core)
		mesh.MeshType = Enum.MeshType.Sphere
	elseif kind == "Pillar" then
		fallback = "pillar" -- an open light cylinder standing on the floor (engine pillar())
		mesh.MeshType = Enum.MeshType.Cylinder
	elseif def and def.Id > 0 then
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = `rbxassetid://{def.Id}`
	elseif kind == "Torus" or kind == "TorusCore" or kind == "ToonRing" or kind == "ToonCrown" then
		fallback = "disc" -- a thin flat disc in the ring's plane
		mesh.MeshType = Enum.MeshType.Cylinder
	elseif kind == "StarBit" or kind == "ToonSpikes" then
		fallback = "block"
		mesh.MeshType = Enum.MeshType.Brick
	elseif kind == "Helix" then
		fallback = "none"
		mesh.MeshType = Enum.MeshType.Brick
	else
		fallback = "ellipsoid" -- Bolt, Cone, ToonCup, arrow pieces
		mesh.MeshType = Enum.MeshType.Sphere
	end
	mesh.Parent = p
	return { part = p, mesh = mesh, kind = kind, rel = rel, alpha = alpha, fallback = fallback }
end

local function newVol(list: { { any } }): Vol
	local v: Vol = { shells = {} }
	for _, d in list do
		local s = shell(d[1], d[2], d[3], d[4], d[5])
		if s then
			table.insert(v.shells, s)
		end
	end
	return v
end

local HIDDEN = CFrame.new(0, -1e4, 0)

local function hideVol(v: Vol)
	for _, s in v.shells do
		s.part.Transparency = 1
		s.part.CFrame = HIDDEN
	end
end

local function freeVol(v: Vol)
	for _, s in v.shells do
		freePart(s.part)
	end
end

-- place a volume: `cf` = the sample's pivot frame, `scale` = the sample's object scale, `a` = alpha
local function setVol(v: Vol, cf: CFrame, scale: Vector3, a: number)
	if a <= 0.01 or not shown("meshes") then
		hideVol(v)
		return
	end
	for _, s in v.shells do
		local sc = scale * s.rel
		local def = meshDef(s.kind)
		local tr = 1 - math.clamp(a * s.alpha, 0, 1)
		s.part.Transparency = tr
		if s.fallback == nil then
			s.part.CFrame = cf * CFrame.new((if def then def.Center else Vector3.zero) * sc)
			s.mesh.Scale = sc
		elseif s.fallback == "ellipsoid" then
			-- the bolt lathe spans z -1..1 with radius .5; the funnel z 0..1 with radius 1
			if s.kind == "Cone" then
				s.part.CFrame = cf * CFrame.new(0, 0, sc.Z * 0.5)
				s.mesh.Scale = Vector3.new(sc.X * 1.4, sc.Y * 1.4, sc.Z)
				s.part.Transparency = 1 - (1 - tr) * 0.5
			elseif s.kind == "ToonCup" then
				s.part.CFrame = cf * CFrame.new(0, sc.Y * 0.2, 0)
				s.mesh.Scale = Vector3.new(sc.X * 3, sc.Y * 0.45, sc.Z * 3)
			else
				s.part.CFrame = cf
				s.mesh.Scale = Vector3.new(sc.X, sc.Y, sc.Z * 2)
			end
		elseif s.fallback == "disc" then
			-- Cylinder mesh: its axis is the part's Y; the ring's axis is +Z (tori) or +Y (toon)
			local base = if s.kind == "ToonRing" or s.kind == "ToonCrown"
				then cf
				else cf * CFrame.Angles(math.pi / 2, 0, 0)
			s.part.CFrame = base
			s.mesh.Scale = Vector3.new(sc.X * 2.1, 0.04, sc.Y * 2.1)
			s.part.Transparency = 1 - (1 - tr) * 0.45
		elseif s.fallback == "ball" then
			s.part.CFrame = cf
			s.mesh.Scale = sc
		elseif s.fallback == "pillar" then
			-- base at cf, up along Y: sc = (radius, height, radius)
			s.part.CFrame = cf * CFrame.new(0, sc.Y * 0.5, 0)
			s.mesh.Scale = Vector3.new(sc.X * 2, sc.Y, sc.Z * 2)
		elseif s.fallback == "block" then
			s.part.CFrame = cf
			s.mesh.Scale = if s.kind == "ToonSpikes" then sc * 0.3 else sc * 0.8
		else
			s.part.Transparency = 1
		end
	end
end

-- shell recipes (neon toon): band in the set colour around a black core; halos in the edge colour
local function recipe(kind: string, wrap: Wrap): { { any } }
	local T = Cfg.Toon
	local band = 1 - T.BandTransparency
	if kind == "Bolt" then
		-- the sample's bolt: glow shell, a 1.7x halo at .35, the dark twin .55 x .55 x .8
		return {
			{ "Bolt", wrap.Edge, "ff", Vector3.one * 1.7, 0.35 * (1 - T.EdgeTransparency) * 2 },
			{ "Bolt", wrap.Main, true, Vector3.one, band },
			{ "Bolt", Cfg.Black, false, Vector3.new(0.55, 0.55, 0.8), 0.92 },
		}
	elseif kind == "Torus" or kind == "TorusHot" then
		-- torus(.., pl.main) or torus(.., pl.hot): the white-hot tori (reticle, landings, detonations)
		return {
			{ "Torus", if kind == "TorusHot" then wrap.Hot else wrap.Main, true, Vector3.one, band },
			{ "TorusCore", Cfg.Black, false, Vector3.one, 0.9 },
		}
	elseif kind == "Cone" then
		-- fresnel funnel (pw 1.2, scrolling bands): only its rim shows, never a filled wedge (QUINN 12-05 AR6)
		return { { "Cone", wrap.Main, "ff", Vector3.one, T.FresnelAlpha } }
	elseif kind == "Helix" then
		return { { "Helix", wrap.Main, true, Vector3.one, band } }
	elseif kind == "Sphere" then
		-- engine sphere(.., core = 1): a black ball with a bright fresnel rim (white-hot edge)
		return {
			{ "Ball", wrap.Hot, "ff", Vector3.one, 1 },
			{ "Ball", wrap.Main, "ff", Vector3.one * 1.08, 0.7 },
			{ "Ball", Cfg.Black, false, Vector3.one * T.CoreScale * 1.4, 0.92 },
		}
	elseif kind == "Pillar" then
		return { { "Pillar", wrap.Main, "ff", Vector3.one, 1 } }
	elseif kind == "StarBit" or kind == "StarBitMain" then
		-- the sample's star shards / confetti: white tetrahedra (pl.core); every third debris shard is pl.main
		return { { "StarBit", if kind == "StarBitMain" then wrap.Main else wrap.Core, true, Vector3.one, 1 } }
	else -- toon cel volumes: band + black core
		return {
			{ kind, wrap.Main, true, Vector3.one, band },
			{ kind, Cfg.Black, false, Vector3.one * 0.9, 1 },
		}
	end
end

-- SCENES ---------------------------------------------------------------------------------------------------------

type Beam2 = { holder: Part, a0: Attachment, a1: Attachment, glow: Beam, core: Beam, col: Color3? }
type Sprite = { gui: BillboardGui, img: ImageLabel, holder: Part }
type Decal = { part: Part, img: ImageLabel }
type TrailRec = { holder: Part, a0: Attachment, a1: Attachment, trail: Trail, seen: boolean }

export type Scene = {
	move: string,
	wrap: Wrap,
	scale: number, -- particle scale (graphics tier)
	extras: boolean,
	attacker: Model?,
	s: number, -- sample time this frame
	started: number,
	seg: Cfg.Segment,
	windup: number,
	life: number, -- in sample seconds (Seg.To)
	dead: boolean,
	vols: { [string]: { Vol } },
	used: { [string]: number },
	beams: { Beam2 },
	nBeams: number,
	sprites: { Sprite },
	nSprites: number,
	decals: { Decal },
	nDecals: number,
	trails: { [string]: TrailRec },
	fired: { [string]: boolean },
	data: { [string]: any },
	fx: (S: Scene, s: number) -> (),
}

local scenes: { Scene } = {}

local function vol(S: Scene, kind: string): Vol
	local list = S.vols[kind]
	if not list then
		list = {}
		S.vols[kind] = list
	end
	local i = (S.used[kind] or 0) + 1
	S.used[kind] = i
	local v = list[i]
	if not v then
		v = newVol(recipe(kind, S.wrap))
		list[i] = v
	end
	return v
end

-- fire fn once for this key (bursts, sounds, post)
local function once(S: Scene, key: string, fn: () -> ())
	if not S.fired[key] then
		S.fired[key] = true
		fn()
	end
end

-- DRAW CALLS (the engine API, per frame) --

local function torus(S: Scene, p: Vector3, normal: Vector3, R: number, a: number, spin: number?, hot: boolean?)
	if a <= 0.01 or R <= 0.01 then
		return
	end
	setVol(vol(S, if hot then "TorusHot" else "Torus"), alongZ(p, normal, spin), Vector3.one * R, a * 0.75)
end

local function bolt(S: Scene, p: Vector3, dir: Vector3, len: number, rad: number, a: number)
	if a <= 0.01 then
		return
	end
	setVol(vol(S, "Bolt"), alongZ(p, dir), Vector3.new(rad, rad, len), math.min(1, a))
end

local function cone(S: Scene, p: Vector3, dir: Vector3, L: number, R: number, a: number)
	if a <= 0.01 then
		return
	end
	setVol(vol(S, "Cone"), alongZ(p, dir), Vector3.new(R, R, L), a)
end

local function helix(S: Scene, p0: Vector3, dir: Vector3, L: number, r: number, a: number, roll: number)
	if a <= 0.01 then
		return
	end
	setVol(vol(S, "Helix"), alongZ(p0, dir, roll), Vector3.new(r, r, L), a)
end

local function sphere(S: Scene, p: Vector3, r: number, a: number)
	if a <= 0.01 or r <= 0.01 then
		return
	end
	-- the Bolt lathe at (r, r, r/2)-ish reads as an orb; scale it round
	setVol(vol(S, "Sphere"), CFrame.new(p), Vector3.one * r * 2, math.min(1, a))
end

local function bit(S: Scene, p: Vector3, s: number, rx: number, ry: number, main: boolean?)
	if s <= 0.005 then
		return
	end
	setVol(
		vol(S, if main then "StarBitMain" else "StarBit"),
		CFrame.new(p) * CFrame.Angles(rx, ry, rx * 0.7),
		Vector3.one * s,
		1
	)
end

local function toon(S: Scene, kind: string, cf: CFrame, scale: Vector3, a: number)
	if a <= 0.01 then
		return
	end
	setVol(vol(S, kind), cf, scale, a)
end

local function beam(S: Scene, p0: Vector3, p1: Vector3, w: number, a: number, col: Color3?)
	if a <= 0.01 or not shown("beams") then
		return
	end
	S.nBeams += 1
	local b = S.beams[S.nBeams]
	if not b then
		if partsFull() then
			return
		end
		local holder = newPart(Color3.new(), false)
		holder.CFrame = CFrame.new()
		local a0 = Instance.new("Attachment")
		a0.Parent = holder
		local a1 = Instance.new("Attachment")
		a1.Parent = holder
		local function make(color: Color3, light: number, z: number): Beam
			local bm = Instance.new("Beam")
			bm.Attachment0 = a0
			bm.Attachment1 = a1
			bm.Color = ColorSequence.new(color)
			bm.LightEmission = light
			bm.LightInfluence = 0
			bm.FaceCamera = true
			bm.Segments = 2
			bm.ZOffset = z
			bm.Parent = holder
			return bm
		end
		b = {
			holder = holder,
			a0 = a0,
			a1 = a1,
			glow = make(S.wrap.Main, 1, 0),
			core = make(Cfg.Black, 0, 0.1),
			col = nil,
		}
		S.beams[S.nBeams] = b
	end
	b.a0.WorldPosition = p0
	b.a1.WorldPosition = p1
	-- the beam's colour (engine beam(.., col)): white-hot lines read white, not blue
	local c = col or S.wrap.Main
	if b.col ~= c then
		b.col = c
		b.glow.Color = ColorSequence.new(c)
		b.glow.Brightness = if c == S.wrap.Main then Cfg.Toon.BeamBrightness else Cfg.Toon.HotBeamBrightness
	end
	-- engine beam(): width x1.3, alpha x1.2; the dark twin over the centre
	b.glow.Width0 = w * 1.3
	b.glow.Width1 = w * 1.3
	b.core.Width0 = w * 0.45
	b.core.Width1 = w * 0.45
	b.glow.Transparency = NumberSequence.new(1 - math.clamp(a * 1.2, 0, 1))
	b.core.Transparency = NumberSequence.new(1 - math.clamp(a, 0, 1) * 0.9)
	b.glow.Enabled = true
	b.core.Enabled = true
end

local function sprite(S: Scene, texName: string, p: Vector3, size: number, a: number, col: Color3?)
	if a <= 0.01 or size <= 0.01 or not shown("sprites") then
		return
	end
	S.nSprites += 1
	local sp = S.sprites[S.nSprites]
	if not sp then
		if partsFull() then
			return
		end
		local holder = newPart(Color3.new(), false)
		local gui = Instance.new("BillboardGui")
		gui.LightInfluence = 0
		gui.AlwaysOnTop = false
		gui.Adornee = holder
		gui.Parent = holder
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Parent = gui
		sp = { gui = gui, img = img, holder = holder }
		S.sprites[S.nSprites] = sp
	end
	local texture = tex(texName)
	sp.img.Image = texture
	sp.img.ImageColor3 = col or S.wrap.Main
	sp.img.ImageTransparency = 1 - math.clamp(a, 0, 1)
	sp.gui.Size = UDim2.fromScale(size, size)
	sp.gui.Enabled = true
	sp.holder.CFrame = CFrame.new(p)
end

-- a flat image on the ground (SurfaceGui): starsigil / hexsigil
local function decal(S: Scene, texName: string, p: Vector3, R: number, a: number, rot: number)
	if a <= 0.01 or not shown("sprites") then
		return
	end
	S.nDecals += 1
	local d = S.decals[S.nDecals]
	if not d then
		if partsFull() then
			return
		end
		local part = newPart(Color3.new(), false)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Top
		gui.LightInfluence = 0
		gui.Brightness = 2.5
		gui.CanvasSize = Vector2.new(256, 256)
		gui.Parent = part
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Parent = gui
		d = { part = part, img = img }
		S.decals[S.nDecals] = d
	end
	local texture = tex(texName)
	d.img.Image = texture
	d.img.ImageColor3 = S.wrap.Main
	d.img.ImageTransparency = 1 - math.clamp(a, 0, 1)
	d.img.Rotation = math.deg(rot)
	d.part.Size = Vector3.new(R * 2, 0.05, R * 2)
	d.part.CFrame = CFrame.new(p)
end

-- a ribbon over the last `life` seconds of a moving pair of points (engine trail()), by key
local function trail(S: Scene, key: string, a: Vector3, b: Vector3, alpha: number, life: number)
	local tr = S.trails[key]
	if not tr then
		if partsFull() then
			return
		end
		local holder = newPart(Color3.new(), false)
		local a0 = Instance.new("Attachment")
		a0.Parent = holder
		local a1 = Instance.new("Attachment")
		a1.Parent = holder
		local t = Instance.new("Trail")
		t.Attachment0 = a0
		t.Attachment1 = a1
		t.Lifetime = life
		t.Color = ColorSequence.new(S.wrap.Edge, S.wrap.Main)
		t.LightEmission = 1
		t.LightInfluence = 0
		t.FaceCamera = false
		t.Parent = holder
		tr = { holder = holder, a0 = a0, a1 = a1, trail = t, seen = true }
		S.trails[key] = tr
	end
	tr.seen = true
	tr.a0.WorldPosition = a
	tr.a1.WorldPosition = b
	tr.trail.Transparency = NumberSequence.new(1 - math.clamp(alpha, 0, 1) * 0.9, 1)
	tr.trail.Enabled = alpha > 0.01 and shown("beams")
end

-- a flat glowing ground ring (engine ring())
local function ring(S: Scene, p: Vector3, r: number, a: number)
	torus(S, p, UP, r, a)
end

-- a light column with a black core (engine pillar())
local function pillar(S: Scene, base: Vector3, r: number, h: number, a: number)
	if a <= 0.01 then
		return
	end
	-- engine pillar(): an open fresnel cylinder, fading upward (the camera-facing beam read as a solid column)
	setVol(vol(S, "Pillar"), CFrame.new(base), Vector3.new(r, h, r), math.min(1, a * Cfg.Toon.PillarAlpha))
end

-- broken slab along the trench (engine slab()): a dark block with a lit edge
local function slab(S: Scene, p: Vector3, h: number, w: number, yaw: number, tilt: number)
	if h <= 0.02 then
		return
	end
	setVol(vol(S, "StarBit"), CFrame.new(p) * CFrame.Angles(tilt, yaw, 0), Vector3.new(w, h, w * 0.6), 0.9)
end

-- the sample's nocked arrow / a stuck arrow (the picked arrow B, nock at `tail`, along `dir`)
local function arrowAt(S: Scene, tail: Vector3, dir: Vector3, sc: number)
	local cf = alongZ(tail, dir)
	local list = S.vols.Arrow
	if not list then
		list = {}
		S.vols.Arrow = list
	end
	local i = (S.used.Arrow or 0) + 1
	S.used.Arrow = i
	local v = list[i]
	if not v then
		v = newVol({
			{ "ArrowCore", Cfg.ArrowCoreColor, false, Vector3.one, 1 },
			{ "ArrowTrim", Cfg.ArrowTrimColor, false, Vector3.one, 1 },
			{ "ArrowGlow", S.wrap.Main, true, Vector3.one, 1 },
		})
		list[i] = v
	end
	local s = sc * Cfg.ArrowScale
	-- without the uploaded meshes, one thin shaft along the arrow stands in
	soloForce = true
	setVol(v, cf * CFrame.new(0, 0, 0.9 * s), Vector3.new(0.12, 0.12, 0.9) * s, 1)
	soloForce = false
end

-- end of a frame: hide everything this frame did not draw
local function endFrame(S: Scene)
	for kind, list in S.vols do
		local n = S.used[kind] or 0
		for i = n + 1, #list do
			hideVol(list[i])
		end
	end
	for i = S.nBeams + 1, #S.beams do
		S.beams[i].glow.Enabled = false
		S.beams[i].core.Enabled = false
	end
	for i = S.nSprites + 1, #S.sprites do
		S.sprites[i].gui.Enabled = false
	end
	for i = S.nDecals + 1, #S.decals do
		S.decals[i].img.ImageTransparency = 1
	end
	for _, tr in S.trails do
		if not tr.seen then
			tr.trail.Enabled = false
		end
		tr.seen = false
	end
end

local function beginFrame(S: Scene)
	table.clear(S.used)
	S.nBeams = 0
	S.nSprites = 0
	S.nDecals = 0
end

local function freeScene(S: Scene)
	S.dead = true
	for _, list in S.vols do
		for _, v in list do
			freeVol(v)
		end
	end
	for _, b in S.beams do
		freePart(b.holder)
	end
	for _, sp in S.sprites do
		freePart(sp.holder)
	end
	for _, d in S.decals do
		freePart(d.part)
	end
	for _, tr in S.trails do
		local holder = tr.holder
		tr.trail.Enabled = false
		task.delay(tr.trail.Lifetime + 0.1, function()
			freePart(holder)
		end)
	end
end

-- the sample's shared building blocks ---------------------------------------------------------------------------

-- burst once at sample time t0 (engine burst(); neon toon: particles in the set colour, smoke stays black)
local function burst(S: Scene, key: string, t0: number, b: Burst)
	if S.s >= t0 then
		once(S, key, function()
			emit(b, S.scale)
		end)
	end
end

-- crunch(): white snap sparks, black smoke kick, a dark core, a contrast spike, light, shake
local function crunch(S: Scene, t0: number, pos: Vector3, pw: number, seed: string, normal: Vector3?)
	local age = S.s - t0
	if age < 0 then
		return
	end
	local pn = math.min(pw, 1)
	burst(S, seed .. "c1", t0, {
		n = 8 * pn,
		pos = pos,
		dir = normal,
		spread = 1,
		speed = 20 * pw,
		drag = 7,
		life = 0.14,
		s0 = 0.14,
		s1 = 0.03,
		col = S.wrap.Core, -- engine crunch(): #ffffff -> pl.core, a 2
		col2 = S.wrap.Core,
		kind = "Ember",
		a = 2,
	})
	burst(S, seed .. "c2", t0, {
		n = 6 * pn,
		pos = pos,
		dir = normal,
		spread = 0.9,
		speed = 7 * pw,
		drag = 6,
		life = 0.45,
		s0 = 0.5 * pw,
		s1 = 1.4 * pw,
		col = Cfg.Smoke,
		kind = "Smoke",
	})
	-- darkCore(): a black orb in a coloured rim
	local life = 0.34 + 0.1 * pw
	if age < life then
		local k = age / life
		sphere(S, pos, 1.2 * pw * (0.35 + 0.65 * eo(clamp(k * 2.2))), (1 - ei(k)) * 1.1)
	end
	once(S, seed .. "cp", function()
		contrastPulse(pos, pw)
		flashLight(pos, S.wrap.Hot, 16 * pw / 4, 14, 0.3)
		cameraKick(pos, pw, S.attacker)
	end)
end

-- the toon impact stack (toon.js impact(), style C)
local function toonImpact(
	S: Scene,
	t0: number,
	pos: Vector3,
	size: number,
	rings: number,
	life: number,
	normal: Vector3,
	spikesOnly: boolean
)
	local age = S.s - t0
	if age < 0 then
		return
	end
	local nrm = unit(normal, UP)
	if not spikesOnly and age < life then
		local k = age / life
		local g = eo(clamp(age / 0.16))
		local w = size * (0.5 + 0.6 * g + 0.15 * k)
		toon(
			S,
			"ToonCrown",
			alongY(pos, nrm),
			Vector3.new(w, size * (0.2 + 1.0 * g) * (1 - 0.25 * k), w),
			1 - sm(0.25, 1, k)
		)
	end
	if not spikesOnly and age < life * 0.8 then
		local k = age / (life * 0.8)
		local g = eo(clamp(age / 0.1))
		local w = size * (0.6 + 1.3 * g)
		toon(S, "ToonCup", alongY(pos, nrm), Vector3.new(w, size * (0.3 + 0.6 * g), w), 1 - sm(0.15, 1, k))
	end
	for i = 0, rings - 1 do
		local a = age - i * 0.07
		local RL = 0.55 + i * 0.15
		if a >= 0 and a <= RL then
			local k = a / RL
			local w = size * (0.6 + (2.6 + i) * eo(k))
			toon(
				S,
				"ToonRing",
				alongY(pos + nrm * (0.05 + i * 0.25), nrm, i * 1.3),
				Vector3.new(w, size * (1.4 - k), w),
				1 - sm(0.3, 1, k)
			)
		end
	end
	if age < 0.42 then
		local k = age / 0.42
		toon(S, "ToonSpikes", alongY(pos, nrm), Vector3.one * size * (0.6 + 2.6 * eo(k)), 1 - sm(0.2, 1, k))
	end
end

-- engine toonHits(): big = ground stack under the target; small = spikes + 1 ring at chest toward the attacker
local function toonHit(S: Scene, t0: number, pos: Vector3, big: boolean, toward: Vector3?)
	local T = Cfg.Toon
	if big then
		toonImpact(S, t0, ground(pos), T.Big.Size, T.Big.Rings, T.Big.Life, UP, false)
	else
		local to = unit(flat(toward or -Vector3.xAxis), -Vector3.xAxis)
		local base = ground(pos) + UP * T.Small.Height + to * 0.5
		toonImpact(S, t0, base, T.Small.Size, T.Small.Rings, T.Small.Life, to + UP * 0.35, true)
	end
end

-- tumbling star debris that lands (archer.js debris(), kind 'bit')
local function debris(
	S: Scene,
	t0: number,
	pos: Vector3,
	dir: Vector3,
	n: number,
	speed: number,
	life: number,
	size: number,
	seed: number,
	spread: number?,
	grav: number?
)
	local age = S.s - t0
	if age < 0 or age > life then
		return
	end
	local g = grav or -14
	local r = rng(seed)
	local base = unit(dir, UP)
	local tmp = if math.abs(base.Y) < 0.9 then UP else Vector3.xAxis
	local u = unit(tmp:Cross(base))
	local w = base:Cross(u)
	local floorY = ground(pos).Y + 0.08
	for i = 1, math.floor(n * S.scale + 0.5) do
		local th = r() * TAU
		local ph = (spread or 1) * math.acos(1 - r() * 2 * 0.5)
		local sp = speed * (0.45 + 0.8 * r())
		local sz = size * (0.5 + 0.8 * r())
		local sx, sy = r() * 9, r() * 9
		local d = base * math.cos(ph) + u * (math.sin(ph) * math.cos(th)) + w * (math.sin(ph) * math.sin(th))
		local drag = 1.2
		local dd = (1 - math.exp(-drag * age)) / drag
		local p = pos + d * sp * dd + UP * (0.5 * g * age * age)
		local spin = age
		if p.Y < floorY then
			p = Vector3.new(p.X, floorY, p.Z)
			spin = math.min(age, 0.5)
		end
		local k = age / life
		bit(S, p, sz * (1 - sm(0.65, 1, k)), sx + spin * 9, sy + spin * 7, (i - 1) % 3 == 0)
	end
end

-- release(): muzzle funnel + torus at the bow, flash, star burst, star bits
local function release(S: Scene, t0: number, tip: Vector3, f: Vector3, pw: number, seed: string)
	local age = S.s - t0
	if age < 0 or age > 0.55 then
		return
	end
	local k = clamp(age / 0.3)
	if k < 1 then
		cone(S, tip - f * 0.2, f, lerp(0.5, 2.2 * pw, eo(k)), lerp(0.15, 0.6 * pw, eo(k)), 0.8 * (1 - k))
		torus(S, tip + f * lerp(0.3, 1.8 * pw, eo(k)), f, lerp(0.2, 0.6 * pw, eo(k)), 0.9 * (1 - k))
	end
	burst(S, seed .. "r1", t0, {
		n = 1,
		pos = tip,
		speed = 0,
		life = 0.16,
		s0 = 0.9 * pw,
		s1 = 1.7 * pw,
		col = S.wrap.Core, -- the string flash is white-hot (pl.core)
		kind = "Flash",
		a = 0.7,
	})
	burst(S, seed .. "r2", t0, {
		n = 5,
		pos = tip,
		dir = f,
		spread = 0.55,
		speed = 6,
		drag = 4,
		life = 0.45,
		s0 = 0.45,
		s1 = 0.1,
		col = S.wrap.Core,
		col2 = S.wrap.Main,
		kind = "Star",
		a = 1.1,
	})
	-- the sample's release debris: star bits that tumble and land
	debris(S, t0, tip, f + UP * 0.4, math.floor(5 * pw + 0.5), 5, 0.6, 0.1, #seed * 13 + 2, 0.6, -9)
	once(S, seed .. "rl", function()
		flashLight(tip, S.wrap.Main, 9 / 4, 10, 0.55)
	end)
end

-- charge(): growing bolt at the tip, contracting tori, inward star burst; returns k
local function charge(S: Scene, t0: number, t1: number, tip: Vector3, f: Vector3, pw: number, seed: string): number
	if S.s < t0 or S.s > t1 then
		return 0
	end
	local k = sm(t0, t1, S.s)
	bolt(S, tip, f, 0.5 + 0.9 * k * pw, 0.2 + 0.3 * k * pw, k)
	sprite(S, "Glow", tip, 0.8 + 2.2 * k * pw, 0.4 * k)
	for i = 0, 2 do
		local kk = ((S.s - t0) * 2.2 + i / 3) % 1
		torus(S, tip + f * 0.3, f, (1 - kk) * 1.4 * pw + 0.2, 0.7 * k * kk)
	end
	burst(S, seed .. "ch", t0, {
		n = 16,
		pos = tip,
		inward = 2.6 * pw,
		speed = 0,
		life = math.max(0.15, t1 - t0),
		s0 = 0.5,
		s1 = 0.1,
		col = S.wrap.Main,
		kind = "Star",
	})
	return k
end

-- flight(): arrow B + bolt volume + trail + star bits behind the head (style B); returns the head
local function flight(
	S: Scene,
	t0: number,
	t1: number,
	p0: Vector3,
	p1: Vector3,
	seed: string,
	size: number?,
	arc: number?,
	curve: Vector3?,
	seedN: number?
): Vector3?
	local s = S.s
	if s < t0 or s > t1 + 0.02 then
		return nil
	end
	local sc = size or 1
	local function at(tt: number): Vector3
		local k = clamp((tt - t0) / (t1 - t0))
		local p = p0:Lerp(p1, k)
		p += UP * ((arc or 0) * 4 * k * (1 - k))
		if curve then
			p += curve * (4 * k * (1 - k))
		end
		return p
	end
	local k = clamp((s - t0) / (t1 - t0))
	local head = at(s)
	local dir = unit(at(math.min(t1, s + 0.01)) - at(math.max(t0, s - 0.01)), unit(p1 - p0))
	if k < 1 then
		arrowAt(S, head - dir * 1.7 * sc, dir, sc)
		bolt(S, head - dir * 0.4 * sc, dir, 1.1 * sc, 0.3 * sc, 1)
	end
	local side = unit(UP:Cross(dir), Vector3.xAxis)
	local up2 = unit(side:Cross(dir), UP)
	trail(S, seed, head + up2 * 0.12 * sc, head - up2 * 0.12 * sc, 0.9, Cfg.Flight.TrailSeconds)
	local r = rng(seedN or (#seed * 131 + math.floor(t0 * 1000)))
	for i = 0, 4 do
		local tt = s - i * 0.028
		if tt < t0 then
			break
		end
		local p = at(tt) + side * (r() - 0.5) * 0.7 * sc + up2 * (r() - 0.5) * 0.7 * sc
		bit(S, p, 0.1 * sc * (1 - i / 6), tt * 20 + i, i)
		sprite(S, "StarStill", p, 0.5 * sc * (1 - i / 6), 0.9, S.wrap.Core)
	end
	return head
end

-- hit(): crunch, flash, 3D shock tori, backward funnel, orb, ground ring; style B: star debris, constellation
-- cage, light pillar, star sigil; neon toon: the cel impact stack (+ 2 inverted frames when big)
local function hit(
	S: Scene,
	t0: number,
	pos: Vector3,
	pw0: number,
	dir0: Vector3?,
	seed: string,
	big: boolean?,
	toward: Vector3?
)
	local age = S.s - t0
	if age < 0 or age > Cfg.HitDrawSeconds then
		return
	end
	local pw = pw0 * 1.3 * Cfg.ImpactScale
	local fl = math.exp(-age * 9)
	local pn = math.min(pw, 1)
	local dir = unit(dir0 or Vector3.xAxis)
	local back = -dir
	crunch(S, t0, pos, pw, seed, back)
	burst(S, seed .. "h1", t0, {
		n = 1,
		pos = pos,
		speed = 0,
		life = 0.26,
		s0 = 1.4 * pw,
		s1 = 2.6 * pw,
		col = S.wrap.Main,
		kind = "Flash",
		a = 0.6,
	})
	local k = clamp(age / 0.4)
	if k < 1 then
		torus(S, pos, dir, lerp(0.3, 1.8 * pw, eo(k)), 0.9 * (1 - k))
		torus(S, pos + dir * 0.5 * eo(k), dir + UP * 0.7, lerp(0.2, 1.3 * pw, eo(k)), 0.6 * (1 - k))
		cone(S, pos - dir * 0.4, dir, lerp(0.4, 2.2 * pw, eo(k)), lerp(0.2, 1 * pw, eo(k)), 0.5 * (1 - k))
	end
	local sk = clamp(age / 0.3)
	if sk < 1 then
		sphere(S, pos, lerp(0.3, 1.3 * pw, eo(sk)), (1 - sk) * 0.7)
	end
	local g = ground(pos)
	local rk = clamp(age / 0.5)
	if rk < 1 then
		ring(S, g + UP * 0.06, lerp(0.4, 2.4 * pw, eo(rk)), 0.8 * (1 - rk))
	end
	-- starfall: star shards, a constellation cage snapping round the target, a light pillar, the star sigil
	-- the triangle confetti: 3D star bits (white, every third blue) that tumble out and land on the floor
	debris(S, t0, pos, back + UP * 0.6, math.floor(16 * pn + 0.5), 9 * pw, 1.1, 0.12 * pw, #seed * 17 + 11, 1.2)
	if age < 1 then
		heroLayer = true -- the constellation keeps the reserved budget (phones drop other layers first)
		local r = rng(#seed * 17 + 15)
		local pts = {}
		for i = 1, 7 do
			local an, el, d = r() * TAU, r() * 1.6 - 0.5, (1.1 + r() * 1.2) * pw
			pts[i] = pos + Vector3.new(math.cos(an) * d, el * d, math.sin(an) * d)
		end
		local a = (1 - age) * sm(0, 0.08, age)
		for i = 1, 6 do
			beam(S, pts[i], pts[i + 1], 0.15, a, S.wrap.Core)
		end
		beam(S, pts[7], pts[1], 0.15, a, S.wrap.Main)
		for _, p in pts do
			bit(S, p, 0.16, S.s * 4, S.s * 3)
			sprite(S, "StarStill", p, 0.9, a, S.wrap.Core)
		end
		heroLayer = false
	end
	if age < 1.2 then
		pillar(S, g, 0.5 * pw * (1 - age / 1.2) + 0.1, 7, 0.55 * (1 - age / 1.2))
	end
	decal(S, "StarSigil", g + UP * 0.03, 2.2 * pw, 1.1 * sm(0, 0.1, age) * (1 - sm(1, 2, age)), age * 0.5)
	toonHit(S, t0, pos, big == true, toward)
	if fl > 0.9 then
		once(S, seed .. "hs", function()
			hitStop(big == true, S.attacker)
		end)
	end
end

-- mark(): two crossed orbit tori + a spinning bolt pointing down + a glow
local function mark(S: Scene, p: Vector3, a: number, seed: number)
	if a <= 0.01 then
		return
	end
	local t = S.s
	torus(S, p, Vector3.new(math.sin(t * 2 + seed), 1, math.cos(t * 2 + seed)), 0.75, a)
	torus(S, p, Vector3.new(math.cos(t * 3), 0.3, math.sin(t * 3)), 0.6, a * 0.8, nil, true)
	bolt(S, p + UP * (0.9 + 0.15 * math.sin(t * 6)), -UP, 0.55, 0.22, a)
	sprite(S, "Glow", p, 1.4, a * 0.4)
end

local function reticle(S: Scene, p: Vector3, a: number, R: number)
	if a <= 0 then
		return
	end
	decal(S, "StarSigil", Vector3.new(p.X, p.Y + 0.04, p.Z), R, a * 0.9, S.s * 0.8)
	torus(S, Vector3.new(p.X, p.Y + 0.08, p.Z), UP, R * 1.05, a * 0.7, nil, true)
end

-- THE ARCHER'S FRAME ------------------------------------------------------------------------------------------

local function handOf(character: Model?, name: string): Vector3?
	if not character then
		return nil
	end
	local part = character:FindFirstChild(name)
	if part and part:IsA("BasePart") then
		return part.Position
	end
	return nil
end

-- the aim direction: the server's aim when given, else the root's facing (flat)
local function facing(character: Model?, aim: Vector3?): Vector3
	if aim and aim.Magnitude > 0.01 then
		return aim.Unit
	end
	local root = rootOf(character)
	return if root then unit(flat(root.CFrame.LookVector)) else Vector3.zAxis
end

-- bowTip(): the nocked arrow's tip, Cfg.BowTipForward ahead of the drawing hand
local function bowTip(character: Model?, dir: Vector3): Vector3
	local hand = handOf(character, "RightHand")
	if hand then
		return hand + dir * Cfg.BowTipForward
	end
	local root = rootOf(character)
	return (if root then root.Position else Vector3.zero) + UP * Cfg.HandHeight + dir * Cfg.BowTipForward
end

local function chestOf(model: Instance?): Vector3?
	local root = rootOf(model)
	if root then
		return root.Position + UP * 0.6
	end
	if typeof(model) == "Instance" and model:IsA("Model") then
		return model:GetPivot().Position
	end
	return nil
end

-- the sample time of a scene this frame (windup maps From -> Release, then 1:1)
local function sampleTime(seg: Cfg.Segment, windup: number, elapsed: number): number
	if windup > 0.001 and elapsed < windup then
		return seg.From + (seg.Release - seg.From) * (elapsed / windup)
	end
	return seg.Release + (elapsed - math.max(windup, 0))
end

local function windupSeconds(actionId: string): number
	local kit: any = Kits.get("Archer")
	local action = if kit and kit.Actions then kit.Actions[actionId] else nil
	if action and type(action.Windup) == "number" then
		return action.Windup
	end
	for _, skill in ClassSkillConfig.Skills do
		if skill.Id == actionId and type(skill.Action.Windup) == "number" then
			return skill.Action.Windup
		end
	end
	return 0.2
end

local function newScene(
	move: string,
	attacker: Model?,
	seg: Cfg.Segment,
	windup: number,
	fx: (Scene, number) -> ()
): Scene
	local scale, _, extras = quality()
	local S: Scene = {
		move = move,
		wrap = ArcherFX.wrapFor(attacker),
		scale = scale,
		extras = extras,
		attacker = attacker,
		s = seg.From,
		started = os.clock(),
		seg = seg,
		windup = windup,
		life = seg.To,
		dead = false,
		vols = {},
		used = {},
		beams = {},
		nBeams = 0,
		sprites = {},
		nSprites = 0,
		decals = {},
		nDecals = 0,
		trails = {},
		fired = {},
		data = {},
		fx = fx,
	}
	table.insert(scenes, S)
	return S
end

-- the move's sounds, placed like the final sound clips (sfx-picked/final): the windup file starts at sample
-- time WindupAt (its release point lands on the scene's release, so a clip's Hit marker moves it too), and
-- the hit file's loudest point (HitPeak) lands on the sample's hit time
local HIT_AT: { [string]: number } =
	{ AR1 = 1.63, AR2 = 1.5, AR4 = 2.57, AR5 = 1.27, AR6 = 0.67, AR7 = 0.87, AR8 = 3.07 }
local function sounds(S: Scene, at: () -> Vector3, windupTo: number?, hitToo: boolean)
	local snd = Cfg.Sounds[S.move]
	if not snd then
		return
	end
	local w = snd.WindupAt
	local fileFrom = math.max(0, S.seg.From - w)
	local fileTo = if windupTo then windupTo - w else nil
	if fileTo == nil or fileTo > fileFrom then
		if S.seg.Release >= w then
			-- real seconds left to the release vs the file's seconds from its slice start to the release
			local fileRel = S.seg.Release - w
			local left = S.windup - (os.clock() - S.started)
			if left <= fileRel - fileFrom then
				once(S, "sw", function()
					playSound(snd.Windup, at(), math.max(fileFrom, fileRel - math.max(left, 0)), fileTo, S.attacker)
				end)
			end
		elseif S.s >= w then
			once(S, "sw", function()
				playSound(snd.Windup, at(), S.s - w, fileTo, S.attacker)
			end)
		end
	end
	local hitAt = HIT_AT[S.move]
	if hitToo and hitAt and S.s >= hitAt - snd.HitPeak then
		once(S, "sh", function()
			playSound(snd.Hit, at(), nil, nil, S.attacker)
		end)
	elseif not hitToo and snd.ChainHit and S.data.part then
		-- the combo's earlier shots: the opening of the hit file at their own landing, same loudness
		local land = snd.ChainHit.At[S.data.part]
		if land and S.s >= land - snd.HitPeak then
			once(S, "sh", function()
				playSound(snd.Hit, at(), 0, snd.ChainHit.Seconds, S.attacker)
			end)
		end
	end
end

-- MOTION LAYER (motion.js) ------------------------------------------------------------------------------------

type Motion = {
	character: Model,
	spec: any,
	scene: Scene,
	joint: Instance,
	base: CFrame,
	endedAt: number?,
	clip: boolean, -- an animation clip moves the body: only the ghosts, dust and slide layers draw
}
local motions: { [Model]: Motion } = {}
local ghostParts: { { part: BasePart, started: number } } = {} -- faded in step()

local function term(t: number, tm: { any }): number
	local kind = tm[1]
	if kind == "kf" then
		return kf(t, tm[2])
	elseif kind == "arc" then
		local a, b, h = tm[2], tm[3], tm[4]
		return if t > a and t < b then math.sin(math.pi * (t - a) / (b - a)) * h else 0
	elseif kind == "leap" then
		local a, b, h = tm[2], tm[3], tm[4]
		return if t > a and t < b then math.sin(math.pi * sm(a, b, t)) * h else 0
	end
	return 0
end

local function channel(spec: any, name: string, t: number): number
	local list = spec[name]
	if not list then
		return 0
	end
	local v = 0
	for _, tm in list do
		v += term(t, tm)
	end
	return v
end

-- the joint the whole body hangs from: R15 LowerTorso.Root (Motor6D C0) or the rigged body's LowerTorso bone
local function rootJoint(character: Model): (Instance?, CFrame?)
	local lower = character:FindFirstChild("LowerTorso")
	local motor = if lower then lower:FindFirstChild("Root") else nil
	local visual = character:FindFirstChild(ModelSwapConfig.VisualName)
	if visual and visual:GetAttribute(ModelSwapConfig.RiggedAttribute) == true then
		local bone = visual:FindFirstChild("LowerTorso", true)
		if bone and bone:IsA("Bone") then
			return bone, bone.CFrame
		end
	end
	if motor and motor:IsA("Motor6D") then
		return motor, motor.C0
	end
	return nil, nil
end

local function applyJoint(m: Motion, offset: CFrame)
	local j = m.joint
	if j:IsA("Motor6D") then
		j.C0 = offset * m.base
	elseif j:IsA("Bone") then
		j.CFrame = offset * m.base
	end
end

local function startMotion(character: Model, move: string, S: Scene, actionId: string)
	if not Cfg.Motion.Enabled then
		return
	end
	-- ARI's acrobatic clips (side-hops, flips, slides) are the body motion when they play; the sample's
	-- root offsets stand in only while the action has no clip
	local clip = CharacterAnimator.playsAttack(character, actionId)
	local spec = Cfg.Motion.Specs[move]
	if not spec then
		return
	end
	local old = motions[character]
	if old then
		applyJoint(old, CFrame.identity) -- the next move starts from rest
	end
	local joint, base = rootJoint(character)
	if not joint or not base then
		return
	end
	motions[character] = { character = character, spec = spec, scene = S, joint = joint, base = base, clip = clip }
end

-- the body offset this frame, in the root's space (sample: dx forward, dy up, dz right)
local function motionOffset(spec: any, t: number, weight: number): CFrame
	local dx, dy, dz = channel(spec, "dx", t), channel(spec, "dy", t), channel(spec, "dz", t)
	local pitch = channel(spec, "pitch", t) + channel(spec, "lean", t)
	local yaw, roll = channel(spec, "yaw", t), channel(spec, "roll", t)
	-- root space: forward = -Z, right = +X; a positive X rotation lifts the nose (= the sample's negative pitch)
	return CFrame.new(dz * weight, dy * weight, -dx * weight)
		* CFrame.Angles(-pitch * weight, yaw * weight, -roll * weight)
end

-- afterimages: the body's biggest visible parts, cloned as set-colour neon ghosts that fade (engine afterimage())
local function ghost(character: Model, wrap: Wrap)
	local parts: { BasePart } = {}
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.9 and d.Name ~= "HumanoidRootPart" and d.Size.Magnitude > 0.3 then
			table.insert(parts, d)
		end
	end
	table.sort(parts, function(a, b)
		return a.Size.Magnitude > b.Size.Magnitude
	end)
	for i = 1, math.min(#parts, Cfg.Motion.MaxGhostParts) do
		local src = parts[i]
		if partsFull() then
			return
		end
		local ok, clone = pcall(function()
			return src:Clone()
		end)
		if not ok or not clone then
			continue
		end
		local p = clone :: BasePart
		for _, c in p:GetChildren() do
			if not c:IsA("SpecialMesh") and not c:IsA("DataModelMesh") then
				c:Destroy()
			end
		end
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = wrap.Main
		if p:IsA("MeshPart") then
			p.TextureID = ""
		end
		p.Transparency = Cfg.Motion.GhostTransparency
		p.CFrame = src.CFrame
		p.Parent = fxFolder()
		liveParts += 1
		table.insert(ghostParts, { part = p, started = os.clock() })
	end
end

local function stepMotion(m: Motion): boolean
	local S = m.scene
	local t = S.s
	local life = S.life
	local weight = 1
	if t > life then
		if not m.endedAt then
			m.endedAt = os.clock()
		end
		local k = (os.clock() - (m.endedAt :: number)) / Cfg.Motion.SettleSeconds
		if k >= 1 then
			applyJoint(m, CFrame.identity)
			return false
		end
		weight = 1 - eo(k)
		t = life
	end
	if not m.character.Parent or not m.joint.Parent then
		return false
	end
	if not m.clip then
		applyJoint(m, motionOffset(m.spec, t, weight))
	end
	-- afterimages through the fast parts, every GhostEvery sample seconds
	for gi, w in m.spec.ghosts or {} do
		if t >= w[1] and t <= w[2] then
			local slot = math.floor(t / Cfg.Motion.GhostEvery)
			once(S, `g{gi}_{slot}`, function()
				ghost(m.character, S.wrap)
			end)
		end
	end
	local root = rootOf(m.character)
	if root then
		local feet = ground(root.Position)
		-- landings / take-offs: dust ring + smoke puff at the feet
		for di, d in m.spec.dust or {} do
			if t >= d then
				local key = `d{di}`
				if not S.fired[key] then
					S.data[key] = feet
				end
				burst(S, key, d, {
					n = 9,
					pos = feet + UP * 0.15,
					dir = UP,
					spread = 1.4,
					hemi = true,
					speed = 5,
					drag = 4,
					grav = -1,
					life = 0.8,
					s0 = 0.6,
					s1 = 1.8,
					col = Cfg.Smoke,
					kind = "Smoke",
					a = 0.7,
				})
				local rk = clamp((t - d) / 0.35)
				if rk < 1 and S.data[key] then
					ring(S, S.data[key] + UP * 0.08, 0.4 + 2.2 * eo(rk), 0.5 * (1 - rk))
				end
			end
		end
		-- slides: smoke puffs every .06 s + sparks
		for si, w in m.spec.slide or {} do
			if t >= w[1] and t <= w[2] then
				local slot = math.floor(t / 0.06)
				burst(S, `s{si}_{slot}a`, w[1], {
					n = 3,
					pos = feet + UP * 0.15,
					dir = UP,
					spread = 1,
					hemi = true,
					speed = 3,
					drag = 3,
					life = 0.6,
					s0 = 0.5,
					s1 = 1.4,
					col = Cfg.Smoke,
					kind = "Smoke",
					a = 0.6,
				})
				burst(S, `s{si}_{slot}b`, w[1], {
					n = 2,
					pos = feet + UP * 0.15,
					dir = UP,
					spread = 1,
					hemi = true,
					speed = 6,
					drag = 3,
					grav = -10,
					life = 0.4,
					s0 = 0.12,
					s1 = 0.04,
					col = S.wrap.Main,
					kind = "Ember",
				})
			end
		end
	end
	return true
end

-- THE MOVES (archer.js MOVES[id].fx, style B) ------------------------------------------------------------------

-- per archer: the projectile of the current scene (so a shot's flight layers follow the real arrow)
local current: { [Model]: Scene } = setmetatable({}, { __mode = "k" }) :: any

type Shot = {
	id: number,
	origin: Vector3,
	dir: Vector3,
	speed: number,
	lifetime: number,
	started: number,
	stopAt: number?,
	owner: Model?,
	actionId: string,
	scene: Scene?,
}
local shots: { [number]: Shot } = {}

-- AR1 shots 1-2: release, then the stake that stays on the target (bolt + torus) until the combo's end
local function fxShot(S: Scene, s: number)
	local A = S.attacker
	local d = S.data
	local dir = d.dir :: Vector3
	local part = d.part :: number
	local rel = S.seg.Release
	sounds(S, function()
		return chestOf(A) or Vector3.zero
	end, S.seg.To, part == 3)
	if part == 3 then
		charge(S, 0.9, 1.38, bowTip(A, dir), dir, 1.2, "c3")
		release(S, rel, bowTip(A, dir), dir, 1.4, "r3")
	else
		release(S, rel, bowTip(A, dir), dir, 1, `r{part}`)
	end
	for i, h in d.hits do
		local tgt = h.target :: Model
		local pos = (chestOf(tgt) or h.pos) :: Vector3
		if part == 3 then
			-- the split's three bolts detonate together on the two stakes and the centre
			local offs =
				{ Vector3.new(0, 0.45, 0) + h.side * 0.35, Vector3.new(0, -0.35, 0) - h.side * 0.3, Vector3.zero }
			for j = 1, 3 do
				hit(
					S,
					h.t + (j - 1) * 0.015,
					pos + offs[j],
					if j == 3 then 1.25 else 0.8,
					h.dir,
					`h{i}_{j}`,
					j == 3,
					h.from
				)
			end
		else
			hit(S, h.t, pos, 0.55, h.dir, `h{i}`, false, h.from)
			if s > h.t and s < h.t + 1.25 then
				local stake = pos
					+ UP * (if part == 1 then 0.45 else -0.35)
					+ h.side * (if part == 1 then 0.35 else -0.3)
				bolt(S, stake - h.dir * 0.5, h.dir, 0.7, 0.18, 0.9 + 0.1 * math.sin(s * 20))
				torus(S, stake, h.dir, 0.35 + 0.05 * math.sin(s * 14 + i), 0.9)
			end
		end
	end
end

-- AR2: the charged bolt tears a trench and a beam through the line; each target is marked, the marks pop
local function fxPierce(S: Scene, s: number)
	local A = S.attacker
	local d = S.data
	local dir = d.dir :: Vector3
	sounds(S, function()
		return chestOf(A) or Vector3.zero
	end, nil, true)
	release(S, 1.25, bowTip(A, dir), dir, 1.8, "r")
	local p0 = d.origin :: Vector3?
	if p0 and s > 1.25 then
		local head = d.head or p0
		if win(s, 1.25, 2.1) then
			local a = 1 - sm(1.6, 2.1, s)
			beam(S, p0, head, 1, a * 0.8)
			local L = (head - p0).Magnitude
			for i = 0, 4 do
				local z = (i + 0.5) / 5 * L
				torus(S, p0 + dir * z, dir, 1.1 + 0.3 * math.sin(s * 20 + i), a * 0.6)
			end
		end
		-- trench: a glowing groove + broken slabs along the shot (16 studs revealed over .35 s)
		local tk = sm(1.25, 1.6, s)
		local ta = 1 - sm(2.6, 3.2, s)
		if ta > 0 then
			local g0 = ground(p0)
			local fdir = unit(flat(dir))
			local side = unit(UP:Cross(fdir))
			for i = 0, 8 do
				local x = 2 + i * 1.6
				if x > 2 + tk * 16 then
					break
				end
				local r = rng(200 + i)
				local sd = if r() > 0.5 then 1 else -1
				slab(
					S,
					g0 + fdir * x + side * sd * (0.7 + r() * 0.3) - UP * 0.1,
					(0.5 + r() * 0.6) * ta,
					0.45,
					r() * 3,
					(r() - 0.5) * 0.8
				)
				ring(S, g0 + fdir * x + UP * 0.05, 0.6, 0.6 * ta)
			end
			beam(S, g0 + fdir * 2 + UP * 0.1, g0 + fdir * (2 + tk * 16) + UP * 0.1, 0.6, 0.7 * ta)
		end
	end
	for i, h in d.hits do
		local pos = (chestOf(h.target) or h.pos) :: Vector3
		hit(S, h.t, pos, if i == 3 then 1.2 else 0.8, h.dir, `h{i}`, i == 3, h.from)
		local popAt = h.t + 0.93 + (i - 1) * 0.08
		local ma = sm(h.t + 0.1, h.t + 0.3, s) * (1 - sm(popAt - 0.05, popAt, s))
		mark(S, pos + UP * 2.1, ma, i)
		if s > popAt then
			hit(S, popAt, pos + UP * 0.6, 0.55, -UP, `p{i}`, false, h.from)
		end
	end
end

-- AR4 ARROW RAIN: sky vortex, three waves of bolts that stay as a fence, the last wave detonates the fence.
-- The composition is scaled to the game's rain radius (the sample's reticle is 3.8).
local function fxRain(S: Scene, s: number)
	local A = S.attacker
	local d = S.data
	local dir = d.dir :: Vector3
	sounds(S, function()
		return d.centre or chestOf(A) or Vector3.zero
	end, nil, true)
	local tip = bowTip(A, dir)
	release(S, 0.32, tip, dir, 1, "r")
	local C0 = d.centre :: Vector3?
	if not C0 then
		return
	end
	local k = (d.radius or 3.8) / 3.8
	local fdir = unit(flat(dir))
	local side = unit(UP:Cross(fdir))
	-- the whole composition scales with the radius, heights too (a wide vortex at the sample's height sat
	-- on the camera, QUINN 12-05)
	-- the radius follows the zone, the heights stay the sample's: at 8 x k the portal sat above the game
	-- camera's view and never showed (QUINN 12-05 AR4)
	local function off(x: number, y: number, z: number): Vector3
		return fdir * x * k + UP * y + side * z * k
	end
	flight(S, 0.32, 0.62, tip, C0 + off(-2, 11, 0), "sky")
	local sky = C0 + UP * 8
	local sa = sm(0.6, 0.85, s) * (1 - sm(2.9, 3.4, s))
	if sa > 0 then
		heroLayer = true -- the sky portal is a hero layer
		cone(S, sky + UP * 2.5, -UP, 3, 3.6 * k, sa * 0.8)
		torus(S, sky, UP, 3.8 * k, sa)
		torus(S, sky - UP * 0.6, UP, 2.6 * k, sa * 0.8)
		sprite(S, "Glow", sky, 6 * k, 0.08 * sa * 4)
		heroLayer = false
	end
	reticle(S, C0, sm(0.6, 0.8, s) * (1 - sm(2.9, 3.4, s)), 3.8 * k)
	local det = 2.55
	local stakes: { { any } } = {}
	local waves = { 0.95, 1.45, 1.95 }
	local per = if S.extras then 6 else 4
	for wi, p0 in waves do
		local r = rng(math.floor(p0 * 100))
		for i = 0, per - 1 do
			local an, dd = r() * TAU, 1.2 + r() * 2.4
			local land = C0 + Vector3.new(math.cos(an) * dd * k, 0, math.sin(an) * dd * k)
			local tl = p0 + (r() - 0.5) * 0.14
			flight(S, tl - 0.22, tl, land + off(-2, 7.6, -0.8), land + UP * 0.4, `w{wi}_{i}`, 0.8)
			table.insert(stakes, { land, tl, an })
			local age = s - tl
			if age > 0 and age < 0.35 then
				torus(S, land + UP * 0.08, UP, lerp(0.1, 1, eo(age / 0.35)), 1 - age / 0.35, nil, true)
			end
			if S.extras then -- the low tier (phones) skips the landing chips: AR4 sat at 309/320 parts there
				debris(S, tl, land + UP * 0.2, UP, 3, 5, 0.6, 0.1, i + wi * 31, 0.6)
			end
		end
	end
	-- the fence: each landed stake stays (arrow + a short light post + a star on top) until the detonation
	for i, st in stakes do
		local land, tl = st[1] :: Vector3, st[2] :: number
		if s >= tl then
			local a = if s < det then 1 else 1 - sm(det, det + 0.15, s)
			if a > 0 then
				if s < det + 0.1 then
					arrowAt(S, land + off(0.36, 0.9, 0.15), unit(-(off(0.38, 0, 0.15)) - UP), 0.8)
				end
				pillar(S, land, 0.12, 1.6 * a, 0.7 * a)
				bit(S, land + UP * 1.7, 0.14 * a, s * 3, i)
				if s > det and s < det + 0.5 then
					burst(S, `f{i}`, det + (i % 4) * 0.02, {
						n = 3,
						pos = land + UP * 0.6,
						dir = UP,
						spread = 0.5,
						speed = 7,
						drag = 2,
						life = 0.5,
						s0 = 0.6,
						s1 = 0.1,
						col = S.wrap.Core,
						col2 = S.wrap.Main,
						kind = "Star",
						a = 1.2,
					})
				end
			end
		end
	end
	if s > 1 and s < det then
		ring(S, C0 + UP * 0.05, 3.6 * k, 0.35 + 0.1 * math.sin(s * 8)) -- the slow zone
	end
	-- the waves' hits land on the real targets (the server's pulses)
	for i, h in d.hits do
		hit(S, h.t, (chestOf(h.target) or h.pos) :: Vector3, 0.6, Vector3.new(0.3, -1, 0.2), `h{i}`, false, h.from)
	end
	hit(S, det, C0 + UP * 1.6, 1.6, -UP, "det", true, nil)
	local dk = clamp((s - det) / 0.55)
	if dk > 0 and dk < 1 then
		heroLayer = true -- the closing dome is a hero layer
		torus(S, C0 + UP * 0.3, UP, lerp(1, 6.5, eo(dk)) * k, 1.3 * (1 - dk), nil, true)
		cone(S, C0, UP, lerp(1, 5, eo(dk)), lerp(2, 5, eo(dk)) * k, 0.9 * (1 - dk))
		heroLayer = false
	end
end

-- AR5 BACK LEAP: take-off gust, afterimage orbs along the leap, a star trap left behind, a shot from the air
-- at the nearest enemy, and the trap erupts (visual: the escape deals no damage in the game)
local function fxLeap(S: Scene, s: number)
	local A = S.attacker
	local d = S.data
	local root = rootOf(A)
	sounds(S, function()
		return (if root then root.Position else d.takeoff) :: Vector3
	end, nil, true)
	local takeoff = d.takeoff :: Vector3
	local fdir = d.dir :: Vector3
	local trap = takeoff - fdir * 0.4
	-- the leap arc (recorded root positions + the motion layer's height)
	if root and s <= 0.8 then
		table.insert(d.path, { s, root.Position })
	end
	local function arcP(tt: number): Vector3
		local best = takeoff
		for _, e in d.path do
			if e[1] <= tt then
				best = e[2]
			end
		end
		local k = sm(0.22, 0.78, tt)
		return Vector3.new(best.X, takeoff.Y, best.Z) + UP * (math.sin(math.pi * k) * 2.8)
	end
	local age = s - 0.22
	if age > 0 and age < 0.6 then
		local k = age / 0.6
		torus(S, ground(takeoff) + UP * 0.1, UP, lerp(0.4, 3.4, eo(k)), 1.2 * (1 - k), nil, true)
		cone(S, ground(takeoff), unit(fdir + UP * 0.5), lerp(0.5, 3, eo(k)), lerp(0.4, 1.8, eo(k)), 0.8 * (1 - k))
		crunch(S, 0.22, takeoff, 0.6, "tk", fdir)
	end
	if win(s, 0.22, 0.95) then
		for i = 0, 4 do
			local tt = s - i * 0.06
			if tt < 0.24 then
				break
			end
			sphere(S, arcP(tt), 1.05, 0.45 * (1 - i / 5))
		end
		local p = arcP(math.min(s, 0.78))
		trail(S, "leap", p + UP * 1.4, p - UP * 1.6, 1 - sm(0.7, 0.95, s), 0.25)
	end
	-- the trap: a spinning star in a tilted ring over a star sigil, armed until it erupts
	local g = ground(trap)
	local ta = sm(0.25, 0.4, s) * (1 - sm(1.25, 1.3, s))
	if ta > 0 then
		local sp = s * 6
		bit(S, g + UP * 0.6, 0.4 * ta, sp, sp * 0.7)
		torus(S, g + UP * 0.6, Vector3.new(math.sin(sp), 1, math.cos(sp)), 0.7, ta)
		torus(S, g + UP * 0.08, UP, 1.2 + 0.1 * math.sin(s * 10), ta * 0.9, nil, true)
		decal(S, "StarSigil", g + UP * 0.04, 1.4, ta, s)
	end
	-- the aerial shot at the apex, down at the nearest enemy's feet
	local foe = d.foe :: Vector3?
	if foe then
		local from = arcP(0.48) + UP * 2.6 - fdir * 0.8
		release(S, 0.48, from, unit(foe - from), 1, "ar")
		flight(S, 0.48, 0.62, from, foe + UP * 0.5, "air")
		hit(S, 0.62, foe + UP * 1.2, 0.6, unit(fdir - UP), "ah", false, nil)
	end
	-- the trap erupts
	hit(S, 1.25, g + UP * 1.4, 1.3, UP, "trap", true, nil)
	local ek = clamp((s - 1.25) / 0.6)
	if ek > 0 and ek < 1 then
		cone(S, g, UP, lerp(0.5, 6, eo(ek)), lerp(0.5, 1.6, eo(ek)), 1 - ek)
		pillar(S, g, 0.8 * (1 - ek) + 0.1, 6, 0.6 * (1 - ek))
	end
end

-- AR6 FAN VOLLEY: five bolts fan out, the ones that hit ricochet to the next enemy, a fan of light on the floor
local function fxFan(S: Scene, s: number)
	local A = S.attacker
	local d = S.data
	local dir = unit(flat(d.dir :: Vector3))
	sounds(S, function()
		return chestOf(A) or Vector3.zero
	end, nil, true)
	local p0 = bowTip(A, dir)
	release(S, 0.45, p0, dir, 1.5, "r")
	local range = d.range or 9
	local half = math.rad((d.angle or 70) / 2)
	-- the five fan lanes (sample: arrows to points 8-9.4 ahead, spread over the cone)
	local lanes = {}
	for i = -2, 2 do
		local a = half * i / 2 * 0.9
		local lane = CFrame.fromAxisAngle(UP, -a):VectorToWorldSpace(dir)
		table.insert(lanes, lane)
	end
	local hitAt = 0.66
	for li, lane in lanes do
		local hp = p0 + lane * math.min(range, 9.4) + UP * 0.9
		if not d.laneHit[li] then
			flight(S, 0.45, hitAt, p0, hp, `l{li}`)
			if s > hitAt then
				arrowAt(S, ground(hp) + lane * 0.2 + UP * 0.9, unit(lane * 0.5 - UP), 1)
			end
		end
	end
	for i, h in d.hits do
		local hp = (chestOf(h.target) or h.pos) :: Vector3
		local tt = hitAt + (i - 1) * 0.012
		flight(S, 0.45, tt, p0, hp, `f{i}`)
		hit(S, tt, hp, 0.75, unit(hp - p0), `h{i}`, i == 1, h.from)
	end
	-- ricochets: 1 -> 2 -> 3 -> back to 1
	local n = math.min(#d.hits, 3)
	if n >= 2 then
		for i = 0, n - 1 do
			local a = (chestOf(d.hits[i + 1].target) or d.hits[i + 1].pos) + UP * 0.2
			local b = (chestOf(d.hits[(i + 1) % n + 1].target) or d.hits[(i + 1) % n + 1].pos) + UP * 0.2
			flight(S, 0.74 + i * 0.04, 0.98 + i * 0.03, a, b, `rc{i}`, 0.7, 0.8)
			local ba = sm(0.74, 0.8, s) * (1 - sm(1.2, 1.5, s))
			beam(S, a, b, 0.2, ba * 0.6, S.wrap.Hot)
			hit(S, 0.98 + i * 0.03, b, 0.5, unit(b - a), `rh{i}`, false, a)
		end
	end
	-- the fan on the floor: a flat funnel + five lines that keep slowing
	local fk = sm(0.45, 0.62, s) * (1 - sm(2.2, 2.7, s))
	if fk > 0 then
		local g = ground(p0)
		-- the sample's fresnel funnel (L 9, R 4.2) shows only its silhouette over the floor: two bright edge
		-- lines from the apex to the mouth. A ForceField volume read as a blue wedge in daylight (QUINN 12-05),
		-- so the edges are drawn as lines.
		local fl = math.min(range, 20)
		local fan = math.atan2(4.2, 9)
		for _, sgn in { -1, 1 } do
			local edge = CFrame.fromAxisAngle(UP, sgn * fan):VectorToWorldSpace(unit(flat(dir)))
			beam(S, g + UP * 0.15, g + edge * fl * math.sqrt(9 * 9 + 4.2 * 4.2) / 9 + UP * 0.15, 0.18, fk * 0.55)
		end
		for li, lane in lanes do
			-- the centre line is white-hot (pl.core), the others the set colour
			beam(
				S,
				g + UP * 0.1,
				g + lane * math.min(range, 20) + UP * 0.1,
				0.3,
				fk * 0.7,
				if li == 3 then S.wrap.Core else S.wrap.Main
			)
		end
	end
	local slow = sm(0.7, 0.9, s) * (1 - sm(2.2, 2.7, s))
	if slow > 0 then
		for j, h in d.hits do
			local base = ground((chestOf(h.target) or h.pos) :: Vector3)
			torus(S, base + UP * (0.3 + ((s * 0.8 + j * 0.3) % 1) * 3), UP, 1.2, slow * 0.8)
			bit(S, base + UP * (1 + ((s * 1.5 + j * 0.3) % 1) * 2.5), 0.15, s * 4, j)
		end
	end
end

-- AR7 HUNTER'S MARK: a charged curving shot, a 3D mark over the prey with a tether; the mark itself is drawn
-- by the mark watcher while the target carries the Marked attribute
local function fxMark(S: Scene, s: number)
	local A = S.attacker
	local d = S.data
	local dir = d.dir :: Vector3
	sounds(S, function()
		return chestOf(A) or Vector3.zero
	end, nil, true)
	local tip = bowTip(A, dir)
	charge(S, 0.1, 0.7, tip, dir, 0.9, "c")
	release(S, 0.7, tip, dir, 1.3, "r")
	local h = d.hits[1]
	local to = if h then (chestOf(h.target) or h.pos) :: Vector3 else d.rayEnd :: Vector3
	if to then
		local side = unit(UP:Cross(dir))
		flight(S, 0.7, 0.86, d.p0 or tip, to, "m", 1, 0, UP * 0.8 - side * 0.6)
		if h then
			hit(S, 0.86, to, 1, dir, "h", true, h.from)
			local ma = sm(0.9, 1.05, s) * (1 - sm(1.5, 1.6, s))
			if ma > 0 then
				local hand = handOf(A, "LeftHand") or tip
				beam(S, hand, to, 0.15, ma * 0.6)
				burst(S, "mt", 0.95, {
					n = 6,
					pos = to,
					speed = 1.5,
					drag = 1,
					life = 0.6,
					s0 = 0.4,
					s1 = 0.1,
					col = S.wrap.Core,
					kind = "Star",
				})
			end
		end
	end
end

-- AR8 ARROW STORM: a vortex over the area, a spiral rain (doubled on the marked), a giant bolt from the eye.
-- The composition is scaled to the game's storm radius (the sample's reticle is 5).
local function fxStorm(S: Scene, s: number)
	local A = S.attacker
	local d = S.data
	local dir = d.dir :: Vector3
	sounds(S, function()
		return d.centre or chestOf(A) or Vector3.zero
	end, nil, true)
	local tip = bowTip(A, dir)
	charge(S, 0, 0.4, tip, dir, 1, "c")
	release(S, 0.4, tip, dir, 1.6, "r")
	local C0 = d.centre :: Vector3?
	if not C0 then
		return
	end
	local k = (d.radius or 5) / 5
	local fdir = unit(flat(dir))
	-- scaled with the radius, heights too: at the sample's height the 10-stud vortex swept through the hero
	-- and the camera (QUINN 12-05)
	flight(S, 0.4, 0.7, tip, C0 - fdir * 1.5 * k + UP * 12 * k, "sky", 1.3)
	local sky = C0 + UP * 8.5 * k
	local sa = sm(0.7, 1, s) * (1 - sm(3.3, 3.9, s))
	local spin = s * 1.6
	if sa > 0 then
		heroLayer = true -- the sky vortex is a hero layer (it must hold on the low tier too)
		cone(S, sky + UP * 3, -UP, 4, 5.5 * k, sa * 0.7)
		cone(S, sky + UP * 1.4, -UP, 2.6, 3.4 * k, sa * 0.6)
		for i = 0, 2 do
			torus(
				S,
				sky - UP * i * 0.7,
				Vector3.new(math.sin(spin + i) * 0.15, 1, math.cos(spin + i) * 0.15),
				(5.6 - i * 1.4) * k,
				sa
			)
		end
		helix(S, sky + UP * 3.4, -UP, 3.4, 4.2 * k, sa * 0.5, spin * 2)
		for i = 0, 9 do
			local an = spin * 1.3 + i / 10 * TAU
			bit(
				S,
				sky + Vector3.new(math.cos(an) * 4.4 * k, 0.4 * math.sin(an * 2), math.sin(an) * 4.4 * k),
				0.2 * sa,
				s * 4,
				i
			)
		end
		sprite(S, "Glow", sky, 7 * k, 0.08 * sa * 4)
		heroLayer = false
	end
	reticle(S, C0, sa, 5 * k)
	if sa > 0 then
		torus(S, C0 + UP * 0.1, UP, 5.2 * k, sa * 0.5)
	end
	-- the spiral rain: 24 bolts along a rotating pattern (12 on the low tier)
	local r = rng(808)
	local count = if S.extras then 24 else 12
	for i = 0, count - 1 do
		local tl = 1 + (i / count) * 1.9 + r() * 0.08
		local an = tl * 4.2 + i * 0.5
		local dd = (0.8 + (i % 6) * 0.75) * k
		local land = C0 + Vector3.new(math.cos(an) * dd, 0, math.sin(an) * dd)
		local from = sky + Vector3.new(math.cos(an + 0.6) * 4 * k, -0.5, math.sin(an + 0.6) * 4 * k)
		flight(S, tl - 0.24, tl, from, land + UP * 0.3, `s{i}`, 0.75)
		if s > tl and s < 3.2 then
			arrowAt(S, land + UP * 0.9, -UP, 0.8)
		end
		local age = s - tl
		if age > 0 and age < 0.3 then
			torus(S, land + UP * 0.08, UP, lerp(0.1, 0.9, eo(age / 0.3)), 1 - age / 0.3, nil, true)
			burst(S, `sb{i}`, tl, {
				n = 2,
				pos = land + UP * 0.2,
				dir = UP,
				spread = 0.6,
				speed = 4,
				grav = -12,
				life = 0.3,
				s0 = 0.2,
				s1 = 0.05,
				col = S.wrap.Main,
				kind = "Star",
			})
		end
	end
	-- the marked prey gets three big bolts
	local marked = d.marked :: Model?
	if marked and marked.Parent then
		local mp = (chestOf(marked) or C0) + UP * 0.5
		for i, h in { 1.1, 1.6, 2.1 } do
			flight(S, h - 0.2, h, sky - Vector3.new(1, 0.5, 0), mp, `mk{i}`, 1.3)
			hit(S, h, mp, 0.8, -UP, `mh{i}`, false, nil)
		end
	end
	-- finisher: a giant bolt from the eye of the storm
	flight(S, 2.85, 3.05, sky, C0 + UP, "fin", 3)
	if win(s, 2.6, 3.05) then
		local kk = sm(2.6, 3, s)
		bolt(S, sky - UP * 0.5, -UP, 1 + 2 * kk, 0.4 + 0.6 * kk, kk)
	end
	-- the finisher's dome scales with the storm (QUINN 12-05: it read small against the wider storm)
	hit(S, 3.05, C0 + UP * 1.6 * k, 2 * k, -UP, "fin", true, nil)
	local fk = clamp((s - 3.05) / 0.6)
	if fk > 0 and fk < 1 then
		torus(S, C0 + UP * 0.3, UP, lerp(1, 8, eo(fk)) * k, 1.2 * (1 - fk))
		cone(S, C0, UP, lerp(1, 7, eo(fk)) * k, lerp(2, 6, eo(fk)) * k, 1 - fk)
		pillar(S, C0, (1.3 * (1 - fk) + 0.2) * k, 12 * k, 0.6 * (1 - fk))
	end
	debris(S, 3.05, C0 + UP * 0.6, UP, 18, 10, 1.4, 0.3, 997)
end

-- the Piercing Arrow's hold: the 3-stage charge at the bow while ActionState is "Charging"
local function fxPierceCharge(S: Scene)
	local A = S.attacker
	local dir = facing(A, nil)
	local tip = bowTip(A, dir)
	local ck = charge(S, Cfg.PierceCharge.From, Cfg.PierceCharge.To, tip, dir, 1.4, "pc")
	if ck > 0.33 then
		torus(S, tip, dir, 0.6, (if ck > 0.66 then 1 else 0.5) * 0.6)
	end
	once(S, "sw", function()
		local snd = Cfg.Sounds.AR2
		if snd then
			playSound(snd.Windup, tip, 0, nil, A)
		end
	end)
end

local MOVE_FX: { [string]: (Scene, number) -> () } = {
	AR1 = fxShot,
	AR2 = fxPierce,
	AR4 = fxRain,
	AR5 = fxLeap,
	AR6 = fxFan,
	AR7 = fxMark,
	AR8 = fxStorm,
}

-- EVENTS -------------------------------------------------------------------------------------------------------

local charging: { [Model]: Scene } = setmetatable({}, { __mode = "k" }) :: any
local stateHooked: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function onState(character: Model)
	local state = character:GetAttribute(CombatConfig.ActionStateAttribute)
	if state == "Charging" and isArcher(character) and not charging[character] then
		local seg = { From = Cfg.PierceCharge.From, Release = Cfg.PierceCharge.From, To = Cfg.PierceCharge.To }
		local S = newScene("AR2", character, seg, 0, fxPierceCharge)
		-- the hold maps onto the sample's charge at the kit's ChargeSeconds
		local kit: any = Kits.get("Archer")
		local action = if kit and kit.Actions then kit.Actions.ArcherPierce else nil
		local hold = if action and action.Charge then action.Charge.MinSeconds else 1
		S.data.hold = hold
		charging[character] = S
	elseif state ~= "Charging" and charging[character] then
		charging[character].life = -1 -- ends next frame
		charging[character] = nil
	end
end

local function hookState(character: Model)
	if stateHooked[character] then
		return
	end
	stateHooked[character] = true
	character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
		onState(character)
	end)
end

local function onAttackStarted(payload: { [string]: any })
	local attacker, actionId = payload.attacker, payload.actionId
	if not ArcherFX.owns(attacker, actionId) then
		return
	end
	local character = attacker :: Model
	hookState(character)
	local def = Cfg.Moves[actionId]
	local fx = MOVE_FX[def.Move]
	if not fx then
		return
	end
	local aim = if typeof(payload.aim) == "Vector3" then payload.aim else nil
	local S = newScene(def.Move, character, def.Seg, windupSeconds(actionId), fx)
	local dir = facing(character, aim)
	S.data.dir = dir
	S.data.part = def.Part
	S.data.hits = {}
	S.data.laneHit = {}
	S.data.actionId = actionId
	local root = rootOf(character)
	if def.Move == "AR5" then
		S.data.takeoff = if root then root.Position else Vector3.zero
		S.data.dir = if root then unit(flat(root.CFrame.LookVector)) else dir
		S.data.path = {}
		-- the nearest enemy in front within 15 studs gets the aerial shot
		local best, bestD = nil, 15
		if root then
			for _, tagged in CollectionService:GetTagged(CombatConfig.Tag) do
				if tagged:IsA("Model") and tagged ~= character and not Players:GetPlayerFromCharacter(tagged) then
					local off = tagged:GetPivot().Position - root.Position
					if off.Magnitude < bestD and flat(off).Magnitude > 0.5 then
						best, bestD = tagged, off.Magnitude
					end
				end
			end
		end
		S.data.foe = if best then ground((best :: Model):GetPivot().Position) else nil
	elseif def.Move == "AR6" then
		local skill = nil
		for _, sk in ClassSkillConfig.Skills do
			if sk.Id == actionId then
				skill = sk
			end
		end
		S.data.range = if skill then skill.Action.Range else 9
		S.data.angle = if skill
				and skill.Action.Shape
				and skill.Action.Shape.AngleDegrees
			then skill.Action.Shape.AngleDegrees
			else 70
	elseif def.Move == "AR7" then
		local skill = nil
		for _, sk in ClassSkillConfig.Skills do
			if sk.Id == actionId then
				skill = sk
			end
		end
		local range = if skill then skill.Action.Range else 40
		local tip = bowTip(character, dir)
		S.data.p0 = tip
		S.data.rayEnd = tip + dir * range
	end
	current[character] = S
	startMotion(character, def.Move, S, actionId)
end

-- one hit record per target per scene (the server's Hit; the scene draws it at the sample's own hit time)
local function onHit(payload: { [string]: any })
	if not ArcherFX.ownsHit(payload) then
		return
	end
	local attacker = payload.attacker :: Model
	local def = Cfg.Moves[payload.actionId]
	-- the hit's own move: the newest live scene of this attacker for this action (a late shot-1 hit
	-- or a rain pulse must not land on the shot that is playing now)
	local S: Scene? = nil
	for i = #scenes, 1, -1 do
		local c = scenes[i]
		if c.attacker == attacker and not c.dead and c.data.actionId == payload.actionId then
			S = c
			break
		end
	end
	if not S or not def then
		return
	end
	local target = payload.target
	local at: Vector3 = if typeof(payload.hitPos) == "Vector3"
		then payload.hitPos
		else (chestOf(target) or Vector3.zero)
	for _, h in S.data.hits do
		if h.target == target and S.move ~= "AR4" then
			return
		end
	end
	if S.move == "AR4" then
		-- one wave hit per target per pulse
		for _, h in S.data.hits do
			if h.target == target and S.s - h.t < 0.3 then
				return
			end
		end
	end
	local root = rootOf(attacker)
	local from = if root then root.Position else at
	local dir = unit(flat(at - from), S.data.dir or Vector3.xAxis)
	local side = unit(UP:Cross(dir))
	-- the sample's hit time for this one: the move's own mark, or now (pierce / rain hits come as they land)
	local t = S.s
	if S.move == "AR1" then
		t = math.max(S.s, if S.data.part == 3 then 1.62 elseif S.data.part == 2 then 0.86 else 0.5)
	elseif S.move == "AR7" then
		t = 0.86
	elseif S.move == "AR6" then
		t = 0.66
	end
	table.insert(S.data.hits, { target = target, pos = at, t = t, dir = dir, side = side, from = from })
	S.life = math.max(S.life, t + Cfg.HitHoldSeconds) -- a far hit arrives late: the scene waits to draw it
	if S.move == "AR6" then
		-- the nearest fan lane is taken by this target (its arrow flies to it)
		local best, bestA = 1, math.huge
		local fdir = unit(flat(S.data.dir))
		local half = math.rad((S.data.angle or 70) / 2)
		for li = 1, 5 do
			local a = half * (li - 3) / 2 * 0.9
			local lane = CFrame.fromAxisAngle(UP, -a):VectorToWorldSpace(fdir)
			local ang = math.acos(math.clamp(lane:Dot(dir), -1, 1))
			if ang < bestA then
				best, bestA = li, ang
			end
		end
		S.data.laneHit[best] = true
	end
	cameraKick(at, 0.5, attacker, target)
end

-- the archer's arrows: arrow B + the flight layers, following the server's straight flight
local function onProjectile(payload: { [string]: any })
	if not ArcherFX.ownsProjectile(payload) then
		return
	end
	local origin, direction = payload.origin, payload.direction
	local speed, lifetime, id = payload.speed, payload.lifetime, payload.id
	if
		typeof(origin) ~= "Vector3"
		or typeof(direction) ~= "Vector3"
		or type(speed) ~= "number"
		or type(lifetime) ~= "number"
		or type(id) ~= "number"
	then
		return
	end
	local owner = payload.owner :: Model
	local def = Cfg.Moves[payload.actionId]
	local size = if def and def.Move == "AR2" then 1.8 elseif def and def.Part == 3 then 1.3 else 1
	local S = current[owner]
	if S and def and def.Move == "AR2" then
		S.data.origin = origin
	end
	local shot: Shot = {
		id = id,
		origin = origin,
		dir = direction.Unit,
		speed = speed,
		lifetime = lifetime,
		started = os.clock(),
		owner = owner,
		actionId = payload.actionId,
	}
	shots[id] = shot
	task.delay(lifetime + 1, function()
		shots[id] = nil -- ran out of range: the server sends no end
	end)
	-- the flight scene: a 1:1 sample clock running alongside the real arrow
	local seg = { From = 0, Release = 0, To = lifetime + 0.3 }
	local F = newScene(if def then def.Move else "AR1", owner, seg, 0, function(FS: Scene, t: number)
		local stopAt = shot.stopAt
		local tt = if stopAt then math.min(t, stopAt - shot.started) else t
		local head = shot.origin + shot.dir * shot.speed * tt
		if stopAt and os.clock() > stopAt then
			FS.life = -1
			return
		end
		if S and def and def.Move == "AR2" then
			S.data.head = head
		end
		-- the flight window always ends at "now", so the drawn head is the real arrow and the star
		-- bits trail it at the arrow's own speed; a fixed seed keeps the bits from re-rolling each frame
		local function follow(h: Vector3, key: string, sz: number)
			local v = shot.dir * shot.speed
			flight(FS, FS.s - 1, FS.s + 1e-4, h - v, h + v * 1e-4, key, sz, nil, nil, id * 7 + #key)
		end
		local split = def and def.Part == 3 and tt > 3.4 / shot.speed
		if split then
			-- AR1 shot 3 splits into three spiralling bolts after the first 3.4 studs
			local side = unit(UP:Cross(shot.dir))
			local wob = math.sin(math.min(tt * shot.speed / 12, 1) * math.pi)
			follow(head, `a{id}`, size * 0.7)
			follow(head + (UP * 1.4 + side * 1.8) * wob, `b{id}`, size * 0.7)
			follow(head + (UP * -1.2 - side * 1.8) * wob, `c{id}`, size * 0.7)
		else
			-- a flight segment whose head is the real arrow
			follow(head, `a{id}`, size)
		end
	end)
	F.wrap = ArcherFX.wrapFor(owner)
	shot.scene = F
end

local function onProjectileEnd(payload: { [string]: any })
	local shot = if type(payload.id) == "number" then shots[payload.id] else nil
	if shot then
		shots[payload.id] = nil
		shot.stopAt = math.max(os.clock(), shot.started + Cfg.ArrowMinSeconds)
	end
end

-- AreaMarker (arrow rain) / ClassArea (arrow storm): the scene gets its centre and radius
local function onArea(attacker: Model?, at: Vector3, radius: number, move: string)
	local S = if attacker then current[attacker] else nil
	if not S or S.move ~= move then
		-- the newest scene of that move without a centre
		for i = #scenes, 1, -1 do
			local c = scenes[i]
			if
				c.move == move
				and c.data.centre == nil
				and not c.dead
				and (attacker == nil or c.attacker == attacker)
			then
				S = c
				break
			end
		end
	end
	if S then
		S.data.centre = ground(at + UP * 2)
		S.data.radius = radius
		if move == "AR8" then
			-- the marked prey inside the storm (nearest its centre) gets the doubled bolts
			local best, bestD = nil, radius + 2
			for _, tagged in CollectionService:GetTagged(CombatConfig.Tag) do
				if tagged:IsA("Model") and tagged:GetAttribute(ClassSkillConfig.MarkedAttribute) == true then
					local d = flat(tagged:GetPivot().Position - at).Magnitude
					if d < bestD then
						best, bestD = tagged, d
					end
				end
			end
			S.data.marked = best
		end
	end
end

-- HUNTER'S MARK on a target (the server's Marked attribute): the 3D mark + floor sigil while it lasts; on a
-- death the mark bursts; ClassMarkJump flies it to the next prey
local markScenes: { [Model]: Scene } = setmetatable({}, { __mode = "k" }) :: any

-- the marked prey's death (sample AR7 at 1.5 s): a big starburst (hit pw 1 with its constellation) and 14
-- large star bits. A hero layer, so a full budget never cuts it.
local function markDeathBurst(at: Vector3)
	newScene("AR7", nil, { From = 1.5, Release = 1.5, To = 3.2 }, 0, function(S2: Scene, _s: number)
		heroLayer = true
		hit(S2, 1.5, at + UP * 0.2, 1, UP, "die", false, nil)
		debris(S2, 1.5, at + UP * 0.4, UP, 14, 7, 1.6, 0.3, 741, 1.2)
		heroLayer = false
	end)
end

-- Studio debug line for the mark (QA): why it ended / where it burst
local function markLog(msg: string)
	if RunService:IsStudio() then
		print(`[ArcherFX] AR7 {msg}`)
	end
end

local function fxMarkHold(S: Scene, s: number)
	local target = S.data.target :: Model
	local pos = chestOf(target)
	if not pos or not target.Parent or target:GetAttribute(ClassSkillConfig.MarkedAttribute) ~= true then
		if not S.data.ending then
			markLog(
				`mark ended on {target.Name}: parent={target.Parent ~= nil} marked={tostring(
					target:GetAttribute(ClassSkillConfig.MarkedAttribute)
				)} state={tostring(target:GetAttribute(CombatConfig.ActionStateAttribute))}`
			)
			S.data.ending = s
		end
	end
	local a = sm(0, 0.15, s)
	if S.data.ending then
		a *= 1 - sm(S.data.ending, S.data.ending + 0.2, s)
		if s > S.data.ending + 0.25 then
			S.life = -1
			return
		end
	end
	local p = (pos or S.data.last or Vector3.zero) :: Vector3
	S.data.last = p
	mark(S, p + UP * 4.4, a, 1)
	decal(S, "HexSigil", ground(p) + UP * 0.04, 2, a, s)
end

local function watchMark(model: Model)
	if not Cfg.Enabled or markScenes[model] then
		return
	end
	if model:GetAttribute(ClassSkillConfig.MarkedAttribute) ~= true then
		return
	end
	local S = newScene("AR7", nil, { From = 0, Release = 0, To = 1e6 }, 0, fxMarkHold)
	S.data.target = model
	markScenes[model] = S
	task.spawn(function()
		while not S.dead and S.life > 0 do
			task.wait(0.25)
		end
		markScenes[model] = nil
	end)
end

local function onMarkJump(from: Vector3, target: Model)
	local m0 = from + UP * 4.4
	local S = newScene("AR7", nil, { From = 1.6, Release = 1.6, To = 2.4 }, 0, function(S2: Scene, s: number)
		local to = chestOf(target)
		if not to then
			return
		end
		local m1 = to + UP * 4.4
		local jk = clamp((s - 1.6) / 0.5)
		if jk > 0 and jk < 1 then
			local p = m0:Lerp(m1, eo(jk)) + UP * math.sin(math.pi * jk) * 3
			local dd = unit(m1 - m0)
			bolt(S2, p, unit(dd + UP * math.cos(math.pi * jk) * 0.8), 0.9, 0.3, 1)
			trail(S2, "jump", p + UP * 0.18, p - UP * 0.18, 1, 0.25)
		end
		hit(S2, 2.1, to + UP * 0.6, 0.9, unit(Vector3.new(0.3, -1, 0.3)), "land", true, nil)
	end)
	S.life = 2.4
end

-- THE SET'S AURA: a star at each bow tip on every archer (sample aura(), style B) ------------------------------

local auras: { [Model]: { BillboardGui } } = setmetatable({}, { __mode = "k" }) :: any

local function auraFor(character: Model)
	if not Cfg.Aura.Enabled or auras[character] then
		return
	end
	local list = {}
	local weapon = character:FindFirstChild("KitWeapon", true) or character
	for _, d in weapon:GetDescendants() do
		if d:IsA("Attachment") and (d.Name == "NockTop" or d.Name == "NockBot") then
			local gui = Instance.new("BillboardGui")
			gui.Name = "ArcherAura"
			gui.LightInfluence = 0
			gui.Adornee = d
			gui.Size = UDim2.fromScale(Cfg.Aura.StarSize, Cfg.Aura.StarSize)
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.Size = UDim2.fromScale(1, 1)
			img.Image = (tex("StarStill"))
			img.ImageColor3 = ArcherFX.wrapFor(character).Main
			img.Parent = gui
			gui.Parent = d
			table.insert(list, gui)
		end
	end
	if #list > 0 then
		auras[character] = list
	end
end

-- CLIP SYNC: the clip's "Hit" KeyframeMarker is the release (ARI's slower, longer clips). The sample
-- visuals and sounds stay 1:1; only WHEN the release happens follows the clip. A clip without the marker
-- keeps the kit-windup timing (the strike phase start is the release, like WarriorFX).
local function sceneFor(character: Model, actionId: string): Scene?
	for i = #scenes, 1, -1 do
		local c = scenes[i]
		if c.attacker == character and not c.dead and c.data.actionId == actionId then
			return c
		end
	end
	return nil
end

local function anchor(S: Scene)
	if S.data.anchored then
		return
	end
	S.data.anchored = true
	S.data.waitMarker = false
	local elapsed = os.clock() - S.started
	if S.s <= S.seg.Release then
		S.windup = elapsed -- the sample's release is now
	end
end

local function onPhase(character: Model, actionId: string, phase: number, track: AnimationTrack?)
	if not Cfg.ClipSync.Enabled or (phase ~= 1 and phase ~= 2) or not track then
		return
	end
	local S = sceneFor(character, actionId)
	if not S or S.data.anchored or S.fx == fxPierceCharge or S.s >= S.seg.Release then
		return
	end
	local now = os.clock()
	local speed = math.max(track.Speed, 0.01)
	local len = if track.Length > 0 then track.Length / speed else 0
	-- hold the sample just before its release until the marker: in the windup clip up to its end (+ MaxWait),
	-- in the strike clip up to StrikeWait (ARI's strikes carry "Hit"; a clip without one releases late by that)
	S.data.waitMarker = true
	S.data.waitUntil = if phase == 1
		then math.max(S.windup, (now - S.started) + len) + Cfg.ClipSync.MaxWait
		else (now - S.started) + Cfg.ClipSync.StrikeWait
	-- the clip's pace: ARI's natural pass (every clip 20% longer) times the speed the animator plays it at
	-- after the release the sample runs 1:1 (QUINN 12-05: following the clip's x1.2 pace put the storm's dome
	-- 0.75 s late, and the server's pulses keep the sample's spacing); FollowClipPace turns the old way back on
	S.data.rate = if Cfg.ClipSync.FollowClipPace then speed / Cfg.ClipSync.Slow else 1
	local conn: RBXScriptConnection? = nil
	conn = track:GetMarkerReachedSignal(Cfg.ClipSync.Marker):Connect(function()
		if conn then
			conn:Disconnect()
		end
		if not S.dead then
			anchor(S)
		end
	end)
	-- "Impact" = where the arrow lands (the clip's json `impacts`): snap the clock to the nearest unused
	-- sample landing, so the landing bursts (AR4 / AR8 sky impacts, the AR5 trap) sit on the clip's frame
	local impacts = Cfg.ClipSync.Impacts[S.move]
	local impactConn = if impacts and Cfg.ClipSync.FollowClipPace
		then track:GetMarkerReachedSignal(Cfg.ClipSync.ImpactMarker):Connect(function()
			if S.dead then
				return
			end
			S.data.impactsUsed = S.data.impactsUsed or {}
			local best, bestD = nil, Cfg.ClipSync.ImpactSnap
			for i, at in impacts do
				local d = math.abs(at - S.s)
				if not S.data.impactsUsed[i] and d < bestD then
					best, bestD = i, d
				end
			end
			if best then
				S.data.impactsUsed[best] = true
				S.data.shift = (S.data.shift or 0) + (impacts[best] - S.s)
			end
		end)
		else nil
	track.Stopped:Once(function()
		if conn then
			conn:Disconnect()
		end
		if impactConn then
			impactConn:Disconnect()
		end
	end)
end

-- LOOP -----------------------------------------------------------------------------------------------------------

local qaPeakParts, qaPeakParticles = 0, 0

-- QA counters (Studio only, while QAQualityLevel is set): live and peak particles / parts as workspace attributes
local function qaCounters()
	if not RunService:IsStudio() or workspace:GetAttribute("QAQualityLevel") == nil then
		return
	end
	qaPeakParts = math.max(qaPeakParts, liveParts)
	qaPeakParticles = math.max(qaPeakParticles, liveParticles)
	if workspace:GetAttribute("QAArcherResetPeaks") == true then
		qaPeakParts, qaPeakParticles = liveParts, liveParticles
		workspace:SetAttribute("QAArcherResetPeaks", false)
	end
	workspace:SetAttribute("QAArcherParts", liveParts)
	workspace:SetAttribute("QAArcherParticles", liveParticles)
	workspace:SetAttribute("QAArcherPeakParts", qaPeakParts)
	workspace:SetAttribute("QAArcherPeakParticles", qaPeakParticles)
	workspace:SetAttribute("QAArcherBudget", `{budgetParts} parts / {budgetLive} particles`)
end

local function step()
	local now = os.clock()
	frameNo += 1
	qaCounters()
	local fade = Cfg.Motion.GhostEvery * Cfg.Motion.GhostCount + Cfg.Motion.GhostFade
	for i = #ghostParts, 1, -1 do
		local g = ghostParts[i]
		local k = (now - g.started) / fade
		if k >= 1 then
			freePart(g.part)
			table.remove(ghostParts, i)
		else
			g.part.Transparency = Cfg.Motion.GhostTransparency + (1 - Cfg.Motion.GhostTransparency) * k
		end
	end
	for i = #scenes, 1, -1 do
		local S = scenes[i]
		local elapsed = now - S.started
		S.s = sampleTime(S.seg, S.windup, elapsed)
		if S.data.rate and elapsed >= S.windup then
			-- a clip drives the move: after the release the sample runs at the clip's pace (natural pass x1.2)
			S.s = S.seg.Release + (elapsed - S.windup) * S.data.rate
		end
		S.s += S.data.shift or 0 -- the clip's "Impact" markers pull the landings onto their frames
		if S.data.waitMarker then
			-- the clip's "Hit" marker is the release: hold just before it until it fires (or times out)
			if elapsed < S.data.waitUntil then
				S.s = math.min(S.s, S.seg.Release - 0.001)
			else
				S.data.waitMarker = false
				S.windup = math.max(S.windup, elapsed)
			end
		end
		if S.attacker and not S.attacker.Parent then
			S.dead = true
		end
		-- the sample's inverted frames, on its clock (an AR1 slice only fires the runs inside it)
		local inv = Cfg.Toon.Invert
		local runs = inv.Frames[S.move]
		if runs and S.attacker then
			for _, run in runs do
				local from = run[1] / inv.Fps
				if S.s >= from and S.s < from + run[2] / inv.Fps + 0.1 and S.s <= S.seg.To then
					local root = S.attacker:FindFirstChild("HumanoidRootPart")
					once(S, `invert{run[1]}`, function()
						if root and root:IsA("BasePart") then
							invertFrames(root.Position, S.attacker, run[2] / inv.Fps / (S.data.rate or 1))
						end
					end)
				end
			end
		end
		if S.move == "AR2" and S.fx == fxPierceCharge then
			if S.attacker and S.attacker:GetAttribute(CombatConfig.ActionStateAttribute) ~= "Charging" then
				S.life = -1
			end
			-- the hold: real seconds over the kit's ChargeSeconds -> the sample's charge window
			local hold = S.data.hold or 1
			S.s = Cfg.PierceCharge.From + (Cfg.PierceCharge.To - Cfg.PierceCharge.From) * math.min(1, elapsed / hold)
			if S.life < 0 then
				S.s = math.huge
			else
				S.life = math.huge
			end
		end
		if S.dead or S.s > S.life then
			freeScene(S)
			table.remove(scenes, i)
			continue
		end
		beginFrame(S)
		local ok, err = pcall(S.fx, S, S.s)
		endFrame(S)
		if not ok then
			warn(`ArcherFX {S.move}: {err}`)
			freeScene(S)
			table.remove(scenes, i)
		end
	end
	for character, m in motions do
		local ok, alive = pcall(stepMotion, m)
		if not ok or not alive then
			motions[character] = nil
		end
	end
	-- the aura stars pulse
	local t = now
	for character, list in auras do
		if not character.Parent then
			auras[character] = nil
			continue
		end
		local size = Cfg.Aura.StarSize + Cfg.Aura.Pulse * math.sin(t * 9)
		for _, gui in list do
			gui.Size = UDim2.fromScale(size, size)
		end
	end
end

-- start --------------------------------------------------------------------------------------------------------

function ArcherFX.start()
	if not Cfg.Enabled then
		return
	end
	if RunService:IsStudio() then
		local function readSolo()
			local v = ReplicatedStorage:GetAttribute("ArcherFXSolo")
			solo = if type(v) == "string" and v ~= "" then v else nil
		end
		readSolo()
		ReplicatedStorage:GetAttributeChangedSignal("ArcherFXSolo"):Connect(readSolo)
	end
	CharacterAnimator.onPhase(onPhase)
	RunService:BindToRenderStep("ArcherFX", Enum.RenderPriority.Camera.Value + 2, function(dt: number)
		step()
		local camera = workspace.CurrentCamera
		if camera and shake.amount > 0.001 then
			local t = os.clock()
			local s = shake.amount
			camera.CFrame *= CFrame.new(math.sin(t * 91) * s, math.sin(t * 73 + 1) * s * 0.7, 0)
			shake.amount *= math.exp(-Cfg.Camera.ShakeDecay * dt)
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
		elseif kind == "Projectile" then
			onProjectile(payload)
		elseif kind == "ProjectileEnd" then
			onProjectileEnd(payload)
		elseif kind == "AreaMarker" then
			if ArcherFX.drawsArea(payload) and typeof(payload.position) == "Vector3" then
				onArea(
					payload.attacker,
					payload.position,
					if type(payload.radius) == "number" then payload.radius else 8,
					Cfg.Moves[payload.actionId].Move
				)
			end
		elseif kind == "SkillFx" then
			local k = payload.kind
			if k == "ClassArea" and payload.id == "ClassArcherStorm" and typeof(payload.at) == "Vector3" then
				onArea(
					if typeof(payload.attacker) == "Instance" then payload.attacker else nil,
					payload.at,
					if type(payload.radius) == "number" then payload.radius else 9,
					"AR8"
				)
			elseif k == "ClassMark" and typeof(payload.target) == "Instance" and payload.target:IsA("Model") then
				watchMark(payload.target)
			elseif
				k == "ClassMarkJump"
				and typeof(payload.from) == "Vector3"
				and typeof(payload.target) == "Instance"
				and payload.target:IsA("Model")
			then
				onMarkJump(payload.from, payload.target)
			elseif k == "ClassMarkDeath" and typeof(payload.at) == "Vector3" then
				-- the server: the marked prey died (sent on every marked death, jump or not)
				markLog(`death burst at {payload.at}`)
				markDeathBurst(payload.at)
			end
		end
	end)
	-- marks already on (or put on) creatures; archers' bow-tip stars
	local function watch(instance: Instance)
		if not instance:IsA("Model") then
			return
		end
		watchMark(instance)
		instance:GetAttributeChangedSignal(ClassSkillConfig.MarkedAttribute):Connect(function()
			watchMark(instance)
		end)
	end
	for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
		watch(instance)
	end
	CollectionService:GetInstanceAddedSignal(CombatConfig.Tag):Connect(watch)
	local function onCharacter(character: Model)
		-- the bow may arrive later than the body: try a few times
		for _, delay in Cfg.Aura.Retries do
			task.delay(delay, function()
				if character.Parent and isArcher(character) then
					hookState(character)
					auraFor(character)
				end
			end)
		end
	end
	local function onPlayer(player: Player)
		if player.Character then
			onCharacter(player.Character)
		end
		player.CharacterAdded:Connect(onCharacter)
		player:GetAttributeChangedSignal("Class"):Connect(function()
			if player.Character then
				onCharacter(player.Character)
			end
		end)
	end
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
end

-- (kept for the harness / QA: the move list this module draws)
ArcherFX.moves = MOVE_FX

return ArcherFX
