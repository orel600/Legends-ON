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
local ZoneGateProps = require(script.Parent.ZoneGateProps)

type Zone = WorldZonesConfig.Zone

local part = TownProps.part
local DECOR: TownProps.PartOpts = { decor = true }
local DECOR_NOCOLLIDE: TownProps.PartOpts = { decor = true, collide = false }
local WEDGE: TownProps.PartOpts = { decor = true, collide = false, wedge = true }
local C = Color3.fromRGB
local TOP = WorldZonesConfig.GroundTop
local Lava = WorldZonesConfig.Lava
local Shapes = WorldZonesConfig.Shapes

local WorldZonesService = {}

local lavaFrames: { { cf: CFrame, half: Vector2 } } = {}
-- Shape-detail randoms come from their own generator, so the zones' old prop layout (positions from
-- `rng`) stays exactly as tested; it is reseeded per zone in start().
local detail = Random.new(1)
-- Cliff tier shapes (Noelle 6) have their own generator too, so `detail`'s draws stay as before.
local cliffRng = Random.new(2)
-- Burnt tree shapes (Noelle 7) too.
local treeRng = Random.new(3)
local wavePhase = Vector2.zero
local Tiers = Shapes.CliffTiers

-- ── placement helpers ──────────────────────────────────────────────────

-- A ridge: two wedges back to back along local X (length L), height H, base depth D; cf = base centre.
-- Two of them crossed make a pointed peak / pine tier that reads as a cone from every side.
local function ridge(
	parent: Instance,
	name: string,
	cf: CFrame,
	L: number,
	H: number,
	D: number,
	color: Color3,
	mat: Enum.Material
)
	part(parent, name, Vector3.new(L, H, D / 2), cf * CFrame.new(0, H / 2, -D / 4), color, mat, WEDGE)
	part(
		parent,
		name,
		Vector3.new(L, H, D / 2),
		cf * CFrame.new(0, H / 2, D / 4) * CFrame.Angles(0, math.pi, 0),
		color,
		mat,
		WEDGE
	)
end

local function crossed(
	parent: Instance,
	name: string,
	cf: CFrame,
	L: number,
	H: number,
	D: number,
	color: Color3,
	mat: Enum.Material
)
	ridge(parent, name, cf, L, H, D, color, mat)
	ridge(parent, name, cf * CFrame.Angles(0, math.pi / 2, 0), L, H, D, color, mat)
end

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
			local rolled = rng:NextNumber(h.Min, h.Max)
			local w = rng:NextNumber(step * 1.1, step * 1.7)
			local turn =
				CFrame.Angles(rng:NextNumber(-0.15, 0.15), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.15, 0.15))
			-- slow height wave along the edge (same value at a shared corner): massifs and saddles
			local t = at.X + at.Z
			local wave = 0.5
				+ 0.3 * math.sin(t / Tiers.Wave.Long + wavePhase.X)
				+ 0.2 * math.sin(t / Tiers.Wave.Short + wavePhase.Y)
			local height = (h.Min + (h.Max - h.Min) * wave) * Tiers.Wave.Mix + rolled * (1 - Tiers.Wave.Mix)
			local d = w * 0.8
			-- stacked tiers: share of the height, each narrower, turned, leaning back and set back outward
			local shares = Tiers.Share
			local count = if height >= Tiers.ThreeAbove then 3 else 2
			local total = 0
			for k = 1, count do
				total += shares[k]
			end
			local base = height - 3 -- the old single box: sunk 3 studs, so its top was height - 3 above ground
			local y = -3
			local tcf = CFrame.new(at) * turn
			local tw, td = w, d
			local top: CFrame
			for k = 1, count do
				local th = base * shares[k] / total * cliffRng:NextNumber(0.85, 1.15) + (if k == 1 then 3 else 0)
				if k > 1 then
					tw *= (1 - Tiers.Shrink) * cliffRng:NextNumber(0.92, 1.05)
					td *= (1 - Tiers.Shrink) * cliffRng:NextNumber(0.9, 1.05)
					local back = outward * (d * Tiers.Setback * cliffRng:NextNumber(0.6, 1.2))
					local side = dir * cliffRng:NextNumber(-0.12, 0.12) * w
					local _, yaw = tcf:ToEulerAnglesYXZ()
					tcf = CFrame.new(Vector3.new(tcf.Position.X, 0, tcf.Position.Z) + back + side)
						* CFrame.Angles(0, yaw + cliffRng:NextNumber(-Tiers.Turn, Tiers.Turn), 0)
						* CFrame.Angles(
							cliffRng:NextNumber(-Tiers.Lean, Tiers.Lean),
							0,
							cliffRng:NextNumber(-Tiers.Lean, Tiers.Lean)
						)
				end
				local overlap = if k > 1 then 5 else 0 -- sink into the tier below: no gap under a leaning tier
				local partCf = CFrame.new(tcf.Position.X, y - overlap + (th + overlap) / 2, tcf.Position.Z)
					* (tcf - tcf.Position)
				local shade = if k % 2 == 0 then Color3.new(1, 1, 1) else Color3.new()
				part(
					parent,
					"Cliff",
					Vector3.new(tw, th + overlap, td),
					partCf,
					zone.Cliff.Color:Lerp(shade, Tiers.Shade * (if k == 1 then 1.4 else 1)),
					zone.Cliff.Material,
					DECOR
				)
				y += th
				top = partCf * CFrame.new(0, (th + overlap) / 2, 0)
				if k < count then
					-- the ledge: snow on Frostfang, a dark seam on Ember (looks only)
					local lw, ld = tw * 0.98, td * 0.98 -- the tier top, a hair inside its faces (Studio 2.12: a wider lip stuck out of a tilted face)
					part(
						parent,
						"CliffLedge",
						Vector3.new(lw, Tiers.Ledge, ld),
						top * CFrame.new(0, Tiers.Ledge * 0.2, 0),
						zone.Cliff.Cap or zone.Cliff.Band or zone.Cliff.Color,
						if zone.Cliff.Cap then Enum.Material.Snow else zone.Cliff.Material,
						DECOR_NOCOLLIDE
					)
				end
			end
			-- a jagged ridge on top: the skyline reads as peaks, not a row of flat-topped boxes
			local T = Shapes.CliffTop
			local rh = detail:NextNumber(T.Height.Min, T.Height.Max)
			ridge(
				parent,
				"CliffTop",
				top * CFrame.new(0, -0.3, 0) * CFrame.Angles(0, if detail:NextNumber() < 0.5 then 0 else math.pi / 2, 0),
				tw * T.Length,
				rh,
				td * T.Depth,
				zone.Cliff.Cap or zone.Cliff.Color,
				if zone.Cliff.Cap then Enum.Material.Snow else zone.Cliff.Material
			)
			if zone.Cliff.Cap then
				part(
					parent,
					"CliffCap",
					Vector3.new(tw * 0.85, 2, td * 0.8),
					top,
					zone.Cliff.Cap,
					Enum.Material.Snow,
					DECOR_NOCOLLIDE
				)
			end
			-- A lower rock leaning in front, so the edge reads as a broken rock face, not a row of boxes.
			local sw = w * Shapes.CliffShoulder
			local sh = height * detail:NextNumber(0.3, 0.45)
			local scf = CFrame.new(at - outward * (w * 0.42) + Vector3.new(0, sh / 2 - 2.5 - sw * 0.3, 0)) -- sunk by its tilt: no air under a corner
				* CFrame.Angles(0, detail:NextNumber(0, math.pi * 2), 0)
				* CFrame.Angles(detail:NextNumber(0.12, 0.3), 0, detail:NextNumber(-0.2, 0.2))
			local shoulder = part(
				parent,
				"CliffShoulder",
				Vector3.new(sw * 1.3, sh, sw),
				scf,
				zone.Cliff.Color:Lerp(Color3.new(), 0.08),
				zone.Cliff.Material,
				DECOR_NOCOLLIDE -- looks only: the cliff behind it blocks the way, no pockets to get stuck in
			)
			if zone.Cliff.Cap then
				part(
					shoulder, -- child: removed with it (unburyProps)
					"CliffCap",
					Vector3.new(sw * 1.1, 1.2, sw * 0.8),
					scf * CFrame.new(0, sh / 2, 0),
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
	-- each zone has its own gate (ZoneGateProps, Nero 3); the name sign hangs under its arch
	local signY = if zone.Kind == "Frost" then ZoneGateProps.frost(m, base) else ZoneGateProps.ember(m, base)
	TownProps.sign(m, base * CFrame.new(0, signY, -2.2), zone.Name, 16)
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
	-- three pointed tiers (crossed ridges, Noelle 5: stacked boxes read as cubes), snow on the top one
	local P = Shapes.Pine
	for i = 1, 3 do
		local D = (P.Width - P.WidthStep * i) * s
		local h = (P.Height - P.HeightStep * i) * s
		local tier = cf * CFrame.new(0, (P.Base + P.Rise * (i - 1)) * s, 0) * CFrame.Angles(0, math.rad(30 * i), 0)
		crossed(m, "Needles", tier, D * P.Length, h, D, green, Enum.Material.SmoothPlastic)
		if i == 3 then
			local k = P.SnowShare
			crossed(
				m,
				"Snow",
				tier + Vector3.new(0, h * (1 - k) + 0.04, 0),
				D * P.Length + 0.15,
				h * k,
				D * k * 1.06,
				SNOW,
				Enum.Material.Snow
			)
		end
	end
end

-- A boulder: a wide base rock, a smaller turned rock on top (the snow sits on that one) and a couple
-- of loose chunks at its foot. One plain box read as a grey cube from every side.
-- Every piece is named Rock / RockCap so WorldDiscoveryService can clear them from landmark spots.
local function snowRock(parent: Instance, ground: Vector3, rng: Random, color: Color3, cap: Color3?)
	local s = rng:NextNumber(2.5, 7)
	local cf = CFrame.new(ground + Vector3.new(0, s * 0.28, 0))
		* CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.2, 0.2))
	-- the extra pieces are children of the base rock, so clearing it (WorldDiscoveryService) takes them too
	local base = part(parent, "Rock", Vector3.new(s * 1.15, s * 0.7, s), cf, color, Enum.Material.Slate)
	local topCf = cf
		* CFrame.new(detail:NextNumber(-0.12, 0.12) * s, s * 0.42, detail:NextNumber(-0.12, 0.12) * s)
		* CFrame.Angles(detail:NextNumber(-0.3, 0.3), math.rad(detail:NextNumber(30, 60)), detail:NextNumber(-0.3, 0.3))
	part(
		base,
		"Rock",
		Vector3.new(s * 0.75, s * 0.5, s * 0.7),
		topCf,
		color:Lerp(Color3.new(1, 1, 1), 0.06),
		Enum.Material.Slate
	)
	if cap then
		part(
			base,
			"RockCap",
			Vector3.new(s * 0.62, 0.5, s * 0.58),
			topCf * CFrame.new(0, s * 0.25, 0),
			cap,
			Enum.Material.Snow,
			DECOR_NOCOLLIDE
		)
	end
	for _ = 1, Shapes.RockChunks do
		local c = s * detail:NextNumber(0.25, 0.4)
		local a = detail:NextNumber(0, math.pi * 2)
		local at = ground + Vector3.new(math.cos(a), 0, math.sin(a)) * (s * 0.62 + c * 0.2)
		part(
			base,
			"Rock",
			Vector3.new(c * 1.2, c * 0.75, c),
			CFrame.new(at + Vector3.new(0, c * 0.05, 0))
				* CFrame.Angles(
					detail:NextNumber(-0.2, 0.2),
					detail:NextNumber(0, math.pi * 2),
					detail:NextNumber(-0.2, 0.2)
				),
			color:Lerp(Color3.new(), 0.1),
			Enum.Material.Slate,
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
		-- the point: a cube stood on its corner on top of the shard (a flat-topped box read as a slab)
		local t = h * 0.28 * Shapes.CrystalTip
		-- (child of the shard, so it is cleared with it; solid Ice: glass on glass is the dearest on phones)
		part(
			p,
			"Crystal",
			Vector3.new(t, t, t),
			p.CFrame * CFrame.new(0, h / 2, 0) * CFrame.Angles(math.rad(35.26), 0, math.rad(45)),
			color:Lerp(Color3.new(1, 1, 1), 0.2),
			Enum.Material.Ice,
			DECOR_NOCOLLIDE
		)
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

-- A burnt tree (Noelle 7, 2.12 audit: the old one was a box with two sticks): a tapering, slightly
-- bent trunk in three pieces, root flares, three or four forked branches reaching up, a snapped top
-- and ember glow in the bark. Shape draws come from treeRng, so `rng` (prop positions) and
-- `detail` keep their old sequences.
local function deadTree(parent: Instance, ground: Vector3, rng: Random)
	local m = Instance.new("Model")
	m.Name = "BurntTree"
	m.Parent = parent
	local s = rng:NextNumber(0.9, 1.5)
	local cf = CFrame.new(ground) * CFrame.Angles(rng:NextNumber(-0.1, 0.1), rng:NextNumber(0, math.pi * 2), 0)
	local r = treeRng
	-- root flares: wedges sloping down from the trunk foot
	local roots = 3
	for i = 1, roots do
		local a = (i / roots) * math.pi * 2 + r:NextNumber(-0.3, 0.3)
		local len = r:NextNumber(2, 3) * s
		local h = r:NextNumber(1.2, 1.8) * s
		part(
			m,
			"Root",
			Vector3.new(0.8 * s, h, len),
			cf * CFrame.Angles(0, a, 0) * CFrame.new(0, h / 2 - 0.1, -len / 2 - 0.3 * s), -- tall face (+Z) at the trunk
			CHAR,
			Enum.Material.Wood,
			WEDGE
		)
	end
	-- trunk: three pieces, each thinner, each joint leaning a little further the same way
	local lean = r:NextNumber(0.03, 0.08) -- per joint: about 5-14 degrees over the whole trunk
	local at = cf
	local width = 1.6 * s
	local tops: { CFrame } = {}
	local foot, footWidth = cf, width
	for k = 1, 3 do
		local h = (if k == 3 then 2.6 else 3.4) * s
		local piece = at * CFrame.Angles(0, 0, lean) * CFrame.Angles(0, r:NextNumber(0, 1.2), 0)
		-- only the foot blocks you and casts the shadow; the upper pieces are cheap decor
		part(
			m,
			"Trunk",
			Vector3.new(width, h, width),
			piece * CFrame.new(0, h / 2, 0),
			CHAR,
			Enum.Material.Wood,
			if k == 1 then nil else DECOR_NOCOLLIDE
		)
		if k == 1 then
			foot = piece
			footWidth = width
		end
		at = piece * CFrame.new(0, h - 0.15 * s, 0)
		table.insert(tops, at)
		width *= 0.8
	end
	-- snapped top: a sharp wedge splinter
	part(
		m,
		"Splinter",
		Vector3.new(width, 1.4 * s, width),
		at * CFrame.new(0, 0.7 * s, 0) * CFrame.Angles(0, r:NextNumber(0, math.pi * 2), 0),
		CHAR,
		Enum.Material.Wood,
		WEDGE
	)
	-- forked branches from the upper two joints, reaching up and out
	local branches = r:NextInteger(3, 4)
	for i = 1, branches do
		local from = tops[if i % 2 == 0 then 2 else 3] -- the two upper joints, alternating
		local yaw = (i / branches) * math.pi * 2 + r:NextNumber(-0.4, 0.4)
		local up = math.rad(r:NextNumber(35, 60))
		local len = r:NextNumber(2.6, 4) * s
		local thick = 0.5 * s
		local dir = from * CFrame.Angles(0, yaw, 0) * CFrame.Angles(up, 0, 0) -- +X turn tips -Z upward
		local b = dir * CFrame.new(0, 0, -len / 2)
		part(m, "Branch", Vector3.new(thick, thick, len), b, CHAR, Enum.Material.Wood, DECOR_NOCOLLIDE)
		-- a twig forking off every other branch end, bending further up
		if i % 2 == 1 then
			continue
		end
		local tipAt = dir * CFrame.new(0, 0, -len + 0.2)
		local twig = r:NextNumber(1.2, 2) * s
		local fork = tipAt
			* CFrame.Angles(0, r:NextNumber(-0.6, 0.6), 0)
			* CFrame.Angles(math.rad(r:NextNumber(15, 35)), 0, 0)
		part(
			m,
			"Twig",
			Vector3.new(thick * 0.6, thick * 0.6, twig),
			fork * CFrame.new(0, 0, -twig / 2),
			CHAR,
			Enum.Material.Wood,
			DECOR_NOCOLLIDE
		)
	end
	-- ember glow living in the bark: one thin seam on a face of the trunk foot (its own frame, so it
	-- sits on the bark whatever the lean and turn)
	local face = r:NextInteger(0, 3) * math.pi / 2
	part(
		m,
		"Glow",
		Vector3.new(0.3 * s, r:NextNumber(1.4, 2.2) * s, 0.2),
		foot
			* CFrame.Angles(0, face, 0)
			* CFrame.new(0, 1.6 * s, -footWidth / 2 - 0.05)
			* CFrame.Angles(0, 0, r:NextNumber(-0.3, 0.3)),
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

-- A river is short overlapping pieces that turn a little and change width, with round pools at the
-- joins, loose dark rocks along the banks and a few cooled plates drifting on it. One flat neon
-- rectangle with two straight bars read as a placeholder (Noelle 4). The burn box is unchanged
-- (lavaFrames), and the glow never reaches past it.
local function lavaRiver(parent: Instance, strip: WorldZonesConfig.LavaStrip)
	local cf = CFrame.new(strip.Center.X, TOP, strip.Center.Z) * CFrame.Angles(0, math.rad(strip.Yaw), 0)
	local L = Shapes.Lava
	local length, width = strip.Size.X, strip.Size.Y
	local n = math.max(2, math.ceil(length / L.SegmentLength))
	local reach = length / 2 - width * L.WidthMax / 2 -- the end pools stay inside the burn box
	local points: { { p: Vector3, w: number } } = {}
	for i = 0, n do
		local drift = if i == 0 or i == n then 0 else detail:NextNumber(-L.Meander, L.Meander)
		table.insert(points, {
			p = Vector3.new(-reach + i * (2 * reach / n), 0, drift),
			-- never past the burn box: glowing lava that does not burn would feel broken
			w = math.min(width * detail:NextNumber(L.WidthMin, L.WidthMax), width - 2 * math.abs(drift)),
		})
	end
	local pieces: { BasePart } = {}
	for i = 1, n do
		local a, b = points[i], points[i + 1]
		local dir = b.p - a.p
		local mid = (a.p + b.p) / 2
		local w = math.min(a.w, b.w)
		local piece = part(
			parent,
			"Lava",
			Vector3.new(dir.Magnitude + 0.2, 0.3, w),
			cf * CFrame.new(mid + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, math.atan2(-dir.Z, dir.X), 0),
			Lava.Color,
			Enum.Material.Neon,
			DECOR_NOCOLLIDE
		)
		table.insert(pieces, piece)
		-- the dark bed under it shows as a rim that follows every bend
		part(
			parent,
			"Crust",
			Vector3.new(dir.Magnitude + 0.2, 0.3, width + L.Rim * 2), -- covers the whole burn box
			cf * CFrame.new(mid + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, math.atan2(-dir.Z, dir.X), 0),
			CHAR,
			Enum.Material.Basalt,
			DECOR_NOCOLLIDE
		)
		-- bank rocks, both sides, spread along the piece
		for _, side in { -1, 1 } do
			for k = 1, L.BankRocks do
				local along = (k - 0.5) / L.BankRocks - 0.5 + detail:NextNumber(-0.15, 0.15)
				local at = mid
					+ dir * along
					+ Vector3.new(0, 0, side * (width / 2 + L.Rim + detail:NextNumber(-0.3, 0.4)))
				local r = detail:NextNumber(1.2, 2.2)
				part(
					parent,
					"Crust",
					Vector3.new(r * 1.3, r * detail:NextNumber(0.6, 0.9), r),
					cf
						* CFrame.new(at + Vector3.new(0, r * 0.15, 0))
						* CFrame.Angles(
							detail:NextNumber(-0.25, 0.25),
							detail:NextNumber(0, math.pi * 2),
							detail:NextNumber(-0.25, 0.25)
						),
					if detail:NextNumber() < 0.5 then CHAR else CHAR:Lerp(Color3.new(), 0.3),
					Enum.Material.Basalt,
					DECOR_NOCOLLIDE
				)
			end
		end
	end
	for _, pt in points do
		local disc = CFrame.Angles(0, 0, math.rad(90))
		part(
			parent,
			"Lava",
			Vector3.new(0.3, pt.w, pt.w),
			cf * CFrame.new(pt.p + Vector3.new(0, 0.1, 0)) * disc,
			Lava.Color,
			Enum.Material.Neon,
			{ decor = true, collide = false, shape = Enum.PartType.Cylinder }
		)
		local rim = width + L.Rim * 2
		part(
			parent,
			"Crust",
			Vector3.new(0.3, rim, rim),
			cf * CFrame.new(pt.p + Vector3.new(0, 0.03, 0)) * disc,
			CHAR,
			Enum.Material.Basalt,
			{ decor = true, collide = false, shape = Enum.PartType.Cylinder }
		)
	end
	for _ = 1, L.CrustPlates do
		local x = detail:NextNumber(-reach * 0.8, reach * 0.8)
		part(
			parent,
			"Crust",
			Vector3.new(detail:NextNumber(1.6, 3.2), 0.3, detail:NextNumber(1.2, 2.2)),
			cf
				* CFrame.new(x, 0.3, detail:NextNumber(-width * 0.15, width * 0.15))
				* CFrame.Angles(0, detail:NextNumber(0, math.pi), 0),
			CHAR,
			Enum.Material.Basalt,
			DECOR_NOCOLLIDE
		)
	end
	-- two glows per river (lights are costly on phones)
	for _, along in { 0.25, 0.75 } do
		local a = Instance.new("Attachment")
		a.Position = Vector3.new(0, 2, 0)
		a.Parent = pieces[math.clamp(math.ceil(#pieces * along), 1, #pieces)]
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
				HealthService.applyDamage(character, Lava.Damage, { lingering = true, guardable = false })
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
	-- the extra grass south of the meadow (TownConfig.Ground.South: the gate road, the crossroads, the
	-- south loop of the world roads) is walkable too: open the south side there and fence it round
	local south = TownConfig.Ground.South
	local sx0, sx1 = south.Center.X - south.Size.X / 2, south.Center.X + south.Size.X / 2
	local sz = south.Center.Y - south.Size.Y / 2
	table.insert(gaps.South, { sx0, sx1 })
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
	wall(Vector3.new(sx0 - 2, 0, -m - 2), Vector3.new(sx0 - 2, 0, sz - 2))
	wall(Vector3.new(sx0 - 2, 0, sz - 2), Vector3.new(sx1 + 2, 0, sz - 2))
	wall(Vector3.new(sx1 + 2, 0, sz - 2), Vector3.new(sx1 + 2, 0, -m - 2))
	side("East", function(t: number): Vector3
		return Vector3.new(m + 2, 0, t)
	end)
	side("West", function(t: number): Vector3
		return Vector3.new(-m - 2, 0, t)
	end)
end

-- Cliff shoulders reach into the zone; drop any that would swallow a tree, rock or crystal.
local PROPS = { Pine = true, BurntTree = true, Rock = true, Crystal = true, Basalt = true, Vent = true }
local function unburyProps(zoneFolder: Instance)
	local spots: { Vector3 } = {}
	for _, child in zoneFolder:GetChildren() do
		if PROPS[child.Name] then
			if child:IsA("Model") then
				table.insert(spots, child:GetPivot().Position)
			elseif child:IsA("BasePart") then
				table.insert(spots, child.Position)
			end
		end
	end
	for _, child in zoneFolder:GetChildren() do
		if child.Name == "CliffShoulder" and child:IsA("BasePart") then
			local reach = math.max(child.Size.X, child.Size.Z) * 0.5 + 1
			for _, p in spots do
				if Vector3.new(p.X - child.Position.X, 0, p.Z - child.Position.Z).Magnitude < reach then
					child:Destroy()
					break
				end
			end
		end
	end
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
		detail = Random.new(zone.Props.Seed + 7919)
		cliffRng = Random.new(zone.Props.Seed + 4241)
		treeRng = Random.new(zone.Props.Seed + 6151)
		wavePhase = Vector2.new(cliffRng:NextNumber(0, math.pi * 2), cliffRng:NextNumber(0, math.pi * 2))
		if zone.Kind == "Ember" then
			buildEmber(m, zone, rng) -- lava first: ground patches and props keep off it
		end
		buildGround(m, zone, rng)
		buildCliffs(m, zone, rng)
		buildGate(m, zone)
		if zone.Kind == "Frost" then
			buildFrost(m, zone, rng)
		end
		unburyProps(m)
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
