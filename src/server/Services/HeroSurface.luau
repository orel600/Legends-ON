--!strict
-- Puts the class's SurfaceAppearance (HeroSurfaceConfig) on a rigged hero body: ModelSwap calls
-- apply() on each new visual before it is parented. Each Content property is set in a pcall, so a
-- property this engine build does not allow from a script warns once and is skipped (the body keeps
-- its own texture) instead of breaking the spawn.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Bench = require(ReplicatedStorage.Shared.Config.BenchmarkLookConfig)
local Cfg = require(ReplicatedStorage.Shared.Config.HeroSurfaceConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)

local HeroSurface = {}

local warned: { [string]: boolean } = {}
-- the template's own SurfaceAppearance, set aside while ours is on (put back when it goes off)
local setAside: { [MeshPart]: SurfaceAppearance } = setmetatable({}, { __mode = "k" }) :: any

-- on: the config flag, or the live benchmark A/B switch for this class (BenchmarkLookConfig)
local function wanted(kitName: string): boolean
	return Cfg.Enabled or Bench.onFor(kitName)
end

local function asId(id: string): string
	return if string.find(id, "^%d+$") then `rbxassetid://{id}` else id
end

-- Sets one Content property; true when it took.
local function setContent(surface: SurfaceAppearance, property: string, id: string): boolean
	if id == "" then
		return false
	end
	local ok, err = pcall(function()
		(surface :: any)[property] = (Content :: any).fromUri(asId(id))
	end)
	if not ok and not warned[property] then
		warned[property] = true
		warn(`[HeroSurface] could not set {property}: {err}`)
	end
	return ok
end

-- A pre-authored SurfaceAppearance template (ServerStorage.Models.Surfaces.<name>), or nil (said once).
function HeroSurface.template(name: string): SurfaceAppearance?
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	local folder = if root then root:FindFirstChild(Cfg.SurfacesFolder) else nil
	local found = if folder then folder:FindFirstChild(name) else nil
	if found and found:IsA("SurfaceAppearance") then
		return found
	end
	if not warned[`template:{name}`] then
		warned[`template:{name}`] = true
		warn(
			`[HeroSurface] no SurfaceAppearance template ServerStorage.{ModelSwapConfig.RootFolder}.{Cfg.SurfacesFolder}.{name}`
		)
	end
	return nil
end

-- Takes ours off and puts the template's own back (the old look).
function HeroSurface.remove(body: MeshPart?)
	if not body then
		return
	end
	local ours = body:FindFirstChild(Cfg.Name)
	if ours and ours:IsA("SurfaceAppearance") then
		ours:Destroy()
	end
	local own = setAside[body]
	if own then
		setAside[body] = nil
		own.Parent = body
	end
end

-- `visual`: the hero visual (its BenchmarkRig attribute says which body it is); `body`: its skinned
-- MeshPart. The maps go only on the body they are painted for (Surface.Rig).
-- The body's glow follows the armour grade (DANA Tank AFTER: the body glowed at Common): ArmorMount sets
-- this character attribute (the grade's EmissiveStrength factor); none = 1.
local GLOW_ATTRIBUTE = "ArmorGradeBodyGlow"

function HeroSurface.apply(kitName: string, visual: Model, body: MeshPart?)
	local spec = Cfg.ByClass[kitName]
	if not wanted(kitName) or not spec or not body or spec.ColorMap == "" or body:FindFirstChild(Cfg.Name) then
		return
	end
	if visual:GetAttribute(ModelSwapConfig.BenchmarkRigAttribute) ~= spec.Rig then
		return -- another body (other UVs): the maps would land on the wrong places
	end
	local surface: SurfaceAppearance
	local template = HeroSurface.template(spec.Template)
	if template then
		surface = template:Clone() -- (the maps authored in Studio: scripts cannot write them)
	else
		surface = Instance.new("SurfaceAppearance")
		if not setContent(surface, "ColorMapContent", spec.ColorMap) then
			surface:Destroy() -- (the engine refused: the body keeps its own texture, never a blank one)
			return
		end
		setContent(surface, "RoughnessMapContent", spec.RoughnessMap)
		setContent(surface, "MetalnessMapContent", spec.MetalnessMap)
		setContent(surface, "NormalMapContent", spec.NormalMap)
		setContent(surface, "EmissiveMaskContent", spec.EmissiveMask)
	end
	surface.Name = Cfg.Name
	local character = visual.Parent
	local glow = if character then character:GetAttribute(GLOW_ATTRIBUTE) else nil
	pcall(function()
		(surface :: any).EmissiveStrength = spec.EmissiveStrength * (if type(glow) == "number" then glow else 1);
		(surface :: any).EmissiveTint = spec.EmissiveTint
	end)
	local old = body:FindFirstChildOfClass("SurfaceAppearance")
	if old then
		setAside[body] = old -- (one per MeshPart: the template's own gives way, kept for the off switch)
		old.Parent = nil
	end
	surface.Parent = body
end

-- The skinned body of a character's rigged visual (ModelSwap's), or nil.
local function visualOf(character: Model): (Model?, MeshPart?)
	local visual = character:FindFirstChild(ModelSwapConfig.VisualName)
	if not visual or not visual:IsA("Model") or visual:GetAttribute(ModelSwapConfig.RiggedAttribute) ~= true then
		return nil, nil
	end
	for _, d in visual:GetDescendants() do
		if d:IsA("Motor6D") and d.Part1 and d.Part1:IsA("MeshPart") then
			return visual, d.Part1
		end
	end
	return visual, visual:FindFirstChildWhichIsA("MeshPart", true)
end

-- Sets the body glow factor on a character (kept for a later apply) and on its current body surface.
function HeroSurface.setGlow(character: Model, factor: number)
	if character:GetAttribute(GLOW_ATTRIBUTE) == factor then
		return
	end
	character:SetAttribute(GLOW_ATTRIBUTE, factor)
	local kit = character:GetAttribute("Kit")
	local spec = if type(kit) == "string" then Cfg.ByClass[kit] else nil
	local _, body = visualOf(character)
	local surface = if body then body:FindFirstChild(Cfg.Name) else nil
	if spec and surface then
		pcall(function()
			(surface :: any).EmissiveStrength = spec.EmissiveStrength * factor
		end)
	end
end

-- Live A/B: the switch flips the maps on every current benchmark body on or off.
function HeroSurface.start()
	workspace:GetAttributeChangedSignal(Bench.Attribute):Connect(function()
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local kit = if character then character:GetAttribute("Kit") else nil -- (the body's kit)
			local visual: Model?, body: MeshPart? = nil, nil
			if character then
				visual, body = visualOf(character)
			end
			if visual and body and type(kit) == "string" then
				if wanted(kit) then
					HeroSurface.apply(kit, visual, body)
				else
					HeroSurface.remove(body)
				end
			end
		end
	end)
end

return HeroSurface
