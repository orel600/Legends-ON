--!strict
-- Builds the Assassin's Dagger C pair (DaggerCConfig) at server start into ServerStorage.Models.Weapons,
-- the TwinHooks way: an invisible Handle at the grip (PrimaryPart, the pivot, +Y up the blade) with
-- the dagger MeshPart (AssetService:CreateMeshPartAsync) welded at its centre offset. Materials: the
-- authored SurfaceAppearance template cloned (scripts may not write its map Content), else the
-- palette as TextureID. A dagger that cannot be built is the twin hook blade under its name instead,
-- so the hands are never empty. Visual only: massless, no collision, no touch, no queries.
-- Runs after TwinHooksBuilder (its blades are the fallback) and before KitService.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Cfg = require(ReplicatedStorage.Shared.Config.DaggerCConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local HeroSurface = require(script.Parent.HeroSurface)
local ModelInventory = require(script.Parent.ModelInventory)

local DaggerCBuilder = {}

local function quiet(part: BasePart)
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
end

local function asId(id: string): string
	return if string.find(id, "^%d+$") then `rbxassetid://{id}` else id
end

function DaggerCBuilder.build(name: string): Model?
	local spec = Cfg.Pieces[name]
	if not spec then
		return nil
	end
	local ok, made = pcall(function()
		return AssetService:CreateMeshPartAsync((Content :: any).fromUri(asId(spec.MeshId)))
	end)
	if not ok or not made then
		ModelInventory.note(`dagger:{name}`, `[DaggerC] {name}: mesh {spec.MeshId} did not load ({made})`)
		return nil
	end
	local model = Instance.new("Model")
	model.Name = name
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.one * 0.2
	handle.Transparency = 1
	handle.CastShadow = false
	handle.CFrame = CFrame.identity
	quiet(handle)
	handle.Parent = model
	model.PrimaryPart = handle

	local blade = made :: MeshPart
	blade.Name = "Blade"
	blade.Size = Cfg.Size * Cfg.Scale
	blade.CFrame = CFrame.new(spec.Centre * Cfg.Scale)
	quiet(blade)
	local template = HeroSurface.template(Cfg.SurfaceTemplate)
	if template then
		local surface = template:Clone()
		pcall(function()
			(surface :: any).EmissiveStrength = Cfg.EmissiveStrength
		end)
		surface.Parent = blade
	else
		pcall(function()
			blade.TextureID = asId(Cfg.ColorMap)
		end)
	end
	blade.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = blade
	weld.Parent = blade
	local mirror = if name == Cfg.LeftName then -1 else 1
	for hookName, at in Cfg.Hooks do
		local attachment = Instance.new("Attachment")
		attachment.Name = hookName
		attachment.Position = Vector3.new(at.X * mirror, at.Y, at.Z) * Cfg.Scale
		attachment.Parent = handle
	end
	model.WorldPivot = handle.CFrame -- the grip, +Y up the blade
	return model
end

function DaggerCBuilder.start()
	if not Cfg.Enabled then
		return
	end
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	local weapons = if root then root:FindFirstChild(ModelSwapConfig.WeaponsFolder) else nil
	if not weapons then
		warn("[DaggerC] no ServerStorage weapons folder (TwinHooksBuilder makes it): daggers not built")
		return
	end
	for name, fallback in { [Cfg.RightName] = Cfg.FallbackRight, [Cfg.LeftName] = Cfg.FallbackLeft } do
		if weapons:FindFirstChild(name) then
			continue -- (an imported dagger of that name wins)
		end
		local model = DaggerCBuilder.build(name)
		if not model then
			local blade = weapons:FindFirstChild(fallback)
			model = if blade and blade:IsA("Model") then blade:Clone() else nil
			if model then
				model.Name = name
			end
		end
		if model then
			model.Parent = weapons
		end
	end
end

return DaggerCBuilder
