-- Meteor Barrage: summon + seven impacts (cutscene-designer, kind "move": the player keeps control and the HUD).
-- Stage space as meteor_cast: origin on the ground under the Mage, -Z at the target (~15 studs), +X right, +Y up.
-- The first key is the third-person gameplay camera. Impacts (from Meteor5.BARRAGE): 1.55 1.75 1.90 2.10 2.25 2.50,
-- the big one 2.95 (size 17). Small rocks get small blows that alternate their roll; the last one gets the real kick.
local V = Vector3.new
return {
	name = "meteor_barrage",
	kind = "move",
	length = 4.1,
	blendOut = 0.5,
	camera = {
		{ t = 0, cut = true, pos = V(-9, 5.5, 14), look = V(-2.6, 10.1, -4.4), fov = 62, hand = 0 },
		-- the summon: lift and tilt to the sky so the incoming rocks read as a rain, the Mage still in frame
		{ t = 0.7, pos = V(-8.6, 4.6, 12.6), look = V(4, 14, -16), fov = 64, ease = "out" },
		-- the rain comes down: the frame follows it onto the field, a little wider to hold the spread
		{ t = 1.6, pos = V(-9.4, 5.6, 13.6), look = V(0, 6.5, -14), fov = 66, ease = "inout" },
		{ t = 2.8, pos = V(-9.2, 5.4, 13.2), look = V(0.4, 6, -14), fov = 65, ease = "linear" },
		-- the big one: ease back for the eruption's height
		{ t = 3.45, pos = V(-10.4, 6.4, 16), look = V(-1.5, 9.2, -10), fov = 66, ease = "settle" },
		{ t = 4.1, pos = V(-10, 6.1, 15.4), look = V(-2, 9.6, -6), fov = 64, ease = "linear" },
	},
	kicks = {
		{ t = 0.42, push = V(0, 0.15, -0.25), turn = V(-0.5, 0, 0.3), weight = 0.6 },
		{ t = 1.55, push = V(0, 0.15, 0.5), turn = V(0.6, 0, -0.6), weight = 0.7, rumble = 0.25, rumbleTime = 0.4 },
		{ t = 1.75, push = V(0, 0.1, 0.4), turn = V(0.5, 0, 0.6), weight = 0.65 },
		{ t = 1.9, push = V(0, 0.18, 0.6), turn = V(0.7, 0, -0.7), weight = 0.7, rumble = 0.3, rumbleTime = 0.4 },
		{ t = 2.1, push = V(0, 0.1, 0.4), turn = V(0.5, 0, 0.6), weight = 0.65 },
		{ t = 2.25, push = V(0, 0.16, 0.55), turn = V(0.6, 0, -0.6), weight = 0.7, rumble = 0.3, rumbleTime = 0.4 },
		{ t = 2.5, push = V(0, 0.1, 0.4), turn = V(0.5, 0, 0.6), weight = 0.65 },
		{ t = 2.95, push = V(0, 0.5, 2.3), turn = V(2.3, 0, -1.6), fov = 8, weight = 1.5, rumble = 0.9, rumbleTime = 1.3 },
		{ t = 3.14, push = V(0, 0.2, 0.5), turn = V(-0.6, 0, 0.8), weight = 0.7 },
	},
	events = {},
}
