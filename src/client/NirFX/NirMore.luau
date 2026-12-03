--!strict
-- Round 2 of the combat looks in the new VFX style (NirFxConfig.Gear / Kill / Boss / Weapon /
-- Class): gear powers, the kill burst and the boss-fight pieces (called by KillJuice and
-- BossFightFx), the weapon skills (Frost Lance, Chain Bolt, Shatter, Overload, chill / static pips,
-- the ice block) and the Archer / Mage / Assassin class skills. Built from the same toolkit pieces
-- (NirKit) as Nir's picks: several systems in each, a black core with a purple / red wrap where it
-- fits, ice cyan / white, storm blue / violet. Client only, purely visual.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ClassSkillConfig = require(ReplicatedStorage.Shared.Config.ClassSkillConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Cfg = require(ReplicatedStorage.Shared.Config.NirFxConfig)
local WeaponSkillConfig = require(ReplicatedStorage.Shared.Config.WeaponSkillConfig)
local Kit = require(script.Parent.NirKit)
local C = require(script.Parent.NirCommon)

local NirMore = {}

local clamp, lerp, eo, sm = Kit.clamp, Kit.lerp, Kit.eo, Kit.sm
local rootOf, chestOf, topOf, isModel, mine = C.rootOf, C.chestOf, C.topOf, C.isModel, C.mine
local PAL = Cfg.Palettes
local G, K, B, W, CL = Cfg.Gear, Cfg.Kill, Cfg.Boss, Cfg.Weapon, Cfg.Class
local localPlayer = Players.LocalPlayer
local TAU = math.pi * 2

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.fromHex("05050a")
local RED = Color3.fromHex("ff1a2e")
local DEEP = Color3.fromHex("b0001a")
local PURPLE = Color3.fromHex("8a2bff")
local VIOLET = Color3.fromHex("c06bff")
local CYAN = Color3.fromHex("4de8ff")
local ICE = Color3.fromHex("bff6ff")
local BLUE = Color3.fromHex("1f4bff")
local GOLD = Color3.fromHex("ffcc4d") -- loot only

local rng = Random.new()

-- ===================================================================== shared pieces

-- A flash + dark star at a spot (the hit A look without sparks), tinted.
local function pop(scope: Kit.Scope, at: Vector3, color: Color3, size: number)
	Kit.burst(scope, at, {
		tex = "Flash",
		n = 1,
		speed = 0,
		life = 0.28,
		s0 = size,
		s1 = size * 2,
		col = WHITE:Lerp(color, 0.3),
		a = 0.9,
	})
	Kit.burst(scope, at, {
		tex = "Smoke",
		n = 1,
		speed = 0,
		life = 0.32,
		s0 = size * 1.4,
		s1 = size * 2.2,
		col = BLACK,
		a = 0.55,
		additive = false,
	})
end

local function sparks(scope: Kit.Scope, at: Vector3, color: Color3, n: number, speed: number)
	Kit.burst(scope, at, {
		tex = "Ember",
		n = n,
		speed = speed,
		drag = 2.5,
		grav = -9,
		life = 0.5,
		s0 = 0.32,
		s1 = 0.05,
		col = WHITE,
		col2 = color,
		a = 1.3,
		stretch = 2.6,
		flipbook = false,
	})
end

-- A jagged bolt from a to b that re-rolls its kinks every frame (it flickers): a white core in a
-- wide coloured glow. Returns a setter: (a, b, alpha).
local function lightning(
	scope: Kit.Scope,
	segments: number,
	color: Color3,
	width: number
): (Vector3, Vector3, number) -> ()
	local lines = {}
	for i = 1, segments do
		lines[i] = Kit.line(scope)
	end
	return function(a: Vector3, b: Vector3, alpha: number)
		local d = b - a
		local len = d.Magnitude
		local side = if len > 1e-3 then d.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
		if side.Magnitude < 1e-3 then
			side = Vector3.xAxis
		end
		side = side.Unit
		local up = if len > 1e-3 then side:Cross(d.Unit) else Vector3.yAxis
		local last = a
		for i = 1, segments do
			local k = i / segments
			local p = a + d * k
			if i < segments then
				local jag = len * 0.08
				p += side * rng:NextNumber(-jag, jag) + up * rng:NextNumber(-jag, jag)
			end
			lines[i]:set(last, p, width, color, alpha)
			last = p
		end
	end
end

local function groundAt(at: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { Kit.folder() }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	params.RespectCanCollide = true
	local hit = workspace:Raycast(at + Vector3.yAxis * 4, Vector3.yAxis * -30, params)
	return if hit then hit.Position else at - Vector3.yAxis * 3
end

-- A double ring racing out along the ground, dark dust lifting from it, a light (boss intro, rage,
-- slams, the kill of a rare). Public: BossFightFx uses it.
function NirMore.shockwave(at: Vector3, radius: number, color: Color3, seconds: number)
	if not Kit.near(at) then
		return
	end
	local base = groundAt(at) + Vector3.yAxis * 0.15
	local scope = Kit.scope()
	local outer = Kit.ring(scope)
	local inner = Kit.ring(scope)
	local light = Kit.light(scope)
	Kit.burst(scope, base + Vector3.yAxis * 0.5, {
		tex = "Smoke",
		n = B.DustCount,
		speed = radius * 0.6,
		spread = 0.9,
		hemi = true,
		drag = 3,
		grav = 1,
		life = seconds * 1.4,
		s0 = 2,
		s1 = 4.5,
		col = BLACK,
		a = 0.6,
		additive = false,
	})
	Kit.run(scope, seconds * 1.4 + 0.1, function(age: number)
		local k = clamp(age / seconds)
		outer:set(base, lerp(1, radius, eo(k)), color, 1.6 * (1 - k), 0.08)
		local k2 = clamp(age / (seconds * 1.4))
		inner:set(
			base + Vector3.yAxis * 0.05,
			lerp(0.6, radius * 0.65, eo(k2)),
			DEEP:Lerp(color, 0.5),
			1.1 * (1 - k2),
			0.14
		)
		light:set(base + Vector3.yAxis * 2, color, 1.4 * math.exp(-age * 5))
		return nil
	end)
end

-- A light pillar (a boss's death): a ForceField column + a white beam core, swelling then thinning.
function NirMore.pillar(at: Vector3, color: Color3, height: number)
	if not Kit.near(at) then
		return
	end
	local base = groundAt(at)
	local scope = Kit.scope()
	local column = Kit.pillar(scope)
	local core = Kit.line(scope)
	local light = Kit.light(scope)
	Kit.burst(
		scope,
		base + Vector3.yAxis * 2,
		{ tex = "Flash", n = 1, speed = 0, life = 0.4, s0 = 6, s1 = 12, col = WHITE, a = 1 }
	)
	Kit.burst(scope, base + Vector3.yAxis, {
		tex = "Ember",
		n = 30,
		speed = 6,
		dir = Vector3.yAxis,
		spread = 0.25,
		grav = 4,
		life = 1.4,
		s0 = 0.4,
		s1 = 0.05,
		col = WHITE,
		col2 = color,
		a = 1.2,
		delay = 0.8,
		flipbook = false,
	})
	Kit.run(scope, B.PillarSeconds, function(age: number)
		local swell = eo(clamp(age / 0.25))
		local thin = 1 - sm(0.6, B.PillarSeconds, age)
		column:set(base, 3.5 * swell * (0.2 + 0.8 * thin), height, color, 0.9 * thin)
		core:set(base, base + Vector3.yAxis * height, 2.2 * swell * thin, WHITE:Lerp(color, 0.3), 1.4 * thin)
		light:set(base + Vector3.yAxis * 4, color, 2 * thin)
		return nil
	end)
end

-- Loot sparks thrown out of a body, landing around it (gold + the tier colour), each with a short
-- ribbon behind it.
function NirMore.fountain(at: Vector3, color: Color3, count: number)
	if not Kit.near(at) then
		return
	end
	local ground = groundAt(at).Y
	local scope = Kit.scope()
	local drops = {}
	for i = 1, count do
		local a = (i / count) * TAU + rng:NextNumber(-0.3, 0.3)
		local distance = rng:NextNumber(4, 10)
		local tint = if i % 3 == 0 then color else GOLD
		local land = Vector3.new(at.X + math.cos(a) * distance, ground + 0.4, at.Z + math.sin(a) * distance)
		local sprite = Kit.sprite(scope, "Glow")
		local ribbon = Kit.ribbon(scope, 0.18, WHITE, tint, 1)
		table.insert(drops, {
			land = land,
			peak = rng:NextNumber(7, 12),
			up = rng:NextNumber(0.35, 0.5),
			tint = tint,
			sprite = sprite,
			ribbon = ribbon,
		})
	end
	Kit.run(scope, B.FountainLife, function(age: number)
		for _, d in drops do
			local total = d.up + 0.45
			local k = clamp(age / total)
			local p = at:Lerp(d.land, k) + Vector3.yAxis * (math.sin(k * math.pi) * d.peak)
			local fade = 1 - sm(total, B.FountainLife, age)
			if d.sprite then
				d.sprite:set(p, 1.6 * fade, d.tint, fade)
			end
			d.ribbon:set(p + Vector3.yAxis * 0.18, p - Vector3.yAxis * 0.18)
		end
		return nil
	end)
end

-- An enraged boss / leader: dark smoke rising off it, red embers, a pulsing red light, until it is gone.
function NirMore.rage(model: Model, color: Color3)
	local root = rootOf(model)
	if not root or root:FindFirstChild("NirRage") then
		return
	end
	local holder = Instance.new("Attachment")
	holder.Name = "NirRage"
	holder.Parent = root
	local function emitter(tex: string, additive: boolean): ParticleEmitter?
		local texture = (Cfg.Textures :: any)[tex]
		if type(texture) ~= "string" or texture == "" then
			return nil
		end
		local e = Instance.new("ParticleEmitter")
		e.Texture = texture
		e.LightEmission = if additive then 1 else 0
		e.LightInfluence = 0
		e.EmissionDirection = Enum.NormalId.Top
		e.Shape = Enum.ParticleEmitterShape.Sphere
		e.Parent = holder
		return e
	end
	local smoke = emitter("Smoke", false)
	if smoke then
		smoke.Color = ColorSequence.new(BLACK, Color3.fromHex("1a0410"))
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 3.6) })
		smoke.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		smoke.Lifetime = NumberRange.new(1, 1.6)
		smoke.Speed = NumberRange.new(2, 4)
		smoke.Acceleration = Vector3.new(0, 3, 0)
		smoke.SpreadAngle = Vector2.new(30, 30)
		smoke.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		smoke.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		smoke.Rate = B.RageRate * 0.6
	end
	local embers = emitter("Ember", true)
	if embers then
		embers.Color = ColorSequence.new(WHITE, color)
		embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
		embers.Lifetime = NumberRange.new(0.7, 1.2)
		embers.Speed = NumberRange.new(5, 9)
		embers.Acceleration = Vector3.new(0, 5, 0)
		embers.SpreadAngle = Vector2.new(40, 40)
		embers.Brightness = 1.6
		embers.Rate = B.RageRate
	end
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 18
	light.Shadows = false
	light.Parent = holder
	local connection: RBXScriptConnection? = nil
	connection = RunService.Heartbeat:Connect(function()
		if not holder.Parent or not model.Parent then
			if connection then
				connection:Disconnect()
			end
			holder:Destroy()
			return
		end
		light.Brightness = 1.4 + 1.2 * (0.5 + 0.5 * math.sin(os.clock() * 6))
		Kit.glow(model, color, 0.18 + 0.08 * math.sin(os.clock() * 6))
	end)
end

-- ===================================================================== kill burst (KillJuice)

export type KillOptions = {
	rank: number,
	colour: Color3, -- the creature's own colour (its chunks)
	tier: Color3, -- Rare and up: the ring
	mine: boolean,
	zone: string, -- "Frost" / "Ember" / anything else
	chunks: number,
	flavour: number,
	scale: number,
	big: boolean,
	ringSize: number,
}

function NirMore.killBurst(at: Vector3, o: KillOptions)
	if not Kit.near(at) then
		return
	end
	local scope = Kit.scope()
	local s = o.scale
	Kit.burst(scope, at, {
		tex = "Flash",
		n = 1,
		speed = 0,
		life = 0.3,
		s0 = K.FlashSize[1] * s,
		s1 = K.FlashSize[2] * s,
		col = WHITE,
		a = 1,
	})
	Kit.burst(scope, at, {
		tex = "Smoke",
		n = 1,
		speed = 0,
		life = 0.4,
		s0 = K.StarSize[1] * s,
		s1 = K.StarSize[2] * s,
		col = BLACK,
		a = 0.7,
		additive = false,
	})
	if o.chunks > 0 then
		Kit.throw(at, {
			n = o.chunks,
			seed = rng:NextInteger(1, 1e6),
			speed = K.ChunkSpeed,
			size = 0.45,
			life = K.ChunkLife,
			color = o.colour,
			material = Enum.Material.SmoothPlastic,
		})
	end
	local light = Kit.light(scope)
	local lightColour = RED
	if o.zone == "Frost" then
		lightColour = CYAN
		Kit.throw(at, {
			n = o.flavour,
			seed = rng:NextInteger(1, 1e6),
			speed = 8,
			size = 0.35,
			life = 0.9,
			color = ICE,
			material = Enum.Material.Ice,
		})
		sparks(scope, at, CYAN, math.round(K.Sparks * s), 10)
	elseif o.zone == "Ember" then
		Kit.burst(scope, at, {
			tex = "Ember",
			n = math.round(o.flavour * 2),
			speed = 7,
			drag = 1.5,
			grav = 4,
			life = 1,
			s0 = 0.35,
			s1 = 0.05,
			col = WHITE,
			col2 = RED,
			a = 1.3,
			flipbook = false,
		})
		Kit.burst(scope, at, {
			tex = "Smoke",
			n = 4,
			speed = 2,
			grav = 2,
			life = 1.2,
			s0 = 1.6 * s,
			s1 = 3.4 * s,
			col = Color3.fromHex("12040a"),
			a = 0.6,
			additive = false,
		})
	else
		lightColour = PURPLE
		Kit.burst(scope, at, {
			tex = "Wisp",
			n = math.max(2, math.round(o.flavour * 0.6)),
			speed = 3,
			drag = 2,
			grav = 1,
			life = 0.9,
			s0 = 1.2 * s,
			s1 = 2.6 * s,
			col = VIOLET,
			col2 = PURPLE,
			a = 0.6,
		})
		sparks(scope, at, PURPLE, math.round(K.Sparks * s), 9)
	end
	if o.big then
		lightColour = o.tier
	end
	local ring = Kit.ring(scope)
	local base = groundAt(at) + Vector3.yAxis * 0.15
	Kit.run(scope, 1.3, function(age: number)
		light:set(at, lightColour, (if o.big then 1.4 else 0.8) * math.exp(-age * 6))
		if o.big then
			local k = clamp(age / K.RingSeconds)
			ring:set(base, lerp(1, o.ringSize / 2, eo(k)), o.tier, 1.5 * (1 - k), 0.1)
		end
		return nil
	end)
	if o.mine then
		C.shake(0.4 + 0.15 * o.rank)
	end
end

-- ===================================================================== gear powers

local function freeze(target: Model, seconds: number)
	local base = groundAt(chestOf(target))
	if not Kit.near(base) then
		return
	end
	local scope = Kit.scope()
	local spikes, dirs = {}, {}
	for i = 1, G.FreezeSpikes do
		spikes[i] = Kit.spike(scope, ICE)
		local a = (i / G.FreezeSpikes) * TAU + rng:NextNumber(-0.3, 0.3)
		dirs[i] = { a = a, len = rng:NextNumber(1.4, 2.4) }
	end
	local frost = Kit.ground(scope, "Frost")
	local ring = Kit.ring(scope)
	sparks(scope, chestOf(target), CYAN, 10, 7)
	Kit.run(scope, seconds + 0.4, function(age: number)
		local grow = eo(clamp(age / 0.14)) * (1 - sm(seconds, seconds + 0.35, age))
		for i, spike in spikes do
			local d = dirs[i]
			local out = Vector3.new(math.cos(d.a), 0, math.sin(d.a))
			spike:set(base + out * 1.3, (out * 0.45 + Vector3.yAxis).Unit, d.len * grow, 1.4)
		end
		if frost then
			frost:set(base, 3.2 * eo(clamp(age / 0.2)), CYAN, 1.1 * (1 - sm(seconds - 0.2, seconds + 0.3, age)))
		end
		local k = clamp(age / 0.35)
		ring:set(base + Vector3.yAxis * 0.1, lerp(0.5, 3.4, eo(k)), ICE, 1.4 * (1 - k), 0.1)
		if target.Parent then
			Kit.glow(target, CYAN, 0.7 * (1 - sm(seconds - 0.2, seconds + 0.2, age)))
		end
		return nil
	end)
end

local function chain(points: { Vector3 }, color: Color3, width: number, delayPer: number)
	if #points < 2 or not Kit.near(points[1]) then
		return
	end
	local scope = Kit.scope()
	local bolts = {}
	for i = 1, #points - 1 do
		bolts[i] = lightning(scope, 5, color, width)
	end
	local light = Kit.light(scope)
	local popped: { [number]: boolean } = {}
	Kit.run(scope, G.ChainSeconds + delayPer * #points + 0.1, function(age: number)
		for i, bolt in bolts do
			local t = age - delayPer * (i - 1)
			local alpha = if t < 0 then 0 else 1.6 * (1 - sm(G.ChainSeconds * 0.5, G.ChainSeconds, t))
			bolt(points[i], points[i + 1], alpha)
			if t >= 0 and not popped[i] then
				popped[i] = true
				pop(scope, points[i + 1], color, 1.2)
				sparks(scope, points[i + 1], color, 6, 8)
			end
		end
		light:set(points[1], color, 1.2 * math.exp(-age * 6))
		return nil
	end)
end

local function bite(target: Model)
	local at = chestOf(target)
	if not Kit.near(at) then
		return
	end
	local scope = Kit.scope()
	local upper, lower = Kit.arc(scope), Kit.arc(scope)
	local camera = workspace.CurrentCamera
	local toCam = if camera then (camera.CFrame.Position - at) else Vector3.zAxis
	local flat = Vector3.new(toCam.X, 0, toCam.Z)
	local face = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
	local bitten = false
	Kit.run(scope, G.BiteSeconds + 0.25, function(age: number)
		local k = clamp(age / G.BiteSeconds)
		local close = eo(k)
		local fade = 1 - sm(G.BiteSeconds, G.BiteSeconds + 0.25, age)
		-- two fangs (arcs in the plane facing you) snapping shut on the monster
		local side = face:Cross(Vector3.yAxis)
		local frameUp = CFrame.fromMatrix(at + Vector3.yAxis * lerp(1.4, 0.25, close), side, face)
		local frameDown = CFrame.fromMatrix(at - Vector3.yAxis * lerp(1.4, 0.25, close), -side, face)
		upper:set(frameUp * CFrame.Angles(0, math.pi * 0.05, 0), 1.3, math.pi * 0.9, 1, 0.55, DEEP, RED, 1.5 * fade)
		lower:set(frameDown * CFrame.Angles(0, math.pi * 0.05, 0), 1.3, math.pi * 0.9, 1, 0.55, DEEP, RED, 1.5 * fade)
		if age >= G.BiteSeconds and not bitten then
			bitten = true
			C.hitA(at, PAL.Assassin, 71, 0.7, false)
		end
		return nil
	end)
end

local function splash(at: Vector3, radius: number)
	if not Kit.near(at) then
		return
	end
	local base = groundAt(at) + Vector3.yAxis * 0.12
	local scope = Kit.scope()
	local ring = Kit.ring(scope)
	local inner = Kit.ring(scope)
	Kit.burst(scope, base + Vector3.yAxis * 0.6, {
		tex = "Smoke",
		n = 6,
		speed = radius * 0.8,
		spread = 0.9,
		hemi = true,
		drag = 3,
		life = 0.6,
		s0 = 1.4,
		s1 = 3,
		col = BLACK,
		a = 0.55,
		additive = false,
	})
	sparks(scope, base + Vector3.yAxis, PURPLE, 10, 10)
	Kit.run(scope, G.SplashSeconds + 0.1, function(age: number)
		local k = clamp(age / G.SplashSeconds)
		ring:set(base, lerp(0.6, radius, eo(k)), PURPLE, 1.5 * (1 - k), 0.1)
		inner:set(base, lerp(0.3, radius * 0.6, eo(k)), RED, 1 * (1 - k), 0.14)
		return nil
	end)
end

local function drain(from: Model, to: Model)
	local a = chestOf(from)
	if not Kit.near(a) then
		return
	end
	local scope = Kit.scope()
	local orb = Kit.sprite(scope, "Glow")
	local ribbon = Kit.ribbon(scope, 0.2, WHITE, RED, 1.3)
	Kit.run(scope, G.DrainSeconds + 0.25, function(age: number)
		local k = clamp(age / G.DrainSeconds)
		local b = if to.Parent then chestOf(to) else a
		local p = a:Lerp(b, eo(k)) + Vector3.yAxis * (math.sin(k * math.pi) * 1.5)
		if orb then
			orb:set(p, 1.4, RED, 1 - sm(0.9, 1, k))
		end
		ribbon:set(p + Vector3.yAxis * 0.15, p - Vector3.yAxis * 0.15)
		if k >= 1 and to.Parent then
			Kit.glow(to, RED, 0.35 * (1 - sm(G.DrainSeconds, G.DrainSeconds + 0.25, age)))
		end
		return nil
	end)
end

local function burn(target: Model, seconds: number)
	local root = rootOf(target)
	if not root or not Kit.near(root.Position) then
		return
	end
	local texture = Cfg.Textures.Flame
	if texture == "" then
		return
	end
	local holder = Instance.new("Attachment")
	holder.Name = "NirBurn"
	holder.Parent = root
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Color = ColorSequence.new(WHITE, RED)
	e.Brightness = 1.4
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0.3) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.4, 0.7)
	e.Speed = NumberRange.new(2, 4)
	e.Acceleration = Vector3.new(0, 6, 0)
	e.SpreadAngle = Vector2.new(25, 25)
	e.EmissionDirection = Enum.NormalId.Top
	e.Shape = Enum.ParticleEmitterShape.Box
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	e.Rate = G.BurnRate
	e.Parent = holder
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = Cfg.Textures.Smoke
	smoke.LightEmission = 0
	smoke.LightInfluence = 0
	smoke.Color = ColorSequence.new(Color3.fromHex("12040a"))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 2.4) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(0.8, 1.2)
	smoke.Speed = NumberRange.new(1.5, 3)
	smoke.Acceleration = Vector3.new(0, 3, 0)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	smoke.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	smoke.Rate = G.BurnRate * 0.3
	smoke.Parent = holder
	task.delay(seconds, function()
		e.Enabled = false
		smoke.Enabled = false
		task.wait(1.3)
		holder:Destroy()
	end)
end

local function blast(at: Vector3, radius: number)
	if not Kit.near(at) then
		return
	end
	local scope = Kit.scope()
	local shell = Kit.shell(scope)
	local ring = Kit.ring(scope)
	local light = Kit.light(scope)
	pop(scope, at, CYAN, 2.5)
	Kit.throw(at, {
		n = 8,
		seed = rng:NextInteger(1, 1e6),
		speed = 8,
		size = 0.25,
		life = 0.6,
		color = CYAN,
		material = Enum.Material.Neon,
	})
	Kit.run(scope, G.BlastSeconds + 0.4, function(age: number)
		local k = clamp(age / G.BlastSeconds)
		shell:set(at, lerp(1, radius * 0.7, eo(k)), CYAN, 1.1 * (1 - k), 0.4 * (1 - k))
		ring:set(groundAt(at) + Vector3.yAxis * 0.12, lerp(1, radius, eo(k)), ICE, 1.5 * (1 - k), 0.1)
		light:set(at, CYAN, 1.5 * math.exp(-age * 6))
		return nil
	end)
end

-- The barrier (a shield item's points, attribute Barrier on the player): a hex shell flashes when it
-- soaks a hit, breaks into shards at 0, and grows back in when it refills.
local barriers: { [Player]: number } = {}

local function barrierShell(character: Model, kind: string)
	local root = rootOf(character)
	if not root or not Kit.near(root.Position) then
		return
	end
	local scope = Kit.scope()
	local shell = Kit.shell(scope)
	local ring = Kit.ring(scope)
	local seconds = if kind == "Refill" then 0.45 else if kind == "Break" then 0.35 else 0.18
	if kind == "Break" then
		Kit.throw(root.Position, {
			n = 10,
			seed = rng:NextInteger(1, 1e6),
			speed = 9,
			size = 0.25,
			life = 0.6,
			color = CYAN,
			material = Enum.Material.Neon,
		})
		pop(scope, root.Position, CYAN, 2)
	end
	Kit.run(scope, seconds + 0.05, function(age: number)
		local k = clamp(age / seconds)
		local at = root.Position
		if kind == "Refill" then
			shell:set(at, G.BarrierRadius * eo(k), CYAN, 1.0 * (1 - sm(0.6, 1, k)), 0.2, 1.15)
			ring:set(at - Vector3.yAxis * 2.6 + Vector3.yAxis * 5 * k, G.BarrierRadius * 0.9, ICE, 1.2 * (1 - k), 0.1)
		elseif kind == "Break" then
			shell:set(at, G.BarrierRadius * lerp(1, 1.5, eo(k)), CYAN, 1.2 * (1 - k), 0, 1.15)
			ring:set(at, G.BarrierRadius * lerp(1, 2, eo(k)), ICE, 1.4 * (1 - k), 0.1, C.cameraFacing(at))
		else
			shell:set(at, G.BarrierRadius, CYAN, 0.9 * (1 - k), 0, 1.15)
		end
		return nil
	end)
end

local function watchBarrier(player: Player)
	barriers[player] = tonumber(player:GetAttribute("Barrier")) or 0
	player:GetAttributeChangedSignal("Barrier"):Connect(function()
		local now = tonumber(player:GetAttribute("Barrier")) or 0
		local before = barriers[player] or 0
		barriers[player] = now
		local character = player.Character
		if not character then
			return
		end
		if now < before then
			barrierShell(character, if now <= 0 then "Break" else "Hit")
		elseif now > before and before <= 0 then
			barrierShell(character, "Refill")
		end
	end)
end

-- ===================================================================== weapon skills

local Frost = WeaponSkillConfig.Skills.FrostLance
local ChainBolt = WeaponSkillConfig.Skills.ChainBolt

local function frostLance(attacker: Model, aim: Vector3?)
	local root = rootOf(attacker)
	if not root or not Kit.near(root.Position) then
		return
	end
	local look = if aim then Vector3.new(aim.X - root.Position.X, 0, aim.Z - root.Position.Z) else Vector3.zero
	if look.Magnitude < 0.2 then
		look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	if look.Magnitude < 0.01 then
		return
	end
	local dir = look.Unit
	local start = root.Position
	local floor = groundAt(start)
	local range = Frost.Action.Range
	local scope = Kit.scope()
	local spikes, spots = {}, {}
	local side = dir:Cross(Vector3.yAxis)
	for i = 1, W.LanceSpikes do
		spikes[i] = Kit.spike(scope, ICE)
		local t = i / W.LanceSpikes
		spots[i] = {
			t = t,
			base = Vector3.new(start.X, floor.Y, start.Z) + dir * (range * t) + side * rng:NextNumber(-0.8, 0.8),
			len = 2 + 2.2 * math.sin(math.pi * math.min(1, t * 1.3)),
			lean = (dir * 0.35 + Vector3.yAxis).Unit,
		}
	end
	local ribbon = Kit.ribbon(scope, 0.25, WHITE, CYAN, 1.4)
	local lane = Kit.line(scope)
	local light = Kit.light(scope)
	local hold = W.LanceSeconds + W.LanceHold
	Kit.run(scope, hold + 0.35, function(age: number)
		local head = clamp(age / W.LanceSeconds)
		local p = Vector3.new(start.X, floor.Y + 0.4, start.Z) + dir * (range * eo(head))
		ribbon:set(p + Vector3.yAxis * 0.3, p - Vector3.yAxis * 0.3)
		lane:set(
			Vector3.new(start.X, floor.Y + 0.2, start.Z),
			p,
			0.6,
			CYAN,
			1.2 * (1 - sm(hold - 0.2, hold + 0.2, age))
		)
		local melt = 1 - sm(hold, hold + 0.3, age)
		for i, spike in spikes do
			local s = spots[i]
			local born = s.t * W.LanceSeconds
			local grow = eo(clamp((age - born) / 0.1)) * melt
			spike:set(s.base, s.lean, s.len * grow, 1.6)
		end
		light:set(p, CYAN, 1.1 * melt)
		return nil
	end)
end

local function stormCharge(attacker: Model, seconds: number)
	local weapon = attacker:FindFirstChild("KitWeapon")
	local root = rootOf(attacker)
	if not root or not Kit.near(root.Position) then
		return
	end
	local scope = Kit.scope()
	local arcs = {}
	for i = 1, 3 do
		arcs[i] = lightning(scope, 3, VIOLET, 0.25)
	end
	local light = Kit.light(scope)
	Kit.run(scope, seconds + 0.1, function()
		local centre = root.Position + Vector3.yAxis
		if weapon then
			local part = weapon:FindFirstChildWhichIsA("BasePart", true)
			if part then
				centre = part.Position
			end
		end
		for _, bolt in arcs do
			local a = centre + Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
			local b = centre + Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
			bolt(a, b, if rng:NextNumber() < 0.7 then 1.3 else 0)
		end
		light:set(centre, VIOLET, 0.8)
		return nil
	end)
end

local function shatter(at: Vector3, radius: number)
	if not Kit.near(at) then
		return
	end
	local scope = Kit.scope()
	pop(scope, at, CYAN, 3)
	Kit.throw(at, {
		n = W.ShatterShards,
		seed = rng:NextInteger(1, 1e6),
		speed = radius * 1.2,
		size = 0.4,
		life = 0.65,
		color = ICE,
		material = Enum.Material.Ice,
	})
	sparks(scope, at, CYAN, 14, 12)
	local ring = Kit.ring(scope)
	local frost = Kit.ground(scope, "Frost")
	local base = groundAt(at)
	local light = Kit.light(scope)
	Kit.run(scope, 1.2, function(age: number)
		local k = clamp(age / 0.4)
		ring:set(base + Vector3.yAxis * 0.12, lerp(1, radius, eo(k)), ICE, 1.5 * (1 - k), 0.1)
		if frost then
			frost:set(base, radius * 0.7 * eo(clamp(age / 0.2)), CYAN, 1.2 * (1 - sm(0.6, 1.2, age)))
		end
		light:set(at, CYAN, 1.6 * math.exp(-age * 6))
		return nil
	end)
end

local function overload(at: Vector3, radius: number)
	if not Kit.near(at) then
		return
	end
	local scope = Kit.scope()
	local bolts, tips = {}, {}
	for i = 1, W.OverloadBolts do
		bolts[i] = lightning(scope, 4, VIOLET, 0.4)
		local a = rng:NextNumber() * TAU
		tips[i] = at + Vector3.new(math.cos(a) * radius, rng:NextNumber(-0.9, 2), math.sin(a) * radius)
	end
	pop(scope, at, PURPLE, 2.6)
	local shell = Kit.shell(scope)
	local ring = Kit.ring(scope)
	local light = Kit.light(scope)
	Kit.run(scope, 0.5, function(age: number)
		local alpha = 1.6 * (1 - sm(0.15, 0.35, age))
		for i, bolt in bolts do
			bolt(at, tips[i], alpha)
		end
		local k = clamp(age / 0.3)
		shell:set(at, lerp(0.8, radius * 0.5, eo(k)), PURPLE, 1 * (1 - k), 0.3 * (1 - k))
		ring:set(at, lerp(0.8, radius, eo(k)), BLUE, 1.4 * (1 - k), 0.1)
		light:set(at, VIOLET, 1.6 * math.exp(-age * 7))
		return nil
	end)
end

-- Chill / Static pips: a row of glowing gems (ice) or stars (storm) over the monster, above the
-- scorch flames; full = they pulse white with a ring.
type PipRow = { scope: Kit.Scope, icons: { Kit.Sprite }, ring: Kit.Ring, born: { number }, fullAt: number? }
type PipStyle = { attribute: string, max: number, icon: number, col: Color3, row: number }
local PIP_STYLES: { PipStyle } = {
	{ attribute = WeaponSkillConfig.ChillAttribute, max = Frost.MaxStacks, icon = 5, col = CYAN, row = 1 },
	{ attribute = WeaponSkillConfig.StaticAttribute, max = ChainBolt.MaxStacks, icon = 7, col = VIOLET, row = 2 },
}
local pipRows: { [Model]: { [string]: PipRow } } = {}

local function drawPipRows(model: Model, now: number)
	local rows = pipRows[model]
	local top = if model.Parent then topOf(model) else nil
	for _, style in PIP_STYLES do
		local value = model:GetAttribute(style.attribute)
		local n = if type(value) == "number" and model.Parent then math.clamp(math.floor(value), 0, style.max) else 0
		local row = if rows then rows[style.attribute] else nil
		if n <= 0 or not top or not Kit.near(top) then
			if row then
				Kit.clear(row.scope)(rows :: any)[style.attribute] = nil
			end
			continue
		end
		if not row then
			local scope = Kit.scope()
			local icons = {}
			for i = 1, style.max do
				local s = Kit.sprite(scope, "Icons", 512)
				if not s then
					break
				end
				icons[i] = s
			end
			row = { scope = scope, icons = icons, ring = Kit.ring(scope), born = {}, fullAt = nil }
			rows = rows or {}
			(rows :: any)[style.attribute] = row
			pipRows[model] = rows :: any
		end
		local r = row :: PipRow
		local full = n >= style.max
		if full and not r.fullAt then
			r.fullAt = now
		elseif not full then
			r.fullAt = nil
		end
		local hot = if r.fullAt then 0.5 + 0.5 * math.sin((now - r.fullAt) * 12) else 0
		local camera = workspace.CurrentCamera
		local right = if camera then camera.CFrame.RightVector else Vector3.xAxis
		local centre = (top :: Vector3) + Vector3.yAxis * (Cfg.Scorch.Height + W.PipRowUp * style.row)
		for i, icon in r.icons do
			if i <= n then
				r.born[i] = r.born[i] or now
			else
				r.born[i] = nil
			end
			local born = r.born[i]
			local grow = if born then eo(clamp((now - born) / 0.2)) else 0
			local at = centre + right * ((i - (style.max + 1) / 2) * W.PipSpacing)
			icon:set(at, W.PipSize * grow * (1 + 0.3 * hot) * 2, style.col:Lerp(WHITE, hot), 1, style.icon)
		end
		r.ring:set(
			centre,
			(style.max * W.PipSpacing) * 0.7,
			style.col,
			if r.fullAt then 0.9 * hot else 0,
			0.1,
			C.cameraFacing(centre)
		)
	end
	if rows and next(rows) == nil then
		pipRows[model] = nil
	end
end

-- A frozen monster (attribute SkillFrozenUntil): a block of ice round its body, frost on the ground,
-- a few spikes; it cracks apart when it melts.
type IceBlock = { scope: Kit.Scope, block: Part, frost: Kit.GroundDecal?, born: number }
local iceBlocks: { [Model]: IceBlock } = {}

local function setFrozen(model: Model)
	local untilTime = model:GetAttribute(WeaponSkillConfig.FrozenAttribute)
	local block = iceBlocks[model]
	if type(untilTime) ~= "number" or not model.Parent then
		if block then
			iceBlocks[model] = nil
			local at = block.block.Position
			Kit.clear(block.scope)
			if Kit.near(at) then
				Kit.throw(at, {
					n = 8,
					seed = rng:NextInteger(1, 1e6),
					speed = 6,
					size = 0.35,
					life = 0.5,
					color = ICE,
					material = Enum.Material.Ice,
				})
			end
		end
		return
	end
	if block then
		return
	end
	local root = rootOf(model)
	if not root or not Kit.near(root.Position) then
		return
	end
	local ok, _, size = pcall(function()
		return model:GetBoundingBox()
	end)
	if not ok then
		return
	end
	local scope = Kit.scope()
	local part = Instance.new("Part")
	part.Name = "NirIce"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Ice
	part.Color = ICE
	part.Transparency = 1
	local width = math.max(root.Size.X, root.Size.Z) * 1.5
	part.Size = Vector3.new(width, size.Y * 1.05, width)
	part.Parent = Kit.folder()
	scope:add(part)
	local made: IceBlock = { scope = scope, block = part, frost = Kit.ground(scope, "Frost"), born = os.clock() }
	iceBlocks[model] = made
end

local function drawIce(now: number)
	for model, block in iceBlocks do
		local root = rootOf(model)
		if not root or not model.Parent then
			setFrozen(model)
			continue
		end
		local k = eo(clamp((now - block.born) / 0.15))
		local base = groundAt(root.Position)
		block.block.CFrame = CFrame.new(base + Vector3.yAxis * (block.block.Size.Y / 2))
		block.block.Transparency = lerp(1, 0.45, k)
		if block.frost then
			block.frost:set(base, 3 * k, CYAN, 1)
		end
		Kit.glow(model, CYAN, 0.6)
	end
end

-- ===================================================================== class skills (Archer, Mage, Assassin)

local function skillDef(id: string): any
	for _, def in ClassSkillConfig.Skills :: any do
		if def.Id == id then
			return def
		end
	end
	return nil
end

local function flatAim(model: Model, aim: Vector3?): Vector3
	local root = rootOf(model)
	local look = if aim and root then Vector3.new(aim.X - root.Position.X, 0, aim.Z - root.Position.Z) else Vector3.zero
	if look.Magnitude < 0.2 and root then
		look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	return if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis
end

-- A fan of streaks (Fan Volley: white-cyan; Venom Fan: violet over black).
local function fan(
	model: Model,
	aim: Vector3?,
	count: number,
	degrees: number,
	range: number,
	core: Color3,
	edge: Color3
)
	local root = rootOf(model)
	if not root or not Kit.near(root.Position) then
		return
	end
	local forward = flatAim(model, aim)
	local from = root.Position + Vector3.yAxis * 0.6
	local scope = Kit.scope()
	local ribbons, dirs = {}, {}
	for i = 1, count do
		local a = math.rad(degrees) * ((i - 1) / math.max(count - 1, 1) - 0.5)
		dirs[i] = CFrame.fromAxisAngle(Vector3.yAxis, a):VectorToWorldSpace(forward)
		ribbons[i] = Kit.ribbon(scope, 0.16, core, edge, 1.4)
	end
	local release = Kit.ring(scope)
	Kit.run(scope, CL.FanSeconds + 0.25, function(age: number)
		local k = clamp(age / CL.FanSeconds)
		for i, ribbon in ribbons do
			local p = from + dirs[i] * (range * eo(k))
			if k < 1 then
				ribbon:set(p + Vector3.yAxis * 0.18, p - Vector3.yAxis * 0.18)
			end
		end
		local kr = clamp(age / 0.15)
		release:set(from + forward, lerp(0.3, 1.6, kr), core, 1.3 * (1 - kr), 0.12, forward)
		return nil
	end)
end

local function markShot(model: Model, aim: Vector3?, range: number)
	local root = rootOf(model)
	if not root or not Kit.near(root.Position) then
		return
	end
	local dir = flatAim(model, aim)
	local from = root.Position + Vector3.yAxis * 0.8
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model, Kit.folder() }
	local hit = workspace:Raycast(from, dir * range, params)
	local to = if hit then hit.Position else from + dir * range
	local scope = Kit.scope()
	local line = Kit.line(scope)
	local ring = Kit.ring(scope)
	local icon = Kit.sprite(scope, "Icons", 512, true)
	Kit.run(scope, CL.MarkSeconds + 0.3, function(age: number)
		local k = clamp(age / 0.08)
		local fade = 1 - sm(CL.MarkSeconds * 0.5, CL.MarkSeconds, age)
		line:set(from, from:Lerp(to, k), 0.35, RED, 1.5 * fade)
		local kr = clamp(age / 0.3)
		ring:set(to, lerp(0.4, 2, eo(kr)), RED, 1.4 * (1 - kr), 0.12, C.cameraFacing(to))
		if icon then
			icon:set(to, 2.4 * eo(clamp(age / 0.12)) * (1 - sm(0.2, CL.MarkSeconds + 0.3, age)), RED, 1, 1)
		end
		return nil
	end)
end

local function missiles(model: Model, aim: Vector3?, def: any)
	local root = rootOf(model)
	if not root or not Kit.near(root.Position) then
		return
	end
	local forward = flatAim(model, aim)
	local from = C.chestOf(model) + Vector3.yAxis
	local range = def.Action.Range
	-- the 3 nearest monsters in the lane, or straight ahead
	local ends: { Model } = {}
	local found = {}
	for _, tagged in CollectionService:GetTagged(CombatConfig.Tag) do
		if tagged:IsA("Model") and not Players:GetPlayerFromCharacter(tagged) and tagged ~= model then
			local r = rootOf(tagged)
			if r then
				local off = r.Position - root.Position
				local along = off:Dot(forward)
				local sideDist = (off - forward * along).Magnitude
				if along > 0 and along <= range and sideDist <= 3 then
					table.insert(found, { model = tagged, d = along })
				end
			end
		end
	end
	table.sort(found, function(a, b)
		return a.d < b.d
	end)
	for i = 1, math.min(3, #found) do
		ends[i] = found[i].model
	end
	local pl = PAL.Mage
	for i = 1, 3 do
		task.delay((i - 1) * 0.06, function()
			local target = ends[i] or ends[1]
			local scope = Kit.scope()
			local orb = Kit.shell(scope)
			local ribbon = Kit.ribbon(scope, 0.2, pl.Hot, pl.Main, 1.3)
			local curve = (i - 2) * 2.2
			local side = forward:Cross(Vector3.yAxis)
			local done = false
			Kit.run(scope, CL.MissileSeconds + 0.05, function(age: number)
				local to = if target and target.Parent then C.chestOf(target) else from + forward * range
				local k = clamp(age / CL.MissileSeconds)
				local p = from:Lerp(to, eo(k))
					+ side * (math.sin(k * math.pi) * curve)
					+ Vector3.yAxis * (math.sin(k * math.pi) * 1.2)
				if k < 1 then
					orb:set(p, 0.32, pl.Main, 1.2, 0.7)
					ribbon:set(p + Vector3.yAxis * 0.2, p - Vector3.yAxis * 0.2)
				elseif not done then
					done = true
					orb:set(p, 0, pl.Main, 0)
					C.hitB(to, pl, 81 + i, 0.6, mine(model))
				end
				return nil
			end)
		end)
	end
end

local function step(model: Model, seconds: number)
	local root = rootOf(model)
	if not root or not Kit.near(root.Position) then
		return
	end
	local function puff(at: Vector3)
		local scope = Kit.scope()
		pop(scope, at, PURPLE, CL.StepPuff)
		Kit.burst(scope, at, {
			tex = "Smoke",
			n = 6,
			speed = 3,
			drag = 3,
			life = 0.7,
			s0 = 1.2,
			s1 = 2.6,
			col = Color3.fromHex("1a0a2a"),
			a = 0.8,
			additive = false,
		})
		local ring = Kit.ring(scope)
		local base = groundAt(at) + Vector3.yAxis * 0.1
		Kit.run(scope, 0.8, function(age: number)
			local k = clamp(age / 0.3)
			ring:set(base, lerp(0.3, 2.4, eo(k)), PURPLE, 1.4 * (1 - k), 0.12)
			return nil
		end)
	end
	puff(root.Position)
	task.delay(seconds, function()
		local r = rootOf(model)
		if r then
			puff(r.Position)
		end
	end)
end

local function reaper(model: Model, target: Model?)
	local at = if target and target.Parent then C.chestOf(target) else nil
	if not at then
		local root = rootOf(model)
		at = if root then root.Position + root.CFrame.LookVector * 3 else nil
	end
	if not at or not Kit.near(at) then
		return
	end
	local p = at :: Vector3
	local scope = Kit.scope()
	local a1, a2 = Kit.arc(scope), Kit.arc(scope)
	local face = C.cameraFacing(p)
	local flat = Vector3.new(face.X, 0, face.Z)
	local toCam = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
	local side = toCam:Cross(Vector3.yAxis)
	-- two crossing crescents in the plane facing you (an X), black-red
	local function frame(tilt: number): CFrame
		local axisX = (side * math.cos(tilt) + Vector3.yAxis * math.sin(tilt)).Unit
		return CFrame.fromMatrix(p - axisX * 0, axisX, toCam) * CFrame.Angles(0, -math.pi * 0.45, 0)
	end
	local f1, f2 = frame(math.rad(45)), frame(math.rad(-45))
	Kit.run(scope, 0.5, function(age: number)
		local k1 = clamp(age / 0.12)
		local k2 = clamp((age - 0.1) / 0.12)
		local fade = 1 - sm(0.25, 0.5, age)
		a1:set(f1 * CFrame.new(0, 0, 0), 2.2, math.pi * 0.9, k1, 0.8, DEEP, RED, 1.6 * fade)
		a2:set(f2, 2.2, math.pi * 0.9, k2, 0.8, DEEP, RED, 1.6 * fade)
		return nil
	end)
	task.delay(0.1, function()
		C.hitA(p, PAL.Assassin, 91, 1, mine(model))
	end)
end

-- Arrow Storm: arrows of light fall in pulses over the area.
local function arrowStorm(at: Vector3, radius: number, delay: number, def: any)
	if not Kit.near(at) then
		return
	end
	local area = def.Action.AreaPulses
	local base = groundAt(at)
	local pl = PAL.Archer
	local ringScope = Kit.scope()
	local edge = Kit.ring(ringScope)
	local total = delay + area.Interval * area.Pulses + 0.4
	Kit.run(ringScope, total, function(age: number)
		edge:set(base + Vector3.yAxis * 0.1, radius, pl.Main, 0.8 * (1 - sm(total - 0.4, total, age)), 0.06)
		return nil
	end)
	for pulse = 0, area.Pulses - 1 do
		task.delay(math.max(0, delay + pulse * area.Interval - 0.18), function()
			for _ = 1, CL.StormStreaks do
				local angle = rng:NextNumber() * TAU
				local spot = base
					+ Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius * math.sqrt(rng:NextNumber())
				local scope = Kit.scope()
				local ribbon = Kit.ribbon(scope, 0.12, pl.Core, pl.Main, 1.4)
				local landed = false
				Kit.run(scope, 0.4, function(age: number)
					local k = clamp(age / 0.18)
					local p = spot + Vector3.new(-2, 14, 0):Lerp(Vector3.zero, k)
					if k < 1 then
						ribbon:set(p + Vector3.new(0.12, 0, 0), p - Vector3.new(0.12, 0, 0))
					elseif not landed then
						landed = true
						pop(scope, spot + Vector3.yAxis * 0.4, pl.Main, 0.9)
					end
					return nil
				end)
			end
		end)
	end
end

-- Gravity Well: a black core with a violet shell, three trails spiralling in, wisps pulled inward.
local function gravityWell(at: Vector3, radius: number, delay: number, def: any)
	if not Kit.near(at) then
		return
	end
	local area = def.Action.AreaPulses
	local seconds = delay + area.Interval * area.Pulses + 0.2
	local base = groundAt(at) + Vector3.yAxis
	local scope = Kit.scope()
	local core = Kit.shell(scope, true)
	local shell = Kit.shell(scope)
	local edge = Kit.ring(scope)
	local trails = {}
	for i = 1, 3 do
		trails[i] = Kit.ribbon(scope, 0.35, VIOLET, PURPLE, 1.2)
	end
	local light = Kit.light(scope)
	Kit.burst(scope, base, {
		tex = "Wisp",
		n = 24,
		speed = 0,
		inward = radius * 0.9,
		life = 0.6,
		s0 = 1.2,
		s1 = 0.4,
		col = VIOLET,
		col2 = PURPLE,
		a = 0.7,
		delay = seconds - 0.3,
	})
	local r = math.min(radius, ClassSkillConfig.Fx.MaxGroundStuds) * 0.85
	Kit.run(scope, seconds + 0.3, function(age: number)
		local on = eo(clamp(age / 0.25)) * (1 - sm(seconds, seconds + 0.3, age))
		core:set(base, 0.9 * on, BLACK, 0.85 * on, 1 * on)
		shell:set(base, (1.6 + 0.15 * math.sin(age * 9)) * on, PURPLE, 0.9 * on, 0.1)
		edge:set(base - Vector3.yAxis * 0.9, r * on, PURPLE, 0.9 * on, 0.06)
		for i, trail in trails do
			local ph = (age * 0.9 + (i - 1) / 3) % 1
			local an = ph * TAU * 2 + i * 2
			local rr = r * (1 - ph)
			local q = base + Vector3.new(math.cos(an) * rr, -0.6 + ph * 0.6, math.sin(an) * rr)
			trail:set(q + Vector3.yAxis * 0.2, q - Vector3.yAxis * 0.2)
		end
		light:set(base, PURPLE, 1 * on)
		return nil
	end)
	task.delay(seconds, function()
		local s = Kit.scope()
		pop(s, base, PURPLE, 2.4)
		sparks(s, base, VIOLET, 16, 11)
		Kit.run(s, 1, function()
			return nil
		end)
	end)
end

-- Meteor: a red warning ring; a black rock with a red-hot core falls with a trail; the impact.
local function meteor(at: Vector3, radius: number, delay: number)
	if not Kit.near(at) then
		return
	end
	local base = groundAt(at)
	local pl = PAL.Blood
	local fall = math.max(delay - 0.05, 0.15)
	local scope = Kit.scope()
	local warn = Kit.ring(scope)
	local rock = Kit.shell(scope, true)
	local glow = Kit.shell(scope)
	local ribbon = Kit.ribbon(scope, 0.3, WHITE, RED, 1.5)
	local start = base + Vector3.new(-6, CL.MeteorHeight, 4)
	local landed = false
	local shown = math.min(radius, ClassSkillConfig.Fx.MaxGroundStuds)
	Kit.run(scope, fall + 0.1, function(age: number)
		local k = clamp(age / fall)
		warn:set(base + Vector3.yAxis * 0.1, shown * eo(k), RED, 0.6 + 0.6 * k, 0.06)
		local fk = clamp((age - fall * 0.4) / (fall * 0.6))
		local p = start:Lerp(base + Vector3.yAxis, fk * fk)
		if fk > 0 and fk < 1 then
			rock:set(p, 1.1, BLACK, 0.95, 1)
			glow:set(p, 1.5, RED, 1.1, 0.6)
			ribbon:set(p + Vector3.yAxis * 0.6, p - Vector3.yAxis * 0.6)
		else
			rock:set(p, 0, BLACK, 0)
			glow:set(p, 0, RED, 0)
		end
		if age >= fall and not landed then
			landed = true
		end
		return nil
	end)
	task.delay(fall, function()
		local s = Kit.scope()
		pop(s, base + Vector3.yAxis, RED, shown * 0.6)
		sparks(s, base + Vector3.yAxis, RED, 24, 16)
		Kit.throw(base, {
			n = 10,
			seed = rng:NextInteger(1, 1e6),
			speed = 5,
			up = 10,
			size = 0.5,
			life = 1.4,
			color = Color3.fromHex("1a0a0e"),
			material = Enum.Material.Basalt,
		})
		local cracks = {}
		local dirs = {}
		for i = 1, 8 do
			cracks[i] = Kit.line(s)
			local a = (i / 8) * TAU + rng:NextNumber(-0.3, 0.3)
			dirs[i] = Vector3.new(math.cos(a), 0, math.sin(a))
		end
		local ring = Kit.ring(s)
		local light = Kit.light(s)
		local me = localPlayer.Character
		local myRoot = if me then rootOf(me) else nil
		if myRoot and (myRoot.Position - base).Magnitude < 25 then
			C.shake(1.2)
		end
		Kit.run(s, 1.3, function(age: number)
			local k = clamp(age / 0.3)
			for i, line in cracks do
				local p0 = base + Vector3.yAxis * 0.15
				line:set(
					p0,
					p0 + dirs[i] * shown * eo(k),
					0.45,
					i % 2 == 0 and RED or DEEP,
					1.4 * (1 - sm(0.5, 1.2, age))
				)
			end
			ring:set(base + Vector3.yAxis * 0.12, lerp(1, shown, eo(k)), pl.Main, 1.5 * (1 - k), 0.1)
			light:set(base + Vector3.yAxis * 2, RED, 2 * math.exp(-age * 4))
			return nil
		end)
	end)
end

local CAST: { [string]: (model: Model, aim: Vector3?, target: Model?, def: any) -> () } = {
	ClassArcherFan = function(model, aim, _target, def)
		task.delay(def.Action.Windup, fan, model, aim, 5, 70, def.Action.Range, WHITE, CYAN)
	end,
	ClassArcherMark = function(model, aim, _target, def)
		task.delay(def.Action.Windup, markShot, model, aim, def.Action.Range)
	end,
	ClassMageMissiles = function(model, aim, _target, def)
		task.delay(def.Action.Windup, missiles, model, aim, def)
	end,
	ClassAssassinStep = function(model, _aim, _target, def)
		step(model, def.Action.Windup + 0.05)
	end,
	ClassAssassinVenom = function(model, aim, _target, def)
		task.delay(def.Action.Windup, fan, model, aim, 5, 100, def.Action.Range, VIOLET, BLACK)
	end,
	ClassAssassinReaper = function(model, _aim, target, def)
		task.delay(def.Action.Windup, reaper, model, target)
	end,
}

local AREA: { [string]: (at: Vector3, radius: number, delay: number, def: any) -> () } = {
	ClassArcherStorm = arrowStorm,
	ClassMageWell = gravityWell,
	ClassMageMeteor = function(at, radius, delay, _def)
		meteor(at, radius, delay)
	end,
}

local function dart(from: Vector3, to: Vector3, color: Color3)
	if not Kit.near(from) then
		return
	end
	local scope = Kit.scope()
	local ribbon = Kit.ribbon(scope, 0.15, WHITE, color, 1.4)
	local orb = Kit.sprite(scope, "Glow")
	Kit.run(scope, 0.4, function(age: number)
		local k = clamp(age / 0.2)
		local p = from:Lerp(to, eo(k)) + Vector3.yAxis * math.sin(k * math.pi)
		if k < 1 then
			ribbon:set(p + Vector3.yAxis * 0.15, p - Vector3.yAxis * 0.15)
			if orb then
				orb:set(p, 1.2, color, 1)
			end
		elseif orb then
			orb:set(p, 0, color, 0)
		end
		return nil
	end)
	task.delay(0.2, function()
		local s = Kit.scope()
		pop(s, to, color, 1)
		Kit.run(s, 0.5, function()
			return nil
		end)
	end)
end

local function ringPop(at: Vector3, color: Color3, size: number, icon: number?)
	if not Kit.near(at) then
		return
	end
	local scope = Kit.scope()
	local ring = Kit.ring(scope)
	local sprite = if icon then Kit.sprite(scope, "Icons", 512, true) else nil
	sparks(scope, at, color, 10, 7)
	Kit.run(scope, 0.6, function(age: number)
		local k = clamp(age / 0.35)
		ring:set(at, lerp(0.4, size, eo(k)), color, 1.4 * (1 - k), 0.12, C.cameraFacing(at))
		if sprite and icon then
			sprite:set(at + Vector3.yAxis * 1.5, 2 * eo(clamp(age / 0.12)) * (1 - sm(0.3, 0.6, age)), color, 1, icon)
		end
		return nil
	end)
end

-- ===================================================================== danger discs and lanes

-- QA finds these by name in workspace.NirFX: the dark floor part is "NirDangerDisc" / "NirDangerLane"
-- (attributes Radius or Width + Length, and Seconds), its fill "<name>Fill". Their ring / edge beams
-- sit on attachments in Terrain named "<name>Edge".
local function nameDanger(scope: Kit.Scope, name: string, attributes: { [string]: number })
	for _, item in scope.items do
		if item:IsA("Attachment") then
			item.Name = name .. "Edge"
		end
	end
	local floors = 0
	for _, item in scope.items do
		if item:IsA("BasePart") then
			floors += 1
			item.Name = if floors == 1 then name else name .. "Fill"
			if floors == 1 then
				for key, value in attributes do
					item:SetAttribute(key, value)
				end
			end
		end
	end
end

-- A danger circle on the ground (monster leaps, slams, area powers, elite tells): a dark core and a
-- soft fill in the colour (ground decals), a bright edge ring, an inner ring that grows to the edge
-- exactly when it hits, and a flash of the edge at the end. `pulse` = seconds per blink (phones).
-- `at` is already on the ground. Readability first: it stays clear at any size.
function NirMore.dangerDisc(at: Vector3, radius: number, color: Color3, seconds: number, pulse: number?)
	if not Kit.near(at) or radius <= 0 or seconds <= 0 then
		return
	end
	local scope = Kit.scope()
	local dark = Kit.ground(scope, "Glow")
	local fill = Kit.ground(scope, "Glow")
	local edge = Kit.ring(scope)
	local grow = Kit.ring(scope)
	nameDanger(scope, "NirDangerDisc", { Radius = radius, Seconds = seconds })
	local base = at + Vector3.yAxis * 0.08
	Kit.run(scope, seconds + 0.25, function(age: number)
		local k = clamp(age / seconds)
		local blink = if pulse and pulse > 0 then 0.5 + 0.5 * math.cos(age / pulse * math.pi) else 1
		local out = 1 - sm(seconds, seconds + 0.25, age)
		if dark then
			dark:set(at, radius * 1.05, BLACK, 0.55 * out)
		end
		if fill then
			fill:set(at + Vector3.yAxis * 0.02, radius * 1.1, color, (0.25 + 0.3 * k) * (0.6 + 0.4 * blink) * out)
		end
		local hitFlash = if age >= seconds then 1 else 0
		edge:set(
			base,
			radius,
			color:Lerp(WHITE, 0.25 * hitFlash),
			(0.8 + 0.5 * k) * (0.55 + 0.45 * blink) * out + hitFlash * out,
			0.035
		)
		grow:set(base + Vector3.yAxis * 0.02, math.max(0.05, radius * k), color, (0.5 + 0.6 * k) * out, 0.05)
		return nil
	end)
end

-- A danger lane (charges, a monster's melee box): `cframe` = the lane's centre, facing along it. A dark
-- floor and a soft fill (ground decals stretched to the lane), two bright edges, and a bright line
-- sweeping from the near end to the far end in `seconds`.
function NirMore.dangerLane(
	cframe: CFrame,
	width: number,
	length: number,
	color: Color3,
	seconds: number,
	pulse: number?
)
	local at = cframe.Position
	if not Kit.near(at) or width <= 0 or length <= 0 or seconds <= 0 then
		return
	end
	local scope = Kit.scope()
	local dark = Kit.ground(scope, "Glow")
	local fill = Kit.ground(scope, "Glow")
	local left, right, sweep = Kit.line(scope), Kit.line(scope), Kit.line(scope)
	nameDanger(scope, "NirDangerLane", { Width = width, Length = length, Seconds = seconds })
	local look = Vector3.new(cframe.LookVector.X, 0, cframe.LookVector.Z)
	local fwd = if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis
	local side = fwd:Cross(Vector3.yAxis)
	local flat = CFrame.lookAt(at, at + fwd)
	local near = at - fwd * length / 2 + Vector3.yAxis * 0.1
	local far = at + fwd * length / 2 + Vector3.yAxis * 0.1
	local function place(g: Kit.GroundDecal?, scale: number, col: Color3, alpha: number)
		if g then
			g:set(at, 1, col, alpha)
			g.part.CFrame = flat + Vector3.yAxis * 0.06
			g.part.Size = Vector3.new(width * scale, 0.05, length * (0.15 + 0.85 * scale) + width * 0.3)
		end
	end
	local thin = math.min(0.35, width * 0.2)
	Kit.run(scope, seconds + 0.2, function(age: number)
		local k = clamp(age / seconds)
		local blink = if pulse and pulse > 0 then 0.5 + 0.5 * math.cos(age / pulse * math.pi) else 1
		local out = 1 - sm(seconds, seconds + 0.2, age)
		place(dark, 1.15, BLACK, 0.55 * out)
		place(fill, 1.25, color, (0.25 + 0.3 * k) * (0.6 + 0.4 * blink) * out)
		local edgeAlpha = (0.8 + 0.5 * k) * (0.55 + 0.45 * blink) * out
		left:set(near + side * width / 2, far + side * width / 2, thin, color, edgeAlpha)
		right:set(near - side * width / 2, far - side * width / 2, thin, color, edgeAlpha)
		if width >= 1.5 then
			local p = near:Lerp(far, k)
			sweep:set(
				p + side * width / 2,
				p - side * width / 2,
				thin * 1.4,
				color:Lerp(WHITE, 0.3),
				(0.6 + 0.6 * k) * out
			)
		end
		return nil
	end)
end

-- ===================================================================== events

function NirMore.onEvent(kind: string, payload: { [string]: any })
	if kind == "AttackStarted" then
		local attacker, actionId = payload.attacker, payload.actionId
		if not isModel(attacker) or type(actionId) ~= "string" then
			return
		end
		local aim = if typeof(payload.aim) == "Vector3" then payload.aim else nil
		if actionId == Frost.ActionId then
			task.delay(math.max(0, Frost.Action.Windup - 0.1), function()
				if attacker.Parent then
					frostLance(attacker, aim)
				end
			end)
		elseif actionId == ChainBolt.ActionId then
			stormCharge(attacker, ChainBolt.Action.Windup)
		else
			local handler = CAST[actionId]
			local def = if handler then skillDef(actionId) else nil
			if handler and def then
				local target = if isModel(payload.target) then payload.target else nil
				handler(attacker, aim, target, def)
			end
		end
		return
	end
	if kind ~= "SkillFx" or type(payload.kind) ~= "string" then
		return
	end
	local k = payload.kind
	if k == "Shatter" and typeof(payload.at) == "Vector3" then
		shatter(payload.at, if type(payload.radius) == "number" then payload.radius else Frost.ShardRadius)
	elseif k == "Overload" and typeof(payload.at) == "Vector3" then
		overload(payload.at, if type(payload.radius) == "number" then payload.radius else ChainBolt.OverloadRadius)
	elseif k == "Chain" and type(payload.points) == "table" then
		local points: { Vector3 } = {}
		for _, p in payload.points do
			if typeof(p) == "Vector3" then
				table.insert(points, p)
			end
		end
		chain(points, VIOLET, 0.5, W.ChainLinkDelay)
	elseif k == "GearFreeze" and isModel(payload.target) then
		freeze(payload.target, if type(payload.seconds) == "number" then payload.seconds else 1)
	elseif k == "GearChain" and type(payload.points) == "table" then
		local points: { Vector3 } = {}
		for _, p in payload.points do
			if typeof(p) == "Vector3" then
				table.insert(points, p)
			end
		end
		chain(points, BLUE:Lerp(CYAN, 0.4), G.ChainWidth, 0.03)
	elseif k == "GearBite" and isModel(payload.target) then
		bite(payload.target)
	elseif k == "GearSplash" and typeof(payload.at) == "Vector3" then
		splash(payload.at, if type(payload.radius) == "number" then payload.radius else 6)
	elseif k == "GearDrain" and isModel(payload.from) and isModel(payload.to) then
		drain(payload.from, payload.to)
	elseif k == "GearBurn" and isModel(payload.target) then
		burn(payload.target, if type(payload.seconds) == "number" then payload.seconds else 2)
	elseif k == "GearBlast" and typeof(payload.at) == "Vector3" then
		blast(payload.at, if type(payload.radius) == "number" then payload.radius else 8)
	elseif k == "ClassArea" and type(payload.id) == "string" and typeof(payload.at) == "Vector3" then
		local handler = AREA[payload.id]
		local def = skillDef(payload.id)
		if handler and def then
			handler(
				payload.at,
				if type(payload.radius) == "number" then payload.radius else 6,
				if type(payload.delay) == "number" then payload.delay else 0,
				def
			)
		end
	elseif k == "ClassMark" and isModel(payload.target) then
		ringPop(C.chestOf(payload.target), RED, 2.4, 1)
	elseif k == "ClassMarkJump" and typeof(payload.from) == "Vector3" and isModel(payload.target) then
		dart(payload.from + Vector3.yAxis * 2, C.chestOf(payload.target) + Vector3.yAxis, RED)
	elseif k == "ClassPoisonSpread" and typeof(payload.from) == "Vector3" and type(payload.targets) == "table" then
		for _, other in payload.targets do
			if isModel(other) then
				dart(payload.from + Vector3.yAxis, C.chestOf(other), PURPLE)
			end
		end
		ringPop(payload.from + Vector3.yAxis, PURPLE, 2.4, 2)
	elseif k == "ClassAmbush" and typeof(payload.at) == "Vector3" then
		ringPop(payload.at + Vector3.yAxis, PURPLE, 2.6, nil)
	elseif k == "ClassReset" and typeof(payload.at) == "Vector3" then
		ringPop(payload.at + Vector3.yAxis * 2, CYAN, 2.4, 6)
	end
end

function NirMore.start()
	for _, player in Players:GetPlayers() do
		watchBarrier(player)
	end
	Players.PlayerAdded:Connect(watchBarrier)
	Players.PlayerRemoving:Connect(function(player: Player)
		barriers[player] = nil
	end)
	local candidates: { [Model]: boolean } = {}
	local scan = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		scan -= dt
		if scan <= 0 then
			scan = 0.2
			for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
				if instance:IsA("Model") then
					if
						instance:GetAttribute(WeaponSkillConfig.ChillAttribute) ~= nil
						or instance:GetAttribute(WeaponSkillConfig.StaticAttribute) ~= nil
					then
						candidates[instance] = true
					end
					if instance:GetAttribute(WeaponSkillConfig.FrozenAttribute) ~= nil or iceBlocks[instance] then
						setFrozen(instance)
					end
				end
			end
			for model in iceBlocks do
				setFrozen(model)
			end
		end
		for model in candidates do
			drawPipRows(model, now)
			if not model.Parent or not pipRows[model] then
				candidates[model] = nil
			end
		end
		drawIce(now)
	end)
end

return NirMore
