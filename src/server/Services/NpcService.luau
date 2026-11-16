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

local function build(typeName: string, def: NpcType, groundPosition: Vector3, yaw: number): Model
	local model = Instance.new("Model")
	model.Name = typeName
	local bodyCFrame = CFrame.new(groundPosition + Vector3.new(0, def.BodySize.Y / 2, 0))
		* CFrame.Angles(0, math.rad(yaw), 0)
	local body = newPart("Body", def.BodySize, def.Color, bodyCFrame, model)
	local headCFrame = bodyCFrame * CFrame.new(0, def.BodySize.Y / 2 + def.HeadSize / 2, 0)
	local head = newPart("Head", Vector3.one * def.HeadSize, def.Color, headCFrame, model)
	head.Shape = Enum.PartType.Ball
	-- Front marker (the front is the body's -Z side, its LookVector).
	local faceCFrame = bodyCFrame * CFrame.new(0, def.BodySize.Y / 2 - 0.6, -def.BodySize.Z / 2 - 0.1)
	local face = newPart("Face", Vector3.new(1.2, 0.4, 0.2), NpcConfig.FaceColor, faceCFrame, model)
	face.CanQuery = false
	model.PrimaryPart = body
	return model
end

local function setTransparency(model: Model, transparency: number)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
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
