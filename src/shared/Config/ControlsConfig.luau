--!strict
-- Touch buttons and gamepad mappings (client only). Every control sends the SAME intents as the
-- keyboard / mouse (CombatInput): the server validates everything as before.
-- Keyboard keys stay in CombatConfig.Client (KitKeys, GuardKey, ReviveKey).

-- One of: "Basic", "Charge" (hold), "Special", "Guard" (hold), "Escape", "Revive" (hold),
-- "Skill1", "Skill2" (the two skill buttons, Gauche 4).
export type Intent = string

export type TouchButton = {
	Intent: Intent,
	Label: string, -- the button's face: one icon (emoji), no words (Nir 30.11: no text clutter)
	-- Offset = the button CENTRE, measured from the bottom-right screen corner, in pixels,
	-- before UIScale. Roblox's own jump button sits in the corner, so the cluster wraps around it.
	-- Arc buttons ignore Offset: the VISIBLE ones fill Touch.Arc's slots in list order.
	Offset: Vector2,
	Size: number, -- pixels (round button), before UIScale
	Arc: boolean?,
}

local ControlsConfig = {
	Touch = {
		Enabled = true, -- shown only on touch devices (UserInputService.TouchEnabled) with a kit
		-- Gauche 3 (Nir 30.11: "too many buttons around Attack, confusing"): ONE big Attack button,
		-- and small icon buttons on an arc around it, shown only when they apply. A plain hold on Attack
		-- keeps attacking, and dragging that same finger turns the camera (Nir 3.12). The heavy hit has
		-- its own 💥 button (Nir 3.12: the old slide-up from Attack was never found).
		-- Arc slots fill in list order, so with 2-3 buttons they sit in the easiest thumb spots.
		Buttons = {
			-- Nir 30.11: no jump for now (default.project.json StarterPlayer CharacterJumpPower 0), so the
			-- Roblox jump button is gone and Attack takes the thumb's home spot in the corner.
			{ Intent = "Basic", Label = "⚔️", Offset = Vector2.new(-115, -80), Size = 104 }, -- tap / hold; drag = camera
			{ Intent = "Charge", Label = "💥", Offset = Vector2.zero, Size = 70, Arc = true }, -- hold = charge, lift = heavy hit
			{ Intent = "Special", Label = "✨", Offset = Vector2.zero, Size = 66, Arc = true },
			{ Intent = "Guard", Label = "🛡️", Offset = Vector2.zero, Size = 66, Arc = true }, -- hold; not the archer
			{ Intent = "Escape", Label = "💨", Offset = Vector2.zero, Size = 74, Arc = true }, -- kits with an escape
			-- Gauche 4: two skill buttons; their icon is the skill on them (Skills screen / SkillSlots).
			-- Every kit shows 💥 + Special + Guard OR Dodge + these 2 = never more than 5 small icons.
			{ Intent = "Skill1", Label = "✦", Offset = Vector2.zero, Size = 70, Arc = true },
			{ Intent = "Skill2", Label = "✦", Offset = Vector2.zero, Size = 70, Arc = true },
			-- Shown only while a Downed ally is in revive range: left of the arc, above the XP / HP bars
			-- (at -45 it sat on the bars' right end, Asta 3 on #229).
			{ Intent = "Revive", Label = "❤️", Offset = Vector2.new(-345, -170), Size = 58 }, -- hold
		} :: { TouchButton },
		-- The arc around Attack (same pixels-before-UIScale as Offset). Clear of the jump button on
		-- phone and iPad (it sits right / above-right of Attack).
		Arc = {
			Center = Vector2.new(-115, -80), -- = the Attack button's centre
			-- Kat 30.11 (phone research): bigger, well-spaced buttons. 136 with 34 degrees between slots
			-- leaves >= 4 px between neighbours, even the 74 px Escape (Asta 3 on #175: 1.1 px).
			Radius = 136,
			-- 180 = straight left, 90 = straight up; 5 slots since the heavy hit has its own button
			-- the last slot at 58 (not 50): it had 0 px to the safe-area edge on iPhones (Asta 3 on #175)
			AnglesDegrees = { 194, 160, 126, 92, 58 },
		},
		-- Nir 3.12: dragging the finger that holds Attack turns the camera, so you can look around
		-- mid-fight with one thumb. Screen pixels, before UIScale.
		CameraDrag = {
			DeadZonePixels = 10, -- a tap that wobbles less than this stays a plain tap
			RadiansPerPixel = 0.02, -- left/right turn: about 1 degree per pixel, like a drag on empty screen
			PitchRadiansPerPixel = 0.01, -- up/down: half (at 0.02 it was 2.3x empty screen, Asta 3 on #175)
			MaxPitchDegrees = 75, -- never past looking this far up or down
		},
		IconFont = Enum.Font.GothamBold,
		-- Scales the whole cluster with the screen's short side: ReferenceShortSide pixels = scale 1.
		ReferenceShortSide = 500,
		RefreshSeconds = 0.25, -- how often button visibility is re-checked (Revive: a Downed ally nearby)
		MinScale = 0.7,
		MaxScale = 1.3,
		Color = Color3.fromRGB(30, 30, 36),
		PressedColor = Color3.fromRGB(255, 230, 120),
		BackgroundTransparency = 0.35,
		PressedTransparency = 0.1,
		TextColor = Color3.fromRGB(255, 255, 255),
		StrokeColor = Color3.fromRGB(255, 255, 255),
		StrokeTransparency = 0.4,
		DisplayOrder = 5,
	},

	-- Gamepad: hold intents (Charge, Guard, Revive) start on press and stop on release.
	-- There is no standalone lock-on action: Special auto-locks onto what you face. R1 = Revive
	-- (BOB default) so every action has a button; change it here.
	Gamepad = {
		[Enum.KeyCode.ButtonR2] = "Basic",
		[Enum.KeyCode.ButtonL2] = "Guard",
		[Enum.KeyCode.ButtonX] = "Charge",
		[Enum.KeyCode.ButtonY] = "Special",
		[Enum.KeyCode.ButtonB] = "Escape",
		[Enum.KeyCode.ButtonR1] = "Revive",
		[Enum.KeyCode.ButtonL1] = "Skill1", -- Gauche 4: skill buttons (keys: ClassSkillConfig)
		[Enum.KeyCode.DPadUp] = "Skill2",
	} :: { [Enum.KeyCode]: Intent },
}

return ControlsConfig
