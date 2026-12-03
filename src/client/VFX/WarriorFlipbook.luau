--!strict
-- Plays one concept effect (WarriorFlipbookConfig) as a sprite-sheet flipbook on a camera-facing
-- billboard: the concept's own frames, at its timing and scale. Client only. The frame clock is the
-- render step (no task.wait / task.delay); the billboard is gone right after its last frame.
--
-- Placement: the sheet's AnchorPx (the concept's impact point) sits on `at`; the rest of the
-- picture keeps the concept's layout around it, mirrored when the strike goes to the screen's left.

local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")

local Cfg = require(game:GetService("ReplicatedStorage").Shared.Config.WarriorFlipbookConfig)

local WarriorFlipbook = {}

export type OnEvent = (event: { [string]: any }) -> ()

local function sheetFor(name: string): any
	local spec = if Cfg.Enabled then Cfg.Effects[name] else nil
	if not spec or spec.Image == "" then
		return nil
	end
	return spec
end

-- The effect name for a Warrior action (nil = no flipbook: the hand-built look plays).
function WarriorFlipbook.forAction(actionId: string, isLast: boolean): string?
	local step = string.match(actionId, Cfg.Combo.Pattern)
	if not step then
		return nil
	end
	local name = if isLast
		then Cfg.Combo.Finisher
		elseif (tonumber(step) or 1) % 2 == 1 then Cfg.Combo.Odd
		else Cfg.Combo.Even
	return if sheetFor(name) then name else nil
end

-- Does the strike from `from` towards `at` go to the screen's left? (The concept faces right.)
local function goesLeft(from: Vector3, at: Vector3): boolean
	local camera = workspace.CurrentCamera
	if not camera then
		return false
	end
	local a = camera:WorldToViewportPoint(from)
	local b = camera:WorldToViewportPoint(at)
	return b.X < a.X - 2
end

function WarriorFlipbook.play(name: string, from: Vector3, at: Vector3, timeScale: number, onEvent: OnEvent): boolean
	local spec = sheetFor(name)
	if not spec then
		return false
	end
	local px = Cfg.KnightStuds / Cfg.KnightPx -- studs per concept pixel
	local mirror = spec.ImageMirror
	local mirrored = type(mirror) == "string" and mirror ~= "" and goesLeft(from, at)
	local w, h = spec.SizePx[1], spec.SizePx[2]
	local dx = (w / 2 - spec.AnchorPx[1]) * px
	local dy = (spec.AnchorPx[2] - h / 2) * px

	local holder = Instance.new("Part")
	holder.Name = "WarriorFlipbook_" .. name
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CastShadow = false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.CFrame = CFrame.new(at)

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(w * px, h * px)
	gui.StudsOffset = Vector3.new(if mirrored then -dx else dx, dy, 0)
	gui.AlwaysOnTop = true -- the concept draws the effect over both fighters
	gui.LightInfluence = 0
	gui.MaxDistance = Cfg.MaxDistance
	gui.ResetOnSpawn = false
	gui.Adornee = holder

	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Image = if mirrored then spec.ImageMirror else spec.Image
	image.ImageRectSize = Vector2.new(spec.CellW, spec.CellH)
	image.ImageRectOffset = Vector2.zero
	image.ResampleMode = Enum.ResamplerMode.Default
	image.Parent = gui
	gui.Parent = holder
	holder.Parent = workspace.Terrain

	local fired: { [number]: boolean } = {}
	local start = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local elapsed = (os.clock() - start) * timeScale
		for i, event in spec.Events do
			if not fired[i] and elapsed >= event.At then
				fired[i] = true
				onEvent(event)
			end
		end
		local frame = math.floor(elapsed * spec.Fps)
		if frame >= spec.Frames or not holder.Parent then
			connection:Disconnect()
			holder:Destroy()
			return
		end
		image.ImageRectOffset = Vector2.new((frame % spec.Cols) * spec.CellW, (frame // spec.Cols) * spec.CellH)
	end)
	return true
end

-- Loads every uploaded sheet once, so the first strike does not show an empty billboard.
function WarriorFlipbook.preload()
	local list = {}
	for _, spec in Cfg.Effects do
		for _, id in { spec.Image, spec.ImageMirror } do
			if Cfg.Enabled and type(id) == "string" and id ~= "" then
				local label = Instance.new("ImageLabel")
				label.Image = id
				table.insert(list, label)
			end
		end
	end
	if #list > 0 then
		ContentProvider:PreloadAsync(list)
	end
end

return WarriorFlipbook
