--!strict
-- HUD and game-feel numbers (client only, purely cosmetic). One table per widget.
-- Gauche placeholders: tune freely, nothing here changes gameplay.

local UiConfig = {
	-- Shared look (Nir 1.12, "like Heroes of Might and Magic"): dark oak panels with gold trim,
	-- serif lettering, jewel accents. Our own art: only gradients, strokes and built-in fonts.
	Theme = {
		-- Font / BodyFont are what widget code asks for; every UiKit screen dresses them in the
		-- serif faces below (UiKit.screen), so old and new widgets look the same.
		Font = Enum.Font.GothamBlack,
		BodyFont = Enum.Font.GothamBold,
		TitleFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Heavy),
		BodyFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold),
		LogoFace = Font.new("rbxasset://fonts/families/GrenzeGotisch.json", Enum.FontWeight.Heavy),
		PanelColor = Color3.fromRGB(44, 32, 24), -- dark oak / leather
		PanelTransparency = 0.12,
		PanelShade = 0.62, -- bottom of the panel gradient (1 = flat)
		StrokeColor = Color3.fromRGB(206, 160, 78), -- gold trim
		StrokeTransparency = 0.1,
		CornerRadius = 6,
		TextColor = Color3.fromRGB(250, 238, 212), -- warm parchment white
		MutedText = Color3.fromRGB(196, 178, 146),
		Gold = Color3.fromRGB(246, 202, 92),
		Red = Color3.fromRGB(226, 78, 66),
		Green = Color3.fromRGB(132, 222, 120),
		Bronze = Color3.fromRGB(120, 80, 42),
		Parchment = Color3.fromRGB(234, 216, 174),
		Ink = Color3.fromRGB(54, 34, 18),
		RowColor = Color3.fromRGB(22, 16, 12), -- inset wells inside a panel
		Ruby = Color3.fromRGB(170, 34, 44),
		Emerald = Color3.fromRGB(38, 140, 78),
		Sapphire = Color3.fromRGB(44, 90, 176),
		Amethyst = Color3.fromRGB(124, 62, 168),
		-- Buttons (UiKit.button): fill colour per style; text is dark on Gold, light on the rest.
		Buttons = {
			Plain = Color3.fromRGB(74, 52, 34),
			Gold = Color3.fromRGB(232, 182, 72),
			Good = Color3.fromRGB(46, 128, 70),
			Danger = Color3.fromRGB(150, 42, 40),
			Off = Color3.fromRGB(52, 44, 38),
		} :: { [string]: Color3 },
		-- Big menus (UiKit.window): gold plaque title, corner gems, a small pop on open / close.
		Window = {
			PlaqueHeight = 34,
			PlaqueColor = Color3.fromRGB(110, 26, 30),
			GemSize = 12,
			OpenFrom = 0.86,
			OpenSeconds = 0.24,
			CloseTo = 0.9,
			CloseSeconds = 0.1,
		},
		DisplayOrder = 4, -- under touch buttons (5)
	},

	-- Button and menu feel (Kat's UI research 4.12, numbers from top Roblox games' menus). Every
	-- button squishes when pressed and springs back on release; disabled ("Off") buttons shake "no".
	-- ButtonFeel.luau applies it to every button on screen; a button with attribute NoFeel = true
	-- (the combat buttons, which have their own pressed look) is skipped.
	ButtonFeel = {
		PressScale = 0.92, -- size while held
		PressSeconds = 0.05, -- squish in (Quad Out): instant
		ReleaseSeconds = 0.14, -- spring back (Back Out): a tiny overshoot
		HoverScale = 1.04, -- mouse over it (PC only; phones have no hover)
		HoverSeconds = 0.08,
		ShakeDegrees = { -5, 5, -3, 3, 0 }, -- the "no" wiggle on an Off button, one step each...
		ShakeStepSeconds = 0.04, -- ...this long
		MinTapPx = 46, -- UiKit.tapPad hit areas reach at least this many real px (44 + rounding: 44 measured 43)
		PadMarginPx = 6, -- ...and always reach this far past every edge: a squish slides the button up to ~4 px (Asta 3, 4.12)
		MaxScreenShare = 0.5, -- wider or taller than this share of the screen = a backdrop, not a button: no squish
	},
	-- The world softly blurs behind a big menu (UiKit.window with blur = true).
	MenuBlur = {
		Size = 14, -- BlurEffect.Size when a menu is open (0-56; 14 = soft, the hero stays readable)
		InSeconds = 0.25,
		OutSeconds = 0.18,
		CheckSeconds = 0.05, -- how often it checks for an open menu
	},

	-- Shop / forge item cards. Phones: on the left, but right of the Menu button and the Quests chip
	-- (Asta 3, 1.12: at x 16 they covered both).
	-- The gear screen (thread "Gauche 6", Nir 2.12: "where is the picture, what is on the hero and
	-- what is in the bag?"). Left: your hero in 3D with the 8 worn-gear sockets around it. Right: the
	-- bag as picture tiles, rarity coloured. Tap a tile = a details card with stats vs what you wear.
	GearBag = {
		Size = Vector2.new(740, 396), -- design size; the screen fit scales it (0.75 on phones; 410 touched the bottom at 874x402)
		IconFolder = "GearIcons", -- ReplicatedStorage folder the server fills (GearIcons)
		ClassWeaponWait = 2, -- seconds before the server copies the class weapons in
		Tile = 76,
		TileGap = 8,
		Socket = 58,
		-- left column of sockets, then right column (paper-doll order)
		LeftSlots = { "Helmet", "Amulet", "Armor", "Cape" },
		RightSlots = { "Weapon", "Shield", "Ring", "Skin" },
		SlotOrder = { "Weapon", "Shield", "Helmet", "Armor", "Cape", "Amulet", "Ring", "Skin" },
		-- each class's own weapon (it shows in the Weapon socket; found weapons enchant it)
		ClassWeapons = {
			Warrior = "Stormrend",
			Archer = "Stormstring Longbow",
			Mage = "Crystal Staff",
			Assassin = "Twin Hooks",
			Tank = "Storm Maces",
		} :: { [string]: string },
		-- the picture camera: degrees turned round / looking down, and the view angle
		IconYaw = 28,
		IconPitch = 14,
		IconFov = 30,
		HeroYaw = 20, -- the hero preview starts turned this far; drag to turn
		DragTurn = 0.6, -- degrees per pixel dragged
		RefreshDelay = 0.35, -- seconds after an equip before the hero preview is re-copied
		NewDot = Color3.fromRGB(255, 214, 90),
		Better = Color3.fromRGB(120, 230, 110),
		Worse = Color3.fromRGB(236, 96, 80),
		-- dark well behind each picture, lit towards the top by the rarity colour
		TileBase = Color3.fromRGB(24, 24, 30), -- near-black slate so the item art pops (reviewer 2.12)
		TileGlow = 0.2, -- 0..1: rarity tint in the dark slot (0.55 hid gold gear; the rim + gem carry the rarity)
		NeonDarken = 0.25, -- Neon parts in pictures become metal this much darker (Neon is flat in a ViewportFrame)
		-- Thread "Make the game's icons look great" (4.12, Asta's 667 captures): gold items vanished on the
		-- gold Legendary wells and dark Epic pieces on the purple ones. A dark round plate behind each
		-- picture, a brighter light and bigger weapons fix the contrast.
		PlateTransparency = 0.3, -- dark disc behind the item (TileBase colour); 1 = off
		PlateSize = 0.86, -- of the tile
		-- Dark pieces (Epic purple shields, black blades) sank into the dark plate (Asta, b0fb08d): those
		-- wells get a lighter, cool grey plate instead. 0 = TileBase, 1 = PlateLight.
		PlateLight = Color3.fromRGB(150, 146, 162),
		PlateLift = { Epic = 0.55, Rare = 0.25 } :: { [string]: number },
		IconAmbient = Color3.fromRGB(190, 182, 170), -- was 150,140,128: dark pieces read as black
		IconLight = Color3.fromRGB(255, 248, 232),
		WeaponFill = 0.92, -- was 0.78: weapons read as thin sticks
		ItemFill = 0.9,
	},

	PromptCards = {
		CompactLeft = 150,
		CompactForgeY = 0.44, -- the tall forge card sits a bit higher, clear of the coin counter
	},

	-- Server notices / hints (StageHud hint line: gear drops, world boss, forge...). Phones: narrower and
	-- wrapped, so a long line never runs under the camera and skill buttons on the right.
	-- Phone Menu sheet (SettingsPanel, Zora 2 2.12): icon tiles cut from ONE uploaded 3x3 icon sheet
	-- (order: Class, Skills, Party / Quests, Hero, Gear / Map, Book, Settings). Roblox stores a
	-- 1536 px upload at 1024, so a cell is 1024 / 3. Image "" = plain name buttons.
	MenuSheet = {
		Image = "rbxassetid://117718318573560", -- 3x3 icon sheet (CreativeClaw, cleaned edges), uploaded 2.12
		Cell = 1024 / 3,
		Inset = 12, -- px trimmed off each cell edge (the icons keep a wide transparent gap)
		TileWidth = 96,
		TileHeight = 84,
		IconSize = 54,
		TextSize = 14,
		Padding = 10,
		Gap = 6,
	},

	-- Zora 2 (2.12, Nir's phone video): at y 200 a two-line notice (72 tall) ran onto the coin counter.
	-- CompactTop = px from the top (StageHud has no UIScale), height = two lines of 18.
	Notices = {
		CompactMaxWidth = 360, -- bug hunt 4: 400 ran under the right-side skill buttons on a phone
		CompactShiftX = -40, -- and the box sits a little left of centre, clear of those buttons
		CompactTextSize = 18,
		CompactHeight = 48,
		CompactTop = 160,
		-- phones while the tutorial card shows (left, x 12-282): beside it, not under (#153 run: under
		-- it, two lines reached the coin counter on a short screen)
		TutorialShiftX = 34, -- bug hunt 4 recheck: box x 285-450, between the card (right edge 282) and Special (x 460)
		TutorialMaxWidth = 165,
		MaxQueued = 3, -- Asta 3.12 (20 notices in 24 s): past this many waiting, the oldest is dropped
		BusySeconds = 1.8, -- each notice's time on screen while more are waiting (else 4 s)
		-- "calm" notices (Welcome back): shown once no menu, Daily Reward card or story line has been up
		-- for this long (PR 238 check: the daily card covered it, and it sat right under Maren's line)
		CalmClearSeconds = 2.5,
		CalmMaxWaitSeconds = 120, -- never held longer than this
	},

	-- Every HUD ScreenGui gets a UIScale: screen short side / ReferenceShortSide, clamped, times the
	-- player's UI size setting. A phone in landscape (~390 px short side) lands near MinScale.
	Scaling = {
		ReferenceShortSide = 720,
		MinScale = 0.75, -- 0.62 made phone text ~8 px (audit 30.11)
		MaxScale = 1.2,
		SizeSteps = { Small = 0.85, Normal = 1, Large = 1.2 } :: { [string]: number },
		CompactShortSide = 600, -- below this the HUD uses its phone layout (UiKit.compact)
	},

	-- Coins (player attribute "Coins", set by RewardService). Hidden until the attribute exists.
	Coins = {
		Attribute = "Coins",
		-- Bottom centre, just above your own health bar (top-right is Roblox's player list).
		Position = UDim2.new(0.5, 0, 1, -120),
		Anchor = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(140, 38),
		-- Gauche 3 (Asta 30.11, iPhone): the bottom stack covered the fight. Phones: a low, thin stack.
		CompactPosition = UDim2.new(0.5, 0, 1, -66),
		CompactSize = UDim2.fromOffset(112, 28),
		-- (count-up length: UiKit.countSeconds, scales with the gain - feel pass 5.12)
		PopScale = 1.25, -- the panel bumps when coins come in
		GainSeconds = 1.2, -- "+N" floats up this long
	},

	-- Your own health: smooth fill, a white "chip" trail that catches up, colour by health left.
	HealthBar = {
		FillTweenSeconds = 0.15,
		ChipDelaySeconds = 0.35, -- the trail waits, then slides down
		ChipTweenSeconds = 0.4,
		ChipColor = Color3.fromRGB(255, 240, 200),
		HighColor = Color3.fromRGB(90, 220, 110), -- above MidRatio
		MidColor = Color3.fromRGB(250, 200, 60),
		LowColor = Color3.fromRGB(235, 70, 70), -- below LowRatio
		MidRatio = 0.6,
		LowRatio = 0.3,
	},

	-- Overhead bars (monsters, NPCs, other players), feel pass 5.12: the same chip trail as your own
	-- bar, a bit quicker (a monster bar is small and fights are fast). Healing just snaps up.
	OverheadHealthBar = {
		FillTweenSeconds = 0.12,
		ChipDelaySeconds = 0.3,
		ChipTweenSeconds = 0.35,
		ChipColor = Color3.fromRGB(255, 235, 190),
	},

	-- Red screen edges when YOU take damage; a slow pulse while low on health.
	Vignette = {
		Color = Color3.fromRGB(200, 20, 20),
		HitTransparency = 0.35, -- edge strength right after a hit (1 = invisible)
		HitFadeSeconds = 0.45,
		MinDamage = 1, -- ignore smaller ticks
		LowHealthRatio = 0.3,
		LowPulseTransparency = 0.55, -- strongest point of the pulse
		LowPulseSeconds = 0.9, -- one in-out cycle
		Thickness = 0.22, -- share of the screen each edge gradient covers
		-- Heartbeat under LowHealthRatio (feel pass 5.12, Nir yes): one lub-dub per pulse. The file
		-- (lo_heartbeat) is one soft thump, peak -12 dB, so it plays loud and twice per beat.
		Heartbeat = {
			Sound = "lo_heartbeat",
			Volume = 0.9,
			AtWave = 0.85, -- the beat lands as the red pulse nears its strongest
			LubPitch = 1,
			DubDelay = 0.2, -- seconds
			DubVolume = 0.65,
			DubPitch = 1.12,
		},
	},

	-- Damage numbers (CombatFeedback): bigger hits = bigger, hits on YOU are red.
	DamageNumbers = {
		BaseSize = Vector2.new(70, 36),
		BigHit = 60, -- damage at which the number reaches MaxScale
		MaxScale = 1.8,
		PopSeconds = 0.08, -- grows in from half size
		OwnDamageColor = Color3.fromRGB(255, 90, 90), -- damage you TAKE
		BigHitColor = Color3.fromRGB(255, 150, 40), -- your hits at or above BigHit
	},

	-- Hits in a row by YOU, each within WindowSeconds of the last.
	Combo = {
		WindowSeconds = 2.2,
		MinToShow = 3,
		Position = UDim2.new(1, -24, 0.42, 0), -- right side, anchored right
		-- Phones (Zora 2, Nir's video 2.12): top-right under the compass row, smaller. At the centre
		-- (0.3) it sat on the kill banners and the creatures' name tags.
		CompactPosition = UDim2.new(1, -16, 0.2, 0),
		CompactTextSize = 28,
		PopScale = 1.3,
		Milestones = { [10] = "Nice!", [25] = "Great!", [50] = "UNSTOPPABLE!" },
	},

	-- Boss bar at the top of the screen while a Boss-role creature lives.
	BossBar = {
		Width = 520,
		Height = 22,
		Top = 0, -- very top, above the stage status line (y 50)
		OverworldTop = 78, -- open world: under the compass, bounty and errand lines, not on them
		Names = { W10 = "The Ashen Warden" } :: { [string]: string }, -- creature type -> shown name
		DefaultName = "Boss",
		FillColor = Color3.fromRGB(200, 50, 60),
		ChipColor = Color3.fromRGB(255, 220, 160),
		WildBossTagName = "EliteTag", -- the wild boss's overhead name, hidden while this bar shows it
		WorldBossPrefix = "WORLD BOSS · ", -- before the hourly world boss's name (WorldBossService)
		-- The open world's mini-boss bar shows within WildShowRange studs and hides past WildHideRange.
		-- Playtest 3.12: at 150 it filled the screen while you only gathered far from the fight. Now about
		-- its leash (55) plus its lightning reach (40): the bar shows when it can actually reach you.
		WildShowRange = 95,
		WildHideRange = 125,
	},

	-- Only players this close to the Stage 1 pad see the big countdown (not someone out in the wild).
	PortalCountdown = { NearPadStuds = 90 },

	-- Victory / defeat panel.
	RunScreens = {
		FadeSeconds = 0.35,
		SummaryWindowSeconds = 3, -- a server "Notice" this close to RunWon is the run summary
		VictoryColor = Color3.fromRGB(255, 205, 70),
		DefeatColor = Color3.fromRGB(235, 70, 70),
		LoseHoldSeconds = 2.8, -- defeat panel stays this long (the retry comes after 3 s)
	},

	-- Class colours: class select cards (name + top band).
	ClassColors = {
		Tank = Color3.fromRGB(120, 170, 255),
		Warrior = Color3.fromRGB(255, 120, 90),
		Archer = Color3.fromRGB(130, 220, 110),
		Mage = Color3.fromRGB(190, 130, 255),
		Assassin = Color3.fromRGB(255, 210, 90),
	} :: { [string]: Color3 },

	-- Title screen on join: the camera circles the first of FocusNames found in workspace.
	Title = {
		Tagline = "Fight together. Forge your legend.",
		FocusNames = { "Town", "Hub" },
		OrbitRadius = 90,
		OrbitHeight = 45,
		LookHeight = 8,
		OrbitSpeed = 0.06, -- radians per second
		-- ScreenGuis switched off while the title is up (back on at PLAY). The rest of the HUD is
		-- hidden by HudVisibility (Hud.HideWhileModal).
		HiddenGuis = { "CharacterSelect" },
	},

	-- HUD ScreenGuis hidden while the title, the class select or settings is open (HudVisibility).
	Hud = {
		-- Zora 2 (Asta Part B 2.12): the compass, the quest lines, the boss bar and the chapter banner all
		-- stacked in the top middle of a phone. While the boss bar or a chapter banner shows, these quest
		-- lines step aside (they must also be in HideWhileModal: HudVisibility is their one writer).
		HideUnderTopBanner = { "StoryLine", "BountyLine", "ErrandLine" },
		-- Playtest 3.12: at the forge the quest lines covered the card's title and coin count, and the
		-- daily card sat on its rows. While one of these side cards is open, these step aside too.
		SideCards = { "ForgeCard", "ShopCard" },
		-- GatherBag too (Asta 3, PR #142: on phones it overlapped the forge card's ARMOR cost line), and
		-- the supplies strip (ShopCard.Supplies, hidden by HudVisibility: it lives in the ShopCard gui).
		HideUnderSideCard = { "StoryLine", "BountyLine", "ErrandLine", "QuestTracker", "DailyCard", "GatherBag" },
		-- Asta 3 (PR #141): a story line card (StoryCard.Line) peeked out from behind the forge card. A
		-- story line wins: the side cards step aside while one is spoken, and come back after.
		HideUnderStoryLine = { "ForgeCard", "ShopCard" },
		-- ...also under the chapter banner (StoryCard.Banner) and the NEW SKILL toast, and for this long after, so the
		-- card doesn't flash back between two lines (Asta 3, PR #142: 0.14 s gap).
		StoryHoldSeconds = 0.3,
		-- Playtest 3.12 (phone): the Menu / Class / Skills and Book / Gear / Map buttons (ScreenGuis at
		-- DisplayOrder 10-25) covered the daily card (9): its title and the day 3-7 icons. While the
		-- card is open these guis step aside, and come back when it closes. They are never off while
		-- their own panel is open (the card does not show then anyway: DailyCard waits for them).
		HideUnderDailyCard = {
			"SettingsPanel",
			"CharacterSelect",
			"SkillLoadout",
			"LegendsBook",
			"GearBag",
			"WorldMap",
		},
		HideWhileModal = {
			"PartyHud",
			"FriendInvite",
			"OwnHealth",
			"CoinCounter",
			"QuestTracker",
			"TownMap",
			"StageHud",
			"ShopCard",
			"ControlsHints",
			"ErrandLine",
			"BossBar",
			"ComboCounter",
			"ZoneBanner",
			"Tutorial",
			"StoryLine",
			"StoryCard",
			"ForgeCard",
			"PortalCountdown",
			"BountyLine",
			"GatherBag",
			"XpBar",
			"TouchCombat", -- Gauche 3: the phone combat cluster drew over the title at 812x375
			"SkillBarHud", -- Gauche 4: both skill buttons' cooldown cards (PC)
			"SkillToast", -- Gauche 4: the "NEW SKILL" card
			"DailyCard",
		},
	},

	-- Town compass (top centre) + minimap (bottom-left, not on phones), out of runs only.
	-- Landmarks: anything tagged "Landmark" (attributes Label, Kind), plus Builtin below unless a
	-- tagged landmark of the same Kind exists.
	Map = {
		Tag = "Landmark",
		CompassWidth = 380,
		CompassTop = 6,
		CompassFov = 180, -- degrees of view across the strip
		CompassLabelGap = 0.24, -- share of the strip width two labels keep apart (nearer one wins)
		MinimapSize = 170,
		MinimapRange = 140, -- studs from you to the minimap's edge
		KindColors = {
			Forge = Color3.fromRGB(255, 150, 60),
			Trainer = Color3.fromRGB(120, 200, 255),
			Portal = Color3.fromRGB(190, 120, 255),
			Shop = Color3.fromRGB(255, 220, 90),
			Gate = Color3.fromRGB(200, 200, 200),
			Gather = Color3.fromRGB(150, 210, 110), -- the grove and the quarry (GatherService)
			Boss = Color3.fromRGB(255, 80, 70), -- the open world's mini-boss while awake (WildEliteService)
			Other = Color3.fromRGB(230, 230, 230),
		} :: { [string]: Color3 },
	},

	-- Full world map (Nir 1.12): a parchment map of the whole open world, opened from Menu > Map,
	-- the Map button / M (PC) or a tap on the compass. Drawn from the configs (zones, roads, town
	-- wall, camps, waystones) plus live markers (you, party, quest goal, bounty, world boss).
	-- Up on the map = the compass's N (-Z), right = E (+X), so the map never disagrees with the compass.
	WorldMap = {
		Min = Vector2.new(-600, -410), -- x/z corner of the drawn world (top-left)
		Max = Vector2.new(320, 600), -- bottom-right (room for labels at the meadow edge)
		ScreenShare = Vector2.new(0.96, 0.9), -- window share of the screen
		MaxSize = Vector2.new(1000, 720), -- window cap on big screens (px)
		SideWidth = 176, -- right column: where you are, zoom, legend
		CompactSideWidth = 150,
		MinZoom = 1, -- 1 = the whole world fits
		MaxZoom = 4,
		ZoomStep = 1.6, -- per tap of + / -
		StartZoom = 1,
		PhoneHeight = 450, -- a screen this short (px) opens closer in like a phone (Studio emulator)
		CloseRoom = 44, -- window width kept free for the close gem on its corner (px)
		CompactStartZoom = 1.8, -- phones open closer in, centred on you
		LabelZoom = 2.4, -- town buildings and other players get labels from this zoom up
		CompactCampLabelZoom = 1.5, -- phones: camp names from this zoom up (the overview is small)
		RoadStep = 12, -- studs between road curve samples
		RoadThickness = { Dirt = 4, Old = 3, Snow = 3, Ash = 3 } :: { [string]: number },
		GridEvery = 100, -- faint ink grid (studs)
		TownStrips = 36, -- the town is filled with this many thin strips (no polygons in Roblox UI)
		RefreshSeconds = 1, -- waystones, quest goal, live landmarks
		Colors = {
			Paper = Color3.fromRGB(232, 212, 166),
			PaperEdge = Color3.fromRGB(186, 152, 98), -- the old, browned rim of the sheet
			Ink = Color3.fromRGB(58, 38, 22),
			InkSoft = Color3.fromRGB(120, 88, 56),
			Meadow = Color3.fromRGB(170, 180, 110),
			Town = Color3.fromRGB(214, 196, 150),
			Wall = Color3.fromRGB(74, 54, 36),
			Lair = Color3.fromRGB(156, 36, 32),
			Waystone = Color3.fromRGB(44, 96, 186),
			WaystoneOff = Color3.fromRGB(140, 126, 102),
			Quest = Color3.fromRGB(222, 164, 28),
			You = Color3.fromRGB(196, 30, 36),
			Ally = Color3.fromRGB(44, 96, 186),
			Boss = Color3.fromRGB(210, 26, 26),
			Fog = Color3.fromRGB(150, 118, 78), -- unexplored land: old, browned, blank parchment
			Treasure = Color3.fromRGB(246, 200, 64), -- hidden treasure not looted yet ("?")
			Looted = Color3.fromRGB(92, 150, 70), -- hidden treasure looted (check mark)
			Roads = {
				Dirt = Color3.fromRGB(128, 90, 54),
				Old = Color3.fromRGB(116, 104, 86),
				Snow = Color3.fromRGB(110, 134, 168),
				Ash = Color3.fromRGB(86, 62, 54),
			} :: { [string]: Color3 },
		},
		ZoneTint = 0.45, -- zone fill = paper blended this far towards the zone's ground colour
		-- Fog of war (WorldFogConfig): transparency of a fog cell by how many cells it is from land you
		-- have seen (1 = touching it), so the edge fades out softly; further away = FogDeep.
		-- The fog's shade steps every FogBand studs away from land you have seen (1 = nearest),
		-- FogDeep past the last step.
		FogFade = { 0.72, 0.5, 0.3, 0.14 } :: { number },
		FogDeep = 0.03,
		FogBand = 16,
		Text = { -- player-facing
			Title = "World Map",
			Button = "Map",
			Here = "You are in",
			Quest = "Quest",
			Bounty = "Bounty",
			Story = "Story", -- Zora 2 (Asta Part B): the story goal had no mark
			Legend = {
				{ Kind = "You", Text = "You" },
				{ Kind = "Quest", Text = "Quest goal" },
				{ Kind = "Lair", Text = "Monster lair" },
				{ Kind = "Waystone", Text = "Waystone" },
				{ Kind = "WaystoneOff", Text = "Not found yet" },
				{ Kind = "Treasure", Text = "Hidden treasure" },
				{ Kind = "Fog", Text = "Unexplored" },
			},
			Zones = { Town = "Town", Meadow = "The Meadow" } :: { [string]: string },
			Center = "Me",
			Mapped = "Mapped {world}%", -- the whole land
			MappedHere = "Mapped {world}% · here {here}%",
		},
	},

	-- First-time tutorial: town -> trainer -> forge -> portal. Saved step (PrefsService); 4 = done.
	Tutorial = {
		ReachStuds = 12, -- this close to a target completes a "visit" step
		DoneStep = 4,
		-- "Skip" saves this instead of DoneStep (still counts as done), so analytics can tell a
		-- skip from a finish. Must be > DoneStep and <= PrefsService's max (20).
		SkipStep = 20,
		Top = 220, -- objective card top (px), under the stage status / banner lines
		-- Phones (Asta 6, 2.12): left edge under the Menu button (12, 60, 44 tall), not top centre
		-- where it hid the fight. Joystick and HP bar stay clear below.
		CompactTop = 112,
		CompactLeft = 12,
		CompactWidth = 270,
		-- A small win at every step (Kat's onboarding research 30.11: first reward within ~20 s, before
		-- any risk). Key = the step just reached. Paid once, by the server, only with proof
		-- (TutorialRewardService): 2 = stood at the gate, 3 = a wild kill, 4 = gathered something.
		Rewards = {
			[2] = { Coins = 10, Xp = 20, Text = "Out the gate!" },
			[3] = { Coins = 25, Xp = 40, Text = "First beast down!" },
			[4] = { Coins = 15, Xp = 20, Text = "First loot!" },
		} :: { [number]: { Coins: number, Xp: number, Text: string } },
		GateProofStuds = 24, -- server: how close to the Gate landmark counts as "at the gate"
		-- Asta 5 (first minute): a new hero should never die or hit a locked gate before their first win.
		-- Wild creatures deal this x damage to a player still in the tutorial (open world only, and only
		-- up to NewcomerMaxLevel, so skipping the gather step can't keep the shield forever).
		NewcomerDamageScale = 0.3, -- Studio 1.12: at 0.5 an idle Lv1 hero still fell to the night den (6 biters) in ~25 s
		NewcomerMaxLevel = 3,
		NewcomerMaxAttackers = 2, -- Asta 6: at most this many wild creatures chase a newcomer at once
		NewcomerMinHealth = 1, -- wild hits never take a newcomer below this (no death before the first win)
		-- At night the drawbridge lowers by itself while a tutorial player is this close to the gate.
		-- It has to START early enough for the bridge to be DOWN when they arrive: the bridge takes
		-- TownConfig.Bridge.RaiseSeconds (5) to move and the town clock ticks every
		-- DayNight.UpdateSeconds (1), so a player walking at about 16.8 studs/s covers about 100
		-- studs in that time. At 45 they reached the water first and fell in (QUINN 2.12). 110 covers
		-- it with a little room, and it only ever applies to a player in the tutorial or held after
		-- it (HoldGateHelpUntilHome), so nobody else sees the bridge move for them.
		NewcomerGateStuds = 110,
		-- ...and the help is HELD after the tutorial ends, until that player has been inside the town
		-- once (DANA 2.12): the last step is finished OUTSIDE the gate, so a player who finishes at
		-- night used to turn around to a shut gate with the help already switched off. Only players
		-- who were in the tutorial this session are held; it ends the moment they are home.
		HoldGateHelpUntilHome = true,
		-- The class picker that opens on a new player's arrival closes itself this long after a pick.
		PickCloseSeconds = 0.8,
		-- After the last step, the story picks up (StoryConfig DoneByTutorial steps) this much later, so
		-- its first lines come after the tutorial's 7 s "You're ready" card.
		StoryHandoffSeconds = 8,
		-- Daylight held on a tutorial player's own screen (Tutorial.luau): the clock stays within these hours.
		DayFrom = 8,
		DayUntil = 17,
		-- The daily reward card waits this long after a tutorial finished this session (ready card 7 s,
		-- then the Elder's lines from StoryHandoffSeconds on).
		DailyAfterSeconds = 26,
		-- Phones: HUD ScreenGuis hidden until the tutorial is done, so one goal is all you see.
		HideOnPhoneUntilDone = { "QuestTracker", "BountyLine", "PartyHud" },
	},

	-- First-time controls card. Shown on your first kit, hides on its own; H brings it back.
	Hints = {
		ToggleKey = Enum.KeyCode.H,
		ShowSeconds = 14,
		TouchShowSeconds = 7, -- phones: shorter, it covers the left-side buttons (tap closes it too)
		Width = 300,
	},
}

return UiConfig
