--!strict
-- Arm poses for characters WITHOUT a rigged visual (the plain R15 avatar: a place without
-- ServerStorage.Models.Characters, e.g. a Rojo-built test place). Rigged visuals use AnimationConfig
-- clips instead and are skipped. Client only, purely visual: it tweens the R15 shoulder joints.
-- Angles are degrees around the shoulder (X: + raises the arm forward, 90 = straight ahead).

export type KitPose = {
	Arms: { string }, -- "Right" / "Left": which shoulders move
	Windup: Vector3, -- pose reached at the end of the windup (also held while Charging)
	Strike: Vector3, -- pose reached at the end of the active phase
}

local R15PoseConfig = {
	Enabled = true,
	Kits = {
		Warrior = { Arms = { "Right" }, Windup = Vector3.new(150, 0, 0), Strike = Vector3.new(35, 0, 0) },
		Tank = { Arms = { "Right", "Left" }, Windup = Vector3.new(150, 0, 0), Strike = Vector3.new(30, 0, 0) },
		Mage = { Arms = { "Right" }, Windup = Vector3.new(60, 0, 0), Strike = Vector3.new(105, 0, 0) },
		Assassin = { Arms = { "Right", "Left" }, Windup = Vector3.new(40, 0, 0), Strike = Vector3.new(100, 0, 0) },
		Archer = { Arms = { "Left", "Right" }, Windup = Vector3.new(90, 0, 0), Strike = Vector3.new(90, 0, 0) },
	} :: { [string]: KitPose },
	Guard = Vector3.new(80, 0, 0), -- both arms, while Guarding
	MinPhaseSeconds = 0.06, -- a phase tween is never shorter than this
	ReturnSeconds = 0.2, -- back to rest after a state (Charging / Guarding) ends
}

return R15PoseConfig
