--!strict
-- Plays the approved concept effects (WarriorFlipbookConfig, WN1-WN6) as sprite-sheet flipbooks on
-- a camera-facing billboard: the concept's own frames, at its timing and scale. Client only. The
-- frame clock is the render step (no task.wait / task.delay); the billboard is gone right after its
-- last frame, or when the caller stops a looping one (the guard bubble, the charge).
--
-- Placement: the sheet's AnchorPx sits on `at` (the impact point, the feet, the bubble's centre...);
-- the rest of the picture keeps the concept's layout around it, mirrored when asked (a strike to
-- the screen's left: the concept faces right).

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Cfg = require(ReplicatedStorage.Shared.Config.WarriorFlipbookConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local LibraryBound = require(ReplicatedStorage.Shared.VFXLibrary.Bound)
local GroundSheet = require(script.Parent.GroundSheet)

local WarriorFlipbook = {}

export type OnEvent = (event: { [string]: any }) -> ()
export type Options = {
	at: Vector3,
	timeScale: number,
	mirrored: boolean?,
	onEvent: OnEvent?, -- the effect's Events (sounds, shake, light...), from its first frame
	first: number?, -- frame range (0-based), default the whole sheet
	last: number?,
	loopFrom: number?, -- past `last`, loop back to this frame until stopped (or `seconds`)
	seconds: number?, -- stop after this long
	follow: BasePart?, -- keep the offset to this part as it moves
	anchorPx: { number }?, -- another sheet pixel to put on `at` (default the spec's AnchorPx)
	nearer: number?, -- studs toward the camera, so it draws over another effect at the same spot
	hidden: boolean?, -- run the clock and the Events only (another system draws the picture)
	-- Clip-driven timing (specs with HitAt, the sheet second where the recorded hit lands): start at
	-- startAt (sheet seconds) and, until the caller sets sync.hitClock (the clip's hit, os.clock()),
	-- hold just before HitAt; from then on the sheet runs from HitAt at that moment. So a slower or
	-- faster clip keeps the recorded hit on the clip's hit (Orel 12-04: VFX follow the clip timing).
	startAt: number?,
	sync: { hitClock: number? }?,
	-- the hero's facing: a spec with Ground lays its floor sheet flat on the floor along it
	look: Vector3?,
}

local function complete(list: { string }?): boolean
	if not list or #list == 0 then
		return false
	end
	for _, id in list do
		if id == "" then
			return false
		end
	end
	return true
end

function WarriorFlipbook.spec(name: string?): any
	local spec = if name and Cfg.Enabled then Cfg.Effects[name] else nil
	if not spec or not complete(spec.Images) then
		return nil
	end
	return spec
end

function WarriorFlipbook.has(name: string?): boolean
	return WarriorFlipbook.spec(name) ~= nil
end

-- Studs per concept pixel for this effect (its knight = the hero's height).
function WarriorFlipbook.studsPerPx(name: string): number
	local spec = Cfg.Effects[name]
	return Cfg.KnightStuds / (if spec and spec.KnightPx then spec.KnightPx else Cfg.KnightPx)
end

local function picked(pick: { Name: string, Value: any }?): boolean
	return pick == nil or Kits.choicesFor("Warrior")[pick.Name] == pick.Value
end

-- The effect a Warrior action's strike plays (nil = no flipbook: the hand-built look plays).
function WarriorFlipbook.forAction(actionId: string, isLast: boolean): string?
	local step = string.match(actionId, Cfg.Combo.Pattern)
	local name: string? = nil
	if step then
		local slot: { string } = if isLast
			then Cfg.Combo.Finisher
			elseif (tonumber(step) or 1) % 2 == 1 then Cfg.Combo.Odd
			else Cfg.Combo.Even
		for _, candidate in slot do -- the first one whose sheets are uploaded
			if WarriorFlipbook.has(candidate) then
				name = candidate
				break
			end
		end
	else
		if LibraryBound("Warrior", actionId) then
			return nil -- a library effect owns this action's impact (Skyfall -> EnergyImpact, DANA E1)
		end
		for _, rule in Cfg.Strikes do
			if string.match(actionId, rule.Pattern) and picked(rule.Pick) then
				name = rule.Effect
				break
			end
		end
	end
	return if WarriorFlipbook.has(name) then name else nil
end

-- The effect while holding the charge (the Spin pick), or nil.
function WarriorFlipbook.chargeEffect(): string?
	local rule = Cfg.Charge
	return if picked(rule.Pick) and WarriorFlipbook.has(rule.Effect) then rule.Effect else nil
end

-- Does `to` lie left of `from` on this screen?
function WarriorFlipbook.goesLeft(from: Vector3, to: Vector3): boolean
	local camera = workspace.CurrentCamera
	if not camera then
		return false
	end
	local a = camera:WorldToViewportPoint(from)
	local b = camera:WorldToViewportPoint(to)
	return b.X < a.X - 2
end

-- A spec's floor sheet (spec.Ground): GroundSheet on the floor under the effect, Offset (sample studs:
-- forward, right) from the billboard's anchor, scaled to the game's knight (Orel 12-04).
local function groundLayer(spec: any, at: Vector3, look: Vector3): GroundSheet.Sheet?
	local ground = spec.Ground
	local gspec = if ground then WarriorFlipbook.spec(ground.Effect) else nil
	local flat = look * Vector3.new(1, 0, 1)
	if not ground or not gspec or flat.Magnitude < 0.01 then
		return nil
	end
	local forward = flat.Unit
	local scale = Cfg.KnightStuds / ground.SampleHeroStuds
	local over = at + forward * (ground.Offset[1] * scale) + forward:Cross(Vector3.yAxis) * (ground.Offset[2] * scale)
	local floor = GroundSheet.floor(over)
	if not floor then
		return nil
	end
	return GroundSheet.make(
		ground.Effect,
		gspec,
		WarriorFlipbook.studsPerPx(ground.Effect),
		floor,
		forward,
		Cfg.GroundTurnDegrees,
		Cfg.MaxDistance
	)
end

-- Plays `name`; returns a stop function (nil when the effect has no sheets).
function WarriorFlipbook.play(name: string, options: Options): (() -> ())?
	local spec = WarriorFlipbook.spec(name)
	if not spec then
		return nil
	end
	-- Scale: drawn bigger than the concept (an element that reads tiny at game distance)
	local px = WarriorFlipbook.studsPerPx(name) * (spec.Scale or 1)
	-- DistanceScale {Near, Far, Max}: bigger the farther the camera (1 at Near studs, Max from Far on),
	-- set once at the start (QUINN 12-04: the WB cuts read small at the normal ~13-stud camera)
	local byDistance = spec.DistanceScale
	local camera = workspace.CurrentCamera
	if byDistance and camera then
		local studs = (camera.CFrame.Position - options.at).Magnitude
		local t = math.clamp((studs - byDistance.Near) / math.max(byDistance.Far - byDistance.Near, 1e-3), 0, 1)
		px *= 1 + (byDistance.Max - 1) * t
	end
	local anchorPx = options.anchorPx or spec.AnchorPx
	-- FlipMirror: mirrored by drawing each cell with a negative ImageRectSize (QUINN 12.03: WN4's
	-- uploaded mirror sheets showed unmirrored), not from the Mirrors uploads.
	local flip = options.mirrored == true and spec.FlipMirror == true
	local mirrored = options.mirrored == true and (flip or complete(spec.Mirrors))
	local sheets: { string } = if mirrored and not flip then spec.Mirrors else spec.Images
	local w, h = spec.SizePx[1], spec.SizePx[2]
	local dx = (w / 2 - anchorPx[1]) * px
	local dy = (anchorPx[2] - h / 2) * px
	local first = options.first or 0
	local last = options.last or (spec.Frames - 1)
	local loopFrom = options.loopFrom

	local holder = Instance.new("Part")
	holder.Name = "WarriorFlipbook_" .. name
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CastShadow = false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.CFrame = CFrame.new(options.at)

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(w * px, h * px)
	gui.StudsOffset = Vector3.new(if mirrored then -dx else dx, dy, 0)
	gui.AlwaysOnTop = true -- the concept draws the effect over the fighters
	gui.LightInfluence = 0
	gui.MaxDistance = Cfg.MaxDistance
	gui.ResetOnSpawn = false
	gui.Adornee = holder
	gui.Enabled = options.hidden ~= true
	if options.hidden then
		holder.Name = "WarriorFlipbookClock_" .. name -- (no picture: another system draws it)
	end

	-- Boost: the same cell stacked, so faint concept strokes stay readable over the 3D scene
	local images: { ImageLabel } = {}
	for _ = 1, math.max(1, spec.Boost or 1) do
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromScale(1, 1)
		image.ImageRectSize = Vector2.new(if flip then -spec.CellW else spec.CellW, spec.CellH)
		image.Parent = gui
		table.insert(images, image)
	end
	local groundSheet: GroundSheet.Sheet? = nil
	local function show(frame: number)
		if groundSheet then
			groundSheet.show(frame)
		end
		local cell = frame % spec.PerSheet
		local id = sheets[frame // spec.PerSheet + 1]
		local rect =
			Vector2.new((cell % spec.Cols + if flip then 1 else 0) * spec.CellW, (cell // spec.Cols) * spec.CellH)
		for _, image in images do
			image.Image = id
			image.ImageRectOffset = rect
		end
	end
	gui.Parent = if options.hidden then nil else holder
	holder.Parent = workspace.Terrain

	local follow = options.follow
	local offset = if follow then options.at - follow.Position else Vector3.zero
	local nearer = options.nearer or 0
	local function place(position: Vector3)
		local camera = workspace.CurrentCamera
		local toward = if camera then camera.CFrame.Position - position else Vector3.zero
		holder.CFrame = CFrame.new(
			if nearer ~= 0 and toward.Magnitude > nearer * 2 then position + toward.Unit * nearer else position
		)
	end
	place(options.at)
	local fired: { [number]: boolean } = {}
	local startAt = options.startAt or 0
	local sync = options.sync
	local hitAt: number = spec.HitAt or 0
	for i, event in spec.Events do
		if event.At < startAt then
			fired[i] = true -- (before this start: not played)
		end
	end
	local start = os.clock()
	local shown = -1
	local connection: RBXScriptConnection
	local function stop()
		if connection.Connected then
			connection:Disconnect()
		end
		holder:Destroy()
		if groundSheet then
			groundSheet.destroy()
		end
	end
	local function step()
		local now = os.clock()
		local elapsed = startAt + (now - start) * options.timeScale
		if sync then
			if sync.hitClock then
				elapsed = hitAt + (now - sync.hitClock) * options.timeScale
			elseif elapsed > hitAt - 1 / spec.Fps then
				-- waiting for the clip's hit: hold the frame before it (a strike that never comes
				-- - a cancel - is stopped by the caller; MaxHoldSeconds is the safety net)
				if elapsed - hitAt > Cfg.MaxHoldSeconds then
					stop()
					return
				end
				elapsed = hitAt - 1 / spec.Fps
			end
		end
		if options.onEvent then
			for i, event in spec.Events do
				if not fired[i] and elapsed >= event.At then
					fired[i] = true
					options.onEvent(event)
				end
			end
		end
		local frame = first + math.floor(elapsed * spec.Fps)
		if frame > last then
			if loopFrom == nil then
				stop()
				return
			end
			frame = loopFrom + (frame - loopFrom) % (last - loopFrom + 1)
		end
		if (options.seconds and elapsed >= options.seconds) or not holder.Parent then
			stop()
			return
		end
		if follow then
			if not follow:IsDescendantOf(workspace) then
				stop()
				return
			end
			place(follow.Position + offset)
		elseif nearer ~= 0 then
			place(options.at) -- (the camera moves)
		end
		if frame ~= shown then
			shown = frame
			show(frame)
		end
	end
	if options.look and not options.hidden then -- (made last: nothing after it can strand the part)
		groundSheet = groundLayer(spec, options.at, options.look)
	end
	connection = RunService.RenderStepped:Connect(step)
	-- the first cell now, without events (an event error here would orphan the loop)
	show(first + math.floor(startAt * spec.Fps))
	return stop
end

-- Loads every uploaded sheet (and mirror) once and keeps it resident: each one stays on a
-- near-invisible 1-pixel label in a hidden-away ScreenGui, so the first use is not blank (QUINN 12.03:
-- WN6_Burst was IsLoaded = false for 0.33 s on first use). Yields until they are loaded.
local keep: ScreenGui? = nil

function WarriorFlipbook.preload()
	if not Cfg.Enabled or keep then
		return
	end
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "WarriorFlipbookPreload"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = -100
	keep = gui
	local list: { Instance } = {}
	for _, spec in Cfg.Effects do
		for _, group in { spec.Images, spec.Mirrors } do
			for _, id in group do
				if id ~= "" then
					local label = Instance.new("ImageLabel")
					label.Name = "Keep"
					label.BackgroundTransparency = 1
					label.Image = id
					label.ImageTransparency = 0.99 -- drawn (kept hot), never seen
					label.Size = UDim2.fromOffset(1, 1)
					label.Position = UDim2.fromOffset(0, 0)
					label.Parent = gui
					table.insert(list, label)
				end
			end
		end
	end
	gui.Parent = playerGui
	if #list > 0 then
		ContentProvider:PreloadAsync(list)
	end
end

return WarriorFlipbook
