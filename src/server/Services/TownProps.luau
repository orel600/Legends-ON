--!strict
-- Low-poly building blocks for the town (TownService places them from TownConfig).
-- Every piece is anchored plain Parts: no meshes, no uploads, no Humanoids (guards and townsfolk are
-- props, never combat targets). Small decor has no shadow / touch / query to stay cheap.
-- Convention: a prop's front (door, face) looks along its local -Z.

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local GroundShadowConfig = require(ReplicatedStorage.Shared.Config.GroundShadowConfig)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)

local Pal = TownConfig.Palette

local TownProps = {}

-- The "Decor" collision group, made sure of before the first decor part joins it. CreatureService
-- owns the matrix (Shots x Decor = off) and registers the same group, but props are built by
-- services that start BEFORE it (NpcService), and a part given an unregistered group keeps Default
-- and would go on stopping arrows. The call is idempotent, so both places are safe.
local decorGroupReady = false

local function decorGroup(): string
	local name = CombatConfig.CollisionGroups.Decor
	if not decorGroupReady then
		decorGroupReady = true
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	return name
end

export type PartOpts = {
	shape: Enum.PartType?,
	wedge: boolean?,
	collide: boolean?,
	decor: boolean?, -- no shadow, touch or query
	transparency: number?,
}

function TownProps.part(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	opts: PartOpts?
): BasePart
	local o: PartOpts = opts or {}
	local p: BasePart
	if o.wedge then
		p = Instance.new("WedgePart")
	else
		local block = Instance.new("Part")
		if o.shape then
			block.Shape = o.shape
		end
		p = block
	end
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if o.collide == false then
		p.CanCollide = false
	end
	if o.decor then
		p.CastShadow = false
		p.CanTouch = false
		p.CanQuery = false
		-- ...and out of the way of shots and lines of sight, which CanQuery does not do on its own
		-- (CombatConfig.CollisionGroups). Physics is untouched: Decor still collides with Default.
		p.CollisionGroup = decorGroup()
	end
	if o.transparency then
		p.Transparency = o.transparency
	end
	p.Parent = parent
	return p
end

local part = TownProps.part
local DECOR: PartOpts = { decor = true }
local DECOR_NOCOLLIDE: PartOpts = { decor = true, collide = false }

local LANTERN_DAY = Color3.fromRGB(150, 120, 80) -- unlit lantern glass

-- A part that glows only at night: the client (TownLife) swaps it to Neon NightColor after dusk and back
-- to its own colour and material at dawn. No PointLight (phones).
local function nightGlow(p: BasePart, nightColor: Color3)
	p:SetAttribute("NightColor", nightColor)
	CollectionService:AddTag(p, "TownNightGlow")
end
TownProps.nightGlow = nightGlow

function TownProps.yawCFrame(position: Vector3, yaw: number): CFrame
	return CFrame.new(position) * CFrame.Angles(0, math.rad(yaw), 0)
end

local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- An upright cylinder (Roblox cylinders run along X, so turn them onto Y).
local function cylinder(
	parent: Instance,
	name: string,
	height: number,
	diameter: number,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	opts: PartOpts?
): BasePart
	local o: PartOpts = table.clone(opts or {})
	o.shape = Enum.PartType.Cylinder
	return part(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		cf * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material,
		o
	)
end

local function addLight(parent: BasePart, range: number, brightness: number, color: Color3, lamp: boolean)
	local light = Instance.new("PointLight")
	light.Range = range
	light.Brightness = brightness
	light.Color = color
	light.Shadows = false
	light:SetAttribute("BaseBrightness", brightness)
	light.Parent = parent
	if lamp then
		CollectionService:AddTag(light, "TownLamp")
	end
end

local function window(parent: Instance, cf: CFrame, size: Vector3)
	local w = part(parent, "Window", size, cf, Pal.WindowDay, Enum.Material.SmoothPlastic, DECOR)
	CollectionService:AddTag(w, "TownWindow")
	-- shutters
	local shutter = Vector3.new(size.X * 0.5, size.Y + 0.2, 0.2)
	part(
		parent,
		"Shutter",
		shutter,
		cf * CFrame.new(-size.X * 0.75 - 0.05, 0, -0.05),
		Pal.WoodDark,
		Enum.Material.Wood,
		DECOR
	)
	part(
		parent,
		"Shutter",
		shutter,
		cf * CFrame.new(size.X * 0.75 + 0.05, 0, -0.05),
		Pal.WoodDark,
		Enum.Material.Wood,
		DECOR
	)
end

-- Gable roof along the local X axis over a box of `width` x `depth`, starting at height `y`.
function TownProps.gableRoof(
	parent: Instance,
	cf: CFrame,
	width: number,
	depth: number,
	y: number,
	height: number,
	color: Color3,
	overhang: number
)
	local w = width + overhang * 2
	local d = depth / 2 + overhang
	part(
		parent,
		"RoofFront",
		Vector3.new(w, height, d),
		cf * CFrame.new(0, y + height / 2, -d / 2),
		color,
		Enum.Material.SmoothPlastic,
		{ wedge = true }
	)
	part(
		parent,
		"RoofBack",
		Vector3.new(w, height, d),
		cf * CFrame.new(0, y + height / 2, d / 2) * CFrame.Angles(0, math.rad(180), 0),
		color,
		Enum.Material.SmoothPlastic,
		{ wedge = true }
	)
	-- gable ends (triangles) in the wall colour are covered by the roof's side faces; add a ridge beam
	part(
		parent,
		"Ridge",
		Vector3.new(w + 0.2, 0.5, 0.6),
		cf * CFrame.new(0, y + height + 0.1, 0),
		Pal.WoodDark,
		Enum.Material.Wood,
		DECOR
	)
end

local function smoke(parent: BasePart)
	local s = Instance.new("Smoke")
	s.Color = Color3.fromRGB(200, 196, 190)
	s.Opacity = 0.12
	s.Size = 2
	s.RiseVelocity = 3
	s.Parent = parent
end

function TownProps.sign(parent: Instance, cf: CFrame, text: string, width: number)
	local board = part(parent, "Sign", Vector3.new(width, 2.2, 0.3), cf, Pal.WoodDark, Enum.Material.Wood, DECOR)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 1
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.Font = Enum.Font.Fantasy
	label.TextScaled = true
	label.TextColor3 = Pal.Gold
	label.Parent = gui
	return board
end

-- A person (prop): legs, body, arms, head. kind "Guard" adds a helmet, tabard, spear and shield.
-- With lines, gets a "TalkPrompt" (the client shows the lines in a speech bubble).
function TownProps.person(
	parent: Instance,
	name: string,
	cf: CFrame,
	kind: string,
	clothes: Color3,
	lines: { string }?,
	seed: number
): Model
	local m = model(parent, name)
	local skin = Pal.Skin[(seed % #Pal.Skin) + 1]
	local legs = if kind == "Guard" then Pal.Iron else Pal.WoodDark
	part(m, "LegL", Vector3.new(0.9, 2.4, 0.9), cf * CFrame.new(-0.5, 1.2, 0), legs, nil, DECOR)
	part(m, "LegR", Vector3.new(0.9, 2.4, 0.9), cf * CFrame.new(0.5, 1.2, 0), legs, nil, DECOR)
	local body = part(m, "Body", Vector3.new(2.1, 2.5, 1.1), cf * CFrame.new(0, 3.65, 0), clothes)
	part(m, "ArmL", Vector3.new(0.7, 2.3, 0.8), cf * CFrame.new(-1.45, 3.7, 0), clothes, nil, DECOR)
	part(m, "ArmR", Vector3.new(0.7, 2.3, 0.8), cf * CFrame.new(1.45, 3.7, 0), clothes, nil, DECOR)
	part(m, "Head", Vector3.new(1.2, 1.2, 1.2), cf * CFrame.new(0, 5.55, 0), skin, nil, DECOR)
	part(
		m,
		"Eyes",
		Vector3.new(0.7, 0.18, 0.05),
		cf * CFrame.new(0, 5.65, -0.62),
		Color3.fromRGB(30, 26, 24),
		nil,
		DECOR_NOCOLLIDE
	)
	if kind == "Guard" then
		part(m, "Tabard", Vector3.new(1.5, 2.6, 0.1), cf * CFrame.new(0, 3.5, -0.6), Pal.Banner, nil, DECOR_NOCOLLIDE)
		part(
			m,
			"Crest",
			Vector3.new(0.6, 0.6, 0.06),
			cf * CFrame.new(0, 4.1, -0.66) * CFrame.Angles(0, 0, math.rad(45)),
			Pal.Gold,
			nil,
			DECOR_NOCOLLIDE
		)
		part(m, "Helmet", Vector3.new(1.4, 0.8, 1.4), cf * CFrame.new(0, 6.25, 0), Pal.Iron, Enum.Material.Metal, DECOR)
		part(m, "Plume", Vector3.new(0.3, 0.7, 1.2), cf * CFrame.new(0, 6.9, 0.1), Pal.Banner, nil, DECOR)
		cylinder(m, "Spear", 9, 0.25, cf * CFrame.new(1.9, 4.4, -0.3), Pal.Wood, Enum.Material.Wood, DECOR)
		part(
			m,
			"SpearTip",
			Vector3.new(0.3, 0.9, 0.3),
			cf * CFrame.new(1.9, 9.3, -0.3) * CFrame.Angles(0, math.rad(45), 0),
			Pal.Iron,
			Enum.Material.Metal,
			DECOR
		)
		part(m, "Shield", Vector3.new(1.8, 2.4, 0.3), cf * CFrame.new(-1.75, 3.4, -0.4), Pal.Banner, nil, DECOR)
		part(
			m,
			"ShieldBoss",
			Vector3.new(0.6, 0.6, 0.2),
			cf * CFrame.new(-1.75, 3.4, -0.6),
			Pal.Gold,
			Enum.Material.Metal,
			DECOR
		)
	else
		part(
			m,
			"Hair",
			Vector3.new(1.3, 0.45, 1.3),
			cf * CFrame.new(0, 6.25, 0.05),
			if seed % 2 == 0 then Pal.WoodDark else Pal.Gold,
			nil,
			DECOR
		)
		part(m, "Apron", Vector3.new(1.6, 2.2, 0.1), cf * CFrame.new(0, 3.2, -0.6), Pal.Plaster, nil, DECOR_NOCOLLIDE)
	end
	m.PrimaryPart = body
	-- Everyone can be talked to (Nir 25.11: phone players tapped townsfolk that did nothing).
	local said = if lines and #lines > 0
		then lines
		else (if kind == "Guard" then TownConfig.Talk.GuardLines else TownConfig.Talk.TownsfolkLines)
	if #said > 0 then
		m:SetAttribute("TalkLines", table.concat(said, "|"))
		CollectionService:AddTag(m, "TownTalker")
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "TalkPrompt"
		prompt.ObjectText = name
		prompt.ActionText = "Talk"
		prompt.MaxActivationDistance = TownConfig.Talk.PromptDistance
		prompt.RequiresLineOfSight = false
		prompt.HoldDuration = 0 -- one tap
		-- Small talk: one at a time among townsfolk (Zora 2, two Talk cards stacked on phones). Shops,
		-- quests and the story keep AlwaysShow, so those still show next to it.
		prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
		prompt.Parent = body
	end
	return m
end

-- House / shop / tavern / hall. Door on the front (local -Z).
function TownProps.building(parent: Instance, def: TownConfig.Building, index: number): Model
	local m = model(parent, `{def.Kind}{index}`)
	local cf = TownProps.yawCFrame(def.Position, def.Yaw)
	local w, h, d = def.Size.X, def.Size.Y, def.Size.Z
	local stone = def.Style == "Stone"
	local wallColor = if stone then Pal.Stone else Pal.Plaster
	local wallMat = if stone then Enum.Material.Slate else Enum.Material.SmoothPlastic

	-- stone footing + walls
	part(m, "Footing", Vector3.new(w + 0.6, 1, d + 0.6), cf * CFrame.new(0, 0.5, 0), Pal.StoneDark, Enum.Material.Slate)
	part(m, "Walls", Vector3.new(w, h - 1, d), cf * CFrame.new(0, 1 + (h - 1) / 2, 0), wallColor, wallMat)

	if not stone then
		-- timber frame: corner posts, a floor band, a top band (front and back)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part(
					m,
					"Post",
					Vector3.new(0.7, h - 1, 0.7),
					cf * CFrame.new(sx * w / 2, 1 + (h - 1) / 2, sz * d / 2),
					Pal.WoodDark,
					Enum.Material.Wood,
					DECOR
				)
			end
		end
		for _, sz in { -1, 1 } do
			part(
				m,
				"Band",
				Vector3.new(w + 0.3, 0.5, 0.3),
				cf * CFrame.new(0, h * 0.52, sz * (d / 2 + 0.1)),
				Pal.WoodDark,
				Enum.Material.Wood,
				DECOR
			)
			part(
				m,
				"Band",
				Vector3.new(w + 0.3, 0.5, 0.3),
				cf * CFrame.new(0, h - 0.25, sz * (d / 2 + 0.1)),
				Pal.WoodDark,
				Enum.Material.Wood,
				DECOR
			)
			-- diagonal braces on the upper floor
			for _, sx in { -1, 1 } do
				part(
					m,
					"Brace",
					Vector3.new(0.4, h * 0.5, 0.25),
					-- d / 2 + 0.05: just behind the window glass, so the two faces do not flicker
					cf
						* CFrame.new(sx * w * 0.3, h * 0.76, sz * (d / 2 + 0.05))
						* CFrame.Angles(0, 0, math.rad(sx * 35)),
					Pal.WoodDark,
					Enum.Material.Wood,
					DECOR
				)
			end
		end
	end

	-- door + frame + step
	local doorH = math.min(6, h * 0.5)
	part(
		m,
		"Door",
		Vector3.new(3.2, doorH, 0.3),
		cf * CFrame.new(0, 1 + doorH / 2, -d / 2 - 0.16), -- in front of the floor band (same face flickered)
		Pal.Wood,
		Enum.Material.Wood,
		DECOR
	)
	part(
		m,
		"DoorFrame",
		Vector3.new(4, 0.5, 0.4),
		cf * CFrame.new(0, 1 + doorH + 0.25, -d / 2 - 0.15),
		Pal.WoodDark,
		Enum.Material.Wood,
		DECOR
	)
	part(
		m,
		"Step",
		Vector3.new(4.4, 0.6, 1.6),
		cf * CFrame.new(0, 0.3, -d / 2 - 0.8),
		Pal.StoneDark,
		Enum.Material.Slate
	)

	-- windows: two on the front (upper floor), one per side
	local winY = math.max(h * 0.72, 1 + doorH + 1.6)
	local winSize = Vector3.new(1.8, 2, 0.2)
	for _, sx in { -1, 1 } do
		window(m, cf * CFrame.new(sx * w * 0.28, winY, -d / 2 - 0.12), winSize)
		window(m, cf * CFrame.new(sx * (w / 2 + 0.12), winY, 0) * CFrame.Angles(0, math.rad(sx * -90), 0), winSize)
		if w >= 14 then
			window(m, cf * CFrame.new(sx * w * 0.3, 1 + doorH * 0.6, -d / 2 - 0.12), winSize)
		end
	end

	-- roof
	local roofH = math.clamp(d * 0.45, 4, 10)
	TownProps.gableRoof(m, cf, w, d, h, roofH, def.Roof, 1)
	-- gable triangles in the wall colour (two wedges per end)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(
				m,
				"Gable",
				Vector3.new(0.4, roofH - 0.1, d / 2),
				cf
					* CFrame.new(sx * (w / 2 - 0.2), h + (roofH - 0.1) / 2, sz * d / 4)
					* CFrame.Angles(0, if sz < 0 then 0 else math.rad(180), 0),
				wallColor,
				wallMat,
				{ wedge = true, decor = true }
			)
		end
	end

	if def.Chimney then
		local chimney = part(
			m,
			"Chimney",
			Vector3.new(1.8, roofH + 2, 1.8),
			cf * CFrame.new(w * 0.3, h + (roofH + 2) / 2, d * 0.2),
			Pal.StoneDark,
			Enum.Material.Slate
		)
		local top = part(
			m,
			"ChimneyTop",
			Vector3.new(0.6, 0.2, 0.6),
			chimney.CFrame * CFrame.new(0, (roofH + 2) / 2 + 0.3, 0),
			Pal.StoneDark,
			nil,
			DECOR_NOCOLLIDE
		)
		top.Transparency = 1
		smoke(top)
	end

	if def.Sign then
		TownProps.sign(m, cf * CFrame.new(0, 1 + doorH + 1.8, -d / 2 - 0.35), def.Sign, math.min(w - 2, 8))
	end

	-- a hanging lantern by the door
	local lantern = part(
		m,
		"Lantern",
		Vector3.new(0.7, 0.9, 0.7),
		cf * CFrame.new(2.6, 1 + doorH - 0.4, -d / 2 - 0.6),
		LANTERN_DAY,
		Enum.Material.SmoothPlastic,
		DECOR
	)
	nightGlow(lantern, Pal.WindowNight) -- (Studio 1.12: looked lit at noon)
	-- (phones: only named buildings get a real light; house lanterns just glow)
	if def.Sign then
		addLight(lantern, 12, 1, TownConfig.Lamp.Color, true)
	end

	-- the town hall gets banners and wide steps
	if def.Kind == "Hall" then
		for _, sx in { -1, 1 } do
			part(
				m,
				"Banner",
				Vector3.new(3, 9, 0.2),
				cf * CFrame.new(sx * 8, h - 5, -d / 2 - 0.2),
				Pal.Banner,
				Enum.Material.Fabric,
				DECOR
			)
			part(
				m,
				"BannerStripe",
				Vector3.new(3.02, 0.6, 0.22),
				cf * CFrame.new(sx * 8, h - 7.5, -d / 2 - 0.2),
				Pal.Gold,
				nil,
				DECOR
			)
		end
		part(
			m,
			"Steps",
			Vector3.new(14, 0.5, 3),
			cf * CFrame.new(0, 0.25, -d / 2 - 2.4),
			Pal.StoneDark,
			Enum.Material.Slate
		)
	end
	return m
end

function TownProps.lampPost(parent: Instance, ground: Vector3, withLight: boolean?)
	local m = model(parent, "LampPost")
	local cf = CFrame.new(ground)
	part(m, "Base", Vector3.new(1.2, 0.6, 1.2), cf * CFrame.new(0, 0.3, 0), Pal.StoneDark, Enum.Material.Slate)
	part(m, "Post", Vector3.new(0.5, 8, 0.5), cf * CFrame.new(0, 4, 0), Pal.Iron, Enum.Material.Metal)
	part(m, "Cap", Vector3.new(1.4, 0.3, 1.4), cf * CFrame.new(0, 9.35, 0), Pal.Iron, Enum.Material.Metal, DECOR)
	local glow = part(
		m,
		"Glow",
		Vector3.new(0.9, 1.1, 0.9),
		cf * CFrame.new(0, 8.6, 0),
		LANTERN_DAY,
		Enum.Material.SmoothPlastic,
		DECOR
	)
	-- (Studio 1.12: the heads looked lit at noon) glass by day, Neon after dusk (client TownLife)
	nightGlow(glow, Pal.WindowNight)
	if withLight ~= false then
		addLight(glow, TownConfig.Lamp.Range, TownConfig.Lamp.Brightness, TownConfig.Lamp.Color, true)
	end
end

function TownProps.brazier(parent: Instance, ground: Vector3)
	local m = model(parent, "Brazier")
	local cf = CFrame.new(ground)
	part(m, "Pedestal", Vector3.new(1.4, 3, 1.4), cf * CFrame.new(0, 1.5, 0), Pal.StoneDark, Enum.Material.Slate)
	cylinder(m, "Bowl", 1, 3, cf * CFrame.new(0, 3.5, 0), Pal.Iron, Enum.Material.Metal)
	local coals = part(
		m,
		"Coals",
		Vector3.new(2, 0.4, 2),
		cf * CFrame.new(0, 4.1, 0),
		Color3.fromRGB(255, 120, 40),
		Enum.Material.Neon,
		DECOR
	)
	local fire = Instance.new("Fire")
	fire.Size = 4
	fire.Heat = 6
	fire.Color = Color3.fromRGB(255, 150, 60)
	fire.SecondaryColor = Color3.fromRGB(255, 60, 20)
	fire.Parent = coals
	addLight(coals, 18, 2, Color3.fromRGB(255, 150, 70), true)
end

function TownProps.tree(parent: Instance, ground: Vector3, rng: Random)
	local m = model(parent, "Tree")
	local scale = rng:NextNumber(0.8, 1.35)
	local trunkH = 6 * scale
	local cf = CFrame.new(ground) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	part(
		m,
		"Trunk",
		Vector3.new(1.2, trunkH, 1.2) * Vector3.new(scale, 1, scale),
		cf * CFrame.new(0, trunkH / 2, 0),
		Pal.SceneryBark,
		Enum.Material.Wood
	)
	local leaves = Pal.SceneryLeaves -- grey-green: only the gathering trees are vivid (Nir 3.12)
	for i = 1, 3 do
		local s = (7 - i * 1.4) * scale
		local crown = part(
			m,
			"Leaves",
			Vector3.new(s, s * 0.9, s),
			cf
				* CFrame.new(rng:NextNumber(-0.6, 0.6), trunkH + (i - 1) * 2.4 * scale, rng:NextNumber(-0.6, 0.6))
				* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, math.pi), rng:NextNumber(-0.3, 0.3)),
			leaves[rng:NextInteger(1, #leaves)],
			Enum.Material.SmoothPlastic,
			-- Asta 3.12: the bottom crown collided, so the see-through pass (ViewFade) skipped it and it
			-- filled half the phone screen at the Biter Den. It sits above head height: decor is enough.
			-- New-player recheck 2 (5.12): decor still collides, and a low crown (bottom at chest height)
			-- stopped the hero while ViewFade showed it see-through. Crowns never block walking.
			{ decor = true, collide = false }
		)
		-- Asta's #165 run: crowns 5-8 studs from the lens still filled 2/3 of a phone screen in the
		-- first fight. ViewFade fades parts marked FadeNear from further away (CameraConfig).
		crown:SetAttribute("FadeNear", true)
		-- Shadow audit 4.12: a tree that casts only its thin trunk looked pasted on. The lowest crowns
		-- cast a real shadow again (GroundShadowConfig.TreeCrownShadows); decor still keeps them out of
		-- shots and lines of sight.
		if i <= GroundShadowConfig.TreeCrownShadows then
			crown.CastShadow = true
			crown:SetAttribute("CrownShadow", true) -- TownDressing's forest shadow cut skips it
		end
	end
end

function TownProps.barrel(parent: Instance, ground: Vector3)
	cylinder(parent, "Barrel", 2.4, 1.8, CFrame.new(ground + Vector3.new(0, 1.2, 0)), Pal.Wood, Enum.Material.Wood)
	cylinder(
		parent,
		"Hoop",
		0.25,
		1.9,
		CFrame.new(ground + Vector3.new(0, 1.9, 0)),
		Pal.Iron,
		Enum.Material.Metal,
		DECOR
	)
	cylinder(
		parent,
		"Hoop",
		0.25,
		1.9,
		CFrame.new(ground + Vector3.new(0, 0.5, 0)),
		Pal.Iron,
		Enum.Material.Metal,
		DECOR
	)
end

function TownProps.crate(parent: Instance, cf: CFrame, size: number)
	part(
		parent,
		"Crate",
		Vector3.new(size, size, size),
		cf * CFrame.new(0, size / 2, 0),
		Pal.Wood,
		Enum.Material.WoodPlanks
	)
end

function TownProps.hayBale(parent: Instance, ground: Vector3, yaw: number)
	part(
		parent,
		"HayBale",
		Vector3.new(3, 1.6, 2),
		TownProps.yawCFrame(ground + Vector3.new(0, 0.8, 0), yaw),
		Color3.fromRGB(214, 180, 96),
		Enum.Material.Fabric
	)
end

local GOODS_COLORS: { [string]: { Color3 } } = {
	Fruit = { Color3.fromRGB(200, 40, 40), Color3.fromRGB(240, 200, 60), Color3.fromRGB(120, 180, 60) },
	Fish = { Color3.fromRGB(150, 170, 186), Color3.fromRGB(120, 140, 160) },
	Bread = { Color3.fromRGB(196, 140, 70), Color3.fromRGB(226, 178, 104) },
	Cloth = { Color3.fromRGB(120, 70, 150), Color3.fromRGB(60, 104, 172), Color3.fromRGB(196, 48, 52) },
	Pottery = { Color3.fromRGB(176, 100, 60), Color3.fromRGB(150, 84, 52) },
	Flowers = { Color3.fromRGB(230, 90, 140), Color3.fromRGB(250, 220, 80), Color3.fromRGB(150, 110, 220) },
	-- gate market (travelling traders, goods from the wild zones)
	Trophies = { Color3.fromRGB(122, 84, 54), Color3.fromRGB(218, 224, 234), Color3.fromRGB(92, 88, 96) },
	Crystals = { Color3.fromRGB(150, 220, 255), Color3.fromRGB(255, 120, 40), Color3.fromRGB(110, 190, 250) },
	Herbs = { Color3.fromRGB(205, 228, 255), Color3.fromRGB(196, 50, 46), Color3.fromRGB(86, 140, 62) },
	Supplies = { Color3.fromRGB(150, 110, 70), Color3.fromRGB(232, 214, 170), Color3.fromRGB(255, 196, 110) },
}
local IVORY = Color3.fromRGB(236, 226, 200)
local MOONPETAL_NIGHT = Color3.fromRGB(150, 210, 255)

-- Market stall: a plank counter with a cloth and a top board, four posts, a striped sloping awning with
-- a scalloped edge, a shelf at the back, goods heaped in tilted display crates, goods hanging from a rail
-- under the awning, a lantern, sacks and crates around it, and an optional keeper.
local GOODS_LABEL: { [string]: string } = {
	Fruit = "FRUIT",
	Fish = "FRESH FISH",
	Bread = "BREAD",
	Cloth = "CLOTH",
	Pottery = "POTS",
	Flowers = "FLOWERS",
	Trophies = "TROPHIES",
	Crystals = "FROST & EMBER",
	Herbs = "HERBS",
	Supplies = "SUPPLIES",
}

-- One goods item at cf (sitting on its bottom), by kind.
local function goodsItem(parent: Instance, kind: string, cf: CFrame, color: Color3)
	if kind == "Fruit" then
		part(parent, "Goods", Vector3.new(0.6, 0.6, 0.6), cf * CFrame.new(0, 0.3, 0), color, nil, {
			decor = true,
			shape = Enum.PartType.Ball,
		})
	elseif kind == "Flowers" then
		part(parent, "Stem", Vector3.new(0.12, 0.9, 0.12), cf * CFrame.new(0, 0.45, 0), Pal.Leaves[1], nil, DECOR)
		part(parent, "Goods", Vector3.new(0.55, 0.55, 0.55), cf * CFrame.new(0, 1, 0), color, nil, {
			decor = true,
			shape = Enum.PartType.Ball,
		})
	elseif kind == "Fish" then
		part(
			parent,
			"Goods",
			Vector3.new(0.4, 0.3, 1.3),
			cf * CFrame.new(0, 0.15, 0),
			color,
			Enum.Material.Metal,
			DECOR
		)
		part(
			parent,
			"FishTail",
			Vector3.new(0.1, 0.45, 0.4),
			cf * CFrame.new(0, 0.2, 0.75),
			color,
			Enum.Material.Metal,
			DECOR
		)
	elseif kind == "Pottery" then
		cylinder(parent, "Goods", 0.8, 0.6, cf * CFrame.new(0, 0.4, 0), color, Enum.Material.Slate, DECOR)
		part(
			parent,
			"PotBelly",
			Vector3.new(0.75, 0.75, 0.75),
			cf * CFrame.new(0, 0.45, 0),
			color,
			Enum.Material.Slate,
			{
				decor = true,
				shape = Enum.PartType.Ball,
			}
		)
	elseif kind == "Bread" then
		part(parent, "Goods", Vector3.new(0.9, 0.45, 0.55), cf * CFrame.new(0, 0.22, 0), color, nil, DECOR)
		part(
			parent,
			"Crust",
			Vector3.new(0.7, 0.1, 0.12),
			cf * CFrame.new(0, 0.48, 0),
			Color3.fromRGB(236, 200, 140),
			nil,
			DECOR
		)
	elseif kind == "Trophies" then
		-- a folded pelt with a curved horn on top (Gnarlhorn country)
		part(
			parent,
			"Goods",
			Vector3.new(1.1, 0.3, 0.8),
			cf * CFrame.new(0, 0.15, 0),
			color,
			Enum.Material.Fabric,
			DECOR
		)
		local horn = cf * CFrame.new(-0.25, 0.4, 0) * CFrame.Angles(0, 0, math.rad(-55))
		part(parent, "Horn", Vector3.new(0.22, 0.5, 0.22), horn, IVORY, nil, DECOR)
		part(
			parent,
			"HornTip",
			Vector3.new(0.14, 0.4, 0.14),
			horn * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(40)) * CFrame.new(0, 0.15, 0),
			IVORY,
			nil,
			DECOR
		)
	elseif kind == "Crystals" then
		-- frost shards (Frostfang Peaks, icy glass) or ember stones (Ember Wastes, always glowing)
		local hot = color.R > color.B
		for i, a in { -18, 0, 22 } do
			local h = if i == 2 then 1.1 else 0.7
			local shard = part(
				parent,
				"Goods",
				Vector3.new(0.28, h, 0.28),
				cf * CFrame.new((i - 2) * 0.22, h / 2, 0) * CFrame.Angles(0, math.rad(45), math.rad(a)),
				color,
				if hot then Enum.Material.Neon else Enum.Material.Glass,
				DECOR
			)
			if not hot then
				shard.Transparency = 0.15
			end
		end
	elseif kind == "Herbs" then
		if color.B > 200 then -- moonpetal: pale by day, softly glowing at night
			part(parent, "Stem", Vector3.new(0.1, 0.8, 0.1), cf * CFrame.new(0, 0.4, 0), Pal.Leaves[1], nil, DECOR)
			local petal = part(parent, "Goods", Vector3.new(0.5, 0.5, 0.5), cf * CFrame.new(0, 0.9, 0), color, nil, {
				decor = true,
				shape = Enum.PartType.Ball,
			})
			nightGlow(petal, MOONPETAL_NIGHT)
		elseif color.R > color.G then -- a red-capped mushroom
			cylinder(parent, "Stem", 0.35, 0.22, cf * CFrame.new(0, 0.18, 0), IVORY, nil, DECOR)
			cylinder(parent, "Goods", 0.22, 0.7, cf * CFrame.new(0, 0.42, 0), color, nil, DECOR)
		else -- a tied bundle of herbs
			part(
				parent,
				"Goods",
				Vector3.new(0.4, 0.9, 0.4),
				cf * CFrame.new(0, 0.45, 0),
				color,
				Enum.Material.Grass,
				DECOR
			)
			part(parent, "Tie", Vector3.new(0.44, 0.12, 0.44), cf * CFrame.new(0, 0.35, 0), Pal.Wood, nil, DECOR)
		end
	elseif kind == "Supplies" then
		if color.R > 250 then -- a small travel lantern
			local glass =
				part(parent, "Goods", Vector3.new(0.4, 0.5, 0.4), cf * CFrame.new(0, 0.25, 0), color, nil, DECOR)
			nightGlow(glass, Pal.WindowNight)
			part(
				parent,
				"Cap",
				Vector3.new(0.5, 0.12, 0.5),
				cf * CFrame.new(0, 0.56, 0),
				Pal.Iron,
				Enum.Material.Metal,
				DECOR
			)
		elseif color.G > 200 then -- a rolled map
			part(
				parent,
				"Goods",
				Vector3.new(1.1, 0.26, 0.26),
				cf * CFrame.new(0, 0.13, 0) * CFrame.Angles(0, 0, math.rad(90)),
				color,
				nil,
				{ decor = true, shape = Enum.PartType.Cylinder }
			)
		else -- a coil of rope
			cylinder(parent, "Goods", 0.3, 0.9, cf * CFrame.new(0, 0.15, 0), color, Enum.Material.Fabric, DECOR)
			cylinder(parent, "Coil", 0.32, 0.4, cf * CFrame.new(0, 0.16, 0), Pal.WoodDark, nil, DECOR)
		end
	else -- Cloth: folded stacks
		for i = 0, 2 do
			part(
				parent,
				"Goods",
				Vector3.new(1, 0.22, 0.75),
				cf * CFrame.new(0, 0.11 + i * 0.23, 0),
				if i == 1 then Pal.Plaster else color,
				Enum.Material.Fabric,
				DECOR
			)
		end
	end
end

-- Something hanging from the rail under the awning, by kind.
local function hangingGoods(parent: Instance, kind: string, cf: CFrame, color: Color3)
	part(
		parent,
		"String",
		Vector3.new(0.06, 0.7, 0.06),
		cf * CFrame.new(0, -0.35, 0),
		Pal.WoodDark,
		nil,
		DECOR_NOCOLLIDE
	)
	local at = cf * CFrame.new(0, -0.7, 0)
	if kind == "Cloth" then
		part(
			parent,
			"Drape",
			Vector3.new(0.9, 2.4, 0.08),
			at * CFrame.new(0, -1.2, 0),
			color,
			Enum.Material.Fabric,
			DECOR_NOCOLLIDE
		)
	elseif kind == "Fish" then
		part(
			parent,
			"Hanging",
			Vector3.new(0.3, 1.3, 0.45),
			at * CFrame.new(0, -0.65, 0),
			color,
			Enum.Material.Metal,
			DECOR_NOCOLLIDE
		)
	elseif kind == "Flowers" then
		cylinder(parent, "Basket", 0.6, 1, at * CFrame.new(0, -0.5, 0), Pal.Wood, Enum.Material.Fabric, DECOR_NOCOLLIDE)
		part(parent, "Hanging", Vector3.new(1, 0.6, 1), at * CFrame.new(0, -0.05, 0), color, nil, {
			decor = true,
			collide = false,
			shape = Enum.PartType.Ball,
		})
	elseif kind == "Bread" then
		part(parent, "Hanging", Vector3.new(0.9, 0.9, 0.25), at * CFrame.new(0, -0.45, 0), color, nil, DECOR_NOCOLLIDE)
	elseif kind == "Pottery" then
		cylinder(parent, "Hanging", 0.5, 0.8, at * CFrame.new(0, -0.3, 0), color, Enum.Material.Slate, DECOR_NOCOLLIDE)
	elseif kind == "Trophies" then -- a short hanging pelt (Studio 1.12: long ones hid the keeper's face)
		part(
			parent,
			"Drape",
			Vector3.new(0.8, 1.1, 0.1),
			at * CFrame.new(0, -0.55, 0),
			color,
			Enum.Material.Fabric,
			DECOR_NOCOLLIDE
		)
		part(
			parent,
			"Tail",
			Vector3.new(0.2, 0.45, 0.12),
			at * CFrame.new(0, -1.3, 0),
			color,
			Enum.Material.Fabric,
			DECOR_NOCOLLIDE
		)
	elseif kind == "Crystals" then -- a crystal pendant
		local hot = color.R > color.B
		part(
			parent,
			"Hanging",
			Vector3.new(0.3, 0.7, 0.3),
			at * CFrame.new(0, -0.35, 0) * CFrame.Angles(0, math.rad(45), 0),
			color,
			if hot then Enum.Material.Neon else Enum.Material.Glass,
			DECOR_NOCOLLIDE
		)
	elseif kind == "Herbs" then -- drying herbs, heads down
		for i = -1, 1 do
			part(
				parent,
				"Hanging",
				Vector3.new(0.25, 1.1, 0.25),
				at * CFrame.new(i * 0.2, -0.55, 0) * CFrame.Angles(0, 0, math.rad(i * 10)),
				if i == 0 then Pal.Leaves[2] else color,
				Enum.Material.Grass,
				DECOR_NOCOLLIDE
			)
		end
	elseif kind == "Supplies" then -- a lantern for sale (glows at night)
		local glass = part(
			parent,
			"Hanging",
			Vector3.new(0.5, 0.65, 0.5),
			at * CFrame.new(0, -0.33, 0),
			LANTERN_DAY,
			nil,
			DECOR_NOCOLLIDE
		)
		nightGlow(glass, Pal.WindowNight)
		part(
			parent,
			"Cap",
			Vector3.new(0.62, 0.14, 0.62),
			at * CFrame.new(0, 0.02, 0),
			Pal.Iron,
			Enum.Material.Metal,
			DECOR_NOCOLLIDE
		)
	else -- Fruit: a string of onions / garlic
		for i = 0, 2 do
			part(
				parent,
				"Hanging",
				Vector3.new(0.45, 0.45, 0.45),
				at * CFrame.new(0, -0.25 - i * 0.42, 0),
				if i % 2 == 0 then Color3.fromRGB(236, 226, 200) else Color3.fromRGB(176, 110, 60),
				nil,
				{
					decor = true,
					collide = false,
					shape = Enum.PartType.Ball,
				}
			)
		end
	end
end

-- A display crate tilted towards the customer, heaped with goods. cf = crate bottom centre.
local function displayCrate(parent: Instance, kind: string, cf: CFrame, colors: { Color3 }, seed: number)
	local w, d = 2.2, 1.3
	local tilt = cf * CFrame.Angles(math.rad(-14), 0, 0)
	part(
		parent,
		"DisplayCrate",
		Vector3.new(w, 0.5, d),
		tilt * CFrame.new(0, 0.25, 0),
		Pal.Wood,
		Enum.Material.WoodPlanks,
		DECOR
	)
	local few = kind == "Fish" or kind == "Cloth" or kind == "Trophies"
	local n = if kind == "Fish" or kind == "Trophies" then 3 elseif kind == "Cloth" then 2 else 6
	for i = 0, n - 1 do
		local cols = if few then n else 3
		local row = math.floor(i / cols)
		local x = -w / 2 + (i % cols + 0.5) * (w / cols)
		local z = -d / 2 + (row + 0.5) * (d / 2)
		local item = tilt * CFrame.new(x, 0.45 + row * 0.12, if few then 0 else z)
		if kind == "Fish" then
			item *= CFrame.Angles(0, math.rad(20 * ((i % 2) * 2 - 1)), 0)
		end
		goodsItem(parent, kind, item, colors[(i + seed) % #colors + 1])
	end
end

function TownProps.stall(parent: Instance, def: TownConfig.Stall, index: number)
	local m = model(parent, `Stall{index}`)
	local cf = TownProps.yawCFrame(def.Position, def.Yaw)
	local w, d = 8, 5
	local colors = GOODS_COLORS[def.Goods] or GOODS_COLORS.Fruit
	local front = -d / 2 + 0.8
	-- counter: plank body, a lighter top board, a cloth with a fringe over the front
	part(m, "Counter", Vector3.new(w, 2.8, 1.6), cf * CFrame.new(0, 1.4, front), Pal.Wood, Enum.Material.WoodPlanks)
	part(
		m,
		"CounterTop",
		Vector3.new(w + 0.3, 0.25, 1.9),
		cf * CFrame.new(0, 2.92, front),
		Color3.fromRGB(150, 108, 66),
		Enum.Material.Wood,
		DECOR
	)
	-- the cloth over the counter front carries the goods name (Studio 30.11: a board over the awning sat
	-- under the keepers' "!" markers and hid the shop signs behind)
	local cloth = part(
		m,
		"Cloth",
		Vector3.new(w * 0.6, 1.5, 0.08),
		cf * CFrame.new(0, 2.1, front - 0.85),
		def.Awning,
		Enum.Material.Fabric,
		DECOR
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 1
	gui.Parent = cloth
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 0.8)
	label.Position = UDim2.fromScale(0, 0.05)
	label.BackgroundTransparency = 1
	label.Text = GOODS_LABEL[def.Goods] or def.Goods
	label.Font = Enum.Font.Fantasy
	label.TextScaled = true
	label.TextColor3 = Pal.Gold
	label.TextStrokeTransparency = 0.4
	label.Parent = gui
	part(
		m,
		"Fringe",
		Vector3.new(w * 0.6, 0.2, 0.1),
		cf * CFrame.new(0, 1.3, front - 0.86),
		Pal.Gold,
		Enum.Material.Fabric,
		DECOR
	)
	for _, sx in { -1, 1 } do
		part(
			m,
			"PostFront",
			Vector3.new(0.4, 7, 0.4),
			cf * CFrame.new(sx * (w / 2 - 0.2), 3.5, -d / 2),
			Pal.WoodDark,
			Enum.Material.Wood,
			DECOR
		)
		part(
			m,
			"PostBack",
			Vector3.new(0.4, 8.5, 0.4),
			cf * CFrame.new(sx * (w / 2 - 0.2), 4.25, d / 2),
			Pal.WoodDark,
			Enum.Material.Wood,
			DECOR
		)
	end
	-- awning: stripes across the width, tilted down towards the front, with a scalloped edge
	local slope = math.atan2(1.5, d)
	local stripes = 6
	local depth = d + 1.6
	for i = 1, stripes do
		local x = -w / 2 - 0.5 + (i - 0.5) * ((w + 1) / stripes)
		local color = if i % 2 == 0 then Pal.Plaster else def.Awning
		part(
			m,
			"Awning",
			Vector3.new((w + 1) / stripes, 0.2, depth),
			cf * CFrame.new(x, 7.85, 0) * CFrame.Angles(-slope, 0, 0),
			color,
			Enum.Material.Fabric,
			DECOR_NOCOLLIDE
		)
		local edge = cf * CFrame.new(x, 7.85, 0) * CFrame.Angles(-slope, 0, 0) * CFrame.new(0, 0, -depth / 2)
		part(
			m,
			"Valance",
			Vector3.new((w + 1) / stripes - 0.1, 0.7, 0.08),
			CFrame.new(edge.Position + Vector3.new(0, -0.4, 0)) * (cf - cf.Position),
			color,
			Enum.Material.Fabric,
			DECOR_NOCOLLIDE
		)
	end
	-- rail under the awning front with hanging goods
	part(
		m,
		"Rail",
		Vector3.new(w - 0.4, 0.2, 0.2),
		cf * CFrame.new(0, 6.5, -d / 2),
		Pal.WoodDark,
		Enum.Material.Wood,
		DECOR
	)
	-- (only towards the posts, so the keeper's face stays clear)
	for i, x in { -3.1, -2.2, 2.2, 3.1 } do
		hangingGoods(m, def.Goods, cf * CFrame.new(x, 6.4, -d / 2), colors[i % #colors + 1])
	end
	-- two display crates on the counter, a back shelf with more goods
	for i, x in { -1.9, 1.9 } do
		displayCrate(m, def.Goods, cf * CFrame.new(x, 3.05, front), colors, i)
	end
	part(
		m,
		"Shelf",
		Vector3.new(w - 1, 0.25, 1),
		cf * CFrame.new(0, 3.6, d / 2 - 0.5),
		Pal.Wood,
		Enum.Material.WoodPlanks,
		DECOR
	)
	for i = 0, 4 do
		goodsItem(m, def.Goods, cf * CFrame.new(-2.8 + i * 1.4, 3.72, d / 2 - 0.5), colors[(i + 1) % #colors + 1])
	end
	-- a lantern on the front left post
	local lantern = part(
		m,
		"Lantern",
		Vector3.new(0.55, 0.75, 0.55),
		cf * CFrame.new(-w / 2 + 0.2, 5.6, -d / 2 - 0.45),
		LANTERN_DAY,
		Enum.Material.SmoothPlastic,
		DECOR
	)
	nightGlow(lantern, Pal.WindowNight) -- lit after dusk
	part(
		m,
		"LanternCap",
		Vector3.new(0.75, 0.2, 0.75),
		lantern.CFrame * CFrame.new(0, 0.47, 0),
		Pal.Iron,
		Enum.Material.Metal,
		DECOR
	)
	-- crates, a sack and a basket beside the stall
	TownProps.crate(m, cf * CFrame.new(w / 2 + 1, 0, 1), 1.6)
	TownProps.crate(m, cf * CFrame.new(w / 2 + 1.1, 1.6, 1.1) * CFrame.Angles(0, 0.35, 0), 1.2)
	part(
		m,
		"Sack",
		Vector3.new(1.2, 1.5, 1),
		cf * CFrame.new(-w / 2 - 0.9, 0.75, 1.2) * CFrame.Angles(0, 0.4, math.rad(6)),
		Color3.fromRGB(200, 182, 140),
		Enum.Material.Fabric
	)
	cylinder(
		m,
		"Basket",
		0.9,
		1.4,
		cf * CFrame.new(w / 2 + 1, 0.45, -1.2),
		Color3.fromRGB(170, 128, 72),
		Enum.Material.Fabric,
		DECOR
	)
	for i = 0, 2 do
		goodsItem(
			m,
			def.Goods,
			cf * CFrame.new(w / 2 + 0.7 + i * 0.3, 0.75, -1.2 + (i % 2) * 0.3),
			colors[i % #colors + 1]
		)
	end
	if def.Keeper then
		local keeper = TownProps.person(
			m,
			def.Keeper.Name,
			cf * CFrame.new(0, 0, 1.2),
			"Townsfolk",
			def.Awning,
			def.Keeper.Lines,
			index
		)
		-- the errand "!" floats above the awning, not under it (Studio 30.11, Tamsin)
		keeper:SetAttribute("MarkerOffset", TownConfig.StallMarkerOffset)
	end
end

-- Hero statue on a plinth (fountain centrepiece): a knight raising a sword.
function TownProps.statue(parent: Instance, cf: CFrame)
	local m = model(parent, "HeroStatue")
	local stone = Color3.fromRGB(176, 172, 164)
	local mat = Enum.Material.Marble
	part(m, "LegL", Vector3.new(0.9, 2.6, 0.9), cf * CFrame.new(-0.5, 1.3, 0), stone, mat)
	part(m, "LegR", Vector3.new(0.9, 2.6, 0.9), cf * CFrame.new(0.5, 1.3, 0.3), stone, mat)
	part(m, "Body", Vector3.new(2.2, 2.6, 1.2), cf * CFrame.new(0, 3.9, 0), stone, mat)
	part(m, "Head", Vector3.new(1.2, 1.2, 1.2), cf * CFrame.new(0, 5.8, 0), stone, mat)
	part(
		m,
		"Cape",
		Vector3.new(2.2, 3.6, 0.2),
		cf * CFrame.new(0, 3.6, 0.7) * CFrame.Angles(math.rad(10), 0, 0),
		stone,
		mat,
		DECOR
	)
	part(m, "ArmUp", Vector3.new(0.7, 2.4, 0.7), cf * CFrame.new(1.5, 5.6, 0), stone, mat)
	part(m, "Sword", Vector3.new(0.3, 5, 0.6), cf * CFrame.new(1.5, 9.2, 0), stone, mat, DECOR)
	part(m, "Guard", Vector3.new(1.6, 0.3, 0.4), cf * CFrame.new(1.5, 6.8, 0), Pal.Gold, Enum.Material.Metal, DECOR)
	part(m, "ArmShield", Vector3.new(0.7, 2.2, 0.7), cf * CFrame.new(-1.45, 3.8, 0), stone, mat)
	part(m, "Shield", Vector3.new(0.3, 2.4, 2), cf * CFrame.new(-1.95, 3.6, -0.3), stone, mat, DECOR)
	return m
end

-- Bunting: a rope between two points with hanging pennants.
function TownProps.bunting(parent: Instance, a: Vector3, b: Vector3, index: number)
	local m = model(parent, "Bunting")
	local span = (b - a).Magnitude
	local mid = (a + b) / 2
	part(
		m,
		"Rope",
		Vector3.new(0.12, 0.12, span),
		CFrame.lookAt(mid, mid + (b - a)),
		Pal.WoodDark,
		nil,
		DECOR_NOCOLLIDE
	)
	local count = math.floor(span / 1.6)
	for i = 1, count do
		local t = i / (count + 1)
		local p = a:Lerp(b, t) - Vector3.new(0, 0.5, 0)
		local color = Pal.Bunting[((i + index) % #Pal.Bunting) + 1]
		part(
			m,
			"Pennant",
			Vector3.new(0.7, 0.7, 0.06),
			CFrame.lookAt(p, p + (b - a):Cross(Vector3.yAxis)) * CFrame.Angles(0, 0, math.rad(45)),
			color,
			Enum.Material.Fabric,
			DECOR_NOCOLLIDE
		)
	end
end

-- Fence posts + two rails between two ground points.
function TownProps.fence(parent: Instance, a: Vector3, b: Vector3)
	local span = (b - a).Magnitude
	local dir = (b - a).Unit
	local posts = math.max(1, math.floor(span / 4))
	for i = 0, posts do
		local p = a + dir * (span * i / posts)
		part(
			parent,
			"FencePost",
			Vector3.new(0.5, 3, 0.5),
			CFrame.new(p + Vector3.new(0, 1.5, 0)),
			Pal.WoodDark,
			Enum.Material.Wood,
			DECOR
		)
	end
	for _, y in { 1.1, 2.3 } do
		local mid = (a + b) / 2 + Vector3.new(0, y, 0)
		part(
			parent,
			"FenceRail",
			Vector3.new(0.25, 0.3, span),
			CFrame.lookAt(mid, mid + dir),
			Pal.Wood,
			Enum.Material.Wood
		)
	end
end

function TownProps.flag(parent: Instance, top: Vector3)
	cylinder(
		parent,
		"FlagPole",
		7,
		0.3,
		CFrame.new(top + Vector3.new(0, 3.5, 0)),
		Pal.WoodDark,
		Enum.Material.Wood,
		DECOR
	)
	part(
		parent,
		"Flag",
		Vector3.new(0.1, 2.4, 3.6),
		CFrame.new(top + Vector3.new(0, 5.6, 1.9)),
		Pal.Banner,
		Enum.Material.Fabric,
		DECOR_NOCOLLIDE
	)
	part(
		parent,
		"FlagStripe",
		Vector3.new(0.12, 0.4, 3.6),
		CFrame.new(top + Vector3.new(0, 5.4, 1.9)),
		Pal.Gold,
		nil,
		DECOR_NOCOLLIDE
	)
end

TownProps.cylinder = cylinder
TownProps.addLight = addLight
TownProps.smoke = smoke

return TownProps
