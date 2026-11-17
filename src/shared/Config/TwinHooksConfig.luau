--!strict
-- Twin Hooked Blades, the assassin's mirrored pair (Orel 17.11, the same tool as Stormrend /
-- Stormstring / Crystal Staff). Ported from an untrusted generated installer: ONLY its part
-- geometry, materials and colours. NOT ported: its Tool, scripts, remotes, BindableEvent hits,
-- poses, velocity dash, attacks / keys / stats (Twin Slash / Shadow Dash / Fan of Blades /
-- Execution) and every effect (trail, light, particles). Effects come from VFX Studio later, on the
-- "VFX_*" Attachments. The SERVER builds both blades at start (TwinHooksBuilder) into
-- ServerStorage.Models.Weapons.<RightName> / <LeftName>; ModelSwapConfig.WeaponAttach.Assassin puts
-- them in the hands. Each blade: pivot at the grip centre, +Y along the blade.
-- Names follow the DESIGN's sides: the design's right blade (hook toward -X) is "BladeR", its exact
-- mirror (hook toward +X) is "BladeL". With our attach (BladeL in the RIGHT hand, BladeR in the left,
-- both turned 180 on X) each hook curves OUTWARD, as chosen earlier (MAX / QUINN).
-- All numbers BOB PLACEHOLDER / tunable.

local TwinHooksConfig = {
	RightName = "BladeR",
	LeftName = "BladeL",

	-- true: imported models of the same names (ARI's blades) are renamed "<name>_Imported" at server
	-- start (runtime only, never deleted). false: the imported ones win.
	ReplaceImported = true,

	Scale = 1, -- 1 = the design's 2.39-stud blades

	Colors = { -- the design's palette
		Steel = Color3.fromRGB(44, 47, 60),
		Grip = Color3.fromRGB(24, 20, 32),
		Wrap = Color3.fromRGB(46, 33, 64),
		Cyan = Color3.fromRGB(80, 232, 255),
		Violet = Color3.fromRGB(160, 75, 255),
	},
	SteelReflectance = 0.12,

	-- VFX hook points (Attachments on each blade's Handle) for VFX-Studio-authored emitters:
	--   VFX_EdgeTop, VFX_EdgeBottom (the energised cutting edge, near the tip / near the guard),
	--   VFX_Guard, VFX_Pommel, plus VFX_TrailBase / VFX_TrailTip (the design's sweep-trail pair)
}

return TwinHooksConfig
