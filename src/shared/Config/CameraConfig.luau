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
}

return table.freeze(CameraConfig)
