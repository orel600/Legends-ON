--!strict
-- Touch buttons and gamepad mappings (client only). Every control sends the SAME intents as the
-- keyboard / mouse (CombatInput): the server validates everything as before.
-- Keyboard keys stay in CombatConfig.Client (KitKeys, GuardKey, ReviveKey).

-- One of: "Basic", "Charge" (hold), "Special", "Guard" (hold), "Escape", "Revive" (hold), "Skill".
export type Intent = string

export type TouchButton = {
	Intent: Intent,
	Label: string, -- short player-facing text (English)
	-- Offset = the button CENTRE, measured from the bottom-right screen corner, in pixels,
	-- before UIScale. Roblox's own jump button sits in the corner, so the cluster wraps around it.
	Offset: Vector2,
	Size: number, -- pixels (round button), before UIScale
}

local ControlsConfig = {
	Touch = {
		Enabled = true, -- shown only on touch devices (UserInputService.TouchEnabled) with a kit
		-- BOB PLACEHOLDER layout: thumb arc to the left of / above the jump button.
		Buttons = {
			{ Intent = "Basic", Label = "Attack", Offset = Vector2.new(-150, -30), Size = 96 },
			{ Intent = "Charge", Label = "Heavy", Offset = Vector2.new(-255, -40), Size = 76 }, -- hold
			{ Intent = "Special", Label = "Special", Offset = Vector2.new(-200, -135), Size = 76 },
			-- QUINN: was (-100, -175) and overlapped the iPad jump button (~25 px); now above it.
			{ Intent = "Guard", Label = "Guard", Offset = Vector2.new(-90, -215), Size = 76 }, -- hold
			{ Intent = "Escape", Label = "Dodge", Offset = Vector2.new(-290, -140), Size = 64 }, -- kits with an escape
			-- QUINN: was (-30, -270): hit the "1st" camera toggle on phones and the right edge. Now at the
			-- low left end of the cluster; shown only while a Downed ally is in revive range.
			{ Intent = "Revive", Label = "Revive", Offset = Vector2.new(-355, -50), Size = 60 }, -- hold
			-- Gauche 3: the weapon skill (only while your Armory weapon carries one); cooldown shown on it.
			{ Intent = "Skill", Label = "Skill", Offset = Vector2.new(-185, -240), Size = 72 },
		} :: { TouchButton },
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
		[Enum.KeyCode.ButtonL1] = "Skill", -- Gauche 3: weapon skill
	} :: { [Enum.KeyCode]: Intent },
}

return ControlsConfig
