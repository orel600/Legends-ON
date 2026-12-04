--!strict
-- The world breathes (PolishConfig.Sway / Water). Client only, cosmetic.
--   * Leaves: tree crowns lean and flutter around the trunk's foot, bushes and hedges rock a little,
--     in slow gusts that roll across the world as a wave (neighbours move together, not in sync).
--     Only the nearest parts move (MaxParts within Range), with one BulkMoveTo per update.
--   * Water: a few sun glints dance on moat, fountain, trough and pond surfaces near the camera,
--     far fewer at night.
-- Both are off on a low graphics setting. If anything else moves a leaf part (a rebuild, a chop
-- show), we notice our last write was overwritten and take the new spot as its rest.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PolishConfig = require(ReplicatedStorage.Shared.Config.PolishConfig)
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local PolishQuality = require(script.Parent.PolishQuality)

local Sway = PolishConfig.Sway
local Water = PolishConfig.Water
local TAU = math.pi * 2

local AmbientMotion = {}

type Leaf = {
	part: BasePart,
	rest: CFrame, -- the part's own resting frame
	pivot: Vector3, -- what it bends around (trunk foot / bush foot)
	kind: "Tree" | "Bush",
	phase: number, -- its own flutter offset
	wrote: CFrame?, -- our last write (to spot someone else moving it)
}

type Pool = { part: BasePart, emitter: ParticleEmitter, rate: number }

local leaves: { Leaf } = {}
local leafOf: { [BasePart]: boolean } = {}
local pools: { Pool } = {}
local poolOf: { [BasePart]: boolean } = {}

local waterNames: { [string]: boolean } = {}
for _, name in Water.PartNames do
	waterNames[name] = true
end

local windDir = Vector3.new(Sway.WindDirection.X, 0, Sway.WindDirection.Z).Unit
-- Bending "with the wind" = rotating about the axis across it.
local up = Vector3.new(0, 1, 0)
local bendAxis = up:Cross(windDir).Unit

-- ── scanning ───────────────────────────────────────────────────────────

local function addLeaf(part: BasePart, model: Model, kind: "Tree" | "Bush")
	if leafOf[part] or not part.Anchored then
		return
	end
	local pivot: Vector3
	if kind == "Tree" then
		local trunk = model:FindFirstChild("Trunk")
		if trunk and trunk:IsA("BasePart") then
			pivot = trunk.Position - Vector3.new(0, trunk.Size.Y / 2, 0)
		else
			pivot = part.Position - Vector3.new(0, 8, 0)
		end
	else
		pivot = part.Position - Vector3.new(0, part.Size.Y / 2, 0)
	end
	leafOf[part] = true
	table.insert(leaves, {
		part = part,
		rest = part.CFrame,
		pivot = pivot,
		kind = kind,
		phase = (part.Position.X * 0.37 + part.Position.Z * 0.61) % TAU,
		wrote = nil,
	})
end

local function addPool(part: BasePart)
	if poolOf[part] then
		return
	end
	poolOf[part] = true
	local rate = 0
	local e = Instance.new("ParticleEmitter")
	e.Name = "PolishGlints"
	e.Texture = Water.Texture
	e.Color = ColorSequence.new(Water.Color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Brightness = 2
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.4, Water.Size),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new(0.1)
	e.Lifetime = Water.Lifetime
	e.Speed = NumberRange.new(0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-90, 90)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.EmissionDirection = Enum.NormalId.Top
	-- The glints come from a thin invisible slab on the water's top surface (from inside a thick
	-- part they were buried and tiny, Asta 4.12). A round pool is a Cylinder part on its side (its
	-- X axis points up): its slab is a square inside the circle, so no glints land on the grass.
	local slabFrame: CFrame
	local slabSize: Vector3
	if part:IsA("Part") and part.Shape == Enum.PartType.Cylinder then
		local side = math.min(part.Size.Y, part.Size.Z) * 0.7
		slabFrame = CFrame.new((part.CFrame * CFrame.new(part.Size.X / 2, 0, 0)).Position)
		slabSize = Vector3.new(side, 0.2, side)
	else
		slabFrame = part.CFrame * CFrame.new(0, part.Size.Y / 2, 0)
		slabSize = Vector3.new(part.Size.X, 0.2, part.Size.Z)
	end
	rate = math.min(slabSize.X * slabSize.Z / 100 * Water.RatePer100, Water.MaxRate)
	local slab = Instance.new("Part")
	slab.Name = "PolishGlintArea"
	slab.Anchored = true
	slab.CanCollide = false
	slab.CanQuery = false
	slab.CanTouch = false
	slab.CastShadow = false
	slab.Transparency = 1
	slab.Size = slabSize
	slab.CFrame = slabFrame
	slab.Parent = part
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.ZOffset = 0.4 -- drawn just in front of the surface, never buried in it
	e.Rate = 0
	e.Parent = slab
	table.insert(pools, { part = part, emitter = e, rate = rate })
end

local function scan()
	-- forget leaves whose parts are gone (a regrown or rebuilt prop is found again below)
	for i = #leaves, 1, -1 do
		if not leaves[i].part.Parent then
			leafOf[leaves[i].part] = nil
			table.remove(leaves, i)
		end
	end
	local found = workspace:GetDescendants()
	for index, inst in found do
		if inst:IsA("BasePart") then
			if Sway.Enabled and inst.Name == Sway.PartName then
				local model = inst.Parent
				local kind = if model and model:IsA("Model") then Sway.Models[model.Name] else nil
				if kind and model then
					addLeaf(inst, model :: Model, kind)
				end
			elseif Water.Enabled and waterNames[inst.Name] then
				addPool(inst)
			end
		end
		if index % 5000 == 0 then
			task.wait() -- a big world: spread the scan over a few frames
		end
	end
end

-- ── sway ───────────────────────────────────────────────────────────────

local nearBuf: { Leaf } = {}
local distOf: { [Leaf]: number } = {}
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}
local sinceSway = 0
local sinceCull = math.huge
local resting = false

local function swayStep(dt: number)
	if PolishQuality.low() or PolishQuality.off() then
		if resting then
			return
		end
		-- back to rest once, then stay still
		resting = true
		for _, leaf in nearBuf do
			if leaf.part.Parent and leaf.wrote and leaf.part.CFrame == leaf.wrote then
				leaf.part.CFrame = leaf.rest
			end
			leaf.wrote = nil
		end
		return
	end
	resting = false
	local phone = PolishQuality.phone()
	sinceSway += dt
	if phone and sinceSway < 1 / Sway.PhoneHz then
		return
	end
	sinceSway = 0
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local origin = camera.CFrame.Position
	local range = if phone then Sway.RangePhone else Sway.Range
	local maxParts = if phone then Sway.MaxPartsPhone else Sway.MaxParts

	-- Which leaves are near: re-picked 4x a second, not every frame.
	sinceCull += dt
	if sinceCull > 0.25 then
		sinceCull = 0
		table.clear(nearBuf)
		table.clear(distOf)
		for _, leaf in leaves do
			if leaf.part.Parent then
				local d = (leaf.part.Position - origin).Magnitude
				if d < range then
					distOf[leaf] = d
					table.insert(nearBuf, leaf)
				end
			end
		end
		if #nearBuf > maxParts then
			table.sort(nearBuf, function(a, b): boolean
				return distOf[a] < distOf[b]
			end)
			for i = #nearBuf, maxParts + 1, -1 do
				nearBuf[i] = nil
			end
		end
	end

	local t = os.clock()
	table.clear(moveParts)
	table.clear(moveFrames)
	for _, leaf in nearBuf do
		local part = leaf.part
		if part.Parent then
			-- Someone else moved it since our last write: that is its new rest.
			if leaf.wrote and part.CFrame ~= leaf.wrote then
				leaf.rest = part.CFrame
			end
			local look = if leaf.kind == "Tree" then Sway.Tree else Sway.Bush
			-- The gust: a slow wave rolling along the wind (0..1), plus the part's own flutter.
			local along = leaf.pivot:Dot(windDir)
			local gust = 0.5 + 0.5 * math.sin((t / Sway.GustSeconds - along / Sway.WaveStuds) * TAU)
			local flutter = math.sin(t * look.FlutterHz * TAU + leaf.phase)
			local lean = math.rad(look.LeanDegrees * gust + look.FlutterDegrees * flutter * (0.4 + 0.6 * gust))
			local cross =
				math.rad(look.FlutterDegrees * 0.35 * math.sin(t * look.FlutterHz * 1.7 * TAU + leaf.phase * 2))
			local bend = CFrame.fromAxisAngle(bendAxis, lean) * CFrame.fromAxisAngle(windDir, cross)
			local p = leaf.pivot
			local cf = CFrame.new(p) * bend * CFrame.new(-p) * leaf.rest
			table.insert(moveParts, part)
			table.insert(moveFrames, cf)
			leaf.wrote = cf
		end
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- ── water glints ───────────────────────────────────────────────────────

local function waterStep()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local low = PolishQuality.low() or PolishQuality.off()
	local origin = camera.CFrame.Position
	local night = TownClock.nightAmount(Lighting.ClockTime)
	local scale = (1 - night * (1 - Water.NightScale)) * (if PolishQuality.phone() then Water.PhoneScale else 1)
	for i = #pools, 1, -1 do
		local pool = pools[i]
		if not pool.part.Parent then
			poolOf[pool.part] = nil
			table.remove(pools, i)
		else
			-- distance to the surface's nearest edge, not its centre (the moat is long)
			local local3 = pool.part.CFrame:PointToObjectSpace(origin)
			local half = pool.part.Size / 2
			local nearest = Vector3.new(
				math.clamp(local3.X, -half.X, half.X),
				math.clamp(local3.Y, -half.Y, half.Y),
				math.clamp(local3.Z, -half.Z, half.Z)
			)
			local d = (local3 - nearest).Magnitude
			local rate = if low or d > Water.Range then 0 else pool.rate * scale
			if math.abs(pool.emitter.Rate - rate) > 0.05 then
				pool.emitter.Rate = rate
			end
		end
	end
end

function AmbientMotion.start()
	if not Sway.Enabled and not Water.Enabled then
		return
	end
	for _, delaySeconds in Sway.RescanSeconds do
		task.delay(delaySeconds, scan)
	end
	RunService.Heartbeat:Connect(swayStep)
	task.spawn(function()
		while true do
			task.wait(Water.CheckSeconds)
			waterStep()
		end
	end)
end

return AmbientMotion
