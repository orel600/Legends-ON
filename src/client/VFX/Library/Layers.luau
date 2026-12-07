--!strict
-- The layer drivers of the VFX library: one function per layer Kind (src/shared/VFXLibrary/Types.luau).
-- Each driver makes its instances when the layer starts and returns an Item; the runtime (VfxLibrary) calls
-- item.update(k, seconds) every render frame (k = 0..1 through the layer's life, so a live SetScale /
-- SetIntensity / Stop fade reaches the volumes at once) and item.destroy() when it is over.
-- Moving parts come from a small pool (no instance churn on phones). Emitted particles keep the colour and
-- size they were born with (Roblox can't change a live particle); everything else follows the handle.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Cfg = require(ReplicatedStorage.Shared.Config.VFXLibraryConfig)
local Types = require(ReplicatedStorage.Shared.VFXLibrary.Types)
local Budget = require(script.Parent.Budget)
local CameraNudge = require(script.Parent.Parent.Parent.CameraNudge)
local Settings = require(script.Parent.Parent.Parent.Settings)

export type Handle = {
	name: string,
	effect: Types.Effect,
	origin: CFrame, -- position; UpVector = the impact normal
	floor: Vector3?, -- the floor under the origin (nil over a void)
	floorColor: Color3?,
	scale: number,
	intensity: number,
	timeScale: number,
	palette: { [string]: Color3 },
	tier: number,
	tierScale: number,
	folder: Folder,
	anchor: Part, -- invisible anchored part: attachments for emitters, lights, sounds
	near: boolean, -- close enough to the camera for screen layers (post, shake)
	allowSound: boolean,
	allowShake: boolean,
	allowPost: boolean,
	fadeMul: number, -- 1 -> 0 while Stop fades it
	partsLeft: number, -- moving-part budget left for this effect
	rng: Random,
}

export type Item = {
	update: ((k: number, seconds: number) -> ())?,
	destroy: () -> (),
	recolor: (() -> ())?,
	linger: number?, -- seconds kept after its life (trails finishing)
}

type Driver = (h: Handle, layer: Types.Layer, life: number) -> Item?

local Layers = {}

-- MATH ------------------------------------------------------------------------------------------------------

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end
local function eo(k: number): number -- ease out (cubic)
	local u = 1 - clamp01(k)
	return 1 - u * u * u
end
local function ei(k: number): number
	local u = clamp01(k)
	return u * u
end

-- a unit vector at most `spread` degrees from `n`, using the handle's random
local function cone(h: Handle, n: Vector3, spread: number): Vector3
	local cosMax = math.cos(math.rad(math.clamp(spread, 0, 180)))
	local z = lerp(cosMax, 1, h.rng:NextNumber())
	local phi = h.rng:NextNumber() * math.pi * 2
	local r = math.sqrt(math.max(0, 1 - z * z))
	local basis = CFrame.lookAt(Vector3.zero, n)
	return basis:VectorToWorldSpace(Vector3.new(r * math.cos(phi), r * math.sin(phi), -z))
end

-- HELPERS ---------------------------------------------------------------------------------------------------

local function color(h: Handle, role: string?): Color3
	if role == "Floor" then
		-- dust / snow kicked up: the floor's own colour, lightened toward white
		return (h.floorColor or Color3.fromRGB(170, 170, 175)):Lerp(Color3.new(1, 1, 1), 0.45)
	end
	local c = h.palette[role or "Rim"]
	if c then
		return c
	elseif role == "Smoke" then
		return h.palette.Dark or Color3.new(0.1, 0.1, 0.12)
	elseif role == "Haze" then
		return (h.palette.Dark or Color3.new()):Lerp(h.palette.Rim or Color3.new(), 0.25)
	end
	return h.palette.Rim or Color3.new(1, 1, 1)
end

-- A transparency through the fade and the intensity (intensity < 1 makes the effect fainter).
local function vis(h: Handle, tr: number): number
	return 1 - (1 - clamp01(tr)) * h.fadeMul * math.min(1, h.intensity)
end

local function centre(h: Handle, offset: number?): Vector3
	return h.origin.Position + h.origin.UpVector * (offset or 0) * h.scale
end

-- (id, grid) for a texture name, through its Fallback while it is not uploaded.
function Layers.texture(name: string): (string, string?)
	local seen = 0
	local entry = Cfg.Textures[name]
	while entry and entry.Id == "" and entry.Fallback and seen < 4 do
		entry = Cfg.Textures[entry.Fallback]
		seen += 1
	end
	if not entry or entry.Id == "" then
		return "", nil
	end
	return entry.Id, entry.Grid
end

local function count(h: Handle, n: number?): number
	local base = n or 1
	if base <= 1 then
		return 1
	end
	return math.max(1, math.floor(base * h.tierScale * math.clamp(h.intensity, 0.5, 1.5) + 0.5))
end

-- PART POOL -------------------------------------------------------------------------------------------------

local pool: { [string]: { BasePart } } = {}
local POOL_KEEP = 96

local function makePart(kind: string): BasePart
	local part: BasePart = if kind == "Wedge" then Instance.new("WedgePart") else Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if kind == "Ball" and part:IsA("Part") then
		part.Shape = Enum.PartType.Ball
	elseif kind == "Spindle" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part.Name = "VfxLib_" .. kind
	return part
end

local function take(h: Handle, kind: string, role: string?, neon: boolean): BasePart?
	if h.partsLeft <= 0 then
		return nil
	end
	h.partsLeft -= 1
	local list = pool[kind]
	local part = if list and #list > 0 then table.remove(list) :: BasePart else makePart(kind)
	part.Color = color(h, role)
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Transparency = 1
	part.Parent = h.folder
	return part
end

local function give(part: BasePart, kind: string)
	part.Parent = nil
	local list = pool[kind]
	if not list then
		list = {}
		pool[kind] = list
	end
	if #list < POOL_KEEP and (part:IsA("Part") or part:IsA("WedgePart")) then
		for _, child in part:GetChildren() do
			if not child:IsA("SpecialMesh") then
				child:Destroy()
			end
		end
		table.insert(list, part)
	else
		part:Destroy()
	end
end

-- MESHES (same import rule as WarriorFX: flat mesh, thin axis -> normal, long axis -> Z) --------------------

type MeshAxes = { thin: number, long: number, ratio: number, turn: CFrame }
local meshTemplates: { [string]: MeshPart } = {}
local meshAxes: { [string]: MeshAxes } = {}

local function axesOf(size: Vector3): MeshAxes
	local d = { size.X, size.Y, size.Z }
	local thin = 1
	for k = 2, 3 do
		if d[k] < d[thin] then
			thin = k
		end
	end
	local a, b = thin % 3 + 1, (thin + 1) % 3 + 1
	local long, other = if d[a] >= d[b] then a else b, if d[a] >= d[b] then b else a
	local image: { Vector3 } = {}
	image[thin], image[long], image[other] = Vector3.yAxis, Vector3.zAxis, Vector3.xAxis
	if image[1]:Cross(image[2]):Dot(image[3]) < 0 then
		image[other] = -Vector3.xAxis
	end
	return {
		thin = thin,
		long = long,
		ratio = if d[long] > 0 then d[other] / d[long] else 1,
		turn = CFrame.fromMatrix(Vector3.zero, image[1], image[2], image[3]),
	}
end

local function meshSize(axes: MeshAxes, length: number): Vector3
	local d = { 0, 0, 0 }
	local other = 6 - axes.thin - axes.long
	d[axes.thin] = Cfg.MeshThickness
	d[axes.long] = math.max(0.05, length)
	d[other] = math.max(0.05, length * axes.ratio)
	return Vector3.new(d[1], d[2], d[3])
end

-- Makes the mesh templates once (client); a missing mesh makes its layers use the plate fallback.
function Layers.loadMeshes()
	for name, entry in Cfg.Meshes do
		if meshTemplates[name] then
			continue
		end
		local ok, made = pcall(function(): any
			return (AssetService :: any):CreateMeshPartAsync(entry.Id, {
				RenderFidelity = Enum.RenderFidelity.Precise,
				CollisionFidelity = Enum.CollisionFidelity.Box,
			})
		end)
		if ok and typeof(made) == "Instance" and made:IsA("MeshPart") then
			made.Anchored = true
			made.CanCollide = false
			made.CanQuery = false
			made.CanTouch = false
			made.CastShadow = false
			made.Name = "VfxLibMesh_" .. name
			meshTemplates[name] = made
			meshAxes[name] = axesOf(made.MeshSize)
		elseif RunService:IsStudio() then
			warn(`[VfxLibrary] mesh {name} not made ({made}); its layers use the flat plate`)
		end
	end
end

-- A flat textured plate (Part with a Decal on its top face): the fallback ring / crack and the camera ring.
local function plate(h: Handle, textureName: string, role: string?): (BasePart?, Decal?)
	local id = Layers.texture(textureName)
	local part = take(h, "Plate", role, false)
	if not part or id == "" then
		return part, nil
	end
	local decal = Instance.new("Decal")
	decal.Texture = id
	decal.Face = Enum.NormalId.Top
	decal.Color3 = color(h, role)
	decal.Parent = part
	return part, decal
end

-- Ground plane at the effect: on the floor when there is one (+Y up), else the plane of the normal.
local function groundFrame(h: Handle): CFrame
	local yaw = CFrame.Angles(0, h.rng:NextNumber() * math.pi * 2, 0)
	if h.floor and h.origin.UpVector.Y > 0.7 then
		return CFrame.new(h.floor + Vector3.yAxis * 0.07) * yaw
	end
	local up = h.origin.UpVector
	local right = up:Cross(if math.abs(up.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis).Unit
	return CFrame.fromMatrix(h.origin.Position, right, up) * yaw
end

-- DRIVERS ---------------------------------------------------------------------------------------------------

local drivers: { [string]: Driver } = {}

type Bolt = { atts: { Attachment }, outer: { Beam }, inner: { Beam }, dir: Vector3, len: number, offs: { Vector3 } }

-- (1)/(2) ParticleEmitter burst; also the Flash (one camera-facing particle that pops and fades).
local function emitter(h: Handle, L: Types.Layer, life: number, flash: boolean): Item?
	local id, grid = Layers.texture(L.Texture or (if flash then "Glow" else "Spark"))
	if id == "" then
		return nil
	end
	local att = Instance.new("Attachment")
	att.Parent = h.anchor
	local at = centre(h, L.Offset)
	if L.Ground and h.floor and h.origin.UpVector.Y > 0.7 then
		at = h.floor + Vector3.yAxis * 0.2
	end
	att.WorldCFrame = CFrame.new(at) * (h.origin - h.origin.Position)
	local e = Instance.new("ParticleEmitter")
	if L.Disc then
		-- a flat ring of particles flying outward along the floor plane (sample: pring)
		e.Shape = Enum.ParticleEmitterShape.Disc
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		e.ShapePartial = 1
	end
	e.Enabled = false
	e.Rate = 0
	e.Texture = id
	if grid then
		e.FlipbookLayout = if grid == "8x8"
			then Enum.ParticleFlipbookLayout.Grid8x8
			else Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	e.Lifetime = if flash or (L.Count or 1) <= 1 then NumberRange.new(life) else NumberRange.new(life * 0.7, life)
	local s = h.scale
	local hold = clamp01((L.Hold or 0) / life)
	if flash then
		local a, b = (L.From or 2) * s, (L.To or 10) * s
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, a),
			NumberSequenceKeypoint.new(0.35, b),
			NumberSequenceKeypoint.new(1, b * 1.08),
		})
	else
		local a = (L.Size or 1) * s
		local b = (L.Size2 or L.Size or 1) * s
		e.Size = NumberSequence.new(a, b)
	end
	local t0 = vis(h, L.Fade0 or 0)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, t0),
		NumberSequenceKeypoint.new(math.max(0.001, hold), t0),
		NumberSequenceKeypoint.new(1, 1),
	})
	local function paint()
		e.Color = ColorSequence.new(color(h, L.Role), color(h, L.Role2 or L.Role))
	end
	paint()
	e.LightEmission = L.Emission or (if flash then 1 else 0)
	e.LightInfluence = 0
	e.Brightness = math.max(1, h.intensity)
	e.ZOffset = if flash then 2 else 0
	local speed = (L.Speed or 0) * s
	local speed2 = (L.Speed2 or L.Speed or 0) * s
	e.Speed = NumberRange.new(math.min(speed, speed2), math.max(speed, speed2))
	e.SpreadAngle = Vector2.new(L.Spread or 0, L.Spread or 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Drag = L.Drag or 0
	e.Acceleration = Vector3.new(0, -(L.Gravity or 0) * s, 0)
	e.Rotation = NumberRange.new(0, 360)
	local spin = L.Spin or (if flash then 0 else 60)
	e.RotSpeed = NumberRange.new(-spin, spin)
	if L.Face == "Velocity" then
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
	end
	e.Parent = att
	local n = count(h, L.Count)
	e:Emit(n)
	Budget.addParticles(n, life)
	return {
		destroy = function()
			att:Destroy()
		end,
		recolor = paint,
	}
end

drivers.Burst = function(h, L, life)
	return emitter(h, L, life, false)
end
drivers.Flash = function(h, L, life)
	return emitter(h, L, life, true)
end

-- (4) the main burst volume: a black core inside a neon rim shell, with a white-hot heart that pops first.
drivers.Shell = function(h, L, _life)
	local outer = take(h, "Ball", L.Role, true)
	local inner = take(h, "Ball", L.Role2 or "Dark", false)
	local hot = take(h, "Ball", "Core", true)
	return {
		update = function(k)
			local c = centre(h, L.Offset)
			local r = lerp(L.From or 1, L.To or 8, eo(k)) * h.scale
			if outer then
				outer.Color = color(h, L.Role)
				outer.Size = Vector3.one * r
				outer.CFrame = CFrame.new(c)
				outer.Transparency = vis(h, if k < 0.3 then 0.5 else lerp(0.5, 1, (k - 0.3) / 0.7)) -- (0.3 hid the hero)
			end
			if inner then
				-- the black core: holds, then collapses inside the rim (anime "implode in the blast")
				local ri = r * 0.74 * (if k < 0.25 then 1 else math.max(0, 1 - (k - 0.25) / 0.4))
				inner.Color = color(h, L.Role2 or "Dark")
				inner.Size = Vector3.one * math.max(0.05, ri)
				inner.CFrame = CFrame.new(c)
				inner.Transparency = if ri < 0.08 then 1 else vis(h, 0)
			end
			if hot then
				local rh = r * 0.35 * (1 - clamp01(k / 0.18))
				hot.Color = color(h, "Core")
				hot.Size = Vector3.one * math.max(0.05, rh)
				hot.CFrame = CFrame.new(c)
				hot.Transparency = if rh < 0.08 then 1 else vis(h, 0)
			end
		end,
		destroy = function()
			for _, p in { outer, inner, hot } do
				if p then
					give(p, "Ball")
				end
			end
		end,
	}
end

-- (4) a shockwave ring: Face "Ground" = flat on the floor (the mesh, else a textured plate), "Camera" =
-- a plate turned to the viewer (the air ring). Grows ease-out, thins away.
drivers.Ring = function(h, L, _life)
	local camera = workspace.CurrentCamera
	local faceCamera = L.Face == "Camera"
	local base = groundFrame(h)
	local mesh: MeshPart? = nil
	local axes = if L.Mesh then meshAxes[L.Mesh] else nil
	local template = if L.Mesh then meshTemplates[L.Mesh] else nil
	if not faceCamera and template and axes and h.partsLeft > 0 then
		h.partsLeft -= 1
		local m = template:Clone()
		m.Name = "Ring_" .. (L.Role or "Rim") -- QA reads these by name (Ring_Rim, Ring_Dark)
		m.Material = if L.Role == "Dark" then Enum.Material.SmoothPlastic else Enum.Material.Neon
		m.Parent = h.folder
		mesh = m
	end
	local part, decal = nil, nil
	if not mesh then
		part, decal = plate(h, "ToonRing", L.Role)
		if part then
			part.Name = if faceCamera then "Ring_Air" else "Ring_" .. (L.Role or "Rim") .. "_Plate"
		end
	end
	local roll = h.rng:NextNumber() * 360
	return {
		update = function(k)
			local r = lerp(L.From or 2, L.To or 20, eo(k)) * h.scale
			local held = clamp01((k - (L.Hold or 0)) / math.max(0.05, 1 - (L.Hold or 0))) -- (Hold = the share of its life it stays solid)
			local tr = vis(h, lerp(0.05, 1, held ^ 1.6))
			if mesh and axes then
				mesh.Color = color(h, L.Role)
				mesh.Size = meshSize(axes, r)
				mesh.CFrame = base * axes.turn
				mesh.Transparency = tr
			elseif part then
				local frame = base
				if faceCamera and camera then
					local c = centre(h, L.Offset)
					-- the plate's Top face (the decal) turned to the camera
					frame = CFrame.lookAt(c, camera.CFrame.Position) * CFrame.Angles(math.rad(-90), math.rad(roll), 0)
				end
				part.Size = Vector3.new(r, 0.05, r)
				part.CFrame = frame
				if decal then
					decal.Color3 = color(h, if faceCamera and k > 0.3 then L.Role2 or L.Role else L.Role)
					decal.Transparency = tr
				end
			end
		end,
		destroy = function()
			if mesh then
				mesh:Destroy()
			end
			if part then
				give(part, "Plate")
			end
		end,
	}
end

-- (4) the anime spike burst: tapered 3D spindles radiating out of the impact, grow fast, snap back.
drivers.Spikes = function(h, L, _life)
	local n = count(h, L.Count)
	local spikes: { { part: BasePart, core: BasePart?, dir: Vector3, len: number } } = {}
	local up = h.origin.UpVector
	for _ = 1, n do
		local part = take(h, "Spindle", L.Role, true)
		if not part then
			break
		end
		local core = if h.tier >= 2 then take(h, "Spindle", L.Role2 or "Dark", false) else nil
		-- mostly sideways, a little up: reads from a top-down phone camera
		local side = cone(h, up, 180)
		local flatSide = side - up * side:Dot(up)
		flatSide = if flatSide.Magnitude > 0.01 then flatSide.Unit else h.origin.RightVector
		local dir = flatSide + up * h.rng:NextNumber(0.05, 0.7)
		local len = h.rng:NextNumber(0.6, 1.25)
		local camera = workspace.CurrentCamera
		if camera then
			-- a spike aimed at the camera reads as a bar across the screen: keep it short (QUINN 12-05 rule)
			local toCam = (camera.CFrame.Position - h.origin.Position).Unit
			if dir.Unit:Dot(toCam) > 0.45 then
				len *= 0.35
			end
		end
		table.insert(spikes, { part = part, core = core, dir = dir.Unit, len = len })
	end
	return {
		update = function(k)
			local c = centre(h, L.Offset)
			local grow = if k < 0.35 then eo(k / 0.35) else 1 - ei((k - 0.35) / 0.65)
			local t = (L.Thickness or 0.5) * h.scale * (1 - k * 0.5)
			local tr = vis(h, if k > 0.6 then (k - 0.6) / 0.4 else 0)
			for _, s in spikes do
				local len = math.max(0.1, (L.Size or 8) * h.scale * s.len * grow)
				local mid = c + s.dir * (len / 2 + 0.4 * h.scale)
				local cf = CFrame.lookAt(mid, mid + s.dir)
				s.part.Color = color(h, L.Role)
				s.part.Size = Vector3.new(t, t, len)
				s.part.CFrame = cf
				s.part.Transparency = tr
				if s.core then
					s.core.Color = color(h, L.Role2 or "Dark")
					s.core.Size = Vector3.new(t * 0.45, t * 0.45, len * 0.8)
					s.core.CFrame = cf
					s.core.Transparency = tr
				end
			end
		end,
		destroy = function()
			for _, s in spikes do
				give(s.part, "Spindle")
				if s.core then
					give(s.core, "Spindle")
				end
			end
		end,
	}
end

-- (3) energy trails: glowing motes thrown out on arcs, each pulling a Trail (white -> rim).
drivers.Streaks = function(h, L, _life)
	local n = count(h, L.Count)
	local up = h.origin.UpVector
	local trailLife = 0.18
	local motes: { { part: BasePart, trail: Trail, v: Vector3 } } = {}
	local start = centre(h, L.Offset)
	for _ = 1, n do
		local part = take(h, "Ball", L.Role, true)
		if not part then
			break
		end
		local w = (L.Thickness or 0.5) * h.scale
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, w / 2, 0)
		a0.Parent = part
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -w / 2, 0)
		a1.Parent = part
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Lifetime = trailLife
		trail.FaceCamera = true
		trail.LightEmission = 1
		trail.LightInfluence = 0
		trail.Color = ColorSequence.new(color(h, L.Role), color(h, L.Role2 or L.Role))
		trail.Transparency = NumberSequence.new(0, 1)
		trail.WidthScale = NumberSequence.new(1, 0.1)
		trail.Parent = part
		part.Size = Vector3.one * w
		part.CFrame = CFrame.new(start)
		local v = cone(h, up, L.Spread or 70) * (L.Speed or 40) * h.scale * h.rng:NextNumber(0.7, 1.2)
		table.insert(motes, { part = part, trail = trail, v = v })
	end
	return {
		linger = trailLife,
		update = function(k, seconds)
			local g = Vector3.new(0, -(L.Gravity or 30) * h.scale, 0)
			local camera = workspace.CurrentCamera
			for _, m in motes do
				local p = start + m.v * seconds + g * (0.5 * seconds * seconds)
				local near = camera ~= nil and (camera.CFrame.Position - p).Magnitude < 6
				m.part.CFrame = CFrame.new(p)
				m.part.Transparency = if near then 1 else vis(h, if k > 0.8 then 1 else 0)
				m.trail.Enabled = not near and k < 0.85 and h.fadeMul > 0.05
			end
		end,
		recolor = function()
			for _, m in motes do
				m.part.Color = color(h, L.Role)
				m.trail.Color = ColorSequence.new(color(h, L.Role), color(h, L.Role2 or L.Role))
			end
		end,
		destroy = function()
			for _, m in motes do
				give(m.part, "Ball")
			end
		end,
	}
end

-- (3) jagged lightning bolts: chains of Beams between jittering joints, shooting out along the floor (and a
-- few rising), re-jagged every few frames so they crackle; a wide rim beam with a white-hot core beam.
drivers.Bolts = function(h, L, _life)
	local n = count(h, L.Count)
	local segs = math.max(2, L.Segments or 6)
	local up = h.origin.UpVector
	local JITTER_SECONDS = 0.045
	local bolts: { Bolt } = {}
	local function beam(a0: Attachment, a1: Attachment, role: string?): Beam
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.FaceCamera = true
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Segments = 1
		b.Color = ColorSequence.new(color(h, role))
		b.Parent = h.anchor
		return b
	end
	for i = 1, n do
		local side = cone(h, up, 180)
		local flatSide = side - up * side:Dot(up)
		flatSide = if flatSide.Magnitude > 0.01 then flatSide.Unit else h.origin.RightVector
		-- most bolts run along the floor; every third one climbs
		local rise = if i % 3 == 0 then h.rng:NextNumber(0.5, 1.1) else h.rng:NextNumber(0, 0.15)
		local bolt: Bolt = {
			atts = {},
			outer = {},
			inner = {},
			dir = if L.Sky then -up else (flatSide + up * rise).Unit,
			len = if L.Sky then 1 else h.rng:NextNumber(0.7, 1.25),
			offs = {},
		}
		for j = 0, segs do
			local a = Instance.new("Attachment")
			a.Parent = h.anchor
			bolt.atts[j + 1] = a
			bolt.offs[j + 1] = Vector3.zero
		end
		for j = 1, segs do
			bolt.outer[j] = beam(bolt.atts[j], bolt.atts[j + 1], L.Role)
			bolt.inner[j] = beam(bolt.atts[j], bolt.atts[j + 1], L.Role2 or "Core")
			bolt.inner[j].ZOffset = 0.1
		end
		table.insert(bolts, bolt)
	end
	local nextJitter = 0
	local function jitter()
		for _, b in bolts do
			local perpA = b.dir:Cross(up)
			perpA = if perpA.Magnitude > 0.01 then perpA.Unit else h.origin.RightVector
			local perpB = b.dir:Cross(perpA).Unit
			for j = 0, segs do
				local edge = if j == 0 or j == segs then 0.25 else 1
				b.offs[j + 1] = (perpA * h.rng:NextNumber(-1, 1) + perpB * h.rng:NextNumber(-0.5, 0.5)) * 0.13 * edge
			end
		end
	end
	local base = (if h.floor and up.Y > 0.7 then h.floor + Vector3.yAxis * 0.4 else centre(h, 0.4))
	if L.Sky then
		base = centre(h, 1) + up * (L.Size or 11) * h.scale -- the bolt starts high above and runs down onto the hit
	end
	return {
		update = function(k, seconds)
			if seconds >= nextJitter then
				nextJitter = seconds + JITTER_SECONDS
				jitter()
			end
			local grow = if L.Sky then 1 else eo(k / 0.18)
			local flicker = if h.rng:NextNumber() < 0.18 then 0.6 else 0
			local tr = vis(h, math.max(flicker, if k > 0.45 then (k - 0.45) / 0.55 else 0))
			local w = (L.Thickness or 0.6) * h.scale * (1 - 0.5 * k)
			for _, b in bolts do
				local len = (L.Size or 14) * h.scale * b.len * grow
				for j = 0, segs do
					local along = b.dir * len * (j / segs)
					b.atts[j + 1].WorldPosition = base + along + b.offs[j + 1] * len
				end
				for j = 1, segs do
					local o, c = b.outer[j], b.inner[j]
					o.Width0, o.Width1 = w, w * 0.8
					c.Width0, c.Width1 = w * 0.35, w * 0.28
					o.Transparency = NumberSequence.new(tr)
					c.Transparency = NumberSequence.new(tr)
				end
			end
		end,
		recolor = function()
			for _, b in bolts do
				for j = 1, segs do
					b.outer[j].Color = ColorSequence.new(color(h, L.Role))
					b.inner[j].Color = ColorSequence.new(color(h, L.Role2 or "Core"))
				end
			end
		end,
		destroy = function()
			for _, b in bolts do
				for _, a in b.atts do
					a:Destroy() -- (its beams go with the anchor's cleanup; destroyed here too)
				end
				for j = 1, segs do
					b.outer[j]:Destroy()
					b.inner[j]:Destroy()
				end
			end
		end,
	}
end

-- (4) impact debris: floor chunks on ballistic arcs, stop where they land, sink and fade at the end.
drivers.Debris = function(h, L, _life)
	local n = count(h, L.Count)
	local up = h.origin.UpVector
	local floorY = if h.floor then h.floor.Y else h.origin.Position.Y - 2
	local start = (h.floor or h.origin.Position) + Vector3.yAxis * 0.4
	local rock = if L.Tint
		then color(h, L.Tint):Lerp(Color3.fromRGB(70, 76, 86), 0.55) -- gunmetal: the role's dark, lifted to read
		elseif h.floorColor then h.floorColor:Lerp(color(h, L.Role), 0.35)
		else color(h, L.Role)
	-- QUINN 12-05: a big chunk flew into a camera 14 studs away and covered the frame. Chunks now fly up
	-- and outward AWAY from the camera (never into its half of the floor), stay low and short, and any
	-- chunk that still comes within CameraClear studs of the camera is hidden.
	local camera = workspace.CurrentCamera
	local toCam = if camera then camera.CFrame.Position - start else Vector3.zero
	toCam = Vector3.new(toCam.X, 0, toCam.Z)
	toCam = if toCam.Magnitude > 0.01 then toCam.Unit else Vector3.zero
	local clear = (L.Range or 6) -- CameraClear, studs
	local chunks: { { part: BasePart, v: Vector3, w: Vector3, half: number } } = {}
	for _ = 1, n do
		local part = take(h, "Wedge", L.Role, false)
		if not part then
			break
		end
		-- wedge shards, long and thin (DANA E6: cubes read cheap)
		local size = h.rng:NextNumber(L.Size or 0.4, L.Size2 or 0.9) * h.scale
		part.Size = Vector3.new(size * 0.45, size * h.rng:NextNumber(0.5, 0.8), size * h.rng:NextNumber(1.1, 1.6))
		part.Material = Enum.Material.Metal
		part.Color = rock
		local side = cone(h, up, 180)
		side = (side - Vector3.yAxis * side.Y)
		side = if side.Magnitude > 0.01 then side.Unit else -toCam
		-- mirror any direction that heads toward the camera's side, then push it a little further away
		local d = side:Dot(toCam)
		if d > -0.2 then
			side = side - toCam * (d + 0.6)
			side = if side.Magnitude > 0.01 then side.Unit else -toCam
		end
		local speed = h.rng:NextNumber(L.Speed or 16, L.Speed2 or 24) * h.scale
		local v = side * speed * 0.35 + Vector3.yAxis * speed * h.rng:NextNumber(0.8, 1.15)
		local w = Vector3.new(h.rng:NextNumber(-12, 12), h.rng:NextNumber(-12, 12), h.rng:NextNumber(-12, 12))
		table.insert(chunks, { part = part, v = v, w = w, half = part.Size.Y / 2 })
	end
	local g = 110
	return {
		update = function(k, seconds)
			local camPos = if camera then camera.CFrame.Position else nil
			for _, c in chunks do
				-- landing time of p.y = start.y + v.y t - g t^2 / 2 on the floor
				local dy = start.Y - (floorY + c.half)
				local land = (c.v.Y + math.sqrt(math.max(0, c.v.Y * c.v.Y + 2 * g * dy))) / g
				local t = math.min(seconds, land)
				local p = start + c.v * t + Vector3.new(0, -0.5 * g * t * t, 0)
				local sink = if k > 0.7 then (k - 0.7) / 0.3 * c.half * 2 else 0
				c.part.CFrame = CFrame.new(p - Vector3.yAxis * sink) * CFrame.Angles(c.w.X * t, c.w.Y * t, c.w.Z * t)
				local near = camPos ~= nil and (camPos - p).Magnitude < clear
				c.part.Transparency = if near then 1 else vis(h, if k > 0.75 then (k - 0.75) / 0.25 else 0)
			end
		end,
		destroy = function()
			for _, c in chunks do
				give(c.part, "Wedge")
			end
		end,
	}
end

-- (4) a flat mesh left on the floor (crack / scorch): grows a little, holds, fades.
drivers.Decal = function(h, L, life)
	local template = if L.Mesh then meshTemplates[L.Mesh] else nil
	local axes = if L.Mesh then meshAxes[L.Mesh] else nil
	if not template or not axes or not h.floor or h.partsLeft <= 0 then
		return nil
	end
	h.partsLeft -= 1
	local base = groundFrame(h)
	local m = template:Clone()
	m.Material = Enum.Material.Neon
	m.Parent = h.folder
	local hold = clamp01((L.Hold or 0) / life)
	return {
		update = function(k)
			local size = (L.Size or 12) * h.scale * lerp(0.85, 1, eo(k / 0.2))
			-- the crack glows in the rim colour first, then cools to the dark role
			m.Color = color(h, L.Role):Lerp(color(h, L.Role2 or "Dark"), clamp01(k / math.max(0.05, hold)))
			m.Material = if k < hold then Enum.Material.Neon else Enum.Material.SmoothPlastic
			m.Size = meshSize(axes, size)
			m.CFrame = base * axes.turn
			m.Transparency = vis(h, if k > hold then eo((k - hold) / (1 - hold)) else 0) -- mostly gone halfway
		end,
		destroy = function()
			m:Destroy()
		end,
	}
end

-- (5) one PointLight pulse (global light budget).
drivers.Light = function(h, L, _life)
	local release = Budget.takeLight()
	if not release or h.tier < 2 and Budget.isPhone() then
		if release then
			release()
		end
		return nil
	end
	local att = Instance.new("Attachment")
	att.Parent = h.anchor
	att.WorldPosition = centre(h, 2)
	local light = Instance.new("PointLight")
	light.Range = (L.Range or 16) * h.scale
	light.Shadows = false
	light.Parent = att
	return {
		update = function(k)
			light.Color = color(h, L.Role)
			light.Brightness = (L.Brightness or 3) * h.intensity * h.fadeMul * (1 - k) ^ 2
		end,
		destroy = function()
			att:Destroy()
			release()
		end,
	}
end

-- (5) post: a local grade pulse (brighter, more contrast) and the neon toon invert frame(s), near only.
-- The storm pillar (sample: E.pillar): a tall neon column on the floor that widens and fades.
drivers.Pillar = function(h, L, _life)
	local column = Instance.new("Part")
	column.Name = "Pillar"
	column.Anchored, column.CanCollide, column.CanQuery, column.CanTouch = true, false, false, false
	column.Shape = Enum.PartType.Cylinder
	column.Material = Enum.Material.Neon
	column.CastShadow = false
	column.Parent = h.folder
	local base = if h.floor and h.origin.UpVector.Y > 0.7 then h.floor else centre(h, 0)
	return {
		update = function(k)
			local height = (L.Height or 12) * h.scale
			local r = lerp(L.From or 0.7, L.To or 1.2, k) * h.scale
			column.Color = color(h, L.Role)
			column.Size = Vector3.new(height, r * 2, r * 2)
			column.CFrame = CFrame.new(base + Vector3.yAxis * height / 2) * CFrame.Angles(0, 0, math.pi / 2)
			column.Transparency = vis(h, 1 - 0.18 * (1 - k))
		end,
		destroy = function()
			column:Destroy()
		end,
	}
end

drivers.Post = function(h, L, _life)
	local camera = workspace.CurrentCamera
	if not h.near or not h.allowPost or not camera then
		return nil
	end
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "VfxLibGrade"
	grade.Parent = camera
	local invert: ColorCorrectionEffect? = nil
	local invertSeconds = 0
	local spec = Cfg.Post.Invert
	if (L.Frames or 0) > 0 and spec and Budget.takeInvert() then
		local e = Instance.new("ColorCorrectionEffect")
		e.Name = "VfxLibInvert"
		e.Brightness = spec.Brightness
		e.Contrast = spec.Contrast
		e.Saturation = spec.Saturation
		e.Parent = camera
		invert = e
		invertSeconds = (L.Frames or 1) / spec.Fps
	end
	return {
		update = function(k, seconds)
			local s = (L.Strength or 1) * math.min(1.5, h.intensity) * h.fadeMul * (1 - eo(k))
			grade.Brightness = Cfg.Post.GradeBrightness * s
			grade.Contrast = Cfg.Post.GradeContrast * s
			grade.Saturation = Cfg.Post.GradeSaturation * s
			if L.Sat then
				-- desaturate after the flash: holds, then recovers (sample: sat 1 - .45 until 1.6, back by 2.2)
				grade.Saturation = L.Sat * (1 - clamp01((k - 0.45) / 0.55)) * h.fadeMul
			end
			grade.TintColor = Color3.new(1, 1, 1):Lerp(color(h, "Rim"), 0.25 * s)
			if invert and seconds >= invertSeconds then
				invert:Destroy()
				invert = nil
			end
		end,
		destroy = function()
			grade:Destroy()
			if invert then
				invert:Destroy()
			end
		end,
	}
end

-- A 3D sound at the effect.
drivers.Sound = function(h, L, _life)
	local id = if L.Sound then Cfg.Sounds[L.Sound] else nil
	if not h.allowSound or not id or id == "" then
		return nil
	end
	-- The sound lives outside the effect's folder and removes itself when it ends, so a long tail
	-- does not keep the effect alive (QUINN 12-05: the folder lived 2.0 s because of the sound).
	local holder = Instance.new("Part")
	holder.Name = "VfxLibSound"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.Position = centre(h, 1)
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = (L.Volume or 0.8) * math.min(1.3, h.intensity)
	sound.PlaybackSpeed = h.rng:NextNumber(0.96, 1.04) / math.max(0.5, h.scale ^ 0.15)
	sound.RollOffMaxDistance = 140
	sound.RollOffMinDistance = 12
	sound.Parent = holder
	holder.Parent = workspace.Terrain
	sound.Ended:Once(function()
		holder:Destroy()
	end)
	task.delay(L.Life, function() -- safety: a sound that never loads or never ends
		if holder.Parent then
			holder:Destroy()
		end
	end)
	sound:Play()
	return {
		linger = -L.Life, -- the item ends at once; the sound plays out on its own
		destroy = function() end,
	}
end

-- Camera shake on this screen (respects the player's shake setting), near only.
drivers.Shake = function(h, L, _life)
	if not h.near or not h.allowShake or not Settings.get().Shake then
		return nil
	end
	local seed = h.rng:NextNumber() * 100
	return {
		update = function(k, seconds)
			local a = math.rad(0.9) * (L.Strength or 1) * math.min(1.5, h.intensity) * h.fadeMul * (1 - k) ^ 2
			CameraNudge.add(CFrame.Angles(math.sin(seconds * 83 + seed) * a, math.sin(seconds * 67 + seed * 2) * a, 0))
		end,
		destroy = function() end,
	}
end

-- Starts one layer; nil = skipped (budget, missing asset, not near).
function Layers.start(h: Handle, layer: Types.Layer, life: number): Item?
	local driver = drivers[layer.Kind]
	if not driver then
		if RunService:IsStudio() then
			warn(`[VfxLibrary] {h.name}: unknown layer kind {layer.Kind}`)
		end
		return nil
	end
	return driver(h, layer, life)
end

return Layers
