-- Meteor Barrage: summon + impact presentation (cutscene-designer, kind "move": the player keeps control and the HUD).
-- Stage space: origin on the ground under the Mage, -Z points at the target (the target sits ~15 studs down -Z),
-- +X is the Mage's right, +Y up. The first key is the third-person gameplay camera, so nothing jumps in or out.
-- Beats (scene second = cue second): 0.42 summon (staff to the sky), 1.78 impact, 1.95 eruption, 2.9 hand back.
local V = Vector3.new
return {
	name = "meteor_cast",
	kind = "move",
	length = 2.9,
	blendOut = 0.45,
	camera = {
		{ t = 0, cut = true, pos = V(-9, 5.5, 14), look = V(-2.6, 10.1, -4.4), fov = 62, hand = 0 },
		-- the summon: a small lift and tilt toward the sky the meteor comes from, the Mage still in frame
		{ t = 0.62, pos = V(-8.4, 4.8, 12.2), look = V(3.5, 13.5, -14), fov = 58, ease = "out" },
		-- the fall: the frame follows it down onto the target
		{ t = 1.7, pos = V(-8.8, 5.2, 12.6), look = V(0.8, 6.5, -13), fov = 60, ease = "inout" },
		-- the eruption: ease back to show its height and the scattered rocks
		{ t = 2.35, pos = V(-10, 6.2, 15.5), look = V(-1.5, 9, -10), fov = 64, ease = "settle" },
		{ t = 2.9, pos = V(-9.5, 5.9, 14.8), look = V(-2.2, 9.6, -6), fov = 63, ease = "linear" },
	},
	kicks = {
		-- the summon: a light lift as the staff reaches the sky
		{ t = 0.42, push = V(0, 0.15, -0.25), turn = V(-0.5, 0, 0.3), weight = 0.6 },
		-- contact: the blast pushes the camera back, a short ground rumble
		{ t = 1.78, push = V(0, 0.35, 1.5), turn = V(1.6, 0, -1.2), fov = 5, weight = 1.2, rumble = 0.6, rumbleTime = 0.9 },
		-- the eruption: a smaller second blow, roll the other way
		{ t = 1.95, push = V(0, 0.2, 0.5), turn = V(-0.6, 0, 0.8), weight = 0.7 },
	},
	events = {},
}
