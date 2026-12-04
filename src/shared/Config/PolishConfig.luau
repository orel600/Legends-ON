--!strict
-- Visual polish pass (Nir 4.12): screen glow per zone, outlines on heroes and NPCs, and ambient
-- motion (trees and bushes in the wind, water sparkle). Client only, cosmetic.
--   * client PostGlow        - Bloom + SunRays in Lighting, per zone, day and night.
--   * client CharacterOutline - thin tinted outline on heroes and townsfolk (monsters keep CreatureRim).
--   * client AmbientMotion   - leaves sway, water glints.
-- Zone colour grade, haze, fog and weather particles are NOT here: they are WorldZonesConfig /
-- TownConfig.Lighting (ZoneLook, TownAmbience, WorldLife). All numbers: tune after a phone look.

local C = Color3.fromRGB

export type Glow = {
	Bloom: { Intensity: number, Size: number, Threshold: number },
	SunRays: { Intensity: number, Spread: number },
}

-- A zone's glow by day, and its night version (blended by TownClock.nightAmount).
export type ZoneGlow = { Day: Glow, Night: Glow }

local function glow(intensity: number, size: number, threshold: number, rays: number, spread: number): Glow
	return {
		Bloom = { Intensity = intensity, Size = size, Threshold = threshold },
		SunRays = { Intensity = rays, Spread = spread },
	}
end

local PolishConfig = {
	-- Graphics quality tiers (UserGameSettings.SavedQualityLevel 1-10; 0 = Automatic).
	-- Automatic: phones count as AutomaticPhone, other devices as Automatic.
	Quality = {
		AutomaticPhone = 5,
		Automatic = 8,
		LowMax = 3, -- at or below: no glow, no sway, no sparkle, outlines on your own hero only
	},

	-- ── screen glow ────────────────────────────────────────────────────────
	-- Bloom makes things brighter than Threshold glow (lava, lamps, magic, crystals, fireflies).
	-- Threshold stays above daylight-lit plaster and snow, so walls never haze over.
	PostGlow = {
		Enabled = true,
		BlendSeconds = 2.5, -- zone change: glow fades to the new zone this long
		PhoneIntensityScale = 0.8, -- touch devices: a bit less bloom (small screen, brighter panels)
		Zones = {
			Town = { Day = glow(0.35, 28, 1.3, 0.05, 0.55), Night = glow(0.7, 30, 0.95, 0, 0.5) },
			Meadow = { Day = glow(0.3, 28, 1.35, 0.06, 0.6), Night = glow(0.65, 30, 0.95, 0, 0.5) },
			Frostfang = { Day = glow(0.25, 24, 1.8, 0.04, 0.7), Night = glow(0.55, 28, 1.1, 0, 0.5) },
			Ember = { Day = glow(0.6, 32, 1.0, 0.025, 0.4), Night = glow(0.9, 34, 0.85, 0, 0.4) },
		} :: { [string]: ZoneGlow },
		Default = "Meadow", -- no Zone attribute yet (join), or an area without its own entry
		Run = glow(0.6, 30, 0.9, 0, 0.5), -- Orel's arena run (dark rooms: braziers and spells glow)
	},

	-- ── outlines ───────────────────────────────────────────────────────────
	-- One Highlight (outline only, no fill) per outlined character. Roblox draws at most 31
	-- Highlights at once, shared with the creature rims (CreatureRim) and hit flashes: this module
	-- takes only what is left after the rims and FlashReserve.
	Outline = {
		Enabled = true,
		-- Look being compared for Nir (Studio captures, before rollout):
		--   "ZoneInk" - a dark ink tinted by the zone (deep green in the meadow, navy in the snow...)
		--   "Ink"     - one neutral dark ink everywhere
		--   "Off"     - no outlines on heroes / NPCs (monsters keep their red rim)
		Style = "ZoneInk" :: "ZoneInk" | "Ink" | "Off",
		Ink = C(28, 24, 30),
		ZoneInk = {
			Town = C(44, 30, 24), -- warm brown ink (timber and cobble)
			Meadow = C(26, 38, 22), -- deep leaf green
			Frostfang = C(22, 30, 52), -- cold navy
			Ember = C(52, 18, 14), -- dried-blood maroon
		} :: { [string]: Color3 },
		-- At night a dark line vanishes into the dark: it turns a soft moonlight tone instead.
		NightInk = C(150, 170, 215),
		NightFrom = 0.6, -- nightAmount above this uses NightInk (switched with a short fade)
		-- Thin and quiet: the line is mostly see-through up close and fades out with distance, so
		-- it reads as part of the drawing, not a sticker.
		Transparency = 0.45, -- up close (0 = solid line)
		FadeFrom = 25, -- studs from the camera: starts to fade
		FadeTo = 70, -- fully gone (also the range: farther ones lose their Highlight)
		RefreshSeconds = 0.25,
		ColorFadeSeconds = 1.2,
		HighlightCap = 31, -- Roblox limit
		FlashReserve = 6, -- always left free for hit flashes / gather glows
		-- Most outlines at once, by device. Your own hero is always first.
		Heroes = { Max = 4, MaxPhone = 3 },
		Npcs = { Max = 3, MaxPhone = 2 },
		-- Where NPCs live: Workspace folders (models directly inside) and the keeper tag.
		NpcFolders = { "Npcs", "Townsfolk" },
		NpcTags = { "KeeperLook" },
	},

	-- ── ambient motion ─────────────────────────────────────────────────────
	Sway = {
		Enabled = true,
		-- Parts named Leaves inside these models sway (gathering trees are excluded: GatherFx owns them).
		Models = {
			Tree = "Tree", -- the crown bends around the trunk's foot
			Bush = "Bush",
			Hedge = "Bush",
			FrostShrub = "Bush",
		} :: { [string]: "Tree" | "Bush" },
		PartName = "Leaves",
		-- Wind: blows toward +X / +Z, in slow gusts that roll across the world as a wave.
		WindDirection = Vector3.new(1, 0, 0.45),
		WaveStuds = 70, -- length of one gust wave over the ground
		GustSeconds = 7, -- one gust passes in this time
		Tree = { LeanDegrees = 0.9, FlutterDegrees = 1.4, FlutterHz = 0.55 },
		Bush = { LeanDegrees = 2.2, FlutterDegrees = 2.0, FlutterHz = 0.8 },
		Range = 110, -- studs from the camera
		RangePhone = 70,
		MaxParts = 220, -- nearest parts moved per update
		MaxPartsPhone = 90,
		PhoneHz = 20, -- phones update this often (PC every frame)
		RescanSeconds = { 12, 45 }, -- after join: scan the world for leaves (late builders too)
	},

	Water = {
		Enabled = true,
		-- Parts with these names get a few sun glints dancing on their surface.
		PartNames = { "Water", "TroughWater", "BogPool", "Pond" },
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = C(255, 250, 225),
		RatePer100 = 1.2, -- glints per second per 100 square studs of surface
		MaxRate = 14, -- per part
		NightScale = 0.25, -- moonlight: far fewer
		PhoneScale = 0.6,
		Range = 120, -- studs from the camera: farther pools stop emitting
		Lifetime = NumberRange.new(0.35, 0.8),
		Size = 0.4,
		CheckSeconds = 0.5,
	},
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end
deepFreeze(PolishConfig)

return PolishConfig
