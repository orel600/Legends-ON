--!strict
-- The Mage's picked attacks (MG1-MG9 style A, frost, anime neon toon look), played 1:1 from the samples.
-- Every picture is the sample's own drawing code rendered frame by frame (tools/mage-render) into
-- flipbook sheets (MageFXData), from three near-orthographic views, laid on world-locked panels:
--   side / back: upright panels along / across the cast direction, faded by the view angle;
--   ground: flat on the floor (rings, glyphs);
-- each for the caster (at her feet) and the target (the wall, the cold area, the well, the meteor, the
-- missiles' first target, the blink's arrival), so the picture is the sample seen from the game camera.
-- On top of the sheets, the systems the sample drives as screen or body effects run natively:
--   body motion (levitation, glides, spins) on the visual's root weld (the rigged Mage), white
--   afterimages (plain R15 bodies only), the sample's grade + its two invert frames (ColorCorrection),
--   camera punch and shake, one PointLight on big hits, and the picked wind-up / hit sounds.
--
-- Timing follows the clip, never a fixed timer (Orel 4.12): the sample's sync hit lands on the strike
-- (the clip's "Hit" marker / strike phase, else ActionState "Active"), plus SyncDelay for the late areas.
-- An interrupted cast (stun, freeze, death...) ends at once and puts the body back.
-- Driven by the server's CombatEvents; nothing is sent. Client only, cosmetic.
--
-- MG6 hook (MG10 funny runes, MageRunesFX): MageFX.addLook("MG6", look). A look runs at the cast and may
-- take the cast over (true) or swap in its own pictures (LookData). See addLook below.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local AnimationConfig = require(ReplicatedStorage.Shared.Config.AnimationConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Cfg = require(ReplicatedStorage.Shared.Config.MageFXConfig)
local Data = require(ReplicatedStorage.Shared.Config.MageFXData)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local CharacterAnimator = require(script.Parent.Parent.CharacterAnimator)

type Move = Cfg.Move
type DataMove = Data.Move
type DataLayer = Data.Layer

local MageFX = {}

local FPS = 30

-- per-cast state ---------------------------------------------------------------------------------------

type LayerState = {
	data: DataLayer,
	holder: Part,
	images: { ImageLabel }, -- the front face's copies (as rendered), then the back face's (mirrored; not on ground)
	backs: { boolean }, -- per image: on the back face
	sheet: number,
	shown: boolean, -- MageFXDebug: printed its first visible frame
}

-- The joints the body motion moves, with their rest values taken at the cast (strong references).
type Body = {
	weld: JointInstance?, -- the rigged visual's root weld (ModelSwap "VisualRootWeld")
	weldRest: CFrame,
	root: Motor6D?, -- plain R15 only (Cfg.Motion.PlainR15)
	rootRest: CFrame,
	waist: Motor6D?,
	waistRest: CFrame,
}

export type Cast = {
	caster: Model,
	actionId: string,
	move: Move,
	data: DataMove,
	key: string,
	started: number,
	fwd: Vector3,
	right: Vector3,
	tau: number,
	to: number,
	expected: number, -- seconds from the cast to the sync point (estimate until the strike comes)
	syncAt: number?, -- os.clock() of the sync point once the strike is known
	clipDriven: boolean, -- the attack clip reports the strike (marker / strike phase)
	casterStart: Vector3,
	targetPoint: Vector3?,
	targetModel: Model?,
	wall: BasePart?,
	layers: { [string]: LayerState },
	hitIndex: number,
	soundIndex: number, -- the last of the move's hit sounds played (Cfg.Sounds HitAt)
	ghostAt: number,
	ghostParts: { BasePart },
	body: Body,
	hiddenSaved: { [Instance]: number }?,
	track: AnimationTrack?, -- the attack clip playing this cast (from its phases)
	bodyClip: AnimationTrack?, -- set once that clip is ARI's sample clip: it carries the body (Cfg.Clip)
	rootMoved: Vector3, -- how far the clip's root path has moved her so far (local player only)
	rootStarted: boolean,
	bodyOff: boolean, -- interrupted after the strike: no more body motion or hiding
	quiet: boolean, -- a look (addLook) took the cast: no sheets, no sounds
	look: LookData?, -- a look's own pictures in place of the move's (addLook)
	done: boolean,
}

-- A look's own pictures (MG10's phrase): layers in MageFXData's format on their own clock, `Shift` seconds
-- ahead of the move's (layer time = move time + Shift), with their own screen grade. The move's timing,
-- hits, sounds and body stay.
export type LookData = {
	Layers: { [string]: DataLayer },
	Post: { { number } },
	Invert: { number },
	Shift: number,
}

export type Look = (cast: Cast) -> (boolean | LookData)?

type Pending = { actionId: string, track: AnimationTrack, at: number }

local folder: Folder? = nil
local casts: { [Model]: Cast } = {}
local stateHooked: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local pendingPhase: { [Model]: Pending } = setmetatable({}, { __mode = "k" }) :: any
local markerAction: { [AnimationTrack]: string } = setmetatable({}, { __mode = "k" }) :: any
local looks: { [string]: { Look } } = {}
local readyCache: { [string]: boolean } = {}
local grade: ColorCorrectionEffect? = nil
local gradeWanted = false
local shake = { amount = 0, zoom = 0, fovApplied = 0 }
local qualityLevel = { value = 0, at = -1 }

local INTERRUPT: { [string]: boolean } = {}
for _, state in AnimationConfig.InterruptStates do
	INTERRUPT[state] = true
end

-- helpers ------------------------------------------------------------------------------------------

local function fxFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "MageFX"
	f.Parent = workspace
	folder = f
	return f
end

local function playerOf(model: Instance?): Player?
	if typeof(model) == "Instance" and model:IsA("Model") then
		return Players:GetPlayerFromCharacter(model)
	end
	return nil
end

local function isMage(model: Instance?): boolean
	local player = playerOf(model)
	return player ~= nil and player:GetAttribute("Class") == "Mage"
end

-- A move plays only when all of its sheets are uploaded (else the old look stays).
local function ready(key: string): boolean
	local cached = readyCache[key]
	if cached ~= nil then
		return cached
	end
	local move = Data[key]
	local ok = move ~= nil and next(move.Layers) ~= nil
	if move then
		for _, layer in move.Layers do
			for _, id in layer.Images do
				if id == "" then
					ok = false
				end
			end
		end
	end
	readyCache[key] = ok
	return ok
end

function MageFX.moveFor(actionId: unknown): Move?
	if not Cfg.Enabled or type(actionId) ~= "string" then
		return nil
	end
	local move = Cfg.Moves[actionId]
	if move and ready(move.Key) then
		return move
	end
	return nil
end

-- True when MageFX plays this Mage action (the old looks skip it).
function MageFX.owns(attacker: Instance?, actionId: unknown): boolean
	return MageFX.moveFor(actionId) ~= nil and isMage(attacker)
end

-- True when MageFX plays this "Hit" (the legacy impact skips it). Burns and wall ticks too.
function MageFX.ownsHit(payload: { [string]: any }): boolean
	return MageFX.owns(payload.attacker, payload.actionId)
end

-- True when MageFX plays this action's sounds (its picked clips are uploaded): SoundFX skips its own.
-- Separate from the pictures, so a move whose sheets are in but whose audio is not keeps the old sound.
function MageFX.ownsSound(attacker: Instance?, actionId: unknown): boolean
	local move = MageFX.moveFor(actionId)
	local sounds = if move then Cfg.Sounds[move.Key] else nil
	return sounds ~= nil and sounds.Hit > 0 and isMage(attacker)
end

-- True when MageFX draws this AreaMarker (the cold burst: CombatFeedback / MageSpellFX skip it).
function MageFX.drawsArea(payload: { [string]: any }): boolean
	return payload.fx == "ColdBurst" and MageFX.owns(payload.caster, "MageCold")
end

-- MG6 hook. `look(cast)` runs at each cast of the move (key "MG6"); return true to take the cast over
-- (MageFX then draws and plays nothing for it; the body motion still runs), or a LookData to draw its
-- pictures on the world panels in place of the move's (the move's timing, sounds and body stay). The cast's fields are read-
-- only for a look: caster, actionId, fwd, started, targetPoint / targetModel (filled once known).
function MageFX.addLook(key: string, look: Look)
	local list = looks[key]
	if not list then
		list = {}
		looks[key] = list
	end
	table.insert(list, look)
end

-- graphics level, read at most once a second
local function lowQuality(): boolean
	local now = os.clock()
	if now - qualityLevel.at > 1 then
		qualityLevel.at = now
		local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		local level = if phone then Cfg.AutomaticQualityPhone else Cfg.AutomaticQuality
		pcall(function()
			local saved = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
			if type(saved) == "number" and saved > 0 then
				level = saved
			end
		end)
		-- QA (Studio only): workspace attribute QAQualityLevel 1-10 stands in for the graphics level
		-- (1-3 low, 4-6 mid, 7-10 high), so QUINN can film each tier without touching Studio settings
		local qa = workspace:GetAttribute("QAQualityLevel")
		if RunService:IsStudio() and type(qa) == "number" and qa >= 1 then
			level = math.clamp(math.floor(qa), 1, 10)
		end
		qualityLevel.value = level
	end
	return qualityLevel.value <= Cfg.LowQualityMax
end

local function rootOf(model: Instance?): BasePart?
	if typeof(model) == "Instance" and model:IsA("Model") then
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			return root
		end
	end
	return nil
end

-- the floor under a model's root (HipHeight + half the root), or the root dropped 3 studs
local function feetOf(model: Model): Vector3?
	local root = rootOf(model)
	if not root then
		return nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local drop = if humanoid then humanoid.HipHeight + root.Size.Y / 2 else 3
	return root.Position - Vector3.yAxis * drop
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function ground(at: Vector3): Vector3
	local ignore: { Instance } = { fxFolder() }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	-- skip creatures and dummies too (QUINN 8acd0f1: the area landed on a dummy's head, y 5-10)
	for _ = 1, 6 do
		rayParams.FilterDescendantsInstances = ignore
		local hit = workspace:Raycast(at + Vector3.yAxis * 4, Vector3.yAxis * -20, rayParams)
		if not hit then
			return at
		end
		local model = hit.Instance:FindFirstAncestorWhichIsA("Model")
		if not (model and model:FindFirstChildWhichIsA("Humanoid")) then
			return hit.Position
		end
		table.insert(ignore, model)
	end
	return at
end

local function tintFor(model: Model): Color3
	local name: any = model:GetAttribute(Cfg.ColorwayAttribute)
	local player = playerOf(model)
	if name == nil and player then
		name = player:GetAttribute(Cfg.ColorwayAttribute)
	end
	local tint = if type(name) == "string" then Cfg.Tints[string.lower(name)] else nil
	return tint or Cfg.Tints[Cfg.DefaultColorway]
end

local function near(at: Vector3, range: number): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - at).Magnitude <= range
end

local function involvesLocal(cast: Cast): boolean
	local me = Players.LocalPlayer and Players.LocalPlayer.Character
	return me ~= nil and (cast.caster == me or cast.targetModel == me)
end

-- SHEETS -----------------------------------------------------------------------------------------------

-- A world-locked panel per layer (Orel 12-04 QA: camera-facing pictures drawn from behind her landed off
-- screen and pointed the wrong way from the game's camera). The render's three near-orthographic views
-- (tools/mage-render) map to:
--   side:   an upright panel along the cast direction (what travels: bolts, streaks, the wall's length);
--   back:   an upright panel across it (what goes into the distance);
--   ground: a flat panel on the floor (rings, glyphs: Orel 12-04, ground effects lie ON the floor).
-- side / back fade by the view angle, so from any side the picture is the sample seen from there.
local function newLayer(data: DataLayer, tint: Color3, at: Vector3): LayerState
	local holder = Instance.new("Part")
	holder.Name = `MageFX_{data.Part}_{data.View}`
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CastShadow = false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.CFrame = CFrame.new(at) -- on screen from the start, so its warm sheets (below) load now
	holder.Parent = fxFolder()
	local faces = if data.View == "ground" then { Enum.NormalId.Top } else { Enum.NormalId.Front, Enum.NormalId.Back }
	local images: { ImageLabel } = {}
	local backs: { boolean } = {}
	for i, face in faces do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.LightInfluence = 0
		gui.Brightness = Cfg.Panel.Brightness
		gui.AlwaysOnTop = false
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(data.CellW, data.CellH)
		gui.MaxDistance = Cfg.MaxDistance
		gui.ResetOnSpawn = false
		gui.ClipsDescendants = true
		gui.Adornee = holder
		gui.Parent = holder
		-- Panel.Stack copies of the picture: alpha-blended sheets read fainter than the sample's additive
		-- glow over a bright day (QUINN 12-05), so the same frame is layered to build its opacity back up
		for _ = 1, math.max(1, Cfg.Panel.Stack) do
			local image = Instance.new("ImageLabel")
			image.BackgroundTransparency = 1
			image.Size = UDim2.fromScale(1, 1)
			image.ImageColor3 = tint
			image.Image = data.Images[1]
			image.Visible = false
			image.Parent = gui
			table.insert(images, image)
			table.insert(backs, i == 2)
		end
		if i == 1 then
			-- Warm sheets (QUINN 4baf340: pictures never showed): every sheet of the layer stays bound to a
			-- rendered label for the whole cast, showing only its blank top-left pixel, so the engine fetches
			-- and keeps all of them now instead of when each one is due (18 frames later it is replaced).
			for _, id in data.Images do
				local warm = Instance.new("ImageLabel")
				warm.Name = "Warm"
				warm.BackgroundTransparency = 1
				warm.Size = UDim2.fromOffset(1, 1)
				warm.Image = id
				warm.ImageRectOffset = Vector2.zero
				warm.ImageRectSize = Vector2.one
				warm.ImageTransparency = 0.99
				warm.Parent = gui
			end
		end
	end
	return { data = data, holder = holder, images = images, backs = backs, sheet = 1, shown = false }
end

-- Shows sample time `tau` of a layer whose sample anchor (the caster's / target's floor point) is `at`,
-- laid out along the cast (fwd / right, flat).
local function drawLayer(state: LayerState, tau: number, at: Vector3?, fwd: Vector3, right: Vector3)
	local d = state.data
	local frame = math.floor(tau * FPS + 0.0001) - d.FirstFrame
	local camera = workspace.CurrentCamera
	if not at or not camera or frame < 0 or frame >= d.Frames then
		for _, image in state.images do
			image.Visible = false
		end
		return
	end
	local sheet = frame // d.PerSheet + 1
	local cell = frame % d.PerSheet
	if sheet ~= state.sheet then
		state.sheet = sheet
		for _, image in state.images do
			image.Image = d.Images[sheet] or ""
		end
	end
	local col, row = cell % d.Cols, cell // d.Cols
	local spp = d.StudsPerPx * Cfg.StudsScale
	local w, h = d.CellW * spp, d.CellH * spp
	local ax, ay = d.AnchorPx[1], d.AnchorPx[2]
	local up = Vector3.yAxis
	local look = camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else fwd
	local weight = 1
	if d.View == "ground" then
		-- the top render: screen right = right, screen up = fwd
		local centre = at
			+ right * (d.CellW / 2 - ax) * spp
			+ fwd * (ay - d.CellH / 2) * spp
			+ up * Cfg.Panel.GroundLift
		state.holder.Size = Vector3.new(w, 0.05, h)
		-- LookVector = fwd: the Top face's gui top edge is toward the part's front (QA: GroundFlip if not)
		state.holder.CFrame = CFrame.fromMatrix(centre, right, up)
	else
		-- the render camera looked along `dir`; its screen right is dir x up
		local dir = if d.View == "side" then -right else fwd
		local normal = -dir
		weight = math.clamp(flat:Dot(normal) ^ 2, 0, 1) ^ Cfg.Panel.BlendPower
		local sr = dir:Cross(up)
		local centre = at + sr * (d.CellW / 2 - ax) * spp + up * (ay - d.CellH / 2) * spp
		state.holder.Size = Vector3.new(w, h, 0.05)
		state.holder.CFrame = CFrame.fromMatrix(centre, -sr, up)
	end
	for i, image in state.images do
		-- [2] is the back face: mirrored so the picture stays where it is in the world
		local flipX = state.backs[i] or (d.View == "ground" and Cfg.Panel.GroundFlipX)
		local flipY = d.View == "ground" and Cfg.Panel.GroundFlipY
		image.ImageRectSize = Vector2.new(if flipX then -d.CellW else d.CellW, if flipY then -d.CellH else d.CellH)
		image.ImageRectOffset =
			Vector2.new((col + (if flipX then 1 else 0)) * d.CellW, (row + (if flipY then 1 else 0)) * d.CellH)
		image.ImageTransparency = 1 - weight
		image.Visible = weight > 0.02
	end
	if not state.shown and weight > 0.02 and workspace:GetAttribute("MageFXDebug") == true then
		-- QA (coordinator 12-05): proof each hero layer spawns with a picture, where, and how big
		state.shown = true
		local p = state.holder.Position
		print(
			`[MageFX] layer {d.Part}_{d.View} shows: frame {frame} sheet {sheet} {d.Images[sheet] or "NO IMAGE"}`
				.. ` loaded {tostring(state.images[1].IsLoaded)}`
				.. ` size {string.format("%.1fx%.1f", w, h)} at ({string.format("%.1f, %.1f, %.1f", p.X, p.Y, p.Z)})`
				.. ` weight {string.format("%.2f", weight)}`
		)
		-- IsLoaded on the frame a label first renders is always false; ask again once it had time
		local main = state.images[1]
		local warm = state.images[1].Parent and state.images[1].Parent:FindFirstChild("Warm")
		task.delay(0.5, function()
			print(
				`[MageFX] layer {d.Part}_{d.View} +0.5s: label loaded {tostring(main.IsLoaded)}`
					.. ` warm loaded {if warm and warm:IsA("ImageLabel") then tostring(warm.IsLoaded) else "-"}`
					.. ` image {main.Image}`
			)
		end)
	end
end

local function clearLayers(cast: Cast)
	for _, state in cast.layers do
		state.holder:Destroy()
	end
	table.clear(cast.layers)
end

-- SOUND, LIGHT, SCREEN -----------------------------------------------------------------------------------

local function sound(id: number, at: Vector3, gain: number?)
	if id <= 0 then
		return
	end
	local holder = Instance.new("Attachment")
	holder.WorldPosition = at
	holder.Parent = workspace.Terrain
	local s = Instance.new("Sound")
	s.SoundId = `rbxassetid://{id}`
	s.Volume = Cfg.SoundVolume * (gain or 1)
	s.RollOffMaxDistance = Cfg.SoundRange
	-- full volume within combat range, like the samples' flat mix (QUINN 12-05: positional fade at the
	-- target spread the hits 9 dB vs ~2 dB in the samples)
	s.RollOffMinDistance = Cfg.SoundFullRange
	s.Parent = holder
	s:Play()
	Debris:AddItem(holder, 6)
end

local function flashLight(at: Vector3)
	if not Cfg.Light.Enabled or lowQuality() then
		return
	end
	local holder = Instance.new("Attachment")
	holder.WorldPosition = at + Vector3.yAxis * 2
	holder.Parent = workspace.Terrain
	local light = Instance.new("PointLight")
	light.Color = Cfg.Light.Color
	light.Brightness = Cfg.Light.Brightness
	light.Range = Cfg.Light.Range
	light.Parent = holder
	Debris:AddItem(holder, Cfg.Light.Seconds)
end

local function gradeEffect(): ColorCorrectionEffect
	if grade and grade.Parent then
		return grade
	end
	local g = Instance.new("ColorCorrectionEffect")
	g.Name = "MageFXGrade"
	g.Enabled = false
	g.Parent = Lighting
	grade = g
	return g
end

-- the sample's grade at sample time tau (its invert frames included); the render step turns the grade
-- off again in any frame where no cast wants it
local function applyGrade(cast: Cast, tau: number)
	if not Cfg.Post.Enabled or lowQuality() then
		return
	end
	local at = cast.targetPoint or cast.casterStart
	if not involvesLocal(cast) and not near(at, Cfg.Post.Range) then
		return
	end
	local g = gradeEffect()
	local look = cast.look
	local post, invert = cast.data.Post, cast.data.Invert
	if look then
		post, invert, tau = look.Post, look.Invert, tau + look.Shift
	end
	local i = math.clamp(math.floor(tau * FPS) + 1, 1, math.max(#post, 1))
	local row = post[i]
	local inverted = false
	for _, t in (if Cfg.InvertOff[cast.key] then {} else invert) do
		if tau >= t and tau < t + 1 / FPS then
			inverted = true
		end
	end
	if inverted then
		g.Contrast = Cfg.Invert.Contrast
		g.Brightness = Cfg.Invert.Brightness
		g.Saturation = Cfg.Invert.Saturation
	elseif row then
		g.Contrast = (row[1] - 1) * Cfg.Post.Gain
		g.Brightness = row[2] * Cfg.Post.Gain
		g.Saturation = (row[3] - 1) * Cfg.Post.Gain
	end
	g.Enabled = true
	gradeWanted = true
end

local function cameraKick(cast: Cast, big: boolean)
	local at = cast.targetPoint or cast.casterStart
	if not involvesLocal(cast) and not near(at, Cfg.Camera.Range) then
		return
	end
	shake.amount = math.max(shake.amount, if big then Cfg.Camera.KickBig else Cfg.Camera.KickSmall)
	shake.zoom = math.max(shake.zoom, if big then Cfg.Camera.ZoomBig else Cfg.Camera.ZoomSmall)
end

-- BODY: motion, afterimages, hiding ------------------------------------------------------------------------

local function bodyOf(model: Model): Body
	local body: Body = {
		weld = nil,
		weldRest = CFrame.identity,
		root = nil,
		rootRest = CFrame.identity,
		waist = nil,
		waistRest = CFrame.identity,
	}
	local visual = model:FindFirstChild(ModelSwapConfig.VisualName)
	local weld = if visual then visual:FindFirstChild("VisualRootWeld", true) else nil
	if weld and weld:IsA("JointInstance") then
		body.weld = weld
		body.weldRest = weld.C0
	elseif Cfg.Motion.PlainR15 then
		local lower = model:FindFirstChild("LowerTorso")
		local upper = model:FindFirstChild("UpperTorso")
		local root = if lower then lower:FindFirstChild("Root") else nil
		local waist = if upper then upper:FindFirstChild("Waist") else nil
		if root and root:IsA("Motor6D") then
			body.root = root
			body.rootRest = root.C0
		end
		if waist and waist:IsA("Motor6D") then
			body.waist = waist
			body.waistRest = waist.C0
		end
	end
	return body
end

local function resetBody(cast: Cast)
	local b = cast.body
	if b.weld and b.weld.Parent then
		b.weld.C0 = b.weldRest
	end
	if b.root and b.root.Parent then
		b.root.C0 = b.rootRest
	end
	if b.waist and b.waist.Parent then
		b.waist.C0 = b.waistRest
	end
end

-- Hides the caster (the blink): remembers each part's own value and gives back only what it changed.
local function setHidden(cast: Cast, hidden: boolean)
	if hidden and cast.hiddenSaved then
		for d in cast.hiddenSaved do
			if (d :: any).Parent then
				(d :: any).LocalTransparencyModifier = 1 -- the camera's own fade rewrites it each frame
			end
		end
	elseif hidden and not cast.hiddenSaved then
		local saved: { [Instance]: number } = {}
		for _, d in cast.caster:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				saved[d] = d.LocalTransparencyModifier
				d.LocalTransparencyModifier = 1
			end
		end
		cast.hiddenSaved = saved
	elseif not hidden and cast.hiddenSaved then
		for d, value in cast.hiddenSaved do
			if (d:IsA("BasePart") or d:IsA("Decal")) and d.LocalTransparencyModifier == 1 then
				d.LocalTransparencyModifier = value
			end
		end
		cast.hiddenSaved = nil
	end
end

local function motionRow(cast: Cast, tau: number): { number }?
	local rows = cast.data.Motion
	if #rows == 0 then
		return nil
	end
	return rows[math.clamp(math.floor(tau * FPS) + 1, 1, #rows)]
end

-- ARI's sample clip (art/char/sample_moves) for this move, when it is the clip playing the cast: it
-- carries the turns, lift and crouch itself, so only its root path and hide frames are left to us.
local function sampleClip(cast: Cast): AnimationTrack?
	if cast.bodyClip then
		return cast.bodyClip
	end
	local track = cast.track
	if not track or #cast.data.Root == 0 then
		return nil
	end
	-- ARI's clip for this move: CharacterAnimator names each Animation after its clip (AnimationConfig
	-- AssetIds key, also for Studio's local KeyframeSequences, whose ids are temporary)
	local clipName = `{Cfg.Clip.Prefix}{cast.key}`
	local anim = track.Animation
	local id = AnimationConfig.AssetIds[clipName]
	local byName = anim ~= nil and anim.Name == clipName
	local byId = anim ~= nil and id ~= nil and string.match(anim.AnimationId, "%d+$") == tostring(id)
	if not (byName or byId) then
		return nil
	end
	cast.bodyClip = track
	resetBody(cast) -- no sample motion on top of the clip
	return track
end

-- The clip's horizontal root path (root/<clip>.json), at the clip's own time: the local player's
-- HumanoidRootPart moves along it (her position replicates to the others). Hide frames hide her.
local function applyClipRoot(cast: Cast, track: AnimationTrack, root: BasePart)
	if not track.IsPlaying then
		setHidden(cast, false)
		return
	end
	local rows = cast.data.Root
	local r = rows[math.clamp(math.floor(track.TimePosition * FPS) + 1, 1, #rows)]
	setHidden(cast, r[3] == 1)
	local me = Players.LocalPlayer
	if not Cfg.Clip.MoveRoot or cast.move.CasterFixed or not me or me.Character ~= cast.caster then
		return -- the blink's own move is the server's
	end
	-- rows: right, back (studs, in the start facing)
	local humanoid = cast.caster:FindFirstChildOfClass("Humanoid")
	if root.Anchored or (humanoid and humanoid.Sit) then
		return
	end
	local want = (cast.right * r[1] - cast.fwd * r[2]) * Cfg.Clip.RootScale
	if not cast.rootStarted then
		-- the cast joins the clip where it is (a combo's 2nd step, a release after its charge): from here
		cast.rootStarted = true
		cast.rootMoved = want
		return
	end
	local delta = want - cast.rootMoved
	if delta.Magnitude > 0.001 then
		cast.rootMoved = want
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { cast.caster, fxFolder() }
		if not workspace:Raycast(root.Position, delta.Unit * (delta.Magnitude + 1), params) then
			root.CFrame += delta
		end
	end
end

local function applyMotion(cast: Cast, tau: number)
	local row = motionRow(cast, tau)
	local first = cast.data.Motion[1]
	local root = rootOf(cast.caster)
	if not row or not first or not root or cast.bodyOff then
		return
	end
	local clip = sampleClip(cast)
	if clip then
		applyClipRoot(cast, clip, root)
		return
	end
	setHidden(cast, row[11] == 1)
	if not Cfg.Motion.Enabled then
		return
	end
	local m = Cfg.Motion
	local s = m.MotionScale * Cfg.StudsScale
	-- rows: fwd, up, right, yaw, pitch, roll, lean, twist, crouch, ghost, hidden (sample units, radians)
	local drop = (row[9] - first[9]) * m.SampleHeight * m.CrouchDrop
	local world = cast.fwd * row[1] * s + Vector3.yAxis * (row[2] - drop) * s + cast.right * row[3] * s
	local offset = root.CFrame:VectorToObjectSpace(world)
	-- the sample hero faces local +Z, the Roblox rig -Z: pitch and roll flip sign
	local turn = CFrame.fromEulerAnglesYXZ(-row[5] * m.MotionScale, row[4], -row[6] * m.MotionScale)
	local b = cast.body
	if b.weld then
		-- C0 is in the root's space: turn the visual about its own root, then lift / glide it
		local pivot = b.weldRest.Position
		b.weld.C0 = CFrame.new(offset) * CFrame.new(pivot) * turn * CFrame.new(-pivot) * b.weldRest
	elseif b.root then
		b.root.C0 = CFrame.new(offset) * turn * b.rootRest
		if b.waist then
			local lean = math.atan(1.2 * math.sin(row[7] - first[7])) * m.LeanGain
			b.waist.C0 = b.waistRest * CFrame.fromEulerAnglesYXZ(-lean, row[8] - first[8], 0)
		end
	end
end

-- The parts a ghost copies: a plain R15 body only (a rigged visual is one skinned mesh whose pose a
-- copy would not keep, so it gets no ghosts).
local function ghostPartsOf(model: Model, body: Body): { BasePart }
	local list: { BasePart } = {}
	if body.weld or not Cfg.Ghosts.Enabled then
		return list
	end
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part.Transparency < 0.95 then
			table.insert(list, part)
		end
	end
	return list
end

-- a white ghost of the real body, fading (motion.js afterimage)
local function ghost(cast: Cast, alpha: number)
	local g = Cfg.Ghosts
	for _, part in cast.ghostParts do
		if part.Parent then
			local p = part:Clone()
			p:ClearAllChildren()
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Massless = true
			p.Material = Enum.Material.Neon
			p.Color = g.Color
			p.Transparency = 1 - math.clamp(alpha * g.Gain, 0, 1)
			p.CFrame = part.CFrame
			p.Parent = fxFolder()
			TweenService:Create(p, TweenInfo.new(g.Fade, Enum.EasingStyle.Linear), { Transparency = 1 }):Play()
			Debris:AddItem(p, g.Fade + 0.05)
		end
	end
end

-- CAST LIFECYCLE ---------------------------------------------------------------------------------------------

local function targetAnchor(cast: Cast): Vector3?
	local kind = cast.move.Target
	if kind == "Hit" and cast.targetModel then
		local feet = feetOf(cast.targetModel)
		if feet then
			cast.targetPoint = feet
		end
	elseif kind == "Wall" and cast.wall then
		local w = cast.wall
		cast.targetPoint = w.Position - Vector3.yAxis * w.Size.Y / 2
	elseif kind == "Arrival" then
		local layer = cast.data.Layers.target
		-- the arrival is where she stands once the blink is done (the server moves her)
		if layer and cast.tau * FPS >= layer.FirstFrame and cast.tau < cast.move.Sync + 0.1 then
			cast.targetPoint = feetOf(cast.caster) or cast.targetPoint
		end
	end
	if not cast.targetPoint then
		-- "Aim" (and any area not reported yet): straight ahead, as far as the sample's target
		cast.targetPoint =
			ground(cast.casterStart + cast.fwd * Cfg.FallbackTargetStuds * Cfg.StudsScale + Vector3.yAxis * 2)
	end
	return cast.targetPoint
end

-- Studio diagnosis: workspace attribute "MageFXDebug" = true prints why each cast ends.
local function finish(cast: Cast, why: string?)
	if cast.done then
		return
	end
	if workspace:GetAttribute("MageFXDebug") == true then
		print(`[MageFX] {cast.actionId} ends at tau {string.format("%.2f", cast.tau)}: {why or "?"}`)
		for _, state in cast.layers do
			if not state.shown then
				print(
					`[MageFX]   layer {state.data.Part}_{state.data.View} never showed (frames from {state.data.FirstFrame}, camera angle hides it?)`
				)
			end
		end
	end
	cast.done = true
	clearLayers(cast)
	local wall = cast.wall
	if wall and wall.Parent then
		wall.LocalTransparencyModifier = 0 -- its picture is gone: the plain slab shows again
	end
	resetBody(cast)
	setHidden(cast, false)
	if casts[cast.caster] == cast then
		casts[cast.caster] = nil
	end
end

-- the strike: the sync point is SyncDelay later
local function strike(cast: Cast)
	if cast.syncAt then
		return
	end
	cast.syncAt = os.clock() + (cast.move.SyncDelay or 0)
end

local function step(cast: Cast, dt: number)
	local now = os.clock()
	local move = cast.move
	local tau = cast.tau
	if tau < move.Sync then
		local syncAt = cast.syncAt
		if syncAt then
			local left = syncAt - now
			if left <= 0 then
				tau = move.Sync
			else
				tau += (move.Sync - tau) * math.min(1, dt / left)
			end
		elseif now - cast.started > cast.expected + Cfg.StrikeTimeoutSeconds then
			finish(cast, "no strike") -- the strike never came (a cast we joined late, a lost event): end, never stick
			return
		else
			-- before the strike: toward the sync hit at the expected pace, never past it
			local rate = (move.Sync - (move.From or 0)) / math.max(cast.expected, 0.05)
			tau = math.min(tau + dt * rate, move.Sync - 1 / FPS)
		end
	else
		tau += dt * (move.AfterRate or Cfg.AfterStrikeRate)
		local hold = move.Hold
		if hold and tau >= hold[2] and cast.wall and cast.wall.Parent then
			tau -= hold[2] - hold[1] -- the wall still stands: loop its standing frames
		end
	end
	local before = cast.tau
	cast.tau = tau
	-- a whole-move clip outlives the sample's end (20% slower): the cast lasts while it plays. A combo
	-- step (To) never does: the clip carries on into the next step's cast.
	local clipPlaying = move.To == nil and cast.bodyClip ~= nil and (cast.bodyClip :: AnimationTrack).IsPlaying
	if tau >= cast.to and not clipPlaying then
		finish(cast, "end")
		return
	end

	-- the hits of the sample: camera punch, light; the picked hit sound
	for i, hit in cast.data.Hits do
		if i > cast.hitIndex and before < hit[1] and tau >= hit[1] then
			cast.hitIndex = i
			if not cast.quiet then
				cameraKick(cast, hit[2] == 1)
				if hit[2] == 1 then
					flashLight(cast.targetPoint or cast.casterStart)
				end
			end
		end
	end
	local sounds = Cfg.Sounds[cast.key]
	if sounds then
		for i, at in sounds.HitAt do
			if i > cast.soundIndex and before < at and tau >= at then
				cast.soundIndex = i
				if not cast.quiet then
					sound(sounds.Hit, feetOf(cast.caster) or cast.casterStart, Cfg.SoundGains[cast.move.Key])
				end
			end
		end
	end

	applyMotion(cast, tau)
	local row = motionRow(cast, tau)
	if #cast.ghostParts > 0 and row and row[10] > 0.001 and now >= cast.ghostAt and not lowQuality() then
		cast.ghostAt = now + Cfg.Ghosts.Spacing
		ghost(cast, row[10])
	end
	if cast.quiet then
		return
	end
	local casterAt = if move.CasterFixed then cast.casterStart else (feetOf(cast.caster) or cast.casterStart)
	local layerTau = tau + (if cast.look then cast.look.Shift else 0)
	-- the caster's floor by a ray (feetOf is the hip height maths: a little low and the Top face sinks)
	local casterFloor: Vector3? = nil
	for _, state in cast.layers do
		if state.data.Part == "caster" and state.data.View == "ground" then
			casterFloor = casterFloor or ground(casterAt)
		end
		drawLayer(
			state,
			layerTau,
			if state.data.Part ~= "caster"
				then targetAnchor(cast)
				elseif state.data.View == "ground" then casterFloor
				else casterAt,
			cast.fwd,
			cast.right
		)
	end
	applyGrade(cast, tau)
end

local function begin(caster: Model, actionId: string, move: Move, aim: Vector3?, target: Model?): Cast?
	local old = casts[caster]
	if old then
		finish(old, "next cast")
	end
	local data = Data[move.Key]
	local root = rootOf(caster)
	if not data or not root then
		return nil
	end
	local flat = if aim then Vector3.new(aim.X, 0, aim.Z) else Vector3.zero
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	local fwd = flat.Unit
	local action = Actions.get(actionId)
	local from = move.From or 0
	local body = bodyOf(caster)
	local cast: Cast = {
		caster = caster,
		actionId = actionId,
		move = move,
		data = data,
		key = move.Key,
		started = os.clock(),
		fwd = fwd,
		right = fwd:Cross(Vector3.yAxis),
		tau = from,
		to = math.min(move.To or (data.L + 0.6), data.L + 0.6),
		expected = (if action then action.Windup else 0.25) + (move.SyncDelay or 0),
		syncAt = nil,
		clipDriven = false,
		casterStart = feetOf(caster) or root.Position,
		targetPoint = nil,
		targetModel = target,
		wall = nil,
		layers = {},
		hitIndex = 0,
		soundIndex = 0,
		ghostAt = 0,
		ghostParts = ghostPartsOf(caster, body),
		body = body,
		hiddenSaved = nil,
		track = nil,
		bodyClip = nil,
		rootMoved = Vector3.zero,
		rootStarted = false,
		bodyOff = false,
		quiet = false,
		look = nil,
		done = false,
	}
	-- skip hits and sounds that lie before this segment (the combo's second step)
	for i, hit in data.Hits do
		if hit[1] < from then
			cast.hitIndex = i
		end
	end
	local sounds = Cfg.Sounds[move.Key]
	if sounds then
		for i, at in sounds.HitAt do
			if at < from then
				cast.soundIndex = i
			end
		end
	end
	for _, look in looks[move.Key] or {} do
		local ok, took = pcall(look, cast)
		if ok and took == true then
			cast.quiet = true
			break
		elseif ok and type(took) == "table" then
			cast.look = took
			break
		end
	end
	if not cast.quiet then
		local tint = tintFor(caster)
		for name, layer in (if cast.look then cast.look.Layers else data.Layers) do
			cast.layers[name] = newLayer(layer, tint, cast.casterStart)
		end
		if sounds then
			sound(sounds.Windup, cast.casterStart, Cfg.SoundGains[cast.move.Key]) -- every cast (each combo step) winds up on its own
		end
	end
	casts[caster] = cast
	return cast
end

-- EVENTS -----------------------------------------------------------------------------------------------------

local function onStateChanged(character: Model)
	local cast = casts[character]
	if not cast then
		return
	end
	local state = character:GetAttribute(CombatConfig.ActionStateAttribute)
	if type(state) == "string" and INTERRUPT[state] then
		if not cast.syncAt then
			finish(cast, `interrupted ({state})`) -- stunned, frozen, grabbed, dead... before the strike: no spell
		else
			-- after the strike the spell plays on, but the body is the game's again
			cast.bodyOff = true
			resetBody(cast)
			setHidden(cast, false)
		end
	elseif not cast.clipDriven and (state == "Active" or state == "Recovery" or state == "Idle") then
		strike(cast) -- no clip reports it: the server's Active (or past it) is the strike
	end
end

local function hookMarker(character: Model, track: AnimationTrack, actionId: string)
	if markerAction[track] == nil then
		track:GetMarkerReachedSignal("Hit"):Connect(function()
			local current = casts[character]
			if current and current.clipDriven and current.actionId == markerAction[track] then
				strike(current)
			end
		end)
	end
	markerAction[track] = actionId
	local cast = casts[character]
	if cast and cast.actionId == actionId and not cast.done then
		cast.track = track
	end
end

local function onAttackStarted(payload: { [string]: any })
	local attacker, actionId = payload.attacker, payload.actionId
	if not MageFX.owns(attacker, actionId) then
		return
	end
	local character = attacker :: Model
	local move = MageFX.moveFor(actionId) :: Move
	local aim = if typeof(payload.aim) == "Vector3" then payload.aim else nil
	local target = if typeof(payload.target) == "Instance" and payload.target:IsA("Model") then payload.target else nil
	local cast = begin(character, actionId, move, aim, target)
	if not cast then
		return
	end
	-- the clip's windup phase usually reaches us before this event (CharacterAnimator listens first)
	local pending = pendingPhase[character]
	pendingPhase[character] = nil
	if pending and pending.actionId == actionId and os.clock() - pending.at < 0.5 then
		cast.clipDriven = true
		hookMarker(character, pending.track, actionId)
	end
	if not stateHooked[character] then
		stateHooked[character] = true
		character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
			onStateChanged(character)
		end)
		character.Destroying:Connect(function()
			stateHooked[character] = nil
			pendingPhase[character] = nil
			local c = casts[character]
			if c then
				finish(c)
			end
		end)
	end
	onStateChanged(character)
end

-- The attack clip reports its phases: the "Hit" marker, else the strike phase start, is the strike.
-- Phase 0 (the clip stopped early) before the strike ends the cast.
local function onPhase(character: Model, actionId: string, phase: number, track: AnimationTrack?)
	local cast = casts[character]
	if phase == 0 then
		-- (QUINN 12-05: every cast died in 1-2 frames.) Phase 0 carries no action id, and the animator
		-- also sends it when a NEW attack (or the charge -> release swap) stops the old clip, right as
		-- this cast begins. So it only ends the cast when, a moment later, the action is really over
		-- before its strike (Idle / interrupted, never Windup / Charging / Active).
		if cast and not cast.syncAt then
			task.delay(0.15, function()
				local state = character:GetAttribute(CombatConfig.ActionStateAttribute)
				local live = state == "Windup" or state == "Charging" or state == "Active"
				if casts[character] == cast and not cast.syncAt and not cast.done and not live then
					finish(cast, `clip stopped ({tostring(state)})`)
				end
			end)
		end
		return
	end
	if not track then
		return
	end
	if not cast or cast.actionId ~= actionId or cast.done then
		if phase == 1 and MageFX.owns(character, actionId) then
			pendingPhase[character] = { actionId = actionId, track = track, at = os.clock() }
		end
		return
	end
	cast.clipDriven = true
	hookMarker(character, track, actionId)
	if phase ~= 1 and not sampleClip(cast) then
		strike(cast) -- no marker before the strike phase: its start is the strike
	end
end

local function onHit(payload: { [string]: any })
	local attacker = payload.attacker
	if typeof(attacker) ~= "Instance" or not attacker:IsA("Model") then
		return
	end
	local cast = casts[attacker]
	if not cast or cast.actionId ~= payload.actionId or cast.move.Target ~= "Hit" or cast.targetModel then
		return
	end
	if typeof(payload.target) == "Instance" and payload.target:IsA("Model") then
		cast.targetModel = payload.target
	end
end

local function onSkillFx(payload: { [string]: any })
	if payload.kind ~= "ClassArea" or type(payload.id) ~= "string" or typeof(payload.at) ~= "Vector3" then
		return
	end
	local attacker = payload.attacker
	local cast = if typeof(attacker) == "Instance" and attacker:IsA("Model") then casts[attacker] else nil
	if cast and cast.actionId == payload.id and cast.move.Target == "Area" then
		cast.targetPoint = ground(payload.at)
	end
end

local function onAreaMarker(payload: { [string]: any })
	if not MageFX.drawsArea(payload) or typeof(payload.position) ~= "Vector3" then
		return
	end
	local caster = payload.caster
	local cast = if typeof(caster) == "Instance" and caster:IsA("Model") then casts[caster] else nil
	if cast and cast.move.Target == "Cold" then
		cast.targetPoint = ground(payload.position)
	end
end

-- The server's wall (MageService: "MageWall_<owner>"): while this client draws it (a live MageWall cast),
-- the plain neon slab is hidden here, its position anchors the target layer, and the wall's standing
-- frames loop while it stands. A wall with no cast here keeps its slab.
local function onWall(part: Instance)
	if not part:IsA("BasePart") or string.sub(part.Name, 1, 9) ~= "MageWall_" then
		return
	end
	local player = Players:FindFirstChild(string.sub(part.Name, 10))
	local character = if player and player:IsA("Player") then player.Character else nil
	local cast = if character then casts[character] else nil
	if cast and cast.actionId == "MageWall" and not cast.quiet then
		cast.wall = part
		part.LocalTransparencyModifier = 1
	end
end

-- start --------------------------------------------------------------------------------------------------------

local function cameraStep(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local scripted = camera.CameraType == Enum.CameraType.Scriptable
	if shake.amount > 0.001 and not scripted then
		local t = os.clock()
		local s = shake.amount
		camera.CFrame *= CFrame.new(math.sin(t * 91) * s * 0.3, math.sin(t * 73 + 1) * s * 0.2, 0)
	end
	shake.amount = if shake.amount > 0.001 then shake.amount * math.exp(-Cfg.Camera.Decay * dt) else 0
	-- the punch zoom: undo last frame's offset, apply this frame's (relative, like KillJuice: plays well
	-- with every other script that sets the field of view)
	shake.zoom = if shake.zoom > 0.001 then shake.zoom * math.exp(-Cfg.Camera.Decay * dt) else 0
	local offset = if scripted then 0 else camera.FieldOfView * shake.zoom
	if offset ~= shake.fovApplied then
		camera.FieldOfView = camera.FieldOfView + shake.fovApplied - offset
		shake.fovApplied = offset
	end
end

-- SHEET PRELOAD (QUINN 8acd0f1: every layer was "loaded false" on its first frame, the casts are shorter
-- than a cold fetch). When the local player is a Mage, her moves' sheets are fetched in small batches in
-- the background, the basic attack first, so they are on disk / in memory before the first casts.
local preloaded: { [string]: boolean } = {}
local preloading = false
local function preloadSheets()
	if preloading then
		return
	end
	preloading = true
	task.spawn(function()
		local order = table.clone(Cfg.PreloadOrder)
		for key in Data do
			if not table.find(order, key) then
				table.insert(order, key)
			end
		end
		for _, key in order do
			if Data[key] and ready(key) and not preloaded[key] then
				preloaded[key] = true
				local batch: { string } = {}
				local function flush()
					if #batch > 0 then
						pcall(function()
							ContentProvider:PreloadAsync(batch)
						end)
						batch = {}
						task.wait()
					end
				end
				for _, layer in Data[key].Layers do
					for _, id in layer.Images do
						table.insert(batch, id)
						if #batch >= Cfg.PreloadBatch then
							flush()
						end
					end
				end
				flush()
				if workspace:GetAttribute("MageFXDebug") == true then
					print(`[MageFX] preloaded {key}`)
				end
			end
		end
		preloading = false
	end)
end

local function watchClass()
	local me = Players.LocalPlayer
	if not me then
		return
	end
	local function check()
		if me:GetAttribute("Class") == "Mage" then
			preloadSheets()
		end
	end
	me:GetAttributeChangedSignal("Class"):Connect(check)
	check()
end

-- Studio QA (coordinator 12-05: hero layers never seen in casts): workspace attribute "MageFXShowcase" =
-- "MG1".."MG9" plays that move's pictures on the local hero in a loop, with no attack, no server and no
-- clip: the strike is immediate. If the pictures show here but not in a real cast, the fault is the cast's
-- timing; if they do not show here either, it is the panels / images. MageFXDebug prints as usual.
local function showcaseStep()
	if not RunService:IsStudio() then
		return
	end
	local key = workspace:GetAttribute("MageFXShowcase")
	local me = Players.LocalPlayer and Players.LocalPlayer.Character
	if type(key) ~= "string" or not me or casts[me] then
		return
	end
	-- the move's first segment (MG1: the combo's first step), played to the sample's end
	local pickId: string? = nil
	local pick: Move? = nil
	for actionId, move in Cfg.Moves do
		if move.Key == key and (pick == nil or (move.From or 0) < ((pick :: Move).From or 0)) then
			pickId, pick = actionId, move
		end
	end
	if not pickId or not pick or not Data[key] then
		return
	end
	local root = rootOf(me)
	local cast = begin(me, pickId, pick, if root then root.CFrame.LookVector else nil, nil)
	if cast then
		cast.to = Data[key].L + 0.6
		cast.syncAt = os.clock() + 0.3
		if workspace:GetAttribute("MageFXDebug") == true then
			local n = 0
			for _ in cast.layers do
				n += 1
			end
			print(`[MageFX] showcase {key} ({pickId}): {n} layers, quiet {cast.quiet}`)
		end
	end
end

function MageFX.start()
	if not Cfg.Enabled then
		return
	end
	watchClass() -- a Mage fetches her sheets in the background (preloadSheets)
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		shake.fovApplied = 0 -- a new camera never had our offset
	end)
	RunService:BindToRenderStep("MageFX", Enum.RenderPriority.Camera.Value + 2, function(dt: number)
		gradeWanted = false
		for _, cast in casts do
			if not cast.caster.Parent then
				finish(cast)
			else
				step(cast, dt)
			end
		end
		if not gradeWanted and grade and grade.Enabled then
			grade.Enabled = false
		end
		cameraStep(dt)
		showcaseStep()
	end)
	CharacterAnimator.onPhase(onPhase)
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "AttackStarted" then
			onAttackStarted(payload)
		elseif kind == "Hit" then
			onHit(payload)
		elseif kind == "SkillFx" then
			onSkillFx(payload)
		elseif kind == "AreaMarker" then
			onAreaMarker(payload)
		end
	end)
	task.spawn(function()
		local walls = workspace:WaitForChild("MageWalls", 60)
		if walls then
			walls.ChildAdded:Connect(onWall)
		end
	end)
end

return MageFX
