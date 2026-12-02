--!strict
-- Server-side NPCs. They take damage through HealthService like players do.
-- For now: stand-still training dummies (no AI) that fade on death and come back after a delay.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local NpcConfig = require(ReplicatedStorage.Shared.Config.NpcConfig)
local HealthService = require(script.Parent.HealthService)

type Combatant = HealthService.Combatant
type NpcType = NpcConfig.NpcType

local NpcService = {}

local npcTypes: { [Model]: NpcType } = {}
local folder: Folder? = nil

local function newPart(name: string, size: Vector3, color: Color3, cframe: CFrame, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.CFrame = cframe
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- A look-only piece of the straw dummy: never collides, never hit, no shadow clutter.
local function piece(
	model: Model,
	name: string,
	size: Vector3,
	color: Color3,
	cframe: CFrame,
	material: Enum.Material,
	shape: Enum.PartType?
): Part
	local p = newPart(name, size, color, cframe, model)
	p.Material = material
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	if shape then
		p.Shape = shape
	end
	return p
end

-- Zora 2 (2.12, Nir's phone video: "plain tan boxes with a slot"): a straw training dummy on a
-- wooden post. The Body box stays as the invisible hit box (combat and the health bar use it).
local function strawLook(model: Model, def: NpcType, bodyCFrame: CFrame)
	local L = NpcConfig.Look
	local w, h = def.BodySize.X, def.BodySize.Y
	local base = bodyCFrame * CFrame.new(0, -h / 2, 0) -- ground, facing like the body
	-- post and a small foot cross
	piece(
		model,
		"Post",
		Vector3.new(w * 0.22, h * 0.95, w * 0.22),
		L.Wood,
		base * CFrame.new(0, h * 0.475, 0),
		Enum.Material.Wood
	)
	for _, turn in { 0, math.pi / 2 } do
		piece(
			model,
			"Foot",
			Vector3.new(w * 0.95, w * 0.14, w * 0.2),
			L.WoodDark,
			base * CFrame.Angles(0, turn, 0) * CFrame.new(0, w * 0.07, 0),
			Enum.Material.Wood
		)
	end
	-- straw sack body (a slightly tapered stack), bound with rope
	piece(
		model,
		"Sack",
		Vector3.new(h * 0.5, w * 0.95, w * 0.95),
		L.Straw,
		base * CFrame.new(0, h * 0.62, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	piece(
		model,
		"Hips",
		Vector3.new(h * 0.16, w * 0.8, w * 0.8),
		L.StrawDark,
		base * CFrame.new(0, h * 0.34, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	for _, y in { 0.45, 0.78 } do
		piece(
			model,
			"Rope",
			Vector3.new(h * 0.05, w * 0.99, w * 0.99),
			L.Rope,
			base * CFrame.new(0, h * y, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Enum.Material.Fabric,
			Enum.PartType.Cylinder
		)
	end
	-- arms: a crossbar with straw tufts at the ends
	piece(
		model,
		"Arms",
		Vector3.new(w * 1.9, w * 0.16, w * 0.16),
		L.Wood,
		base * CFrame.new(0, h * 0.8, 0),
		Enum.Material.Wood
	)
	for _, x in { -1, 1 } do
		piece(
			model,
			"Tuft",
			Vector3.one * w * 0.32,
			L.Straw,
			base * CFrame.new(x * w * 0.98, h * 0.8, 0),
			Enum.Material.Fabric,
			Enum.PartType.Ball
		)
	end
	-- sack head with stitched eyes, and a painted target on the chest (the front is -Z)
	local headCFrame = base * CFrame.new(0, h * 0.87 + def.HeadSize * 0.42, 0)
	piece(model, "Head", Vector3.one * def.HeadSize, L.Sack, headCFrame, Enum.Material.Fabric, Enum.PartType.Ball)
	for _, x in { -1, 1 } do
		piece(
			model,
			"Stitch",
			Vector3.new(def.HeadSize * 0.22, def.HeadSize * 0.06, 0.05),
			L.Rope,
			headCFrame
				* CFrame.new(x * def.HeadSize * 0.18, def.HeadSize * 0.05, -def.HeadSize * 0.47)
				* CFrame.Angles(0, 0, math.rad(x * 35)),
			Enum.Material.Fabric
		)
	end
	local chest = base * CFrame.new(0, h * 0.62, -w * 0.48) * CFrame.Angles(0, math.pi / 2, 0)
	for i, ring in L.Target do
		local d = w * ring.Size
		piece(
			model,
			"Target",
			Vector3.new(0.05 + i * 0.01, d, d),
			ring.Color,
			chest,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Cylinder
		)
	end
end

local function build(typeName: string, def: NpcType, groundPosition: Vector3, yaw: number): Model
	local model = Instance.new("Model")
	model.Name = typeName
	local bodyCFrame = CFrame.new(groundPosition + Vector3.new(0, def.BodySize.Y / 2, 0))
		* CFrame.Angles(0, math.rad(yaw), 0)
	local body = newPart("Body", def.BodySize, def.Color, bodyCFrame, model)
	model.PrimaryPart = body
	if NpcConfig.Look then
		body.Transparency = 1
		body:SetAttribute("Hidden", true) -- the hit box: fades never show it
		strawLook(model, def, bodyCFrame)
		return model
	end
	local headCFrame = bodyCFrame * CFrame.new(0, def.BodySize.Y / 2 + def.HeadSize / 2, 0)
	local head = newPart("Head", Vector3.one * def.HeadSize, def.Color, headCFrame, model)
	head.Shape = Enum.PartType.Ball
	-- Front marker (the front is the body's -Z side, its LookVector).
	local faceCFrame = bodyCFrame * CFrame.new(0, def.BodySize.Y / 2 - 0.6, -def.BodySize.Z / 2 - 0.1)
	local face = newPart("Face", Vector3.new(1.2, 0.4, 0.2), NpcConfig.FaceColor, faceCFrame, model)
	face.CanQuery = false
	return model
end

local function setTransparency(model: Model, transparency: number)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and not descendant:GetAttribute("Hidden") then
			descendant.Transparency = transparency
		end
	end
end

-- Spawns one NPC of a configured type at a ground position. Returns its model.
function NpcService.spawn(typeName: string, groundPosition: Vector3, parent: Instance, yaw: number?): Model
	local def = NpcConfig.Types[typeName]
	assert(def, `NpcService: unknown NPC type "{typeName}"`)
	local model = build(typeName, def, groundPosition, yaw or 0)
	if def.CannotBeGrabbed then
		model:SetAttribute(CombatConfig.CannotBeGrabbedAttribute, true)
	end
	-- With streaming on, clients get the whole NPC at once (never a model without its parts).
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = parent
	-- Server owns NPC physics. Anchored parts have no owner; this matters once NPCs move.
	local root = model.PrimaryPart
	if root and not root.Anchored then
		root:SetNetworkOwner(nil)
	end
	npcTypes[model] = def
	HealthService.register(model, def.MaxHealth, nil)
	return model
end

function NpcService.start()
	HealthService.onDied(function(combatant: Combatant)
		local def = npcTypes[combatant.model]
		if not def then
			return -- not an NPC
		end
		local model = combatant.model
		setTransparency(model, def.DeadTransparency)
		task.delay(def.RespawnSeconds, function()
			if model.Parent then
				setTransparency(model, 0)
				HealthService.revive(model)
			end
		end)
	end)
	HealthService.onRemoved(function(combatant: Combatant)
		npcTypes[combatant.model] = nil
	end)

	local newFolder = Instance.new("Folder")
	newFolder.Name = NpcConfig.FolderName
	newFolder.Parent = workspace
	folder = newFolder
	for _, spawnPoint in NpcConfig.Spawns do
		NpcService.spawn(spawnPoint.Type, spawnPoint.Position, newFolder, spawnPoint.Yaw)
	end
end

-- The Workspace folder NPCs live in (after start()).
function NpcService.getFolder(): Folder
	assert(folder, "NpcService: call start() first")
	return folder
end

function NpcService.getAll(): { Model }
	local list = {}
	for model in npcTypes do
		table.insert(list, model)
	end
	return list
end

return NpcService
