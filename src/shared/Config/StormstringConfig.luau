--!strict
-- Stormstring Longbow, the archer's bow + quiver + arrow (Orel 17.11, the same tool as Stormrend).
-- Ported from an untrusted generated installer: ONLY its part geometry, materials and colours. Its
-- scripts, Tool, remote, BindableEvent hits, attacks / keys / stats, poses, particles, beams, lights,
-- trails and lightning were NOT ported. Orel's rule: effects come from VFX Studio only, so the models
-- carry named "VFX_*" Attachments (below) where those emitters will be attached later.
-- The SERVER builds the models at start (StormstringBuilder) into ServerStorage.Models:
--   Weapons.<BowName>, Weapons.<QuiverName>, Projectiles.<ArrowName>
-- and the normal paths use them (ModelSwapConfig.WeaponAttach.Archer; arrows drawn by the client).
-- All numbers BOB PLACEHOLDER / tunable.

local StormstringConfig = {
	BowName = "Bow", -- ModelSwapConfig.WeaponAttach.Archer uses these names
	QuiverName = "Quiver",
	ArrowName = "Arrow", -- ModelSwapConfig.ArrowModelName

	-- true: an imported model of the same name (ARI's earlier bow / quiver / arrow) is renamed
	-- "<name>_Imported" at server start (runtime only, never deleted) so the Stormstring set is used.
	-- false: an imported model wins and nothing is built for that slot.
	ReplaceImported = true,

	BowScale = 0.8, -- QUINN: 1.0 was 4.96 studs, taller than her. 1 = the design's 4.9-stud bow (grip pivot at the centre, +Y up the bow)
	QuiverScale = 0.85, -- QUINN. 1 = 2.2-stud quiver body
	ArrowScale = 1, -- 1 = 3-stud arrow (points along -Z, pivot at its centre)

	-- The design's ForceField "halo" shells around the cores, limbs and tips. Off: they read as an
	-- effect (a shimmering aura), which is VFX Studio's job.
	ForceFieldHalos = false,

	Colors = { -- the design's palette
		Energy = Color3.fromHex("#BFF6FF"),
		Cyan = Color3.fromHex("#40D8FF"),
		Purple = Color3.fromHex("#A040FF"),
		PurpleLight = Color3.fromHex("#D9A8FF"),
		Metal = Color3.fromHex("#3A3F58"),
		Trim = Color3.fromHex("#B8C4DC"),
		Wrap = Color3.fromHex("#1D1530"),
	},

	-- VFX hook points (Attachments) for VFX-Studio-authored emitters, by model:
	--   Bow:    VFX_NockTop, VFX_NockBottom (string ends), VFX_StringCentre (the nocking point),
	--           VFX_CoreUpper, VFX_CoreLower, VFX_TipUpper, VFX_TipLower, VFX_ArrowRest
	--   Quiver: VFX_QuiverMouth
	--   Arrow:  VFX_ArrowHead, VFX_ArrowTail, VFX_TrailTop, VFX_TrailBottom (a trail pair at the tail)
}

return StormstringConfig
