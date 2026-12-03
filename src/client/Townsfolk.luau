--!strict
-- Townsfolk (Grey 4): the people, kids and animals who live in the walled town. Client only and
-- cosmetic: every client runs its own copy (no network, no server cost). Plain anchored parts in the
-- town's low-poly style, moved with one BulkMoveTo per frame; no Humanoids, no collisions, no shadows.
-- Walkers only use the street graph in TownsfolkConfig, so they never cross a building.
-- Numbers, routes, names and lines: Shared.Config.TownsfolkConfig.

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Cfg = require(ReplicatedStorage.Shared.Config.TownsfolkConfig)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local TownClock = require(ReplicatedStorage.Shared.TownClock)

local localPlayer = Players.LocalPlayer
local Pal = Cfg.Palette
local Nodes = Cfg.Nodes
local Spots = Cfg.Spots
local rng = Random.new()

local Townsfolk = {}

---------------------------------------------------------------------------------------------------
-- Types

type Piece = { part: BasePart, rest: CFrame, group: string }
type Rig = {
	model: Model,
	pieces: { Piece },
	scale: number,
	head: BasePart,
	night: { BasePart }, -- lantern / torch pieces: shown only after dark
	lights: { PointLight },
	prompt: ProximityPrompt?,
}

type Agent = {
	name: string,
	role: string, -- Person.Role, or "Dog" / "Cat"
	person: Cfg.Person?,
	rig: Rig,
	pos: Vector3,
	heading: number,
	faceHeading: number?, -- turn to this when standing still
	speed: number,
	path: { Vector3 },
	node: string, -- street node the current / last trip ends at
	goal: string?, -- what happens on arrival: a Spot name, "Home", "Play", "Post", "Patrol"
	spot: string?, -- reserved Spot
	lastSpot: string?,
	state: string, -- "Walk" | a Spot Kind | "Inside" | "Play" | "Post" | "Patrol" | "Idle" | "Lie" | "Vendor"
	timer: number,
	t: number, -- animation clock
	phase: number, -- walk cycle
	moving: boolean,
	look: number, -- head yaw (relative)
	lookGoal: number,
	hidden: boolean,
	bedtime: number, -- hours of personal clock offset
	home: string,
	blocked: number,
	talkHold: number,
	talkFace: Vector3?,
	gesture: number, -- seconds of a waving / pointing arm left
	bubbleAt: number,
	slot: number, -- which frame a far agent is posed on
	forcePose: boolean, -- pose next frame whatever the distance (just spawned / came out of a door)
	-- kids / dog
	angle: number,
	dir: number,
	radius: number,
	pause: number,
	leader: Agent?, -- dog: its kid; patrol partner: the leading guard
	-- lamplighter
	round: number,
	roundDone: boolean,
	lit: boolean,
}

---------------------------------------------------------------------------------------------------
-- Small helpers

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function headingTo(dir: Vector3): number
	return math.atan2(-dir.X, -dir.Z)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function turnTowards(current: number, goal: number, maxStep: number): number
	local diff = wrap(goal - current)
	return current + math.clamp(diff, -maxStep, maxStep)
end

local function between(range: { number }): number
	return rng:NextNumber(range[1], range[2])
end

local function pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

local function joint(pivot: Vector3, rot: CFrame): CFrame
	return CFrame.new(pivot) * rot * CFrame.new(-pivot)
end

local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local lightCount = 0

---------------------------------------------------------------------------------------------------
-- Rigs (low-poly, same proportions as the town's prop people: TownProps.person)

local function newRig(name: string, scale: number): Rig
	local m = Instance.new("Model")
	m.Name = name
	return {
		model = m,
		pieces = {},
		scale = scale,
		head = nil :: any,
		night = {},
		lights = {},
		prompt = nil,
	}
end

local function add(
	rig: Rig,
	group: string,
	name: string,
	size: Vector3,
	rest: CFrame,
	color: Color3,
	material: Enum.Material?
): BasePart
	local s = rig.scale
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size * s
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = rig.model
	local scaled = CFrame.new(rest.Position * s) * rest.Rotation
	p.CFrame = scaled
	table.insert(rig.pieces, { part = p, rest = scaled, group = group })
	return p
end

local function darker(c: Color3, k: number): Color3
	return Color3.new(math.min(1, c.R * k), math.min(1, c.G * k), math.min(1, c.B * k))
end

local function nightLight(rig: Rig, flame: BasePart)
	table.insert(rig.night, flame)
	flame.Transparency = 1
	if (touchOnly and not Cfg.Lantern.PhoneLight) or lightCount >= Cfg.Lantern.MaxLights then
		return
	end
	lightCount += 1
	local light = Instance.new("PointLight")
	light.Color = Cfg.Lantern.Color
	light.Range = Cfg.Lantern.Range
	light.Brightness = Cfg.Lantern.Brightness
	light.Shadows = false
	light.Enabled = false
	light.Parent = flame
	table.insert(rig.lights, light)
end

-- A hand lantern (ArmL), hidden by day.
local function lantern(rig: Rig)
	local frame = add(rig, "ArmL", "Lantern", Vector3.new(0.6, 0.75, 0.6), CFrame.new(-1.45, 1.55, -0.15), Pal.Iron)
	table.insert(rig.night, frame)
	frame.Transparency = 1
	local glow = add(
		rig,
		"ArmL",
		"LanternGlow",
		Vector3.new(0.42, 0.5, 0.42),
		CFrame.new(-1.45, 1.55, -0.15),
		Cfg.Lantern.Color,
		Enum.Material.Neon
	)
	-- the glass sits just outside the frame so it reads as a glowing box
	glow.Size = Vector3.new(0.66, 0.5, 0.66) * rig.scale
	nightLight(rig, glow)
end

local function torch(rig: Rig)
	local stick = add(rig, "ArmL", "Torch", Vector3.new(0.25, 1.8, 0.25), CFrame.new(-1.45, 2.4, -0.55), Pal.Wood)
	table.insert(rig.night, stick)
	stick.Transparency = 1
	local flame = add(
		rig,
		"ArmL",
		"TorchFlame",
		Vector3.new(0.45, 0.7, 0.45),
		CFrame.new(-1.45, 3.6, -0.55),
		Pal.Flame,
		Enum.Material.Neon
	)
	nightLight(rig, flame)
end

local function buildPerson(def: Cfg.Person, seed: number): Rig
	local kid = def.Role == "Kid"
	local rig = newRig(def.Name, if kid then 0.66 else 1)
	local skin = Pal.Skin[seed % #Pal.Skin + 1]
	local hair = Pal.Hair[(seed * 7) % #Pal.Hair + 1]
	if def.Role == "Elder" then
		hair = Pal.Hair[#Pal.Hair] -- grey
	end
	local clothes = def.Clothes
	local guard = def.Look == "Guard"
	local trousers = if guard then Pal.Iron else Pal.Trousers[(seed * 3) % #Pal.Trousers + 1]
	local skirt = def.Look == "Scarf" or (def.Look == "Hair" and seed % 2 == 0 and not kid)

	-- legs + feet
	for _, side in { -1, 1 } do
		local g = if side < 0 then "LegL" else "LegR"
		add(rig, g, g, Vector3.new(0.9, 2.4, 0.9), CFrame.new(0.5 * side, 1.2, 0), trousers)
		if not touchOnly then -- phones: fewer parts (feet and belt are small details)
			add(
				rig,
				g,
				g .. "Foot",
				Vector3.new(0.95, 0.35, 1.15),
				CFrame.new(0.5 * side, 0.18, -0.12),
				darker(trousers, 0.6)
			)
		end
	end
	-- body
	local body = add(rig, "Torso", "Body", Vector3.new(2.1, 2.5, 1.1), CFrame.new(0, 3.65, 0), clothes)
	if not touchOnly then
		add(rig, "Torso", "Belt", Vector3.new(2.16, 0.3, 1.16), CFrame.new(0, 2.6, 0), darker(clothes, 0.45))
	end
	if skirt then
		add(rig, "Torso", "Skirt", Vector3.new(2.3, 1.5, 1.35), CFrame.new(0, 1.85, 0), darker(clothes, 0.85))
	end
	if def.Role == "Vendor" then
		add(rig, "Torso", "Apron", Vector3.new(1.6, 2.4, 0.1), CFrame.new(0, 3.0, -0.6), Color3.fromRGB(232, 222, 200))
	end
	if guard then
		add(rig, "Torso", "Tabard", Vector3.new(1.5, 2.6, 0.1), CFrame.new(0, 3.5, -0.6), Pal.Banner)
		add(
			rig,
			"Torso",
			"Crest",
			Vector3.new(0.6, 0.6, 0.06),
			CFrame.new(0, 4.1, -0.66) * CFrame.Angles(0, 0, math.rad(45)),
			Pal.Gold
		)
	end
	-- arms + hands
	for _, side in { -1, 1 } do
		local g = if side < 0 then "ArmL" else "ArmR"
		add(rig, g, g, Vector3.new(0.7, 2.3, 0.8), CFrame.new(1.45 * side, 3.7, 0), clothes)
		add(rig, g, g .. "Hand", Vector3.new(0.62, 0.5, 0.62), CFrame.new(1.45 * side, 2.35, 0), skin)
	end
	-- head
	local head = add(rig, "Head", "Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 5.55, 0), skin)
	rig.head = head
	add(rig, "Head", "Eyes", Vector3.new(0.7, 0.18, 0.05), CFrame.new(0, 5.65, -0.62), Color3.fromRGB(30, 26, 24))
	if def.Look == "Hair" or def.Look == "Cap" then
		add(rig, "Head", "Hair", Vector3.new(1.3, 0.45, 1.3), CFrame.new(0, 6.25, 0.05), hair)
		add(
			rig,
			"Head",
			"HairBack",
			Vector3.new(1.3, if skirt then 1.5 else 0.9, 0.3),
			CFrame.new(0, if skirt then 5.5 else 5.75, 0.55),
			hair
		)
	end
	if def.Look == "Cap" then
		add(rig, "Head", "Cap", Vector3.new(1.36, 0.36, 1.36), CFrame.new(0, 6.38, 0.02), darker(clothes, 0.7))
		add(rig, "Head", "CapBrim", Vector3.new(1.2, 0.12, 0.6), CFrame.new(0, 6.24, -0.86), darker(clothes, 0.7))
	elseif def.Look == "Straw" then
		add(rig, "Head", "HatBrim", Vector3.new(2.5, 0.12, 2.5), CFrame.new(0, 6.2, 0), Pal.Straw)
		add(rig, "Head", "HatCrown", Vector3.new(1.3, 0.55, 1.3), CFrame.new(0, 6.5, 0), Pal.Straw)
		add(rig, "Head", "HatBand", Vector3.new(1.34, 0.16, 1.34), CFrame.new(0, 6.32, 0), Pal.Banner)
	elseif def.Look == "Hood" then
		local hood = darker(clothes, 0.8)
		add(rig, "Head", "HoodTop", Vector3.new(1.5, 0.35, 1.5), CFrame.new(0, 6.3, 0.08), hood)
		add(rig, "Head", "HoodBack", Vector3.new(1.5, 1.45, 0.3), CFrame.new(0, 5.6, 0.72), hood)
		add(rig, "Head", "HoodL", Vector3.new(0.18, 1.3, 1.35), CFrame.new(-0.72, 5.6, 0.1), hood)
		add(rig, "Head", "HoodR", Vector3.new(0.18, 1.3, 1.35), CFrame.new(0.72, 5.6, 0.1), hood)
	elseif def.Look == "Scarf" then
		local scarf = darker(clothes, 1.15)
		add(rig, "Head", "Scarf", Vector3.new(1.36, 0.42, 1.36), CFrame.new(0, 6.3, 0.05), scarf)
		add(rig, "Head", "ScarfBack", Vector3.new(1.3, 1.1, 0.3), CFrame.new(0, 5.55, 0.6), scarf)
	elseif def.Look == "Bald" then
		add(rig, "Head", "Fringe", Vector3.new(1.26, 0.4, 0.3), CFrame.new(0, 5.45, 0.58), hair)
		add(rig, "Head", "Beard", Vector3.new(1.0, 0.55, 0.22), CFrame.new(0, 5.12, -0.66), hair)
	elseif guard then
		add(rig, "Head", "Helmet", Vector3.new(1.4, 0.8, 1.4), CFrame.new(0, 6.25, 0), Pal.Iron, Enum.Material.Metal)
		add(rig, "Head", "Plume", Vector3.new(0.3, 0.7, 1.2), CFrame.new(0, 6.9, 0.1), Pal.Banner)
	end
	-- what they carry
	local carry = def.Carry
	if carry == "Basket" then
		add(
			rig,
			"ArmR",
			"Basket",
			Vector3.new(1.1, 0.75, 0.85),
			CFrame.new(1.55, 1.75, -0.1),
			Pal.Basket,
			Enum.Material.Wood
		)
		add(
			rig,
			"ArmR",
			"Apple1",
			Vector3.new(0.38, 0.38, 0.38),
			CFrame.new(1.4, 2.25, -0.2),
			Color3.fromRGB(196, 48, 52)
		)
		add(
			rig,
			"ArmR",
			"Apple2",
			Vector3.new(0.38, 0.38, 0.38),
			CFrame.new(1.75, 2.22, 0.05),
			Color3.fromRGB(120, 170, 60)
		)
	elseif carry == "Sack" then
		add(rig, "Torso", "Sack", Vector3.new(1.6, 1.9, 0.9), CFrame.new(0, 4.0, 1.0), Pal.Sack)
		add(rig, "Torso", "SackTie", Vector3.new(0.7, 0.3, 0.6), CFrame.new(0, 5.05, 1.0), darker(Pal.Sack, 0.7))
	elseif carry == "Cane" then
		add(
			rig,
			"ArmR",
			"Cane",
			Vector3.new(0.22, 2.9, 0.22),
			CFrame.new(1.6, 1.0, -0.55),
			Pal.Wood,
			Enum.Material.Wood
		)
	elseif carry == "Bread" then
		add(rig, "ArmL", "Loaf", Vector3.new(0.65, 0.5, 1.7), CFrame.new(-1.55, 2.75, -0.35), Pal.Bread)
	elseif carry == "Pole" then
		add(rig, "ArmR", "Pole", Vector3.new(0.2, 7, 0.2), CFrame.new(1.6, 4.6, -0.3), Pal.Wood, Enum.Material.Wood)
		add(rig, "ArmR", "PoleHook", Vector3.new(0.2, 0.2, 0.7), CFrame.new(1.6, 8.05, -0.55), Pal.Iron)
		local flame = add(
			rig,
			"ArmR",
			"PoleFlame",
			Vector3.new(0.3, 0.42, 0.3),
			CFrame.new(1.6, 7.85, -0.85),
			Pal.Flame,
			Enum.Material.Neon
		)
		table.insert(rig.night, flame) -- a wick flame only, no extra light
		flame.Transparency = 1
	elseif carry == "Spear" then
		add(rig, "ArmR", "Spear", Vector3.new(0.25, 9, 0.25), CFrame.new(1.9, 4.4, -0.3), Pal.Wood, Enum.Material.Wood)
		add(
			rig,
			"ArmR",
			"SpearTip",
			Vector3.new(0.3, 0.9, 0.3),
			CFrame.new(1.9, 9.3, -0.3) * CFrame.Angles(0, math.rad(45), 0),
			Pal.Iron,
			Enum.Material.Metal
		)
	end
	if def.Role == "Patrol" then
		torch(rig)
	elseif def.NightSpot then
		lantern(rig)
	end
	rig.model.PrimaryPart = body

	-- Tap to talk: the town's own talk bubble (client TownLife, "TownTalker" tag) shows the lines.
	if #def.Lines > 0 then
		rig.model:SetAttribute("TalkLines", table.concat(def.Lines, "|"))
		CollectionService:AddTag(rig.model, "TownTalker")
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "TalkPrompt"
		prompt.ObjectText = def.Name
		prompt.ActionText = "Talk"
		prompt.MaxActivationDistance = TownConfig.Talk.PromptDistance
		prompt.RequiresLineOfSight = false
		prompt.HoldDuration = 0
		-- Zora 2 (Nir's phone video 2.12): two townsfolk "Talk" cards stacked by the fountain.
		-- Small talk shows one at a time (the nearest); shops, quests and the story stay AlwaysShow.
		prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
		prompt.Parent = body
		rig.prompt = prompt
	end
	return rig
end

local function buildDog(): Rig
	local rig = newRig(Cfg.Dog.Name, 1)
	local a, b = Pal.Dog[1], Pal.Dog[2]
	local body = add(rig, "Torso", "Body", Vector3.new(1.25, 1.1, 2.6), CFrame.new(0, 1.75, 0), a)
	add(rig, "Torso", "Belly", Vector3.new(1.1, 0.4, 1.9), CFrame.new(0, 1.25, -0.1), b)
	add(rig, "Torso", "Chest", Vector3.new(1.0, 0.9, 0.3), CFrame.new(0, 1.9, -1.3), b)
	local head = add(rig, "Head", "Head", Vector3.new(1.05, 1.0, 1.05), CFrame.new(0, 2.55, -1.55), a)
	rig.head = head
	add(rig, "Head", "Snout", Vector3.new(0.6, 0.5, 0.7), CFrame.new(0, 2.32, -2.3), b)
	add(rig, "Head", "Nose", Vector3.new(0.28, 0.22, 0.12), CFrame.new(0, 2.48, -2.66), Color3.fromRGB(30, 26, 24))
	add(rig, "Head", "Eyes", Vector3.new(0.7, 0.14, 0.05), CFrame.new(0, 2.75, -2.08), Color3.fromRGB(30, 26, 24))
	for _, side in { -1, 1 } do
		add(
			rig,
			"Head",
			"Ear",
			Vector3.new(0.28, 0.6, 0.3),
			CFrame.new(0.42 * side, 2.85, -1.35) * CFrame.Angles(0, 0, math.rad(25 * side)),
			darker(a, 0.7)
		)
	end
	add(
		rig,
		"Tail",
		"Tail",
		Vector3.new(0.24, 0.24, 1.1),
		CFrame.new(0, 2.45, 1.65) * CFrame.Angles(math.rad(35), 0, 0),
		a
	)
	for _, leg in { { "LegFL", -1, -0.9 }, { "LegFR", 1, -0.9 }, { "LegBL", -1, 0.9 }, { "LegBR", 1, 0.9 } } do
		local name, side, z = leg[1] :: string, leg[2] :: number, leg[3] :: number
		add(rig, name, name, Vector3.new(0.36, 1.25, 0.36), CFrame.new(0.38 * side, 0.62, z), a)
		add(rig, name, name .. "Paw", Vector3.new(0.4, 0.22, 0.48), CFrame.new(0.38 * side, 0.11, z - 0.06), b)
	end
	rig.model.PrimaryPart = body
	return rig
end

local function buildCat(): Rig
	local rig = newRig(Cfg.Cat.Name, 1)
	local a, b = Pal.Cat[1], Pal.Cat[2]
	local body = add(rig, "Torso", "Body", Vector3.new(0.8, 0.75, 1.8), CFrame.new(0, 1.12, 0), a)
	add(rig, "Torso", "Stripe", Vector3.new(0.82, 0.2, 0.3), CFrame.new(0, 1.42, 0.3), darker(a, 0.7))
	add(rig, "Torso", "Chest", Vector3.new(0.6, 0.6, 0.2), CFrame.new(0, 1.15, -0.85), b)
	local head = add(rig, "Head", "Head", Vector3.new(0.8, 0.72, 0.72), CFrame.new(0, 1.62, -1.1), a)
	rig.head = head
	add(rig, "Head", "Muzzle", Vector3.new(0.4, 0.28, 0.2), CFrame.new(0, 1.5, -1.5), b)
	add(rig, "Head", "Eyes", Vector3.new(0.5, 0.12, 0.05), CFrame.new(0, 1.72, -1.47), Color3.fromRGB(90, 140, 40))
	for _, side in { -1, 1 } do
		add(
			rig,
			"Head",
			"Ear",
			Vector3.new(0.22, 0.34, 0.14),
			CFrame.new(0.24 * side, 2.08, -1.05) * CFrame.Angles(0, 0, math.rad(-15 * side)),
			a
		)
	end
	add(
		rig,
		"Tail",
		"Tail",
		Vector3.new(0.17, 1.3, 0.17),
		CFrame.new(0, 1.85, 1.05) * CFrame.Angles(math.rad(-20), 0, 0),
		a
	)
	for _, leg in { { "LegFL", -1, -0.6 }, { "LegFR", 1, -0.6 }, { "LegBL", -1, 0.6 }, { "LegBR", 1, 0.6 } } do
		local name, side, z = leg[1] :: string, leg[2] :: number, leg[3] :: number
		add(rig, name, name, Vector3.new(0.24, 0.78, 0.24), CFrame.new(0.24 * side, 0.39, z), if z < 0 then b else a)
	end
	rig.model.PrimaryPart = body
	return rig
end

---------------------------------------------------------------------------------------------------
-- Street graph: next hop between any two nodes (Floyd-Warshall once; the graph is ~35 nodes)

local nextHop: { [string]: { [string]: string } } = {}

local function buildGraph()
	local names = {}
	for name in Nodes do
		table.insert(names, name)
	end
	local dist: { [string]: { [string]: number } } = {}
	for _, a in names do
		dist[a] = {}
		nextHop[a] = {}
		dist[a][a] = 0
		nextHop[a][a] = a
	end
	for _, e in Cfg.Edges do
		local a, b = e[1], e[2]
		local d = (Nodes[a] - Nodes[b]).Magnitude
		dist[a][b], dist[b][a] = d, d
		nextHop[a][b], nextHop[b][a] = b, a
	end
	for _, k in names do
		for _, i in names do
			local ik = dist[i][k]
			if ik then
				for _, j in names do
					local kj = dist[k][j]
					if kj and (dist[i][j] == nil or ik + kj < dist[i][j]) then
						dist[i][j] = ik + kj
						nextHop[i][j] = nextHop[i][k]
					end
				end
			end
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Bubbles + sounds

local activeBubbles = 0
local liveBubbles: { [Instance]: boolean } = {}
local cameraPos = Vector3.zero

local function closeBubble(gui: Instance)
	if liveBubbles[gui] then
		liveBubbles[gui] = nil
		activeBubbles -= 1
	end
	gui:Destroy()
end

local function near(pos: Vector3): boolean
	return (pos - cameraPos).Magnitude < Cfg.Bubbles.Range
end

local function bubble(head: BasePart?, text: string, small: boolean?)
	if not head or not head.Parent or activeBubbles >= Cfg.Bubbles.MaxAtOnce then
		return
	end
	-- a tap-to-talk bubble (TownLife) is showing: don't cover it
	if head:FindFirstChild("TalkBubble") then
		return
	end
	local old = head:FindFirstChild("AmbientBubble")
	if old then
		closeBubble(old)
	end
	activeBubbles += 1
	local gui = Instance.new("BillboardGui")
	gui.Name = "AmbientBubble"
	-- sized in studs (scale), so far-away bubbles shrink instead of covering signs and roofs
	-- (Studio 1.12: fixed-pixel bubbles overlapped and hid the MARKET arch)
	local size = if small then Cfg.Bubbles.SmallSize else Cfg.Bubbles.Size
	gui.Size = UDim2.fromScale(size.X, size.Y)
	gui.StudsOffset = Vector3.new(0, 2.2, 0)
	gui.MaxDistance = Cfg.Bubbles.Range
	gui.Adornee = head
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(250, 244, 228)
	frame.BackgroundTransparency = 0.12
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = frame
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextColor3 = Color3.fromRGB(60, 46, 36)
	label.TextWrapped = true
	label.TextScaled = true
	label.Text = text
	label.Parent = frame
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 20
	limit.Parent = label
	gui.Parent = head
	liveBubbles[gui] = true
	task.delay(Cfg.Bubbles.Seconds, function()
		closeBubble(gui)
	end)
end

local function playSound(name: string, at: BasePart?)
	local def = (Cfg.Sounds :: any)[name]
	if not def or #def.Ids == 0 or not at or not at.Parent then
		return
	end
	local key = "TF_" .. name
	local sound = at:FindFirstChild(key)
	if not sound then
		local s = Instance.new("Sound")
		s.Name = key
		s.Volume = def.Volume
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMaxDistance = def.Range
		s.RollOffMinDistance = 6
		s.Parent = at
		sound = s
	end
	if sound and sound:IsA("Sound") then
		sound.SoundId = `rbxassetid://{pick(def.Ids)}`
		sound:Play()
	end
end

---------------------------------------------------------------------------------------------------
-- Agents

local agents: { Agent } = {}
local byName: { [string]: Agent } = {}
local spotBusy: { [string]: Agent } = {}
local folder: Folder
local clock = 12
local nightAmount = 0

local function newAgent(name: string, role: string, rig: Rig, home: string, person: Cfg.Person?): Agent
	local a: Agent = {
		name = name,
		role = role,
		person = person,
		rig = rig,
		pos = Nodes[home] or Vector3.zero,
		heading = 0,
		faceHeading = nil,
		speed = Cfg.Speed.Walk,
		path = {},
		node = home,
		goal = nil,
		spot = nil,
		lastSpot = nil,
		state = "Idle",
		timer = 0,
		t = rng:NextNumber(0, 10),
		phase = 0,
		moving = false,
		look = 0,
		lookGoal = 0,
		hidden = false,
		bedtime = between(Cfg.Day.BedtimeJitter),
		home = home,
		blocked = 0,
		talkHold = 0,
		talkFace = nil,
		gesture = 0,
		bubbleAt = os.clock() + rng:NextNumber(3, 10),
		slot = #agents % Cfg.Update.FarStep,
		forcePose = true,
		angle = 0,
		dir = 1,
		radius = Cfg.Kids.Radius,
		pause = 0,
		leader = nil,
		round = 0,
		roundDone = false,
		lit = false,
	}
	rig.model.Parent = folder
	table.insert(agents, a)
	byName[name] = a
	return a
end

local function setHidden(a: Agent, hidden: boolean)
	if a.hidden == hidden then
		return
	end
	a.hidden = hidden
	a.rig.model.Parent = if hidden then nil else folder
	a.forcePose = not hidden
	if hidden and a.spot then
		spotBusy[a.spot] = nil
		a.spot = nil
	end
end

-- Personal "go home" test: the town's night, shifted by this person's bedtime offset.
local function homeTime(a: Agent): boolean
	return TownClock.isNight((clock - a.bedtime) % 24)
end

-- Plan a trip along the street graph to node `to`, then (optionally) on to a free point.
local function travel(a: Agent, to: string, final: Vector3?, goal: string?)
	table.clear(a.path)
	local here = a.node
	local start = Nodes[here]
	if start and (flat(a.pos - start)).Magnitude > 0.6 then
		table.insert(a.path, start)
	end
	local hops = nextHop[here]
	if hops and hops[to] then
		local cur = here
		local guard = 0
		while cur ~= to and guard < 64 do
			cur = nextHop[cur][to]
			table.insert(a.path, Nodes[cur])
			guard += 1
		end
	end
	if final then
		table.insert(a.path, final)
	end
	a.node = to
	a.goal = goal
	a.state = "Walk"
	a.faceHeading = nil
end

local function releaseSpot(a: Agent)
	if a.spot then
		if spotBusy[a.spot] == a then
			spotBusy[a.spot] = nil
		end
		a.lastSpot = a.spot
		a.spot = nil
	end
end

local function goToSpot(a: Agent, name: string)
	local spot = Spots[name]
	releaseSpot(a)
	spotBusy[name] = a
	a.spot = name
	travel(a, spot.At, spot.Pos, name)
end

-- Pick a free spot this person likes (weights per Kind), not the one they just left unless it is the
-- only one free.
local function chooseSpot(a: Agent, likes: { [string]: number }, allowLast: boolean?): string?
	local total = 0
	local options: { { name: string, w: number } } = {}
	for name, spot in Spots do
		local w = likes[spot.Kind]
		if w and not spotBusy[name] and (allowLast or name ~= a.lastSpot) then
			if spot.Kind == "Chat" and spot.Pair then
				local other = spotBusy[spot.Pair]
				if other and other.state == "Chat" then
					w *= 4 -- someone is waiting there: go and talk to them
				end
			end
			total += w
			table.insert(options, { name = name, w = w })
		end
	end
	if total <= 0 then
		return if allowLast then nil else chooseSpot(a, likes, true)
	end
	local r = rng:NextNumber(0, total)
	for _, o in options do
		r -= o.w
		if r <= 0 then
			return o.name
		end
	end
	return options[#options].name
end

local function arriveAtSpot(a: Agent, name: string)
	local spot = Spots[name]
	a.state = spot.Kind
	a.faceHeading = headingTo(flat(spot.Face - spot.Pos))
	local d = (Cfg.Durations :: any)[spot.Kind]
	a.timer = if type(d) == "table" then between(d) else 8
	if spot.Kind == "Chat" then
		a.timer = between(Cfg.Durations.ChatWait)
		local other = spot.Pair and spotBusy[spot.Pair]
		if other and other.state == "Chat" then
			-- both here now: a proper conversation for both
			local talk = between(Cfg.Durations.Chat)
			a.timer = talk
			other.timer = math.max(other.timer, talk)
		end
	end
end

local function partnerOf(a: Agent): Agent?
	local spot = a.spot and Spots[a.spot]
	local other = spot and spot.Pair and spotBusy[spot.Pair]
	if other and other.state == "Chat" and other.spot == spot.Pair then
		return other
	end
	return nil
end

---------------------------------------------------------------------------------------------------
-- Deciding what to do next (people with spot routines)

local function decide(a: Agent)
	local person = a.person
	if not person then
		return
	end
	if person.NightSpot and homeTime(a) then
		if a.spot ~= person.NightSpot then
			if spotBusy[person.NightSpot] and spotBusy[person.NightSpot] ~= a then
				spotBusy[person.NightSpot].timer = 0 -- make room: they are the night owls' table
				releaseSpot(spotBusy[person.NightSpot])
			end
			goToSpot(a, person.NightSpot)
		else
			a.state = "Chat"
			a.timer = 20
		end
		return
	end
	if homeTime(a) then
		releaseSpot(a)
		travel(a, a.home, nil, "Home")
		return
	end
	local likes = Cfg.Likes[person.Role] or Cfg.Likes.Shopper
	releaseSpot(a)
	local name = chooseSpot(a, likes)
	if name then
		goToSpot(a, name)
	else
		a.state = "Idle"
		a.timer = rng:NextNumber(2, 5)
	end
end

-- Put a person straight onto a free spot (start of the session: the town is already busy).
local function placeAtSpot(a: Agent)
	local person = a.person
	if not person then
		return
	end
	local likes = Cfg.Likes[person.Role] or Cfg.Likes.Shopper
	local name = chooseSpot(a, likes)
	if not name then
		return
	end
	local spot = Spots[name]
	spotBusy[name] = a
	a.spot = name
	a.node = spot.At
	a.pos = spot.Pos
	arriveAtSpot(a, name)
	a.heading = a.faceHeading or 0
	a.timer *= rng:NextNumber(0.3, 1)
end

---------------------------------------------------------------------------------------------------
-- Moving

local players: { Vector3 } = {}

local function nearestPlayer(pos: Vector3, range: number): Vector3?
	local best, bestD = nil, range
	for _, p in players do
		local d = (flat(p - pos)).Magnitude
		if d < bestD then
			best, bestD = p, d
		end
	end
	return best
end

-- Walk along a.path. Returns true on arrival (path empty).
local function walk(a: Agent, dt: number): boolean
	local target = a.path[1]
	if not target then
		return true
	end
	-- a player right in the way: wait a moment (nobody collides, so after that just walk on)
	-- (blocked < 0: they already waited, and ignore players for a few seconds while walking on)
	if a.blocked < 0 then
		a.blocked = math.min(0, a.blocked + dt)
	else
		local forward = Vector3.new(-math.sin(a.heading), 0, -math.cos(a.heading))
		local inWay = false
		for _, p in players do
			local off = flat(p - a.pos)
			local d = off.Magnitude
			if d < Cfg.Player.BlockRange and d > 0.01 and off.Unit:Dot(forward) > 0.5 then
				inWay = true
				break
			end
		end
		if inWay then
			a.blocked += dt
			if a.blocked < Cfg.Player.BlockWait then
				return false
			end
			a.blocked = -3
		else
			a.blocked = 0
		end
	end
	local off = flat(target - a.pos)
	local d = off.Magnitude
	if d < 0.25 then
		table.remove(a.path, 1)
		return #a.path == 0
	end
	local step = math.min(a.speed * dt, d)
	a.heading = turnTowards(a.heading, headingTo(off), Cfg.Speed.TurnRate * dt)
	a.pos += off.Unit * step
	a.phase += step * 1.25 / a.rig.scale
	a.moving = true
	return false
end

local function faceTowards(a: Agent, dt: number)
	if a.faceHeading then
		a.heading = turnTowards(a.heading, a.faceHeading, Cfg.Speed.TurnRate * 0.6 * dt)
	end
end

---------------------------------------------------------------------------------------------------
-- Role logic

local function thinkPerson(a: Agent, dt: number)
	if a.state == "Inside" then
		if not homeTime(a) then
			setHidden(a, false)
			a.pos = Nodes[a.home]
			a.node = a.home
			decide(a)
		end
		return
	end
	if a.state == "Walk" then
		if walk(a, dt) then
			local goal = a.goal
			a.goal = nil
			if goal == "Home" then
				a.state = "Inside"
				playSound("Door", a.rig.head)
				setHidden(a, true)
			elseif goal and Spots[goal] and spotBusy[goal] == a then
				arriveAtSpot(a, goal)
			else -- (someone took the spot meanwhile, e.g. the night owls: choose again)
				a.state = "Idle"
				a.timer = 2
			end
		end
		return
	end
	faceTowards(a, dt)
	a.timer -= dt
	if a.state == "Chat" then
		local other = partnerOf(a)
		if other then
			-- the "1" half of a chat spot runs the dialogue
			local spot = a.spot or ""
			if string.sub(spot, -1) == "1" and os.clock() >= a.bubbleAt then
				a.bubbleAt = os.clock() + between(Cfg.Bubbles.ChatEvery)
				if near(a.pos) then
					local lines = pick(Cfg.Dialogues)
					bubble(a.rig.head, lines[1])
					a.gesture = 1.6
					local partner = other
					task.delay(Cfg.Bubbles.ReplyDelay, function()
						if partner.state == "Chat" and not partner.hidden then
							bubble(partner.rig.head, lines[2])
							partner.gesture = 1.6
							if rng:NextNumber() < 0.4 then
								playSound("Laugh", partner.rig.head)
							end
						end
					end)
				end
			end
		elseif a.timer > Cfg.Durations.ChatWait[2] then
			a.timer = between(Cfg.Durations.ChatWait) -- the partner left: wait a little, then go too
		end
	end
	if a.state == "Browse" and a.gesture <= 0 and rng:NextNumber() < dt * 0.15 then
		a.gesture = 1.2 -- points at the goods
	end
	if a.timer <= 0 then
		decide(a)
	end
end

local function thinkVendor(a: Agent, dt: number, stall: number)
	local night = homeTime(a)
	if night ~= a.hidden then
		setHidden(a, night) -- the stall closes for the night
	end
	if a.hidden then
		return
	end
	a.timer -= dt
	if a.timer <= 0 then
		a.timer = between(Cfg.Bubbles.HawkEvery)
		local def = TownConfig.Stalls[stall]
		local calls = def and Cfg.Hawks[def.Goods]
		if calls and near(a.pos) then
			bubble(a.rig.head, pick(calls))
			playSound("Hawker", a.rig.head)
			a.gesture = 1.8
		end
	end
end

local function thinkPatrol(a: Agent, dt: number)
	local lead = a.leader
	if lead then
		-- the second guard keeps step beside the first
		local right = Vector3.new(math.cos(lead.heading), 0, -math.sin(lead.heading))
		local goal = lead.pos + right * 2.2
		local off = flat(goal - a.pos)
		local d = off.Magnitude
		if d > 0.05 then
			local step = math.min(d, (Cfg.Speed.Patrol + d * 2) * dt)
			a.pos += off.Unit * step
		end
		a.heading = turnTowards(a.heading, lead.heading, Cfg.Speed.TurnRate * dt)
		a.moving = lead.moving
		a.phase = lead.phase
		a.state = lead.state
		a.lookGoal = -lead.lookGoal
		return
	end
	if a.state == "Walk" then
		if walk(a, dt) then
			a.state = "Patrol"
			a.timer = between(Cfg.Durations.PatrolPause)
		end
		return
	end
	-- pause at the end of the street, look around, then walk back
	a.timer -= dt
	a.lookGoal = math.sin(a.t * 0.7) * 0.9
	if a.timer <= 0 then
		local route = Cfg.PatrolRoute
		local to = if a.node == route[1] then route[2] else route[1]
		travel(a, to, nil, "Patrol")
	end
end

local forceRound = false -- Studio test hook ("lamps")

local function thinkLamplighter(a: Agent, dt: number)
	if a.state == "Inside" then
		local dusk = clock >= Cfg.Day.Lamplighter.From and clock < Cfg.Day.Lamplighter.Until
		if forceRound or (dusk and not a.roundDone) then
			forceRound = false
			setHidden(a, false)
			a.node = Cfg.LampRoundStart
			a.pos = Nodes[a.node]
			a.round = 1
			table.clear(a.path)
			table.insert(a.path, Cfg.LampRound[1])
			a.state = "Walk"
			a.goal = "Post"
		elseif not dusk and clock > 6 and clock < 12 then
			a.roundDone = false -- a new day: tonight's round is still to do
		end
		return
	end
	if a.state == "Walk" then
		if walk(a, dt) then
			if a.goal == "Post" then
				a.state = "Post"
				a.timer = Cfg.Durations.Post
				local lampX = if a.pos.X < 0 then -10.5 else 10.5
				a.faceHeading = headingTo(Vector3.new(lampX - a.pos.X, 0, 0))
				a.gesture = Cfg.Durations.Post
			elseif a.goal == "Home" then
				a.state = "Inside"
				a.roundDone = true
				setHidden(a, true)
			end
		end
		return
	end
	faceTowards(a, dt)
	a.timer -= dt
	if a.timer <= 0 then
		a.round += 1
		local nextPost = Cfg.LampRound[a.round]
		if nextPost then
			table.clear(a.path)
			table.insert(a.path, nextPost)
			a.state = "Walk"
			a.goal = "Post"
		else
			-- round done: from the last lamp (by the fountain end) home along the streets
			a.node = "S5"
			travel(a, a.home, nil, "Home")
		end
	end
end

local kids: { Agent } = {}
local itKid = 1
local reverseAt = 0

local function ringPos(angle: number, radius: number): Vector3
	local c = Cfg.Kids.Center
	return Vector3.new(c.X + math.sin(angle) * radius, 0, c.Z + math.cos(angle) * radius)
end

local function ringAngle(pos: Vector3): number
	local c = Cfg.Kids.Center
	return math.atan2(pos.X - c.X, pos.Z - c.Z)
end

local function moveOnRing(a: Agent, dt: number, speed: number, dir: number)
	a.angle += dir * speed * dt / a.radius
	local goal = ringPos(a.angle, a.radius)
	local off = flat(goal - a.pos)
	if off.Magnitude > 0.01 then
		a.heading = turnTowards(a.heading, headingTo(off), Cfg.Speed.TurnRate * 1.5 * dt)
		a.phase += off.Magnitude * 1.25 / a.rig.scale
	end
	a.pos = goal
	a.moving = true
end

local function thinkKid(a: Agent, dt: number, index: number)
	local entry = Cfg.Kids.Entry
	if a.state == "Inside" then
		if not homeTime(a) then
			setHidden(a, false)
			a.pos = Nodes[a.home]
			a.node = a.home
			a.speed = Cfg.Speed.KidWalk
			travel(a, entry, nil, "Play")
		end
		return
	end
	if a.state == "Walk" then
		if walk(a, dt) then
			if a.goal == "Home" then
				a.state = "Inside"
				setHidden(a, true)
			else
				a.state = "Play"
				a.angle = ringAngle(a.pos)
				a.speed = Cfg.Speed.Kid
			end
		end
		return
	end
	if a.state == "Leave" then
		-- run round the fountain to the street before leaving (never through the fountain)
		local goalAngle = ringAngle(Nodes[entry])
		local diff = wrap(goalAngle - a.angle)
		if math.abs(diff) < 0.12 then
			a.node = entry
			a.speed = Cfg.Speed.KidWalk
			travel(a, a.home, nil, "Home")
		else
			moveOnRing(a, dt, Cfg.Speed.KidWalk * 1.4, if diff > 0 then 1 else -1)
		end
		return
	end
	-- Play: tag round the fountain
	if homeTime(a) then
		a.state = "Leave"
		if itKid == index then
			itKid = (index % #kids) + 1
		end
		return
	end
	if a.pause > 0 then
		a.pause -= dt
		a.moving = false
		return
	end
	local it = kids[itKid]
	if it == a then
		local now = os.clock()
		if now >= reverseAt then
			reverseAt = now + between(Cfg.Kids.ReverseEvery)
			a.dir = -a.dir
		end
		moveOnRing(a, dt, Cfg.Speed.Kid, a.dir)
		for i, other in kids do
			if other ~= a and other.state == "Play" and other.pause <= 0 then
				if math.abs(wrap(other.angle - a.angle)) < Cfg.Kids.TagRange then
					itKid = i
					other.pause = Cfg.Kids.TagPause
					a.dir = -a.dir
					other.dir = -a.dir
					reverseAt = now + between(Cfg.Kids.ReverseEvery)
					if near(a.pos) and os.clock() >= a.bubbleAt then
						a.bubbleAt = os.clock() + between(Cfg.Bubbles.KidEvery)
						bubble(a.rig.head, pick(Cfg.KidShouts), true)
						playSound("KidsLaugh", a.rig.head)
					end
					break
				end
			end
		end
	elseif it and it.state == "Play" then
		-- run away from whoever is "it", a little slower than them
		local away = wrap(a.angle - it.angle)
		moveOnRing(a, dt, Cfg.Speed.Kid * 0.9, if away >= 0 then 1 else -1)
	else
		moveOnRing(a, dt, Cfg.Speed.KidWalk, a.dir)
	end
end

local barkAt = 0

local function thinkDog(a: Agent, dt: number)
	local kid = a.leader
	if not kid then
		return
	end
	-- bark at a player who comes close (a happy bark)
	local now = os.clock()
	if now >= barkAt and nearestPlayer(a.pos, Cfg.Player.DogBarkRange) and near(a.pos) then
		barkAt = now + Cfg.Player.DogBarkCooldown
		bubble(a.rig.head, Cfg.DogBark, true)
		playSound("DogBark", a.rig.head)
		a.gesture = 2
	end
	if kid.hidden then
		-- waits at the family's door all night
		local spot = Nodes[kid.home] + Vector3.new(1.6, 0, 1.6)
		local off = flat(spot - a.pos)
		if off.Magnitude > 0.3 then
			local step = math.min(off.Magnitude, Cfg.Speed.KidWalk * dt)
			a.heading = turnTowards(a.heading, headingTo(off), Cfg.Speed.TurnRate * dt)
			a.pos += off.Unit * step
			a.phase += step * 1.6
			a.moving = true
			a.state = "Walk"
		else
			a.state = "Lie"
			a.faceHeading = headingTo(Vector3.new(1, 0, 0))
			faceTowards(a, dt)
		end
		return
	end
	if kid.state == "Play" then
		a.radius = Cfg.Kids.Radius + 1.2
		local goal = kid.angle - kid.dir * Cfg.Kids.DogLag
		local diff = wrap(goal - a.angle)
		local maxStep = Cfg.Speed.Dog * dt / a.radius
		a.angle += math.clamp(diff, -maxStep, maxStep)
		local off = flat(ringPos(a.angle, a.radius) - a.pos)
		local d = off.Magnitude
		if d > 0.02 then
			local step = math.min(d, Cfg.Speed.Dog * 1.3 * dt)
			a.heading = turnTowards(a.heading, headingTo(off), Cfg.Speed.TurnRate * 1.5 * dt)
			a.pos += off.Unit * step
			a.phase += step * 1.6
			a.moving = true
		end
		a.state = "Play"
		return
	end
	-- trot behind the kid
	local back = Vector3.new(math.sin(kid.heading), 0, math.cos(kid.heading))
	local right = Vector3.new(math.cos(kid.heading), 0, -math.sin(kid.heading))
	local goalPos = kid.pos + back * 2.2 + right * 0.9
	local off = flat(goalPos - a.pos)
	local d = off.Magnitude
	if d > 0.4 then
		local step = math.min(d, math.min(Cfg.Speed.Dog, d * 3) * dt)
		a.heading = turnTowards(a.heading, headingTo(off), Cfg.Speed.TurnRate * dt)
		a.pos += off.Unit * step
		a.phase += step * 1.6
		a.moving = true
	else
		a.moving = false
	end
	a.angle = ringAngle(a.pos)
	a.state = "Walk"
end

local function thinkCat(a: Agent, dt: number)
	if a.state == "Walk" then
		if walk(a, dt) then
			a.state = "Cat"
			a.speed = Cfg.Speed.Cat
			if a.goal and Spots[a.goal] then
				arriveAtSpot(a, a.goal)
			end
			a.goal = nil
		end
		return
	end
	faceTowards(a, dt)
	a.timer -= dt
	local scared = nearestPlayer(a.pos, Cfg.Player.CatFleeRange) ~= nil
	if scared or a.timer <= 0 then
		releaseSpot(a)
		local name = chooseSpot(a, { Cat = 1 })
		if name then
			if scared then
				a.speed = Cfg.Speed.CatRun
				if near(a.pos) and rng:NextNumber() < 0.5 then
					playSound("Meow", a.rig.head)
				end
			end
			goToSpot(a, name)
		else
			a.timer = 5
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Posing

local partsBuf: { BasePart } = {}
local cframesBuf: { CFrame } = {}

local function emit(rig: Rig, root: CFrame, xf: { [string]: CFrame })
	for _, piece in rig.pieces do
		local g = xf[piece.group]
		table.insert(partsBuf, piece.part)
		table.insert(cframesBuf, if g then root * g * piece.rest else root * piece.rest)
	end
end

local function poseHuman(a: Agent)
	local s = a.rig.scale
	local person = a.person
	local carry = person and person.Carry
	local kid = a.role == "Kid"
	local t = a.t
	local legL, legR, armL, armR = 0, 0, 0, 0
	local armLz, armRz = 0.04, 0.04
	local lean, bob, pitch = 0, 0, 0
	local y = Cfg.Ground
	local sitting = a.state == "Sit"

	if a.moving then
		local amp = if kid then 0.85 elseif a.role == "Elder" then 0.32 else 0.55
		local sw = math.sin(a.phase) * amp
		legL, legR = sw, -sw
		armL, armR = -sw * 0.8, sw * 0.8
		bob = math.abs(math.cos(a.phase)) * 0.1 * s * (if kid then 2 else 1)
		if kid then
			lean = -0.18
		end
	else
		lean = math.sin(t * 1.7) * 0.015 -- breathing
	end

	if sitting then
		legL, legR = 1.15, 1.15
		armL, armR = -0.55, -0.55
		armLz, armRz = -0.1, -0.1
		y = Cfg.Seat.RimTop + 0.45 * s - 2.4 * s
		pitch = math.sin(t * 0.4) * 0.05
	elseif a.state == "Browse" then
		lean = -0.1
		pitch = -0.28 + math.sin(t * 0.9) * 0.06
	elseif a.state == "Read" then
		pitch = 0.12 + math.sin(t * 0.5) * 0.08
		armL = -0.2
		armR = -0.25
	elseif a.state == "Feed" then
		lean = -0.15
		armR = -0.4 - math.abs(math.sin(t * 2.6)) * 1.1
		armRz = 0.2
		pitch = -0.3
	elseif a.state == "Rest" then
		lean = -0.22
		armL, armR = -1.15, -1.15
		armLz, armRz = -0.15, -0.15
	elseif a.state == "Chat" then
		local other = partnerOf(a)
		if other then
			bob += math.max(0, math.sin(t * 9)) * 0.04 * (if a.gesture > 0 then 1 else 0)
		end
		lean = math.sin(t * 0.8) * 0.03
	elseif a.state == "Post" then
		armR = -0.75 + math.sin(t * 6) * 0.05 -- the pole reaches up to the lamp
		armRz = 0.25
		pitch = 0.35
	end

	-- a waving / pointing arm (talking, hawking, pointing at goods)
	if a.gesture > 0 and a.state ~= "Post" and not sitting then
		if a.state == "Vendor" then
			armR = -2.5 + math.sin(t * 9) * 0.35
			armRz = 0.35
		else
			armR = -0.95 + math.sin(t * 6) * 0.3
			armRz = 0.1
		end
	end

	-- what they carry changes the arm
	if carry == "Basket" and a.gesture <= 0 then
		armR = armR * 0.25 - 0.05
	elseif carry == "Cane" and not sitting then
		armR = -0.35 + (if a.moving then math.sin(a.phase) * 0.12 else 0)
	elseif carry == "Spear" then
		armR = -0.08
	elseif carry == "Pole" and a.state ~= "Post" then
		armR = -0.1
	elseif carry == "Bread" then
		armL = -0.2
	end
	if a.lit and not sitting and a.role ~= "Lamplighter" then
		armL = -0.45 -- holding the lantern / torch out
		armLz = 0.05
	end
	if a.role == "Elder" then
		lean -= 0.26
		pitch += 0.18
	end

	local root = CFrame.new(a.pos.X, y + bob, a.pos.Z) * CFrame.Angles(0, a.heading, 0)
	local U = joint(Vector3.new(0, 2.5 * s, 0), CFrame.Angles(lean, 0, 0))
	local xf = {
		LegL = joint(Vector3.new(-0.5 * s, 2.4 * s, 0), CFrame.Angles(legL, 0, 0)),
		LegR = joint(Vector3.new(0.5 * s, 2.4 * s, 0), CFrame.Angles(legR, 0, 0)),
		Torso = U,
		Head = U * joint(Vector3.new(0, 4.95 * s, 0), CFrame.Angles(pitch, a.look, 0)),
		-- arm angles are written "negative = forward / up" above, hence the minus (a positive X
		-- rotation swings a hanging limb forward, as the legs use it)
		ArmL = U * joint(Vector3.new(-1.45 * s, 4.7 * s, 0), CFrame.Angles(-armL, 0, -armLz)),
		ArmR = U * joint(Vector3.new(1.45 * s, 4.7 * s, 0), CFrame.Angles(-armR, 0, armRz)),
	}
	emit(a.rig, root, xf)
end

local function poseAnimal(a: Agent, cat: boolean)
	local t = a.t
	local lf, rf, lb, rb = 0, 0, 0, 0
	local bob, drop, tilt = 0, 0, 0
	local tailYaw = math.sin(t * (if a.gesture > 0 then 16 else 4)) * (if cat then 0.25 else 0.5)
	local tailPitch = 0
	local pitch = 0
	if a.moving then
		local amp = if cat then 0.6 else 0.75
		local sw = math.sin(a.phase * 1.4) * amp
		lf, rb = sw, sw
		rf, lb = -sw, -sw
		bob = math.abs(math.cos(a.phase * 1.4)) * 0.12
		tailYaw = math.sin(t * 10) * 0.35
	elseif a.state == "Lie" then
		drop = 0.62
		lf, rf = 1.45, 1.45
		lb, rb = -1.45, -1.45
		pitch = math.sin(t * 0.3) * 0.05 - 0.1
		tailYaw = math.sin(t * 1.2) * 0.2
	elseif cat and a.state == "Cat" then
		-- sitting up: back legs folded, chest up, tail curled round
		lb, rb = -1.35, -1.35
		drop = 0.45
		tilt = 0.4
		lf, rf = -tilt, -tilt -- front legs stay upright under the raised chest
		tailPitch = 1.1
		pitch = -0.35 + math.sin(t * 0.7) * 0.08
	elseif not cat and a.state == "Play" then
		bob = math.abs(math.sin(t * 8)) * 0.15 -- bouncing, waiting for the kids
	end
	local s = 1
	local legTop = if cat then 0.78 else 1.25
	local root = CFrame.new(a.pos.X, Cfg.Ground + bob - drop, a.pos.Z) * CFrame.Angles(0, a.heading, 0)
	local backPivot = Vector3.new(0, legTop, if cat then 0.6 else 0.9)
	local B = joint(backPivot, CFrame.Angles(tilt, 0, 0))
	local neck = if cat then Vector3.new(0, 1.4, -0.85) else Vector3.new(0, 2.1, -1.25)
	local tailBase = if cat then Vector3.new(0, 1.3, 0.85) else Vector3.new(0, 2.15, 1.25)
	local fz = if cat then -0.6 else -0.9
	local bz = if cat then 0.6 else 0.9
	local legX = if cat then 0.24 else 0.38
	local xf = {
		Torso = B,
		Head = B * joint(neck * s, CFrame.Angles(pitch, a.look, 0)),
		Tail = B * joint(tailBase * s, CFrame.Angles(-tailPitch, tailYaw, 0)),
		LegFL = B * joint(Vector3.new(-legX, legTop, fz), CFrame.Angles(lf, 0, 0)),
		LegFR = B * joint(Vector3.new(legX, legTop, fz), CFrame.Angles(rf, 0, 0)),
		LegBL = joint(Vector3.new(-legX, legTop, bz), CFrame.Angles(lb, 0, 0)),
		LegBR = joint(Vector3.new(legX, legTop, bz), CFrame.Angles(rb, 0, 0)),
	}
	emit(a.rig, root, xf)
end

---------------------------------------------------------------------------------------------------
-- Night lights (lanterns, torches, the lamplighter's wick)

local function updateNightKit(a: Agent)
	local wantLit = nightAmount > 0.35 and not a.hidden
	if a.role == "Lamplighter" then
		wantLit = not a.hidden and clock >= Cfg.Day.Lamplighter.From - 0.5
	end
	if wantLit == a.lit or #a.rig.night == 0 then
		return
	end
	a.lit = wantLit
	for _, p in a.rig.night do
		p.Transparency = if wantLit then 0 else 1
	end
	for _, light in a.rig.lights do
		light.Enabled = wantLit
	end
end

---------------------------------------------------------------------------------------------------
-- Stall keepers already in the town (server props): they hawk their goods too

type Keeper = { head: BasePart, pos: Vector3, goods: string, at: number }
local keepers: { Keeper } = {}

local function findKeepers()
	table.clear(keepers)
	local town = workspace:FindFirstChild(TownConfig.FolderName)
	local market = town and town:FindFirstChild("Market", true)
	if not market then
		return
	end
	for i, def in TownConfig.Stalls do
		local stall = market:FindFirstChild(`Stall{i}`)
		if stall and def.Keeper then
			for _, child in stall:GetChildren() do
				local head = child:IsA("Model") and child:FindFirstChild("Head")
				-- (by name: errand keepers lose the "TownTalker" tag while they offer an errand)
				if head and head:IsA("BasePart") and def.Keeper and child.Name == def.Keeper.Name then
					table.insert(keepers, {
						head = head,
						pos = head.Position,
						goods = def.Goods,
						at = os.clock() + between(Cfg.Bubbles.HawkEvery),
					})
				end
			end
		end
	end
end

local function hawkKeepers()
	local now = os.clock()
	if nightAmount > 0.5 then
		return
	end
	for _, k in keepers do
		if now >= k.at then
			k.at = now + between(Cfg.Bubbles.HawkEvery)
			local calls = Cfg.Hawks[k.goods]
			if calls and k.head.Parent and near(k.pos) then
				bubble(k.head, pick(calls))
				playSound("Hawker", k.head)
			end
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Setup

local function spawnAll()
	folder = Instance.new("Folder")
	folder.Name = Cfg.FolderName
	folder.Parent = workspace

	local vendorStall: { [Agent]: number } = {}
	local patrolLead: Agent? = nil
	for i, def in Cfg.People do
		if touchOnly and def.Phone == false then
			continue
		end
		local rig = buildPerson(def, i)
		local home = def.Home
		if def.Role == "Vendor" then
			home = "S3" -- not used for walking
		end
		local a = newAgent(def.Name, def.Role, rig, home, def)
		if def.Role == "Elder" then
			a.speed = Cfg.Speed.Elder
		elseif def.Role == "Kid" then
			a.speed = Cfg.Speed.Kid
			a.bedtime -= 0.6 -- kids are called in a little before dark
			a.radius = Cfg.Kids.Radius + (#kids - 1) * 0.55
			a.dir = if #kids % 2 == 0 then 1 else -1
			table.insert(kids, a)
		elseif def.Role == "Patrol" then
			a.speed = Cfg.Speed.Patrol
			a.bedtime = 0
			if patrolLead then
				a.leader = patrolLead
			else
				patrolLead = a
			end
		elseif def.Role == "Lamplighter" then
			a.bedtime = 0
		end
		if def.Role == "Vendor" then
			local index = tonumber(def.Home) or 1
			local stall = TownConfig.Stalls[index]
			vendorStall[a] = index
			a.state = "Vendor"
			if stall then
				local cf = CFrame.new(stall.Position) * CFrame.Angles(0, math.rad(stall.Yaw), 0) * CFrame.new(0, 0, 1.2)
				a.pos = cf.Position
				a.heading = math.rad(stall.Yaw)
			end
			a.timer = between(Cfg.Bubbles.HawkEvery)
		end
		if rig.prompt then
			local agent = a
			rig.prompt.Triggered:Connect(function(player: Player)
				if player ~= localPlayer then
					return
				end
				local old = agent.rig.head:FindFirstChild("AmbientBubble")
				if old then
					closeBubble(old)
				end
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					agent.talkFace = root.Position
				end
				agent.talkHold = TownConfig.Talk.BubbleSeconds + 1
				agent.gesture = 1.4
			end)
		end
	end
	local dogKid = byName[Cfg.Dog.Follows]
	if dogKid then
		local dog = newAgent(Cfg.Dog.Name, "Dog", buildDog(), dogKid.home, nil)
		dog.leader = dogKid
		dog.speed = Cfg.Speed.Dog
	end
	local cat = newAgent(Cfg.Cat.Name, "Cat", buildCat(), "S4", nil)
	cat.speed = Cfg.Speed.Cat

	-- First placement: the town is already busy when you arrive.
	clock = TownClock.clockTime(workspace:GetServerTimeNow())
	nightAmount = TownClock.nightAmount(clock)
	for _, a in agents do
		local role = a.role
		if role == "Vendor" then
			setHidden(a, homeTime(a))
		elseif role == "Patrol" then
			if not a.leader then
				local route = Cfg.PatrolRoute
				local from, to = Nodes[route[1]], Nodes[route[2]]
				a.pos = from:Lerp(to, rng:NextNumber(0.1, 0.9))
				a.node = route[1]
				travel(a, route[2], nil, "Patrol")
				a.path = { to }
			else
				a.pos = a.leader.pos + Vector3.new(2.2, 0, 0)
			end
		elseif role == "Lamplighter" then
			a.state = "Inside"
			setHidden(a, true)
		elseif role == "Kid" then
			if homeTime(a) then
				a.state = "Inside"
				setHidden(a, true)
			else
				a.state = "Play"
				a.angle = rng:NextNumber(-math.pi, math.pi)
				a.pos = ringPos(a.angle, a.radius)
			end
		elseif role == "Dog" then
			local kid = a.leader
			if kid and not kid.hidden then
				a.angle = kid.angle - kid.dir * Cfg.Kids.DogLag
				a.radius = Cfg.Kids.Radius + 1.2
				a.pos = ringPos(a.angle, a.radius)
			end
		elseif role == "Cat" then
			local name = chooseSpot(a, { Cat = 1 })
			if name then
				spotBusy[name] = a
				a.spot = name
				a.node = Spots[name].At
				a.pos = Spots[name].Pos
				arriveAtSpot(a, name)
				a.heading = a.faceHeading or 0
			end
		elseif a.person then
			if a.person.NightSpot and homeTime(a) then
				decide(a)
				local spot = a.spot and Spots[a.spot]
				if spot then
					a.pos = spot.Pos
					table.clear(a.path)
					arriveAtSpot(a, a.spot :: string)
				end
			elseif homeTime(a) then
				a.state = "Inside"
				setHidden(a, true)
			else
				placeAtSpot(a)
			end
		end
	end
	return vendorStall
end

-- Studio only: test without tapping (TownsfolkConfig.TestAttribute on your Player).
local function runTest(kind: string)
	if kind == "talk" then
		local best: Agent? = nil
		local bestD = math.huge
		for _, a in agents do
			local d = (flat(a.pos - cameraPos)).Magnitude
			if a.rig.prompt and not a.hidden and d < bestD then
				best, bestD = a, d
			end
		end
		local prompt = best and best.rig.prompt
		if prompt then
			local old = prompt.MaxActivationDistance
			prompt.MaxActivationDistance = 1000
			task.wait(0.4) -- let the prompt show before pressing it
			prompt:InputHoldBegin()
			task.wait(0.05)
			prompt:InputHoldEnd()
			prompt.MaxActivationDistance = old
			print(`[Townsfolk test] talked to {best and best.name}`)
		end
	elseif kind == "hawk" then
		for _, k in keepers do
			k.at = 0
		end
		for _, a in agents do
			if a.role == "Vendor" then
				a.timer = 0
			end
		end
		print(`[Townsfolk test] hawk: {#keepers} keepers + vendors`)
	elseif kind == "lamps" then
		forceRound = true
		print("[Townsfolk test] the lamplighter starts his round at the gate")
	end
end

local function inTownZone(): boolean
	local zone = localPlayer:GetAttribute("Zone")
	return zone == nil or (type(zone) == "string" and table.find(Cfg.Zones, zone) ~= nil)
end

function Townsfolk.start()
	if not Cfg.Enabled then
		return
	end
	buildGraph()
	-- load the one-shot sounds now, so the first bark or meow is not silent
	task.spawn(function()
		local list = {}
		for _, def in Cfg.Sounds :: any do
			for _, id in def.Ids do
				local s = Instance.new("Sound")
				s.SoundId = `rbxassetid://{id}`
				table.insert(list, s)
			end
		end
		if #list > 0 then
			pcall(ContentProvider.PreloadAsync, ContentProvider, list)
		end
	end)
	local vendorStall = spawnAll()
	task.delay(6, findKeepers) -- the server builds the market a moment after join
	task.spawn(function()
		while true do
			task.wait(15)
			local stale = #keepers == 0
			for _, k in keepers do
				if not k.head.Parent then
					stale = true -- the town was rebuilt or streamed out: look again
				end
			end
			if stale then
				findKeepers()
			end
		end
	end)

	if RunService:IsStudio() then
		local attr = Cfg.TestAttribute
		localPlayer:GetAttributeChangedSignal(attr):Connect(function()
			-- "talk", "talk2", "hawk3"...: the letters pick the test, so the same test can run again
			-- (set from the server command bar, the value replicates here and is not cleared)
			local value = localPlayer:GetAttribute(attr)
			local kind = if type(value) == "string" then string.match(value, "^%a+") else nil
			if kind then
				task.spawn(runTest, kind)
			end
		end)
	end

	local range = if touchOnly then Cfg.Update.PhoneRange else Cfg.Update.Range
	local frame = 0
	local clockAt = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		cameraPos = camera.CFrame.Position
		local step = math.min(dt, 0.1)
		frame += 1
		local now = os.clock()
		if now >= clockAt then
			clockAt = now + 0.5
			clock = TownClock.clockTime(workspace:GetServerTimeNow())
			nightAmount = TownClock.nightAmount(clock)
			for _, a in agents do
				updateNightKit(a)
			end
		end

		table.clear(players)
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				table.insert(players, root.Position)
			end
		end

		local animate = inTownZone()
		table.clear(partsBuf)
		table.clear(cframesBuf)
		for i, a in agents do
			a.t += step
			a.moving = false
			if a.gesture > 0 then
				a.gesture -= step
			end
			-- tapped by the local player: stop, turn to them, gesture while the bubble shows
			if a.talkHold > 0 then
				a.talkHold -= step
				if a.talkFace then
					a.heading = turnTowards(a.heading, headingTo(flat(a.talkFace - a.pos)), Cfg.Speed.TurnRate * step)
				end
			else
				local role = a.role
				if role == "Vendor" then
					thinkVendor(a, step, vendorStall[a] or 1)
				elseif role == "Patrol" then
					thinkPatrol(a, step)
				elseif role == "Lamplighter" then
					thinkLamplighter(a, step)
				elseif role == "Kid" then
					thinkKid(a, step, table.find(kids, a) or 1)
				elseif role == "Dog" then
					thinkDog(a, step)
				elseif role == "Cat" then
					thinkCat(a, step)
				else
					thinkPerson(a, step)
				end
			end
			if a.hidden then
				continue
			end
			local d = (a.pos - cameraPos).Magnitude
			if a.forcePose then
				a.forcePose = false -- never leave parts at their build spot (the world origin)
			elseif not animate or d > range then
				continue
			elseif d > Cfg.Update.Near and (frame + i) % Cfg.Update.FarStep ~= 0 then
				continue
			end
			-- look at a player close by (not while walking past fast)
			local lookAt = if d < Cfg.Update.Near then nearestPlayer(a.pos, Cfg.Player.LookRange) else nil
			if lookAt and a.role ~= "Patrol" then
				a.lookGoal = math.clamp(wrap(headingTo(flat(lookAt - a.pos)) - a.heading), -1.1, 1.1)
			elseif a.role ~= "Patrol" or a.moving then
				a.lookGoal = 0
			end
			a.look += (a.lookGoal - a.look) * math.min(1, step * 4)
			if a.role == "Dog" then
				poseAnimal(a, false)
			elseif a.role == "Cat" then
				poseAnimal(a, true)
			else
				poseHuman(a)
			end
		end
		if animate then
			hawkKeepers()
		end
		if #partsBuf > 0 then
			workspace:BulkMoveTo(partsBuf, cframesBuf, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return Townsfolk
