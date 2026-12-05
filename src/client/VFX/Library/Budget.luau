--!strict
-- The library's performance manager: quality tier, device caps, the global light / particle / invert budgets
-- and distance culling. One place, so no effect decides its own cost (VFXLibraryConfig.Budget).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Cfg = require(ReplicatedStorage.Shared.Config.VFXLibraryConfig)

local Budget = {}

local lights = 0
local particles = 0
local invertTimes: { number } = {}

function Budget.isPhone(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function device(): string
	return if Budget.isPhone() then "Phone" else "PC"
end

-- (tier 1..3, scale): the player's graphics level -> the tier; Studio may force one (QA "phone" check).
function Budget.tier(): (number, number)
	local level = if Budget.isPhone() then Cfg.AutomaticQualityPhone else Cfg.AutomaticQuality
	pcall(function()
		local saved = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		if type(saved) == "number" and saved > 0 then
			level = saved
		end
	end)
	local forced = if RunService:IsStudio() then Players.LocalPlayer:GetAttribute(Cfg.ForceTierAttribute) else nil
	for _, entry in Cfg.Tiers do
		if type(forced) == "number" then
			if entry.Tier == forced then
				return entry.Tier, entry.Scale
			end
		elseif level <= entry.Max then
			return entry.Tier, entry.Scale
		end
	end
	return 3, 1
end

function Budget.maxActive(): number
	return Cfg.Budget.MaxActive[device()]
end

function Budget.maxParts(): number
	return Cfg.Budget.MaxPartsPerEffect[device()]
end

-- Distance from the camera: "cull" (nothing), "lite" (tier 1 layers only) or "full".
function Budget.range(at: Vector3): (string, number)
	local camera = workspace.CurrentCamera
	if not camera then
		return "full", 0
	end
	local d = (camera.CFrame.Position - at).Magnitude
	if d > Cfg.Budget.CullStuds then
		return "cull", d
	elseif d > Cfg.Budget.LiteStuds then
		return "lite", d
	end
	return "full", d
end

function Budget.overParticles(): boolean
	return particles > Cfg.Budget.ParticlesInFlight[device()]
end

-- Count `n` particles in flight for `seconds`.
function Budget.addParticles(n: number, seconds: number)
	particles += n
	task.delay(seconds, function()
		particles -= n
	end)
end

-- A light token; release() when the light is gone. nil = budget full.
function Budget.takeLight(): (() -> ())?
	if lights >= Cfg.Budget.MaxLights then
		return nil
	end
	lights += 1
	local released = false
	return function()
		if not released then
			released = true
			lights -= 1
		end
	end
end

-- May this effect flash the screen inverted now (rate-limited across all effects)?
function Budget.takeInvert(): boolean
	local now = os.clock()
	local kept: { number } = {}
	for _, t in invertTimes do
		if now - t < 1 then
			table.insert(kept, t)
		end
	end
	invertTimes = kept
	if #invertTimes >= Cfg.Budget.InvertMaxPerSecond then
		return false
	end
	table.insert(invertTimes, now)
	return true
end

-- Numbers for the QA overlay / log.
function Budget.stats(): { [string]: number }
	return { lights = lights, particles = particles }
end

return Budget
