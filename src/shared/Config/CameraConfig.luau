--!strict
-- Camera options (Orel, 16.11): free 3rd-person orbit + zoom by default; first person is OPTIONAL
-- (a toggle, never forced). Placeholder numbers and key.

local CameraConfig = {
	ToggleKey = Enum.KeyCode.B, -- PLACEHOLDER: switch 3rd person <-> first person

	-- Third person: mouse/right-drag orbits, wheel/pinch zooms between these (studs).
	ThirdPersonMinZoom = 4, -- above first-person distance, so scrolling in never forces first person
	ThirdPersonMaxZoom = 40,
	-- Gauche 25.11 (Nir, phone): further back so you see where you hit and who hits you. Each spawn
	-- eases the camera out to this distance; pinch/wheel still zooms freely between Min and Max.
	ThirdPersonStartZoom = 20,
	-- Gauche 3 (audit 30.11): on a phone 20 is too far (tiny characters); phones use these instead.
	CompactStartZoom = 14,
	CompactMaxZoom = 28,

	-- First person: weapon parts on your own character are hidden for you (others still see them).
	HiddenInFirstPerson = { "KitWeapon", "SwappedVisual", "KitArmor", "WornGear" }, -- models inside the character hidden locally

	-- Third person: your own model (swapped visual + kit weapons) fades out for YOU when the camera
	-- comes this close to your head (e.g. backed into a wall), so it never sits inside the model.
	-- MAX 17.11 (video): at 2 / 0.75 a camera pinned at a wall stayed 70-80% faded (a ghost body).
	FadeStartDistance = 4, -- studs: starts fading
	FadeFullDistance = 2, -- studs: fully hidden (1.0, particles and beams off too)
	SwitchSeconds = 0.2, -- 1st <-> 3rd person: the zoom eases over this long

	ShowHint = true,
	HintText = "B: first / third person",

	-- Touch devices: an on-screen toggle button (top right, clear of the jump button and joystick).
	-- Nir 3.12: no first-person button on phones (clutter nobody used); B still toggles on a keyboard.
	TouchButtonEnabled = false,
	TouchButtonSize = 56, -- pixels
	TouchButtonOffset = Vector2.new(-16, 90), -- from the top-right corner (below Roblox's top bar)
	TouchButtonTextFirst = "1st",
	TouchButtonTextThird = "3rd",
	-- Camera vs walls / trees: in the open world obstacles fade (Invisicam), in town and the arena the
	-- camera zooms in front of walls as before (Asta 6, 2.12).
	OverworldOcclusion = Enum.DevCameraOcclusionMode.Invisicam,
	TownOcclusion = Enum.DevCameraOcclusionMode.Zoom,
	-- Noelle 7 (2.12 quality audit): props the Roblox camera can't see (CanQuery or CanCollide off: camp
	-- tents, trunks, treasure rocks, pines) turn see-through for you while they block the view
	-- (client ViewFade). Only parts inside these workspace folders.
	PropFade = {
		-- New-player audit 5.12 (Asta, phone): the camera sat inside gather trees, rocks and ice crystals
		-- all run long. "Gathering" was never on this list. Its stumps and cut faces stay with GatherFx.
		Folders = { "WildLands", "WorldDiscovery", "WorldZones", "WorldScenery", "WorldRoads", "Town", "Gathering" },
		SkipNames = { CutFace = true, Stump = true } :: { [string]: boolean }, -- GatherFx fades these itself (never two writers)
		MinSize = 1.5, -- studs (largest side): smaller bits never block a view
		MaxSize = 60, -- studs: ground slabs and horizon pieces are never faded
		Cell = 24, -- studs: flat grid; a part sits in every cell its bounding circle touches
		Margin = 0.8, -- studs round a part that still count as blocking
		-- Zora 2 (Nir's phone video 2.12, 1.9 s): swinging the camera in town brushed a stall awning; it
		-- was not between the camera and the hero, so it never faded and filled the screen. Any of these
		-- parts this close to the camera lens fades too.
		NearCamera = 2.5, -- studs from the camera to the part's box
		-- Solid parts (trunks, rocks) the Roblox camera leaves alone when they are beside the lens, not
		-- between it and you (Asta's #160 run: a trunk filled the left of a phone screen). Wider: a
		-- trunk a few studs off the lens already covers a third of a phone screen.
		NearCameraSolid = 5,
		-- Tree crowns (FadeNear): Asta's #165 run had crowns 5-8 studs off the lens over 2/3 of the screen.
		NearCameraCrown = 9,
		KneeDrop = 1.8, -- studs below the root: a second line to your knees (low tents in front of you)
		KneeMinThickness = 0.6, -- studs: thinner pieces (flat ground patches) never fade for the knee line
		LineShare = 0.9, -- check the camera-to-head line only this far: what you stand in stays solid
		MaxCameraDistance = 60, -- studs
		SeeThrough = 0.75, -- same as the falling tree pieces (GatherFx)
		CheckSeconds = 1 / 15,
	},
	TouchButtonColor = Color3.fromRGB(52, 36, 26), -- dark wood, like the Menu button
	-- Playtest 3.12: entering Stage 1 the camera kept its old angle and looked the hero in the face.
	-- When your hero is moved this far in one frame (arena start, next room, waystone), the camera
	-- swings behind the hero, at the same zoom and a slight look-down (client TeleportCamera).
	TeleportSnap = { Distance = 40, PitchDegrees = 18 },
	TouchButtonTextColor = Color3.fromRGB(245, 232, 205),
	TouchButtonRimColor = Color3.fromRGB(214, 172, 92), -- gold rim

	-- Camera shake (Orel's approved hit-feedback reference; MAX 17.11). Client only, YOUR camera,
	-- only on YOUR impactful moments (never on every basic hit). Uses the vendored VFX Studio
	-- CameraShaker (Shared.Vendor.CameraShaker); each kind copies the numbers of the plugin preset
	-- it is named after (CameraShakePresets), times Scale. BOB PLACEHOLDER / tunable.
	CameraShake = {
		Enabled = true, -- master toggle
		Scale = 0.5, -- x the preset magnitude (subtle)
		Cooldown = 0.4, -- seconds between two shakes; a STRONGER kind may still override inside it
		Priority = { Light = 0, Hit = 1, Bump = 2, Explosion = 3 }, -- MAX 17.11: Explosion > Bump > Hit
		-- "Hit" shakes only for YOUR charged actions that deal damage themselves (lingering wall ticks
		-- never: their action has Damage 0) and these NAMED finishers (MAX 17.11), never for every
		-- kit's last basic combo step:
		HeavyWarriorFinisher = true, -- Skybreaker (the warrior's last combo step; the id follows Q1)
		HeavyActions = { "TankEarthBreaker", "ArcherPierce", "AssassinBackstab", "MageCollapse", "SkillEmberSlash" },
		-- The mage has no big direct hit to name yet: its combo steps are equal, MageWall / MageCold
		-- deal no direct damage. Add an id here if one comes.
		ExplosionRadius = 30, -- studs: a slam / leap landing this close to you shakes your camera
		-- "Explosion" landings (besides the warrior's combo finisher, Skybreaker):
		ExplosionActions = { "TankEarthBreaker", "W9_Leap", "MageCollapse" },
		-- Gauche 3 (Nir 30.11: hits felt like nothing): a tiny tap on EVERY hit YOU land (basic too).
		LightOnEveryHit = true,
		Kinds = {
			Light = {
				Magnitude = 0.6,
				Roughness = 8,
				FadeIn = 0,
				FadeOut = 0.15,
				Position = Vector3.new(0.05, 0.05, 0.05),
				Rotation = Vector3.new(0.6, 0.4, 0.4),
			},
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
		-- Combat feel 2.12: 0.03 s was 2 frames at 60 fps, too short to feel (Asta 3); top action RPGs
		-- sit around 4-5 frames on a normal hit.
		Seconds = 0.08,
		LightSeconds = 0.06, -- Gauche 3: a shorter pause on every other hit you land
		-- Nir 5.12 hit-feel pass: the monster YOU hit freezes for the same pause (client HitStopTargets),
		-- so both sides of the impact stop together, as in top action RPGs. Your screen only.
		TargetFreeze = true,
		TargetTrackSpeed = 0, -- clip speed while frozen (0 = a full hold)
	},
}

return table.freeze(CameraConfig)
