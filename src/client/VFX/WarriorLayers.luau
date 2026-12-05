--!strict
-- The Warrior's attack effects from the new toolkit, one layer at a time (WarriorLayersConfig).
-- Client only, purely visual. WN1 (the combo cuts) is the pilot:
--   slash   Flipbook (the concept's frames) | Beam (curved camera-facing Beams) | Mesh (parts + Tween)
--   impact  Flipbook (WN2_Hit frames)       | Particles (ParticleEmitter)       | Mesh (parts + Tween)
--   sparks  ParticleEmitter, off the arc
--   grade   Post-processing (Bloom + ColorCorrection under the camera), the attacker's own screen
-- Every effect here is driven by the render step or a Tween and cleans itself up.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Cfg = require(ReplicatedStorage.Shared.Config.WarriorLayersConfig)
local FxCfg = require(ReplicatedStorage.Shared.Config.WarriorFXConfig)
local FlipCfg = require(ReplicatedStorage.Shared.Config.WarriorFlipbookConfig)
local Flipbook = require(script.Parent.WarriorFlipbook)

local WarriorLayers = {}

export type Context = {
	feet: Vector3, -- the hero's feet at the strike
	look: Vector3, -- flat facing (unit)
	impactAt: Vector3, -- where the hit lands (the enemy's chest, or ahead)
	timeScale: number,
	mirrored: boolean, -- the strike goes to the screen's left
	isLocal: boolean, -- the local player's own hero (the screen grade)
}

local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

local WN1 = Cfg.WN1
local KNIGHT = FlipCfg.KnightStuds

local function color(name: string): Color3
	return (FxCfg.Colors :: any)[name] or Color3.new(1, 1, 1)
end

local function glow(name: string): number
	return (FxCfg.GlowColors :: any)[name] or 0
end

local function easeOut(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v * v
end

-- The Studio override (ReplicatedStorage attribute) or the config's pick.
local function choice(attribute: string, default: string, allowed: { string }): string
	local value = ReplicatedStorage:GetAttribute(attribute)
	if RunService:IsStudio() and type(value) == "string" and table.find(allowed, value) then
		return value
	end
	return default
end

function WarriorLayers.wn1Slash(): string
	return choice("WN1Slash", WN1.Slash, { "Flipbook", "Beam", "Mesh" })
end

function WarriorLayers.wn1Impact(): string
	return choice("WN1Impact", WN1.Impact, { "Flipbook", "Particles", "Mesh" })
end

-- Orel 12.03: no pre-toolkit Warrior effect at all (trail, crescent, smear, rings, casts, legacy
-- impacts, the old bubble). An action with no new-toolkit layer yet shows none (its sounds stay).
function WarriorLayers.legacyOff(): boolean
	return Cfg.LegacyOff == true
end

function WarriorLayers.enabled(): boolean
	return WN1.Enabled == true
end

-- An anchored, invisible, non-interacting holder in Terrain-space for attachments.
local function holderAt(at: Vector3, seconds: number): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = "WarriorLayer"
	attachment.WorldPosition = at
	attachment.Parent = workspace.Terrain
	Debris:AddItem(attachment, seconds)
	return attachment
end

local function fxPart(name: string, size: Vector3, cf: CFrame, col: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material
	part.Color = col
	part.Size = size
	part.CFrame = cf
	part.Parent = workspace.Terrain
	return part
end

-- The arc's frame: centre, the forward axis (mirrored with the strike), up.
type Arc = { centre: Vector3, fwd: Vector3, up: Vector3, radius: number, from: number, to: number, thick: number }

local function arcOf(cut: number, ctx: Context): Arc
	local spec = WN1.Cuts[cut]
	return {
		centre = ctx.feet + ctx.look * (WN1.CentreAhead * KNIGHT) + Vector3.yAxis * (WN1.CentreUp * KNIGHT),
		fwd = ctx.look,
		up = Vector3.yAxis,
		radius = spec.Radius * KNIGHT,
		from = spec.From,
		to = spec.To,
		thick = spec.Thick * KNIGHT,
	}
end

-- A point on the arc (the concept's canvas angle: 0 = forward, + = down), `out` studs outward.
local function arcPoint(arc: Arc, angle: number, out: number): Vector3
	local r = arc.radius + out
	return arc.centre + arc.fwd * (math.cos(angle) * r) - arc.up * (math.sin(angle) * r)
end

local function angleAt(arc: Arc, u: number): number
	return arc.from + (arc.to - arc.from) * u
end

-- The crescent's width along it (thin at both ends, full in the middle).
local function taper(u: number): number
	return math.sin(math.pi * math.clamp(u, 0, 1)) ^ 0.6
end

-- Runs `step(elapsed)` every render frame for `seconds` (scaled), then `done()`.
local function animate(seconds: number, timeScale: number, step: (number) -> (), done: () -> ())
	local start = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local elapsed = (os.clock() - start) * timeScale
		if elapsed >= seconds then
			connection:Disconnect()
			done()
			return
		end
		step(elapsed)
	end)
end

local function alphaAt(elapsed: number): number -- 1 = solid
	local fadeFrom = WN1.SweepSeconds + WN1.HoldSeconds
	if elapsed < fadeFrom then
		return 1
	end
	return 1 - math.clamp((elapsed - fadeFrom) / WN1.FadeSeconds, 0, 1)
end

local function lifeSeconds(): number
	return WN1.SweepSeconds + WN1.HoldSeconds + WN1.FadeSeconds
end

-- SLASH, Beams: per arc piece a black shadow, the red body and the bright edge on the outer rim.
local function slashBeam(cut: number, ctx: Context)
	local arc = arcOf(cut, ctx)
	local spec = WN1.Cuts[cut]
	local n = WN1.Segments
	local beams: { { beam: Beam, u: number } } = {}
	local anchors: { Attachment } = {}
	local function point(u: number, out: number): Attachment
		local a = holderAt(arcPoint(arc, angleAt(arc, u), out), lifeSeconds() / ctx.timeScale + 1)
		table.insert(anchors, a)
		return a
	end
	local layers = {
		{ colorName = "Dark", scale = WN1.ShadowScale, out = 0, emission = 0 },
		{ colorName = spec.Body, scale = 1, out = 0, emission = glow(spec.Body) },
		{ colorName = spec.EdgeColor, scale = WN1.EdgeScale, out = arc.thick * 0.45, emission = glow(spec.EdgeColor) },
	}
	for _, layer in layers do
		for k = 1, n do
			local u0, u1 = (k - 1) / n, k / n
			local beam = Instance.new("Beam")
			beam.Name = "WN1Slash"
			beam.Attachment0 = point(u0, layer.out)
			beam.Attachment1 = point(u1, layer.out)
			beam.FaceCamera = true
			beam.Segments = 1
			beam.Width0 = arc.thick * layer.scale * taper(u0)
			beam.Width1 = arc.thick * layer.scale * taper(u1)
			beam.Color = ColorSequence.new(color(layer.colorName))
			beam.LightEmission = layer.emission
			beam.LightInfluence = 0
			beam.Transparency = NumberSequence.new(1)
			beam.Parent = beam.Attachment0
			table.insert(beams, { beam = beam, u = u1 })
		end
	end
	animate(lifeSeconds(), ctx.timeScale, function(elapsed)
		local drawn = easeOut(elapsed / WN1.SweepSeconds)
		local alpha = alphaAt(elapsed)
		for _, item in beams do
			item.beam.Transparency = NumberSequence.new(if item.u <= drawn + 1e-3 then 1 - alpha else 1)
		end
	end, function()
		for _, a in anchors do
			a:Destroy()
		end
	end)
end

-- SLASH, Meshes + Tween: a blade-shaped part per arc piece (shadow, body, edge), grown in as the
-- sweep reaches it, then faded and thinned by TweenService.
local function slashMesh(cut: number, ctx: Context, native: boolean?)
	local arc = arcOf(cut, ctx)
	local spec = WN1.Cuts[cut]
	local n = WN1.Segments
	local darkRed = color("Dark"):Lerp(color(spec.Body), 0.4)
	if native then
		-- Native benchmark look: many thin pieces (smooth edge), pulled back off the target.
		n = 40
		arc.radius *= 0.84
		arc.centre -= ctx.look * (0.14 * KNIGHT)
	end
	local camera = workspace.CurrentCamera
	local side = arc.fwd:Cross(arc.up) -- the arc plane's normal
	local away = if camera and (camera.CFrame.Position - arc.centre):Dot(side) < 0 then side else -side
	local layers = {
		{ colorName = "Dark", scale = WN1.ShadowScale, out = 0, behind = 0.06, material = Enum.Material.SmoothPlastic },
		{ colorName = spec.Body, scale = 1, out = 0, behind = 0, material = Enum.Material.SmoothPlastic },
		{
			colorName = spec.Body,
			tint = if native then darkRed else nil,
			scale = if native then 0.62 else 1,
			out = 0,
			behind = -0.015,
			material = Enum.Material.SmoothPlastic,
			skip = not native,
		},
		{
			colorName = spec.EdgeColor,
			scale = WN1.EdgeScale,
			out = arc.thick * 0.45,
			behind = -0.03,
			material = Enum.Material.Neon,
		},
	}
	local hold = (WN1.SweepSeconds + WN1.HoldSeconds) / ctx.timeScale
	local fade = WN1.FadeSeconds / ctx.timeScale
	for _, layer in layers do
		for k = 1, if layer.skip then 0 else n do
			local u = (k - 0.5) / n
			local a0, a1 = angleAt(arc, (k - 1) / n), angleAt(arc, k / n)
			local p0, p1 = arcPoint(arc, a0, layer.out), arcPoint(arc, a1, layer.out)
			local mid = (p0 + p1) / 2 + away * layer.behind
			local radial = (mid - arc.centre).Unit
			local length = (p1 - p0).Magnitude * (if native then 1.25 else 1.08)
			local width = math.max(arc.thick * layer.scale * taper(u), 0.05)
			local cf = CFrame.lookAt(mid, mid + (p1 - p0).Unit, radial)
			local part = fxPart(
				"WN1SlashMesh",
				Vector3.new(0.05, 0.01, length),
				cf,
				layer.tint or color(layer.colorName),
				layer.material
			)
			part.Transparency = 1
			local appear = WN1.SweepSeconds * (1 - (1 - (k / n)) ^ (1 / 3)) / ctx.timeScale -- (the ease-out sweep)
			task.delay(appear, function()
				if not part.Parent then
					return
				end
				part.Transparency = 0
				TweenService
					:Create(part, TweenInfo.new(0.04 / ctx.timeScale), { Size = Vector3.new(0.05, width, length) })
					:Play()
				task.delay(math.max(hold - appear, 0), function()
					if part.Parent then
						TweenService
							:Create(part, TweenInfo.new(fade, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
								Transparency = 1,
								Size = Vector3.new(0.05, width * 0.3, length),
							})
							:Play()
					end
				end)
			end)
			Debris:AddItem(part, (lifeSeconds() + 0.2) / ctx.timeScale)
		end
	end
end

local function emitter(parent: Attachment, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.LightInfluence = 0
	e.Rate = 0
	for key, value in props do
		(e :: any)[key] = value
	end
	e.Parent = parent
	return e
end

-- SPARKS (ParticleEmitter): squares thrown outward off the arc, red and purple.
local function sparks(cut: number, ctx: Context)
	local arc = arcOf(cut, ctx)
	local spec = WN1.Sparks
	local holder = holderAt(arc.centre, 1.5 / ctx.timeScale)
	local emitters = {}
	for _, name in spec.Colors do
		table.insert(
			emitters,
			emitter(holder, {
				Texture = SPARK_TEXTURE,
				Color = ColorSequence.new(color(name)),
				LightEmission = glow(name),
				Size = NumberSequence.new(spec.Size, 0),
				Lifetime = NumberRange.new(spec.Lifetime[1] / ctx.timeScale, spec.Lifetime[2] / ctx.timeScale),
				Speed = NumberRange.new(spec.Speed[1] * ctx.timeScale, spec.Speed[2] * ctx.timeScale),
				SpreadAngle = Vector2.new(25, 25),
				Drag = 4,
				Rotation = NumberRange.new(0, 90),
			})
		)
	end
	local count = spec.Count[cut] or 10
	local rng = Random.new()
	for j = 1, count do
		local u = rng:NextNumber()
		local delay = WN1.SweepSeconds * u / ctx.timeScale -- thrown as the sweep passes
		task.delay(delay, function()
			if not holder.Parent then
				return
			end
			local p = arcPoint(arc, angleAt(arc, u), arc.thick * 0.6)
			local radial = (p - arc.centre).Unit
			-- (the emitter shoots along the attachment's +Y: point it outward)
			holder.WorldCFrame = CFrame.fromMatrix(p, radial:Cross(arc.fwd:Cross(arc.up)).Unit, radial)
			emitters[(j % #emitters) + 1]:Emit(1)
		end)
	end
end

-- IMPACT, Particles: the white flash, a black star behind it, red / black sparks; the finisher adds
-- dark smoke.
local function impactParticles(cut: number, ctx: Context)
	local size = WN1.ImpactSize[cut] * KNIGHT
	local p = WN1.Particles
	local holder = holderAt(ctx.impactAt, 2 / ctx.timeScale)
	local flash = emitter(holder, {
		Texture = SPARK_TEXTURE,
		Color = ColorSequence.new(color("Core")),
		LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 2), NumberSequenceKeypoint.new(1, size * 3) }),
		Transparency = NumberSequence.new(0, 1),
		Lifetime = NumberRange.new(p.FlashSeconds / ctx.timeScale),
		Speed = NumberRange.new(0),
		Rotation = NumberRange.new(0, 360),
	})
	local star = emitter(holder, {
		Texture = SPARK_TEXTURE,
		Color = ColorSequence.new(color("Dark")),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, size * 2.6),
			NumberSequenceKeypoint.new(1, size * 3.4),
		}),
		Transparency = NumberSequence.new(0.1, 1),
		Lifetime = NumberRange.new(p.FlashSeconds * 2 / ctx.timeScale),
		Speed = NumberRange.new(0),
		Rotation = NumberRange.new(0, 360),
		ZOffset = -1,
	})
	local spark = {}
	for _, name in { "Fury", "Dark" } do
		table.insert(
			spark,
			emitter(holder, {
				Texture = SPARK_TEXTURE,
				Color = ColorSequence.new(color(name)),
				LightEmission = glow(name),
				Size = NumberSequence.new(size * 0.35, 0),
				Lifetime = NumberRange.new(0.2 / ctx.timeScale, 0.45 / ctx.timeScale),
				Speed = NumberRange.new(p.SparkSpeed[1] * ctx.timeScale, p.SparkSpeed[2] * ctx.timeScale),
				SpreadAngle = Vector2.new(180, 180),
				Acceleration = Vector3.new(0, -30, 0),
				Drag = 3,
				Rotation = NumberRange.new(0, 90),
			})
		)
	end
	flash:Emit(1)
	star:Emit(1)
	local count = p.SparkCount[cut] or 14
	spark[1]:Emit(math.ceil(count / 2))
	spark[2]:Emit(math.floor(count / 2))
	if cut == 3 then
		emitter(holder, {
			Texture = SMOKE_TEXTURE,
			Color = ColorSequence.new(color("Dark")),
			Size = NumberSequence.new(size, size * 3),
			Transparency = NumberSequence.new(0.3, 1),
			Lifetime = NumberRange.new(0.5 / ctx.timeScale, 0.8 / ctx.timeScale),
			Speed = NumberRange.new(2, 5),
			SpreadAngle = Vector2.new(180, 180),
			Acceleration = Vector3.new(0, 3, 0),
			Rotation = NumberRange.new(0, 360),
		}):Emit(p.SmokeCount)
	end
end

-- IMPACT, Meshes + Tween: a white ball that swells and fades, and a red shock ring of parts that
-- flies outward in the camera's plane; the finisher adds a slower black ring.
local function impactMesh(cut: number, ctx: Context)
	local size = WN1.ImpactSize[cut] * KNIGHT
	local m = WN1.Mesh
	local camera = workspace.CurrentCamera
	local toCamera = if camera then (camera.CFrame.Position - ctx.impactAt).Unit else -ctx.look
	local right = toCamera:Cross(Vector3.yAxis)
	right = if right.Magnitude > 0.01 then right.Unit else Vector3.xAxis
	local upOnScreen = right:Cross(toCamera).Unit

	local ball = fxPart(
		"WN1ImpactFlash",
		Vector3.one * size * 0.8,
		CFrame.new(ctx.impactAt + toCamera * 0.5),
		color("Core"),
		Enum.Material.Neon
	)
	ball.Shape = Enum.PartType.Ball
	TweenService:Create(ball, TweenInfo.new(m.FlashSeconds / ctx.timeScale, Enum.EasingStyle.Quad), {
		Size = Vector3.one * size * 2.4,
		Transparency = 1,
	}):Play()
	Debris:AddItem(ball, m.FlashSeconds / ctx.timeScale + 0.2)

	local rings =
		{ { colorName = "Fury", seconds = m.RingSeconds, reach = 2.2, material = Enum.Material.SmoothPlastic } }
	if cut == 3 then
		table.insert(
			rings,
			{ colorName = "Dark", seconds = m.RingSeconds * 1.6, reach = 3.2, material = Enum.Material.SmoothPlastic }
		)
	end
	for _, ring in rings do
		local seconds = ring.seconds / ctx.timeScale
		for k = 1, m.RingParts do
			local a = (k / m.RingParts) * math.pi * 2
			local dir = right * math.cos(a) + upOnScreen * math.sin(a)
			local from = ctx.impactAt + dir * size * 0.5
			local to = ctx.impactAt + dir * size * ring.reach
			local chord = 2 * math.pi * size * 0.5 / m.RingParts
			local part = fxPart(
				"WN1ImpactRing",
				Vector3.new(chord, size * 0.18, 0.05),
				CFrame.lookAt(from, from + toCamera, dir) * CFrame.Angles(0, 0, math.pi / 2),
				color(ring.colorName),
				ring.material
			)
			local grownChord = 2 * math.pi * size * ring.reach / m.RingParts
			TweenService:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.lookAt(to, to + toCamera, dir) * CFrame.Angles(0, 0, math.pi / 2),
				Size = Vector3.new(grownChord, size * 0.06, 0.05),
				Transparency = 1,
			}):Play()
			Debris:AddItem(part, seconds + 0.2)
		end
	end
end

-- IMPACT, Flipbook: the concept's own impact frames (WN2_Hit), with no events (the cut's own
-- hidden clock plays the sounds, shake and light).
local function impactFlipbook(_cut: number, ctx: Context)
	Flipbook.play(FlipCfg.Hit, { at = ctx.impactAt, timeScale = ctx.timeScale, mirrored = ctx.mirrored })
end

-- GRADE (post-processing): a Bloom and a ColorCorrection under the camera, eased back to nothing.
local function grade(cut: number, ctx: Context)
	local camera = workspace.CurrentCamera
	local spec = WN1.PostGrade[cut]
	if not ctx.isLocal or not camera or not spec then
		return
	end
	local seconds = spec.Seconds / ctx.timeScale
	local correction = Instance.new("ColorCorrectionEffect")
	correction.Name = "WN1Grade"
	correction.Brightness = spec.Brightness
	correction.Contrast = spec.Contrast
	correction.Saturation = spec.Saturation
	correction.TintColor = Color3.new(1, 1, 1):Lerp(color(spec.Tint), 0.15)
	correction.Parent = camera
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "WN1Bloom"
	bloom.Intensity = spec.Bloom
	bloom.Size = 24
	bloom.Threshold = 0.8
	bloom.Parent = camera
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(correction, info, {
		Brightness = 0,
		Contrast = 0,
		Saturation = 0,
		TintColor = Color3.new(1, 1, 1),
	}):Play()
	TweenService:Create(bloom, info, { Intensity = 0 }):Play()
	Debris:AddItem(correction, seconds + 0.2)
	Debris:AddItem(bloom, seconds + 0.2)
end

local IMPACTS = { Particles = impactParticles, Mesh = impactMesh, Flipbook = impactFlipbook }

-- The WN1 cut `cut` (1, 2, 3 = finisher). `slash` decides whether the caller already played the
-- concept's frames (then only the sparks and the grade are added here).
-- The cut's crescent alone (Beam system, the WB cuts are the WN1 arcs): combat overhaul benchmark, where the
-- library draws the hit (ThunderCut) and the sheet picture is hidden.
function WarriorLayers.crescent(cut: number, ctx: Context)
	slashMesh(cut, ctx, true)
end

function WarriorLayers.wn1(cut: number, ctx: Context)
	local slash = WarriorLayers.wn1Slash()
	if slash == "Beam" then
		slashBeam(cut, ctx)
	elseif slash == "Mesh" then
		slashMesh(cut, ctx)
	end
	if WN1.SparksOn then
		sparks(cut, ctx)
	end
	task.delay(WN1.ImpactDelay / ctx.timeScale, function()
		if slash ~= "Flipbook" then
			local draw = IMPACTS[WarriorLayers.wn1Impact()]
			if draw then
				draw(cut, ctx)
			end
		end
		if WN1.Post then
			grade(cut, ctx)
		end
	end)
end

-- ── over the other flipbooks (WN2-WN6, Battle Cry, Skyfall) ───────────────────────────────
-- WarriorLayersConfig.Over[<flipbook>]: layers that play with that flipbook (the base). Where two
-- systems could draw the same layer (the shock rings), the sample picks one: "A" = Mesh + Tween,
-- "B" = ParticleEmitter (and B adds the Beam streak on WN4).

export type OverContext = {
	at: Vector3, -- the flipbook's anchor in the world
	feet: Vector3?, -- the owner's feet (ground rings)
	look: Vector3?, -- the owner's flat facing (streaks)
	from: Vector3?, -- where a dash started (WN4)
	timeScale: number,
	isLocal: boolean, -- whose screen gets the grade
}

function WarriorLayers.sample(): string
	return choice("LayerSample", Cfg.Sample, { "A", "B" })
end

local function planeAxes(normal: Vector3): (Vector3, Vector3)
	local a = normal:Cross(Vector3.yAxis)
	if a.Magnitude < 0.01 then
		a = normal:Cross(Vector3.xAxis)
	end
	a = a.Unit
	return a, normal:Cross(a).Unit
end

local function cameraNormal(at: Vector3): Vector3
	local camera = workspace.CurrentCamera
	local n = if camera then camera.CFrame.Position - at else Vector3.zAxis
	return if n.Magnitude > 0.01 then n.Unit else Vector3.zAxis
end

-- Sparks / embers / dust (ParticleEmitter), all at once.
local function burstAt(at: Vector3, spec: any, timeScale: number)
	local holder = holderAt(at, 3 / timeScale)
	for i, name in spec.Colors do
		local e = emitter(holder, {
			Texture = if spec.Smoke then SMOKE_TEXTURE else SPARK_TEXTURE,
			Color = ColorSequence.new(color(name)),
			LightEmission = glow(name),
			Size = NumberSequence.new(spec.Size, spec.EndSize or 0),
			Transparency = NumberSequence.new(spec.Transparency or 0, 1),
			Lifetime = NumberRange.new(spec.Lifetime[1] / timeScale, spec.Lifetime[2] / timeScale),
			Speed = NumberRange.new(spec.Speed[1] * timeScale, spec.Speed[2] * timeScale),
			SpreadAngle = Vector2.new(spec.Spread or 180, spec.Spread or 180),
			Acceleration = Vector3.new(0, (spec.Gravity or 0) * timeScale * timeScale, 0),
			Drag = spec.Drag or 3,
			Rotation = NumberRange.new(0, 360),
		})
		local share = math.floor(spec.Count / #spec.Colors) + (if i <= spec.Count % #spec.Colors then 1 else 0)
		e:Emit(share)
	end
end

-- A shock ring flying outward in a plane: parts tweened (Mesh) or particles shot round (Particles).
local function ringAt(centre: Vector3, normal: Vector3, spec: any, timeScale: number, system: string)
	local u, v = planeAxes(normal)
	local seconds = spec.Seconds / timeScale
	local n = spec.Pieces or 20
	if system == "Particles" then
		local holder = holderAt(centre, seconds + 1)
		local e = emitter(holder, {
			Texture = SPARK_TEXTURE,
			Color = ColorSequence.new(color(spec.Color)),
			LightEmission = glow(spec.Color),
			Size = NumberSequence.new(spec.Thick * 2.2, spec.Thick * 0.6),
			Transparency = NumberSequence.new(0, 1),
			Lifetime = NumberRange.new(seconds),
			Speed = NumberRange.new((spec.Reach - spec.Radius) / seconds),
			SpreadAngle = Vector2.new(0, 0),
			Drag = 0,
		})
		for k = 1, n * 2 do
			local a = (k / (n * 2)) * math.pi * 2
			local dir = u * math.cos(a) + v * math.sin(a)
			local p = centre + dir * spec.Radius
			holder.WorldCFrame = CFrame.fromMatrix(p, dir:Cross(normal).Unit, dir)
			e:Emit(1)
		end
		return
	end
	for k = 1, n do
		local a = (k / n) * math.pi * 2
		local dir = u * math.cos(a) + v * math.sin(a)
		local from = centre + dir * spec.Radius
		local to = centre + dir * spec.Reach
		local chord = 2 * math.pi * spec.Radius / n
		local part = fxPart(
			"WarriorLayerRing",
			Vector3.new(chord, spec.Thick, 0.05),
			CFrame.fromMatrix(from, dir:Cross(normal).Unit, dir),
			color(spec.Color),
			if glow(spec.Color) > 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		)
		TweenService:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.fromMatrix(to, dir:Cross(normal).Unit, dir),
			Size = Vector3.new(2 * math.pi * spec.Reach / n, spec.Thick * 0.3, 0.05),
			Transparency = 1,
		}):Play()
		Debris:AddItem(part, seconds + 0.2)
	end
end

-- A streak along a dash (Beam): red body, cyan core, thinning away.
local function streakBeam(from: Vector3, to: Vector3, spec: any, timeScale: number)
	local seconds = spec.Seconds / timeScale
	local a0 = holderAt(from, seconds + 0.5)
	local a1 = holderAt(to, seconds + 0.5)
	local beams = {}
	for _, layer in { { spec.Color, spec.Width }, { spec.Core, spec.Width * 0.3 } } do
		local beam = Instance.new("Beam")
		beam.Name = "WarriorLayerStreak"
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.FaceCamera = true
		beam.Width0 = layer[2] * 0.2
		beam.Width1 = layer[2]
		beam.Color = ColorSequence.new(color(layer[1]))
		beam.LightEmission = glow(layer[1])
		beam.LightInfluence = 0
		beam.Transparency = NumberSequence.new(1, 0)
		beam.Parent = a0
		table.insert(beams, beam)
	end
	animate(spec.Seconds, timeScale, function(elapsed)
		local alpha = 1 - elapsed / spec.Seconds
		for _, beam in beams do
			beam.Transparency = NumberSequence.new(1, 1 - alpha)
		end
	end, function() end)
end

-- The screen grade (Bloom + ColorCorrection under the camera).
local function postGrade(spec: any, timeScale: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local seconds = spec.Seconds / timeScale
	local correction = Instance.new("ColorCorrectionEffect")
	correction.Name = "WarriorLayerGrade"
	correction.Brightness = spec.Brightness or 0
	correction.Contrast = spec.Contrast or 0
	correction.Saturation = spec.Saturation or 0
	correction.TintColor = Color3.new(1, 1, 1):Lerp(color(spec.Tint or "Core"), 0.15)
	correction.Parent = camera
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "WarriorLayerBloom"
	bloom.Intensity = spec.Bloom or 0
	bloom.Size = 24
	bloom.Threshold = 0.8
	bloom.Parent = camera
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(correction, info, {
		Brightness = 0,
		Contrast = 0,
		Saturation = 0,
		TintColor = Color3.new(1, 1, 1),
	}):Play()
	TweenService:Create(bloom, info, { Intensity = 0 }):Play()
	Debris:AddItem(correction, seconds + 0.2)
	Debris:AddItem(bloom, seconds + 0.2)
end

-- The layers over flipbook `name` (nothing when it has none).
function WarriorLayers.over(name: string, ctx: OverContext)
	local spec = Cfg.Over[name]
	if not spec or not Cfg.OverEnabled then
		return
	end
	local sample = WarriorLayers.sample()
	local ts = ctx.timeScale
	local function later(delay: number?, fn: () -> ())
		if delay and delay > 0 then
			task.delay(delay / ts, fn)
		else
			fn()
		end
	end
	for _, b in spec.Bursts or {} do
		later(b.Delay, function()
			local at = if b.AtFeet and ctx.feet then ctx.feet + Vector3.yAxis * 0.3 else ctx.at
			burstAt(at, b, ts)
		end)
	end
	for _, r in spec.Rings or {} do
		later(r.Delay, function()
			local ground = r.Plane == "Ground"
			local centre = if ground and ctx.feet then ctx.feet + Vector3.yAxis * 0.15 else ctx.at
			local normal = if ground then Vector3.yAxis else cameraNormal(centre)
			ringAt(centre, normal, r, ts, if sample == "B" then "Particles" else "Mesh")
		end)
	end
	if spec.Streak and sample == "B" and ctx.from and ctx.feet then
		local up = Vector3.yAxis * (spec.Streak.Up or 3)
		streakBeam(ctx.from + up, ctx.feet + up, spec.Streak, ts)
	end
	if spec.Post and ctx.isLocal then
		later(spec.Post.Delay, function()
			postGrade(spec.Post, ts)
		end)
	end
end

return WarriorLayers
