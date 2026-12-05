--!strict
-- Puts the class's SurfaceAppearance (HeroSurfaceConfig) on a rigged hero body: ModelSwap calls
-- apply() on each new visual before it is parented. Each Content property is set in a pcall, so a
-- property this engine build does not allow from a script warns once and is skipped (the body keeps
-- its own texture) instead of breaking the spawn.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cfg = require(ReplicatedStorage.Shared.Config.HeroSurfaceConfig)

local HeroSurface = {}

local warned: { [string]: boolean } = {}

local function asId(id: string): string
	return if string.find(id, "^%d+$") then `rbxassetid://{id}` else id
end

local function setContent(surface: SurfaceAppearance, property: string, id: string)
	if id == "" then
		return
	end
	local ok, err = pcall(function()
		(surface :: any)[property] = (Content :: any).fromUri(asId(id))
	end)
	if not ok and not warned[property] then
		warned[property] = true
		warn(`[HeroSurface] could not set {property}: {err}`)
	end
end

function HeroSurface.apply(kitName: string, body: MeshPart?)
	local spec = Cfg.ByClass[kitName]
	if not Cfg.Enabled or not spec or not body or spec.ColorMap == "" then
		return
	end
	local old = body:FindFirstChildOfClass("SurfaceAppearance")
	if old then
		old:Destroy() -- (one per MeshPart: the template's own, if any, gives way)
	end
	local surface = Instance.new("SurfaceAppearance")
	surface.Name = Cfg.Name
	setContent(surface, "ColorMapContent", spec.ColorMap)
	setContent(surface, "RoughnessMapContent", spec.RoughnessMap)
	setContent(surface, "MetalnessMapContent", spec.MetalnessMap)
	setContent(surface, "NormalMapContent", spec.NormalMap)
	setContent(surface, "EmissiveMaskContent", spec.EmissiveMask)
	pcall(function()
		(surface :: any).EmissiveStrength = spec.EmissiveStrength;
		(surface :: any).EmissiveTint = spec.EmissiveTint
	end)
	surface.Parent = body
end

return HeroSurface
