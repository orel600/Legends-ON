--!strict
-- The starting town: builds it once at server start from TownConfig (pieces in TownProps), then runs
-- the living parts: the day/night sky, the drawbridge + portcullis (up at night, the bell / lever
-- lowers them for a while), and the player Zone attribute ("Town" inside the walls, "Meadow" in the
-- rest of the lobby, cleared elsewhere; other systems only read it).
-- Owns nothing in the existing lobby: the forge, trainer, portals and dummies keep their own configs;
-- the town is placed around them. Server-authoritative; no remotes (the gate uses ProximityPrompts).

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local TownDressing = require(script.Parent.TownDressing)
local MarketDressing = require(script.Parent.MarketDressing)
local TownOutline = require(ReplicatedStorage.Shared.TownOutline)
local TownProps = require(script.Parent.TownProps)
local TutorialRewardService = require(script.Parent.TutorialRewardService)
local PromptGuard = require(script.Parent.PromptGuard)
local MovementService = require(script.Parent.MovementService)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)

local Pal = TownConfig.Palette
local Wall = TownConfig.Wall
local Gate = TownConfig.Gate
local Moat = TownConfig.Moat
local Bridge = TownConfig.Bridge
local Outline = TownConfig.Outline
local part = TownProps.part
local yawCFrame = TownProps.yawCFrame

local DECOR: TownProps.PartOpts = { decor = true }

local TownService = {}

local folder: Folder = nil :: any
local bridgePart: BasePart? = nil
-- Low side rails on the drawbridge deck (recheck 3, 5.12: stepping sideways off the deck dropped a
-- new player in the moat). They move with the deck: each keeps its offset from it.
local bridgeRails: { { part: BasePart, offset: CFrame } } = {}
local portcullis: Model? = nil
local gatePrompts: { ProximityPrompt } = {}
local gateHints: { BillboardGui } = {} -- night-only "how to open the gate" signs, both sides
local bridgeRaised = false
local bridgeAnimating = false
local callDownUntil = 0
local haze: Atmosphere? = nil
local grade: ColorCorrectionEffect? = nil

local GATE_Z = TownOutline.GateZ -- the gate's wall line (x = 0)
local GATE_FACE_Z = GATE_Z - TownConfig.Tower.Size / 2 -- outer face of the gate towers (bridge hinge)
local GATE_INNER_Z = GATE_Z + TownConfig.Tower.Size / 2
local GATE_TOWER_X = Gate.Width / 2 + TownConfig.Tower.Size / 2

-- Landmarks: Gauche's compass / minimap reads this tag (Label = short name, Kind = icon group).
local function landmark(inst: Instance, label: string, kind: string)
	inst:SetAttribute("Label", label)
	inst:SetAttribute("Kind", kind)
	CollectionService:AddTag(inst, "Landmark")
end

local function sub(name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = folder
	return f
end

local function playSound(ids: { number }, parent: Instance, volume: number)
	if #ids == 0 then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = `rbxassetid://{ids[1]}`
	sound.Volume = volume
	sound.RollOffMaxDistance = 150
	sound.Parent = parent
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
end

---------------------------------------------------------------------------------------------------
-- Ground, streets, squares

local function buildGround()
	local g = sub("Ground")
	local G = TownConfig.Ground
	part(
		g,
		"Grass",
		Vector3.new(G.Size, 1, G.Size),
		CFrame.new(0, G.GrassTop - 0.5, 0),
		Pal.Grass,
		Enum.Material.Grass,
		{ decor = false }
	)
	part(
		g,
		"Grass",
		Vector3.new(G.South.Size.X, 1, G.South.Size.Y),
		CFrame.new(G.South.Center.X, G.GrassTop - 0.5, G.South.Center.Y),
		Pal.Grass,
		Enum.Material.Grass,
		{ decor = false }
	)
	for _, street in TownConfig.Streets do
		part(
			g,
			"Street",
			Vector3.new(street.Size.X, 0.4, street.Size.Y),
			CFrame.new(street.Center.X, G.StreetTop - 0.2, street.Center.Z),
			Pal.Cobble,
			Enum.Material.Cobblestone
		)
	end
	for _, square in TownConfig.Squares do
		TownProps.cylinder(
			g,
			"Square",
			0.4,
			square.Radius * 2,
			CFrame.new(square.Center.X, G.StreetTop - 0.2, square.Center.Z),
			Pal.Cobble,
			Enum.Material.Cobblestone
		)
	end
	-- mosaic ring in the plaza
	TownProps.cylinder(
		g,
		"PlazaRing",
		0.42,
		9,
		CFrame.new(0, G.StreetTop - 0.19, 0),
		Pal.Gold,
		Enum.Material.Slate,
		DECOR
	)
	TownProps.cylinder(
		g,
		"PlazaInner",
		0.44,
		7,
		CFrame.new(0, G.StreetTop - 0.18, 0),
		Pal.Cobble,
		Enum.Material.Cobblestone,
		DECOR
	)
	-- spawn point on the plaza mosaic (without one, Roblox drops players from high above the origin)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "TownSpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0 -- no spawn force field
	spawn.Size = Vector3.new(6, 0.2, 6)
	spawn.CFrame = CFrame.new(0, G.StreetTop + 0.05, 0)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.CanQuery = false
	spawn.CanTouch = false
	spawn.CastShadow = false
	spawn.Parent = g
	-- dirt road beyond the bridge
	local roadStart = GATE_FACE_Z - Bridge.Length - 4
	part(
		g,
		"Road",
		Vector3.new(Bridge.Width, 0.4, Bridge.RoadLength),
		CFrame.new(0, G.StreetTop - 0.2, roadStart - Bridge.RoadLength / 2),
		Pal.Dirt,
		Enum.Material.Ground
	)
end

---------------------------------------------------------------------------------------------------
-- Walls, towers, stairs

local function merlonRow(parent: Instance, from: Vector3, to: Vector3, outward: Vector3, skip: (Vector3) -> boolean)
	local span = (to - from).Magnitude
	local dir = (to - from).Unit
	local m = Wall.MerlonSize
	local count = math.floor(span / Wall.MerlonStep)
	for i = 0, count do
		local p = from + dir * (i * Wall.MerlonStep)
		if not skip(p) then
			local pos = p + outward * (Wall.Thickness / 2 - m.Z / 2) + Vector3.new(0, Wall.Height + m.Y / 2, 0)
			part(parent, "Merlon", m, CFrame.lookAt(pos, pos + outward), Pal.Stone, Enum.Material.Slate)
		end
	end
end

local function nearTower(p: Vector3): boolean
	local reach = Outline.TowerRadius + 1.5
	for _, t in TownOutline.Towers do
		if (Vector3.new(p.X, 0, p.Z) - t).Magnitude < reach then
			return true
		end
	end
	if math.abs(p.Z - GATE_Z) < 4 and math.abs(p.X) < GATE_TOWER_X + TownConfig.Tower.Size / 2 + 1.5 then
		return true
	end
	return false
end

-- The two square gate towers.
local function tower(parent: Instance, base: Vector3, size: number, height: number, flag: boolean)
	local m = Instance.new("Model")
	m.Name = "Tower"
	m.Parent = parent
	part(
		m,
		"Body",
		Vector3.new(size, height, size),
		CFrame.new(base + Vector3.new(0, height / 2, 0)),
		Pal.StoneDark,
		Enum.Material.Slate
	)
	part(
		m,
		"Ledge",
		Vector3.new(size + 1.2, 1, size + 1.2),
		CFrame.new(base + Vector3.new(0, height - 0.5, 0)),
		Pal.Stone,
		Enum.Material.Slate
	)
	-- crenellations: 3 per side
	for i = -1, 1 do
		for _, side in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
			local along = side:Cross(Vector3.yAxis)
			local p = base + side * (size / 2 + 0.1) + along * (i * size / 3) + Vector3.new(0, height + 1.5, 0)
			part(m, "Merlon", Vector3.new(size / 5, 3, 1.4), CFrame.lookAt(p, p + side), Pal.Stone, Enum.Material.Slate)
		end
	end
	-- arrow slits on all four faces
	for _, side in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		for _, y in { height * 0.45, height * 0.72 } do
			local p = base + side * (size / 2 + 0.05) + Vector3.new(0, y, 0)
			part(
				m,
				"Slit",
				Vector3.new(0.6, 2.6, 0.2),
				CFrame.lookAt(p, p + side),
				Color3.fromRGB(28, 26, 26),
				nil,
				DECOR
			)
		end
	end
	if flag then
		TownProps.flag(m, base + Vector3.new(0, height, 0))
	end
end

-- A round wall tower (Carcassonne style). `outward` points away from the town (slits face that way).
-- TownDressing gives it its pointed roof.
local function roundTower(parent: Instance, base: Vector3, outward: Vector3, flag: boolean)
	local r, h = Outline.TowerRadius, Outline.TowerHeight
	local m = Instance.new("Model")
	m.Name = "RoundTower"
	m.Parent = parent
	TownProps.cylinder(
		m,
		"Body",
		h,
		r * 2,
		CFrame.new(base + Vector3.new(0, h / 2, 0)),
		Pal.StoneDark,
		Enum.Material.Slate
	)
	TownProps.cylinder(
		m,
		"Ledge",
		1,
		r * 2 + 1.2,
		CFrame.new(base + Vector3.new(0, h - 0.5, 0)),
		Pal.Stone,
		Enum.Material.Slate,
		DECOR
	)
	for i = 0, 5 do
		local a = i * math.pi / 3
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local p = base + dir * (r - 0.4) + Vector3.new(0, h + 1.5, 0)
		part(m, "Merlon", Vector3.new(2.6, 3, 1.2), CFrame.lookAt(p, p + dir), Pal.Stone, Enum.Material.Slate)
	end
	-- arrow slits: straight out and to both sides
	for _, deg in { 0, 55, -55 } do
		local dir = CFrame.Angles(0, math.rad(deg), 0):VectorToWorldSpace(outward)
		local p = base + dir * (r + 0.02) + Vector3.new(0, h * 0.55, 0)
		part(m, "Slit", Vector3.new(0.6, 2.6, 0.2), CFrame.lookAt(p, p + dir), Color3.fromRGB(28, 26, 26), nil, DECOR)
	end
	if flag then
		TownProps.flag(m, base + Vector3.new(0, h, 0))
	end
end

-- Outward direction at a point on the wall line (the nearest edge's normal; corners: the average).
local function outwardAt(p: Vector3): Vector3
	local sum = Vector3.zero
	for _, e in TownOutline.Edges do
		local t = math.clamp((p - e.a):Dot(e.along), 0, e.length)
		if (p - (e.a + e.along * t)).Magnitude < 0.5 then
			sum += e.normal
		end
	end
	return if sum.Magnitude > 0 then sum.Unit else -Vector3.zAxis
end

-- Frame on the wall line: X along the edge, Y up.
local function edgeFrame(pos: Vector3, along: Vector3): CFrame
	return CFrame.fromMatrix(pos, along, Vector3.yAxis)
end

local function buildWalls()
	local w = sub("Walls")
	local H, T = Wall.Height, Wall.Thickness
	local stone, mat = Pal.Stone, Enum.Material.Slate
	for _, e in TownOutline.Edges do
		local mid = (e.a + e.b) / 2
		if e.gate then
			-- lintel over the gate opening
			part(
				w,
				"GateLintel",
				Vector3.new(e.length, H - Gate.Height, T),
				edgeFrame(mid + Vector3.new(0, Gate.Height + (H - Gate.Height) / 2, 0), e.along),
				Pal.StoneDark,
				mat
			)
			part(
				w,
				"GateArch",
				Vector3.new(Gate.Width, 1.2, T + 1),
				CFrame.new(0, Gate.Height + 0.6, GATE_Z),
				Pal.Stone,
				mat,
				DECOR
			)
		else
			part(w, "Wall", Vector3.new(e.length, H, T), edgeFrame(mid + Vector3.new(0, H / 2, 0), e.along), stone, mat)
			merlonRow(w, e.a, e.b, e.normal, nearTower)
		end
		-- a stone band along the wall top
		part(
			w,
			"Cap",
			Vector3.new(e.length, 0.8, T + 1),
			edgeFrame(mid + Vector3.new(0, H - 0.4, 0), e.along),
			Pal.StoneDark,
			mat,
			DECOR
		)
	end
	-- corners without a tower: a round pillar hides the joint
	for _, p in TownOutline.Joints do
		TownProps.cylinder(w, "Joint", H, T, CFrame.new(p + Vector3.new(0, H / 2, 0)), stone, mat)
	end
	for _, p in TownOutline.Towers do
		local corner = false
		for _, q in TownOutline.Points do
			corner = corner or (q - p).Magnitude < 0.1
		end
		roundTower(w, p, outwardAt(p), corner)
	end
	for _, side in { -1, 1 } do
		tower(w, Vector3.new(side * GATE_TOWER_X, 0, GATE_Z), TownConfig.Tower.Size, Gate.TowerHeight, true)
	end

	-- stairs up to the wall walk, on the inner face
	local run = Wall.StairStepRun
	for _, st in Outline.Stairs do
		local e = TownOutline.Edges[st.Edge]
		local inner = -e.normal * (T / 2 + Wall.StairWidth / 2)
		for i = 1, H do
			local pos = e.a + e.along * (st.At + (i - 0.5) * run) + inner + Vector3.new(0, i / 2, 0)
			part(w, "Stair", Vector3.new(run, i, Wall.StairWidth), edgeFrame(pos, e.along), Pal.StoneDark, mat)
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Moat, gate threshold, drawbridge, portcullis, bell + lever

-- Thin parts along a closed outline (one per edge, a little longer to close the corners).
local function ring(parent: Instance, name: string, pts: { Vector3 }, size: Vector2, y: number, extra: number)
	for i, a in pts do
		local b = pts[i % #pts + 1]
		local d = b - a
		part(
			parent,
			name,
			Vector3.new(d.Magnitude + extra, size.Y, size.X),
			edgeFrame((a + b) / 2 + Vector3.new(0, y, 0), d.Unit),
			Pal.StoneDark,
			Enum.Material.Slate
		)
	end
end

local function buildMoat()
	local m = sub("Moat")
	local mid = Moat.Gap + Moat.Width / 2
	local centre = TownOutline.offset(mid)
	local y = Moat.WaterTop - 0.5
	local function water(size: Vector3, cf: CFrame)
		local p = part(m, "Water", size, cf, Moat.WaterColor, Moat.WaterMaterial)
		p.Reflectance = Moat.WaterReflectance
		p.CastShadow = false
		return p
	end
	for i, a in centre do
		local b = centre[i % #centre + 1]
		local d = b - a
		water(Vector3.new(d.Magnitude, 1, Moat.Width), edgeFrame((a + b) / 2 + Vector3.new(0, y, 0), d.Unit))
		-- round pool under each corner closes the gap between two strips (a hair lower: no flicker)
		local pool = TownProps.cylinder(
			m,
			"Water",
			1,
			Moat.Width,
			CFrame.new(a + Vector3.new(0, y - 0.03, 0)),
			Moat.WaterColor,
			Moat.WaterMaterial
		)
		pool.Reflectance = Moat.WaterReflectance
		pool.CastShadow = false
	end
	-- stone banks (inner + outer)
	local bh = Moat.BankHeight
	ring(m, "Bank", TownOutline.offset(Moat.Gap - 0.5), Vector2.new(1, bh), bh / 2, 1)
	ring(m, "Bank", TownOutline.offset(Moat.Gap + Moat.Width + 0.5), Vector2.new(1, bh), bh / 2, 1)
end
local function bridgeCFrame(angle: number): CFrame
	return CFrame.new(0, Gate.ThresholdTop, GATE_FACE_Z)
		* CFrame.Angles(angle, 0, 0)
		* CFrame.new(0, -Bridge.Thickness / 2, -Bridge.Length / 2)
end

-- Height offset of the portcullis from its closed position: 0 = down (closed), up = lifted into the lintel.
local function portcullisOffset(open: boolean): number
	return if open then Gate.Height - 0.5 else 0
end

local portcullisClosed: CFrame = CFrame.identity

local function buildGate()
	local g = sub("Gate")
	local top = Gate.ThresholdTop
	-- raised gate floor through the towers, with ramps in and out
	local threshold = part(
		g,
		"Threshold",
		Vector3.new(Gate.Width, top, GATE_INNER_Z - GATE_FACE_Z),
		CFrame.new(0, top / 2, (GATE_INNER_Z + GATE_FACE_Z) / 2),
		Pal.StoneDark,
		Enum.Material.Slate
	)
	part(
		g,
		"RampIn",
		Vector3.new(Gate.Width, top, 4),
		CFrame.new(0, top / 2, GATE_INNER_Z + 2) * CFrame.Angles(0, math.rad(180), 0),
		Pal.StoneDark,
		Enum.Material.Slate,
		{ wedge = true }
	)
	landmark(threshold, "Gate", "Gate")
	local farEnd = GATE_FACE_Z - Bridge.Length
	part(
		g,
		"Landing",
		Vector3.new(Bridge.Width, top, 2),
		CFrame.new(0, top / 2, farEnd - 1),
		Pal.StoneDark,
		Enum.Material.Slate
	)
	part(
		g,
		"RampOut",
		Vector3.new(Bridge.Width, top, 4),
		CFrame.new(0, top / 2, farEnd - 4),
		Pal.StoneDark,
		Enum.Material.Slate,
		{ wedge = true }
	)
	-- New-player recheck 2 (5.12, Asta): stepping off the landing's side drops you in the moat and the
	-- rescue snaps you back (a jolt a new player reads as "stuck"). A low stone curb on both sides,
	-- with an invisible wall above it (recheck 4: a hero steps over anything lower than ~2.5 studs).
	for _, sx in { -1, 1 } do
		part(
			g,
			"LandingCurb",
			Vector3.new(0.8, 1.4, 6),
			CFrame.new(sx * (Bridge.Width / 2 + 0.4), top + 0.2, farEnd - 3),
			Pal.StoneDark,
			Enum.Material.Slate
		)
		local block = part(
			g,
			"LandingCurbBlock",
			Vector3.new(0.8, 3, 6),
			CFrame.new(sx * (Bridge.Width / 2 + 0.4), top + 1.5, farEnd - 3),
			Pal.StoneDark,
			Enum.Material.Slate,
			{ transparency = 1 }
		)
		block.CanQuery = false
		block.CastShadow = false
	end

	-- the drawbridge: one plank, hinged at the towers' outer face; chains up to the towers
	local deck = part(
		g,
		"Drawbridge",
		Vector3.new(Bridge.Width, Bridge.Thickness, Bridge.Length),
		bridgeCFrame(0),
		Pal.Wood,
		Enum.Material.WoodPlanks
	)
	bridgePart = deck
	for _, sx in { -1, 1 } do
		local offset = CFrame.new(sx * (Bridge.Width / 2 - 0.3), Bridge.Thickness / 2 + 0.6, 0)
		local rail = part(
			g,
			"DeckRail",
			Vector3.new(0.6, 1.2, Bridge.Length - 1),
			deck.CFrame * offset,
			Pal.Wood,
			Enum.Material.Wood
		)
		table.insert(bridgeRails, { part = rail, offset = offset })
		-- recheck 4 (5.12, Asta): a hero steps over a 1.2-stud rail (HipHeight 2.1) and still fell in
		-- 6 of 10 times. An invisible wall above it, 3 studs over the deck, does the stopping.
		local blockOffset = CFrame.new(sx * (Bridge.Width / 2 - 0.3), Bridge.Thickness / 2 + 1.5, 0)
		local block = part(
			g,
			"DeckRailBlock",
			Vector3.new(0.6, 3, Bridge.Length - 1),
			deck.CFrame * blockOffset,
			Pal.Wood,
			Enum.Material.Wood,
			{ transparency = 1 }
		)
		block.CanQuery = false
		block.CastShadow = false
		table.insert(bridgeRails, { part = block, offset = blockOffset })
	end
	for _, sx in { -1, 1 } do
		local onDeck = Instance.new("Attachment")
		onDeck.Position = Vector3.new(sx * (Bridge.Width / 2 - 0.4), Bridge.Thickness / 2, -Bridge.Length / 2 + 1)
		onDeck.Parent = deck
		local anchor = part(
			g,
			"ChainAnchor",
			Vector3.new(0.8, 0.8, 0.8),
			CFrame.new(sx * (Gate.Width / 2 + 0.6), Gate.Height + 6, GATE_FACE_Z - 0.4),
			Pal.Iron,
			Enum.Material.Metal,
			DECOR
		)
		local onWall = Instance.new("Attachment")
		onWall.Parent = anchor
		local chain = Instance.new("Beam")
		chain.Attachment0 = onDeck
		chain.Attachment1 = onWall
		chain.Width0 = 0.35
		chain.Width1 = 0.35
		chain.FaceCamera = true
		chain.Segments = 1
		chain.Color = ColorSequence.new(Color3.fromRGB(70, 70, 76))
		chain.LightInfluence = 1
		chain.Parent = deck
	end

	-- portcullis: iron bars in the gate passage
	local pc = Instance.new("Model")
	pc.Name = "Portcullis"
	pc.Parent = g
	local cfg = Gate.Portcullis
	local z = GATE_Z -- inside the wall: lifted, it hides in the lintel
	local bars = math.floor(Gate.Width / cfg.BarStep)
	local h = Gate.Height - 0.5
	local root = part(
		pc,
		"Root",
		Vector3.new(Gate.Width - 0.2, 0.6, cfg.BarSize),
		CFrame.new(0, top + h, z),
		Pal.Iron,
		Enum.Material.Metal
	)
	for i = 1, bars do
		local x = -Gate.Width / 2 + (i - 0.5) * (Gate.Width / bars)
		part(
			pc,
			"Bar",
			Vector3.new(cfg.BarSize, h, cfg.BarSize),
			CFrame.new(x, top + h / 2, z),
			Pal.Iron,
			Enum.Material.Metal
		)
	end
	for _, y in { 0.3, 0.6, 0.9 } do
		part(
			pc,
			"Cross",
			Vector3.new(Gate.Width - 0.2, cfg.BarSize, cfg.BarSize),
			CFrame.new(0, top + h * y, z),
			Pal.Iron,
			Enum.Material.Metal,
			DECOR
		)
	end
	pc.PrimaryPart = root
	portcullis = pc
	portcullisClosed = root.CFrame

	-- torches on the gate towers, both faces
	for _, sx in { -1, 1 } do
		for _, zz in { GATE_FACE_Z - 0.4, GATE_INNER_Z + 0.4 } do
			local glow = part(
				g,
				"Torch",
				Vector3.new(0.6, 1.2, 0.6),
				CFrame.new(sx * (Gate.Width / 2 + 1.5), 9, zz),
				Pal.WindowNight,
				Enum.Material.Neon,
				DECOR
			)
			TownProps.addLight(glow, 16, 1.6, TownConfig.Lamp.Color, true)
		end
	end
	TownProps.sign(g, CFrame.new(0, Gate.Height + 4, GATE_FACE_Z - 0.2), "Welcome, Heroes", 10)

	-- bell post outside, lever inside: at night they lower the bridge for a while
	local bellBase = TownConfig.BellPost
	part(
		g,
		"BellPost",
		Vector3.new(0.6, 8, 0.6),
		CFrame.new(bellBase + Vector3.new(0, 4, 0)),
		Pal.WoodDark,
		Enum.Material.Wood
	)
	part(
		g,
		"BellArm",
		Vector3.new(2.4, 0.4, 0.4),
		CFrame.new(bellBase + Vector3.new(-1, 7.8, 0)),
		Pal.WoodDark,
		Enum.Material.Wood,
		DECOR
	)
	local bell = TownProps.cylinder(
		g,
		"Bell",
		1.4,
		1.4,
		CFrame.new(bellBase + Vector3.new(-1.8, 6.9, 0)),
		Color3.fromRGB(128, 92, 52), -- bronze: gold read as a second, unlit lantern (Studio 30.11)
		Enum.Material.Metal,
		DECOR
	)
	local leverBase = TownConfig.Lever
	part(
		g,
		"LeverBox",
		Vector3.new(1, 1.4, 1),
		CFrame.new(leverBase + Vector3.new(0, 0.7, 0)),
		Pal.WoodDark,
		Enum.Material.Wood
	)
	local lever = part(
		g,
		"Lever",
		Vector3.new(0.3, 2.2, 0.3),
		CFrame.new(leverBase + Vector3.new(0, 2, 0)) * CFrame.Angles(math.rad(25), 0, 0),
		Pal.Iron,
		Enum.Material.Metal,
		DECOR
	)

	for _, entry in { { bell, "Bell", "Ring the bell" }, { lever, "Lever", "Lower the bridge" } } do
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "GatePrompt"
		prompt.ObjectText = entry[2]
		prompt.ActionText = entry[3]
		prompt.MaxActivationDistance = TownConfig.GateHint.PromptDistance
		prompt.HoldDuration = 0.3
		prompt.RequiresLineOfSight = false
		prompt.Enabled = false
		prompt.Parent = entry[1]
		prompt.Triggered:Connect(function(player: Player)
			if not PromptGuard.allow(player, prompt) then
				return -- the bell and the lever stand AT the gate: no calling the bridge down from afar
			end
			callDownUntil = os.clock() + Bridge.CallDownSeconds
			playSound(TownConfig.BellSoundIds, bell, TownConfig.BellVolume)
		end)
		table.insert(gatePrompts, prompt)
	end

	-- Audit 30.11: at night the gate shut with no word and the lever was easy to miss. A glowing hint
	-- floats on each side of the gate while it is up, pointing to the lever (inside) / bell (outside).
	local hint = TownConfig.GateHint
	for _, side in { { lever, hint.InsideText }, { bell, hint.OutsideText } } do
		local board = Instance.new("BillboardGui")
		board.Name = "GateHint"
		board.Size = UDim2.fromScale(hint.Size.X, hint.Size.Y)
		board.StudsOffsetWorldSpace = Vector3.new(0, hint.Height, 0)
		board.MaxDistance = hint.MaxDistance
		board.LightInfluence = 0
		board.Enabled = false
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(255, 214, 120)
		label.TextStrokeTransparency = 0.1
		label.Text = side[2]
		label.Parent = board
		board.Parent = side[1]
		table.insert(gateHints, board)
	end
end

local function setGate(angle: number, portOffset: number)
	if bridgePart then
		bridgePart.CFrame = bridgeCFrame(angle)
		for _, rail in bridgeRails do
			rail.part.CFrame = bridgePart.CFrame * rail.offset
		end
	end
	if portcullis then
		portcullis:PivotTo(portcullisClosed + Vector3.new(0, portOffset, 0))
	end
end

-- Raise (true) or lower (false) the bridge and drop / lift the portcullis together.
local function moveGate(raise: boolean, instant: boolean)
	bridgeRaised = raise
	for _, prompt in gatePrompts do
		prompt.Enabled = raise
	end
	for _, board in gateHints do
		board.Enabled = raise
	end
	workspace:SetAttribute(TownConfig.GateHint.Attribute, raise) -- the client tells players in town
	local fromAngle = if raise then 0 else math.rad(90)
	local toAngle = if raise then math.rad(90) else 0
	-- the portcullis comes down while the bridge goes up, and the other way round
	local fromPort = portcullisOffset(raise)
	local toPort = portcullisOffset(not raise)
	if instant then
		setGate(toAngle, toPort)
		return
	end
	if bridgePart then
		playSound(TownConfig.BridgeSoundIds, bridgePart, TownConfig.BridgeVolume)
	end
	bridgeAnimating = true
	task.spawn(function()
		local duration = Bridge.RaiseSeconds
		local t0 = os.clock()
		while true do
			local a = math.clamp((os.clock() - t0) / duration, 0, 1)
			local eased = a * a * (3 - 2 * a)
			setGate(fromAngle + (toAngle - fromAngle) * eased, fromPort + (toPort - fromPort) * eased)
			if a >= 1 then
				break
			end
			RunService.Heartbeat:Wait()
		end
		bridgeAnimating = false
	end)
end

---------------------------------------------------------------------------------------------------
-- Town pieces

local function buildFountain(parent: Instance)
	local f = TownConfig.Fountain
	local m = Instance.new("Model")
	m.Name = "Fountain"
	m.Parent = parent
	local c = f.Position
	local r = f.Radius
	local segments = 8
	for i = 0, segments - 1 do
		local a = i * math.pi * 2 / segments
		local edge = 2 * r * math.tan(math.pi / segments) + 0.2
		-- go-live run 2 (5.12): a 1.8 rim trapped a walking hero (steps only clear about 1.2); 1.0 walks out
		local cf = CFrame.new(c) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.5, -r)
		part(m, "Rim", Vector3.new(edge, 1.0, 1.2), cf, Pal.Stone, Enum.Material.Slate)
	end
	landmark(m, "Fountain", "Other")
	local water = TownProps.cylinder(
		m,
		"Water",
		0.3,
		r * 2 - 1,
		CFrame.new(c + Vector3.new(0, 0.8, 0)),
		Color3.fromRGB(80, 150, 180),
		Enum.Material.Glass,
		DECOR
	)
	water.Transparency = 0.15
	water.Reflectance = 0.2
	TownProps.cylinder(m, "Plinth", 3.2, 3.2, CFrame.new(c + Vector3.new(0, 1.6, 0)), Pal.Stone, Enum.Material.Slate)
	TownProps.cylinder(
		m,
		"PlinthTop",
		0.4,
		3.8,
		CFrame.new(c + Vector3.new(0, 3.4, 0)),
		Pal.StoneDark,
		Enum.Material.Slate,
		DECOR
	)
	-- the hero faces the gate (south)
	TownProps.statue(m, CFrame.new(c + Vector3.new(0, 3.6, 0)))
end

local function buildNoticeBoard(parent: Instance)
	local nb = TownConfig.NoticeBoard
	local cf = yawCFrame(nb.Position, nb.Yaw)
	for _, sx in { -1, 1 } do
		part(
			parent,
			"BoardPost",
			Vector3.new(0.5, 6, 0.5),
			cf * CFrame.new(sx * 2.4, 3, 0),
			Pal.WoodDark,
			Enum.Material.Wood
		)
	end
	part(parent, "BoardRoof", Vector3.new(6, 0.4, 1.6), cf * CFrame.new(0, 6.1, 0), Pal.Wood, Enum.Material.Wood, DECOR)
	local board =
		part(parent, "Board", Vector3.new(4.4, 3, 0.3), cf * CFrame.new(0, 3.8, 0), Pal.Wood, Enum.Material.WoodPlanks)
	landmark(board, "Notices", "Other")
	local rng = Random.new(7)
	for i = 1, 5 do
		part(
			parent,
			"Notice",
			Vector3.new(0.9, 1.1, 0.05),
			cf
				* CFrame.new(-1.6 + i * 0.6, 3.8 + rng:NextNumber(-0.8, 0.8), -0.18)
				* CFrame.Angles(0, 0, rng:NextNumber(-0.2, 0.2)),
			Color3.fromRGB(240, 228, 196),
			nil,
			{ decor = true, collide = false }
		)
	end
	TownProps.sign(parent, cf * CFrame.new(0, 5.6, -0.25), "Notices", 3.6)
end

local function buildTrainingYard(parent: Instance)
	local y = TownConfig.TrainingYard
	local yard = Instance.new("Model")
	yard.Name = "TrainingYard"
	yard.Parent = parent
	TownProps.fence(yard, Vector3.new(y.Min.X, 0, y.Min.Y), Vector3.new(y.Min.X, 0, y.Max.Y))
	TownProps.fence(yard, Vector3.new(y.Max.X, 0, y.Min.Y), Vector3.new(y.Max.X, 0, y.Max.Y))
	-- archery target and a weapon rack
	local target = CFrame.new(y.Max.X - 3, 0, y.Min.Y + 2) * CFrame.Angles(0, math.rad(180), 0)
	part(
		yard,
		"TargetStand",
		Vector3.new(0.4, 4, 0.4),
		target * CFrame.new(0, 2, 0.6),
		Pal.WoodDark,
		Enum.Material.Wood,
		DECOR
	)
	for i, color in
		{
			Color3.fromRGB(240, 236, 226),
			Color3.fromRGB(196, 48, 52),
			Color3.fromRGB(240, 236, 226),
			Color3.fromRGB(196, 48, 52),
		}
	do
		local d = 3.6 - (i - 1) * 0.8
		part(
			yard,
			"Target",
			Vector3.new(0.3 + i * 0.02, d, d),
			target * CFrame.new(0, 3.6, -0.1 * i) * CFrame.Angles(0, math.rad(90), 0),
			color,
			nil,
			{ shape = Enum.PartType.Cylinder, decor = true }
		)
	end
	local rack = CFrame.new(y.Min.X + 2, 0, y.Max.Y - 1.5)
	part(yard, "Rack", Vector3.new(4, 0.4, 0.6), rack * CFrame.new(0, 3.2, 0), Pal.WoodDark, Enum.Material.Wood, DECOR)
	for _, sx in { -1.8, 1.8 } do
		part(
			yard,
			"RackLeg",
			Vector3.new(0.4, 3.4, 0.4),
			rack * CFrame.new(sx, 1.7, 0),
			Pal.WoodDark,
			Enum.Material.Wood,
			DECOR
		)
	end
	for i = 0, 3 do
		part(
			yard,
			"Weapon",
			Vector3.new(0.25, 4, 0.25),
			rack * CFrame.new(-1.2 + i * 0.8, 2.2, -0.3) * CFrame.Angles(math.rad(-12), 0, 0),
			Pal.Iron,
			Enum.Material.Metal,
			DECOR
		)
	end
end

local function buildSmithy(parent: Instance)
	local s = TownConfig.Smithy
	local m = Instance.new("Model")
	m.Name = "Smithy"
	m.Parent = parent
	landmark(m, "Smithy", "Forge")
	local w, d = s.Max.X - s.Min.X, s.Max.Y - s.Min.Y
	local center = Vector3.new((s.Min.X + s.Max.X) / 2, 0, (s.Min.Y + s.Max.Y) / 2)
	local cf = CFrame.new(center)
	local h = s.RoofHeight
	part(m, "Floor", Vector3.new(w, 0.6, d), cf * CFrame.new(0, 0, 0), Pal.StoneDark, Enum.Material.Slate)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(
				m,
				"Post",
				Vector3.new(1, h, 1),
				cf * CFrame.new(sx * (w / 2 - 0.5), h / 2, sz * (d / 2 - 0.5)),
				Pal.WoodDark,
				Enum.Material.Wood
			)
		end
	end
	-- back (north) and west walls in stone; open to the plaza
	part(m, "BackWall", Vector3.new(w, h, 1), cf * CFrame.new(0, h / 2, d / 2 - 0.5), Pal.Stone, Enum.Material.Slate)
	part(m, "SideWall", Vector3.new(1, h, d), cf * CFrame.new(-w / 2 + 0.5, h / 2, 0), Pal.Stone, Enum.Material.Slate)
	TownProps.gableRoof(m, cf, w, d, h, 5, Color3.fromRGB(110, 60, 50), 1)
	-- chimney behind the fire (east end of the back wall)
	local chimney = part(
		m,
		"Chimney",
		Vector3.new(3, h + 7, 2.5),
		cf * CFrame.new(w / 2 - 3, (h + 7) / 2, d / 2 - 1.5),
		Pal.StoneDark,
		Enum.Material.Slate
	)
	local top = part(
		m,
		"ChimneyTop",
		Vector3.new(1, 0.2, 1),
		chimney.CFrame * CFrame.new(0, (h + 7) / 2 + 0.3, 0),
		Pal.StoneDark,
		nil,
		{ decor = true, collide = false }
	)
	top.Transparency = 1
	TownProps.smoke(top)
	local smoke = top:FindFirstChildOfClass("Smoke")
	if smoke then
		smoke.Opacity = 0.25
		smoke.Size = 3
	end
	-- tools on the back wall, barrels, a quench trough
	for i = 0, 4 do
		part(
			m,
			"Tool",
			Vector3.new(0.3, 2.6, 0.3),
			cf * CFrame.new(-w / 2 + 4 + i * 1.2, 5.5, d / 2 - 1.15),
			Pal.Iron,
			Enum.Material.Metal,
			DECOR
		)
	end
	TownProps.barrel(m, center + Vector3.new(-w / 2 + 2, 0.3, -d / 2 + 2))
	TownProps.barrel(m, center + Vector3.new(-w / 2 + 2, 0.3, -d / 2 + 4.2))
	part(
		m,
		"Trough",
		Vector3.new(3, 1.4, 1.6),
		cf * CFrame.new(w / 2 - 2, 1, -d / 2 + 2.5),
		Pal.WoodDark,
		Enum.Material.Wood
	)
	TownProps.sign(m, cf * CFrame.new(0, h - 1.2, -d / 2 - 0.6), "Smithy", 6)
end

local function buildHeroesTent(parent: Instance)
	local t = TownConfig.HeroesTent
	local m = Instance.new("Model")
	m.Name = "HeroesTent"
	m.Parent = parent
	landmark(m, "Hall of Heroes", "Trainer")
	local w, d = t.Max.X - t.Min.X, t.Max.Y - t.Min.Y
	local cf = CFrame.new((t.Min.X + t.Max.X) / 2, 0, (t.Min.Y + t.Max.Y) / 2)
	local h = t.Height - 3
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(
				m,
				"Pole",
				Vector3.new(0.5, h, 0.5),
				cf * CFrame.new(sx * (w / 2 - 0.3), h / 2, sz * (d / 2 - 0.3)),
				Pal.WoodDark,
				Enum.Material.Wood
			)
		end
	end
	-- striped canopy: gable roof made of 6 alternating segments
	local segs = 6
	for i = 1, segs do
		local x = -w / 2 - 0.5 + (i - 0.5) * ((w + 1) / segs)
		local color = if i % 2 == 0 then Pal.Plaster else Color3.fromRGB(176, 40, 48)
		TownProps.gableRoof(m, cf * CFrame.new(x, 0, 0), (w + 1) / segs - 1, d, h, 3.5, color, 0.5)
	end
	for _, sx in { -1, 1 } do
		part(
			m,
			"Pennant",
			Vector3.new(0.1, 1.8, 1.2),
			cf * CFrame.new(sx * (w / 2 + 0.3), h + 4.2, 0),
			Pal.Gold,
			Enum.Material.Fabric,
			{ decor = true, collide = false }
		)
	end
	TownProps.sign(m, cf * CFrame.new(0, h - 0.8, -d / 2 - 0.4), "Hall of Heroes", 8)
end

local function buildFarmyard(parent: Instance)
	local f = TownConfig.Farmyard
	local m = Instance.new("Model")
	m.Name = "Farmyard"
	m.Parent = parent
	landmark(m, "Farm", "Other")
	local fence = f.Fence
	TownProps.fence(m, Vector3.new(fence.Min.X, 0, fence.Min.Y), Vector3.new(fence.Max.X, 0, fence.Min.Y))
	TownProps.fence(m, Vector3.new(fence.Max.X, 0, fence.Min.Y), Vector3.new(fence.Max.X, 0, fence.Max.Y))
	TownProps.fence(m, Vector3.new(fence.Min.X + 12, 0, fence.Max.Y), Vector3.new(fence.Max.X, 0, fence.Max.Y))
	-- chicken coop: a small wooden hut on stilts with a ramp
	local cf = yawCFrame(f.Coop.Position, f.Coop.Yaw)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(
				m,
				"Stilt",
				Vector3.new(0.5, 1.5, 0.5),
				cf * CFrame.new(sx * 2.6, 0.75, sz * 2),
				Pal.WoodDark,
				Enum.Material.Wood,
				DECOR
			)
		end
	end
	part(m, "Hut", Vector3.new(6, 3.5, 4.6), cf * CFrame.new(0, 3.25, 0), Pal.Wood, Enum.Material.WoodPlanks)
	TownProps.gableRoof(m, cf, 6, 4.6, 5, 2.4, Color3.fromRGB(196, 160, 88), 0.6)
	part(
		m,
		"Hole",
		Vector3.new(1.4, 1.4, 0.2),
		cf * CFrame.new(0, 2.6, -2.35),
		Color3.fromRGB(30, 24, 20),
		nil,
		{ decor = true }
	)
	part(
		m,
		"Ramp",
		Vector3.new(1.4, 1.5, 3),
		cf * CFrame.new(0, 0.75, -3.8),
		Pal.Wood,
		Enum.Material.Wood,
		{ wedge = true, decor = true }
	)
	for i, pos in f.HayBales do
		TownProps.hayBale(m, pos, i * 23)
	end
	local trough = yawCFrame(f.Trough.Position, f.Trough.Yaw)
	part(m, "Trough", Vector3.new(4, 1.2, 1.6), trough * CFrame.new(0, 0.6, 0), Pal.WoodDark, Enum.Material.Wood)
	local water = part(
		m,
		"TroughWater",
		Vector3.new(3.6, 0.1, 1.2),
		trough * CFrame.new(0, 1.15, 0),
		Color3.fromRGB(80, 150, 180),
		Enum.Material.Glass,
		{ decor = true, collide = false }
	)
	water.Transparency = 0.2
end

local function buildTrees()
	local t = sub("Trees")
	local rng = Random.new(TownConfig.Trees.ForestSeed)
	for _, pos in TownConfig.Trees.Inside do
		TownProps.tree(t, pos, rng)
	end
	local cfg = TownConfig.Trees
	local edge = Moat.Gap + Moat.Width + 1
	local half = TownConfig.Ground.Size / 2 - 6
	local placed, tries = 0, 0
	while placed < cfg.ForestCount and tries < cfg.ForestCount * 30 do
		tries += 1
		local x = rng:NextNumber(-half, half)
		local z = rng:NextNumber(-half, half)
		local p = Vector3.new(x, 0, z)
		local out = if TownOutline.contains(p) then -1 else TownOutline.distance(p) - edge
		local onRoad = math.abs(x) < cfg.RoadClear and z < GATE_Z
		local inCamp = false
		for _, camp in WildConfig.Camps do
			if (Vector3.new(camp.Position.X, 0, camp.Position.Z) - p).Magnitude < cfg.CampClear then
				inCamp = true
				break
			end
		end
		if out > cfg.ForestInner and out < cfg.ForestOuter and not onRoad and not inCamp then
			TownProps.tree(t, Vector3.new(x, 0, z), rng)
			placed += 1
		end
	end
end

local function buildStreetLife()
	local d = sub("Decor")
	for i, pos in TownConfig.LampPosts do
		-- zigzag across the street pairs: (1, 4, 5, 8, ...) when LightEvery = 2
		TownProps.lampPost(d, pos, (i + (i - 1) // 2) % TownConfig.Lamp.LightEvery == 1)
	end
	for _, pos in TownConfig.Braziers do
		TownProps.brazier(d, pos)
	end
	for i, line in TownConfig.Bunting do
		TownProps.bunting(d, line[1], line[2], i)
	end
	buildFountain(d)
	buildNoticeBoard(d)
	buildTrainingYard(d)
	buildSmithy(d)
	buildHeroesTent(d)
	buildFarmyard(d)
	-- barrels and crates by the tavern and the shops
	for _, pos in
		{
			Vector3.new(-23, 0, -92),
			Vector3.new(-23, 0, -94.2),
			Vector3.new(23.5, 0, -88),
			Vector3.new(-22.5, 0, -125),
			Vector3.new(23.5, 0, -122),
		}
	do
		TownProps.barrel(d, pos)
	end
	TownProps.crate(d, CFrame.new(-22.5, 0, -104) * CFrame.Angles(0, 0.3, 0), 2)
	TownProps.crate(d, CFrame.new(-22.5, 2, -104) * CFrame.Angles(0, 0.8, 0), 1.6)
	TownProps.crate(d, CFrame.new(23, 0, -101) * CFrame.Angles(0, 0.5, 0), 2)
end

local function buildPeople()
	local p = sub("People")
	local B = sub("Buildings")
	for i, def in TownConfig.Buildings do
		local building = TownProps.building(B, def, i)
		if def.Sign then
			landmark(building, def.Sign, if def.Kind == "Tavern" or def.Kind == "Shop" then "Shop" else "Other")
		end
		if def.Keeper then
			local cf = yawCFrame(def.Position, def.Yaw) * CFrame.new(-5.2, 0.2, -def.Size.Z / 2 - 3)
			TownProps.person(p, def.Keeper.Name, cf, "Townsfolk", def.Roof, def.Keeper.Lines, i)
		end
	end
	local stalls = sub("Market")
	for i, def in TownConfig.Stalls do
		TownProps.stall(stalls, def, i)
	end
	local first = stalls:FindFirstChild("Stall1")
	if first then
		landmark(first, "Market", "Shop")
	end
	for i, g in TownConfig.Guards do
		TownProps.person(
			p,
			"Town Guard",
			yawCFrame(g.Position, g.Yaw),
			"Guard",
			Color3.fromRGB(120, 122, 130),
			g.Lines,
			i
		)
	end
end

---------------------------------------------------------------------------------------------------
-- Sky + day/night

local function applyLook()
	local L = TownConfig.Lighting
	Lighting.Brightness = L.Brightness
	Lighting.Ambient = L.Ambient
	Lighting.OutdoorAmbient = L.OutdoorAmbient
	Lighting.ColorShift_Top = L.ColorShift_Top
	Lighting.ExposureCompensation = L.ExposureCompensation
	Lighting.FogColor = L.FogColor
	Lighting.FogStart = L.FogStart
	Lighting.FogEnd = L.FogEnd
	local a = Instance.new("Atmosphere")
	a.Name = "TownHaze"
	a.Density = L.Haze.Density
	a.Offset = L.Haze.Offset
	a.Color = L.Haze.Color
	a.Decay = L.Haze.Decay
	a.Glare = L.Haze.Glare
	a.Haze = L.Haze.Haze
	a.Parent = Lighting
	haze = a
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "TownGrade"
	cc.Brightness = L.Grade.Brightness
	cc.Contrast = L.Grade.Contrast
	cc.Saturation = L.Grade.Saturation
	cc.TintColor = L.Grade.TintColor
	cc.Parent = Lighting
	grade = cc
end

-- Another system owns the sky while a run's own Atmosphere is in Lighting
-- (TownConfig.Lighting.RunAtmosphereNames). Arena runs no longer do: their darkness is drawn on the
-- run players' own screens (client ArenaLook, audit 2.12 #1), so day/night keeps going for the open
-- world. An Atmosphere we do not know is left alone: the place file's own one is not a sky owner.
local function skyBusy(): boolean
	for _, child in Lighting:GetChildren() do
		if child:IsA("Atmosphere") and child ~= haze and TownConfig.Lighting.RunAtmosphereNames[child.Name] then
			return true
		end
	end
	return false
end

-- Players who were in the tutorial this session and have not been inside the town since it ended
-- (UiConfig.Tutorial.HoldGateHelpUntilHome). The tutorial's last step happens outside the gate, so
-- the walk BACK needs the same help as the walk out. Set and cleared in tickZones; session only -
-- a rejoining player spawns in town anyway, so there is nothing to save.
local gateHelpHeld: { [Player]: boolean } = {}
-- When each player was first seen in the moat's water, so one misread cannot teleport anyone
-- (Moat.Rescue.ConfirmSeconds). Cleared the moment they are out of it.
local moatSince: { [Player]: number } = {}

-- Asta 5 (first minute): a tutorial player near the gate at night gets the bridge lowered for them
-- (as if they pulled the lever), so a new hero's first walk out never stops at a raised gate.
-- Zora 2: any hero this close (Bridge.AutoOpenStuds) does the same.
local function newcomerAtGate(): boolean
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local helped = TutorialRewardService.isNewcomer(player) or gateHelpHeld[player] == true
		if root and root:IsA("BasePart") then
			local reach = if helped
				then math.max(UiConfig.Tutorial.NewcomerGateStuds, Bridge.AutoOpenStuds)
				else Bridge.AutoOpenStuds
			local flat = Vector3.new(root.Position.X, 0, root.Position.Z - GATE_Z)
			if reach > 0 and flat.Magnitude <= reach then
				return true
			end
		end
	end
	return false
end

local function tickSky()
	local busy = skyBusy()
	if haze then
		haze.Parent = if busy then nil else Lighting
	end
	if grade then
		grade.Enabled = not busy
	end
	if busy then
		return -- keep the gate as it is while a run owns the sky
	end
	local clock = TownClock.clockTime(workspace:GetServerTimeNow())
	Lighting.ClockTime = clock
	if TownClock.isNight(clock) and newcomerAtGate() then
		callDownUntil = math.max(callDownUntil, os.clock() + Bridge.CallDownSeconds)
	end
	local wantRaised = TownClock.isNight(clock) and os.clock() >= callDownUntil
	if wantRaised ~= bridgeRaised and not bridgeAnimating then
		moveGate(wantRaised, false)
	end
end

---------------------------------------------------------------------------------------------------
-- Zones

local function zoneAt(p: Vector3): string?
	if TownOutline.contains(p, Wall.Thickness / 2) then
		return "Town"
	end
	local m = TownConfig.MeadowHalfSize
	if math.abs(p.X) <= m and math.abs(p.Z) <= m then
		return "Meadow"
	end
	-- Zora 2 (Asta Part B 2.12): the walkable grass past the gate road (Ground.South, to z ~-380) is
	-- meadow too; there the Zone went empty and every quest line vanished (the Gate Stone sits on z -260)
	local south = TownConfig.Ground.South
	if
		math.abs(p.X - south.Center.X) <= south.Size.X / 2
		and math.abs(p.Z - south.Center.Y) <= south.Size.Y / 2 + 2
	then
		return "Meadow"
	end
	return nil
end

-- Is this position inside the moat's water band (outside the wall line, between the two banks)?
-- TownOutline.distance is unsigned, so the contains test is what tells the band from the same
-- distance measured inside the town.
local function inMoatBand(position: Vector3): boolean
	if TownOutline.contains(position) then
		return false
	end
	local slack = Moat.Rescue.BandSlackStuds
	local distance = TownOutline.distance(position)
	return distance >= Moat.Gap - slack and distance <= Moat.Gap + Moat.Width + slack
end

-- In the water and unable to get out (no jump in this game, and the banks are a stud high): put
-- them on the road just beyond the bridge's outer end, facing the gate. No damage - this is our
-- geometry, not a fall they chose - and no cooldown: still in the water next tick, out again.
local function rescueFromMoat(player: Player, character: Model, root: BasePart)
	local position = root.Position
	-- WHAT IS UNDER THEM decides it, not how high their root is. The banks and the lowered deck both
	-- top out at BankHeight (1.0) and the water at WaterTop (0.4), so one surface test separates
	-- "standing on something" from "in the water" for every case at once: a body wedged at the water
	-- line, someone upright in the water, someone on a bank, someone crossing the bridge. The root's
	-- own height cannot: a player on the outer bank has a root at 3.7-4.0, exactly where an upright
	-- player in the water is too (QUINN 2.12, the false rescue on the bank). No surface at all under
	-- them - her stuck body reported FloorMaterial Air - counts as in it.
	local inWater = inMoatBand(position)
	if inWater then
		local surface = MovementService.groundY(position)
		inWater = surface == nil or surface <= Moat.Rescue.SurfaceStuds
	end
	if not inWater then
		moatSince[player] = nil
		return
	end
	-- And it has to hold for a tick before anyone is moved: insurance against a single misread.
	local since = moatSince[player]
	if not since then
		moatSince[player] = os.clock()
		return
	end
	if os.clock() - since < Moat.Rescue.ConfirmSeconds then
		return
	end
	moatSince[player] = nil
	local z = GATE_FACE_Z - Bridge.Length - Moat.Rescue.RoadOffsetStuds
	local spot = Vector3.new(0, Moat.BankHeight + Moat.Rescue.StandHeight, z)
	MovementService.exempt(character, 2) -- a server move, so the movement check is told
	character:PivotTo(CFrame.lookAt(spot, spot + Vector3.new(0, 0, 1)))
	print(`[Town] {player.Name} was in the moat; lifted out onto the road`)
end

local function tickZones()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local current = player:GetAttribute("Zone")
		if root and root:IsA("BasePart") then
			if character then
				rescueFromMoat(player, character, root)
			end
			local zone = zoneAt(root.Position)
			-- The gate help's hold: it starts while they are in the tutorial and ends the first time
			-- they are inside the town after it (see gateHelpHeld).
			if UiConfig.Tutorial.HoldGateHelpUntilHome then
				if TutorialRewardService.isNewcomer(player) then
					gateHelpHeld[player] = true
				elseif gateHelpHeld[player] and zone == "Town" then
					gateHelpHeld[player] = nil
				end
			end
			if zone then
				if current ~= zone then
					player:SetAttribute("Zone", zone)
				end
			elseif current == "Town" or current == "Meadow" then
				player:SetAttribute("Zone", nil) -- left the lobby; other systems may set their own
			end
		end
	end
end

---------------------------------------------------------------------------------------------------

function TownService.start()
	folder = Instance.new("Folder")
	folder.Name = TownConfig.FolderName
	folder.Parent = workspace
	buildGround()
	buildWalls()
	buildMoat()
	buildGate()
	buildStreetLife()
	buildPeople()
	buildTrees()
	TownDressing.apply(folder)
	MarketDressing.apply(folder)
	applyLook()

	local clock = TownClock.clockTime(workspace:GetServerTimeNow())
	Lighting.ClockTime = clock
	moveGate(TownClock.isNight(clock), true)

	task.spawn(function()
		while true do
			local ok, err = pcall(tickSky)
			if not ok then
				warn(`TownService sky tick failed: {err}`)
			end
			task.wait(TownConfig.DayNight.UpdateSeconds)
		end
	end)
	task.spawn(function()
		while true do
			local ok, err = pcall(tickZones)
			if not ok then
				warn(`TownService zone tick failed: {err}`)
			end
			task.wait(TownConfig.ZoneCheckSeconds)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		gateHelpHeld[player] = nil -- the hold is per session; do not keep a left player here
		moatSince[player] = nil
	end)
	print(`Town built ({#folder:GetDescendants()} instances)`)
end

return TownService
