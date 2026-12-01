--!strict
-- Market dressing (server MarketDressing, after TownDressing): the gate market square in the
-- forecourt, a timber "MARKET" arch at the head of the market street, strings of paper lanterns that
-- light up at night, a hanging icon sign beside every stall, and trodden-earth pads under the street
-- stalls. The stalls themselves are TownConfig.Stalls (the four gate-market stalls are at its end).
-- Cosmetic only. Lanterns glow through the "TownNightGlow" tag (client TownLife); only Lights.Max of
-- them get a real PointLight (phones).

local C = Color3.fromRGB

export type LanternString = {
	From: Vector3, -- anchor points (world, y = height of the rope ends)
	To: Vector3,
	Sag: number, -- how far the middle hangs below the ends (studs)
	Lanterns: number,
}

local MarketConfig = {
	Enabled = true,

	-- Cobbled square around the forecourt road (centre x/z, size x/z). Its top sits RaiseTop above the
	-- street top so it never flickers against the road under it.
	GateSquare = { Center = Vector2.new(0, -168), Size = Vector2.new(44, 36), RaiseTop = 0.02 },

	-- Trodden earth under the market street stalls (stalls 1..PadStalls), a bit bigger than the stall.
	PadStalls = 6,
	PadSize = Vector2.new(13, 10), -- along the counter, front to back
	PadColor = C(132, 104, 74),

	-- Timber arch over the street where the forecourt meets the market street.
	Arch = {
		Position = Vector3.new(0, 0, -149.5),
		HalfWidth = 9.6, -- post centres at +-this (the street is 18 wide)
		Height = 12.5,
		Text = "MARKET",
		SignSize = Vector2.new(8, 2),
		BannerColors = { C(152, 30, 40), C(214, 170, 62) },
	},

	-- Tall poles at the south side of the gate square: anchors for the lantern strings.
	Poles = {
		Vector3.new(-12.5, 0, -186),
		Vector3.new(12.5, 0, -186),
	},
	PoleHeight = 11,

	-- Paper lantern strings. Market street: straight across between the lamp-post heads (Studio 1.12: raised
	-- 1 stud, the lowest lantern hung 5.8 over the street).
	-- Gate square: arch -> south poles, crossing, plus one across the south.
	LanternStrings = {
		{ From = Vector3.new(-10.5, 8.9, -140), To = Vector3.new(10.5, 8.9, -140), Sag = 0.6, Lanterns = 5 },
		{ From = Vector3.new(-10.5, 8.9, -119), To = Vector3.new(10.5, 8.9, -119), Sag = 0.6, Lanterns = 5 },
		{ From = Vector3.new(-10.5, 8.9, -98), To = Vector3.new(10.5, 8.9, -98), Sag = 0.6, Lanterns = 5 },
		{ From = Vector3.new(-10.5, 8.9, -77), To = Vector3.new(10.5, 8.9, -77), Sag = 0.6, Lanterns = 5 },
		{ From = Vector3.new(-9.6, 11.6, -149.5), To = Vector3.new(12.5, 10.6, -186), Sag = 1.6, Lanterns = 8 },
		{ From = Vector3.new(9.6, 11.6, -149.5), To = Vector3.new(-12.5, 10.6, -186), Sag = 1.6, Lanterns = 8 },
		{ From = Vector3.new(-12.5, 10.6, -186), To = Vector3.new(12.5, 10.6, -186), Sag = 1.2, Lanterns = 6 },
	} :: { LanternString },
	LanternColors = { C(214, 70, 52), C(236, 176, 60), C(240, 226, 190), C(206, 96, 58) },
	-- unlit paper by day keeps its colour; at night each lantern burns in a warm version of it
	LanternNight = { C(255, 86, 46), C(255, 158, 48), C(255, 198, 110), C(255, 118, 40) },
	LanternSize = Vector3.new(0.75, 0.9, 0.75),
	LanternDrop = 0.35, -- string from the rope down to the lantern top

	-- Real lights (PC and phone): the arch and the two poles. Tagged "TownLamp" (dim by day).
	Lights = { Range = 16, Brightness = 1.3, Max = 3 },

	-- Hanging icon sign beside each stall: a pole at the counter's left corner, an arm reaching over
	-- the street edge, a board whose icon reads from up and down the street. Offsets are stall-local
	-- (x along the counter, -z towards the customer).
	StallSign = {
		-- (outside the awning's width, so the board never tangles with the awning edge)
		PoleOffset = Vector3.new(-5.3, 0, -3.2),
		PoleHeight = 8.4,
		Arm = 1.7,
		Board = Vector3.new(0.16, 1.4, 1.6), -- faces up and down the street; the icon shows on both faces
		BoardColor = C(150, 108, 66),
		-- stalls whose sign stands at the other counter corner (+x): Stall4's left corner holds its
		-- ShopService item display (ShopConfig.StallDisplayOffset), Stall1's is close to a lamp post
		OtherCorner = { [1] = true, [4] = true } :: { [number]: boolean },
	},

	-- Imported trophy models set on top of a stall's back posts, facing the customer (thread "Henry 4": the
	-- Gnarlhorn skull, made with CreativeClaw: Nano Banana 2 views -> Hyper3D Low Poly). The model is
	-- ServerStorage.Models.Props.<Template> (imported in Studio, exported to models/Props.rbxm for CI);
	-- without it nothing is built. Offsets are stall-local (x along the counter, -z towards the customer).
	Trophies = {
		{
			StallGoods = "Trophies", -- the first TownConfig.Stalls entry with these goods (Huntress Wren)
			Template = "GnarlhornTrophy",
			Center = Vector3.new(0, 9.5, 1.95), -- centre of the model's box, above the awning (Studio 1.12: under it the valance and Wren hid it)
			Width = 3.0, -- horn tip to horn tip, studs
			Turn = 0, -- extra yaw (degrees); 0 = the imported GLB faces the customer (Studio 1.12)
			Bar = { Y = 8.65, Size = Vector3.new(7.6, 0.3, 0.3), Color = C(122, 76, 44) }, -- crossbar on top of the back posts, under the trophy
			-- upright plank from the crossbar up behind the plaque, so it never floats seen from the side
			Mount = { Width = 0.7, Thick = 0.25, AboveCenter = 1.75 },
			-- a small lantern on an iron arm between the horn tips, so the skull reads at night (one real
			-- light, dimmed by day through the "TownLamp" tag; the glass glows via "TownNightGlow")
			Lantern = {
				Above = 1.3, -- lantern centre above the model's centre
				Forward = 0.35, -- in front of the model's front face
				Size = Vector3.new(0.34, 0.44, 0.34), -- the glass; an iron cap and base frame it
				Color = C(176, 150, 104), -- dull glass by day (review 1.12: a bright yellow block read as a sticker)
				NightColor = C(255, 176, 70),
				Light = { Range = 8, Brightness = 1.4 },
			},
		},
	},
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end

deepFreeze(MarketConfig)
return MarketConfig
