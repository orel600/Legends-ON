--!strict
-- Plays a picked sample's own recorded frames (tools/class-fx-render) as a sprite-sheet flipbook on a
-- camera-facing billboard, at the sample's timing and scale. Generic: the spec comes from the
-- caller's config (TankFlipbookConfig...). Client only. The frame clock is the render step; the
-- billboard is gone right after its last frame. Same player as WarriorFlipbook, without its tables.
--
-- Spec fields: Images / Mirrors (ids, one per sheet), Cols, CellW, CellH, PerSheet, Frames, Fps,
-- SizePx {w, h}, AnchorPx {x, y} (the sheet pixel that sits on `at`), KnightPx (the sample hero's
-- height in pixels), HitAt (seconds into the sheet where the hit lands), Events ({ At, ... }).

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local GroundSheet = require(script.Parent.GroundSheet)

local SampleFlipbook = {}

export type OnEvent = (event: { [string]: any }) -> ()
export type Options = {
	at: Vector3,
	knightStuds: number, -- the hero's height in game (scale: KnightStuds / KnightPx studs per pixel)
	maxDistance: number,
	timeScale: number,
	mirrored: boolean?,
	first: number?, -- 0-based frame to start from (skips the sample's lead before the game's windup)
	onEvent: OnEvent?, -- the spec's Events, by time from frame 0 (events before `first` are skipped)
	-- Clip-driven timing (Orel 12-04: VFX follow the clip's hit): until the caller sets sync.hitClock
	-- (os.clock() of the clip's hit), the sheet holds just before HitAt (at most maxHold seconds);
	-- from then on it runs from HitAt at that moment.
	sync: { hitClock: number? }?,
	maxHold: number?,
	-- Held effects (the Tank's shield, Orel 12-04 "more screen time"): while holding() is true, the
	-- sheet loops its [from, to) seconds instead of running out; once false it plays on to its end.
	loop: { from: number, to: number }?,
	holding: (() -> boolean)?,
	follow: BasePart?, -- the holder rides this part (its ground point), e.g. a walking Tank
	onStop: (() -> ())?, -- called once when the play ends, however it ends
	-- The spec's floor sheet (GroundSheet, Orel 12-04: ground effects lie on the floor): its spec (must
	-- be ready), drawn flat at `at` (a floor point) along `look`, frame for frame with this sheet.
	ground: Ground?,
}

export type Ground = { name: string, spec: any, at: Vector3, look: Vector3, turnDegrees: number }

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

-- Has every sheet (and mirror) an uploaded id?
function SampleFlipbook.ready(spec: any): boolean
	return spec ~= nil and complete(spec.Images) and (#spec.Mirrors == 0 or complete(spec.Mirrors))
end

-- The frame to start on so the sheet's hit lands `windup` seconds from now.
function SampleFlipbook.firstFor(spec: any, windup: number): number
	local lead = (spec.HitAt or 0) - windup
	return math.clamp(math.floor(lead * spec.Fps + 0.5), 0, spec.Frames - 1)
end

-- Does `to` lie left of `from` on this screen?
function SampleFlipbook.goesLeft(from: Vector3, to: Vector3): boolean
	local camera = workspace.CurrentCamera
	if not camera then
		return false
	end
	local a = camera:WorldToViewportPoint(from)
	local b = camera:WorldToViewportPoint(to)
	return b.X < a.X - 2
end

-- Plays `spec` (must be ready); returns a stop function.
function SampleFlipbook.play(name: string, spec: any, options: Options): () -> ()
	local px = options.knightStuds / spec.KnightPx * (spec.Scale or 1)
	local mirrored = options.mirrored == true and #spec.Mirrors > 0
	local sheets: { string } = if mirrored then spec.Mirrors else spec.Images
	local w, h = spec.SizePx[1], spec.SizePx[2]
	local ax = if mirrored then w - spec.AnchorPx[1] else spec.AnchorPx[1]
	local dx = (w / 2 - ax) * px
	local dy = (spec.AnchorPx[2] - h / 2) * px
	local first = options.first or 0
	local last = spec.Frames - 1

	local holder = Instance.new("Part")
	holder.Name = "SampleFlipbook_" .. name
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
	gui.StudsOffset = Vector3.new(dx, dy, 0)
	gui.AlwaysOnTop = true -- the sample draws the effect over the fighters
	gui.LightInfluence = 0
	gui.MaxDistance = options.maxDistance
	gui.ResetOnSpawn = false
	gui.Adornee = holder

	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.ImageRectSize = Vector2.new(spec.CellW, spec.CellH)
	image.Parent = gui
	local groundSheet: GroundSheet.Sheet? = nil
	local floorMoved = Vector3.zero -- (how far the floor sheet has slid, when it follows)
	local function show(frame: number)
		if groundSheet then
			groundSheet.show(frame)
		end
		local cell = frame % spec.PerSheet
		image.Image = sheets[frame // spec.PerSheet + 1]
		image.ImageRectOffset = Vector2.new((cell % spec.Cols) * spec.CellW, (cell // spec.Cols) * spec.CellH)
	end
	gui.Parent = holder
	holder.Parent = workspace.Terrain

	local startAt = first / spec.Fps
	local fired: { [number]: boolean } = {}
	for i, event in spec.Events do
		if event.At < startAt then
			fired[i] = true
		end
	end
	local start = os.clock()
	local shown = -1
	local loopBack = 0 -- seconds the loop has wound the sheet's clock back
	local followOffset = if options.follow then options.at - options.follow.Position else Vector3.zero
	local connection: RBXScriptConnection
	local stopped = false
	local function stop()
		if connection.Connected then
			connection:Disconnect()
		end
		holder:Destroy()
		if groundSheet then
			groundSheet.destroy()
		end
		if not stopped then
			stopped = true
			if options.onStop then
				options.onStop()
			end
		end
	end
	local ground = options.ground
	if ground then -- (made last before the clock: nothing after it can strand the part)
		local gpx = options.knightStuds / ground.spec.KnightPx * (ground.spec.Scale or 1)
		groundSheet = GroundSheet.make(
			ground.name,
			ground.spec,
			gpx,
			ground.at,
			ground.look,
			ground.turnDegrees,
			options.maxDistance
		)
	end
	connection = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local elapsed = startAt + (now - start) * options.timeScale
		local follow = options.follow
		if follow then
			if not follow.Parent then
				stop()
				return
			end
			holder.CFrame = CFrame.new(follow.Position + followOffset)
			-- the floor sheet slides along the floor under him (sideways only, the floor found again)
			local ground = options.ground
			local moved = (follow.Position + followOffset - options.at) * Vector3.new(1, 0, 1)
			if groundSheet and ground and (moved - floorMoved).Magnitude > 0.1 then
				floorMoved = moved
				local point = ground.at + moved
				groundSheet.place(GroundSheet.floor(point) or point)
			end
		end
		local sync = options.sync
		if sync then
			local hitAt: number = spec.HitAt or 0
			if sync.hitClock then
				elapsed = hitAt + (now - sync.hitClock) * options.timeScale
			elseif elapsed > hitAt - 1 / spec.Fps then
				if elapsed - hitAt > (options.maxHold or 0.6) then
					stop()
					return
				end
				elapsed = hitAt - 1 / spec.Fps
			end
		end
		elapsed -= loopBack
		local loop = options.loop
		if loop and options.holding and loop.to > loop.from and elapsed >= loop.to and options.holding() then
			-- back by whole loops, so the clock runs on smoothly inside [from, to)
			local span = loop.to - loop.from
			local back = (math.floor((elapsed - loop.from) / span)) * span
			loopBack += back
			elapsed -= back
		end
		if options.onEvent then
			for i, event in spec.Events do
				if not fired[i] and elapsed >= event.At then
					fired[i] = true
					options.onEvent(event)
				end
			end
		end
		local frame = math.floor(elapsed * spec.Fps)
		if frame > last or not holder.Parent then
			stop()
			return
		end
		if frame ~= shown then
			shown = frame
			show(frame)
		end
	end)
	show(first)
	return stop
end

-- Loads every ready sheet once and keeps it resident (a near-invisible 1-pixel label), so a first
-- use is not blank (QUINN 12.03, WarriorFlipbook). Yields until loaded.
local kept: { [string]: boolean } = {}

function SampleFlipbook.preload(tag: string, specs: { [string]: any })
	if kept[tag] then
		return
	end
	kept[tag] = true
	local gui = Instance.new("ScreenGui")
	gui.Name = "SampleFlipbookPreload_" .. tag
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -100
	local list: { Instance } = {}
	for _, spec in specs do
		if SampleFlipbook.ready(spec) then
			for _, group in { spec.Images, spec.Mirrors } do
				for _, id in group do
					local label = Instance.new("ImageLabel")
					label.BackgroundTransparency = 1
					label.Image = id
					label.ImageTransparency = 0.99
					label.Size = UDim2.fromOffset(1, 1)
					label.Parent = gui
					table.insert(list, label)
				end
			end
		end
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	if #list > 0 then
		ContentProvider:PreloadAsync(list)
	end
end

return SampleFlipbook
