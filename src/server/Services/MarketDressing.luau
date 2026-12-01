--!strict
-- Market dressing: the gate market square, the MARKET arch, lantern strings that light up at night, a
-- hanging icon sign beside every stall, and trodden earth under the street stalls (numbers in
-- MarketConfig). Runs once, after TownService built the town and TownDressing dressed it.
-- Cosmetic only: no gameplay, no remotes. All small pieces are decor (no shadow, touch or query).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local MarketConfig = require(ReplicatedStorage.Shared.Config.MarketConfig)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local TownProps = require(script.Parent.TownProps)

type PartOpts = TownProps.PartOpts

local Cfg = MarketConfig
local Pal = TownConfig.Palette
local G = TownConfig.Ground
local part = TownProps.part
local cylinder = TownProps.cylinder

local DECOR: PartOpts = { decor = true }
local DECOR_NOCOLLIDE: PartOpts = { decor = true, collide = false }
local BALL: PartOpts = { decor = true, collide = false, shape = Enum.PartType.Ball }

local MarketDressing = {}

local lightsLeft = 0

local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function light(at: BasePart)
	if lightsLeft <= 0 then
		return
	end
	lightsLeft -= 1
	TownProps.addLight(at, Cfg.Lights.Range, Cfg.Lights.Brightness, TownConfig.Lamp.Color, true)
end

-- A beam-like part from a to b (thickness t).
local function beam(parent: Instance, name: string, a: Vector3, b: Vector3, t: number, color: Color3)
	local mid = (a + b) / 2
	return part(
		parent,
		name,
		Vector3.new(t, t, (b - a).Magnitude),
		CFrame.lookAt(mid, b),
		color,
		Enum.Material.Wood,
		DECOR_NOCOLLIDE
	)
end

---------------------------------------------------------------------------------------------------
-- Ground: the gate square and the stall pads

local function gateSquare(parent: Instance)
	local sq = Cfg.GateSquare
	local top = G.StreetTop + sq.RaiseTop
	part(
		parent,
		"Square",
		Vector3.new(sq.Size.X, 0.4, sq.Size.Y),
		CFrame.new(sq.Center.X, top - 0.2, sq.Center.Y),
		Pal.Cobble,
		Enum.Material.Cobblestone
	)
end

local function stallPads(parent: Instance)
	for i = 1, math.min(Cfg.PadStalls, #TownConfig.Stalls) do
		local def = TownConfig.Stalls[i]
		local cf = TownProps.yawCFrame(def.Position, def.Yaw)
		part(
			parent,
			"Floor",
			Vector3.new(Cfg.PadSize.X, 0.2, Cfg.PadSize.Y),
			cf * CFrame.new(0, G.GrassTop + 0.03 - 0.1, 0),
			Cfg.PadColor,
			Enum.Material.Ground,
			DECOR
		)
	end
end

---------------------------------------------------------------------------------------------------
-- Lanterns

local function paperLantern(parent: Instance, ropeAt: Vector3, index: number)
	local size = Cfg.LanternSize
	local drop = Cfg.LanternDrop
	local colorIndex = (index - 1) % #Cfg.LanternColors + 1
	cylinder(
		parent,
		"LanternCap",
		drop + 0.12,
		0.3,
		CFrame.new(ropeAt - Vector3.new(0, (drop + 0.12) / 2, 0)),
		Pal.WoodDark,
		nil,
		DECOR_NOCOLLIDE
	)
	local body = part(
		parent,
		"PaperLantern",
		Vector3.new(size.X, size.X, size.X),
		CFrame.new(ropeAt - Vector3.new(0, drop + size.X / 2, 0)),
		Cfg.LanternColors[colorIndex],
		Enum.Material.SmoothPlastic,
		BALL
	)
	TownProps.nightGlow(body, Cfg.LanternNight[colorIndex])
end

local function lanternString(parent: Instance, def: MarketConfig.LanternString, index: number)
	local m = model(parent, "LanternString")
	local function at(t: number): Vector3
		return def.From:Lerp(def.To, t) - Vector3.new(0, 4 * def.Sag * t * (1 - t), 0)
	end
	local segments = 4
	for i = 1, segments do
		local a, b = at((i - 1) / segments), at(i / segments)
		local mid = (a + b) / 2
		part(
			m,
			"Rope",
			Vector3.new(0.1, 0.1, (b - a).Magnitude + 0.05),
			CFrame.lookAt(mid, b),
			Pal.WoodDark,
			nil,
			DECOR_NOCOLLIDE
		)
	end
	for i = 1, def.Lanterns do
		paperLantern(m, at(i / (def.Lanterns + 1)), i + index)
	end
end

-- An iron-capped lantern hanging under a beam or arm; glows at night, optionally a real light.
local function hangingLantern(parent: Instance, top: Vector3, withLight: boolean)
	part(
		parent,
		"Chain",
		Vector3.new(0.08, 0.5, 0.08),
		CFrame.new(top - Vector3.new(0, 0.25, 0)),
		Pal.Iron,
		Enum.Material.Metal,
		DECOR_NOCOLLIDE
	)
	part(
		parent,
		"LanternCap",
		Vector3.new(0.8, 0.2, 0.8),
		CFrame.new(top - Vector3.new(0, 0.6, 0)),
		Pal.Iron,
		Enum.Material.Metal,
		DECOR_NOCOLLIDE
	)
	local glass = part(
		parent,
		"Lantern",
		Vector3.new(0.6, 0.8, 0.6),
		CFrame.new(top - Vector3.new(0, 1.1, 0)),
		Color3.fromRGB(150, 120, 80),
		Enum.Material.SmoothPlastic,
		DECOR_NOCOLLIDE
	)
	TownProps.nightGlow(glass, Pal.WindowNight)
	if withLight then
		light(glass)
	end
end

---------------------------------------------------------------------------------------------------
-- The MARKET arch and the lantern poles

local function signText(board: BasePart, face: Enum.NormalId, text: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 1
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.92, 0.8)
	label.Position = UDim2.fromScale(0.04, 0.1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.Font = Enum.Font.Fantasy
	label.TextScaled = true
	label.TextColor3 = Pal.Gold
	label.TextStrokeTransparency = 0.35
	label.Parent = gui
end

local function arch(parent: Instance)
	local a = Cfg.Arch
	local m = model(parent, "MarketArch")
	local base = CFrame.new(a.Position)
	local hw, h = a.HalfWidth, a.Height
	for _, sx in { -1, 1 } do
		local x = sx * hw
		part(m, "Footing", Vector3.new(1.6, 0.8, 1.6), base * CFrame.new(x, 0.4, 0), Pal.StoneDark, Enum.Material.Slate)
		part(m, "Post", Vector3.new(0.9, h, 0.9), base * CFrame.new(x, h / 2, 0), Pal.WoodDark, Enum.Material.Wood)
		-- knee brace into the beam
		beam(
			m,
			"Brace",
			(base * CFrame.new(x, h - 2.6, 0)).Position,
			(base * CFrame.new(x - sx * 2.2, h - 0.6, 0)).Position,
			0.4,
			Pal.WoodDark
		)
		-- a banner down the inner face of each post
		part(
			m,
			"Banner",
			Vector3.new(1.4, 4.2, 0.08),
			base * CFrame.new(x - sx * 0.2, h - 3.8, -0.5),
			a.BannerColors[1],
			Enum.Material.Fabric,
			DECOR_NOCOLLIDE
		)
		part(
			m,
			"BannerStripe",
			Vector3.new(0.4, 4.2, 0.1),
			base * CFrame.new(x - sx * 0.2, h - 3.8, -0.5),
			a.BannerColors[2],
			Enum.Material.Fabric,
			DECOR_NOCOLLIDE
		)
		part(
			m,
			"Banner",
			Vector3.new(1.4, 4.2, 0.08),
			base * CFrame.new(x - sx * 0.2, h - 3.8, 0.5),
			a.BannerColors[1],
			Enum.Material.Fabric,
			DECOR_NOCOLLIDE
		)
		hangingLantern(m, (base * CFrame.new(x - sx * 3.6, h - 0.8, 0)).Position, sx == -1)
	end
	part(
		m,
		"Beam",
		Vector3.new(hw * 2 + 2, 0.8, 1),
		base * CFrame.new(0, h - 0.4, 0),
		Pal.Wood,
		Enum.Material.Wood,
		DECOR_NOCOLLIDE
	)
	-- a little shingled ridge on top
	for _, sz in { -1, 1 } do
		part(
			m,
			"Roof",
			Vector3.new(hw * 2 + 2.6, 0.18, 1.1),
			base * CFrame.new(0, h + 0.15, sz * 0.38) * CFrame.Angles(sz * math.rad(28), 0, 0),
			Color3.fromRGB(150, 62, 44),
			Enum.Material.Slate,
			DECOR_NOCOLLIDE
		)
	end
	-- the sign on two chains, lettered on both faces
	local sw, sh = a.SignSize.X, a.SignSize.Y
	local signY = h - 0.8 - 0.9 - sh / 2
	for _, sx in { -1, 1 } do
		part(
			m,
			"Chain",
			Vector3.new(0.1, 0.9, 0.1),
			base * CFrame.new(sx * (sw / 2 - 0.6), h - 0.8 - 0.45, 0),
			Pal.Iron,
			Enum.Material.Metal,
			DECOR_NOCOLLIDE
		)
	end
	local board = part(
		m,
		"SignBoard",
		Vector3.new(sw, sh, 0.25),
		base * CFrame.new(0, signY, 0),
		Pal.WoodDark,
		Enum.Material.WoodPlanks,
		DECOR_NOCOLLIDE
	)
	part(
		m,
		"SignFrame",
		Vector3.new(sw + 0.3, sh + 0.3, 0.18),
		base * CFrame.new(0, signY, 0),
		Pal.Gold,
		Enum.Material.Metal,
		DECOR_NOCOLLIDE
	)
	signText(board, Enum.NormalId.Front, a.Text)
	signText(board, Enum.NormalId.Back, a.Text)
end

local function poles(parent: Instance)
	for i, ground in Cfg.Poles do
		local m = model(parent, "LanternPole")
		local cf = CFrame.new(ground)
		local h = Cfg.PoleHeight
		part(m, "Footing", Vector3.new(1.4, 0.7, 1.4), cf * CFrame.new(0, 0.35, 0), Pal.StoneDark, Enum.Material.Slate)
		part(m, "Pole", Vector3.new(0.6, h, 0.6), cf * CFrame.new(0, h / 2, 0), Pal.WoodDark, Enum.Material.Wood)
		part(
			m,
			"Pennant",
			Vector3.new(0.06, 0.9, 1.6),
			cf * CFrame.new(0, h + 0.2, -0.8),
			Pal.Bunting[i % #Pal.Bunting + 1],
			Enum.Material.Fabric,
			DECOR_NOCOLLIDE
		)
		part(
			m,
			"PoleTop",
			Vector3.new(0.12, 1.2, 0.12),
			cf * CFrame.new(0, h + 0.3, 0),
			Pal.Iron,
			Enum.Material.Metal,
			DECOR
		)
		-- a short arm with a lantern towards the square
		local inward = if ground.X < 0 then 1 else -1
		beam(
			m,
			"Arm",
			(cf * CFrame.new(0, h - 2.2, 0)).Position,
			(cf * CFrame.new(inward * 1.6, h - 2.2, 0)).Position,
			0.25,
			Pal.Iron
		)
		hangingLantern(m, (cf * CFrame.new(inward * 1.4, h - 2.2, 0)).Position, true)
	end
end

---------------------------------------------------------------------------------------------------
-- Hanging icon signs beside the stalls

-- Icon pieces on the board: u along the board (local Z), v up; thicker than the board so they show on
-- both faces.
local function iconPiece(
	parent: Instance,
	board: CFrame,
	size: Vector2,
	u: number,
	v: number,
	angle: number,
	color: Color3,
	opts: PartOpts?
)
	local t = Cfg.StallSign.Board.X + 0.1
	return part(
		parent,
		"Icon",
		Vector3.new(t, size.Y, size.X),
		board * CFrame.new(0, v, u) * CFrame.Angles(math.rad(angle), 0, 0),
		color,
		Enum.Material.SmoothPlastic,
		opts or DECOR_NOCOLLIDE
	)
end

local V2 = Vector2.new
local function icon(parent: Instance, board: CFrame, kind: string)
	local ivory = Color3.fromRGB(236, 226, 200)
	if kind == "Fruit" then
		iconPiece(parent, board, V2(0.75, 0.75), 0, -0.1, 0, Color3.fromRGB(200, 40, 40))
		iconPiece(parent, board, V2(0.35, 0.18), 0.18, 0.38, 30, Pal.Leaves[2])
	elseif kind == "Fish" then
		iconPiece(parent, board, V2(0.9, 0.4), -0.1, 0, 0, Color3.fromRGB(110, 150, 190))
		iconPiece(parent, board, V2(0.3, 0.3), 0.5, 0, 45, Color3.fromRGB(110, 150, 190))
	elseif kind == "Bread" then
		iconPiece(parent, board, V2(1, 0.45), 0, -0.05, 0, Color3.fromRGB(196, 140, 70))
		iconPiece(parent, board, V2(0.7, 0.1), 0, 0.2, 0, Color3.fromRGB(236, 200, 140))
	elseif kind == "Cloth" then
		iconPiece(parent, board, V2(0.9, 0.3), 0, -0.2, 0, Color3.fromRGB(120, 70, 150))
		iconPiece(parent, board, V2(0.9, 0.3), 0, 0.15, 0, Color3.fromRGB(60, 104, 172))
	elseif kind == "Pottery" then
		iconPiece(parent, board, V2(0.7, 0.6), 0, -0.15, 0, Color3.fromRGB(176, 100, 60))
		iconPiece(parent, board, V2(0.35, 0.35), 0, 0.3, 0, Color3.fromRGB(150, 84, 52))
	elseif kind == "Flowers" then
		iconPiece(parent, board, V2(0.1, 0.6), 0, -0.25, 0, Pal.Leaves[1])
		iconPiece(parent, board, V2(0.55, 0.55), 0, 0.2, 45, Color3.fromRGB(230, 90, 140))
	elseif kind == "Trophies" then
		iconPiece(parent, board, V2(0.22, 0.7), -0.2, -0.05, -30, ivory)
		iconPiece(parent, board, V2(0.16, 0.45), 0.05, 0.4, -75, ivory)
	elseif kind == "Crystals" then
		iconPiece(parent, board, V2(0.45, 0.45), -0.2, 0.05, 45, Color3.fromRGB(150, 220, 255))
		iconPiece(parent, board, V2(0.32, 0.32), 0.3, -0.15, 45, Color3.fromRGB(255, 120, 40))
	elseif kind == "Herbs" then
		iconPiece(parent, board, V2(0.1, 0.5), 0, -0.3, 0, Pal.Leaves[1])
		iconPiece(parent, board, V2(0.4, 0.4), -0.15, 0.1, 45, Pal.Leaves[2])
		iconPiece(parent, board, V2(0.3, 0.3), 0.18, 0.25, 45, Color3.fromRGB(205, 228, 255))
	elseif kind == "Supplies" then
		iconPiece(parent, board, V2(0.4, 0.55), 0, -0.1, 0, Color3.fromRGB(236, 176, 70))
		iconPiece(parent, board, V2(0.55, 0.12), 0, 0.25, 0, Pal.Iron)
	end
end

local function stallSign(parent: Instance, def: TownConfig.Stall, index: number)
	local s = Cfg.StallSign
	local m = model(parent, `StallSign{index}`)
	local offset = s.PoleOffset
	if s.OtherCorner[index] then
		offset = Vector3.new(-offset.X, offset.Y, offset.Z)
	end
	local cf = TownProps.yawCFrame(def.Position, def.Yaw) * CFrame.new(offset)
	part(
		m,
		"SignPost",
		Vector3.new(0.35, s.PoleHeight, 0.35),
		cf * CFrame.new(0, s.PoleHeight / 2, 0),
		Pal.WoodDark,
		Enum.Material.Wood,
		DECOR
	)
	local armY = s.PoleHeight - 0.25
	part(
		m,
		"Arm",
		Vector3.new(0.18, 0.18, s.Arm),
		cf * CFrame.new(0, armY, -s.Arm / 2),
		Pal.Iron,
		Enum.Material.Metal,
		DECOR_NOCOLLIDE
	)
	local boardCf = cf * CFrame.new(0, armY - 0.35 - s.Board.Y / 2, -s.Arm / 2 - 0.1)
	part(m, "SignBoard", s.Board, boardCf, s.BoardColor, Enum.Material.Wood, DECOR_NOCOLLIDE)
	-- the stall's own colour as a strip along the bottom edge
	part(
		m,
		"SignStripe",
		Vector3.new(s.Board.X + 0.04, 0.18, s.Board.Z),
		boardCf * CFrame.new(0, -s.Board.Y / 2 + 0.09, 0),
		def.Awning,
		Enum.Material.Fabric,
		DECOR_NOCOLLIDE
	)
	icon(m, boardCf * CFrame.new(0, 0.1, 0), def.Goods)
end

---------------------------------------------------------------------------------------------------
-- Imported trophy models (MarketConfig.Trophies): hung from a crossbar between a stall's back posts

local function findTemplate(name: string): Instance?
	local models = ServerStorage:FindFirstChild("Models")
	local props = models and models:FindFirstChild("Props")
	return props and props:FindFirstChild(name)
end

local function trophy(parent: Instance, def: any)
	local template = findTemplate(def.Template)
	if template == nil or not (template:IsA("Model") or template:IsA("BasePart")) then
		return -- not imported into this place: the stall stays as it was
	end
	local stall: TownConfig.Stall? = nil
	for _, s in TownConfig.Stalls do
		if s.Goods == def.StallGoods then
			stall = s
			break
		end
	end
	if stall == nil then
		return
	end
	local m: Model
	if template:IsA("Model") then
		m = template:Clone()
	else
		m = Instance.new("Model")
		template:Clone().Parent = m
	end
	m.Name = def.Template
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
		end
	end
	m.WorldPivot = m:GetBoundingBox()
	local _, size = m:GetBoundingBox()
	local turned = CFrame.Angles(0, math.rad(def.Turn), 0)
	local width = math.abs(turned:VectorToWorldSpace(Vector3.new(size.X, 0, 0)).X)
		+ math.abs(turned:VectorToWorldSpace(Vector3.new(0, 0, size.Z)).X)
	if width > 0 then
		m:ScaleTo(m:GetScale() * def.Width / width)
	end
	local cf = TownProps.yawCFrame(stall.Position, stall.Yaw)
	-- the model's front (-Z, Roblox's forward) faces the customer, who stands at the stall's -z side
	m:PivotTo(cf * CFrame.new(def.Center) * turned)
	m.Parent = parent
	local _, scaled = m:GetBoundingBox()
	local backZ = def.Center.Z + scaled.Z / 2 + def.Mount.Thick / 2
	part(
		parent,
		"TrophyBar",
		def.Bar.Size,
		cf * CFrame.new(0, def.Bar.Y, backZ),
		def.Bar.Color,
		Enum.Material.Wood,
		DECOR_NOCOLLIDE
	)
	local top = def.Center.Y + def.Mount.AboveCenter
	local bottom = def.Bar.Y
	part(
		parent,
		"TrophyMount",
		Vector3.new(def.Mount.Width, top - bottom, def.Mount.Thick),
		cf * CFrame.new(0, (top + bottom) / 2, backZ),
		def.Bar.Color,
		Enum.Material.Wood,
		DECOR_NOCOLLIDE
	)
	local l = def.Lantern
	if l then
		local frontZ = def.Center.Z - scaled.Z / 2 - l.Forward
		local y = def.Center.Y + l.Above
		local armTop = y + l.Size.Y / 2 + 0.2
		part(
			parent,
			"TrophyArm",
			Vector3.new(0.12, 0.12, backZ - frontZ),
			cf * CFrame.new(0, armTop, (backZ + frontZ) / 2),
			Pal.Iron,
			Enum.Material.Metal,
			DECOR_NOCOLLIDE
		)
		local glass = part(
			parent,
			"TrophyLantern",
			l.Size,
			cf * CFrame.new(0, y, frontZ),
			l.Color,
			Enum.Material.SmoothPlastic,
			DECOR_NOCOLLIDE
		)
		for _, dy in { 1, -1 } do
			part(
				parent,
				"TrophyLanternFrame",
				Vector3.new(l.Size.X + 0.14, 0.1, l.Size.Z + 0.14),
				cf * CFrame.new(0, y + dy * (l.Size.Y / 2 + 0.05), frontZ),
				Pal.Iron,
				Enum.Material.Metal,
				DECOR_NOCOLLIDE
			)
		end
		TownProps.nightGlow(glass, l.NightColor)
		TownProps.addLight(glass, l.Light.Range, l.Light.Brightness, TownConfig.Lamp.Color, true)
	end
end

---------------------------------------------------------------------------------------------------

function MarketDressing.apply(town: Instance)
	if not Cfg.Enabled then
		return
	end
	lightsLeft = Cfg.Lights.Max
	local out = Instance.new("Folder")
	out.Name = "MarketDressing"
	out.Parent = town
	gateSquare(model(out, "GateSquare"))
	stallPads(model(out, "StallPads"))
	arch(out)
	poles(out)
	local strings = model(out, "LanternStrings")
	for i, def in Cfg.LanternStrings do
		lanternString(strings, def, i)
	end
	local signs = model(out, "StallSigns")
	for i, def in TownConfig.Stalls do
		stallSign(signs, def, i)
	end
	local trophies = model(out, "Trophies")
	for _, def in Cfg.Trophies do
		trophy(trophies, def)
	end
	-- phones: nothing here casts a shadow except the arch's posts and beam
	for _, d in out:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Post" and d.Name ~= "Beam" and d.Name ~= "Pole" then
			d.CastShadow = false
		end
	end
end

return MarketDressing
