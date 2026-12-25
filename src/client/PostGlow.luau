--!strict
-- Screen glow per zone (PolishConfig.PostGlow): a local Bloom and SunRays in Lighting whose numbers
-- follow the zone you stand in (player attribute Zone) and the hour (TownClock night amount), and
-- Orel's arena run while you are in one. Bright things glow (lava, lamps, magic, fireflies); lit
-- walls and snow stay under the threshold. Off on a low graphics setting.
-- The ONE owner of the screen glow (LO-STAGE0 item 3, 12-25): no other script makes a Bloom / SunRays
-- (TownAmbience's old town glow is removed; Town / Meadow here use its numbers). A place file's own
-- template Bloom / SunRays are still muted while ours are on, so two blooms never stack.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PolishConfig = require(ReplicatedStorage.Shared.Config.PolishConfig)
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local RunView = require(script.Parent.RunView)
local PolishQuality = require(script.Parent.PolishQuality)

type Glow = PolishConfig.Glow

local Cfg = PolishConfig.PostGlow
local BLOOM_NAME = "PolishBloom"
local RAYS_NAME = "PolishSunRays"
local STEP = 0.1 -- seconds between updates (10 per second is plenty for a slow blend)

local localPlayer = Players.LocalPlayer

local PostGlow = {}

local bloom: BloomEffect? = nil
local rays: SunRaysEffect? = nil
-- The values on screen now; they move toward the target a bit every step.
local current = { intensity = 0, size = 24, threshold = 2, rays = 0, spread = 0.5 }

local function mix(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- The glow wanted right now (zone, hour, run).
local function target(): Glow
	if RunView.inRun() then
		return Cfg.Run
	end
	local zoneId = localPlayer:GetAttribute("Zone")
	local zone = (if type(zoneId) == "string" then Cfg.Zones[zoneId] else nil) or Cfg.Zones[Cfg.Default]
	local night = TownClock.nightAmount(Lighting.ClockTime)
	local d, n = zone.Day, zone.Night
	return {
		Bloom = {
			Intensity = mix(d.Bloom.Intensity, n.Bloom.Intensity, night),
			Size = mix(d.Bloom.Size, n.Bloom.Size, night),
			Threshold = mix(d.Bloom.Threshold, n.Bloom.Threshold, night),
		},
		SunRays = {
			Intensity = mix(d.SunRays.Intensity, n.SunRays.Intensity, night),
			Spread = mix(d.SunRays.Spread, n.SunRays.Spread, night),
		},
	}
end

-- Other Bloom / SunRays in Lighting (a place file's template ones) are switched off on this screen while
-- ours are on, and switched back on when ours go off (low graphics, Polish_Off).
local muted: { [PostEffect]: boolean } = {}
local active = false

local function muteForeign()
	for _, child in Lighting:GetChildren() do
		if
			(child:IsA("BloomEffect") and child.Name ~= BLOOM_NAME)
			or (child:IsA("SunRaysEffect") and child.Name ~= RAYS_NAME)
		then
			local effect = child :: PostEffect
			if muted[effect] == nil then
				muted[effect] = effect.Enabled
			end
			effect.Enabled = false
		end
	end
end

local function unmuteForeign()
	for effect, was in muted do
		if effect.Parent then
			effect.Enabled = was
		end
	end
	table.clear(muted)
end

local function ensure()
	if not bloom or bloom.Parent ~= Lighting then
		local b = Instance.new("BloomEffect")
		b.Name = BLOOM_NAME
		b.Intensity = current.intensity
		b.Size = current.size
		b.Threshold = current.threshold
		b.Parent = Lighting
		bloom = b
	end
	if not rays or rays.Parent ~= Lighting then
		local r = Instance.new("SunRaysEffect")
		r.Name = RAYS_NAME
		r.Intensity = current.rays
		r.Spread = current.spread
		r.Parent = Lighting
		rays = r
	end
end

local function step(dt: number)
	local low = PolishQuality.low() or PolishQuality.off()
	ensure()
	local b, r = bloom :: BloomEffect, rays :: SunRaysEffect
	b.Enabled = not low
	r.Enabled = not low
	if low then
		if active then
			active = false
			unmuteForeign()
		end
		return
	end
	if not active then
		active = true
		muteForeign()
	end
	local want = target()
	local scale = if PolishQuality.phone() then Cfg.PhoneIntensityScale else 1
	-- Exponential approach: about 95% of the way in BlendSeconds.
	local t = 1 - math.exp(-3 * dt / math.max(Cfg.BlendSeconds, 0.05))
	current.intensity = mix(current.intensity, want.Bloom.Intensity * scale, t)
	current.size = mix(current.size, want.Bloom.Size, t)
	current.threshold = mix(current.threshold, want.Bloom.Threshold, t)
	current.rays = mix(current.rays, want.SunRays.Intensity, t)
	current.spread = mix(current.spread, want.SunRays.Spread, t)
	b.Intensity = current.intensity
	b.Size = math.floor(current.size + 0.5)
	b.Threshold = current.threshold
	r.Intensity = current.rays
	r.Spread = current.spread
end

function PostGlow.start()
	if not Cfg.Enabled then
		return
	end
	-- Start at the wanted glow (no fade-in on join).
	local first = target()
	current.intensity = first.Bloom.Intensity
	current.size = first.Bloom.Size
	current.threshold = first.Bloom.Threshold
	current.rays = first.SunRays.Intensity
	current.spread = first.SunRays.Spread
	Lighting.ChildAdded:Connect(function(child)
		if active and (child:IsA("BloomEffect") or child:IsA("SunRaysEffect")) then
			task.defer(muteForeign)
		end
	end)
	ensure()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < STEP then
			return
		end
		step(acc)
		acc = 0
	end)
end

return PostGlow
