--!strict
-- Nir's combat-effect ideas in the new VFX style (Orel 3.12), the picks from the 3D sample page
-- ported 1:1 (numbers in NirFxConfig, toolkit pieces in NirKit). Every client, purely visual, driven
-- by what the server already sends (CombatEvent: AttackStarted, Hit, Projectile, ProjectileEnd,
-- AreaMarker, SkillFx) and replicated attributes (stacks, statuses, health). Nothing is sent.
--   N1-B  mage bolts: hex energy ball + ring, staff ring, shell + ring + shards on the hit
--   N2-C  Cold Burst: orb with circling trails -> frost star, ring, cracks of light, light pillar
--   N3-B  smoke bomb: black dome with a violet shell, ground ring, stones; the vanished ghost + pop
--   N4-C  arrows: white-cyan ribbon + path beam, ring at the bow, on-top flash + crossed beams
--   N5-B  Ember Slash: a solid crescent opening along the swing (white-hot head), dark shards
--   N6-B  Ignite: fire ball (white core), fire pillar, ground ring, stones
--   N7-A  scorch pips: 1-3 flames over a monster; full = white-hot pulse + "SLASH!"
--   N8-B  status marks: icon + two floating rings (Hunter's Mark: orbiting spikes), hex shield
--         dome, red fury glow
--   N9-B  heal: rings rising round the hero, a light column, "+N" for a big heal
--   N10-A crit: dark star, flash, sparks, star icon
--   N11-A hit flash: small flash, dark star, sparks, a faint flash of the monster

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local ClassSkillConfig = require(ReplicatedStorage.Shared.Config.ClassSkillConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Cfg = require(ReplicatedStorage.Shared.Config.NirFxConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local WeaponSkillConfig = require(ReplicatedStorage.Shared.Config.WeaponSkillConfig)
local Kit = require(script.NirKit)
local HitFeedback = require(script.Parent.HitFeedback)

local NirFX = {}

local clamp, lerp, eo, sm = Kit.clamp, Kit.lerp, Kit.eo, Kit.sm
local PAL = Cfg.Palettes
local localPlayer = Players.LocalPlayer
local WHITE = Color3.new(1, 1, 1)
local TAU = math.pi * 2
local SHARD = Color3.fromHex("b0001a") -- the sample's shards: dark, glowing red (every palette)
local EMBER_ID = WeaponSkillConfig.Skills.EmberSlash.ActionId

-- ===================================================================== small helpers

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

local function chestOf(model: Model): Vector3
	local root = rootOf(model)
	return if root then root.Position + Vector3.yAxis * 0.5 else model:GetPivot().Position
end

local function topOf(model: Model): Vector3
	local cf, size = model:GetBoundingBox()
	return cf.Position + Vector3.yAxis * (size.Y / 2)
end

local function feetOf(model: Model): Vector3
	local cf, size = model:GetBoundingBox()
	return cf.Position - Vector3.yAxis * (size.Y / 2)
end

local function isModel(x: any): boolean
	return typeof(x) == "Instance" and x:IsA("Model")
end

local function mine(character: any): boolean
	return character ~= nil and character == localPlayer.Character
end

local function heroClass(character: Model): string?
	local player = Players:GetPlayerFromCharacter(character)
	local class = if player then player:GetAttribute("Class") else nil
	return if type(class) == "string" then class else nil
end

local function cameraFacing(at: Vector3): Vector3
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position - at else Vector3.zAxis
end

-- A point on the target's skin facing `from` (the sample draws the hit in front of the monster).
local function impactPoint(target: Model, from: Vector3?, out: number): Vector3
	local chest = chestOf(target)
	if not from then
		return chest
	end
	local toward = from - chest
	local flat = Vector3.new(toward.X, 0, toward.Z)
	return if flat.Magnitude > 0.1 then chest + flat.Unit * out else chest
end

local function shake(strength: number)
	if strength > 0.05 then
		HitFeedback.shake("Hit", strength)
	end
end

-- ===================================================================== the shared hits (A / B / C)

-- A: a flash (flipbook), a dark star behind, sparks; a light pulse.
local function hitA(at: Vector3, pl: Cfg.Palette, seed: number, pw: number, own: boolean)
	local scope = Kit.scope()
	Kit.burst(
		scope,
		at,
		{ tex = "Flash", n = 1, speed = 0, life = 0.26, s0 = 1.6 * pw, s1 = 3.2 * pw, col = pl.Core, a = 0.9 }
	)
	Kit.burst(scope, at, {
		tex = "Smoke",
		n = 1,
		speed = 0,
		life = 0.3,
		s0 = 2.6 * pw,
		s1 = 3.6 * pw,
		col = pl.Dark,
		a = 0.55,
		additive = false,
	})
	Kit.burst(scope, at, {
		tex = "Ember",
		n = math.round(14 * pw),
		speed = 9,
		drag = 2,
		grav = -8,
		life = 0.5,
		s0 = 0.3,
		s1 = 0.06,
		col = pl.Hot,
		col2 = pl.Main,
		a = 1.4,
		stretch = 2.6,
		flipbook = false,
	})
	local light = Kit.light(scope)
	Kit.run(scope, 1.2, function(age: number)
		light:set(at, pl.Main, pw * math.exp(-age * 9))
		return nil
	end)
	if own then
		shake(0.5 * pw)
	end
	local _ = seed -- the sample's seed (A has no random layout of its own here)
end

-- B: a shell swelling and fading, a ring facing you, dark shards.
local function hitB(at: Vector3, pl: Cfg.Palette, seed: number, pw: number, own: boolean)
	local scope = Kit.scope()
	local shell = Kit.shell(scope)
	local ring = Kit.ring(scope)
	local light = Kit.light(scope)
	Kit.throw(at, {
		n = math.round(6 * pw),
		seed = seed,
		speed = 6,
		size = 0.55 * 0.5,
		life = 0.55,
		color = SHARD,
		material = Enum.Material.Neon,
	})
	Kit.run(scope, 1.2, function(age: number)
		local k = clamp(age / 0.32)
		if k < 1 then
			shell:set(at, lerp(0.3, 1.5 * pw, eo(k)), pl.Main, 0.7 * (1 - k))
			ring:set(at, lerp(0.2, 2.2 * pw, eo(k)), pl.Core, 1.4 * (1 - k), 0.12, cameraFacing(at))
		else
			shell:set(at, 0, pl.Main, 0)
			ring:set(at, 0, pl.Core, 0, 0.12)
		end
		light:set(at, pl.Main, pw * math.exp(-age * 9))
		return nil
	end)
	if own then
		shake(0.5 * pw)
	end
end

-- C: three crossed beams of light snapping out and thinning.
local function hitC(at: Vector3, pl: Cfg.Palette, seed: number, pw: number, own: boolean)
	local scope = Kit.scope()
	local r = Kit.rng(seed)
	local lines, dirs = {}, {}
	for i = 1, 3 do
		local a = r() * math.pi
		lines[i] = Kit.line(scope)
		dirs[i] = Vector3.new(math.cos(a) * 0.3, math.sin(a), math.cos(a)).Unit
	end
	local light = Kit.light(scope)
	Kit.run(scope, 1.2, function(age: number)
		local k = clamp(age / 0.3)
		for i = 1, 3 do
			local d = dirs[i] * lerp(0.6, 2.4 * pw, eo(k))
			lines[i]:set(at - d, at + d, lerp(0.9, 0.2, k) * pw, if i > 1 then pl.Main else pl.Core, 1.6 * (1 - k))
		end
		light:set(at, pl.Main, pw * math.exp(-age * 9))
		return nil
	end)
	if own then
		shake(0.5 * pw)
	end
end

-- ===================================================================== N1-B mage bolts

local Bolt = Cfg.Bolt
type Cast = { hit: boolean, at: number }
local casts: { [Model]: Cast } = {}

local function crystalOf(character: Model): Vector3
	local folder = character:FindFirstChild("KitWeapon")
	local core = if folder then folder:FindFirstChild("VFX_CrystalCore", true) else nil
	if core and core:IsA("Attachment") then
		return core.WorldPosition
	end
	local hand = character:FindFirstChild("RightHand")
	if hand and hand:IsA("BasePart") then
		return hand.Position
	end
	return chestOf(character) + Vector3.yAxis * 0.5
end

local function along(a: Vector3, b: Vector3, k: number, arc: number): Vector3
	return a:Lerp(b, k) + Vector3.yAxis * (math.sin(k * math.pi) * arc)
end

-- The bolt: from the crystal to `target` (followed while it moves), or `to` (no hit: a fizzle).
local function flyBolt(caster: Model, target: Model?, to: Vector3, seed: number)
	local pl = PAL.Mage
	local own = mine(caster)
	local tip = crystalOf(caster)
	if not Kit.near(tip) then
		return
	end
	local scope = Kit.scope()
	local ball = Kit.shell(scope)
	local spin = Kit.ring(scope)
	local muzzle = Kit.ring(scope)
	local light = Kit.light(scope)
	local done = false
	Kit.run(scope, Bolt.FlySeconds + 0.05, function(age: number)
		local goal = if target and target.Parent then impactPoint(target, tip, 0.4) + Vector3.yAxis * 0.3 else to
		local k = clamp(age / Bolt.FlySeconds)
		local at = along(tip, goal, eo(k), Bolt.Arc)
		local dir = goal - tip
		if k < 1 then
			ball:set(at, Bolt.BallRadius, pl.Main, 1.2, 0.6)
			spin:set(at, Bolt.RingRadius + 0.2 * math.sin(os.clock() * 40), pl.Hot, 1, 0.14, dir)
			light:set(at, pl.Hot, 0.7)
		elseif not done then
			done = true
			ball:set(at, 0, pl.Main, 0)
			spin:set(at, 0, pl.Hot, 0, 0.14)
			light:set(at, pl.Hot, 0)
			if target then
				hitB(goal, pl, 31 + seed * 7, Bolt.HitPower, own)
			else
				hitB(goal, pl, 31 + seed * 7, Bolt.HitPower * 0.5, false)
			end
		end
		local m = age / Bolt.MuzzleSeconds
		muzzle:set(
			tip,
			lerp(Bolt.MuzzleRadius[1], Bolt.MuzzleRadius[2], clamp(m)),
			pl.Hot,
			1.2 * (1 - clamp(m)),
			0.14,
			dir
		)
		return nil
	end)
end

local boltSeed = 0
local function onMageAttack(caster: Model, actionId: string)
	if not string.match(actionId, Bolt.Actions) or not Players:GetPlayerFromCharacter(caster) then
		return
	end
	local action = Actions.get(actionId)
	local root = rootOf(caster)
	if not action or not root then
		return
	end
	local cast: Cast = { hit = false, at = os.clock() }
	casts[caster] = cast
	task.delay(action.Windup + action.Active + 1, function()
		if casts[caster] == cast then
			casts[caster] = nil
		end
	end)
	task.delay(action.Windup + Bolt.WaitForHitSeconds, function()
		if cast.hit or casts[caster] ~= cast or not caster.Parent then
			return
		end
		local r = rootOf(caster)
		if r then
			boltSeed += 1
			flyBolt(caster, nil, crystalOf(caster) + r.CFrame.LookVector * Bolt.FizzleStuds, boltSeed)
		end
	end)
end

local function onMageHit(caster: Model, target: Model)
	local cast = casts[caster]
	if not cast then
		return
	end
	cast.hit = true
	boltSeed += 1
	flyBolt(caster, target, chestOf(target), boltSeed)
end

-- ===================================================================== N2-C Cold Burst

local Cold = Cfg.ColdBurst

local function coldBurst(at: Vector3, radius: number, caster: Model?)
	if not Kit.near(at) then
		return
	end
	local pl = PAL.Mage
	local ice, cy = Color3.fromHex("bff6ff"), Color3.fromHex("4de8ff")
	local own = mine(caster)
	local tip = if caster and caster.Parent then crystalOf(caster) else at + Vector3.yAxis * 3
	local ctr = Vector3.new(at.X, at.Y, at.Z)
	local R = radius
	local rise, drop = Cold.RiseSeconds, Cold.DropSeconds
	local slam = rise + drop
	local scope = Kit.scope()
	local feed = Kit.line(scope)
	local orbGlow = Kit.sprite(scope, "Glow")
	local orbTrails = {}
	for i = 1, 3 do
		orbTrails[i] = Kit.ribbon(scope, 0.3, ice, pl.Main, 1.1)
	end
	local frost = Kit.ground(scope, "Frost")
	local wave = Kit.ring(scope)
	local cracks = {}
	local r = Kit.rng(17)
	local crackDirs = {}
	for i = 1, Cold.Cracks do
		cracks[i] = Kit.line(scope)
		local a = (i - 1) / Cold.Cracks * TAU + r() * 0.4
		crackDirs[i] = { dir = Vector3.new(math.cos(a), 0, math.sin(a)), extra = r() }
	end
	local column = Kit.line(scope)
	local columnGlow = Kit.line(scope)
	local light = Kit.light(scope)
	local flashed = false
	local frozen: { Model } = {}
	for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
		if instance:IsA("Model") and not Players:GetPlayerFromCharacter(instance) then
			local p = instance:GetPivot().Position
			if Vector3.new(p.X - at.X, 0, p.Z - at.Z).Magnitude <= R + 1 then
				table.insert(frozen, instance)
			end
		end
	end
	Kit.run(scope, slam + 2.3, function(age: number)
		-- the orb: from the crystal up over the spot, growing, three trails circling it
		local orbAt: Vector3? = nil
		if age < rise then
			local k = age / rise
			local high = ctr + Vector3.yAxis * Cold.OrbHeight[2]
			orbAt = along(tip, high, eo(k), 1.5)
			local grow = lerp(Cold.OrbGrow[1], Cold.OrbGrow[2], eo(k))
			feed:set(tip, orbAt :: Vector3, 0.5, cy, 1.2 * (1 - k))
			for i, trail in orbTrails do
				local a = os.clock() * 9 + i * TAU / 3
				local q = (orbAt :: Vector3)
					+ Vector3.new(
						math.cos(a) * grow * 1.4,
						math.sin(os.clock() * 7 + i) * 0.4,
						math.sin(a) * grow * 1.4
					)
				trail:set(q, q + Vector3.yAxis * 0.3)
			end
			if orbGlow then
				orbGlow:set(orbAt :: Vector3, 2.4 * grow * 2, cy, 0.8)
			end
		elseif age < slam then
			local k = (age - rise) / drop
			orbAt = (ctr + Vector3.yAxis * Cold.OrbHeight[2]):Lerp(ctr + Vector3.yAxis * 0.4, k)
			feed:set(tip, tip, 0, cy, 0)
			if orbGlow then
				orbGlow:set(orbAt :: Vector3, 2.6 * 2, ice, 1)
			end
		else
			if orbGlow then
				orbGlow:set(ctr, 0, ice, 0)
			end
			for _, trail in orbTrails do
				trail.trail.Enabled = false
			end
		end
		local t = age - slam
		if t < 0 then
			return nil
		end
		if not flashed then
			flashed = true
			Kit.burst(
				scope,
				ctr + Vector3.yAxis * 0.8,
				{ tex = "Flash", n = 1, speed = 0, life = 0.35, s0 = 3, s1 = 6, col = ice, a = 0.9 }
			)
			if own then
				shake(0.8)
			end
		end
		light:set(ctr + Vector3.yAxis * 1.5, cy, 1.8 * math.exp(-t * 5))
		if own then
			Kit.post(cy, 0.25 * math.exp(-t * 3), -0.45 * math.exp(-t * 3))
		end
		if frost then
			frost:set(ctr, R * 1.05 * clamp(t / 0.3), cy, 1.3 * (1 - sm(Cold.FrostFadeAt[1], Cold.FrostFadeAt[2], t)))
		end
		local k1 = clamp(t / Cold.RingSeconds)
		wave:set(ctr + Vector3.yAxis * 0.08, lerp(0.4, R, eo(k1)), ice, 1.5 * (1 - k1), 0.1)
		-- cracks of light running out over the ground
		local crackAlpha = 1.5 * (1 - sm(0.9, 1.8, t))
		for i, line in cracks do
			local c = crackDirs[i]
			local L = (R + c.extra) * eo(clamp(t / 0.25))
			local p0 = ctr + Vector3.yAxis * 0.15
			line:set(p0, p0 + c.dir * L, Cold.CrackWidth, if i % 2 == 0 then cy else ice, crackAlpha)
		end
		-- the light pillar
		local kc = clamp(t / Cold.PillarSeconds)
		local top = ctr + Vector3.yAxis * (Cold.PillarHeight * eo(clamp(kc * 3)))
		column:set(ctr, top, 1.6 * (1 - kc), ice, 1.4 * (1 - kc))
		columnGlow:set(ctr, top, 3.4 * (1 - kc), pl.Main, 0.8 * (1 - kc))
		-- the monsters caught in it glow ice-blue a moment (frozen)
		local frz = if t < Cold.FreezeSeconds - 0.5
			then clamp(t / 0.1)
			else 1 - clamp((t - (Cold.FreezeSeconds - 0.5)) / 0.5)
		for _, m in frozen do
			if m.Parent then
				Kit.glow(m, cy, 0.9 * frz)
			end
		end
		return nil
	end)
end

-- ===================================================================== N3-B smoke bomb + ghost

local Smoke = Cfg.Smoke
local VIOLET = Color3.fromHex("8a2bff")

type Ghost = { untilTime: number, saved: { [Instance]: number } }
local ghosts: { [Model]: Ghost } = {}

local function ghostable(character: Model, d: Instance): boolean
	if not ((d:IsA("BasePart") and d.Name ~= "HumanoidRootPart") or d:IsA("Decal")) then
		return false
	end
	local weapon = character:FindFirstChild("KitWeapon")
	return not (weapon and d:IsDescendantOf(weapon))
end

local function ghostParts(character: Model, g: Ghost, amount: number)
	for _, d in character:GetDescendants() do
		if ghostable(character, d) then
			local item = d :: any
			if g.saved[d] == nil then
				g.saved[d] = item.LocalTransparencyModifier
			end
			item.LocalTransparencyModifier = math.max(g.saved[d], amount)
		end
	end
end

local function clearGhost(g: Ghost, amount: number)
	for d, value in g.saved do
		local item = d :: any
		if d.Parent and math.abs(item.LocalTransparencyModifier - amount) < 0.02 then
			item.LocalTransparencyModifier = value
		end
	end
end

local function popBack(character: Model)
	local root = rootOf(character)
	if not root or not Kit.near(root.Position) then
		return
	end
	local hp = root.Position + Vector3.yAxis * 0.4
	local scope = Kit.scope()
	local shell = Kit.shell(scope)
	local light = Kit.light(scope)
	Kit.run(scope, 0.8, function(age: number)
		local k = clamp(age / Smoke.PopSeconds)
		shell:set(hp, lerp(Smoke.PopRadius[1], Smoke.PopRadius[2], eo(k)), VIOLET, 1.1 * (1 - k), 0.3)
		light:set(hp, VIOLET, 0.7 * math.exp(-age * 9))
		return nil
	end)
end

local function watchGhost(caster: Model)
	local untilTime = caster:GetAttribute("UntargetableUntil")
	if type(untilTime) ~= "number" or untilTime <= workspace:GetServerTimeNow() or ghosts[caster] then
		return
	end
	local g: Ghost = { untilTime = untilTime, saved = {} }
	ghosts[caster] = g
	local started = os.clock()
	local connection: RBXScriptConnection? = nil
	connection = RunService.RenderStepped:Connect(function()
		local current = caster:GetAttribute("UntargetableUntil")
		if type(current) == "number" and current > g.untilTime then
			g.untilTime = current
		end
		local now = workspace:GetServerTimeNow()
		if not caster.Parent or now >= g.untilTime then
			if connection then
				connection:Disconnect()
			end
			ghosts[caster] = nil
			clearGhost(g, Smoke.Ghost)
			if caster.Parent then
				popBack(caster)
			end
			return
		end
		local vanish = sm(0, 0.15, os.clock() - started)
		ghostParts(caster, g, Smoke.Ghost * vanish)
		Kit.glow(caster, VIOLET, Smoke.GhostGlow * vanish)
	end)
end

local function smokeBomb(at: Vector3, radius: number, seconds: number, caster: Model?)
	if caster then
		task.defer(watchGhost, caster) -- the status attribute replicates with (or right after) the marker
		task.delay(0.15, watchGhost, caster)
	end
	if not Kit.near(at) then
		return
	end
	local own = mine(caster)
	local scale = math.clamp(radius / Smoke.DomeRadius[2], 1, 2.5)
	local bomb = at + Vector3.yAxis * 0.2
	local thinFrom = math.max(0.6, seconds - 0.6)
	local scope = Kit.scope()
	Kit.burst(
		scope,
		at + Vector3.yAxis * 0.6,
		{ tex = "Flash", n = 1, speed = 0, life = 0.25, s0 = 1.5, s1 = 3.5, col = WHITE, a = 0.8 }
	)
	Kit.throw(at, {
		n = Smoke.Stones,
		seed = 7,
		speed = 3,
		up = 5,
		size = 0.18 * 2,
		life = 1.4,
		color = Color3.fromHex("1a1420"),
		material = Enum.Material.Slate,
	})
	local outer = Kit.shell(scope)
	local inner = Kit.shell(scope, true)
	local ring = Kit.ring(scope)
	local light = Kit.light(scope)
	Kit.run(scope, seconds + 0.4, function(age: number)
		local thin = 1 - sm(thinFrom, seconds, age)
		local kd = clamp(age / Smoke.DomeSeconds)
		outer:set(
			bomb,
			lerp(Smoke.DomeRadius[1], Smoke.DomeRadius[2], eo(kd)) * scale,
			Color3.fromHex("2a0a4a"),
			0.9 * thin,
			0.75 * thin,
			0.75
		)
		inner:set(bomb, lerp(0.4, 3.4, eo(kd)) * scale, Color3.fromHex("05050a"), 0.7 * thin, 1 * thin, 0.7)
		local k1 = clamp(age / Smoke.RingSeconds)
		ring:set(at + Vector3.yAxis * 0.08, lerp(0.3, Smoke.RingRadius * scale, eo(k1)), VIOLET, 1.4 * (1 - k1), 0.12)
		light:set(at + Vector3.yAxis, VIOLET, 1.2 * math.exp(-age * 6))
		if own then
			Kit.post(VIOLET, 0.18 * sm(0, 0.2, age) * thin, -0.35 * sm(0, 0.2, age) * thin)
		end
		return nil
	end)
end

-- ===================================================================== N4-C arrows

local ArrowCfg = Cfg.Arrow
type Flight = { stopAt: number? }
local flights: { [number]: Flight } = {}

local function arrowFlight(payload: { [string]: any })
	local origin, direction = payload.origin, payload.direction
	local speed, lifetime, id = payload.speed, payload.lifetime, payload.id
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" or type(speed) ~= "number" then
		return
	end
	if type(lifetime) ~= "number" or type(id) ~= "number" or not Kit.near(origin) then
		return
	end
	local pl = PAL.Archer
	local dir = if direction.Magnitude > 1e-3 then direction.Unit else Vector3.zAxis
	local flight: Flight = { stopAt = nil }
	flights[id] = flight
	local scope = Kit.scope()
	local ribbon = Kit.ribbon(scope, ArrowCfg.TrailSeconds, pl.Core, pl.Main, 1.5)
	local path = Kit.line(scope)
	local release = Kit.ring(scope)
	local light = Kit.light(scope)
	local half = ArrowCfg.TrailWidth / 2
	Kit.run(scope, lifetime + ArrowCfg.TrailSeconds + 0.2, function(age: number)
		local stopAt = flight.stopAt
		local flying = age < lifetime and (stopAt == nil or os.clock() < stopAt)
		local p = origin + direction * speed * math.min(age, lifetime)
		if flying then
			ribbon:set(p + Vector3.yAxis * half, p - Vector3.yAxis * half)
			path:set(origin, p, ArrowCfg.PathBeamWidth, pl.Hot, 0.9)
			light:set(p, pl.Main, 0.7)
		else
			path:set(origin, p, 0, pl.Hot, 0)
			light:set(p, pl.Main, 0)
			if flights[id] == flight then
				flights[id] = nil
			end
			if age > (stopAt and (age - (os.clock() - stopAt)) or lifetime) + ArrowCfg.TrailSeconds then
				return false
			end
		end
		local k = age / ArrowCfg.ReleaseSeconds
		release:set(origin, lerp(0.2, 1.2, clamp(k)), pl.Core, 1.2 * (1 - clamp(k)), 0.14, dir)
		return nil
	end)
end

local function arrowEnd(id: number)
	local flight = flights[id]
	if flight and not flight.stopAt then
		flight.stopAt = os.clock() + 0.02
	end
end

local function arrowHit(attacker: Model, target: Model)
	local root = rootOf(attacker)
	local to = impactPoint(target, if root then root.Position else nil, 0.8)
	if not Kit.near(to) then
		return
	end
	local pl = PAL.Archer
	-- the flash is drawn ON TOP of the monster (a point-blank shot must still be seen)
	local fp = impactPoint(target, if root then root.Position else nil, 1.9)
	local scope = Kit.scope()
	local flash = Kit.sprite(scope, "Flash", 512, true)
	if flash then
		Kit.run(scope, 0.2, function(age: number)
			local k = age / 0.2
			flash:set(fp, lerp(1.4, 2.8, k), pl.Core, 1 - sm(0.6, 1, k), k * 16)
			return nil
		end)
	end
	hitC(to, pl, 21, ArrowCfg.HitPower, mine(attacker))
end

-- ===================================================================== N5-B Ember Slash

local Slash = Cfg.EmberSlash

local function emberSlash(caster: Model, aim: Vector3?)
	local root = rootOf(caster)
	if not root or not Kit.near(root.Position) then
		return
	end
	local pl = PAL.Blood
	local own = mine(caster)
	local forward = root.CFrame.LookVector
	if aim then
		local flat = Vector3.new(aim.X - root.Position.X, 0, aim.Z - root.Position.Z)
		if flat.Magnitude > 0.2 then
			forward = flat.Unit
		end
	end
	local flatForward = Vector3.new(forward.X, 0, forward.Z)
	forward = if flatForward.Magnitude > 1e-3 then flatForward.Unit else Vector3.zAxis
	local scope = Kit.scope()
	local main = Kit.arc(scope)
	local outer = Kit.arc(scope)
	local light = Kit.light(scope)
	local shards = false
	local half = Slash.ArcRadians / 2
	Kit.run(scope, Slash.FadeAt[2] + 0.1, function(age: number)
		local ctr = root.Position + Vector3.yAxis * 0.2
		local frame = CFrame.fromMatrix(ctr, forward, Vector3.yAxis) * CFrame.Angles(0, half, 0)
		local s = clamp(age / Slash.OpenSeconds)
		local fade = 1 - sm(Slash.FadeAt[1], Slash.FadeAt[2], age)
		main:set(frame, Slash.Radius, Slash.ArcRadians, clamp(s * 1.05), 0.9, pl.Main, pl.Core, 1.5 * fade)
		outer:set(
			frame,
			Slash.Radius * 1.12,
			Slash.ArcRadians,
			clamp(s * 1.05 - 0.08),
			0.5,
			pl.Accent,
			pl.Main,
			0.9 * fade
		)
		light:set(ctr + forward * Slash.Radius, pl.Main, 0.8 * fade)
		if not shards and age >= Slash.LeadSeconds then
			shards = true
			local mid = ctr + forward * Slash.Radius
			Kit.throw(
				mid,
				{ n = 6, seed = 5, speed = 5, size = 0.2, life = 0.6, color = SHARD, material = Enum.Material.Neon }
			)
		end
		if own then
			local tf = math.exp(-math.max(age - 0.02, 0) * 5)
			Kit.post(pl.Tint, 0.22 * tf, 0, 0.12 * tf)
		end
		return nil
	end)
end

-- ===================================================================== N6-B Ignite

local IgniteCfg = Cfg.Ignite

local function ignite(at: Vector3)
	if not Kit.near(at) then
		return
	end
	local pl = PAL.Blood
	local base = at
	local mid = at + Vector3.yAxis * 2.4
	local camera = workspace.CurrentCamera
	local me = localPlayer.Character
	local myRoot = if me then rootOf(me) else nil
	local close = myRoot ~= nil and (myRoot.Position - at).Magnitude < 18
	local scope = Kit.scope()
	Kit.burst(scope, mid, { tex = "Flash", n = 1, speed = 0, life = 0.3, s0 = 2.5, s1 = 5, col = pl.Core, a = 0.9 })
	Kit.throw(base, {
		n = IgniteCfg.Stones,
		seed = 6,
		speed = 3,
		up = 8,
		size = 0.22 * 2,
		life = 1.4,
		color = Color3.fromHex("1a0a0e"),
		material = Enum.Material.Basalt,
	})
	local ring = Kit.ring(scope)
	local ball = Kit.shell(scope)
	local coreBall = Kit.shell(scope)
	local pillar = Kit.pillar(scope)
	local pillarCore = Kit.pillar(scope)
	local light = Kit.light(scope)
	if close then
		shake(1.2)
	end
	local _ = camera
	Kit.run(scope, 1.5, function(age: number)
		local k1 = clamp(age / IgniteCfg.RingSeconds)
		ring:set(base + Vector3.yAxis * 0.1, lerp(0.4, IgniteCfg.RingRadius, eo(k1)), pl.Main, 1.6 * (1 - k1), 0.14)
		local kb = clamp(age / IgniteCfg.BallSeconds)
		ball:set(mid, lerp(IgniteCfg.BallRadius[1], IgniteCfg.BallRadius[2], eo(kb)), pl.Main, 1.2 * (1 - kb), 0.2)
		local kc = clamp(age / 0.25)
		coreBall:set(mid, 1 - 0.6 * kc, pl.Core, 1.2 * (1 - kc), 1)
		local kp = clamp(age / IgniteCfg.PillarSeconds)
		local grow = eo(clamp(kp * 3))
		pillar:set(base, 1.2, IgniteCfg.PillarHeight[1] * grow, pl.Main, 0.9 * (1 - kp))
		pillarCore:set(base, 0.45, IgniteCfg.PillarHeight[2] * grow, pl.Core, 0.6 * (1 - kp))
		light:set(mid, pl.Main, 1.6 * math.exp(-age * 4))
		if close then
			Kit.post(pl.Tint, 0.15 * math.exp(-age * 4))
		end
		return nil
	end)
end

-- ===================================================================== N7-A scorch pips

local Scorch = Cfg.Scorch
local STACKS = WeaponSkillConfig.StacksAttribute
local MAX_STACKS = WeaponSkillConfig.Skills.EmberSlash.MaxStacks

type Pips = {
	scope: Kit.Scope,
	flames: { Kit.Sprite },
	glows: { Kit.Sprite },
	born: { number },
	flash: Kit.Sprite?,
	label: Kit.Label,
	light: Kit.Light,
	fullAt: number?,
}
local pips: { [Model]: Pips } = {}

local function dropPips(model: Model)
	local p = pips[model]
	if p then
		pips[model] = nil
		Kit.clear(p.scope)
	end
end

local function pipsFor(model: Model): Pips?
	local existing = pips[model]
	if existing then
		return existing
	end
	local scope = Kit.scope()
	local flames, glows = {}, {}
	for i = 1, MAX_STACKS do
		local f = Kit.sprite(scope, "Flame", 512)
		local g = Kit.sprite(scope, "Glow")
		if not f or not g then
			Kit.clear(scope)
			return nil
		end
		flames[i], glows[i] = f, g
	end
	local made: Pips = {
		scope = scope,
		flames = flames,
		glows = glows,
		born = {},
		flash = Kit.sprite(scope, "Flash", 512),
		label = Kit.label(scope, Scorch.SlashText, WHITE),
		light = Kit.light(scope),
		fullAt = nil,
	}
	pips[model] = made
	return made
end

local function drawPips(model: Model, now: number)
	local stacks = model:GetAttribute(STACKS)
	local n = if type(stacks) == "number" then math.clamp(math.floor(stacks), 0, MAX_STACKS) else 0
	if n <= 0 or not model.Parent then
		dropPips(model)
		return
	end
	local top = topOf(model)
	if not Kit.near(top) then
		dropPips(model)
		return
	end
	local p = pipsFor(model)
	if not p then
		return
	end
	local pl = PAL.Blood
	local full = n >= MAX_STACKS
	if full and not p.fullAt then
		p.fullAt = now
	elseif not full then
		p.fullAt = nil
	end
	local hot = if p.fullAt then 0.5 + 0.5 * math.sin((now - p.fullAt) * Scorch.PulseSpeed) else 0
	local camera = workspace.CurrentCamera
	local right = if camera then camera.CFrame.RightVector else Vector3.xAxis
	local centre = top + Vector3.yAxis * Scorch.Height
	for i = 1, MAX_STACKS do
		if i <= n then
			p.born[i] = p.born[i] or now
		else
			p.born[i] = nil
		end
		local born = p.born[i]
		local pop = if born then eo(clamp((now - born) / Scorch.PopSeconds)) else 0
		local at = centre + right * ((i - 2) * Scorch.Spacing)
		local col = if full then pl.Core:Lerp(pl.Main, 1 - hot) else pl.Main
		p.flames[i]:set(at, Scorch.FlameSize * (1 + 0.35 * hot) * pop * 2, col, 1, (now * 18 + i * 5) % 16)
		p.glows[i]:set(at, 1.4 * pop * 2, pl.Main, (0.5 + 0.5 * hot) * pop)
	end
	if p.flash then
		p.flash:set(centre, 3 * hot * 2, pl.Core, 0.4 * hot, 2)
	end
	local since = if p.fullAt then now - p.fullAt else 0
	p.label:set(
		centre + Vector3.yAxis * 1.2,
		0.9,
		if p.fullAt then sm(0.05, 0.15, since) * (1 - sm(1.35, 1.55, since)) else 0
	)
	p.light:set(centre, pl.Core, if p.fullAt then 0.9 * hot else 0)
end

-- ===================================================================== N8-B status marks

local Marks = Cfg.Marks
local EXPOSED = ClassSkillConfig.ExposedStatus .. "Until"
local MARKED = ClassSkillConfig.MarkedAttribute
local POISON = ClassSkillConfig.PoisonAttribute
local SHIELD = ClassSkillConfig.ShieldAttribute
local FURY = ClassSkillConfig.BuffAttribute
local RD, PU, CY = Color3.fromHex("ff1a2e"), Color3.fromHex("8a2bff"), Color3.fromHex("4de8ff")

type MarkDef = { icon: number, col: Color3, col2: Color3 }
local MARK_DEFS: { [string]: MarkDef } = {
	Exposed = { icon = 0, col = WHITE, col2 = CY },
	Marked = { icon = 1, col = RD, col2 = Color3.fromHex("b0001a") },
	Poison = { icon = 2, col = PU, col2 = Color3.fromHex("c06bff") },
}
local MARK_ORDER = { "Exposed", "Marked", "Poison" }

type MarkLook = {
	scope: Kit.Scope,
	icon: Kit.Sprite?,
	ring1: Kit.Ring,
	ring2: Kit.Ring,
	spikes: { Kit.Spike },
	born: number,
}
type ModelMarks = { looks: { [string]: MarkLook }, shield: { scope: Kit.Scope, shell: Kit.Shell, born: number }? }
local marks: { [Model]: ModelMarks } = {}

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function activeMarks(model: Model): { string }
	local list = {}
	local exposedUntil = model:GetAttribute(EXPOSED)
	if type(exposedUntil) == "number" and exposedUntil > serverNow() then
		table.insert(list, "Exposed")
	end
	if model:GetAttribute(MARKED) == true then
		table.insert(list, "Marked")
	end
	local stacks = model:GetAttribute(POISON)
	if type(stacks) == "number" and stacks > 0 then
		table.insert(list, "Poison")
	end
	return list
end

local function newLook(name: string, now: number): MarkLook
	local scope = Kit.scope()
	local spikes = {}
	if name == "Marked" then
		for i = 1, 4 do
			spikes[i] = Kit.spike(scope, RD, Enum.Material.Neon)
		end
	end
	return {
		scope = scope,
		icon = Kit.sprite(scope, "Icons", 512),
		ring1 = Kit.ring(scope),
		ring2 = Kit.ring(scope),
		spikes = spikes,
		born = now,
	}
end

local function drawMarks(model: Model, now: number)
	local m = marks[model]
	local list = if model.Parent then activeMarks(model) else {}
	local shield = model:GetAttribute(SHIELD)
	local shieldMax = model:GetAttribute(SHIELD .. "Max")
	local hasShield = type(shield) == "number" and shield > 0 and model.Parent ~= nil
	local furyUntil = model:GetAttribute(FURY)
	local fury = type(furyUntil) == "number" and furyUntil > serverNow()
	if #list == 0 and not hasShield and not fury then
		if m then
			for _, look in m.looks do
				Kit.clear(look.scope)
			end
			if m.shield then
				Kit.clear(m.shield.scope)
			end
			marks[model] = nil
		end
		return
	end
	local top = topOf(model)
	if not Kit.near(top) then
		return
	end
	if not m then
		m = { looks = {}, shield = nil }
		marks[model] = m
	end
	local mm = m :: ModelMarks
	-- icons over the head, side by side
	local wanted: { [string]: boolean } = {}
	for _, name in list do
		wanted[name] = true
	end
	for name, look in mm.looks do
		if not wanted[name] then
			Kit.clear(look.scope)
			mm.looks[name] = nil
		end
	end
	local camera = workspace.CurrentCamera
	local right = if camera then camera.CFrame.RightVector else Vector3.xAxis
	local shown = 0
	for _, name in MARK_ORDER do
		if wanted[name] then
			shown += 1
		end
	end
	local slot = 0
	for _, name in MARK_ORDER do
		if wanted[name] then
			slot += 1
			local look = mm.looks[name]
			if not look then
				look = newLook(name, now)
				mm.looks[name] = look
			end
			local l = look :: MarkLook
			local def = MARK_DEFS[name]
			local k = eo(clamp((now - l.born) / 0.25))
			local p = top + Vector3.yAxis * Marks.Height + right * ((slot - (shown + 1) / 2) * Marks.Spacing)
			if l.icon then
				l.icon:set(p, Marks.IconSize * k * 2, def.col, 1, def.icon)
			end
			l.ring1:set(p - Vector3.yAxis * 0.75, (0.9 + 0.08 * math.sin(now * 6 + def.icon)) * k, def.col, 1.1, 0.14)
			l.ring2:set(p - Vector3.yAxis * 0.35, 0.55 * k, def.col2, 0.8, 0.18)
			for j, spike in l.spikes do
				local an = (j - 1) / 4 * TAU + now * 2
				local dir = Vector3.new(-math.cos(an), -0.3, -math.sin(an))
				spike:set(p + Vector3.new(math.cos(an) * 1.3, -0.4, math.sin(an) * 1.3), dir, 0.6 * k, 0.6)
			end
		end
	end
	-- the hero's shield: a hex dome
	if hasShield then
		if not mm.shield then
			local scope = Kit.scope()
			mm.shield = { scope = scope, shell = Kit.shell(scope), born = now }
		end
		local s = mm.shield :: { scope: Kit.Scope, shell: Kit.Shell, born: number }
		local share = if type(shieldMax) == "number" and shieldMax > 0 then (shield :: number) / shieldMax else 1
		local k = eo(clamp((now - s.born) / 0.25))
		s.shell:set(chestOf(model), Marks.ShieldRadius * k, CY, 0.9 * (0.4 + 0.6 * share), 0, Marks.ShieldSquash)
	elseif mm.shield then
		Kit.clear(mm.shield.scope)
		mm.shield = nil
	end
	if fury then
		Kit.glow(model, RD, Marks.FuryGlow * (0.7 + 0.3 * math.sin(now * 10)))
	end
end

-- ===================================================================== N9-B heal

local HealCfg = Cfg.Heal
type Healing = {
	lastHealth: number?,
	untilTime: number,
	on: number,
	bigSum: number,
	bigStart: number,
	scope: Kit.Scope?,
	rings: { Kit.Ring },
	pillar: Kit.Pillar?,
	light: Kit.Light?,
}
local healing: { [Model]: Healing } = {}

local function numberAttr(model: Model, name: string): number?
	local value = model:GetAttribute(name)
	return if type(value) == "number" then value else nil
end

local function bigHeal(character: Model, amount: number)
	local scope = Kit.scope()
	local label = Kit.label(scope, `+{math.floor(amount + 0.5)}`, HealCfg.NumberColor)
	Kit.run(scope, 1.1, function(nt: number)
		local root = rootOf(character)
		if not root then
			return false
		end
		local camera = workspace.CurrentCamera
		local right = if camera then camera.CFrame.RightVector else Vector3.xAxis
		label:set(
			root.Position + right * 1.6 + Vector3.yAxis * (2 + nt * 1.4),
			0.9,
			(1 - sm(0.6, 1.1, nt)) * sm(0, 0.1, nt)
		)
		return nil
	end)
end

local function drawHeal(character: Model, h: Healing, now: number, dt: number)
	local health = numberAttr(character, CombatConfig.HealthAttribute)
	if health then
		local last = h.lastHealth
		h.lastHealth = health
		if last and health - last >= HealCfg.MinStep then
			h.untilTime = now + HealCfg.Seconds
			if now - h.bigStart > HealCfg.BigWindow then
				h.bigStart, h.bigSum = now, 0
			end
			h.bigSum += health - last
			local maxHealth = numberAttr(character, CombatConfig.MaxHealthAttribute) or 100
			if h.bigSum >= maxHealth * HealCfg.BigRatio then
				bigHeal(character, h.bigSum)
				h.bigSum, h.bigStart = 0, now
			end
		end
	end
	local target = if now < h.untilTime and (health or 1) > 0 then 1 else 0
	h.on = if target > h.on then math.min(1, h.on + dt / 0.2) else math.max(0, h.on - dt / 0.4)
	local root = rootOf(character)
	if h.on <= 0.001 or not root then
		if h.scope then
			Kit.clear(h.scope)
			h.scope, h.pillar, h.light = nil, nil, nil
			h.rings = {}
		end
		return
	end
	if not h.scope then
		local scope = Kit.scope()
		h.scope = scope
		h.rings = { Kit.ring(scope), Kit.ring(scope), Kit.ring(scope) }
		h.pillar = Kit.pillar(scope)
		h.light = Kit.light(scope)
	end
	local pl = PAL.Heal
	local on = sm(0, 1, h.on)
	local c = feetOf(character)
	local R = HealCfg.RingRadius
	for i, ring in h.rings do
		local ph = (now * 0.9 + (i - 1) / 3) % 1
		ring:set(
			c + Vector3.yAxis * (0.2 + ph * HealCfg.RingRise),
			R * (1 - ph * 0.35),
			if i > 1 then pl.Main else pl.Core,
			1.3 * on * (1 - ph),
			0.1
		)
	end
	if h.pillar then
		h.pillar:set(c, R * 0.9, HealCfg.PillarHeight * on, pl.Main, 0.45 * on)
	end
	if h.light then
		h.light:set(c + Vector3.yAxis * 3, pl.Main, 0.8 * on)
	end
	Kit.glow(character, pl.Main, 0.35 * on)
end

-- ===================================================================== N10-A crit, N11-A hit flash

local CritCfg = Cfg.Crit
local HitCfg = Cfg.HitFlash
local lastHit: { [Model]: number } = {}

local function paletteOf(attacker: Model): Cfg.Palette
	local class = heroClass(attacker)
	local name = if class then Cfg.ClassPalette[class] else nil
	return (PAL :: any)[name or "Assassin"] or PAL.Assassin
end

local function crit(attacker: Model?, target: Model)
	local from = if attacker then rootOf(attacker) else nil
	local p = impactPoint(target, if from then from.Position else nil, 0.7) + Vector3.yAxis * 0.4
	if not Kit.near(p) then
		return
	end
	local pl = if attacker then paletteOf(attacker) else PAL.Assassin
	local own = mine(attacker)
	local scope = Kit.scope()
	Kit.burst(scope, p, {
		tex = "Smoke",
		n = 1,
		speed = 0,
		life = 0.4,
		s0 = CritCfg.StarSize[1],
		s1 = CritCfg.StarSize[2],
		col = pl.Dark,
		a = 0.8,
		additive = false,
	})
	Kit.burst(scope, p, {
		tex = "Flash",
		n = 1,
		speed = 0,
		life = 0.32,
		s0 = CritCfg.FlashSize[1],
		s1 = CritCfg.FlashSize[2],
		col = pl.Core,
		a = 1,
	})
	Kit.burst(scope, p, {
		tex = "Ember",
		n = CritCfg.Sparks,
		speed = 14,
		drag = 3,
		grav = -10,
		life = 0.55,
		s0 = 0.4,
		s1 = 0.06,
		col = pl.Core,
		col2 = pl.Main,
		a = 1.5,
		stretch = 3,
		flipbook = false,
	})
	local star = Kit.sprite(scope, "Icons", 512, true)
	local light = Kit.light(scope)
	if own then
		shake(1)
	end
	Kit.run(scope, 1.2, function(age: number)
		if star then
			star:set(p, CritCfg.IconSize * eo(clamp(age / 0.1)) * (1 - sm(0.15, 0.35, age)) * 2, pl.Main, 1, 7)
		end
		light:set(p, pl.Main, 1.3 * math.exp(-age * 6))
		local fl = math.exp(-age * 7)
		if own then
			Kit.post(pl.Tint, 0.15 * fl, 0, 0.2 * fl)
		end
		Kit.glow(target, pl.Main, 0.5 * math.exp(-age * 18))
		return nil
	end)
end

local function hitFlash(attacker: Model, target: Model)
	local now = os.clock()
	if now - (lastHit[target] or 0) < HitCfg.MinGapSeconds then
		return
	end
	lastHit[target] = now
	local from = rootOf(attacker)
	local p = impactPoint(target, if from then from.Position else nil, 0.6) + Vector3.yAxis * 0.3
	if not Kit.near(p) then
		return
	end
	local pl = paletteOf(attacker)
	hitA(p, pl, 61, HitCfg.Power, mine(attacker))
	local scope = Kit.scope()
	Kit.run(scope, 0.3, function(age: number)
		if target.Parent then
			Kit.glow(target, pl.Main, HitCfg.BodyFlash * math.exp(-age * 18))
		end
		return nil
	end)
end

-- Classes whose hits already have their own look (WarriorFX, the Tank's set) or that draw their
-- own hit here (the mage's bolt, the archer's arrow, the Ember Slash).
local OWN_HIT_CLASSES = { Warrior = true, Tank = true }

local function onHit(payload: { [string]: any })
	local target, attacker, actionId = payload.target, payload.attacker, payload.actionId
	if not isModel(target) or payload.lingering then
		return
	end
	local attackerModel: Model? = if isModel(attacker) then attacker else nil
	if type(actionId) == "string" and attackerModel then
		if string.match(actionId, Bolt.Actions) then
			onMageHit(attackerModel, target)
			return
		elseif string.sub(actionId, 1, 6) == "Archer" then
			arrowHit(attackerModel, target)
			return
		elseif actionId == EMBER_ID then
			local from = rootOf(attackerModel)
			hitB(
				impactPoint(target, if from then from.Position else nil, 0.5),
				PAL.Blood,
				41,
				Slash.HitPower,
				mine(attackerModel)
			)
			return
		end
	end
	if payload.crit == true then
		crit(attackerModel, target)
		return
	end
	if not attackerModel or not Players:GetPlayerFromCharacter(attackerModel) then
		return -- a monster's hit on a hero: the damage vignette / numbers show it
	end
	local class = heroClass(attackerModel)
	if class and OWN_HIT_CLASSES[class] then
		return
	end
	hitFlash(attackerModel, target)
end

-- ===================================================================== start

function NirFX.start()
	if not Cfg.Enabled then
		return
	end
	Kit.start()

	-- persistent looks: scorch pips + status marks on combatants (found 5 times a second, drawn
	-- every frame while they show), heal on the heroes near you
	local candidates: { [Model]: boolean } = {}
	local scan = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		scan -= dt
		if scan <= 0 then
			scan = 0.2
			for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
				if
					instance:IsA("Model")
					and (
						instance:GetAttribute(STACKS) ~= nil
						or instance:GetAttribute(MARKED) ~= nil
						or instance:GetAttribute(POISON) ~= nil
						or instance:GetAttribute(EXPOSED) ~= nil
						or instance:GetAttribute(SHIELD) ~= nil
						or instance:GetAttribute(FURY) ~= nil
					)
				then
					candidates[instance] = true
				end
			end
		end
		for model in candidates do
			drawPips(model, now)
			drawMarks(model, now)
			if not model.Parent or (not pips[model] and not marks[model]) then
				candidates[model] = nil
			end
		end
		-- heroes: heal (the nearest few)
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		local wanted: { Model } = {}
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = if character then rootOf(character) else nil
			if character and root and (root.Position - eye).Magnitude <= Cfg.MaxDistance then
				table.insert(wanted, character)
			end
		end
		if #wanted > HealCfg.MaxHeroes then
			table.sort(wanted, function(a: Model, b: Model): boolean
				return (a:GetPivot().Position - eye).Magnitude < (b:GetPivot().Position - eye).Magnitude
			end)
		end
		local keep: { [Model]: boolean } = {}
		for i = 1, math.min(#wanted, HealCfg.MaxHeroes) do
			local character = wanted[i]
			keep[character] = true
			local h = healing[character]
			if not h then
				h = {
					lastHealth = nil,
					untilTime = 0,
					on = 0,
					bigSum = 0,
					bigStart = 0,
					scope = nil,
					rings = {},
					pillar = nil,
					light = nil,
				}
				healing[character] = h
			end
			drawHeal(character, h :: Healing, now, dt)
		end
		for character, h in healing do
			if not keep[character] then
				if h.scope then
					Kit.clear(h.scope)
				end
				healing[character] = nil
			end
		end
		for model in lastHit do
			if not model.Parent then
				lastHit[model] = nil
			end
		end
	end)

	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "AttackStarted" then
			local attacker, actionId = payload.attacker, payload.actionId
			if not isModel(attacker) or type(actionId) ~= "string" then
				return
			end
			if string.match(actionId, Bolt.Actions) then
				onMageAttack(attacker, actionId)
			elseif actionId == EMBER_ID then
				local action = Actions.get(actionId)
				local aim = if typeof(payload.aim) == "Vector3" then payload.aim else nil
				task.delay(math.max(0, (if action then action.Windup else 0.2) - Slash.LeadSeconds), function()
					if attacker.Parent then
						emberSlash(attacker, aim)
					end
				end)
			end
		elseif kind == "Hit" then
			onHit(payload)
		elseif kind == "Projectile" then
			if
				not payload.net
				and type(payload.actionId) == "string"
				and string.sub(payload.actionId, 1, 6) == "Archer"
			then
				arrowFlight(payload)
			end
		elseif kind == "ProjectileEnd" then
			if type(payload.id) == "number" then
				arrowEnd(payload.id)
			end
		elseif kind == "AreaMarker" then
			local at, radius = payload.position, payload.radius
			if typeof(at) ~= "Vector3" or type(radius) ~= "number" then
				return
			end
			local caster = if isModel(payload.caster) then payload.caster else nil
			if payload.fx == "ColdBurst" then
				coldBurst(at, radius, caster)
			elseif payload.fx == "Smoke" then
				smokeBomb(at, radius, if type(payload.duration) == "number" then payload.duration else 2, caster)
			end
		elseif kind == "SkillFx" and payload.kind == "Ignite" and typeof(payload.at) == "Vector3" then
			ignite(payload.at)
		end
	end)
end

return NirFX
