--!strict
-- World zones (WorldZonesConfig): new lands past the meadow, each with its own ground and props.
-- Server only. Builds everything once at start (all anchored, decor parts cast no shadow), then:
--   * sets the player attribute Zone = <zone Id> while you stand in a zone (TownService owns
--     "Town"/"Meadow" and leaves other values alone), and clears it when you walk out
--   * burns players standing in the Ember Wastes lava
-- The camps in these zones are ordinary WildConfig camps (WildService), so nothing here spawns creatures.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local WorldZonesConfig = require(ReplicatedStorage.Shared.Config.WorldZonesConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local HealthService = require(script.Parent.HealthService)
local RewardService = require(script.Parent.RewardService)
local TownProps = require(script.Parent.TownProps)

type Zone = WorldZonesConfig.Zone

local part = TownProps.part
local DECOR: TownProps.PartOpts = { decor = true }
local DECOR_NOCOLLIDE: TownProps.PartOpts = { decor = true, collide = false }
local C = Color3.fromRGB
local TOP = WorldZonesConfig.GroundTop
local Lava = WorldZonesConfig.Lava

local WorldZonesService = {}

local lavaFrames: { { cf: CFrame, half: Vector2 } } = {}

-- ── placement helpers ──────────────────────────────────────────────────

local function inZone(zone: Zone, x: number, z: number, margin: number): boolean
	return x >= zone.Min.X + margin
		and x <= zone.Max.X - margin
		and z >= zone.Min.Y + margin
		and z <= zone.Max.Y - margin
end

local function onLava(p: Vector3, pad: number): boolean
	for _, lava in lavaFrames do
		local o = lava.cf:PointToObjectSpace(Vector3.new(p.X, lava.cf.Position.Y, p.Z))
		if math.abs(o.X) <= lava.half.X + pad and math.abs(o.Z) <= lava.half.Y + pad then
			return true
		end
	end
	return false
end

-- Points a prop must keep clear of: the zone's camps and its gate.
local function blockers(zone: Zone): { Vector3 }
	local out = { zone.Gate }
	for _, camp in WildConfig.Camps do
		if inZone(zone, camp.Position.X, camp.Position.Z, 0) then
			table.insert(out, camp.Position)
		end
	end
	return out
end

-- A random free ground point in the zone (nil after a few misses: the prop is simply skipped).
local function freeSpot(zone: Zone, rng: Random, avoid: { Vector3 }, clear: number): Vector3?
	for _ = 1, 12 do
		local x = rng:NextNumber(zone.Min.X + 14, zone.Max.X - 14)
		local z = rng:NextNumber(zone.Min.Y + 14, zone.Max.Y - 14)
		local p = Vector3.new(x, TOP, z)
		local ok = not onLava(p, 4)
		if ok then
			for _, b in avoid do
				if (Vector3.new(b.X, TOP, b.Z) - p).Magnitude < clear then
					ok = false
					break
				end
			end
		end
		if ok then
			return p
		end
	end
	return nil
end

-- ── ground, cliffs, gate ───────────────────────────────────────────────

local function buildGround(parent: Instance, zone: Zone, rng: Random)
	local size = zone.Max - zone.Min
	local mid = (zone.Min + zone.Max) / 2
	local depth = WorldZonesConfig.GroundDepth
	part(
		parent,
		"Ground",
		Vector3.new(size.X, depth, size.Y),
		CFrame.new(mid.X, TOP - depth / 2, mid.Y),
		zone.Ground.Color,
		zone.Ground.Material
	)
	-- flat patches of a second material (ice / cracked lava) break up the floor
	local avoid = blockers(zone)
	for i = 1, 14 do
		local p = freeSpot(zone, rng, avoid, 34) -- off the camp clearings
		if p then
			local w = rng:NextNumber(14, 30)
			part(
				parent,
				`Patch{i}`,
				Vector3.new(0.1, w, w * rng:NextNumber(0.6, 1)),
				CFrame.new(p + Vector3.new(0, 0.03 + i * 0.004, 0)) -- overlapping patches never flicker
					* CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
					* CFrame.Angles(0, 0, math.rad(90)),
				zone.Ground.Patch,
				zone.Ground.PatchMaterial,
				{ decor = true, shape = Enum.PartType.Cylinder }
			)
		end
	end
end

-- Big tilted rocks along every side except the one that touches the meadow, with an invisible wall
-- behind them so nobody walks off the world.
local function buildCliffs(parent: Instance, zone: Zone, rng: Random)
	local step = WorldZonesConfig.CliffStep
	local h = WorldZonesConfig.CliffHeight
	local function edge(a: Vector3, b: Vector3, outward: Vector3)
		local length = (b - a).Magnitude
		local dir = (b - a).Unit
		local n = math.max(1, math.floor(length / step))
		for i = 0, n do
			local at = a + dir * (i * length / n) + outward * rng:NextNumber(-2, 4)
			local height = rng:NextNumber(h.Min, h.Max)
			local w = rng:NextNumber(step * 1.1, step * 1.7)
			local cf = CFrame.new(at + Vector3.new(0, height / 2 - 3, 0))
				* CFrame.Angles(
					rng:NextNumber(-0.15, 0.15),
					rng:NextNumber(0, math.pi * 2),
					rng:NextNumber(-0.15, 0.15)
				)
			part(parent, "Cliff", Vector3.new(w, height, w * 0.8), cf, zone.Cliff.Color, zone.Cliff.Material, DECOR)
			if zone.Cliff.Cap then
				part(
					parent,
					"CliffCap",
					Vector3.new(w * 0.85, 2, w * 0.65),
					cf * CFrame.new(0, height / 2, 0),
					zone.Cliff.Cap,
					Enum.Material.Snow,
					DECOR_NOCOLLIDE
				)
			end
		end
		local wall = part(
			parent,
			"EdgeWall",
			Vector3.new(length + 20, 80, 4),
			CFrame.lookAt((a + b) / 2 + outward * 8 + Vector3.new(0, 40, 0), (a + b) / 2 + Vector3.new(0, 40, 0)),
			C(0, 0, 0),
			nil,
			{ decor = true, transparency = 1 }
		)
		wall.CanQuery = false
	end
	local x0, x1, z0, z1 = zone.Min.X, zone.Max.X, zone.Min.Y, zone.Max.Y
	local sw, se = Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z0)
	local nw, ne = Vector3.new(x0, 0, z1), Vector3.new(x1, 0, z1)
	edge(nw, ne, Vector3.new(0, 0, 1)) -- north
	edge(sw, nw, Vector3.new(-1, 0, 0)) -- west
	if zone.OpenSide ~= "South" then
		edge(sw, se, Vector3.new(0, 0, -1))
	end
	if zone.OpenSide ~= "East" then
		edge(se, ne, Vector3.new(1, 0, 0))
	end
end

local function buildGate(parent: Instance, zone: Zone)
	local m = Instance.new("Model")
	m.Name = "Gate"
	m.Parent = parent
	local base = CFrame.new(zone.Gate) * CFrame.Angles(0, math.rad(zone.GateYaw), 0)
	local stone = zone.Cliff.Color
	for _, side in { -1, 1 } do
		part(m, "Pillar", Vector3.new(4, 18, 4), base * CFrame.new(side * 11, 9, 0), stone, zone.Cliff.Material)
		part(
			m,
			"PillarTop",
			Vector3.new(5, 1.5, 5),
			base * CFrame.new(side * 11, 18.75, 0),
			zone.Cliff.Cap or zone.Ground.Patch,
			zone.Cliff.Material,
			DECOR
		)
	end
	part(m, "Lintel", Vector3.new(28, 3, 4), base * CFrame.new(0, 19.5, 0), stone, zone.Cliff.Material, DECOR)
	TownProps.sign(m, base * CFrame.new(0, 15.5, -2.2), zone.Name, 16)
	m:SetAttribute("Label", zone.Name)
	m:SetAttribute("Kind", "Region")
	CollectionService:AddTag(m, "Landmark")
end

-- ── Frostfang Peaks props ──────────────────────────────────────────────

local PINE = { C(46, 86, 70), C(56, 98, 78), C(40, 74, 64) }
local SNOW = C(242, 247, 252)
local ICE = C(150, 210, 245)

local function pine(parent: Instance, ground: Vector3, rng: Random)
	local m = Instance.new("Model")
	m.Name = "Pine"
	m.Parent = parent
	local s = rng:NextNumber(0.8, 1.5)
	local cf = CFrame.new(ground) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	part(
		m,
		"Trunk",
		Vector3.new(1.2 * s, 5 * s, 1.2 * s),
		cf * CFrame.new(0, 2.5 * s, 0),
		C(74, 54, 42),
		Enum.Material.Wood
	)
	local green = PINE[rng:NextInteger(1, #PINE)]
	for i = 1, 3 do
		local w = (8.5 - i * 2.2) * s
		local y = (3 + i * 3) * s
		local tier = cf * CFrame.new(0, y, 0) * CFrame.Angles(0, math.rad(45 * i), 0)
		part(m, "Needles", Vector3.new(w, 3.4 * s, w), tier, green, Enum.Material.SmoothPlastic, DECOR)
		part(
			m,
			"Snow",
			Vector3.new(w * 0.8, 0.7 * s, w * 0.8),
			tier * CFrame.new(0, 1.9 * s, 0),
			SNOW,
			Enum.Material.Snow,
			DECOR_NOCOLLIDE
		)
	end
end

local function snowRock(parent: Instance, ground: Vector3, rng: Random, color: Color3, cap: Color3?)
	local s = rng:NextNumber(2.5, 7)
	local cf = CFrame.new(ground + Vector3.new(0, s * 0.35, 0))
		* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.4, 0.4))
	part(parent, "Rock", Vector3.new(s, s * 0.8, s * 1.1), cf, color, Enum.Material.Slate)
	if cap then
		part(
			parent,
			"RockCap",
			Vector3.new(s * 0.8, 0.6, s * 0.9),
			cf * CFrame.new(0, s * 0.42, 0),
			cap,
			Enum.Material.Snow,
			DECOR_NOCOLLIDE
		)
	end
end

local function crystalCluster(parent: Instance, ground: Vector3, rng: Random, color: Color3, glow: boolean)
	for i = 1, 3 do
		local h = rng:NextNumber(3, 9) * (if i == 1 then 1.3 else 1)
		local off = Vector3.new(rng:NextNumber(-1.6, 1.6), 0, rng:NextNumber(-1.6, 1.6))
		local p = part(
			parent,
			"Crystal",
			Vector3.new(h * 0.28, h, h * 0.28),
			CFrame.new(ground + off + Vector3.new(0, h * 0.4, 0))
				* CFrame.Angles(rng:NextNumber(-0.35, 0.35), rng:NextNumber(0, math.pi), rng:NextNumber(-0.35, 0.35)),
			color,
			Enum.Material.Glass,
			DECOR
		)
		p.Transparency = 0.15
		p.Reflectance = 0.15
		if glow and i == 1 then
			local light = Instance.new("PointLight")
			light.Range = 14
			light.Brightness = 1.2
			light.Color = color
			light.Shadows = false
			light.Parent = p
		end
	end
end

local function buildFrost(parent: Instance, zone: Zone, rng: Random)
	local avoid = blockers(zone)
	local clear = WorldZonesConfig.PropClear
	-- a frozen lake between the gate and the far camp
	local lake = Vector3.new(55, TOP, 350)
	part(
		parent,
		"FrozenLake",
		Vector3.new(0.3, 56, 40),
		CFrame.new(lake) * CFrame.Angles(0, 0, math.rad(90)),
		ICE,
		Enum.Material.Ice,
		{ shape = Enum.PartType.Cylinder }
	).Reflectance =
		0.2
	for _, off in
		{ Vector3.zero, Vector3.new(16, 0, 0), Vector3.new(-16, 0, 0), Vector3.new(0, 0, 10), Vector3.new(0, 0, -10) }
	do
		table.insert(avoid, lake + off) -- nothing grows on the ice
	end
	for _ = 1, zone.Props.Trees do
		local p = freeSpot(zone, rng, avoid, clear)
		if p then
			pine(parent, p, rng)
		end
	end
	for _ = 1, zone.Props.Rocks do
		local p = freeSpot(zone, rng, avoid, clear * 0.7)
		if p then
			snowRock(parent, p, rng, zone.Cliff.Color, SNOW)
		end
	end
	for i = 1, zone.Props.Crystals do
		local p = freeSpot(zone, rng, avoid, clear * 0.7)
		if p then
			crystalCluster(parent, p, rng, ICE, i % 4 == 0)
		end
	end
end

-- ── Ember Wastes props ─────────────────────────────────────────────────

local CHAR = C(34, 28, 28)
local EMBER = C(255, 120, 40)

local function deadTree(parent: Instance, ground: Vector3, rng: Random)
	local m = Instance.new("Model")
	m.Name = "BurntTree"
	m.Parent = parent
	local s = rng:NextNumber(0.9, 1.5)
	local cf = CFrame.new(ground) * CFrame.Angles(rng:NextNumber(-0.1, 0.1), rng:NextNumber(0, math.pi * 2), 0)
	local h = 9 * s
	part(m, "Trunk", Vector3.new(1.3 * s, h, 1.3 * s), cf * CFrame.new(0, h / 2, 0), CHAR, Enum.Material.Wood)
	for i = 1, 2 do
		local side = if i == 1 then 1 else -1
		part(
			m,
			"Branch",
			Vector3.new(0.6 * s, 4.5 * s, 0.6 * s),
			cf * CFrame.new(side * 1.2 * s, h * (0.55 + i * 0.12), 0) * CFrame.Angles(0, 0, math.rad(-side * 50)),
			CHAR,
			Enum.Material.Wood,
			DECOR
		)
	end
	-- a glowing ember crack near the base
	part(
		m,
		"Glow",
		Vector3.new(0.4 * s, 2 * s, 0.25),
		cf * CFrame.new(0, 1.2 * s, -0.6 * s),
		EMBER,
		Enum.Material.Neon,
		DECOR_NOCOLLIDE
	)
end

local function basaltPillars(parent: Instance, ground: Vector3, rng: Random, color: Color3)
	for _ = 1, rng:NextInteger(2, 4) do
		local h = rng:NextNumber(4, 14)
		local w = rng:NextNumber(2.2, 3.5)
		local off = Vector3.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3))
		part(
			parent,
			"Basalt",
			Vector3.new(h, w, w),
			CFrame.new(ground + off + Vector3.new(0, h / 2, 0))
				* CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
				* CFrame.Angles(0, 0, math.rad(90)),
			color,
			Enum.Material.Basalt,
			{ shape = Enum.PartType.Cylinder }
		)
	end
end

local function lavaRiver(parent: Instance, strip: WorldZonesConfig.LavaStrip)
	local cf = CFrame.new(strip.Center.X, TOP, strip.Center.Z) * CFrame.Angles(0, math.rad(strip.Yaw), 0)
	local lava = part(
		parent,
		"Lava",
		Vector3.new(strip.Size.X, 0.3, strip.Size.Y),
		cf * CFrame.new(0, 0.1, 0),
		Lava.Color,
		Enum.Material.Neon,
		DECOR_NOCOLLIDE
	)
	for _, side in { -1, 1 } do
		part(
			parent,
			"Crust",
			Vector3.new(strip.Size.X + 2, 0.6, 1.6),
			cf * CFrame.new(0, 0.2, side * (strip.Size.Y / 2 + 0.6)),
			CHAR,
			Enum.Material.Basalt,
			DECOR
		)
	end
	-- two glows per river (lights are costly on phones)
	for _, along in { -0.25, 0.25 } do
		local a = Instance.new("Attachment")
		a.Position = Vector3.new(strip.Size.X * along, 2, 0)
		a.Parent = lava
		local light = Instance.new("PointLight")
		light.Range = 22
		light.Brightness = 1.6
		light.Color = Lava.Glow
		light.Shadows = false
		light.Parent = a
	end
	table.insert(lavaFrames, { cf = cf, half = strip.Size / 2 })
end

local function smokeVent(parent: Instance, ground: Vector3, rng: Random)
	local rock = part(
		parent,
		"Vent",
		Vector3.new(4, 1.6, 4),
		CFrame.new(ground + Vector3.new(0, 0.7, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
		CHAR,
		Enum.Material.Basalt,
		DECOR
	)
	local smoke = Instance.new("Smoke")
	smoke.Color = C(70, 60, 58)
	smoke.Opacity = 0.18
	smoke.RiseVelocity = 6
	smoke.Size = 6
	smoke.Parent = rock
end

local function buildEmber(parent: Instance, zone: Zone, rng: Random)
	for _, strip in WorldZonesConfig.LavaStrips do
		lavaRiver(parent, strip)
	end
	local avoid = blockers(zone)
	local clear = WorldZonesConfig.PropClear
	for _ = 1, zone.Props.Trees do
		local p = freeSpot(zone, rng, avoid, clear)
		if p then
			deadTree(parent, p, rng)
		end
	end
	for _ = 1, zone.Props.Rocks do
		local p = freeSpot(zone, rng, avoid, clear)
		if p then
			basaltPillars(parent, p, rng, zone.Cliff.Color)
		end
	end
	for i = 1, zone.Props.Crystals do
		local p = freeSpot(zone, rng, avoid, clear * 0.7)
		if p then
			crystalCluster(parent, p, rng, EMBER, i % 4 == 0)
		end
	end
	for _ = 1, 6 do
		local p = freeSpot(zone, rng, avoid, clear)
		if p then
			smokeVent(parent, p, rng)
		end
	end
end

-- ── per-player checks ──────────────────────────────────────────────────

local lastWarn: { [Player]: number } = {}

local function tick()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and root and root:IsA("BasePart") then
			local p = root.Position
			local zone = WorldZones.zoneAt(p)
			local current = player:GetAttribute("Zone")
			if zone then
				if current ~= zone.Id then
					player:SetAttribute("Zone", zone.Id)
				end
			elseif WorldZones.isWorldZone(current) then
				player:SetAttribute("Zone", nil) -- back in the meadow: TownService sets "Meadow" next tick
			end
			if zone and zone.Kind == "Ember" and p.Y < Lava.RootHeight and onLava(p, 0) then
				HealthService.applyDamage(character, Lava.Damage, { lingering = true })
				local now = os.clock()
				if now - (lastWarn[player] or 0) > 3 then
					lastWarn[player] = now
					RewardService.notify(player, WorldZonesConfig.Text.Burning)
				end
			end
		end
	end
end

-- Invisible walls around the meadow's outer edge, with gaps where a zone opens onto it, so nobody
-- walks off the end of the world (the zones fence their own outer sides in buildCliffs).
local function buildMeadowFence(parent: Instance)
	local m = TownConfig.MeadowHalfSize
	local gaps: { [string]: { { number } } } = { North = {}, South = {}, East = {}, West = {} }
	for _, zone in WorldZonesConfig.Zones do
		if zone.OpenSide == "South" and math.abs(zone.Min.Y - m) < 1 then
			table.insert(gaps.North, { zone.Min.X, zone.Max.X })
		elseif zone.OpenSide == "East" and math.abs(zone.Max.X + m) < 1 then
			table.insert(gaps.West, { zone.Min.Y, zone.Max.Y })
		end
	end
	local function wall(from: Vector3, to: Vector3)
		local length = (to - from).Magnitude
		if length < 1 then
			return
		end
		local mid = (from + to) / 2 + Vector3.new(0, 40, 0)
		local w = part(
			parent,
			"EdgeWall",
			Vector3.new(length, 80, 4),
			CFrame.lookAt(mid, mid + (to - from).Unit) * CFrame.Angles(0, math.pi / 2, 0),
			C(0, 0, 0),
			nil,
			{ decor = true, transparency = 1 }
		)
		w.CanQuery = false
	end
	-- One side from a to b (a scalar running along it), minus its gaps.
	local function side(name: string, point: (t: number) -> Vector3)
		local list = gaps[name]
		table.sort(list, function(a, b)
			return a[1] < b[1]
		end)
		local t = -m
		for _, gap in list do
			wall(point(t), point(gap[1]))
			t = math.max(t, gap[2])
		end
		wall(point(t), point(m))
	end
	side("North", function(t: number): Vector3
		return Vector3.new(t, 0, m + 2)
	end)
	side("South", function(t: number): Vector3
		return Vector3.new(t, 0, -m - 2)
	end)
	side("East", function(t: number): Vector3
		return Vector3.new(m + 2, 0, t)
	end)
	side("West", function(t: number): Vector3
		return Vector3.new(-m - 2, 0, t)
	end)
end

function WorldZonesService.start()
	local folder = Instance.new("Folder")
	folder.Name = WorldZonesConfig.FolderName
	folder:SetAttribute("PerfSweep", true) -- phone perf sweep (WorldPerf, Grey 2's PR #9) covers it when merged
	folder.Parent = workspace
	buildMeadowFence(folder)
	for _, zone in WorldZonesConfig.Zones do
		local m = Instance.new("Folder")
		m.Name = zone.Id
		m.Parent = folder
		local rng = Random.new(zone.Props.Seed)
		if zone.Kind == "Ember" then
			buildEmber(m, zone, rng) -- lava first: ground patches and props keep off it
		end
		buildGround(m, zone, rng)
		buildCliffs(m, zone, rng)
		buildGate(m, zone)
		if zone.Kind == "Frost" then
			buildFrost(m, zone, rng)
		end
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		lastWarn[player] = nil
	end)
	task.spawn(function()
		while true do
			local ok, err = pcall(tick)
			if not ok then
				warn(`WorldZonesService tick failed: {err}`)
			end
			task.wait(WorldZonesConfig.CheckSeconds)
		end
	end)
	print(`World zones built ({#folder:GetDescendants()} instances)`)
end

return WorldZonesService
