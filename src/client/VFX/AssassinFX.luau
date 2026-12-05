--!strict
-- The Assassin's attacks AS1-AS7, style C, crimson, in the picked "Neon Toon" look (Orel and Nir 4.12),
-- played 1:1 from the sample: the sample's own drawing code recorded effect-only into flipbook sheets
-- (tools/assassin-fx, data in AssassinFXSheets), with the sample's own windup and hit cues timed to the
-- game's hit (so slower, longer clips keep them in step).
-- Five systems:
--   (2) Flipbook   the recorded effect on a camera-facing billboard (two recordings: the sample's side
--                  camera and behind the hero; the one closer to the player's camera plays, mirrored to
--                  the hero's facing)
--   (3) Trails     the sample's blade trails (white core -> crimson, black twin) on the real daggers
--   (1) Particles  the sample's wind-up glints on the blade tips
--   (4) Meshes     the sample's 3D toon volumes (crowns, cups, jagged rings, spikes) are recorded inside
--                  the flipbook from their own geometry; each clip fades out with TweenService
--   (5) Post       the sample's per-frame grading (ColorCorrection: saturation, contrast, tint, the two
--                  inverted frames of a big hit), punch zoom, kick and shake on the local camera, + a light
-- Driven by the server's CombatEvents (nothing is sent):
--   AttackStarted (owned action)     -> the move's clip, synced so the sample's hit lands on Active
--   ActionState "Charging" (Backstab) -> AS2's clip starts with the charge
--   Hit                              -> hit-stop; a Shadow Step hold turns into the ambush strike
-- Client only and cosmetic. A move whose sheets are not uploaded yet is not owned (the old look plays).

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cfg = require(ReplicatedStorage.Shared.Config.AssassinFXConfig)
local AssassinKitConfig = require(ReplicatedStorage.Shared.Config.AssassinKitConfig)
local CameraNudge = require(script.Parent.Parent.CameraNudge)
local Sheets = require(ReplicatedStorage.Shared.Config.AssassinFXSheets)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ClassSkillConfig = require(ReplicatedStorage.Shared.Config.ClassSkillConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local Net = require(ReplicatedStorage.Shared.Net)

type Wrap = Cfg.Wrap

type Clip = {
	move: string,
	spec: any,
	view: any,
	mirrored: boolean,
	character: Model,
	holder: Part,
	image: ImageLabel,
	light: PointLight?,
	sound: Sound?,
	hitAt: number?, -- the sample time of the next hit: snapped to when the action goes Active
	t: number,
	rate: number,
	syncAt: number?, -- the rate goes back to 1 here
	limit: number?, -- the clock stops here: held (hold = true) or faded out
	hold: boolean,
	holdUntil: number, -- os.clock() when a hold gives up
	post: boolean, -- the local player sees its grading and camera
	shown: number,
	frame: number, -- the last sample frame the clock reached (the invert frames are never skipped)
	forward: Vector3, -- the hero's facing when the clip started (the drawing's +X)
	pinned: boolean, -- a "target" move moved onto the target its first hit landed on
	predicted: boolean, -- started on the local key press, before the server's AttackStarted
	pending: boolean, -- predicted and not confirmed yet (another action's Active never snaps it)
	alive: boolean,
}

-- A local move started on the key press (Cfg.Predict): its clip, sounds and pending sound cues, kept
-- until the server's own start confirms it, or cancelled when none comes in time (rejected / retimed).
type Prediction = {
	at: number, -- os.clock() of the press
	lead: number, -- the windup the prediction aimed its hit at
	cancelled: boolean, -- set on cancel: delayed cues of this prediction never play
	confirmed: boolean,
	sounds: { Sound },
	hitPlayed: boolean, -- its Hit cue already sounded
	origin: Vector3?, -- the hero's root at the press (AS4's ledge stretch is measured from it)
}

local AssassinFX = {}

local folder: Folder? = nil
local clips: { Clip } = {}
local active: { [Model]: { [string]: Clip } } = setmetatable({}, { __mode = "k" }) :: any
local ambushUntil: { [Model]: number } = {} -- a Shadow Step's ambush window (os.clock)
local predictions: { [string]: Prediction } = {} -- the local hero's predicted moves, by move key
local cueGroup: Prediction? = nil -- while a prediction runs, cue() files its sounds here
local hooked: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local grade: ColorCorrectionEffect? = nil
local cam = { zoom = 0, kick = 0, shake = 0, fovApplied = 0, camera = nil :: Camera? }
local preloaded = false
local tier = { halfRate = false, lights = true, glints = true }
local trailToken: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local colors: { [string]: Color3 } = {}

-- helpers ------------------------------------------------------------------------------------------

local function fxFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "AssassinFX"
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

local function isAssassin(model: Instance?): boolean
	local player = playerOf(model)
	return player ~= nil and player:GetAttribute("Class") == "Assassin"
end

-- every sheet of both recordings has an uploaded id
local function complete(move: string): boolean
	local spec = (Sheets :: any)[move]
	if not spec then
		return false
	end
	for _, view in spec.Views do
		if #view.Sheets == 0 then
			return false
		end
		for _, id in view.Sheets do
			if id == "" then
				return false
			end
		end
	end
	-- the sound cues too: owning a move silences the legacy sounds, so a move without its cues stays legacy
	return (spec.WindupSound or 0) > 0 and (spec.HitSound or 0) > 0
end

function AssassinFX.owns(attacker: Instance?, actionId: unknown): boolean
	if not Cfg.Enabled or type(actionId) ~= "string" then
		return false
	end
	local move = Cfg.Moves[actionId]
	return move ~= nil and complete(move) and isAssassin(attacker)
end

-- True when AssassinFX plays this "Hit" (the legacy impact and hit sound skip it).
-- Seconds until a move's clip on this character reaches sample time `at` (0 when none plays or past it).
function AssassinFX.untilSample(character: Instance?, move: string, at: number): number
	local byMove = if typeof(character) == "Instance" and character:IsA("Model") then active[character] else nil
	local c = byMove and byMove[move]
	if not c or not c.alive or c.t >= at then
		return 0
	end
	return (at - c.t) / math.max(c.rate, 1e-3)
end

function AssassinFX.ownsHit(payload: { [string]: any }): boolean
	return payload.lingering ~= true and AssassinFX.owns(payload.attacker, payload.actionId)
end

-- True when the Shadow Step ambush (and its waiting look) is drawn here, not by ClassSkillFX.
function AssassinFX.ownsAmbush(model: Instance?): boolean
	return Cfg.Enabled and complete("AS5") and (model == nil or isAssassin(model))
end

-- the live colours from the armour colourway (character, then player, then the default)
function AssassinFX.wrapFor(model: Instance?): Wrap
	local name: any = nil
	if typeof(model) == "Instance" then
		name = model:GetAttribute(Cfg.ColorwayAttribute)
		local player = playerOf(model)
		if name == nil and player then
			name = player:GetAttribute(Cfg.ColorwayAttribute)
		end
	end
	local wrap = if type(name) == "string" then Cfg.Wraps[string.lower(name)] else nil
	return wrap or Cfg.Wraps[Cfg.DefaultColorway]
end

local function readQuality(): (boolean, boolean, boolean)
	local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local level = if phone then Cfg.AutomaticQualityPhone else Cfg.AutomaticQuality
	pcall(function()
		local saved = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		if type(saved) == "number" and saved > 0 then
			level = saved
		end
	end)
	for _, tier in Cfg.Quality do
		if level <= tier.Max then
			return tier.HalfRate, tier.Lights, tier.Glints
		end
	end
	return false, true, true
end

local function refreshQuality()
	tier.halfRate, tier.lights, tier.glints = readQuality()
end

local function quality(): (boolean, boolean, boolean)
	return tier.halfRate, tier.lights, tier.glints
end

local function hex(h: string): Color3
	local c = colors[h]
	if not c then
		c = Color3.fromHex(h)
		colors[h] = c
	end
	return c
end

local function rootOf(model: Instance?): BasePart?
	if typeof(model) == "Instance" and model:IsA("Model") then
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			return root
		end
		local primary = model.PrimaryPart
		if primary then
			return primary
		end
	end
	return nil
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

-- the floor under a point (or the point dropped 3 studs)
local function ground(at: Vector3): Vector3
	local ignore: { Instance } = { fxFolder() }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	rayParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(at + Vector3.yAxis * 2, Vector3.yAxis * -14, rayParams)
	return if hit then hit.Position else at - Vector3.yAxis * 3
end

local function tween(instance: Instance, seconds: number, goal: { [string]: any })
	local t =
		TweenService:Create(instance, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

local function involvesLocal(...: Instance?): boolean
	local me = Players.LocalPlayer.Character
	for _, m in { ... } do
		if m ~= nil and m == me then
			return true
		end
	end
	return false
end

local function near(at: Vector3, range: number): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.Focus.Position - at).Magnitude <= range
end

local function windupSeconds(actionId: string): number
	local kit: any = Kits.get("Assassin")
	local action = if kit and kit.Actions then kit.Actions[actionId] else nil
	if action and type(action.Windup) == "number" then
		return action.Windup
	end
	for _, skill in ClassSkillConfig.Skills do
		if skill.Id == actionId and type(skill.Action.Windup) == "number" then
			return skill.Action.Windup
		end
	end
	return 0.15
end

-- a model in front of the hero that can be the move's target (the payload's, else the nearest ahead)
local function targetAhead(character: Model, given: Instance?): Model?
	if typeof(given) == "Instance" and given:IsA("Model") and rootOf(given) then
		return given
	end
	local root = rootOf(character)
	if not root then
		return nil
	end
	local forward = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	forward = if forward.Magnitude > 0.01 then forward.Unit else Vector3.zAxis
	local best: Model?, bestD = nil, Cfg.TargetStuds
	for _, model in CollectionService:GetTagged(CombatConfig.Tag) do
		if model:IsA("Model") and model ~= character and not playerOf(model) then
			local r = rootOf(model)
			if r then
				local to = (r.Position - root.Position) * Vector3.new(1, 0, 1)
				local d = to.Magnitude
				if d < bestD and d > 0.1 and to.Unit:Dot(forward) >= Cfg.TargetCone then
					best, bestD = model, d
				end
			end
		end
	end
	return best
end

-- FLIPBOOK -----------------------------------------------------------------------------------------

-- Where the move's anchor sits in the world, and the hero's forward at the start.
local function anchorFor(spec: any, character: Model, target: Model?): (Vector3?, Vector3)
	local root = rootOf(character)
	if not root then
		return nil, Vector3.zAxis
	end
	local forward = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	forward = if forward.Magnitude > 0.01 then forward.Unit else Vector3.zAxis
	local u = Cfg.UnitStuds
	local troot = if spec.AnchorOn == "target" then rootOf(target) else nil
	if troot then
		local to = (troot.Position - root.Position) * Vector3.new(1, 0, 1)
		if to.Magnitude > 0.5 then
			forward = to.Unit
		end
		return ground(troot.Position) + Vector3.yAxis * spec.Anchor.Y * u, forward
	end
	local right = forward:Cross(Vector3.yAxis)
	local start: Vector3 = spec.Start
	local a: Vector3 = spec.Anchor
	local at = ground(root.Position)
		+ forward * (a.X - start.X) * u
		+ right * (a.Z - start.Z) * u
		+ Vector3.yAxis * a.Y * u
	return at, forward
end

-- side (the sample's camera) or back (behind the hero), and mirrored to the hero's facing on screen
local function viewFor(forward: Vector3): (string, boolean)
	local camera = workspace.CurrentCamera
	if not camera then
		return "side", false
	end
	local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.01 then look.Unit else forward
	local d = look:Dot(forward)
	if math.abs(d) >= Cfg.BackViewDot then
		return "back", d < 0
	end
	return "side", forward:Dot(camera.CFrame.RightVector) < 0
end

-- A sound cue ("Windup" / "Hit") of a move, timed to the GAME's hit, `toHit` seconds from now: it starts
-- its Lead before that hit (already late: it starts part-way in). Rides the hero's root.
local function cue(move: string, kind: string, character: Model, toHit: number)
	local spec = (Sheets :: any)[move]
	local id = if spec then (if kind == "Windup" then spec.WindupSound else spec.HitSound) else 0
	local c = (Cfg.Cues :: any)[move]
	if not id or id <= 0 or not c then
		return
	end
	local info = c[kind]
	local delay = toHit - info.Lead
	local group = cueGroup
	local function play(from: number)
		local root = rootOf(character)
		if not root or (group and group.cancelled) then
			return
		end
		local s = Instance.new("Sound")
		s.SoundId = `rbxassetid://{id}`
		s.Volume = Cfg.Sound.Volume * info.Gain
		s.RollOffMaxDistance = Cfg.Sound.Range
		s.RollOffMinDistance = Cfg.Sound.FullVolumeStuds
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		-- your own moves play flat (2D), as the samples' mixes do (QUINN 12-05: 3D panning and the camera's
		-- distance spread the loudness; same fix as the Archer); others' moves stay on their hero
		s.Parent = if Players.LocalPlayer.Character == character then SoundService else root
		s.TimePosition = from
		s:Play()
		Debris:AddItem(s, 4)
		if group then
			table.insert(group.sounds, s)
			if kind == "Hit" then
				group.hitPlayed = true
			end
		end
	end
	if delay > 0 then
		task.delay(delay, play, 0)
	else
		play(-delay)
	end
end

local function stopClip(c: Clip, fade: number?)
	if not c.alive then
		return
	end
	c.alive = false
	local byMove = active[c.character]
	if byMove and byMove[c.move] == c then
		byMove[c.move] = nil
	end
	local seconds = fade or 0
	local sound = c.sound
	if seconds <= 0 and sound and sound.IsPlaying then
		-- the picture ended; the clip's sound plays out its tail
		sound.Parent = fxFolder()
		Debris:AddItem(sound, math.max(0.1, sound.TimeLength - sound.TimePosition + 0.1))
	end
	if seconds > 0 then
		tween(c.image, seconds, { ImageTransparency = 1 })
		if c.sound then
			tween(c.sound, seconds, { Volume = 0 })
		end
		Debris:AddItem(c.holder, seconds + 0.05)
	else
		c.holder:Destroy()
	end
end

-- Starts a move's clip at sample time `from` (seconds), pinned at the anchor.
-- `stretch` (side view) scales the drawing along the hero's forward (X) and up (Y) about the hero's start
-- point, so a move fitted to the world (AS4's ledge) lands where the server puts the hero.
local function startClip(move: string, character: Model, target: Model?, from: number, stretch: Vector2?): Clip?
	local spec = (Sheets :: any)[move]
	if not spec then
		return nil
	end
	local at, forward = anchorFor(spec, character, target)
	if not at then
		return nil
	end
	local old = active[character] and active[character][move]
	if old then
		stopClip(old, 0.05)
	end
	local viewName, mirrored = viewFor(forward)
	local view = spec.Views[viewName]
	local s = Cfg.UnitStuds / view.PxPerUnit -- studs per pixel
	local w, h = view.SizePx.X, view.SizePx.Y
	local dx = (w / 2 - view.AnchorPx.X) * s
	local dy = (view.AnchorPx.Y - h / 2) * s
	if stretch then
		local kx = if viewName == "side" then stretch.X else 1
		-- the anchor sits (Anchor - Start) ahead of the start point: stretched with the drawing
		at += forward * ((spec.Anchor :: Vector3).X - (spec.Start :: Vector3).X) * Cfg.UnitStuds * (stretch.X - 1)
		w, dx = w * kx, dx * kx
		h, dy = h * stretch.Y, dy * stretch.Y
	end

	local holder = Instance.new("Part")
	holder.Name = "AssassinFX_" .. move
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CastShadow = false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.CFrame = CFrame.new(at)

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(w * s, h * s) -- (w, h already stretched)
	gui.StudsOffset = Vector3.new(if mirrored then -dx else dx, dy, 0)
	gui.AlwaysOnTop = true -- the sample draws its effects over the fighters
	gui.LightInfluence = 0
	gui.MaxDistance = Cfg.MaxDistance
	gui.ResetOnSpawn = false
	gui.Adornee = holder
	gui.Parent = holder

	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.ImageRectSize = Vector2.new(if mirrored then -view.CellW else view.CellW, view.CellH)
	image.Visible = false
	image.Parent = gui

	local _, lights = quality()
	local light: PointLight? = nil
	if lights then
		local l = Instance.new("PointLight")
		l.Brightness = 0
		l.Range = Cfg.Post.LightRange
		l.Shadows = false
		l.Parent = holder
		light = l
	end
	holder.Parent = fxFolder()

	local c: Clip = {
		move = move,
		spec = spec,
		view = view,
		mirrored = mirrored,
		character = character,
		holder = holder,
		image = image,
		light = light,
		sound = nil,
		hitAt = nil,
		t = from,
		rate = Cfg.Pace,
		syncAt = nil,
		limit = nil,
		hold = false,
		holdUntil = 0,
		post = involvesLocal(character, target) or near(at, Cfg.Post.Range),
		shown = -1,
		frame = math.floor(from * spec.Fps),
		forward = forward,
		pinned = false,
		predicted = false,
		pending = false,
		alive = true,
	}
	active[character] = active[character] or {}
	active[character][move] = c
	table.insert(clips, c)
	return c
end

local function showFrame(c: Clip, rel: number, halfRate: boolean)
	local view = c.view
	if halfRate then
		rel -= rel % 2
	end
	if rel == c.shown then
		return
	end
	c.shown = rel
	local slot = if rel % 2 == 0 then rel // 2 else view.EvenCount + (rel - 1) // 2
	local sheet = view.Sheets[slot // view.PerSheet + 1]
	local cell = slot % view.PerSheet
	c.image.Image = sheet or ""
	c.image.ImageRectOffset =
		Vector2.new((cell % view.Cols + (if c.mirrored then 1 else 0)) * view.CellW, (cell // view.Cols) * view.CellH)
	c.image.Visible = sheet ~= nil
end

-- LIVE LAYERS ON THE DAGGERS -------------------------------------------------------------------------

local function bladeParts(character: Model): { BasePart }
	local list = {}
	for _, name in Cfg.BladeModels do
		local model = character:FindFirstChild(name, true)
		local best: BasePart? = nil
		if model then
			local candidates = if model:IsA("BasePart") then { model :: Instance } else model:GetDescendants()
			for _, d in candidates do
				if d:IsA("BasePart") and (best == nil or d.Size.Magnitude > (best :: BasePart).Size.Magnitude) then
					best = d
				end
			end
		end
		if best then
			table.insert(list, best)
		end
	end
	if #list == 0 then -- the placeholder blades (KitVisuals)
		local weapon = character:FindFirstChild("KitWeapon")
		if weapon then
			for _, d in weapon:GetChildren() do
				if d:IsA("BasePart") and d.Name == "Blade" then
					table.insert(list, d)
				end
			end
		end
	end
	return list
end

-- the long axis of a part, as a local offset to its far end
local function longAxis(part: BasePart): Vector3
	local s = part.Size
	if s.X >= s.Y and s.X >= s.Z then
		return Vector3.new(s.X / 2, 0, 0)
	elseif s.Y >= s.Z then
		return Vector3.new(0, s.Y / 2, 0)
	end
	return Vector3.new(0, 0, s.Z / 2)
end

local trailsOf: { [Model]: { Trail } } = setmetatable({}, { __mode = "k" }) :: any

-- The sample's bladeTrails() in style C: a white-core -> crimson trail along each blade with a black twin.
local function bladeTrails(character: Model, seconds: number, wrap: Wrap)
	local list = trailsOf[character]
	if not list or #list == 0 or not list[1].Parent then
		list = {}
		for _, part in bladeParts(character) do
			local axis = longAxis(part)
			local function pair(width: number, name: string): (Attachment, Attachment)
				local side = Vector3.new(0, 0, 0)
				-- across the blade's width: the axis that is not the long one
				if axis.X ~= 0 then
					side = Vector3.new(0, width / 2, 0)
				else
					side = Vector3.new(width / 2, 0, 0)
				end
				local a = Instance.new("Attachment")
				a.Name = name .. "A"
				a.Position = axis * 0.9 + side
				a.Parent = part
				local b = Instance.new("Attachment")
				b.Name = name .. "B"
				b.Position = -axis * 0.1 - side
				b.Parent = part
				return a, b
			end
			local a0, a1 = pair(Cfg.Trails.Width, "AssassinTrail")
			local c0, c1 = pair(Cfg.Trails.CoreWidth, "AssassinTrailCore")
			local glow = Instance.new("Trail")
			glow.Attachment0 = a0
			glow.Attachment1 = a1
			glow.Lifetime = Cfg.Trails.Lifetime
			glow.LightEmission = 1
			glow.LightInfluence = 0
			glow.Transparency = NumberSequence.new(0.05, 1)
			glow.Enabled = false
			glow.Parent = part
			local core = Instance.new("Trail")
			core.Attachment0 = c0
			core.Attachment1 = c1
			core.Lifetime = Cfg.Trails.Lifetime * 0.85
			core.Color = ColorSequence.new(Cfg.Black)
			core.LightEmission = 0
			core.LightInfluence = 0
			core.Transparency = NumberSequence.new(0.1, 1)
			core.Enabled = false
			core:SetAttribute("Core", true)
			core.Parent = part
			table.insert(list, glow)
			table.insert(list, core)
		end
		trailsOf[character] = list
	end
	local token = (trailToken[character] or 0) + 1
	trailToken[character] = token
	for _, t in list do
		if t:GetAttribute("Core") ~= true then
			t.Color = ColorSequence.new(wrap.Core, wrap.Main)
		end
		t.Enabled = true
	end
	task.delay(seconds, function()
		if trailToken[character] ~= token then
			return -- a newer strike keeps them on
		end
		for _, t in list do
			t.Enabled = false
		end
	end)
end

-- the sample's wind-up in style C: white shards gathering on each blade tip
local function glints(character: Model, wrap: Wrap)
	local _, _, on = quality()
	if not on then
		return
	end
	for _, part in bladeParts(character) do
		local a = Instance.new("Attachment")
		a.Position = longAxis(part) * 0.9
		a.Parent = part
		local e = Instance.new("ParticleEmitter")
		e.Enabled = false
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(wrap.Core, wrap.Main)
		e.Size = NumberSequence.new(Cfg.Glints.Size, 0)
		e.Lifetime = NumberRange.new(Cfg.Glints.Lifetime)
		e.Speed = NumberRange.new(-Cfg.Glints.Speed) -- inward
		e.SpreadAngle = Vector2.new(180, 180)
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Parent = a
		e:Emit(Cfg.Glints.Count)
		Debris:AddItem(a, Cfg.Glints.Lifetime + 0.1)
	end
end

-- The sample's shard burst of a move (Cfg.Shards), when its clip reaches the burst's sample time.
local function shards(c: Clip, wrap: Wrap)
	local spec = (Cfg.Shards :: any)[c.move]
	if not spec then
		return
	end
	local wait = if c.t < spec.At then (spec.At - c.t) / math.max(c.rate, 1e-3) else 0
	task.delay(wait, function()
		if not c.alive then
			return -- cancelled (a rejected prediction)
		end
		local halfRate = quality()
		local u = Cfg.UnitStuds
		local holder = Instance.new("Part")
		holder.Anchored = true
		holder.CanCollide = false
		holder.CanQuery = false
		holder.CanTouch = false
		holder.Transparency = 1
		holder.Size = Vector3.one * 0.2
		holder.CFrame = CFrame.new(c.holder.Position + Vector3.yAxis * spec.Up * u)
		local e = Instance.new("ParticleEmitter")
		e.Enabled = false
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(wrap.Core, wrap.Main)
		e.Size = NumberSequence.new(spec.Size0 * u, spec.Size1 * u)
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.75, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Lifetime = NumberRange.new(spec.Life * 0.6, spec.Life)
		e.Speed = NumberRange.new(spec.Speed * u * 0.5, spec.Speed * u * 1.2)
		e.Drag = spec.Drag
		e.Acceleration = Vector3.new(0, -spec.Gravity * u, 0)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-math.deg(spec.Spin), math.deg(spec.Spin))
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Parent = holder
		holder.Parent = fxFolder()
		e:Emit(if halfRate then math.ceil(spec.Count / 2) else spec.Count)
		Debris:AddItem(holder, spec.Life + 0.2)
	end)
end

-- AS3: when the clip reaches its reappear part, the drawing moves so the sample's reappear spot is on the
-- hero's actual position (the sample's hero reappears elsewhere; the game's does not move).
local function reappearOnHero(c: Clip, sync: any)
	local wait = if c.t < sync.ReappearAt then (sync.ReappearAt - c.t) / math.max(c.rate, 1e-3) else 0
	task.delay(wait, function()
		local root = rootOf(c.character)
		if not c.alive or not root then
			return
		end
		-- the billboard draws the sample's +X along the screen (mirrored to the facing); its depth (Y here,
		-- the sample's z) faces the camera and barely shows
		local camera = workspace.CurrentCamera
		local screenRight = if camera then camera.CFrame.RightVector * Vector3.new(1, 0, 1) else c.forward
		local side = if c.mirrored then -1 else 1
		local drawn = c.holder.Position + screenRight.Unit * side * sync.Reappear.X * Cfg.UnitStuds
		local at = ground(root.Position)
		c.holder.CFrame += (at - drawn) * Vector3.new(1, 0, 1)
	end)
end

-- HIT-STOP ---------------------------------------------------------------------------------------------

local function animatorTracks(model: Instance?): { AnimationTrack }
	local list = {}
	if typeof(model) == "Instance" then
		for _, d in model:GetDescendants() do
			if d:IsA("Animator") then
				for _, track in d:GetPlayingAnimationTracks() do
					table.insert(list, track)
				end
			end
		end
	end
	return list
end

local function hitStop(big: boolean, ...: Instance?)
	if not Cfg.HitStop.Enabled then
		return
	end
	local seconds = if big then Cfg.HitStop.Big else Cfg.HitStop.Small
	local saved: { [AnimationTrack]: number } = {}
	for _, model in { ... } do
		for _, track in animatorTracks(model) do
			if saved[track] == nil and track.Speed > 0.2 then
				saved[track] = track.Speed
				track:AdjustSpeed(Cfg.HitStop.Speed)
			end
		end
	end
	task.delay(seconds, function()
		for track, speed in saved do
			if track.IsPlaying and math.abs(track.Speed - Cfg.HitStop.Speed) < 1e-3 then
				track:AdjustSpeed(speed)
			end
		end
	end)
end

-- THE CLOCK ----------------------------------------------------------------------------------------------

-- The look's inverted impact frames on this screen: the same filter as the Tank's TN4 (Roblox has no
-- true invert: bright, desaturated, full contrast), for `seconds`, removed on the render step.
local invertUntil = 0
local invertEffect: ColorCorrectionEffect? = nil
local function invertFor(seconds: number)
	local camera = workspace.CurrentCamera
	local spec = Cfg.Invert
	if not camera then
		return
	end
	invertUntil = math.max(invertUntil, os.clock() + seconds)
	local effect = invertEffect
	if not effect or not effect.Parent then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = spec.Name
		made.Brightness = spec.Brightness
		made.Contrast = spec.Contrast
		made.Saturation = spec.Saturation
		made.Parent = camera
		invertEffect = made
	end
end
local function invertStep()
	local effect = invertEffect
	if effect and os.clock() >= invertUntil then
		effect:Destroy()
		invertEffect = nil
	end
end

local function step(dt: number)
	invertStep()
	if #clips == 0 then
		if grade and grade.Enabled then
			grade.Enabled = false
		end
		cam.zoom, cam.kick, cam.shake = 0, 0, 0
		return
	end
	local halfRate = quality()
	local sat, con, bri, tintAmt = 1, 1, 0, 0
	local tint = Color3.new(1, 1, 1)
	local zoom, kick, shake = 0, 0, 0
	local now = os.clock()
	for i = #clips, 1, -1 do
		local c = clips[i]
		if not c.alive or not c.holder.Parent then
			c.alive = false
			table.remove(clips, i)
			continue
		end
		local nextT = c.t + dt * c.rate
		local sync = c.syncAt
		if sync and nextT >= sync then
			c.rate = Cfg.Pace
			c.syncAt = nil
		end
		local limit = c.limit
		if limit and nextT >= limit then
			nextT = limit
			if not c.hold or now >= c.holdUntil then
				stopClip(c, if c.move == "AS1" then Cfg.Sync.AS1.FadeSeconds else 0.15)
				continue
			end
		end
		c.t = nextT
		local view, spec = c.view, c.spec
		local frame = math.floor(c.t * spec.Fps)
		local rel = frame - view.First
		if rel >= view.Count then
			stopClip(c)
			continue
		end
		if rel >= 0 then
			showFrame(c, rel, halfRate)
		end
		local g = spec.Grade
		-- every sample frame the clock passed since the last step: an invert run starting in them
		-- flashes for its length on the clip's clock (QUINN 12-04: 2-3 frames per move, 1:1)
		if c.post then
			for f = c.frame + 1, frame do
				local at = f + 1
				if (g.Inv[at] or 0) >= 0.5 and (g.Inv[at - 1] or 0) < 0.5 then
					local run = 0
					while (g.Inv[at + run] or 0) >= 0.5 do
						run += 1
					end
					invertFor(run / spec.Fps / math.max(c.rate, 1e-3))
				end
			end
		end
		c.frame = math.max(c.frame, frame)
		local k = math.clamp(frame + 1, 1, #g.Sat)
		if c.light then
			c.light.Brightness = g.Light[k] * Cfg.Post.LightScale
			c.light.Color = hex(g.LightColor[k])
		end
		if c.post then
			sat = math.min(sat, g.Sat[k])
			con = math.max(con, g.Con[k])
			bri = math.min(bri, g.Bri[k])
			if g.TintAmt[k] > tintAmt then
				tintAmt = g.TintAmt[k]
				tint = hex(g.Tint[k])
			end
			zoom = math.max(zoom, g.Zoom[k])
			kick = math.max(kick, g.Kick[k])
			shake = math.max(shake, g.Shake[k])
		end
	end
	if grade then
		-- (the inverted impact frames are invertFor's: Contrast -2 here showed as a 1-2 frame jump to
		-- a purple scene, QUINN 12-04, not an invert)
		grade.Saturation = sat - 1
		grade.Contrast = con - 1
		grade.Brightness = bri
		local hot = Color3.new(math.min(1, tint.R * 1.6), math.min(1, tint.G * 1.6), math.min(1, tint.B * 1.6))
		grade.TintColor = Color3.new(1, 1, 1):Lerp(hot, tintAmt)
		grade.Enabled = #clips > 0
	end
	cam.zoom, cam.kick, cam.shake = zoom, kick, shake * Cfg.Post.ShakeScale
end

local function cameraStep()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	if camera ~= cam.camera then
		cam.camera = camera
		cam.fovApplied = 0 -- a new camera never had our offset
	end
	if cam.kick > 0.001 then
		CameraNudge.add(CFrame.new(0, -cam.kick * 0.35 * Cfg.UnitStuds, -cam.kick * Cfg.Post.KickStuds))
	end
	if cam.shake > 0.001 then
		local t = os.clock()
		local s = cam.shake * Cfg.UnitStuds
		CameraNudge.add(CFrame.new(math.sin(t * 91) * s, math.sin(t * 73 + 1) * s * 0.7, 0))
	end
	-- punch zoom as an offset on top of whatever the FOV is (KillJuice / TankFX keep theirs)
	local base = camera.FieldOfView + cam.fovApplied
	local offset = if cam.zoom > 0.001 then base * cam.zoom else 0
	if math.abs(offset - cam.fovApplied) > 1e-3 then
		camera.FieldOfView = base - offset
		cam.fovApplied = offset
	end
end

-- EVENTS -------------------------------------------------------------------------------------------------

-- only Assassins near this player's camera (or fighting them) get clips
local function relevant(character: Model, ...: Instance?): boolean
	local root = rootOf(character)
	return involvesLocal(character, ...) or (root ~= nil and near(root.Position, Cfg.MaxDistance))
end

-- The four stabs start at the sample's spacing: the local hero steps toward the target over stab 1's
-- windup until its centre is Approach.Studs away (the sample's hero stands there, and its root path
-- then carries it on through the chain; QUINN 12-05: the game hero stabbed the air from range + tolerance).
local function approach(character: Model, target: Model?, seconds: number)
	local player = Players.LocalPlayer
	if not target or player.Character ~= character then
		return
	end
	local root, aim = rootOf(character), rootOf(target)
	if not root or not aim then
		return
	end
	local flat = (aim.Position - root.Position) * Vector3.new(1, 0, 1)
	local gap = flat.Magnitude - Cfg.Approach.Studs
	if gap < Cfg.Approach.MinStuds then
		return
	end
	local total = flat.Unit * math.min(gap, Cfg.Approach.MaxStuds)
	local duration = math.max(seconds, 1 / 60)
	local moved = 0
	local connection: RBXScriptConnection
	connection = RunService.PreSimulation:Connect(function(dt)
		if not root.Parent then
			connection:Disconnect()
			return
		end
		local k = math.min(1, moved + dt / duration)
		local eased = 1 - (1 - k) * (1 - k)
		local before = 1 - (1 - moved) * (1 - moved)
		root.CFrame += total * (eased - before)
		moved = k
		if k >= 1 then
			connection:Disconnect()
		end
	end)
end

-- Runs a clip's clock so its sample time `hit` lands `lead` seconds from now (on the action's Active):
-- the build-up from where the clip is now plays stretched or squeezed to fit, never faster than
-- MaxCatchUp (beyond that the clip skips ahead), then the clip plays on at Pace from the hit.
local function aimAt(c: Clip, hit: number, lead: number)
	c.hitAt = hit
	local gap = hit - c.t
	if gap <= 0 then
		c.t = hit
		c.rate = Cfg.Pace
		c.syncAt = nil
		return
	end
	local l = math.max(lead, 0.03)
	if gap / l > Cfg.MaxCatchUp then
		c.t = hit - l * Cfg.MaxCatchUp
		gap = hit - c.t
	end
	c.rate = gap / l
	c.syncAt = hit
end

-- AS4 on a ledge: the sample's wall run and flip are stretched so the landing is the server's
-- ledge top (sample: LedgeAt units ahead of the start and up)
local function latchStretch(sync: any, payload: { [string]: any }, character: Model, from: Vector3?): Vector2?
	local root = rootOf(character)
	if
		not (sync and sync.LedgeAt and payload.variant == "Latch" and typeof(payload.ledgeTop) == "Vector3" and root)
	then
		return nil
	end
	local u = Cfg.UnitStuds
	local to = (payload.ledgeTop :: Vector3) - (from or root.Position)
	local ahead = (to * Vector3.new(1, 0, 1)).Magnitude
	local rise = if type(payload.ledgeRise) == "number" then payload.ledgeRise else to.Y
	return Vector2.new(
		math.clamp(ahead / (sync.LedgeAt.X * u), 0.25, 2),
		math.clamp(rise / (sync.LedgeAt.Y * u), 0.15, 2)
	)
end

-- PREDICTION (Cfg.Predict) -----------------------------------------------------------------------------
-- The local hero's own moves start on the key press (cosmetic only: damage stays on the server). The
-- server's AttackStarted (or Charging state) then confirms the prediction, or, when none comes within
-- WindowSeconds (rejected, or retimed later), the prediction's clip, sounds and trails fade out.

local function stopTrails(character: Model)
	trailToken[character] = (trailToken[character] or 0) + 1
	for _, t in trailsOf[character] or {} do
		t.Enabled = false
	end
end

local function cancelPrediction(key: string, move: string, character: Model)
	local p = predictions[key]
	if not p then
		return
	end
	predictions[key] = nil
	if p.confirmed or p.cancelled then
		return
	end
	p.cancelled = true
	local fade = Cfg.Predict.CancelFade
	local c = active[character] and active[character][move]
	if c and c.predicted then
		stopClip(c, fade)
	end
	for _, sound in p.sounds do
		if sound.Parent then
			tween(sound, fade, { Volume = 0 })
			Debris:AddItem(sound, fade + 0.05)
		end
	end
	stopTrails(character)
	if move == "AS5" then
		ambushUntil[character] = nil
	end
end

-- The server's start of a predicted move: true when it confirms the prediction (the clip and its cues
-- already run), false when the move must start as usual.
local function confirmPrediction(key: string, move: string, character: Model, payload: { [string]: any }): boolean
	local p = predictions[key]
	if not p or Players.LocalPlayer.Character ~= character then
		return false
	end
	local elapsed = os.clock() - p.at
	if elapsed > Cfg.Predict.WindowSeconds then
		cancelPrediction(key, move, character)
		return false
	end
	predictions[key] = nil
	local c = active[character] and active[character][move]
	if move == "AS1" then
		local stab = tonumber(string.match(tostring(payload.actionId), "(%d+)$")) or 1
		if stab > 1 then
			-- the server chained on (a later stab): its own stab re-aims the clip; the predicted cues
			-- that have not played yet stay silent so nothing doubles
			p.cancelled = true
			payload.skipHit = p.hitPlayed -- the predicted stab-1 hit already sounded for this press
			if c then
				c.pending = false
			end
			return false
		end
		p.confirmed = true
		if c then
			c.pending = false
		end
		-- the step-in waits for the server (a rejected press never moves the hero)
		approach(character, targetAhead(character, payload.target), math.max(p.lead - elapsed, 1 / 30))
		return true
	end
	p.confirmed = true
	if c then
		c.pending = false
	end
	if move == "AS4" and c and c.alive then
		local sync = Cfg.Sync.AS4
		-- the prediction waited at GroundUntil (the variant was unknown)
		c.hold = false
		if payload.variant == "Ground" then
			c.limit = sync.GroundUntil
		else
			c.limit = nil
			local stretch = latchStretch(sync, payload, character, p.origin)
			if stretch then
				-- the ledge is known only now: the drawing restarts where it is, stretched, from the
				-- press's start point
				local target = targetAhead(character, payload.target)
				local now = anchorFor(c.spec, character, target)
				local shift = if now then c.holder.Position - now else Vector3.zero
				local fresh = startClip(move, character, target, c.t, stretch)
				if fresh then
					fresh.holder.CFrame += shift
					fresh.rate, fresh.syncAt, fresh.hitAt = c.rate, c.syncAt, c.hitAt
					fresh.predicted = true
				end
			end
		end
	end
	return true
end

local function onAttackStarted(payload: { [string]: any })
	local attacker, actionId = payload.attacker, payload.actionId
	if not AssassinFX.owns(attacker, actionId) then
		return
	end
	local character = attacker :: Model
	if not relevant(character) then
		return
	end
	local move = Cfg.Moves[actionId]
	local predicted = payload.predicted == true
	if not predicted and confirmPrediction(move, move, character, payload) then
		return
	end
	local lead = windupSeconds(actionId)
	local wrap = AssassinFX.wrapFor(character)
	local target = targetAhead(character, payload.target)
	if move == "AS1" or move == "AS2" or move == "AS5" or move == "AS7" then
		bladeTrails(character, lead + Cfg.Trails.After, wrap)
		glints(character, wrap)
	end
	local byMove = active[character]
	local current = byMove and byMove[move]
	if move == "AS1" then
		local sync = Cfg.Sync.AS1
		local stab = tonumber(string.match(actionId, "(%d+)$")) or 1
		local at = sync.Steps[stab] or sync.Steps[1]
		if stab == 1 and current and current.alive and current.limit == nil then
			-- a new chain right after the 4th stab (mashing, QUINN 12-05): the finished chain plays its
			-- finisher burst and floor ring out instead of being cut by the new chain's clip
			active[character][move] = nil
		end
		local c = if current and current.alive and stab > 1 then current else startClip(move, character, target, 0)
		if not c then
			return
		end
		aimAt(c, at, lead)
		if stab == 1 then
			cue(move, "Windup", character, lead)
			if not predicted then
				approach(character, target, lead)
			end
		end
		-- every stab's hit, equally loud
		if not payload.skipHit then
			cue(move, "Hit", character, lead)
		end
		-- no next stab: the cuts stop just before the next one would show
		local nextAt = sync.Steps[stab + 1]
		-- (it waits there a moment for a slower press, QUINN 12-05: 0.38 s presses restarted the clip)
		c.limit = if nextAt then nextAt - 0.02 else nil
		c.hold = nextAt ~= nil
		c.holdUntil = os.clock() + lead + (if nextAt then nextAt - at else 0) + sync.Grace
	elseif move == "AS2" then
		local hit = Cfg.Sync.AS2.Hit
		if current and current.alive then
			-- the charge clip: reach the stab exactly on Active, then play on at Pace
			current.limit = nil
			current.hold = false
			aimAt(current, hit, lead)
		else
			local c = startClip(move, character, target, 0)
			if c then
				aimAt(c, hit, lead)
			end
			cue(move, "Windup", character, lead)
		end
		cue(move, "Hit", character, lead)
	elseif move == "AS5" then
		local sync = Cfg.Sync.AS5
		local c = startClip(move, character, target, 0)
		if c then
			aimAt(c, sync.Hit, lead)
			-- the decoy fades where the sample's does (QUINN 12-05: it lingered ~3 s while waiting); the
			-- ambush (the next direct hit within HoldSeconds) plays the sample's strike from AmbushFrom
			c.limit = sync.HoldAt
		end
		ambushUntil[character] = os.clock() + lead + sync.HoldSeconds
		cue(move, "Windup", character, lead)
	else
		local sync: any = (Cfg.Sync :: any)[move]
		local stretch = latchStretch(sync, payload, character)
		local c = startClip(move, character, target, 0, stretch)
		-- (SampleTime: the clip and its cues run on the sample's clock, not squeezed onto the server hit)
		local toHit = if sync.SampleTime then math.max(lead, sync.Hit) else lead
		if c then
			aimAt(c, sync.Hit, toHit)
			if sync.SampleTime then
				c.hitAt = nil -- the Active state does not pull it onto the server hit
			end
			-- AS4: the server's variant says which part of the sample plays: "Latch" = all of it (the dash,
			-- the wall run and the flip onto the ledge), "Ground" (no ledge) = the ground dash only, with
			-- its afterimages and shards, fading before the wall run would lift off
			if sync.GroundUntil and payload.variant == "Ground" then
				c.limit = sync.GroundUntil
			elseif sync.GroundUntil and predicted then
				-- predicted: the variant comes with the server's start, so wait at the ground part's end
				c.limit = sync.GroundUntil
				c.hold = true
				c.holdUntil = os.clock() + Cfg.Predict.WindowSeconds
			end
			shards(c, wrap)
			if sync.ReappearAt then
				reappearOnHero(c, sync)
			end
		end
		cue(move, "Windup", character, toHit)
		cue(move, "Hit", character, toHit)
	end
	if predicted then
		local c = active[character] and active[character][move]
		if c then
			c.predicted = true
			c.pending = true
		end
	end
end

local startCharge: (character: Model) -> ()

-- Backstab: its clip starts with the charge (the sample's 0 -> hit fits charge + release + windup)
local chargeClips: { [Model]: Clip } = setmetatable({}, { __mode = "k" }) :: any
-- after Charging, the charge either released (Windup) or was broken (Stunned, KnockedDown, Idle...):
-- a broken charge's clip fades at once (QUINN fb0d573: a stagger broke the server's charge); its
-- Windup cue sound was already scheduled and still plays
local CHARGE_RELEASED = { Charging = true, Windup = true, Active = true, Recovery = true }
local function onState(character: Model)
	local state = character:GetAttribute(CombatConfig.ActionStateAttribute)
	local charging = chargeClips[character]
	if charging and not CHARGE_RELEASED[state :: string] then
		chargeClips[character] = nil
		if charging.alive then
			stopClip(charging, Cfg.BrokenChargeFade)
		end
	elseif charging and state ~= "Charging" then
		chargeClips[character] = nil -- (released: the clip plays on into the stab)
	end
	if state == "Active" then
		-- the clip's hit lands on the game's hit (the clips' Hit markers), whatever the motion's speed
		for _, c in active[character] or {} do
			if c.pending then
				continue -- an unconfirmed prediction: this Active is an earlier action's
			end
			local hitAt = c.hitAt
			-- (a predicted clip ran ahead of the server by the round trip: it only ever snaps forward)
			local off = hitAt ~= nil
				and (if c.predicted then c.t < hitAt - 0.03 else math.abs(c.t - hitAt) > 0.03 and c.t < hitAt + 0.2)
			if c.alive and hitAt and off then
				c.t = hitAt
				c.rate = Cfg.Pace
				c.syncAt = nil
			end
			c.hitAt = nil
		end
		return
	end
	if state ~= "Charging" then
		return
	end
	if not AssassinFX.owns(character, "AssassinBackstab") then
		return
	end
	if not relevant(character) then
		return
	end
	if confirmPrediction("AS2charge", "AS2", character, {}) then
		return -- already charging since the press
	end
	startCharge(character)
end

startCharge = function(character: Model)
	local sync = Cfg.Sync.AS2
	local lead = windupSeconds("AssassinBackstab")
	local charge = AssassinKitConfig.Backstab.ChargeSeconds
	local grace = CombatConfig.ChargeReleaseGraceSeconds
	local c = startClip("AS2", character, targetAhead(character, nil), 0)
	if c then
		c.rate = sync.Hit / (charge + grace + lead)
		-- no release (a stun breaks the charge): the clip waits a moment before the stab, then fades
		c.limit = sync.Hit - lead
		c.hold = true
		c.holdUntil = os.clock() + charge + grace + 0.6
		c.hitAt = sync.Hit
		chargeClips[character] = c
	end
	cue("AS2", "Windup", character, charge + grace + lead)
end

-- The daggers wear the set's colours, as the sample's dagger does (black core, glow edge in the set
-- colour): the Twin Hooks' cyan edges and violet runes (all Neon) take the wrap's Main
-- (QUINN 12-05: a cyan blade next to the crimson cuts). Only parts near those two colours change.
local function recolourBlades(character: Model)
	if not (Cfg.Enabled and complete("AS1") and isAssassin(character)) then
		return
	end
	local wrap = AssassinFX.wrapFor(character)
	for _, name in Cfg.BladeModels do
		local model = character:FindFirstChild(name, true)
		if not model then
			continue
		end
		local parts = if model:IsA("BasePart") then { model :: Instance } else model:GetDescendants()
		for _, d in parts do
			if d:IsA("BasePart") then
				for _, swap in Cfg.BladeRecolour do
					local c, from = d.Color, swap.From
					if math.abs(c.R - from.R) + math.abs(c.G - from.G) + math.abs(c.B - from.B) < 0.12 then
						d.Color = if swap.To == "Main"
							then wrap.Main
							elseif swap.To == "Hot" then wrap.Hot
							else Cfg.Black
						break
					end
				end
			end
		end
	end
end

local function hookCharacter(character: Model)
	if hooked[character] then
		return
	end
	hooked[character] = true
	recolourBlades(character)
	local recolouring = false
	local blades = character.DescendantAdded:Connect(function(d)
		if recolouring or not table.find(Cfg.BladeModels, d.Name) then
			return
		end
		recolouring = true
		task.defer(function()
			recolouring = false
			recolourBlades(character)
		end)
	end)
	local conn = character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
		onState(character)
	end)
	character.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			conn:Disconnect()
			blades:Disconnect()
			hooked[character] = nil
			active[character] = nil
			ambushUntil[character] = nil
		end
	end)
end

local function onHit(payload: { [string]: any })
	if payload.lingering == true then
		return
	end
	local attacker, target = payload.attacker, payload.target
	if typeof(attacker) ~= "Instance" or not attacker:IsA("Model") or not isAssassin(attacker) then
		return
	end
	if not relevant(attacker, if typeof(target) == "Instance" then target else nil) then
		return
	end
	-- Shadow Step: the next direct hit within HoldSeconds is the ambush: the sample's strike plays on it
	local waitUntil = ambushUntil[attacker]
	if waitUntil and payload.actionId ~= "ClassAssassinStep" then
		ambushUntil[attacker] = nil
		if os.clock() <= waitUntil then
			local victim = if typeof(target) == "Instance" and target:IsA("Model") then target else nil
			local c = startClip("AS5", attacker, victim, Cfg.Sync.AS5.AmbushFrom)
			if c then
				c.rate = Cfg.Pace
			end
			cue("AS5", "Hit", attacker, 0)
			hitStop(true, attacker, target)
			return
		end
	end
	if not AssassinFX.ownsHit(payload) then
		return
	end
	local move = Cfg.Moves[payload.actionId]
	-- a move drawn on its target (AS5 Step and AS6 Venom have no lock-on) goes onto the one it hit
	-- (QUINN 12-05: the bursts were drawn ahead of the hero, away from the dummies it hit)
	local c = move and active[attacker] and active[attacker][move]
	if c and c.alive and not c.pinned and c.spec.AnchorOn == "target" then
		local troot = if typeof(target) == "Instance" then rootOf(target) else nil
		if troot then
			c.pinned = true
			c.holder.CFrame = CFrame.new(ground(troot.Position) + Vector3.yAxis * c.spec.Anchor.Y * Cfg.UnitStuds)
		end
	end
	local big = (Cfg.BigHits :: any)[move] == true or payload.actionId == "AssassinStab4"
	local sync: any = move and (Cfg.Sync :: any)[move]
	if sync and sync.SampleTime and c and c.alive and c.t < sync.Hit then
		-- the hit-stop waits for the clip's own hit
		task.delay((sync.Hit - c.t) / math.max(c.rate, 1e-3), hitStop, big, attacker, target)
		return
	end
	hitStop(big, attacker, target)
end

local function preload()
	if preloaded then
		return
	end
	preloaded = true
	local halfRate = quality()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "AssassinFXPreload"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -100
	local list: { Instance } = {}
	for _, spec in Sheets :: any do
		for _, id in { spec.WindupSound, spec.HitSound } do
			if id and id > 0 then
				local sound = Instance.new("Sound")
				sound.SoundId = `rbxassetid://{id}`
				sound.Parent = gui
				table.insert(list, sound)
			end
		end
		for _, view in spec.Views do
			local n = if halfRate then math.ceil(view.EvenCount / view.PerSheet) else #view.Sheets
			for i = 1, math.min(n, #view.Sheets) do
				if view.Sheets[i] ~= "" then
					local label = Instance.new("ImageLabel")
					label.BackgroundTransparency = 1
					label.Image = view.Sheets[i]
					label.ImageTransparency = 0.99 -- drawn (kept hot), never seen
					label.Size = UDim2.fromOffset(1, 1)
					label.Parent = gui
					table.insert(list, label)
				end
			end
		end
	end
	gui.Parent = playerGui
	if #list > 0 then
		task.spawn(function()
			ContentProvider:PreloadAsync(list)
		end)
	end
end

-- start --------------------------------------------------------------------------------------------------

-- VENOM'S POISON --------------------------------------------------------------------------------------------

-- True when Venom's poison status and spread are drawn here (ClassSkillFX skips its old green look).
function AssassinFX.ownsPoison(): boolean
	return Cfg.Enabled and complete("AS6")
end

-- The poison on a monster: embers that rise and cool from hot crimson into the black core. ClassSkillFX
-- parents it to its status holder, sets Rate per stack (poisonRate) and destroys it when the poison ends.
function AssassinFX.poisonEmitter(holder: Instance): ParticleEmitter
	local wrap = AssassinFX.wrapFor(nil)
	local p = Cfg.Poison
	local e = Instance.new("ParticleEmitter")
	e.Name = "AssassinPoison"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, wrap.Hot),
		ColorSequenceKeypoint.new(0.45, wrap.Main),
		ColorSequenceKeypoint.new(1, Cfg.Black),
	})
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, p.Size), NumberSequenceKeypoint.new(1, p.Size * 0.4) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.6) })
	e.Lifetime = NumberRange.new(p.Lifetime * 0.7, p.Lifetime)
	e.Speed = NumberRange.new(0.5, 1.2)
	e.SpreadAngle = Vector2.new(60, 60)
	e.Acceleration = Vector3.new(0, p.Rise, 0)
	e.LightEmission = 0.6
	e.LightInfluence = 0
	e.Rate = p.RatePerStack
	e.Parent = holder
	return e
end

function AssassinFX.poisonRate(stacks: number): number
	return Cfg.Poison.RatePerStack * stacks
end

-- The poison spreading off a kill: a black-cored crimson streak to each monster, and a burst of embers.
function AssassinFX.poisonSpread(from: Vector3, targets: { Model })
	local wrap = AssassinFX.wrapFor(nil)
	local p = Cfg.Poison
	local info = TweenInfo.new(p.SpreadSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, model in targets do
		local root = rootOf(model)
		if not root then
			continue
		end
		local a, b = from + Vector3.yAxis, root.Position + Vector3.yAxis
		local length = (b - a).Magnitude
		if length < 0.1 then
			continue
		end
		local at = CFrame.lookAt((a + b) / 2, b)
		-- the crimson rim is see-through so the black core reads inside it
		for _, layer in
			{
				{ p.SpreadWidth, wrap.Main, Enum.Material.Neon, 0.45 },
				{ p.SpreadCore, Cfg.Black, Enum.Material.SmoothPlastic, 0 },
			}
		do
			local streak = Instance.new("Part")
			streak.Anchored = true
			streak.CanCollide = false
			streak.CanQuery = false
			streak.CanTouch = false
			streak.CastShadow = false
			streak.Material = layer[3] :: Enum.Material
			streak.Color = layer[2] :: Color3
			streak.Transparency = layer[4] :: number
			local w = layer[1] :: number
			streak.Size = Vector3.new(w, w, length)
			streak.CFrame = at
			streak.Parent = fxFolder()
			TweenService:Create(streak, info, { Transparency = 1, Size = Vector3.new(w * 0.2, w * 0.2, length) }):Play()
			Debris:AddItem(streak, p.SpreadSeconds + 0.05)
		end
	end
	local holder = Instance.new("Attachment")
	holder.WorldPosition = from + Vector3.yAxis
	holder.Parent = workspace.Terrain
	local burst = AssassinFX.poisonEmitter(holder)
	burst.Enabled = false
	burst.Speed = NumberRange.new(4, 9)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst:Emit(p.SpreadBurst)
	Debris:AddItem(holder, p.Lifetime + 0.1)
end

-- A local action still on its server cooldown (the replicated attribute): no prediction for it.
local function onCooldown(character: Model, actionId: string): boolean
	local readyAt = character:GetAttribute(CombatConfig.CooldownAttributePrefix .. actionId)
	return type(readyAt) == "number" and workspace:GetServerTimeNow() < readyAt
end

-- Your own move, on the key press (CombatInput, right after the request goes to the server): its clip,
-- trails and sounds start now instead of one round trip later. Cosmetic only (Cfg.Predict).
function AssassinFX.predict(actionId: string, target: Model?)
	local character = Players.LocalPlayer.Character
	if
		not Cfg.Predict.Enabled
		or not character
		or not AssassinFX.owns(character, actionId)
		or onCooldown(character, actionId)
	then
		return
	end
	local move = Cfg.Moves[actionId]
	if move == "AS2" then
		return -- the Backstab starts on its charge (predictCharge); its release re-aims that clip
	end
	local current = active[character] and active[character][move]
	if move == "AS1" and current and current.alive and current.limit ~= nil then
		return -- mid-chain: the server's own stab drives the clip (it may wait there for the swing's end)
	end
	cancelPrediction(move, move, character)
	local p: Prediction = {
		at = os.clock(),
		lead = windupSeconds(actionId),
		cancelled = false,
		confirmed = false,
		sounds = {},
		hitPlayed = false,
		origin = (function(): Vector3?
			local root = rootOf(character)
			return if root then root.Position else nil
		end)(),
	}
	predictions[move] = p
	cueGroup = p
	local ok, err = pcall(onAttackStarted, {
		attacker = character,
		actionId = actionId,
		target = target,
		predicted = true,
	})
	cueGroup = nil
	if not ok then
		warn("AssassinFX.predict:", err)
	end
	task.delay(Cfg.Predict.WindowSeconds, function()
		if predictions[move] == p then
			cancelPrediction(move, move, character)
		end
	end)
end

-- The Backstab's held charge, on the key press (CombatInput's charge Start).
function AssassinFX.predictCharge(actionId: string)
	local character = Players.LocalPlayer.Character
	if
		not Cfg.Predict.Enabled
		or not character
		or Cfg.Moves[actionId] ~= "AS2"
		or not AssassinFX.owns(character, actionId)
		or onCooldown(character, actionId)
	then
		return
	end
	cancelPrediction("AS2charge", "AS2", character)
	local p: Prediction = {
		at = os.clock(),
		lead = windupSeconds(actionId),
		cancelled = false,
		confirmed = false,
		sounds = {},
		hitPlayed = false,
		origin = nil,
	}
	predictions.AS2charge = p
	cueGroup = p
	local ok, err = pcall(startCharge, character)
	cueGroup = nil
	if not ok then
		warn("AssassinFX.predictCharge:", err)
	end
	local c = active[character] and active[character].AS2
	if c then
		c.predicted = true
		c.pending = true
	end
	task.delay(Cfg.Predict.WindowSeconds, function()
		if predictions.AS2charge == p then
			cancelPrediction("AS2charge", "AS2", character)
		end
	end)
end

function AssassinFX.start()
	if not Cfg.Enabled then
		return
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "AssassinFXGrade"
	cc.Enabled = false
	cc.Parent = Lighting
	grade = cc
	RunService.RenderStepped:Connect(step)
	RunService:BindToRenderStep("AssassinFXCamera", Enum.RenderPriority.Camera.Value + 1, cameraStep)
	refreshQuality()
	pcall(function()
		local settings = UserSettings():GetService("UserGameSettings")
		settings:GetPropertyChangedSignal("SavedQualityLevel"):Connect(refreshQuality)
	end)
	-- the sheets stay resident only for an Assassin player (their own moves are the ones they see most)
	local me = Players.LocalPlayer
	local function onMyClass()
		if me:GetAttribute("Class") == "Assassin" then
			preload()
		end
	end
	me:GetAttributeChangedSignal("Class"):Connect(onMyClass)
	onMyClass()
	local function watch(player: Player)
		if player.Character then
			hookCharacter(player.Character)
		end
		player.CharacterAdded:Connect(hookCharacter)
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "AttackStarted" then
			onAttackStarted(payload)
		elseif kind == "Hit" then
			onHit(payload)
		end
	end)
end

return AssassinFX
