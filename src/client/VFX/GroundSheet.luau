--!strict
-- A flipbook's FLOOR sheet (Orel 12-04: ground effects lie ON the floor, not stand up in the air as a
-- billboard): the sample's floor layers recorded straight down (tools/class-fx-render pass "ground"),
-- drawn on a flat part on the floor with a Top SurfaceGui. Sheet +x runs along `look` (the hero's
-- forward), sheet +y along his right; the sheet's AnchorPx sits on `at`. The caller shows the same
-- frame index as its billboard, so both keep one clock.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)

local GroundSheet = {}

local LIFT = 0.06 -- studs above the floor (no z-fighting)
local SEARCH = 12 -- studs down from just above the point

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true -- (not an invisible trigger or barrier)

-- The floor under `at` (fighters, dummies and creatures ignored), or nil over a void.
function GroundSheet.floor(at: Vector3): Vector3?
	local ignore: { Instance } = CollectionService:GetTagged(CombatConfig.Tag)
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(at + Vector3.yAxis * 3, Vector3.yAxis * -SEARCH, params)
	return if hit then hit.Position else nil
end

export type Sheet = {
	show: (frame: number) -> (),
	place: (at: Vector3) -> (), -- move the anchor (a held look that follows its hero)
	destroy: () -> (),
}

-- `spec`: the floor sheet (Images, Cols, CellW/H, PerSheet, Frames, SizePx, AnchorPx). `studsPerPx`:
-- the sheet's scale. `turnDegrees` turns it about its anchor should a client show it turned.
function GroundSheet.make(
	name: string,
	spec: any,
	studsPerPx: number,
	at: Vector3,
	look: Vector3,
	turnDegrees: number,
	maxDistance: number
): Sheet?
	local flat = look * Vector3.new(1, 0, 1)
	if flat.Magnitude < 0.01 then
		return nil
	end
	local forward = CFrame.Angles(0, math.rad(turnDegrees), 0):VectorToWorldSpace(flat.Unit)
	local right = forward:Cross(Vector3.yAxis)
	local w, h = spec.SizePx[1], spec.SizePx[2]
	local cx = (w / 2 - spec.AnchorPx[1]) * studsPerPx
	local cy = (h / 2 - spec.AnchorPx[2]) * studsPerPx
	local part = Instance.new("Part")
	part.Name = "GroundSheet_" .. name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(w * studsPerPx, 0.05, h * studsPerPx)
	-- X = forward (sheet +x), Y = up, Z = forward x up = right (sheet +y: a Top SurfaceGui's top edge is
	-- the part's front, -Z)
	local function place(anchor: Vector3)
		part.CFrame =
			CFrame.fromMatrix(anchor + Vector3.yAxis * LIFT + forward * cx + right * cy, forward, Vector3.yAxis)
	end
	place(at)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(w, h)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.MaxDistance = maxDistance
	gui.ResetOnSpawn = false
	gui.Adornee = part
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.ImageRectSize = Vector2.new(spec.CellW, spec.CellH)
	image.Visible = false
	image.Parent = gui
	gui.Parent = part
	part.Parent = workspace.Terrain
	local function show(frame: number)
		if frame < 0 or frame >= spec.Frames then
			image.Visible = false
			return
		end
		local cell = frame % spec.PerSheet
		image.Visible = true
		image.Image = spec.Images[frame // spec.PerSheet + 1]
		image.ImageRectOffset = Vector2.new((cell % spec.Cols) * spec.CellW, (cell // spec.Cols) * spec.CellH)
	end
	return {
		show = show,
		place = place,
		destroy = function()
			part:Destroy()
		end,
	}
end

return GroundSheet
