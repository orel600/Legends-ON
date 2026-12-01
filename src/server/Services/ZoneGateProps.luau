--!strict
-- The entrance gates of the world zones (WorldZonesService.buildGate calls these). Nero 3, 1.12:
-- the gates were two plain pillars and a flat lintel; now each zone gets its own:
--   * Frostfang Peaks: stepped stone towers crowned with ice crystals, a pointed arch with an ice
--     keystone, snow on every ledge and icicles under the arch.
--   * Ember Wastes: clustered basalt columns veined with glowing cracks, braziers burning on top, a
--     jagged lintel with horn spikes and a great fire bowl between beast horns over the road.
-- Same footprint as before: pillar centres 11 studs from the middle (the opening stays 18 wide and the
-- road runs through it). Each returns the height for the zone's name sign. base = ground point turned by the zone's GateYaw; its front (-Z) faces the
-- meadow. Server only, anchored parts.

local TownProps = require(script.Parent.TownProps)

local part = TownProps.part
local cylinder = TownProps.cylinder
local C = Color3.fromRGB

local DECOR: TownProps.PartOpts = { decor = true }
local NC: TownProps.PartOpts = { decor = true, collide = false }
local WEDGE_NC: TownProps.PartOpts = { decor = true, collide = false, wedge = true }

local PILLAR_X = 11

local ZoneGateProps = {}

-- Stones of an arch on a circle (centre `center`, radius r) from angle a0 to a1 (degrees, 0 = +X).
local function arch(
	parent: Instance,
	center: CFrame,
	r: number,
	a0: number,
	a1: number,
	count: number,
	size: Vector3,
	color: (number) -> Color3,
	material: Enum.Material
): { CFrame }
	local out = {}
	for i = 0, count - 1 do
		local a = math.rad(a0 + (a1 - a0) * (i + 0.5) / count)
		local cf = center * CFrame.new(math.cos(a) * r, math.sin(a) * r, 0) * CFrame.Angles(0, 0, a - math.rad(90))
		part(parent, "ArchStone", size, cf, color(i), material, DECOR)
		table.insert(out, cf)
	end
	return out
end

-- ── Frostfang ──────────────────────────────────────────────────────────

local F_STONE = C(118, 128, 146)
local F_STONE_DARK = C(96, 104, 120)
local F_SNOW = C(242, 247, 252)
local F_ICE = C(160, 214, 246)
local F_ICE_DEEP = C(110, 176, 230)
local F_GLOW = C(170, 230, 255)

function ZoneGateProps.frost(m: Model, base: CFrame): number
	for _, side in { -1, 1 } do
		local p = base * CFrame.new(side * PILLAR_X, 0, 0)
		part(m, "Plinth", Vector3.new(6.4, 1.6, 6.4), p * CFrame.new(0, 0.8, 0), F_STONE_DARK, Enum.Material.Slate)
		-- three stepped blocks, a snow ledge on each step
		local y = 1.6
		for i, s in { Vector3.new(5, 6, 5), Vector3.new(4.4, 5.5, 4.4), Vector3.new(3.8, 4.5, 3.8) } do
			part(
				m,
				"Pillar",
				s,
				p * CFrame.new(0, y + s.Y / 2, 0),
				if i == 2 then F_STONE_DARK else F_STONE,
				Enum.Material.Slate
			)
			y += s.Y
			part(
				m,
				"Ledge",
				Vector3.new(s.X + 0.4, 0.35, s.Z + 0.4),
				p * CFrame.new(0, y + 0.1, 0),
				F_SNOW,
				Enum.Material.Snow,
				NC
			)
		end
		-- the ice crown: one tall crystal and two leaning ones
		local top = p * CFrame.new(0, y + 0.2, 0)
		local crystals = {
			{ Vector3.new(1.8, 7, 1.8), CFrame.new(0, 3.2, 0) * CFrame.Angles(0, 0.6, 0.06) },
			{ Vector3.new(1.3, 4.4, 1.3), CFrame.new(1.1, 1.8, 0.4) * CFrame.Angles(0.2, 0.3, -0.45) },
			{ Vector3.new(1.2, 3.8, 1.2), CFrame.new(-1, 1.5, -0.6) * CFrame.Angles(-0.25, 0.9, 0.5) },
		}
		for i, c in crystals do
			local crystal = part(
				m,
				"IceCrystal",
				c[1],
				top * c[2] * CFrame.Angles(0, math.rad(45), 0),
				if i == 1 then F_ICE else F_ICE_DEEP,
				Enum.Material.Ice,
				DECOR
			)
			if i == 1 then
				TownProps.nightGlow(crystal, F_GLOW)
			end
			part(
				m,
				"IceTip",
				Vector3.new(c[1].X * 0.7, c[1].X * 0.7, c[1].X * 0.7),
				top * c[2] * CFrame.new(0, c[1].Y / 2, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0),
				F_ICE,
				Enum.Material.Ice,
				NC
			)
		end
		-- a pale banner on the meadow face
		part(
			m,
			"Banner",
			Vector3.new(2.4, 6, 0.1),
			p * CFrame.new(0, 8.6, -2.8),
			C(200, 222, 240),
			Enum.Material.Fabric,
			NC
		)
		part(
			m,
			"BannerStripe",
			Vector3.new(0.5, 6, 0.12),
			p * CFrame.new(0, 8.6, -2.82),
			C(96, 140, 190),
			Enum.Material.Fabric,
			NC
		)
		part(
			m,
			"BannerTip",
			Vector3.new(2.4, 1.2, 0.1),
			p * CFrame.new(0, 5, -2.8) * CFrame.Angles(0, 0, math.rad(45)),
			C(200, 222, 240),
			Enum.Material.Fabric,
			NC
		)
	end
	-- the pointed arch: two arcs from centres either side of the middle meet at the keystone
	local springY = 13
	local c = 2
	local r = PILLAR_X - 2 + c -- starts at the pillars' inner faces
	local meet = math.deg(math.acos(c / r))
	local stone = function(i: number): Color3
		return if i % 2 == 0 then F_STONE else F_STONE_DARK
	end
	local right = arch(
		m,
		base * CFrame.new(-c, springY, 0),
		r,
		0,
		meet,
		5,
		Vector3.new(2.4, 2.8, 3.6),
		stone,
		Enum.Material.Slate
	)
	local left = arch(
		m,
		base * CFrame.new(c, springY, 0),
		r,
		180 - meet,
		180,
		5,
		Vector3.new(2.4, 2.8, 3.6),
		stone,
		Enum.Material.Slate
	)
	local apexY = springY + math.sin(math.rad(meet)) * r
	local key = base * CFrame.new(0, apexY + 0.4, 0) * CFrame.Angles(0, 0, math.rad(45))
	local keystone = part(m, "Keystone", Vector3.new(2.6, 2.6, 4), key, F_ICE, Enum.Material.Ice, DECOR)
	TownProps.nightGlow(keystone, F_GLOW)
	for _, cf in right do
		table.insert(left, cf)
	end
	-- snow along the arch's back
	for _, cf in left do
		part(m, "ArchSnow", Vector3.new(2.6, 0.4, 3.4), cf * CFrame.new(0, 1.55, 0), F_SNOW, Enum.Material.Snow, NC)
	end
	-- icicles hanging under the arch
	for i, x in { -6, -3.6, -1.2, 1.4, 3.8, 6.2 } do
		local len = 1.4 + (i % 3) * 0.9
		local h = springY + math.sqrt(math.max(0, r * r - (math.abs(x) + c) ^ 2)) - 1.4
		part(
			m,
			"Icicle",
			Vector3.new(0.45, len, 0.45),
			base * CFrame.new(x, h - len / 2, -1.2) * CFrame.Angles(math.pi, math.rad(45), 0),
			F_ICE,
			Enum.Material.Ice,
			WEDGE_NC
		)
	end
	-- the name sign hangs on two chains under the arch
	local signY = 14.8
	for k = -1, 1, 2 do
		local x = k * 6
		local under = springY + math.sqrt(r * r - (6 + c) ^ 2) - 1.2
		part(
			m,
			"SignChain",
			Vector3.new(0.2, under - signY - 1, 0.2),
			base * CFrame.new(x, (under + signY + 1) / 2, -2.2),
			C(70, 72, 80),
			Enum.Material.Metal,
			NC
		)
	end
	return signY
end

-- ── Ember ──────────────────────────────────────────────────────────────

local E_BASALT = C(48, 42, 42)
local E_BASALT_LIGHT = C(66, 58, 56)
local E_CRACK = C(255, 112, 36)
local E_IRON = C(54, 50, 52)

function ZoneGateProps.ember(m: Model, base: CFrame): number
	for _, side in { -1, 1 } do
		local p = base * CFrame.new(side * PILLAR_X, 0, 0)
		-- a cluster of basalt columns, the tallest holds the lintel
		local cols = {
			{ Vector3.new(0, 0, 0), 3.4, 19 },
			{ Vector3.new(side * 2.4, 0, 1.2), 2.4, 12 },
			{ Vector3.new(side * 1.6, 0, -2), 2.2, 9 },
			{ Vector3.new(-side * 1.4, 0, 1.9), 1.8, 6.5 },
		}
		for i, c in cols do
			local w, h = c[2], c[3]
			local cf = p * CFrame.new(c[1]) * CFrame.Angles(0, math.rad(30 * i), 0)
			part(
				m,
				"Column",
				Vector3.new(w, h, w),
				cf * CFrame.new(0, h / 2, 0),
				if i % 2 == 0 then E_BASALT_LIGHT else E_BASALT,
				Enum.Material.Basalt
			)
			-- glowing veins up the meadow-facing side
			if i <= 2 then
				part(
					m,
					"Vein",
					Vector3.new(0.25, h * 0.55, 0.06),
					cf * CFrame.new(w * 0.15, h * 0.4, -w / 2 - 0.02) * CFrame.Angles(0, 0, 0.12),
					E_CRACK,
					Enum.Material.Neon,
					NC
				)
			end
		end
		-- a brazier on the second column
		local b = p * CFrame.new(side * 2.4, 12, 1.2)
		cylinder(m, "Bowl", 1, 3, b * CFrame.new(0, 0.5, 0), E_IRON, Enum.Material.Metal, DECOR)
		local coals =
			part(m, "Coals", Vector3.new(2.1, 0.4, 2.1), b * CFrame.new(0, 1.1, 0), E_CRACK, Enum.Material.Neon, NC)
		local fire = Instance.new("Fire")
		fire.Size = 5
		fire.Heat = 9
		fire.Color = C(255, 140, 50)
		fire.SecondaryColor = C(255, 50, 20)
		fire.Parent = coals
		-- embers smouldering at the foot
		part(
			m,
			"EmberPool",
			Vector3.new(3.4, 0.08, 2.4),
			p * CFrame.new(-side * 0.6, 0.13, -3) * CFrame.Angles(0, 0.4, 0),
			E_CRACK,
			Enum.Material.Neon,
			NC
		)
	end
	-- the jagged lintel: three heavy blocks, a little out of line
	local lintel = {
		{ Vector3.new(-8, 20.2, 0), Vector3.new(10, 3.2, 4.2), -0.05 },
		{ Vector3.new(0, 20.8, 0.2), Vector3.new(8, 3.8, 4.6), 0.02 },
		{ Vector3.new(8, 20.3, -0.1), Vector3.new(10, 3, 4.2), 0.06 },
	}
	for i, l in lintel do
		part(
			m,
			"Lintel",
			l[2],
			base * CFrame.new(l[1]) * CFrame.Angles(0, 0, l[3]),
			if i == 2 then E_BASALT_LIGHT else E_BASALT,
			Enum.Material.Basalt,
			DECOR
		)
	end
	part(
		m,
		"LintelCrack",
		Vector3.new(14, 0.25, 0.06),
		base * CFrame.new(-1, 19.6, -2.32) * CFrame.Angles(0, 0, 0.03),
		E_CRACK,
		Enum.Material.Neon,
		NC
	)
	-- horn spikes along the top
	for i, x in { -12, -7, 7, 12 } do
		local lean = if x < 0 then 0.35 else -0.35
		part(
			m,
			"Spike",
			Vector3.new(1.1, 3.6 - (i % 2) * 0.8, 1.4),
			base * CFrame.new(x, 23.6, 0) * CFrame.Angles(0, 0, lean) * CFrame.Angles(0, math.rad(90), 0),
			E_BASALT_LIGHT,
			Enum.Material.Basalt,
			WEDGE_NC
		)
	end
	-- the great fire bowl over the road, between two beast horns (Studio 1.12: the bone skull read as
	-- a plain block): an iron bowl on a stepped basalt stand, heaped embers, flames, the gate's light
	local crown = base * CFrame.new(0, 22.7, 0)
	part(
		m,
		"BowlStand",
		Vector3.new(3.6, 1, 3.6),
		crown * CFrame.new(0, 0.5, 0),
		E_BASALT_LIGHT,
		Enum.Material.Basalt,
		DECOR
	)
	cylinder(m, "FireBowl", 1.6, 5.2, crown * CFrame.new(0, 1.8, 0), E_IRON, Enum.Material.Metal, DECOR)
	cylinder(m, "BowlRim", 0.4, 5.8, crown * CFrame.new(0, 2.7, 0), C(36, 32, 34), Enum.Material.Metal, NC)
	for k = 0, 3 do
		-- iron claws holding the bowl
		local a = k * math.pi / 2 + math.pi / 4
		part(
			m,
			"BowlClaw",
			Vector3.new(0.5, 2.4, 0.5),
			crown
				* CFrame.new(math.cos(a) * 2.7, 1.9, math.sin(a) * 2.7)
				* CFrame.Angles(math.sin(a) * 0.4, 0, -math.cos(a) * 0.4),
			E_IRON,
			Enum.Material.Metal,
			NC
		)
	end
	local heap =
		part(m, "Embers", Vector3.new(4.2, 0.6, 4.2), crown * CFrame.new(0, 2.85, 0), E_CRACK, Enum.Material.Neon, NC)
	for k = 0, 2 do
		local a = k * 2.1
		part(
			m,
			"Coal",
			Vector3.new(1, 0.7, 1),
			crown * CFrame.new(math.cos(a) * 1.1, 3.2, math.sin(a) * 1.1) * CFrame.Angles(0.3, a, 0.4),
			C(40, 30, 28),
			Enum.Material.Basalt,
			NC
		)
	end
	local fire = Instance.new("Fire")
	fire.Size = 8
	fire.Heat = 12
	fire.Color = C(255, 140, 50)
	fire.SecondaryColor = C(255, 50, 20)
	fire.Parent = heap
	TownProps.smoke(heap)
	TownProps.addLight(heap, 30, 2.6, C(255, 130, 60), true) -- one light per gate (phones)
	for k = -1, 1, 2 do
		-- beast horns either side of the bowl, sweeping out and up in two pieces
		local h1 = crown * CFrame.new(k * 4.4, 2.2, 0) * CFrame.Angles(0, 0, -k * 0.9)
		part(m, "Horn", Vector3.new(1.4, 4.4, 1.4), h1, C(70, 60, 54), Enum.Material.SmoothPlastic, DECOR)
		part(
			m,
			"HornTip",
			Vector3.new(0.9, 3.4, 0.9),
			h1 * CFrame.new(0, 3.4, 0) * CFrame.Angles(0, 0, k * 0.8),
			C(40, 34, 32),
			Enum.Material.SmoothPlastic,
			NC
		)
		-- chains hang from the lintel
		part(
			m,
			"Chain",
			Vector3.new(0.2, 4.4, 0.2),
			base * CFrame.new(k * 8.8, 16.4, -2.3),
			E_IRON,
			Enum.Material.Metal,
			NC
		)
	end
	return 17.2
end

return ZoneGateProps
