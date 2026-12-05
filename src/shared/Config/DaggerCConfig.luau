--!strict
-- The Assassin's picked weapon: Dagger C "Reaper hook" (ARI 12-05, art/char/assassin/dagger_c, ids in
-- art/import/assassin-dagger-c-ids.json). Built at server start (DaggerCBuilder) into
-- ServerStorage.Models.Weapons as RightName / LeftName, so the normal weapon path
-- (ModelSwapConfig.WeaponAttach.Assassin) puts one in each hand.
-- Mesh frame (the sample's dagger.js): grip at the origin, blade along +Y, cutting edge / hook toward +X
-- (the left dagger mirrored to -X), thickness Z. A MeshPart is centred on its box, so each piece sits
-- at Centre from the grip (measured from the FBX: x -0.36..1.10, y -0.81..1.98, z +-0.162).

local DaggerCConfig = {
	Enabled = true, -- false = the Twin Hooked Blades again (TwinHooksBuilder)
	RightName = "DaggerC_R",
	LeftName = "DaggerC_L",
	-- ARI 12-05: the sample's daggers are about a third of the hero (rig ~5.9 studs): 1.97 / 2.79 = 0.70
	-- (blade ~1.4, grip ~0.5). Scales the mesh, its Centre and the Hooks (the grip stays the origin).
	Scale = 0.7,
	Size = Vector3.new(1.46, 2.79, 0.3234), -- the uploaded MeshSize (studs, at Scale 1)
	Pieces = {
		DaggerC_R = { MeshId = "78196413943648", Centre = Vector3.new(0.37, 0.585, 0) },
		DaggerC_L = { MeshId = "121773670820713", Centre = Vector3.new(-0.37, 0.585, 0) },
	} :: { [string]: { MeshId: string, Centre: Vector3 } },
	-- the authored SurfaceAppearance (ServerStorage.Models.Surfaces.<this>, assets/models/Surfaces/<this>.rbxmx):
	-- ColorMap = the crimson palette, EmissiveMask = the glow edge. Missing: TextureID palette, no glow.
	-- VFX hook attachments on the Handle (the same names the twin hooks carried, so CombatVFX /
	-- AssassinFX find them), in the right dagger's frame; x is mirrored on the left one.
	Hooks = {
		VFX_EdgeTop = Vector3.new(0.45, 1.75, 0), -- the crimson edge near the tip
		VFX_EdgeBottom = Vector3.new(0.25, 0.4, 0), -- the edge's start at the guard
		VFX_Guard = Vector3.new(0, 0.3, 0),
		VFX_Pommel = Vector3.new(0, -0.6, 0),
		VFX_TrailBase = Vector3.new(0, 0.42, 0),
		VFX_TrailTip = Vector3.new(0, 1.9, 0),
	} :: { [string]: Vector3 },
	-- The grip, from the sample's placeWeapons (assassin.js): the blade runs along the hand's long axis,
	-- which ARI's clips already bend by bR / bL toward forward (sample_to_r15.py); its thickness axis
	-- faces the hand's back (-up in the sample) and the edge the hand's -X. In the hand's frame that is
	-- a 180 turn about Z: blade down past the fingers. Rigged hero: after GripCorrectionDegrees (90, 0, 0);
	-- plain R15: in place of it, so (90, 0, 180).
	RigGripRotationDegrees = Vector3.new(0, 0, 180),
	R15GripRotationDegrees = Vector3.new(90, 0, 180),
	-- The sample's hold, every frame (client DaggerHold, rigged hero only): placeWeapons does NOT keep
	-- the blade along the hand. It bends it from the forearm toward the hero's forward by bR / bL
	-- radians (idle 1.2 / 1.3: down and forward), the edge frame from -up, and sits it PastHand along
	-- the forearm. A weld on the hand can't do that (QUINN 12-05: idle blades crossed at the waist),
	-- so the client re-poses the grip proxy. Per move: the sample's constant bR / bL (assassin.js
	-- MOVES, @1ccd946d), held MoveSeconds after the cast, then blended back to Idle.
	Hold = {
		Enabled = true,
		Idle = { R = 1.2, L = 1.3 },
		Moves = {
			AS1 = { R = 0.4, L = 0.4 },
			AS2 = { R = 0.4, L = 1.2 },
			AS3 = { R = 1.2, L = 1.2 },
			AS4 = { R = 1.4, L = 1.4 },
			AS5 = { R = 0.4, L = 1.3 },
			AS6 = { R = 1.1, L = 1.2 },
			AS7 = { R = 0.4, L = 0.4 },
		} :: { [string]: { R: number, L: number } },
		MoveSeconds = 1.2, -- BOB PLACEHOLDER: about the clips' length to the recovery
		BlendSeconds = 0.12, -- bend change per switch (radians blend over this)
		PastHand = 0.14, -- studs along the forearm past the hand bone (sample 0.2 x Scale 0.7)
		MaxDistance = 150, -- studs from the camera; farther heroes keep the server's weld
	},
	SurfaceTemplate = "DaggerC",
	ColorMap = "93474603991888", -- Dagger_C_palette.png (fallback TextureID only)
	EmissiveStrength = 3,
	-- the twin hooks the daggers stand in for (used when a dagger cannot be built: never empty hands)
	FallbackRight = "BladeL",
	FallbackLeft = "BladeR",
}

return DaggerCConfig
