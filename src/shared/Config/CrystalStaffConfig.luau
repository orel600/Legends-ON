--!strict
-- Crystal Staff, the mage's staff (Orel 17.11, the same tool as Stormrend / Stormstring).
-- Ported from an untrusted generated installer: ONLY its part geometry, materials and colours, plus
-- the design's slow idle motion (the floating crystal bobs and turns, five shards orbit it) as a
-- client-side spin of those parts. NOT ported: its Tool, scripts, remote, BindableEvents, poses,
-- attacks / keys / stats (Arcane Bolt / Barrage / Nova / Cataclysm) and every effect (light,
-- particles, arcs, rings). Effects come from VFX Studio later, on the "VFX_*" Attachments.
-- The SERVER builds it into ServerStorage.Models.Weapons.<ModelName> at start (CrystalStaffBuilder);
-- ModelSwapConfig.WeaponAttach.Mage puts it in the right hand. Pivot = the grip centre, +Y up.
-- All numbers BOB PLACEHOLDER / tunable.

local CrystalStaffConfig = {
	ModelName = "Staff", -- ModelSwapConfig.WeaponAttach.Mage uses this name
	Tag = "CrystalStaff", -- CollectionService tag on the model (the client spin finds it by this)

	-- true: an imported model of the same name (ARI's staff) is renamed "<name>_Imported" at server
	-- start (runtime only, never deleted) so the Crystal Staff is used. false: the imported one wins.
	ReplaceImported = true,

	Scale = 0.8, -- 1 = the design's 5.62 studs (-2.10 .. +3.52 from the grip); 0.8 = 4.5 studs

	Colors = { -- the design's palette
		Shaft = Color3.fromRGB(32, 24, 42),
		Leather = Color3.fromRGB(56, 38, 34),
		LeatherDark = Color3.fromRGB(30, 20, 19),
		Trim = Color3.fromRGB(128, 132, 158),
		Rune = Color3.fromRGB(150, 90, 255),
		Crystal = Color3.fromRGB(64, 128, 255),
		CrystalAlt = Color3.fromRGB(140, 90, 255),
		Core = Color3.fromRGB(222, 204, 255),
		Shard = Color3.fromRGB(110, 150, 255),
	},

	CrystalHeight = 2.62, -- design studs above the grip: the floating crystal's centre
	Shards = { Count = 5, Radius = 0.95 }, -- design studs

	-- The design's idle motion (client only, every client, purely visual). Rates in radians / second.
	-- OFF (MAX 17.11, Orel: "VFX Studio ONLY for effects and movement"): the crystal / shard motion
	-- will come from VFX Studio's own motion scripts, driving the CrystalFloat / ShardOrbit Motor6Ds
	-- (the hook points). Off = a static staff; this fallback stays for comparison only.
	Spin = {
		Enabled = false,
		MaxDistance = 80, -- studs from the camera; farther staffs stay still
		FloatBob = 0.07, -- design studs up/down
		FloatBobRate = 2.1,
		CrystalTurnRate = 0.9,
		ShardOrbitRate = 1.4,
		ShardBob = 0.14, -- design studs
		ShardBobRate = 1.8,
		ShardSelfTurnRate = 2.4,
	},

	-- VFX hook points (Attachments) for VFX-Studio-authored emitters:
	--   VFX_CrystalCore (on the floating crystal, moves with it), VFX_StaffTip (above the crystal),
	--   VFX_ShardRing (the orbit centre), VFX_Foot (the pommel end)
}

return CrystalStaffConfig
