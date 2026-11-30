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
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local TownDressing = require(script.Parent.TownDressing)
local TownProps = require(script.Parent.TownProps)

local Pal = TownConfig.Palette
local Bounds = TownConfig.Bounds
local Wall = TownConfig.Wall
local Gate = TownConfig.Gate
local Moat = TownConfig.Moat
local Bridge = TownConfig.Bridge
local part = TownProps.part
local yawCFrame = TownProps.yawCFrame

local DECOR: TownProps.PartOpts = { decor = true }

local TownService = {}

local folder: Folder = nil :: any
local bridgePart: BasePart? = nil
local portcullis: Model? = nil
local gatePrompts: { ProximityPrompt } = {}
local gateHints: { BillboardGui } = {} -- night-only "how to open the gate" signs, both sides
local bridgeRaised = false
local bridgeAnimating = false
local callDownUntil = 0
local haze: Atmosphere? = nil
local grade: ColorCorrectionEffect? = nil

local GATE_FACE_Z = Bounds.MinZ - TownConfig.Tower.Size / 2 -- outer face of the gate towers (bridge hinge)
local GATE_INNER_Z = Bounds.MinZ + TownConfig.Tower.Size / 2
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
	local half = TownConfig.Tower.Size / 2 + 1.5
	for _, t in TownConfig.Tower.Positions do
		if math.abs(p.X - t.X) < half and math.abs(p.Z - t.Z) < half then
			return true
		end
	end
	if math.abs(p.Z - Bounds.MinZ) < 1 and math.abs(p.X) < GATE_TOWER_X + TownConfig.Tower.Size / 2 + 1.5 then
		return true
	end
	return false
end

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

local function buildWalls()
	local w = sub("Walls")
	local H, T = Wall.Height, Wall.Thickness
	local lenX = Bounds.MaxX - Bounds.MinX
	local lenZ = Bounds.MaxZ - Bounds.MinZ
	local midZ = (Bounds.MinZ + Bounds.MaxZ) / 2
	local stone, mat = Pal.Stone, Enum.Material.Slate
	part(w, "WallWest", Vector3.new(T, H, lenZ + T), CFrame.new(Bounds.MinX, H / 2, midZ), stone, mat)
	part(w, "WallEast", Vector3.new(T, H, lenZ + T), CFrame.new(Bounds.MaxX, H / 2, midZ), stone, mat)
	part(w, "WallNorth", Vector3.new(lenX + T, H, T), CFrame.new(0, H / 2, Bounds.MaxZ), stone, mat)
	local southLen = (lenX + T) / 2 - Gate.Width / 2
	for _, side in { -1, 1 } do
		part(
			w,
			"WallSouth",
			Vector3.new(southLen, H, T),
			CFrame.new(side * (Gate.Width / 2 + southLen / 2), H / 2, Bounds.MinZ),
			stone,
			mat
		)
	end
	-- lintel over the gate opening
	part(
		w,
		"GateLintel",
		Vector3.new(Gate.Width, H - Gate.Height, T),
		CFrame.new(0, Gate.Height + (H - Gate.Height) / 2, Bounds.MinZ),
		Pal.StoneDark,
		mat
	)
	part(
		w,
		"GateArch",
		Vector3.new(Gate.Width, 1.2, T + 1),
		CFrame.new(0, Gate.Height + 0.6, Bounds.MinZ),
		Pal.Stone,
		mat,
		DECOR
	)
	-- a stone band along the wall top (inner and outer edge)
	for _, z in { Bounds.MinZ, Bounds.MaxZ } do
		part(w, "Cap", Vector3.new(lenX + T + 1, 0.8, T + 1), CFrame.new(0, H - 0.4, z), Pal.StoneDark, mat, DECOR)
	end
	for _, x in { Bounds.MinX, Bounds.MaxX } do
		part(w, "Cap", Vector3.new(T + 1, 0.8, lenZ + T + 1), CFrame.new(x, H - 0.4, midZ), Pal.StoneDark, mat, DECOR)
	end

	-- merlons on the outer edges
	merlonRow(
		w,
		Vector3.new(Bounds.MinX, 0, Bounds.MinZ),
		Vector3.new(Bounds.MaxX, 0, Bounds.MinZ),
		-Vector3.zAxis,
		nearTower
	)
	merlonRow(
		w,
		Vector3.new(Bounds.MinX, 0, Bounds.MaxZ),
		Vector3.new(Bounds.MaxX, 0, Bounds.MaxZ),
		Vector3.zAxis,
		nearTower
	)
	merlonRow(
		w,
		Vector3.new(Bounds.MinX, 0, Bounds.MinZ),
		Vector3.new(Bounds.MinX, 0, Bounds.MaxZ),
		-Vector3.xAxis,
		nearTower
	)
	merlonRow(
		w,
		Vector3.new(Bounds.MaxX, 0, Bounds.MinZ),
		Vector3.new(Bounds.MaxX, 0, Bounds.MaxZ),
		Vector3.xAxis,
		nearTower
	)

	for i, pos in TownConfig.Tower.Positions do
		tower(w, pos, TownConfig.Tower.Size, TownConfig.Tower.Height, i <= 4)
	end
	for _, side in { -1, 1 } do
		tower(w, Vector3.new(side * GATE_TOWER_X, 0, Bounds.MinZ), TownConfig.Tower.Size, Gate.TowerHeight, true)
	end

	-- stairs up to the wall walk, inside the south wall, both sides of the gate
	local run = Wall.StairStepRun
	local z = Bounds.MinZ + T / 2 + Wall.StairWidth / 2
	for _, side in { -1, 1 } do
		for i = 1, H do
			part(
				w,
				"Stair",
				Vector3.new(run, i, Wall.StairWidth),
				CFrame.new(side * (Wall.StairStartX + (i - 0.5) * run), i / 2, z),
				Pal.StoneDark,
				mat
			)
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Moat, gate threshold, drawbridge, portcullis, bell + lever

local function buildMoat()
	local m = sub("Moat")
	local inner = Moat.Gap
	local outer = Moat.Gap + Moat.Width
	local x0, x1 = Bounds.MinX - outer, Bounds.MaxX + outer
	local z0, z1 = Bounds.MinZ - outer, Bounds.MaxZ + outer
	local y = Moat.WaterTop - 0.5
	local strips = {
		{ Vector3.new((x0 + x1) / 2, y, Bounds.MinZ - (inner + outer) / 2), Vector3.new(x1 - x0, 1, Moat.Width) },
		{ Vector3.new((x0 + x1) / 2, y, Bounds.MaxZ + (inner + outer) / 2), Vector3.new(x1 - x0, 1, Moat.Width) },
		{
			Vector3.new(Bounds.MinX - (inner + outer) / 2, y, (z0 + z1) / 2),
			Vector3.new(Moat.Width, 1, z1 - z0 - Moat.Width * 2),
		},
		{
			Vector3.new(Bounds.MaxX + (inner + outer) / 2, y, (z0 + z1) / 2),
			Vector3.new(Moat.Width, 1, z1 - z0 - Moat.Width * 2),
		},
	}
	for _, s in strips do
		local water = part(m, "Water", s[2], CFrame.new(s[1]), Moat.WaterColor, Enum.Material.Glass)
		water.Reflectance = 0.15
		water.Transparency = 0.08
	end
	-- stone banks (inner + outer rectangles)
	local bh = Moat.BankHeight
	for _, off in { inner - 0.5, outer + 0.5 } do
		local ax0, ax1 = Bounds.MinX - off, Bounds.MaxX + off
		local az0, az1 = Bounds.MinZ - off, Bounds.MaxZ + off
		part(
			m,
			"Bank",
			Vector3.new(ax1 - ax0 + 1, bh, 1),
			CFrame.new((ax0 + ax1) / 2, bh / 2, az0),
			Pal.StoneDark,
			Enum.Material.Slate
		)
		part(
			m,
			"Bank",
			Vector3.new(ax1 - ax0 + 1, bh, 1),
			CFrame.new((ax0 + ax1) / 2, bh / 2, az1),
			Pal.StoneDark,
			Enum.Material.Slate
		)
		part(
			m,
			"Bank",
			Vector3.new(1, bh, az1 - az0),
			CFrame.new(ax0, bh / 2, (az0 + az1) / 2),
			Pal.StoneDark,
			Enum.Material.Slate
		)
		part(
			m,
			"Bank",
			Vector3.new(1, bh, az1 - az0),
			CFrame.new(ax1, bh / 2, (az0 + az1) / 2),
			Pal.StoneDark,
			Enum.Material.Slate
		)
	end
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
	local z = Bounds.MinZ -- inside the wall: lifted, it hides in the lintel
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
		prompt.Triggered:Connect(function()
			callDownUntil = os.clock() + Bridge.CallDownSeconds
			playSound(TownConfig.BellSoundIds, bell, 0.8)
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
		playSound(TownConfig.BridgeSoundIds, bridgePart, 0.8)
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
		local cf = CFrame.new(c) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.9, -r)
		part(m, "Rim", Vector3.new(edge, 1.8, 1.2), cf, Pal.Stone, Enum.Material.Slate)
	end
	landmark(m, "Fountain", "Other")
	local water = TownProps.cylinder(
		m,
		"Water",
		0.3,
		r * 2 - 1,
		CFrame.new(c + Vector3.new(0, 1.2, 0)),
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
		local out =
			math.max(Bounds.MinX - edge - x, x - Bounds.MaxX - edge, Bounds.MinZ - edge - z, z - Bounds.MaxZ - edge)
		local onRoad = math.abs(x) < cfg.RoadClear and z < Bounds.MinZ
		if out > cfg.ForestInner and out < cfg.ForestOuter and not onRoad then
			TownProps.tree(t, Vector3.new(x, 0, z), rng)
			placed += 1
		end
	end
end

local function buildStreetLife()
	local d = sub("Decor")
	for _, pos in TownConfig.LampPosts do
		TownProps.lampPost(d, pos)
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

-- Another system owns the sky while any "<Name>_State" attribute on ReplicatedStorage is not Idle
-- (Stage 1 / Stage 2 runs), or while someone else's Atmosphere is in Lighting.
local function skyBusy(): boolean
	for name, value in ReplicatedStorage:GetAttributes() do
		if string.sub(name, -6) == "_State" and value ~= nil and value ~= "Idle" then
			return true
		end
	end
	for _, child in Lighting:GetChildren() do
		if child:IsA("Atmosphere") and child ~= haze then
			return true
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
	local wantRaised = TownClock.isNight(clock) and os.clock() >= callDownUntil
	if wantRaised ~= bridgeRaised and not bridgeAnimating then
		moveGate(wantRaised, false)
	end
end

---------------------------------------------------------------------------------------------------
-- Zones

local function zoneAt(p: Vector3): string?
	local T = Wall.Thickness / 2
	if p.X > Bounds.MinX + T and p.X < Bounds.MaxX - T and p.Z > Bounds.MinZ + T and p.Z < Bounds.MaxZ - T then
		return "Town"
	end
	local m = TownConfig.MeadowHalfSize
	if math.abs(p.X) <= m and math.abs(p.Z) <= m then
		return "Meadow"
	end
	return nil
end

local function tickZones()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local current = player:GetAttribute("Zone")
		if root and root:IsA("BasePart") then
			local zone = zoneAt(root.Position)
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
	applyLook()

	local clock = TownClock.clockTime(workspace:GetServerTimeNow())
	Lighting.ClockTime = clock
	moveGate(TownClock.isNight(clock), true)

	task.spawn(function()
		while true do
			tickSky()
			task.wait(TownConfig.DayNight.UpdateSeconds)
		end
	end)
	task.spawn(function()
		while true do
			tickZones()
			task.wait(TownConfig.ZoneCheckSeconds)
		end
	end)
	print(`Town built ({#folder:GetDescendants()} instances)`)
end

return TownService
