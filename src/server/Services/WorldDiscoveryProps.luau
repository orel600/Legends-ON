--!strict
-- Builders for WorldDiscoveryService (WorldDiscoveryConfig): the three big landmarks (Watcher's Tower,
-- the Frozen Titan, the Ashen Forge), waystones, chests, lore stones and the small secret sets.
-- Server only. Everything is anchored; decor pieces cast no shadow. Low-poly blocks in the game's style.

local TownProps = require(script.Parent.TownProps)

local part = TownProps.part
local C = Color3.fromRGB
local DECOR: TownProps.PartOpts = { decor = true }
local DECOR_NOCOLLIDE: TownProps.PartOpts = { decor = true, collide = false }

local WorldDiscoveryProps = {}

-- A block from point a to point b (its long side is Z).
local function beam(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	thick: Vector2,
	color: Color3,
	material: Enum.Material,
	opts: TownProps.PartOpts?
): BasePart
	local length = (b - a).Magnitude
	return part(
		parent,
		name,
		Vector3.new(thick.X, thick.Y, length),
		CFrame.lookAt((a + b) / 2, b),
		color,
		material,
		opts
	)
end

local function light(parent: BasePart, range: number, brightness: number, color: Color3)
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color
	l.Shadows = false
	l.Parent = parent
end

local function fire(parent: BasePart, size: number, color: Color3, secondary: Color3)
	local f = Instance.new("Fire")
	f.Size = size
	f.Heat = 9
	f.Color = color
	f.SecondaryColor = secondary
	f.Parent = parent
end

local function smoke(parent: BasePart, color: Color3, size: number, rise: number, opacity: number)
	local s = Instance.new("Smoke")
	s.Color = color
	s.Size = size
	s.RiseVelocity = rise
	s.Opacity = opacity
	s.Parent = parent
end

local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- Night glow: the client (WorldLife) turns parts tagged NightGlow to Neon after dark.
local function nightGlow(p: BasePart)
	p:SetAttribute("NightGlow", true)
	p:AddTag("NightGlow")
end

-- ── waystone ───────────────────────────────────────────────────────────

local STONE = C(118, 116, 128)
local STONE_DARK = C(84, 82, 94)
local RUNE = C(120, 220, 255)

-- Returns the stone part (the travel prompt goes on it).
function WorldDiscoveryProps.waystone(parent: Instance, ground: Vector3, yaw: number): (Model, BasePart)
	local m = model(parent, "Waystone")
	local base = CFrame.new(ground) * CFrame.Angles(0, math.rad(yaw), 0)
	part(m, "Plinth", Vector3.new(8, 1, 8), base * CFrame.new(0, 0.5, 0), STONE_DARK, Enum.Material.Slate)
	part(m, "Step", Vector3.new(6, 0.8, 6), base * CFrame.new(0, 1.4, 0), STONE, Enum.Material.Slate, DECOR)
	local stone = part(m, "Stone", Vector3.new(3, 9, 2.2), base * CFrame.new(0, 6.3, 0), STONE, Enum.Material.Slate)
	part(
		m,
		"Cap",
		Vector3.new(2.2, 2.2, 1.8),
		base * CFrame.new(0, 11.3, 0) * CFrame.Angles(0, 0, math.rad(45)),
		STONE_DARK,
		Enum.Material.Slate,
		DECOR
	)
	-- runes down the front and back: a column of small glyphs (a stem and a slanted tick each), painted
	-- by day and glowing after dark (NightGlow). Zora 2 (Nir's phone video 2.12): one long neon bar with
	-- two crossbars read as a glowing sword outline / a glitch up close.
	for _, z in { -1.12, 1.12 } do
		for i = 0, 3 do
			local y = 4.1 + i * 1.45
			local side = if i % 2 == 0 then 1 else -1
			nightGlow(
				part(
					m,
					"Rune",
					Vector3.new(0.26, 0.95, 0.1),
					base * CFrame.new(0, y, z),
					RUNE,
					Enum.Material.SmoothPlastic,
					DECOR_NOCOLLIDE
				)
			)
			nightGlow(
				part(
					m,
					"Rune",
					Vector3.new(0.62, 0.2, 0.1),
					base * CFrame.new(side * 0.32, y + 0.18, z) * CFrame.Angles(0, 0, math.rad(side * 35)),
					RUNE,
					Enum.Material.SmoothPlastic,
					DECOR_NOCOLLIDE
				)
			)
		end
	end
	-- a floating crystal above the cap (WorldLife bobs and spins it on the client)
	local crystal = part(
		m,
		"Crystal",
		Vector3.new(1.4, 2.6, 1.4),
		base * CFrame.new(0, 14.2, 0) * CFrame.Angles(0, math.rad(45), 0),
		RUNE,
		Enum.Material.Neon,
		DECOR_NOCOLLIDE
	)
	crystal:AddTag("WaystoneCrystal")
	m.PrimaryPart = stone
	return m, stone
end

-- ── chests ─────────────────────────────────────────────────────────────

local WOOD = C(112, 72, 42)
local WOOD_DARK = C(78, 50, 30)
local GOLD = C(232, 186, 70)
local IRON = C(70, 70, 78)

-- A chest; the lid is its own part named "Lid" (the client swings it open locally).
-- kind "Secret" = gold trim and sparkles; "Cache" = plain supply box.
function WorldDiscoveryProps.chest(parent: Instance, ground: Vector3, yaw: number, kind: "Secret" | "Cache"): Model
	local m = model(parent, if kind == "Secret" then "SecretChest" else "SupplyCache")
	local s = if kind == "Secret" then 1.25 else 1
	local trim = if kind == "Secret" then GOLD else IRON
	local cf = CFrame.new(ground) * CFrame.Angles(0, math.rad(yaw), 0)
	local body =
		part(m, "Body", Vector3.new(3.2, 2, 2.1) * s, cf * CFrame.new(0, 1 * s, 0), WOOD, Enum.Material.WoodPlanks)
	for _, x in { -1.1, 1.1 } do
		part(
			m,
			"Band",
			Vector3.new(0.3, 2.05, 2.15) * s,
			cf * CFrame.new(x * s, 1 * s, 0),
			trim,
			Enum.Material.Metal,
			DECOR
		)
	end
	local lid = part(
		m,
		"Lid",
		Vector3.new(3.3, 0.8, 2.2) * s,
		cf * CFrame.new(0, 2.4 * s, 0),
		WOOD_DARK,
		Enum.Material.WoodPlanks,
		DECOR
	)
	part(
		m,
		"Lock",
		Vector3.new(0.5, 0.6, 0.15) * s,
		cf * CFrame.new(0, 2 * s, -1.1 * s),
		trim,
		Enum.Material.Metal,
		DECOR
	)
	-- the lid's hinge (back edge), for the client to swing around
	lid:SetAttribute("HingeZ", 1.1 * s)
	if kind == "Secret" then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Name = "Sparkle"
		sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkle.Color = ColorSequence.new(GOLD)
		sparkle.LightEmission = 1
		sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
		sparkle.Lifetime = NumberRange.new(0.8, 1.4)
		sparkle.Rate = 5
		sparkle.Speed = NumberRange.new(1, 2)
		sparkle.SpreadAngle = Vector2.new(60, 60)
		sparkle.Parent = lid
	end
	m.PrimaryPart = body
	return m
end

-- ── lore stone ─────────────────────────────────────────────────────────

function WorldDiscoveryProps.loreStone(parent: Instance, ground: Vector3, yaw: number): (Model, BasePart)
	local m = model(parent, "LoreStone")
	local cf = CFrame.new(ground) * CFrame.Angles(0, math.rad(yaw), 0)
	part(m, "Base", Vector3.new(5, 1, 3), cf * CFrame.new(0, 0.5, 0), STONE_DARK, Enum.Material.Slate)
	local slab = part(
		m,
		"Slab",
		Vector3.new(4, 5, 1),
		cf * CFrame.new(0, 3.4, 0) * CFrame.Angles(math.rad(-12), 0, 0),
		C(150, 146, 136),
		Enum.Material.Slate
	)
	-- carved runes, gold-painted by day and glowing after dark (NightGlow). Zora 2: four neon bars read as
	-- glitch streaks (Nir's video), then six flat stripes read as plain lines, and the back you arrive
	-- at was blank (Asta's run 2.12). Now three rows of small glyphs (a stem and a slanted tick each, like
	-- the waystone's) on both faces.
	for _, face in { -0.51, 0.51 } do
		for row = 0, 2 do
			for col = 0, 2 do
				local x = (col - 1) * 1.05 + (if row == 1 then 0.2 else 0)
				local y = 1.25 - row * 1.2
				local side = if (row + col) % 2 == 0 then 1 else -1
				local tickY = if (row * 2 + col) % 3 == 0 then 0.2 else -0.05
				nightGlow(
					part(
						m,
						"Rune",
						Vector3.new(0.14, 0.7, 0.06),
						slab.CFrame * CFrame.new(x, y, face),
						C(206, 172, 108),
						Enum.Material.SmoothPlastic,
						DECOR_NOCOLLIDE
					)
				)
				nightGlow(
					part(
						m,
						"Rune",
						Vector3.new(0.4, 0.12, 0.06),
						slab.CFrame
							* CFrame.new(x + side * 0.17, y + tickY, face)
							* CFrame.Angles(0, 0, math.rad(side * 35)),
						C(206, 172, 108),
						Enum.Material.SmoothPlastic,
						DECOR_NOCOLLIDE
					)
				)
			end
		end
	end
	m.PrimaryPart = slab
	return m, slab
end

-- ── Watcher's Tower (meadow) ───────────────────────────────────────────
-- A ruined round tower with a fire that never goes out. A stair of 1-stud steps (no jumping: the game
-- has no jump) spirals once around the outside to a
-- gap in the wall at the broken top floor (the Watcher's Stash secret sits there).

local TOWER_STONE = { C(150, 144, 132), C(138, 132, 122), C(160, 154, 140) }
local MOSS = C(92, 120, 70)

function WorldDiscoveryProps.tower(parent: Instance, center: Vector3, rng: Random): Model
	local m = model(parent, "WatchersTower")
	local radius = 10
	local segments = 16
	local floorTop = 21.5
	local stepRise = 1 -- walkable without jumping (like the town wall stairs)
	local stepCount = 21
	local doorAngle = 0 -- front (-Z)
	local firstStep = doorAngle + 0.7
	local stepTurn = 0.3
	local lastStepAngle = firstStep + stepTurn * (stepCount - 1)
	local entry = math.floor((lastStepAngle + stepTurn) / (2 * math.pi / segments) + 0.5) % segments
	local base = CFrame.new(center)
	local segW = 2 * math.pi * (radius + 1.4) / segments * 1.08
	for i = 0, segments - 1 do
		local a = i * 2 * math.pi / segments
		local h = rng:NextNumber(26, 36)
		if i == entry then
			h = floorTop - 0.5 -- the broken gap you climb in through
		elseif (i + 3) % 7 == 0 then
			h = rng:NextNumber(20, 24) -- a few broken crowns
		end
		local color = TOWER_STONE[rng:NextInteger(1, #TOWER_STONE)]
		local seg = base * CFrame.Angles(0, -a, 0)
		if i == 0 then
			-- the doorway: wall only above the arch
			part(
				m,
				"Wall",
				Vector3.new(segW, h - 10, 2.8),
				seg * CFrame.new(0, 10 + (h - 10) / 2, -radius),
				color,
				Enum.Material.Cobblestone
			)
		else
			part(
				m,
				"Wall",
				Vector3.new(segW, h, 2.8),
				seg * CFrame.new(0, h / 2, -radius),
				color,
				Enum.Material.Cobblestone
			)
		end
		if rng:NextNumber() < 0.45 then
			part(
				m,
				"Moss",
				Vector3.new(segW * 0.9, rng:NextNumber(2, 5), 0.3),
				seg * CFrame.new(0, rng:NextNumber(1, 3), -radius - 1.5),
				MOSS,
				Enum.Material.Grass,
				DECOR_NOCOLLIDE
			)
		end
	end
	-- ground floor, top floor (with a hole: it is a ruin), the fire bowl
	part(
		m,
		"GroundFloor",
		Vector3.new(radius * 2, 0.4, radius * 2),
		base * CFrame.new(0, 0.3, 0),
		C(96, 90, 84),
		Enum.Material.Cobblestone,
		DECOR
	)
	part(
		m,
		"TopFloor",
		Vector3.new(radius * 2 - 1, 1, radius * 1.2),
		base * CFrame.new(0, floorTop - 0.5, radius * 0.38),
		C(120, 96, 70),
		Enum.Material.WoodPlanks
	)
	part(
		m,
		"TopFloor",
		Vector3.new(radius * 1.1, 1, radius * 0.9),
		base * CFrame.new(radius * 0.4, floorTop - 0.5, -radius * 0.5),
		C(120, 96, 70),
		Enum.Material.WoodPlanks
	)
	-- Nir 4.12: the fire stood right inside the broken gap and blocked the way in. It now burns on the
	-- far side of the top floor, straight across from the gap, so the gap -> chest lane stays clear.
	local entryAngle = entry * 2 * math.pi / segments
	local acrossFromGap = Vector3.new(-math.sin(entryAngle), 0, math.cos(entryAngle)) * radius * 0.55
	local bowl = part(
		m,
		"FireBowl",
		Vector3.new(3.4, 1.6, 3.4),
		base * CFrame.new(acrossFromGap.X, floorTop + 0.8, acrossFromGap.Z),
		IRON,
		Enum.Material.Metal
	)
	local flame = part(
		m,
		"Flame",
		Vector3.new(1, 1, 1),
		bowl.CFrame * CFrame.new(0, 1.2, 0),
		C(255, 150, 60),
		Enum.Material.Neon,
		{ decor = true, collide = false, transparency = 1 }
	)
	fire(flame, 7, C(255, 170, 70), C(255, 80, 30))
	light(flame, 34, 2.2, C(255, 170, 90))
	smoke(flame, C(90, 86, 84), 5, 9, 0.12)
	-- the stair that spirals up the outside (each step 1 stud higher, overlapping the last)
	for i = 0, stepCount - 1 do
		local a = firstStep + stepTurn * i
		local top = stepRise * (i + 1)
		local cf = base * CFrame.Angles(0, -a, 0) * CFrame.new(0, top - 0.6, -(radius + 3.2))
		part(m, "Step", Vector3.new(4.6, 1.2, 4.6), cf, TOWER_STONE[1 + i % 3], Enum.Material.Slate)
	end
	-- a landing level with the top step, right in front of the broken gap into the top floor
	local landing = base
		* CFrame.Angles(0, -(lastStepAngle + stepTurn), 0)
		* CFrame.new(0, stepRise * stepCount - 0.6, -(radius + 3.2))
	part(m, "Landing", Vector3.new(5, 1.2, 4.6), landing, TOWER_STONE[1], Enum.Material.Slate)
	-- rubble at the foot and a fallen block
	for _ = 1, 9 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = radius + rng:NextNumber(3, 9)
		local s = rng:NextNumber(1.5, 3.5)
		part(
			m,
			"Rubble",
			Vector3.new(s, s * 0.7, s * 1.2),
			base
				* CFrame.Angles(0, a, 0)
				* CFrame.new(0, s * 0.3, -r)
				* CFrame.Angles(rng:NextNumber(-0.4, 0.4), 0, rng:NextNumber(-0.4, 0.4)),
			TOWER_STONE[rng:NextInteger(1, #TOWER_STONE)],
			Enum.Material.Cobblestone,
			DECOR
		)
	end
	-- a tattered banner on the tallest side
	part(
		m,
		"Banner",
		Vector3.new(3, 8, 0.2),
		base * CFrame.Angles(0, -math.pi, 0) * CFrame.new(0, 22, -(radius + 1.6)),
		C(120, 34, 40),
		Enum.Material.Fabric,
		DECOR_NOCOLLIDE
	)
	return m
end

-- ── the Frozen Titan (Frostfang Peaks) ─────────────────────────────────
-- A kneeling giant of ice, sword planted, one hand held out. Its heart still glows. Walk up the ice
-- ramp on its west side to the open palm (Titan's Palm secret; the game has no jump). Returns the palm's
-- ground point (where the chest goes).

local ICE = C(170, 214, 240)
local ICE_DEEP = C(120, 176, 220)
local SNOW = C(242, 247, 252)
local HEART = C(90, 255, 200)

function WorldDiscoveryProps.titan(parent: Instance, center: Vector3, yaw: number): (Model, Vector3)
	local m = model(parent, "FrozenTitan")
	local o = CFrame.new(center) * CFrame.Angles(0, math.rad(yaw), 0)
	local function at(x: number, y: number, z: number): Vector3
		return (o * CFrame.new(x, y, z)).Position
	end
	local glacier = Enum.Material.Glacier
	-- snow mound under it
	part(
		m,
		"Mound",
		Vector3.new(1, 34, 30),
		o * CFrame.new(0, 0.2, 2) * CFrame.Angles(0, 0, math.rad(90)),
		SNOW,
		Enum.Material.Snow,
		{ shape = Enum.PartType.Cylinder }
	)
	-- right leg: knee on the ground, shin back along +Z
	beam(m, "Shin", at(-6, 3, -4), at(-6, 3, 9), Vector2.new(5, 5), ICE_DEEP, glacier)
	beam(m, "Thigh", at(-6, 3, -4), at(-5, 14, 2), Vector2.new(5.5, 5.5), ICE, glacier)
	-- left leg: knee up
	beam(m, "Shin", at(7, 0, -7), at(7, 11, -7), Vector2.new(5, 5), ICE_DEEP, glacier)
	part(m, "Knee", Vector3.new(6, 2, 6), o * CFrame.new(7, 11, -7), ICE, glacier)
	beam(m, "Thigh", at(7, 12.5, -4.5), at(5, 14, 3), Vector2.new(5.5, 5.5), ICE, glacier)
	part(m, "Foot", Vector3.new(5, 2.5, 8), o * CFrame.new(7, 1.25, -9), ICE_DEEP, glacier)
	-- hips, body (bowed forward), shoulders, head
	part(m, "Hips", Vector3.new(15, 6, 9), o * CFrame.new(0, 15, 3), ICE_DEEP, glacier)
	local torso = part(
		m,
		"Torso",
		Vector3.new(16, 16, 9),
		o * CFrame.new(0, 25, 2) * CFrame.Angles(math.rad(-12), 0, 0),
		ICE,
		glacier
	)
	for _, side in { -1, 1 } do
		local pauldron = part(
			m,
			"Pauldron",
			Vector3.new(7, 5, 9),
			o * CFrame.new(side * 10, 31.5, 1) * CFrame.Angles(0, 0, math.rad(side * -14)),
			ICE_DEEP,
			glacier
		)
		part(
			m,
			"Snow",
			Vector3.new(6, 0.8, 8),
			pauldron.CFrame * CFrame.new(0, 2.8, 0),
			SNOW,
			Enum.Material.Snow,
			DECOR_NOCOLLIDE
		)
	end
	local head = part(
		m,
		"Helm",
		Vector3.new(7, 7.5, 7),
		o * CFrame.new(0, 37, -1) * CFrame.Angles(math.rad(-20), 0, 0),
		ICE_DEEP,
		glacier
	)
	part(
		m,
		"Visor",
		Vector3.new(5, 0.8, 0.3),
		head.CFrame * CFrame.new(0, 0.6, -3.55),
		HEART,
		Enum.Material.Neon,
		DECOR_NOCOLLIDE
	)
	part(
		m,
		"Snow",
		Vector3.new(6.4, 0.9, 6.4),
		head.CFrame * CFrame.new(0, 4, 0),
		SNOW,
		Enum.Material.Snow,
		DECOR_NOCOLLIDE
	)
	-- an icicle crown
	for i = -2, 2 do
		part(
			m,
			"Spike",
			Vector3.new(0.9, 3.5 - math.abs(i) * 0.6, 0.9),
			head.CFrame * CFrame.new(i * 1.4, 5.4 - math.abs(i) * 0.3, 0),
			ICE,
			Enum.Material.Ice,
			DECOR_NOCOLLIDE
		)
	end
	-- the heart: the beacon you see from the meadow
	local heart = part(
		m,
		"Heart",
		Vector3.new(3.4, 3.4, 3.4),
		torso.CFrame * CFrame.new(0, 2, -4.6),
		HEART,
		Enum.Material.Neon,
		DECOR_NOCOLLIDE
	)
	heart.Shape = Enum.PartType.Ball
	heart:AddTag("PulseGlow")
	light(heart, 40, 2.4, HEART)
	-- right arm down to the planted sword
	beam(m, "UpperArm", at(-11, 30, 1), at(-12, 22, -4), Vector2.new(4.2, 4.2), ICE, glacier)
	beam(m, "Forearm", at(-12, 22, -4), at(-11, 24, -10), Vector2.new(3.8, 3.8), ICE_DEEP, glacier)
	part(m, "Blade", Vector3.new(1.4, 22, 4.4), o * CFrame.new(-11, 10, -11), C(200, 232, 255), Enum.Material.Ice)
	part(m, "Guard", Vector3.new(1.8, 1.4, 10), o * CFrame.new(-11, 21.5, -11), ICE_DEEP, glacier, DECOR)
	part(
		m,
		"Grip",
		Vector3.new(1.4, 4, 1.4),
		o * CFrame.new(-11, 24.4, -11),
		C(90, 120, 150),
		Enum.Material.Metal,
		DECOR
	)
	-- left arm held out, palm up
	-- the forearm reaches the palm from the outside, clear of the ramp and the chest
	local elbow = at(13, 22, -8)
	local wrist = at(6.8, 15.6, -14.5)
	beam(m, "UpperArm", at(11, 30, 1), elbow, Vector2.new(4.2, 4.2), ICE, glacier)
	beam(m, "Forearm", elbow, wrist, Vector2.new(3.8, 3.8), ICE_DEEP, glacier)
	local palm = part(m, "Palm", Vector3.new(7, 1.2, 6.5), o * CFrame.new(3, 14.4, -14.5), ICE, glacier)
	for i = -1, 1 do
		part(
			m,
			"Finger",
			Vector3.new(1.3, 2.4, 1.6),
			palm.CFrame * CFrame.new(i * 2.1, 1.4, -3.4),
			ICE_DEEP,
			glacier,
			DECOR
		)
	end
	part(m, "Thumb", Vector3.new(1.4, 2.2, 1.6), palm.CFrame * CFrame.new(3.6, 1.2, 0.6), ICE_DEEP, glacier, DECOR)
	-- an ice ramp you walk up to the palm (no jumping), from the west side past the planted sword
	local ramp = beam(m, "IceRamp", at(-30, -0.4, -16), at(-0.4, 14.5, -16), Vector2.new(4.5, 1), ICE, glacier)
	part(
		m,
		"RampSnow",
		Vector3.new(3.6, 0.2, ramp.Size.Z * 0.9),
		ramp.CFrame * CFrame.new(0, 0.55, 0),
		SNOW,
		Enum.Material.Snow,
		DECOR_NOCOLLIDE
	)
	-- snow boulders by the raised knee (decor)
	part(
		m,
		"Boulder",
		Vector3.new(6, 4, 6),
		o * CFrame.new(15, 2, -12) * CFrame.Angles(0, 0.4, 0),
		C(118, 128, 146),
		Enum.Material.Slate
	)
	part(
		m,
		"Snow",
		Vector3.new(5.2, 0.6, 5.2),
		o * CFrame.new(15, 4.2, -12) * CFrame.Angles(0, 0.4, 0),
		SNOW,
		Enum.Material.Snow,
		DECOR_NOCOLLIDE
	)
	part(
		m,
		"Boulder",
		Vector3.new(5, 7.5, 5),
		o * CFrame.new(12.5, 3.75, -4) * CFrame.Angles(0, -0.3, 0),
		C(118, 128, 146),
		Enum.Material.Slate
	)
	part(
		m,
		"Snow",
		Vector3.new(4.4, 0.6, 4.4),
		o * CFrame.new(12.5, 7.7, -4) * CFrame.Angles(0, -0.3, 0),
		SNOW,
		Enum.Material.Snow,
		DECOR_NOCOLLIDE
	)
	return m, (palm.CFrame * CFrame.new(-0.8, 0.6, 0.6)).Position
end

-- ── the Ashen Forge (Ember Wastes) ─────────────────────────────────────
-- A ruined giant's forge: furnace with a burning mouth, two chimneys you see from the gate, a huge
-- anvil and hammer, broken pillars. The Smith's Hoard secret hides behind the furnace. Returns that spot.

local CHAR = C(40, 34, 34)
local BASALT = C(62, 54, 52)
local EMBER = C(255, 120, 40)

function WorldDiscoveryProps.forge(parent: Instance, center: Vector3, yaw: number, rng: Random): (Model, Vector3)
	local m = model(parent, "AshenForge")
	local o = CFrame.new(center) * CFrame.Angles(0, math.rad(yaw), 0)
	local basalt = Enum.Material.Basalt
	part(m, "Floor", Vector3.new(36, 1.4, 30), o * CFrame.new(0, 0.7, 0), BASALT, basalt)
	part(m, "Step", Vector3.new(14, 0.7, 3), o * CFrame.new(0, 0.35, -16.5), BASALT, basalt, DECOR)
	-- the furnace
	local furnaceCf = o * CFrame.new(0, 1.4 + 8, 7)
	part(m, "Furnace", Vector3.new(18, 16, 12), furnaceCf, CHAR, basalt)
	part(m, "Hood", Vector3.new(20, 3, 13), furnaceCf * CFrame.new(0, 9, 0), BASALT, basalt, DECOR)
	local mouth = part(
		m,
		"Mouth",
		Vector3.new(8, 7, 0.4),
		furnaceCf * CFrame.new(0, -3.5, -6.1),
		EMBER,
		Enum.Material.Neon,
		DECOR_NOCOLLIDE
	)
	mouth:AddTag("PulseGlow")
	light(mouth, 30, 2.6, C(255, 140, 60))
	fire(mouth, 6, C(255, 150, 50), C(255, 60, 20))
	for _, x in { -6.5, 6.5 } do
		part(
			m,
			"Crack",
			Vector3.new(0.5, 10, 0.2),
			furnaceCf * CFrame.new(x, 1, -6.05) * CFrame.Angles(0, 0, math.rad(x * 1.6)),
			EMBER,
			Enum.Material.Neon,
			DECOR_NOCOLLIDE
		)
	end
	-- chimneys (the landmark you see from far away)
	for i, spec in { { x = -6, h = 38 }, { x = 6.5, h = 30 } } do
		local chimney = part(
			m,
			"Chimney",
			Vector3.new(4.5, spec.h, 4.5),
			o * CFrame.new(spec.x, 1.4 + spec.h / 2, 10),
			CHAR,
			basalt
		)
		local rim = part(
			m,
			"Rim",
			Vector3.new(5.4, 1, 5.4),
			chimney.CFrame * CFrame.new(0, spec.h / 2, 0),
			EMBER,
			Enum.Material.Neon,
			DECOR_NOCOLLIDE
		)
		smoke(rim, C(60, 52, 50), 8, 14, if i == 1 then 0.22 else 0.16)
	end
	-- the anvil and the hammer
	local anvilCf = o * CFrame.new(0, 1.4, -8)
	part(m, "AnvilFoot", Vector3.new(7, 2, 5), anvilCf * CFrame.new(0, 1, 0), IRON, Enum.Material.Metal)
	part(m, "AnvilWaist", Vector3.new(4, 3, 3), anvilCf * CFrame.new(0, 3.5, 0), IRON, Enum.Material.Metal)
	part(m, "AnvilTop", Vector3.new(11, 2.4, 4.6), anvilCf * CFrame.new(0, 6.2, 0), C(58, 58, 66), Enum.Material.Metal)
	part(
		m,
		"AnvilHorn",
		Vector3.new(4.6, 2.4, 4),
		anvilCf * CFrame.new(-7.5, 6.2, 0) * CFrame.Angles(0, math.rad(90), 0),
		C(58, 58, 66),
		Enum.Material.Metal,
		{ wedge = true, decor = true }
	)
	part(
		m,
		"Glow",
		Vector3.new(3, 0.2, 2),
		anvilCf * CFrame.new(1.5, 7.45, 0),
		EMBER,
		Enum.Material.Neon,
		DECOR_NOCOLLIDE
	)
	beam(
		m,
		"HammerHandle",
		(anvilCf * CFrame.new(6.5, 0.2, -2)).Position,
		(anvilCf * CFrame.new(5, 9, 1)).Position,
		Vector2.new(0.9, 0.9),
		C(70, 48, 34),
		Enum.Material.Wood
	)
	part(
		m,
		"HammerHead",
		Vector3.new(5, 2.6, 2.6),
		anvilCf * CFrame.new(5, 9.6, 1.1) * CFrame.Angles(math.rad(18), 0, 0),
		IRON,
		Enum.Material.Metal,
		DECOR
	)
	-- broken pillars at the corners, one fallen
	for i, c in { Vector2.new(-15, -12), Vector2.new(15, -12), Vector2.new(-15, 12), Vector2.new(15, 12) } do
		local h = if i == 2 then 6 else rng:NextNumber(10, 18)
		part(m, "Pillar", Vector3.new(3.2, h, 3.2), o * CFrame.new(c.X, 1.4 + h / 2, c.Y), BASALT, basalt)
	end
	part(
		m,
		"FallenPillar",
		Vector3.new(3, 3, 14),
		o * CFrame.new(20, 1.5, -6) * CFrame.Angles(0, math.rad(30), math.rad(8)),
		BASALT,
		basalt,
		DECOR
	)
	-- chains hanging from the hood
	for _, x in { -8, 8 } do
		part(
			m,
			"Chain",
			Vector3.new(0.5, 8, 0.5),
			furnaceCf * CFrame.new(x, 4, -7),
			IRON,
			Enum.Material.Metal,
			DECOR_NOCOLLIDE
		)
	end
	-- the hoard behind the furnace, among slag heaps
	for _, x in { -5, 5 } do
		part(
			m,
			"Slag",
			Vector3.new(5, 3, 4),
			o * CFrame.new(x, 2.5, 16) * CFrame.Angles(0, rng:NextNumber(0, 1), 0.2),
			CHAR,
			basalt,
			DECOR
		)
	end
	return m, (o * CFrame.new(0, 0, 17)).Position
end

-- ── small secret sets ──────────────────────────────────────────────────

-- Fairy ring: mushrooms that glow at night (NightGlow) around the Fairy Ring chest.
function WorldDiscoveryProps.fairyRing(parent: Instance, center: Vector3, rng: Random)
	local m = model(parent, "FairyRing")
	for i = 1, 11 do
		local a = i / 11 * math.pi * 2
		local r = 7 + rng:NextNumber(-0.6, 0.6)
		local p = center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local s = rng:NextNumber(0.8, 1.4)
		part(
			m,
			"Stem",
			Vector3.new(0.5, 1.4, 0.5) * s,
			CFrame.new(p + Vector3.new(0, 0.7 * s, 0)),
			C(236, 228, 210),
			Enum.Material.SmoothPlastic,
			DECOR_NOCOLLIDE
		)
		local cap = part(
			m,
			"Cap",
			Vector3.new(1.6, 0.7, 1.6) * s,
			CFrame.new(p + Vector3.new(0, 1.55 * s, 0)),
			C(150, 110, 255),
			Enum.Material.SmoothPlastic,
			DECOR_NOCOLLIDE
		)
		cap.Shape = Enum.PartType.Ball
		nightGlow(cap)
	end
	local centerGlow = part(
		m,
		"Glow",
		Vector3.new(1, 1, 1),
		CFrame.new(center + Vector3.new(0, 2, 0)),
		C(170, 130, 255),
		Enum.Material.Neon,
		{ decor = true, collide = false, transparency = 1 }
	)
	local l = Instance.new("PointLight")
	l.Name = "NightLight"
	l.Range = 18
	l.Brightness = 0
	l.Color = C(170, 130, 255)
	l.Shadows = false
	l.Parent = centerGlow
	centerGlow:AddTag("NightGlow")
	return m
end

-- Hollow log: a fallen giant tree you can walk into (octagon of planks), the chest at the far end.
-- Returns the chest's ground point.
function WorldDiscoveryProps.hollowLog(parent: Instance, mouth: Vector3, yaw: number): Vector3
	local m = model(parent, "HollowLog")
	local length = 26
	local r = 4.6
	local o = CFrame.new(mouth + Vector3.new(0, r, 0))
		* CFrame.Angles(0, math.rad(yaw), 0)
		* CFrame.new(0, 0, length / 2)
	local bark = C(88, 64, 44)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2 + math.pi / 8
		local w = 2 * r * math.tan(math.pi / 8) + 0.3
		part(
			m,
			"Bark",
			Vector3.new(w, 1.1, length),
			o * CFrame.Angles(0, 0, a) * CFrame.new(0, -r, 0),
			bark,
			Enum.Material.Wood
		)
	end
	part(
		m,
		"Floor",
		Vector3.new(r * 1.4, 0.4, length),
		o * CFrame.new(0, -r + 0.55, 0),
		C(70, 52, 38),
		Enum.Material.Wood,
		DECOR
	)
	-- closed far end, mossy top, a broken branch
	part(
		m,
		"End",
		Vector3.new(0.8, r * 2.2, r * 2.2),
		o * CFrame.new(0, 0, length / 2) * CFrame.Angles(0, math.rad(90), 0),
		C(150, 112, 70),
		Enum.Material.Wood,
		{ shape = Enum.PartType.Cylinder }
	)
	part(
		m,
		"Moss",
		Vector3.new(r * 1.2, 0.6, length * 0.7),
		o * CFrame.new(0, r + 0.4, -1),
		MOSS,
		Enum.Material.Grass,
		DECOR_NOCOLLIDE
	)
	part(
		m,
		"Branch",
		Vector3.new(1.4, 9, 1.4),
		o * CFrame.new(2, r + 3, 5) * CFrame.Angles(0.3, 0, -0.5),
		bark,
		Enum.Material.Wood,
		DECOR
	)
	return (o * CFrame.new(0, -r + 0.75, length / 2 - 3)).Position
end

-- Ice block around the Heart of the Lake chest (the client hides it once you broke it).
function WorldDiscoveryProps.iceBlock(parent: Instance, ground: Vector3): BasePart
	local ice = part(
		parent,
		"IceBlock",
		Vector3.new(5.6, 4.4, 4.4),
		CFrame.new(ground + Vector3.new(0, 2.1, 0)) * CFrame.Angles(0, 0.3, 0),
		C(190, 230, 255),
		Enum.Material.Glass,
		DECOR
	)
	ice.Transparency = 0.45
	ice.CanCollide = true
	return ice
end

-- Molten Isle: lava ring, basalt island, one narrow causeway across (no jumping). Lava burns
-- (WorldDiscoveryService) everywhere off the causeway.
function WorldDiscoveryProps.moltenIsle(
	parent: Instance,
	center: Vector3,
	islandR: number,
	outerR: number,
	bridgeYaw: number,
	bridgeWidth: number
)
	local m = model(parent, "MoltenIsle")
	local disc = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90))
	part(
		m,
		"Rim",
		Vector3.new(0.7, outerR * 2 + 3, outerR * 2 + 3),
		disc * CFrame.new(0.35, 0, 0),
		CHAR,
		Enum.Material.Basalt,
		{ decor = true, shape = Enum.PartType.Cylinder }
	)
	local lava = part(
		m,
		"Lava",
		Vector3.new(0.4, outerR * 2, outerR * 2),
		disc * CFrame.new(0.6, 0, 0),
		EMBER,
		Enum.Material.Neon,
		{ decor = true, collide = false, shape = Enum.PartType.Cylinder }
	)
	light(lava, 30, 1.8, C(255, 140, 60))
	-- cooled plates drifting on the lava and loose rocks on the rim, so the pool is not flat paint
	local rng = Random.new(31)
	local walk = math.rad(bridgeYaw)
	local walkDir = Vector3.new(-math.sin(walk), 0, -math.cos(walk)) -- from the island out along the causeway
	local function onWalk(a: number): boolean
		return Vector3.new(math.cos(a), 0, math.sin(a)):Dot(walkDir) > 0.93
	end
	for i = 1, 7 do
		local a = i * math.pi * 2 / 7 + rng:NextNumber(-0.3, 0.3)
		local r = rng:NextNumber(islandR + 2.5, outerR - 2)
		if onWalk(a) then
			continue
		end
		part(
			m,
			"Crust",
			Vector3.new(rng:NextNumber(1.8, 3.4), 0.35, rng:NextNumber(1.3, 2.4)),
			CFrame.new(center + Vector3.new(math.cos(a) * r, 0.95, math.sin(a) * r))
				* CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
			CHAR,
			Enum.Material.Basalt,
			{ decor = true, collide = false }
		)
	end
	for i = 1, 14 do
		local a = i * math.pi * 2 / 14 + rng:NextNumber(-0.15, 0.15)
		local r = outerR + rng:NextNumber(0.6, 1.6)
		local s = rng:NextNumber(1.2, 2.2)
		if onWalk(a) then
			continue
		end
		part(
			m,
			"RimRock",
			Vector3.new(s * 1.3, s * 0.7, s),
			CFrame.new(center + Vector3.new(math.cos(a) * r, math.max(s * 0.25, 0.45), math.sin(a) * r))
				* CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.2, 0.2)),
			if i % 2 == 0 then CHAR else BASALT,
			Enum.Material.Basalt,
			{ decor = true, collide = false }
		)
	end
	part(
		m,
		"Island",
		Vector3.new(1.3, islandR * 2, islandR * 2),
		disc * CFrame.new(0.65, 0, 0),
		BASALT,
		Enum.Material.Basalt,
		{ shape = Enum.PartType.Cylinder }
	)
	-- the causeway: a basalt walk from the rim to the island, as high as the island (step 0.6 from the rim)
	local along = CFrame.new(center) * CFrame.Angles(0, math.rad(bridgeYaw), 0)
	local len = outerR - islandR + 3
	-- a low first step so you walk on from the ground (0.6 up, then 0.6 again)
	part(
		m,
		"CausewayStep",
		Vector3.new(bridgeWidth, 0.7, 2),
		along * CFrame.new(0, 0.35, -(islandR + len - 0.5)),
		BASALT,
		Enum.Material.Basalt
	)
	part(
		m,
		"Causeway",
		Vector3.new(bridgeWidth, 1.3, len),
		along * CFrame.new(0, 0.65, -(islandR + len / 2 - 1.5)),
		BASALT,
		Enum.Material.Basalt
	)
	return m
end

return WorldDiscoveryProps
