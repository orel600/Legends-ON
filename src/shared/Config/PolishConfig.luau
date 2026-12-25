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
		-- ONE GLOW OWNER (LO-STAGE0 item 3, 12-25): PostGlow is the only code that makes a screen Bloom /
		-- SunRays. Town and Meadow keep the numbers TownAmbience used to give them (TownDressingConfig.Glow,
		-- tuned in Studio 30.11, now marked superseded there). On a low graphics setting or Polish_Off
		-- there is no code glow at all (only a place file's own template Bloom / SunRays, if any).
		-- (Asta 4.12: 0.7 / threshold 0.95 at night blew out chickens, fruit and lamp halos.)
		Zones = {
			Town = { Day = glow(0.35, 28, 1.8, 0.05, 0.7), Night = glow(0.14, 28, 1.8, 0, 0.7) },
			Meadow = { Day = glow(0.35, 28, 1.8, 0.05, 0.7), Night = glow(0.14, 28, 1.8, 0, 0.7) },
			Frostfang = { Day = glow(0.25, 24, 1.8, 0.04, 0.7), Night = glow(0.55, 28, 1.1, 0, 0.5) },
			Ember = { Day = glow(0.6, 32, 1.0, 0.025, 0.4), Night = glow(0.9, 34, 0.85, 0, 0.4) },
		} :: { [string]: ZoneGlow },
		Default = "Meadow", -- no Zone attribute yet (join), or an area without its own entry
		-- Orel's arena run. Asta 4.12: 0.6 / threshold 0.9 made the green HP bars glow into a haze
		-- over the hero; the threshold now sits above UI-bright billboards.
		Run = glow(0.35, 28, 1.5, 0, 0.5),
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
		-- Asta 4.12: by day ZoneInk and Ink were hard to tell from Off; the light night line read as a
		-- glowing sticker edge. Default Off until Nir picks; the night line is now dark and faint.
		-- A/B switch, live (no respawn): ReplicatedStorage attribute Polish_OutlineStyle = "Ink" /
		-- "ZoneInk" / "Off" overrides Style while set (PolishQuality.outlineStyle).
		Style = "Off" :: "ZoneInk" | "Ink" | "Off",
		Ink = C(28, 24, 30),
		ZoneInk = {
			Town = C(44, 30, 24), -- warm brown ink (timber and cobble)
			Meadow = C(26, 38, 22), -- deep leaf green
			Frostfang = C(22, 30, 52), -- cold navy
			Ember = C(52, 18, 14), -- dried-blood maroon
		} :: { [string]: Color3 },
		-- At night the line stays the dark ink but fades almost away (a light line glowed like a
		-- sticker edge, Asta 4.12): heroes at night are read by PlayerLight / CharacterNightFill.
		NightTransparency = 0.85, -- the line's closest transparency at full night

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
		RatePer100 = 2.5, -- glints per second per 100 square studs of surface
		MaxRate = 30, -- per part
		NightScale = 0.25, -- moonlight: far fewer
		PhoneScale = 0.6,
		Range = 120, -- studs from the camera: farther pools stop emitting
		Lifetime = NumberRange.new(0.35, 0.8),
		Size = 0.9, -- Asta 4.12: 0.4 was too small to see on the moat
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
