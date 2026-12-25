--!strict
-- Builds the Stormrend sword (welded Parts, Neon, PointLights, particles, trail; built-in rbxasset
-- textures only) into ServerStorage.Models.Weapons.Stormrend at server start, so the normal weapon
-- path (ModelSwapConfig.WeaponAttach, KitVisuals) puts it in the warrior's hand. An imported model of
-- the same name (ARI, later) wins: nothing is built then.
-- Geometry ported from the installer's part-builder (design space: Y up the blade, grip centre at
-- GRIP_Y); its scripts, remote, damage, Tool and Bloom were NOT ported.
-- The Handle (invisible, at the grip) is the PrimaryPart and the pivot; every other part is welded
-- to it, so the whole sword can swing on one joint.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local StormrendConfig = require(ReplicatedStorage.Shared.Config.StormrendConfig)
local WarriorFXConfig = require(ReplicatedStorage.Shared.Config.WarriorFXConfig)

local StormrendBuilder = {}

local AssetService = game:GetService("AssetService")
local HeroSurface = require(script.Parent.HeroSurface)

-- The Greatsword mesh (StormrendConfig.Forged) over the hidden built parts, welded to the Handle.
local function forge(model: Model, handle: BasePart)
	local spec = StormrendConfig.Forged
	if not spec.Enabled then
		return
	end
	local ok, part = pcall(function()
		return AssetService:CreateMeshPartAsync((Content :: any).fromUri(`rbxassetid://{spec.MeshId}`))
	end)
	if not ok or not part then
		warn(`[StormrendBuilder] Greatsword mesh {spec.MeshId} did not load ({part}): the built look stays`)
		return
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= handle then
			d.Transparency = 1
		end
	end
	local blade = part :: MeshPart
	blade.Name = "ForgedBlade"
	blade.Size = spec.Size
	blade.CFrame = handle.CFrame * CFrame.new(0, spec.CentreAboveGrip, 0)
	blade.CanCollide = false
	blade.CanTouch = false
	blade.CanQuery = false
	blade.Massless = true
	local surface = HeroSurface.template(spec.Surface)
	if surface then
		surface:Clone().Parent = blade
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = blade
	weld.Parent = blade
	blade.Parent = model
	-- v5: the VFX hooks sit on the new mesh (blade-local studs -> handle space: + CentreAboveGrip).
	local up = Vector3.new(0, spec.CentreAboveGrip, 0)
	if spec.Hooks then
		for name, pos in spec.Hooks do
			local a = handle:FindFirstChild(name)
			if a and a:IsA("Attachment") then
				a.Position = pos + up
			end
		end
	end
	if spec.ArcPath then
		for _, child in handle:GetChildren() do
			if child:IsA("Attachment") and string.sub(child.Name, 1, 8) == "ArcPoint" then
				child:Destroy()
			end
		end
		for i, p in spec.ArcPath do
			local a = Instance.new("Attachment")
			a.Name = string.format("ArcPoint%02d", i)
			a.Position = Vector3.new(p[1], p[2], 0) + up
			a.Parent = handle
		end
	end
end

local GRIP_Y = 1.38 -- design-space Y of the grip centre (the Handle origin)
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local MAT = Enum.Material
local CYL = Enum.PartType.Cylinder
local BALL = Enum.PartType.Ball
local UP = CFrame.Angles(0, 0, math.rad(90)) -- cylinders run along X: stand them on Y

local function NS(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

function StormrendBuilder.build(scale: number): Model
	local COL = StormrendConfig.Colors
	local model = Instance.new("Model")
	model.Name = StormrendConfig.ModelName

	local function v(x: number, y: number, z: number?): Vector3
		return Vector3.new(x, y - GRIP_Y, z or 0) * scale
	end
	local function at(x: number, y: number, z: number?): CFrame
		return CFrame.new(v(x, y, z))
	end

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.24, 1.16, 0.24) * scale
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CanQuery = false
	handle.Massless = true
	handle.CFrame = CFrame.identity
	handle.Parent = model
	model.PrimaryPart = handle

	local function mk(
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		mat: Enum.Material,
		shape: Enum.PartType?
	): Part
		local p = Instance.new("Part")
		if shape then
			p.Shape = shape
		end
		p.Name = name
		p.Size = size * scale
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if mat == MAT.Neon then
			p.CastShadow = false
		end
		p.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = handle
		w.Part1 = p
		w.Parent = p
		return p
	end

	-- A box from point a to b in the blade plane; `off` shifts it along the outward normal.
	local function strip(
		name: string,
		a: { number },
		b: { number },
		width: number,
		depth: number,
		z: number,
		color: Color3,
		mat: Enum.Material,
		off: number?,
		ext: number?
	): Part
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local len = math.sqrt(dx * dx + dy * dy)
		local nx, ny = dy / len, -dx / len
		local o = off or 0
		local mx, my = (a[1] + b[1]) / 2 + nx * o, (a[2] + b[2]) / 2 + ny * o
		return mk(
			name,
			Vector3.new(len + (ext or 0), width, depth),
			at(mx, my, z) * CFrame.Angles(0, 0, math.atan2(dy, dx)),
			color,
			mat
		)
	end

	-- Pommel
	mk(
		"PommelSpike",
		Vector3.new(0.17, 0.17, 0.17),
		at(0, 0.14) * CFrame.Angles(0, math.rad(45), math.rad(45)), -- GLB (ARI 17.11)
		COL.Hilt,
		MAT.Metal
	)
	mk("PommelBase", Vector3.new(0.06, 0.26, 0.26), at(0, 0.28) * UP, COL.Hilt, MAT.Metal, CYL)
	local pommelCore = mk("PommelCore", Vector3.new(0.38, 0.38, 0.38), at(0, 0.48), COL.Core, MAT.Neon, BALL)
	for i = 0, 3 do
		local a = math.rad(45 + 90 * i)
		mk(
			`PommelProng{i}`,
			Vector3.new(0.06, 0.46, 0.06),
			at(math.cos(a) * 0.18, 0.48, math.sin(a) * 0.18),
			COL.Hilt,
			MAT.Metal
		)
	end
	mk("PommelCap", Vector3.new(0.14, 0.30, 0.30), at(0, 0.73) * UP, COL.Hilt, MAT.Metal, CYL)

	-- Grip
	mk("Grip", Vector3.new(1.16, 0.24, 0.24), at(0, 1.38) * UP, COL.Leather, MAT.Fabric, CYL)
	for i, y in { 1.0, 1.2, 1.4, 1.6, 1.8 } do
		mk(`GripWrap{i}`, Vector3.new(0.05, 0.27, 0.27), at(0, y) * UP, COL.Hilt, MAT.Metal, CYL)
	end

	-- Crossguard
	mk("GuardCenter", Vector3.new(0.64, 0.42, 0.28), at(0, 2.18), COL.Hilt, MAT.Metal)
	for _, s in { 1, -1 } do
		local side = if s > 0 then "R" else "L"
		-- GLB fidelity (ARI 17.11): wing A path / width, 0.28-deep wings, 0.30-deep inlays.
		strip(`GuardWingA_{side}`, { 0.26 * s, 2.17 }, { 0.88 * s, 2.22 }, 0.32, 0.28, 0, COL.Hilt, MAT.Metal)
		strip(`GuardWingB_{side}`, { 0.84 * s, 2.20 }, { 1.14 * s, 2.62 }, 0.16, 0.28, 0, COL.Hilt, MAT.Metal, 0, 0.04)
		strip(`GuardInlayA_{side}`, { 0.32 * s, 2.13 }, { 0.86 * s, 2.24 }, 0.05, 0.30, 0, COL.Core, MAT.Neon)
		strip(`GuardInlayB_{side}`, { 0.86 * s, 2.25 }, { 1.08 * s, 2.54 }, 0.05, 0.30, 0, COL.Core, MAT.Neon, 0, 0.03)
	end
	-- Gem socket (GLB): two octagon rings (8 boxes each) around the gem, front and back.
	local socketRadius = 0.228
	for _, z in { 0.15, -0.15 } do
		for i = 0, 7 do
			local angle = math.rad(45 * i)
			mk(
				`GuardGemSocket{if z > 0 then "F" else "B"}{i}`,
				Vector3.new(0.19, 0.056, 0.056),
				at(math.cos(angle) * socketRadius, 2.18 + math.sin(angle) * socketRadius, z)
					* CFrame.Angles(0, 0, angle + math.rad(90)),
				COL.Hilt,
				MAT.Metal
			)
		end
	end
	local diamond = CFrame.Angles(0, 0, math.rad(45))
	mk("GuardGem", Vector3.new(0.24, 0.24, 0.42), at(0, 2.18) * diamond, COL.Core, MAT.Neon)

	-- Blade: the outline (right edge up, left edge down), edges, glowing rims, fullers.
	local R = {
		{ 0.29, 2.38 }, -- GLB base point
		{ 0.34, 2.95 },
		{ 0.25, 3.20 },
		{ 0.38, 3.70 },
		{ 0.29, 3.95 },
		{ 0.40, 4.50 },
		{ 0.22, 5.15 },
		{ 0, 5.70 },
	}
	local L = {
		{ -0.29, 2.38 }, -- GLB base point
		{ -0.30, 2.75 },
		{ -0.38, 3.30 },
		{ -0.27, 3.55 },
		{ -0.39, 4.15 },
		{ -0.30, 4.40 },
		{ -0.34, 4.75 },
		{ -0.16, 5.30 },
		{ 0, 5.70 },
	}
	local O: { { number } } = {}
	for _, p in R do
		table.insert(O, p)
	end
	for i = #L - 1, 1, -1 do
		table.insert(O, L[i])
	end
	mk("BladeSpine", Vector3.new(0.44, 2.50, 0.17), at(0, 3.65), COL.Steel, MAT.Metal)
	mk("BladeSpineTip", Vector3.new(0.20, 0.55, 0.17), at(0, 5.175), COL.Steel, MAT.Metal)
	for i = 1, #O - 1 do
		local a, b = O[i], O[i + 1]
		local tipSeg = a[2] == 5.70 or b[2] == 5.70
		local w = if tipSeg then 0.09 else 0.24
		strip(`BladeEdge{i}`, a, b, w, 0.15, 0, COL.Steel, MAT.Metal, -w / 2)
	end
	-- Edge glow on the GLB's own glow outline (ARI 17.11): ~0.09 outside the steel, tip at 5.942
	-- (0.24 past the steel tip). Strips 0.10 wide, offset -0.05 (inward), 0.07 deep.
	local GR = {
		{ 0.349, 2.31 },
		{ 0.432, 2.96 },
		{ 0.344, 3.204 },
		{ 0.474, 3.704 },
		{ 0.383, 3.957 },
		{ 0.492, 4.503 },
		{ 0.305, 5.179 },
		{ 0, 5.942 },
	}
	local GL = {
		{ -0.353, 2.31 },
		{ -0.389, 2.74 },
		{ -0.473, 3.313 },
		{ -0.364, 3.56 },
		{ -0.483, 4.157 },
		{ -0.392, 4.411 },
		{ -0.432, 4.759 },
		{ -0.245, 5.331 },
		{ 0, 5.942 },
	}
	local G: { { number } } = {}
	for _, p in GR do
		table.insert(G, p)
	end
	for i = #GL - 1, 1, -1 do
		table.insert(G, GL[i])
	end
	for i = 1, #G - 1 do
		local a, b = G[i], G[i + 1]
		local tipSeg = a[2] == 5.942 or b[2] == 5.942
		strip(`BladeEdgeGlow{i}`, a, b, 0.10, 0.07, 0, COL.Bolt, MAT.Neon, -0.05, if tipSeg then 0.02 else 0.06)
	end
	local F =
		{ { 0, 2.55 }, { 0.06, 3.05 }, { -0.05, 3.45 }, { 0.07, 3.95 }, { -0.04, 4.40 }, { 0.03, 4.85 }, { 0, 5.20 } }
	for i = 1, #F - 1 do
		for _, z in { 0.096, -0.096 } do
			strip(
				`BladeFuller{i}{if z > 0 then "F" else "B"}`,
				F[i],
				F[i + 1],
				0.07 - i * 0.006,
				0.02,
				z,
				COL.Plasma,
				MAT.Neon,
				0,
				0.05
			)
		end
	end

	-- Attachments (the client's trail, arcs and bursts use these names).
	local function att(name: string, pos: Vector3): Attachment
		local a = Instance.new("Attachment")
		a.Name = name
		a.Position = pos
		a.Parent = handle
		return a
	end
	local trailBase = att("TrailBase", v(0, 4.1)) -- the outer half only: a crisp arc, not a sheet
	local trailTip = att("TrailTip", v(0, 5.6))
	local coreAtt = att("CoreAttachment", v(0, 2.18))
	local lightAtt = att("BladeLight", v(0, 3.9))
	-- VFX Studio hook points (the client clones the CombatKit emitters onto these).
	att("VFX_Blade", v(0, 4.0))
	att("VFX_Tip", v(0, 5.6))
	att("VFX_Core", v(0, 2.18))
	att("VFX_Pommel", v(0, 0.48)) -- the pommel core's centre
	for i, p in O do
		if p[2] > 2.5 then
			att(string.format("ArcPoint%02d", i), v(p[1], p[2]))
		end
	end

	-- Lights (on the sword only).
	local function light(parent: Instance, color: Color3, settings: { Range: number, Brightness: number })
		local l = Instance.new("PointLight")
		l.Name = "StormrendLight" -- WarriorRestFX darkens these (and only these) when WarriorFX is on
		l.Color = color
		l.Range = settings.Range
		l.Brightness = settings.Brightness
		l.Shadows = false
		l.Parent = parent
	end
	-- With the rebuilt Warrior effects on, the rest light is the client's (WarriorRestFX: near
	-- Warriors only, none at low quality): no light is built here (Phase 2 step 4). The Studio
	-- /dbg wfx switch does not rebuild the sword: to A/B the legacy look, keep UseNew false here.
	if not WarriorFXConfig.UseNew then
		light(lightAtt, COL.Bolt, StormrendConfig.BladeLight)
		light(coreAtt, COL.Core, StormrendConfig.CoreLight)
		light(pommelCore, COL.Core, StormrendConfig.PommelLight)
	end

	-- Particles (built-in textures), rates scaled down.
	local rate = StormrendConfig.ParticleRateScale
	local aura = mk("BladeAura", Vector3.new(0.7, 3.0, 0.12), at(0, 4.0), COL.Bolt, MAT.SmoothPlastic)
	aura.Transparency = 1
	local function emitter(parent: Instance, name: string, texture: string, color: ColorSequence): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Name = name
		e.Texture = texture
		e.Color = color
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Parent = parent
		return e
	end
	if StormrendConfig.VFX.CodeSparks then -- off: the VFX Studio VFXSparks replaces it (client)
		local sparks = emitter(aura, "Sparks", SPARK, ColorSequence.new(COL.Plasma, COL.Bolt))
		sparks.Size = NS(0.22 * scale, 0)
		sparks.Transparency = NS(0, 1)
		sparks.Lifetime = NumberRange.new(0.25, 0.55)
		sparks.Rate = 30 * rate
		sparks.Speed = NumberRange.new(0.5, 2.5)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Drag = 4
		sparks.Rotation = NumberRange.new(0, 360)
		sparks.RotSpeed = NumberRange.new(-200, 200)
		sparks.ZOffset = 0.3
	end
	if StormrendConfig.VFX.CodeHaze then -- off: the VFX Studio VFXHaze replaces it (client)
		local haze = emitter(aura, "StormHaze", SMOKE, ColorSequence.new(COL.Bolt))
		haze.Size = NS(1.3 * scale, 1.6 * scale)
		haze.Transparency = NS(0.82, 1)
		haze.Lifetime = NumberRange.new(0.25, 0.4)
		haze.Rate = 14 * rate
		haze.Speed = NumberRange.new(0, 0.2)
		haze.Rotation = NumberRange.new(0, 360)
	end
	if StormrendConfig.VFX.CodeEmbers then -- off: the VFX Studio VFXEmbers replaces both (client)
		local embers = emitter(coreAtt, "VoidEmbers", SPARK, ColorSequence.new(COL.Core))
		embers.Size = NS(0.18 * scale, 0)
		embers.Transparency = NS(0.1, 1)
		embers.Lifetime = NumberRange.new(0.6, 1.1)
		embers.Rate = 10 * rate
		embers.Speed = NumberRange.new(0.3, 1)
		embers.SpreadAngle = Vector2.new(60, 60)
		embers.Acceleration = Vector3.new(0, 2, 0)
		embers.Rotation = NumberRange.new(0, 360)
		local pommel = emitter(pommelCore, "PommelEmbers", SPARK, ColorSequence.new(COL.Core))
		pommel.Size = NS(0.14 * scale, 0)
		pommel.Transparency = NS(0.2, 1)
		pommel.Lifetime = NumberRange.new(0.5, 0.9)
		pommel.Rate = 6 * rate
		pommel.Speed = NumberRange.new(0.2, 0.6)
		pommel.Acceleration = Vector3.new(0, 1.5, 0)
	end

	-- Swing trail: off; the client turns it on during a strike.
	local trail = Instance.new("Trail")
	trail.Name = "BladeTrail"
	trail.Attachment0 = trailBase
	trail.Attachment1 = trailTip
	trail.Color = ColorSequence.new(COL.Plasma, COL.Core)
	trail.Transparency = NumberSequence.new({ -- bright edge that fades fast (Asta: a hard white sheet)
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.3, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NS(1, 0.2)
	trail.Lifetime = 0.16
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.MinLength = 0.05
	trail.Enabled = false
	trail.Parent = handle

	model.WorldPivot = handle.CFrame -- pivot at the grip, +Y along the blade
	return model
end

-- Puts the built sword at ServerStorage.Models.Weapons.Stormrend unless one is already there.
function StormrendBuilder.start()
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	if not root then
		root = Instance.new("Folder")
		root.Name = ModelSwapConfig.RootFolder
		root.Parent = ServerStorage
	end
	local weapons = root:FindFirstChild(ModelSwapConfig.WeaponsFolder)
	if not weapons then
		weapons = Instance.new("Folder")
		weapons.Name = ModelSwapConfig.WeaponsFolder
		weapons.Parent = root
	end
	if weapons:FindFirstChild(StormrendConfig.ModelName) then
		return -- an imported model wins
	end
	local sword = StormrendBuilder.build(StormrendConfig.Scale)
	forge(sword, sword.PrimaryPart :: BasePart)
	sword.Parent = weapons
end

return StormrendBuilder
