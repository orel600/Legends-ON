--!strict
-- Ambient life in the open world (client only, cosmetic; WorldDiscoveryConfig.Life). Nothing here is
-- replicated or touches gameplay. Built for phones: few parts, all anchored, no collision / query /
-- shadows, moved together with BulkMoveTo, and anything far from the camera simply stops moving.
--   * Birds circling over the forest, hawks over the peaks, crows over the Ashen Forge.
--   * Ground birds pecking in the meadow; walk close and they burst up and fly off, then return.
--   * Butterflies around you by day and fireflies at night (meadow only).
--   * An aurora over Frostfang Peaks (faint by day, bright at night), visible from the meadow.
--   * Lava bursts on the Ember Wastes' rivers near you.
--   * Landmark touches: waystone crystals bob and spin, hearts / furnace mouths pulse, the Fairy Ring's
--     mushrooms (NightGlow) light up after dark.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Cfg = require(ReplicatedStorage.Shared.Config.WorldDiscoveryConfig)
local WorldZonesConfig = require(ReplicatedStorage.Shared.Config.WorldZonesConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local UiKit = require(script.Parent.UiKit)

local Life = Cfg.Life
local localPlayer = Players.LocalPlayer
local C = Color3.fromRGB

local WorldLife = {}

local folder: Folder

local function newPart(name: string, size: Vector3, color: Color3, material: Enum.Material?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = CFrame.new(0, -500, 0)
	p.Parent = folder
	return p
end

local function scaled(n: number): number
	return if UiKit.isTouch() then math.max(1, math.floor(n * Life.PhoneScale + 0.5)) else n
end

local function cameraPos(): Vector3
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

local function rootPos(): Vector3?
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function zone(): any
	return localPlayer:GetAttribute("Zone")
end

-- ── birds ──────────────────────────────────────────────────────────────

type Bird = {
	body: BasePart,
	left: BasePart,
	right: BasePart,
	head: BasePart?,
	beak: BasePart?,
	tail: BasePart?,
	span: number,
	flap: number,
	headAt: CFrame,
	beakAt: CFrame,
}

-- Zora 2 (Asta Part B 2.12, Nir's phone screenshot): ground birds were a brown block with two 2-stud
-- wings hanging down into the grass and read as broken wooden stakes. Small birds are now a round
-- body with a head and an orange beak, and on the ground the wings fold flat along the back.
local BIRD_LOOK = {
	Small = {
		body = Vector3.new(1, 1, 1),
		ball = true,
		wing = Vector3.new(1.6, 0.1, 0.8),
		color = C(150, 112, 74),
		head = 0.62,
		headColor = C(96, 70, 50),
		flap = 12,
	}, -- big enough to read against the sky on a phone
	Hawk = { body = Vector3.new(1, 0.8, 2.6), wing = Vector3.new(3.6, 0.12, 1.3), color = C(120, 96, 70), flap = 4 },
	Crow = { body = Vector3.new(0.6, 0.5, 1.3), wing = Vector3.new(1.5, 0.08, 0.7), color = C(28, 26, 30), flap = 10 },
}
local BEAK = C(240, 170, 60)

local function newBird(kind: string): Bird
	local look: any = BIRD_LOOK[kind] or BIRD_LOOK.Small
	local body = newPart("Bird", look.body, look.color)
	if look.ball then
		local round = body :: Part
		round.Shape = Enum.PartType.Ball
	end
	local left = newPart("Wing", look.wing, look.color)
	local right = newPart("Wing", look.wing, look.color)
	local head: BasePart? = nil
	local beak: BasePart? = nil
	local tail: BasePart? = nil
	local headAt, beakAt = CFrame.identity, CFrame.identity
	if look.head then
		local h = newPart("BirdHead", Vector3.new(look.head, look.head, look.head), look.headColor)
		local round = h :: Part
		round.Shape = Enum.PartType.Ball
		head = h
		beak = newPart("Beak", Vector3.new(0.16, 0.16, 0.38), BEAK)
		tail = newPart("Tail", Vector3.new(0.45, 0.08, 0.6), look.headColor)
		local r = look.body.Z / 2
		headAt = CFrame.new(0, r * 0.55, -r * 0.85)
		beakAt = CFrame.new(0, r * 0.5, -r * 0.85 - look.head * 0.55)
	end
	return {
		body = body,
		left = left,
		right = right,
		head = head,
		beak = beak,
		tail = tail,
		span = look.wing.X,
		flap = look.flap,
		headAt = headAt,
		beakAt = beakAt,
	}
end

local function poseHead(bird: Bird, cf: CFrame, parts: { BasePart }, cfs: { CFrame })
	if bird.head and bird.beak and bird.tail then
		table.insert(parts, bird.head)
		table.insert(cfs, cf * bird.headAt)
		table.insert(parts, bird.beak)
		table.insert(cfs, cf * bird.beakAt)
		table.insert(parts, bird.tail)
		table.insert(cfs, cf * CFrame.new(0, 0.2, 0.6) * CFrame.Angles(math.rad(-25), 0, 0))
	end
end
local HIDDEN = CFrame.new(0, -500, 0)

-- Writes the bird's CFrames into the batch lists.
local function poseBird(bird: Bird, cf: CFrame, flapAngle: number, parts: { BasePart }, cfs: { CFrame })
	local half = bird.span / 2
	table.insert(parts, bird.body)
	table.insert(cfs, cf)
	table.insert(parts, bird.left)
	table.insert(cfs, cf * CFrame.Angles(0, 0, flapAngle) * CFrame.new(-half, 0, 0))
	table.insert(parts, bird.right)
	table.insert(cfs, cf * CFrame.Angles(0, 0, -flapAngle) * CFrame.new(half, 0, 0))
	poseHead(bird, cf, parts, cfs)
end

-- On the ground: a round bird pecking (wings tucked away; at 1.6 studs they read as stakes).
local function poseBirdFolded(bird: Bird, cf: CFrame, parts: { BasePart }, cfs: { CFrame })
	table.insert(parts, bird.body)
	table.insert(cfs, cf)
	table.insert(parts, bird.left)
	table.insert(cfs, HIDDEN)
	table.insert(parts, bird.right)
	table.insert(cfs, HIDDEN)
	poseHead(bird, cf, parts, cfs)
end

type Flock = { def: any, birds: { Bird }, phases: { number } }
local flocks: { Flock } = {}

local function buildFlocks()
	for _, def in Life.Flocks do
		local f: Flock = { def = def, birds = {}, phases = {} }
		for i = 1, scaled(def.Count) do
			table.insert(f.birds, newBird(def.Kind))
			table.insert(f.phases, (i - 1) * 0.7 + math.random() * 0.3)
		end
		table.insert(flocks, f)
	end
end

local function updateFlocks(t: number, cam: Vector3, parts: { BasePart }, cfs: { CFrame })
	for _, f in flocks do
		local def = f.def
		if (cam - def.Center).Magnitude < Life.UpdateRange + def.Radius then
			for i, bird in f.birds do
				local ph = f.phases[i]
				local a = t * def.Speed + ph
				local r = def.Radius * (0.75 + 0.25 * math.sin(t * 0.3 + ph * 3))
				local pos = def.Center
					+ Vector3.new(math.cos(a) * r, math.sin(t * 0.7 + ph * 2) * 4 + (i % 3) * 3, math.sin(a) * r)
				local dir = Vector3.new(-math.sin(a), 0, math.cos(a)) * math.sign(def.Speed)
				local bank = math.rad(18) * math.sign(def.Speed)
				local cf = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(0, 0, bank)
				local glide = if def.Kind == "Hawk" then 0.25 + 0.75 * math.max(0, math.sin(t * 0.5 + ph)) else 1
				local flap = math.sin(t * bird.flap + ph * 5) * math.rad(45) * glide
				poseBird(bird, cf, flap, parts, cfs)
			end
		end
	end
end

-- ── ground birds ───────────────────────────────────────────────────────

type GroundBird = {
	bird: Bird,
	home: Vector3,
	state: "Ground" | "Fly" | "Gone",
	since: number,
	vel: Vector3,
	yaw: number,
	pos: Vector3,
}
local groundBirds: { GroundBird } = {}

local function buildGroundBirds()
	local rng = Random.new(7)
	for _, spot in Life.GroundBirds.Positions do
		for _ = 1, scaled(Life.GroundBirds.Count) do
			local home = spot + Vector3.new(rng:NextNumber(-4, 4), Cfg.GroundTop + 0.5, rng:NextNumber(-4, 4))
			table.insert(groundBirds, {
				bird = newBird("Small"),
				home = home,
				state = "Ground",
				since = 0,
				vel = Vector3.zero,
				yaw = rng:NextNumber(0, math.pi * 2),
				pos = home,
			})
		end
	end
end

local function updateGroundBirds(
	t: number,
	dt: number,
	cam: Vector3,
	me: Vector3?,
	parts: { BasePart },
	cfs: { CFrame }
)
	local g = Life.GroundBirds
	for i, gb in groundBirds do
		if (cam - gb.home).Magnitude < Life.UpdateRange * 0.6 or gb.state == "Fly" then
			local close = me ~= nil and (me - gb.home).Magnitude < g.ScareRange
			if gb.state == "Ground" then
				if close then
					gb.state = "Fly"
					gb.since = t
					local away = if me then (gb.home - me) * Vector3.new(1, 0, 1) else Vector3.new(1, 0, 0)
					local out = (if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0))
						+ Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 0.8
					gb.vel = out.Unit * 18 + Vector3.new(0, 14 + math.random() * 6, 0)
				else
					-- peck: a little hop and a nod now and then
					local peck = math.max(0, math.sin(t * 3 + i * 1.7)) ^ 8
					if math.sin(t * 0.4 + i) > 0.97 then
						gb.yaw += dt * 3
					end
					local cf = CFrame.new(gb.home + Vector3.new(0, peck * 0.15, 0))
						* CFrame.Angles(0, gb.yaw, 0)
						* CFrame.Angles(-peck * 0.6, 0, 0)
					poseBirdFolded(gb.bird, cf, parts, cfs)
				end
			end
			if gb.state == "Fly" then
				gb.vel += Vector3.new(0, 6 * dt, 0)
				gb.pos += gb.vel * dt
				local cf = CFrame.lookAt(gb.pos, gb.pos + gb.vel)
				poseBird(gb.bird, cf, math.sin(t * 22 + i) * math.rad(55), parts, cfs)
				if t - gb.since > 5 then
					gb.state = "Gone"
					gb.since = t
					poseBird(gb.bird, CFrame.new(0, -500, 0), 0, parts, cfs)
				end
			elseif gb.state == "Gone" then
				if t - gb.since > g.ReturnSeconds and not (me and (me - gb.home).Magnitude < g.ScareRange * 2) then
					gb.state = "Ground"
					gb.pos = gb.home
				end
			end
		end
	end
end

-- ── butterflies + fireflies (meadow) ───────────────────────────────────

type Butterfly = { left: BasePart, right: BasePart, pos: Vector3, target: Vector3, phase: number }
local butterflies: { Butterfly } = {}
local fireflyPart: BasePart? = nil
local fireflies: ParticleEmitter? = nil

local function buildButterflies()
	for i = 1, scaled(Life.Butterflies.Count) do
		local color = Life.Butterflies.Colors[(i - 1) % #Life.Butterflies.Colors + 1]
		-- SmoothPlastic, not Neon: glowing flat squares read as a rendering glitch on a phone
		local left = newPart("Butterfly", Vector3.new(0.5, 0.05, 0.55), color, Enum.Material.SmoothPlastic)
		local right = newPart("Butterfly", Vector3.new(0.5, 0.05, 0.55), color, Enum.Material.SmoothPlastic)
		table.insert(
			butterflies,
			{ left = left, right = right, pos = Vector3.zero, target = Vector3.zero, phase = i * 1.3 }
		)
	end
	local holder = newPart("Fireflies", Vector3.new(Life.Fireflies.Range * 2, 6, Life.Fireflies.Range * 2), C(0, 0, 0))
	holder.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Life.Fireflies.Color)
	e.LightEmission = 1
	e.Brightness = 2
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 0.28),
		NumberSequenceKeypoint.new(0.7, 0.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Lifetime = NumberRange.new(4, 6)
	e.Speed = NumberRange.new(0.3, 1)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, 0.2, 0)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Rate = 0
	e.Parent = holder
	fireflyPart = holder
	fireflies = e
end

local function updateMeadowBugs(
	t: number,
	dt: number,
	me: Vector3?,
	night: boolean,
	parts: { BasePart },
	cfs: { CFrame }
)
	local inMeadow = me ~= nil and zone() == "Meadow"
	local showFlies = inMeadow and not night
	local fly = Life.Butterflies
	local range = fly.Range
	local camera = workspace.CurrentCamera
	local camPos = if camera then camera.CFrame.Position else nil
	-- Too close to the lens, or on the line from the camera to the hero: a butterfly there fills the
	-- phone screen as a flat colour blob (Nir: "looks like a glitch"). Such spots are never chosen.
	local function inView(p: Vector3): boolean
		if not camPos or not me then
			return false
		end
		if (p - camPos).Magnitude < fly.CameraClearStuds then
			return true
		end
		local line = me - camPos
		local along = math.clamp((p - camPos):Dot(line) / math.max(line:Dot(line), 1e-3), 0, 1)
		return (p - (camPos + line * along)).Magnitude < fly.SightLineClearStuds
	end
	local function spot(around: Vector3): Vector3
		local p = around
		for _ = 1, 8 do
			local a = math.random() * math.pi * 2
			local r = fly.MinStuds + math.random() * (range - fly.MinStuds)
			p = around
				+ Vector3.new(
					math.cos(a) * r,
					fly.LowStuds + math.random() * (fly.HighStuds - fly.LowStuds),
					math.sin(a) * r
				)
			if not inView(p) then
				break
			end
		end
		return p
	end
	for _, b in butterflies do
		if showFlies and me then
			if
				(b.pos - me).Magnitude > range * 1.4
				or b.pos == Vector3.zero
				or (camPos and (b.pos - camPos).Magnitude < fly.CameraClearStuds * 0.6)
			then
				b.pos = spot(me)
				b.target = b.pos
			end
			-- passing close to the hero AND still heading at them: turn away (Asta 3 saw one at 2 studs)
			local nearHero = Vector3.new(b.pos.X - me.X, 0, b.pos.Z - me.Z).Magnitude < fly.MinStuds * 0.6
				and (b.target - b.pos):Dot(me - b.pos) > 0
			if (b.target - b.pos).Magnitude < 1 or inView(b.target) or nearHero then
				b.target = spot(me)
			end
			local dir = (b.target - b.pos).Unit
			b.pos += dir * fly.Speed * dt + Vector3.new(0, math.sin(t * 6 + b.phase) * 1.5 * dt, 0)
			local cf = CFrame.lookAt(b.pos, b.pos + dir)
			local flap = math.abs(math.sin(t * 16 + b.phase)) * math.rad(70)
			table.insert(parts, b.left)
			table.insert(cfs, cf * CFrame.Angles(0, 0, flap) * CFrame.new(-0.25, 0, 0))
			table.insert(parts, b.right)
			table.insert(cfs, cf * CFrame.Angles(0, 0, -flap) * CFrame.new(0.25, 0, 0))
		elseif b.pos ~= Vector3.zero then
			b.pos = Vector3.zero
			table.insert(parts, b.left)
			table.insert(cfs, CFrame.new(0, -500, 0))
			table.insert(parts, b.right)
			table.insert(cfs, CFrame.new(0, -500, 0))
		end
	end
	if fireflyPart and fireflies then
		local on = inMeadow and night
		fireflies.Rate = if on then Life.Fireflies.Rate * (if UiKit.isTouch() then 0.6 else 1) else 0
		if on and me then
			table.insert(parts, fireflyPart)
			table.insert(cfs, CFrame.new(me + Vector3.new(0, 1.5, 0)))
		end
	end
end

-- ── aurora over the peaks ──────────────────────────────────────────────

-- Soft ribbons: Beams (gradient edges, glow, gentle wave via CurveSize) instead of blocks. Each curtain
-- is a few stacked beams of falling width, so the edges fade out instead of ending hard.
type Curtain = { beams: { Beam }, alphas: { number }, phase: number }
local curtains: { Curtain } = {}

local function buildAurora()
	local a = Life.Aurora
	local anchor = newPart("AuroraAnchor", Vector3.new(1, 1, 1), C(0, 0, 0))
	anchor.Transparency = 1
	anchor.CFrame = CFrame.new(a.Center)
	local count = #a.Colors
	local seg = a.Width / count
	local layers = if UiKit.isTouch() then 2 else 3
	for k = 1, count do
		local x0 = -a.Width / 2 + (k - 1) * seg - seg * 0.25
		local z = (k % 2) * 40 - 20
		local att0 = Instance.new("Attachment")
		att0.Position = Vector3.new(x0, (k % 2) * 14, z)
		att0.Parent = anchor
		local att1 = Instance.new("Attachment")
		att1.Position = Vector3.new(x0 + seg * 1.5, ((k + 1) % 2) * 14, z - 25)
		att1.Parent = anchor
		local curtain: Curtain = { beams = {}, alphas = {}, phase = k * 1.7 }
		for layer = 1, layers do
			local beam = Instance.new("Beam")
			beam.Attachment0 = att0
			beam.Attachment1 = att1
			beam.FaceCamera = true
			beam.LightEmission = 1
			beam.Brightness = 1.6
			beam.LightInfluence = 0
			beam.Segments = 24
			beam.Color = ColorSequence.new(a.Colors[k], a.Colors[k % count + 1])
			local width = a.Height * (1.15 - 0.3 * layer)
			beam.Width0 = width
			beam.Width1 = width * 0.8
			beam.Parent = anchor
			table.insert(curtain.beams, beam)
			table.insert(curtain.alphas, 0.35 + 0.2 * (layers - layer)) -- wide layers are fainter
		end
		table.insert(curtains, curtain)
	end
end

local lastAuroraAlpha = -1

local function updateAurora(t: number, nightAmount: number, _parts: { BasePart }, _cfs: { CFrame })
	local a = Life.Aurora
	local base = a.DayTransparency + (a.NightTransparency - a.DayTransparency) * nightAmount
	for _, c in curtains do
		for _, beam in c.beams do
			beam.CurveSize0 = math.sin(t * 0.22 + c.phase) * 60
			beam.CurveSize1 = math.sin(t * 0.17 + c.phase * 1.3) * 60
		end
	end
	-- transparency only when it changed noticeably (NumberSequences are not free to rebuild)
	if math.abs(base - lastAuroraAlpha) < 0.01 then
		return
	end
	lastAuroraAlpha = base
	for _, c in curtains do
		for i, beam in c.beams do
			local mid = math.clamp(1 - (1 - base) * (1 - c.alphas[i]) * 1.6, 0, 1)
			beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.25, mid),
				NumberSequenceKeypoint.new(0.75, mid),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
	end
end

-- ── lava bursts (Ember Wastes) ─────────────────────────────────────────

local burstPart: BasePart? = nil
local burstEmitter: ParticleEmitter? = nil
local burstLight: PointLight? = nil
local nextBurst = 0

local function buildBursts()
	local p = newPart("LavaBurst", Vector3.new(2, 0.2, 2), C(0, 0, 0))
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(C(255, 200, 80), C(255, 70, 20))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0.1) })
	e.Lifetime = NumberRange.new(0.6, 1.1)
	e.Speed = NumberRange.new(10, 18)
	e.SpreadAngle = Vector2.new(25, 25)
	e.Acceleration = Vector3.new(0, -35, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 0
	e.Parent = p
	local l = Instance.new("PointLight")
	l.Color = C(255, 140, 60)
	l.Range = 16
	l.Brightness = 0
	l.Shadows = false
	l.Parent = p
	burstPart, burstEmitter, burstLight = p, e, l
end

local function updateBursts(t: number, me: Vector3?)
	if not (burstPart and burstEmitter and burstLight) then
		return
	end
	if burstLight.Brightness > 0 then
		burstLight.Brightness = math.max(0, burstLight.Brightness - 0.08)
	end
	if t < nextBurst or not me or zone() ~= "Ember" then
		return
	end
	nextBurst = t
		+ Life.LavaBursts.EverySeconds.Min
		+ math.random() * (Life.LavaBursts.EverySeconds.Max - Life.LavaBursts.EverySeconds.Min)
	local options: { Vector3 } = {}
	for _, strip in WorldZonesConfig.LavaStrips do
		if (strip.Center - me).Magnitude < Life.LavaBursts.Range then
			local cf = CFrame.new(strip.Center) * CFrame.Angles(0, math.rad(strip.Yaw), 0)
			local local_ =
				Vector3.new((math.random() - 0.5) * strip.Size.X * 0.9, 0, (math.random() - 0.5) * strip.Size.Y * 0.6)
			table.insert(options, (cf * CFrame.new(local_)).Position)
		end
	end
	local isle = Cfg.MoltenIsle
	if (isle.Center - me).Magnitude < Life.LavaBursts.Range then
		local a = math.random() * math.pi * 2
		local r = (isle.IslandRadius + isle.LavaOuterRadius) / 2
		table.insert(options, isle.Center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
	end
	if #options == 0 then
		return
	end
	local at = options[math.random(1, #options)]
	burstPart.CFrame = CFrame.new(at + Vector3.new(0, 0.6, 0))
	burstEmitter:Emit(if UiKit.isTouch() then 8 else 14)
	burstLight.Brightness = 2.5
end

-- ── landmark touches ───────────────────────────────────────────────────

local crystalBase: { [BasePart]: CFrame } = {}
local pulseBase: { [BasePart]: number } = {}

local function updateTouches(t: number, cam: Vector3, parts: { BasePart }, cfs: { CFrame })
	for _, crystal in CollectionService:GetTagged("WaystoneCrystal") do
		if crystal:IsA("BasePart") and (crystal.Position - cam).Magnitude < 200 then
			local base = crystalBase[crystal]
			if not base then
				base = crystal.CFrame
				crystalBase[crystal] = base
			end
			table.insert(parts, crystal)
			table.insert(
				cfs,
				CFrame.new(base.Position + Vector3.new(0, math.sin(t * 1.6) * 0.5, 0)) * CFrame.Angles(0, t * 0.9, 0)
			)
		end
	end
	for _, p in CollectionService:GetTagged("PulseGlow") do
		if p:IsA("BasePart") and (p.Position - cam).Magnitude < 500 then
			local base = pulseBase[p]
			if not base then
				base = p.Transparency
				pulseBase[p] = base
			end
			p.Transparency = math.clamp(base + 0.18 + 0.18 * math.sin(t * 2.2), 0, 1)
		end
	end
end

local lastNight: boolean? = nil

local function updateNightGlow(night: boolean)
	if night == lastNight then
		return
	end
	lastNight = night
	for _, p in CollectionService:GetTagged("NightGlow") do
		if p:IsA("BasePart") then
			if p.Name ~= "Glow" then
				p.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
			local l = p:FindFirstChild("NightLight")
			if l and l:IsA("PointLight") then
				l.Brightness = if night then 1.6 else 0
			end
		end
	end
end

-- ── start ──────────────────────────────────────────────────────────────

function WorldLife.start()
	folder = Instance.new("Folder")
	folder.Name = "WorldLife"
	folder.Parent = workspace
	buildFlocks()
	buildGroundBirds()
	buildButterflies()
	buildAurora()
	buildBursts()

	local parts: { BasePart } = {}
	local cfs: { CFrame } = {}
	local slow = 0
	local night = false
	local nightAmount = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local t = os.clock()
		-- only in the open world (not in an arena run)
		if not WorldZones.isOverworld(zone()) then
			return
		end
		slow -= dt
		if slow <= 0 then
			slow = 1
			local clock = TownClock.clockTime(workspace:GetServerTimeNow())
			night = TownClock.isNight(clock)
			nightAmount = TownClock.nightAmount(clock)
			updateNightGlow(night)
		end
		table.clear(parts)
		table.clear(cfs)
		local cam = cameraPos()
		local me = rootPos()
		updateFlocks(t, cam, parts, cfs)
		updateGroundBirds(t, dt, cam, me, parts, cfs)
		updateMeadowBugs(t, dt, me, night, parts, cfs)
		updateAurora(t, nightAmount, parts, cfs)
		updateTouches(t, cam, parts, cfs)
		updateBursts(t, me)
		if #parts > 0 then
			workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return WorldLife
