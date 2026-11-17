--!strict
-- Camera options (Orel, 16.11): free 3rd-person orbit + zoom by default; first person is OPTIONAL
-- (a toggle, never forced). Placeholder numbers and key.

local CameraConfig = {
	ToggleKey = Enum.KeyCode.B, -- PLACEHOLDER: switch 3rd person <-> first person

	-- Third person: mouse/right-drag orbits, wheel/pinch zooms between these (studs).
	ThirdPersonMinZoom = 4, -- above first-person distance, so scrolling in never forces first person
	ThirdPersonMaxZoom = 30,
	ThirdPersonStartZoom = 12,

	-- First person: weapon parts on your own character are hidden for you (others still see them).
	HiddenInFirstPerson = { "KitWeapon", "SwappedVisual" }, -- models inside the character hidden locally

	-- Third person: your own model (swapped visual + kit weapons) fades out for YOU when the camera
	-- comes this close to your head (e.g. backed into a wall), so it never sits inside the model.
	-- MAX 17.11 (video): at 2 / 0.75 a camera pinned at a wall stayed 70-80% faded (a ghost body).
	FadeStartDistance = 4, -- studs: starts fading
	FadeFullDistance = 2, -- studs: fully hidden (1.0, particles and beams off too)
	SwitchSeconds = 0.2, -- 1st <-> 3rd person: the zoom eases over this long

	ShowHint = true,
	HintText = "B: first / third person",

	-- Touch devices: an on-screen toggle button (top right, clear of the jump button and joystick).
	TouchButtonSize = 56, -- pixels
	TouchButtonOffset = Vector2.new(-16, 90), -- from the top-right corner (below Roblox's top bar)
	TouchButtonTextFirst = "1st",
	TouchButtonTextThird = "3rd",

	-- Camera shake (Orel's approved hit-feedback reference; MAX 17.11). Client only, YOUR camera,
	-- only on YOUR impactful moments (never on every basic hit). Uses the vendored VFX Studio
	-- CameraShaker (Shared.Vendor.CameraShaker); each kind copies the numbers of the plugin preset
	-- it is named after (CameraShakePresets), times Scale. BOB PLACEHOLDER / tunable.
	CameraShake = {
		Enabled = true, -- master toggle
		Scale = 0.5, -- x the preset magnitude (subtle)
		Cooldown = 0.4, -- seconds between two shakes of any kind
		ExplosionRadius = 30, -- studs: a slam / leap landing this close to you shakes your camera
		-- "Explosion" landings (besides the warrior's combo finisher, Skybreaker):
		ExplosionActions = { "TankEarthBreaker", "W9_Leap" },
		Kinds = {
			-- landing YOUR charged hit or a combo finisher (preset "Hit")
			Hit = {
				Magnitude = 1,
				Roughness = 3,
				FadeIn = 0.1,
				FadeOut = 1,
				Position = Vector3.new(0.1, 0.1, 0.1),
				Rotation = Vector3.new(2, 1.05, 1.05),
			},
			-- YOU are knocked down (preset "Bump")
			Bump = {
				Magnitude = 2.5,
				Roughness = 4,
				FadeIn = 0.1,
				FadeOut = 0.75,
				Position = Vector3.new(0.15, 0.15, 0.15),
				Rotation = Vector3.new(1, 1, 1),
			},
			-- a big slam lands near you (preset "Explosion")
			Explosion = {
				Magnitude = 2.5,
				Roughness = 6,
				FadeIn = 0,
				FadeOut = 0.9,
				Position = Vector3.new(0.25, 0.25, 0.25),
				Rotation = Vector3.new(3.5, 1, 1),
			},
		},
	},

	-- Hit-stop (ours; VFX Studio has none): a tiny COSMETIC pause of YOUR OWN weapon swing and its
	-- emitters when YOUR charged hit / combo finisher connects. Never the server, input or anyone else.
	HitStop = {
		Enabled = true,
		Seconds = 0.05,
	},
}

return table.freeze(CameraConfig)
