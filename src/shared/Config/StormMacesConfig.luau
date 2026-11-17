--!strict
-- Storm Maces, the tank's paired flanged ball-maces (Orel 17.11, the same tool as Stormrend /
-- Stormstring / Crystal Staff / Twin Hooks). Ported from an untrusted generated installer: ONLY its
-- part geometry, materials and colours. NOT ported: its Tool, scripts, remotes, BindableEvents,
-- poses, attacks / keys / stats (Mace Swing / Seismic Charge / Shockwave Spin / Earthshatter) and
-- every effect (sparks, arcs, mist, burst, light, trail). Effects come from VFX Studio later, on the
-- "VFX_*" Attachments. The SERVER builds both maces at start (StormMacesBuilder) into
-- ServerStorage.Models.Weapons.<RightName> / <LeftName>; ModelSwapConfig.WeaponAttach.Tank mounts
-- them CROSSED ON THE BACK (Orel's standing order). Each mace: pivot at the grip centre, +Y up.
-- All numbers BOB PLACEHOLDER / tunable.

local StormMacesConfig = {
	RightName = "MaceR", -- the design's right-hand mace (side = 1)
	LeftName = "MaceL", -- its exact mirror (side = -1)

	-- true: imported models of the same names are renamed "<name>_Imported" at server start
	-- (runtime only, never deleted). false: the imported ones win.
	ReplaceImported = true,

	Scale = 0.8, -- 1 = the design's ~4.6-stud mace (pommel -1.02 .. head top +3.70 from the grip)

	-- The design's ForceField "EnergyShell" around each head. Off: a shimmering aura reads as an
	-- effect, which is VFX Studio's job.
	ForceFieldShell = false,

	Colors = { -- the design's palette
		Energy = Color3.fromRGB(110, 236, 255),
		Core = Color3.fromRGB(236, 255, 255),
		Arc = Color3.fromRGB(168, 92, 255),
		Steel = Color3.fromRGB(58, 62, 72),
		Trim = Color3.fromRGB(112, 120, 134),
		Grip = Color3.fromRGB(38, 31, 28),
		Cord = Color3.fromRGB(78, 64, 56),
	},

	-- VFX hook points (Attachments on each mace's Grip root) for VFX-Studio-authored emitters:
	--   VFX_HeadCore (the head's centre), VFX_HeadTop / VFX_HeadBottom (the design's trail pair),
	--   VFX_StormCore (the small core on top), VFX_Haft, VFX_Pommel
}

return StormMacesConfig
