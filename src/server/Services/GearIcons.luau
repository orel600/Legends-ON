--!strict
-- Item pictures for the gear bag (thread "Gauche 6", 2.12). The client builds the code-made loot
-- looks itself (Shared.GearLootLooks); this puts in ReplicatedStorage.<UiConfig.GearBag.IconFolder>
-- only what the client cannot build: imported models (ServerStorage.Models.Gear, e.g. the Legendary
-- swords), the Armory and legend-set pieces, and each class's own weapon as "Class_<Class>".
-- About 30 small models, made once at server start. Visual only: every part anchored, no collision.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GearConfig = require(ReplicatedStorage.Shared.Config.GearConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local GearModels = require(script.Parent.GearModels)
local GearWorn = require(script.Parent.GearWorn)

local GearIcons = {}

local HELD = { Weapon = true, Shield = true }
local WORN = { Helmet = true, Armor = true, Cape = true, Amulet = true }

local function still(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Light") or d:IsA("ParticleEmitter") then
			d:Destroy()
		end
	end
end

local function imported(id: string): boolean
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	local folder = if root then root:FindFirstChild(GearConfig.ModelsFolder) else nil
	return folder ~= nil and folder:FindFirstChild(id) ~= nil
end

local function add(folder: Folder, name: string, model: Model?)
	if not model then
		return
	end
	model.Name = name
	still(model)
	model.Parent = folder
end

-- The class weapons are built by their builders at server start (maybe after us): wait a little.
local function classWeapons(folder: Folder): number
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	local weapons = if root then root:FindFirstChild(ModelSwapConfig.WeaponsFolder) else nil
	local missing = 0
	for kit, mounts in ModelSwapConfig.WeaponAttach do
		if folder:FindFirstChild(`Class_{kit}`) then
			continue
		end
		local first = (mounts :: { any })[1]
		local name = if first then first.Weapon else nil
		local found = if weapons and name then weapons:FindFirstChild(name) else nil
		if found and (found:IsA("Model") or found:IsA("BasePart")) then
			local copy = found:Clone()
			local model: Model
			if copy:IsA("Model") then
				model = copy
			else
				model = Instance.new("Model")
				copy.Parent = model
			end
			add(folder, `Class_{kit}`, model)
		else
			missing += 1
		end
	end
	return missing
end

function GearIcons.start()
	local folder = Instance.new("Folder")
	folder.Name = UiConfig.GearBag.IconFolder
	for id, item in GearConfig.Items do
		if item.Base and not imported(id) then
			continue -- the client builds it from GearLootLooks
		end
		local ok, err = pcall(function()
			if HELD[item.Slot] then
				add(folder, id, GearModels.get(id))
			elseif WORN[item.Slot] then
				add(folder, id, GearWorn.piece(id))
			end
		end)
		if not ok then
			warn(`[GearIcons] {id}: {err}`)
		end
	end
	folder.Parent = ReplicatedStorage
	task.spawn(function()
		-- builders can be slow on a busy server start: keep trying for a while
		for _ = 1, 15 do
			task.wait(UiConfig.GearBag.ClassWeaponWait)
			if classWeapons(folder) == 0 then
				break
			end
		end
	end)
end

return GearIcons
