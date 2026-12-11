--!nocheck
-- Inferno: the Fire Mage's effects library (Legends ON). Move sheets: work/inferno/move_sheets.md.
-- The one idea: the Mage does not throw fire; he opens the ground and the volcano answers.
-- The battleground ink-fire recipe (references/modern-look.md 9): NEUTRAL painted library sprites (SpriteDataLibInferno)
-- coloured by each emitter's Color over life: born white-hot, pale gold live flame, amber magma, deep red cooling,
-- black basalt. LightEmission 0 on bodies (cooled fire reads as ink), Brightness 3-20 only on small hot things, a black
-- twin behind every bright stroke, flat things lying flat, contact flashes of 2-4 frames. The violet staff crystal is
-- the one cold note, once per spell. Solids are blender-3d-modeler meshes (MeshDataInferno): basalt spikes, chips,
-- chunks, the meteor, slabs, the crater, the staff ring, the detonation arches and the tsunami curl.
--
-- Every effect is closed-form in time from its own start (Fx.run) and cleans up after itself. Presentation only.
--
-- Layers (the vfx-designer contact grid; kit attribute "Layer" shows one alone, "" or nil shows all; "particles",
-- "sprites", "beams", "meshes" or "post" shows one Roblox VFX system alone, for the delivery grid):
--   L1 seal and charge (ground seals, charge cracks, the crystal flare)      vfx-designer (library arcane sprites)
--   L2 strokes and bodies (bolts, ribbons, flame bodies, the sun)              vfx-designer (library fire sprites, beams)
--   L3 solids (spikes, rocks, meteor, crater, ring, arches, curl)              blender-3d-modeler meshes + vfx-designer
--   L4 particles (sparks, embers, droplets, smoke, chips in the air)           vfx-designer (library particles)
--   L5 light and post (light pools, warm grade, dim, impact frames)            vfx-designer

local Fx = require(script.Parent.Fx)
local Sprites = require(script.Parent.Sprites)
local Mesh = require(script.Parent.Mesh)

local Inferno = {}
local E = "inferno"
local run, seq, cseq = Fx.run, Fx.seq, Fx.cseq
local outExpo, outCubic, inCubic = Fx.outExpo, Fx.outCubic, Fx.inCubic
local rng = Random.new()
local v = Vector3.new
local TAU = math.pi * 2
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local function nr(a, b)
	return NumberRange.new(a, b or a)
end
local function rr(a, b)
	return rng:NextNumber(a, b)
end
local function clamp01(x)
	return math.clamp(x, 0, 1)
end

-- ------------------------------------------------------------------ the palette (what each colour means)
Inferno.WHITE_HOT = rgb(255, 246, 228) -- the release only
Inferno.GOLD = rgb(255, 204, 130) -- live flame
Inferno.AMBER = rgb(250, 150, 80) -- magma
Inferno.RED = rgb(150, 40, 20) -- cooling
Inferno.BASALT = rgb(20, 16, 14) -- cooled
Inferno.VIOLET = rgb(170, 120, 255) -- the staff crystal, once per spell
-- born white, burning gold, amber, dying red to black
local BURN = cseq({
	{ 0, rgb(255, 246, 228) },
	{ 0.12, rgb(255, 214, 150) },
	{ 0.3, rgb(255, 168, 90) },
	{ 0.58, rgb(150, 52, 28) },
	{ 0.8, rgb(48, 14, 8) },
	{ 1, rgb(16, 8, 6) },
})
-- already hot (licks thrown off a body)
local LICK =
	cseq({ { 0, rgb(255, 204, 128) }, { 0.25, rgb(255, 154, 80) }, { 0.6, rgb(110, 32, 14) }, { 1, rgb(14, 6, 5) } })
-- magma: amber for long, then red, then basalt
local MAGMA = cseq({
	{ 0, rgb(255, 220, 150) },
	{ 0.15, rgb(255, 166, 84) },
	{ 0.55, rgb(206, 90, 40) },
	{ 0.8, rgb(110, 28, 12) },
	{ 1, rgb(22, 12, 10) },
})
-- a living body (the sun, a tower): stays hot longer, rim going dark
local BODY =
	cseq({ { 0, rgb(255, 236, 200) }, { 0.35, rgb(255, 186, 112) }, { 0.7, rgb(226, 110, 54) }, { 1, rgb(70, 20, 8) } })
local SUNBODY = cseq({
	{ 0, rgb(255, 196, 124) },
	{ 0.3, rgb(255, 224, 170) },
	{ 0.55, rgb(240, 146, 78) },
	{ 0.8, rgb(120, 36, 14) },
	{ 1, rgb(20, 8, 6) },
})
-- the reference's fire is pale (effect saturation 0.24-0.40, qa.py picture): every living ramp is lifted a fifth of the way
-- toward a warm white (the black ends stay black)
local PALE = rgb(255, 238, 220)
local function pale(seq0: ColorSequence): ColorSequence
	local kps = {}
	for _, kp in seq0.Keypoints do
		local c = kp.Value
		local lum = (c.R + c.G + c.B) / 3
		table.insert(kps, ColorSequenceKeypoint.new(kp.Time, c:Lerp(PALE, 0.2 * math.clamp(lum * 2, 0, 1))))
	end
	return ColorSequence.new(kps)
end
BURN, LICK, MAGMA, BODY, SUNBODY = pale(BURN), pale(LICK), pale(MAGMA), pale(BODY), pale(SUNBODY)
local SMOKE = cseq({ { 0, rgb(120, 44, 16) }, { 0.15, rgb(36, 16, 10) }, { 1, rgb(14, 11, 10) } })
local WHITE = ColorSequence.new(rgb(255, 250, 240))
local INK = ColorSequence.new(rgb(8, 5, 4))
local GOLDSEQ = cseq({ { 0, rgb(255, 234, 190) }, { 0.5, rgb(255, 200, 120) }, { 1, rgb(214, 110, 40) } })
Inferno.BURN, Inferno.LICK, Inferno.MAGMA, Inferno.BODY, Inferno.INK = BURN, LICK, MAGMA, BODY, INK

-- ------------------------------------------------------------------ layers
-- "Layer" may also name one Roblox VFX system (the delivery grid's rows): each beat layer belongs to the system that
-- draws it, and a beam stroke passes its own system whatever beat it sits in
local SYSTEM = { L1 = "sprites", L2 = "sprites", L3 = "meshes", L4 = "particles", L5 = "post" }
local SYSTEMS = { sprites = true, meshes = true, particles = true, post = true, beams = true }
local function on(layer: string, system: string?): boolean
	local only = script.Parent:GetAttribute("Layer")
	if only == nil or only == "" then
		return true
	end
	if SYSTEMS[only] then
		return (system or SYSTEM[layer]) == only
	end
	return only == layer
end
Inferno.on = on

-- ------------------------------------------------------------------ sprites
local SPRITES = {
	{ "circle_runes" },
	{ "circle_geo" },
	{ "circle_minimal" },
	{ "sigils" },
	{ "rune_band" },
	{ "rift" },
	{ "fire_swirl" },
	{ "fire_swirl_light" },
	{ "fire_vortex" },
	{ "fire_column" },
	{ "fire_crown" },
	{ "fire_eruption" },
	{ "fire_burst" },
	{ "fire_comet" },
	{ "fire_flash" },
	{ "fire_flicks" },
	{ "fire_ring" },
	{ "fire_scorch" },
	{ "fire_slashes" },
	{ "fire_slashes_thin" },
	{ "fire_spike" },
	{ "fire_streak" },
	{ "fire_sun" },
	{ "fire_wall" },
	{ "fire_whip_torn" },
	{ "fireball_sheet" },
	{ "fireball_violent_sheet" },
	{ "flame_roar_sheet" },
	{ "flame_sheet" },
	{ "flame_wisp_sheet" },
	{ "flames_variety" },
	{ "explosion_sheet" },
	{ "shockwave_sheet" },
	{ "shock_rings" },
	{ "impact_stars" },
	{ "hitspark_sheet" },
	{ "spark_streaks" },
	{ "embers" },
	{ "glints" },
	{ "speed_lines" },
	{ "droplets" },
	{ "light_rays" },
	{ "void_core" },
	{ "dark_smoke_sheet", "smoke" },
	{ "smoke_puff_sheet", "smoke" },
	{ "ground_dust_sheet", "smoke" },
	{ "crater", "smoke" },
	{ "ground_cracks", "smoke" },
	{ "scorch_soot", "smoke" },
	{ "rubble", "char" },
}
local RANDOM = {
	flames_variety = true,
	fire_flicks = true,
	fire_slashes = true,
	fire_slashes_thin = true,
	shock_rings = true,
	impact_stars = true,
	light_rays = true,
	spark_streaks = true,
	embers = true,
	glints = true,
	rubble = true,
	ground_cracks = true,
	sigils = true,
	droplets = true,
}
local function tex(name: string, ramp: string?)
	return Sprites.get("inferno_" .. name, E, ramp)
end

-- ------------------------------------------------------------------ meshes (blender-3d-modeler)
local SOLIDS = {
	"fm_spike1",
	"fm_spike2",
	"fm_spike3",
	"fm_chunk1",
	"fm_chunk2",
	"fm_chunk3",
	"fm_meteor",
	"fm_crater",
	-- Inferno Tsunami V2 (3d-fx/calls/lead_02_tsunami.py): heaved flagstones, the splash crown, the molten formation
	"fm_plate1",
	"fm_plate2",
	"fm_plate3",
	"fm_splash",
	"fm_molten",
}
local SHEETS = { "fm_ring", "fm_arch", "fm_curl" }
local STAGES = 12

-- a hot basalt body: the base and seams glow amber and cool to black over x (0 = just risen, 1 = cold);
-- facets keep a little value variation (B) so the silhouette has planes even under Neon
local function hotColor(a: number, b: number, x: number, seams: boolean): Color3
	local facet = 0.65 + 0.7 * ((b * 7.31) % 1)
	local base = Inferno.BASALT:Lerp(rgb(46, 34, 30), facet * 0.5)
	local heat
	if seams then
		heat = a * (1 - x) ^ 1.4 -- the meteor's crust seams
	else
		heat = clamp01(1 - a / (0.28 * (1 - 0.8 * x) + 0.02)) * (1 - x) -- the base glow sinks as it cools
	end
	if heat <= 0 then
		return base
	end
	local hot = if heat > 0.7
		then Inferno.GOLD:Lerp(Inferno.WHITE_HOT, (heat - 0.7) / 0.3)
		elseif heat > 0.35 then Inferno.AMBER:Lerp(Inferno.GOLD, (heat - 0.35) / 0.35)
		else Inferno.RED:Lerp(Inferno.AMBER, heat / 0.35)
	return base:Lerp(hot, clamp01(heat * 1.6))
end

-- ------------------------------------------------------------------ the Tsunami V3 wave (12-11, V3)
-- blender-3d-modeler built FM3_Wave (the curl: back slope -> crest -> lip -> the hollow pocket under it -> the front
-- face spilling forward) and FM3_WaveFoam (the burning surge on the ground ahead and under it), each with 9 absolute
-- shape keys = its life: swell, rise, steepen, the lip throws, curl, plunge, break, collapse (3d-fx/calls/
-- lead_04_wave_v3.py; side IoU 0.785 against reference 188, craft / cheap / contact gates passed). MeshDataTsunami
-- ships the base sheet and every stage's vertex positions; here each layer is baked as a flipbook of SHAPES
-- (Live:shape) between those stages, so the wave really rolls and breaks in the game (V2 only moved and scaled two
-- static sheets). Three layers, each with its own job:
--   fm3_core  the molten body: dense fire, nearly opaque by nature (ref 188's core is a solid mass of flame), heat
--             along the profile: dark ember-red on the back slope, amber up the crest, white-gold in the pocket under
--             the lip (the hot core seen through the curl), gold down the face; flow blotches run up the back, over
--             the crest and into the pocket as it lives
--   fm3_skin  the flame skin: the same surface pushed 0.3 stud out along its normals, translucent torn tongues
--             (alpha) flowing the same way, so the edge of the wave is fire, not a hard shell
--   fm3_foam  the surge on the ground: low torn flame running ahead under the lip and trailing behind
-- Phase knots match the Blender stages; x = the wave's life (0..1).
local TSU_PHASE = { 0, 0.16, 0.32, 0.46, 0.58, 0.70, 0.80, 0.90, 1.0 }
local TSU_STAGES = 28
local TSU = { lead = {}, top = {} }
Inferno.tsunamiWave = TSU

local function tsuDecode(arr, k: number)
	local out = table.create(#arr // 3)
	for i = 1, #arr // 3 do
		out[i] = Vector3.new(arr[3 * i - 2], arr[3 * i - 1], arr[3 * i]) / k
	end
	return out
end

local function tsuSegment(n: number, x: number)
	local seg = 1
	for j = 1, n - 1 do
		if x >= TSU_PHASE[j] then
			seg = j
		end
	end
	seg = math.min(seg, n - 1)
	return seg, clamp01((x - TSU_PHASE[seg]) / (TSU_PHASE[seg + 1] - TSU_PHASE[seg]))
end

-- vertex normals of one shape (front triangles of the sheet; the back faces share the vertices)
local function tsuNormals(P, t)
	local nrm = table.create(#P, Vector3.zero)
	for k = 1, #t, 3 do
		local i, j, l = t[k], t[k + 1], t[k + 2]
		local c = (P[j] - P[i]):Cross(P[l] - P[i])
		nrm[i] += c
		nrm[j] += c
		nrm[l] += c
	end
	for i = 1, #nrm do
		local m = nrm[i].Magnitude
		nrm[i] = if m > 1e-6 then nrm[i] / m else Vector3.yAxis
	end
	return nrm
end

local TSU_EMBER = Color3.fromRGB(70, 14, 6)
local function tsuHeat(a: number): number
	if a < 0.3 then
		return 0.1 + 0.45 * (a / 0.3) ^ 1.3 -- the back slope: ember -> red -> amber
	elseif a < 0.62 then
		return 0.55 + 0.33 * (a - 0.3) / 0.32 -- up the crest and out along the lip
	elseif a < 0.82 then
		return 1 -- the pocket under the lip: white-hot
	end
	return 0.92 - 0.3 * (a - 0.82) / 0.18 -- down the face to the spill
end
local TSU_CHAR = Color3.fromRGB(44, 30, 27) -- charred crust between the burning veins
local function tsuRamp(h: number): Color3
	if h > 0.84 then
		return Inferno.GOLD:Lerp(Inferno.WHITE_HOT, (h - 0.84) / 0.16)
	elseif h > 0.55 then
		return Inferno.AMBER:Lerp(Inferno.GOLD, (h - 0.55) / 0.29)
	elseif h > 0.25 then
		return Inferno.RED:Lerp(Inferno.AMBER, (h - 0.25) / 0.3)
	end
	return TSU_EMBER:Lerp(Inferno.RED, h / 0.25)
end

local function prepareTsunami()
	local ok, TD = pcall(function()
		return require(script.Parent.MeshDataTsunami)
	end)
	if not ok or TD.fm3_wave == nil then
		warn("[Inferno] no Tsunami V3 wave data: " .. tostring(TD))
		return
	end
	Mesh.add(TD)
	local function stagesOf(base: string)
		local list, i = {}, 0
		while TD[base .. "_s" .. i] do
			list[i + 1] = tsuDecode(TD[base .. "_s" .. i].v, 100)
			i += 1
		end
		return list
	end
	local function shapeAt(list, x: number)
		local seg, w = tsuSegment(#list, x)
		local A, B = list[seg], list[seg + 1]
		local P = table.create(#A)
		for i = 1, #A do
			P[i] = A[i]:Lerp(B[i], w)
		end
		return P
	end
	local function boxOf(P)
		local lo, hi = P[1], P[1]
		for i = 2, #P do
			lo, hi = lo:Min(P[i]), hi:Max(P[i])
		end
		return (lo + hi) / 2, lo, hi
	end
	local function flow(a: number, b: number, x: number): number
		-- two octaves of noise running along the profile with the wave's life: blotches, never stripes
		local n = math.noise(a * 3.4 - x * 5, b * 4.3, 0.37) + 0.5 * math.noise(a * 8 - x * 11, b * 10, 1.91)
		return clamp01(0.5 + n * 0.9)
	end
	local waveStages, foamStages = stagesOf("fm3_wave"), stagesOf("fm3_foam")
	local tw = TD.fm3_wave.t

	for _, layer in { "fm3_core", "fm3_skin" } do
		local skin = layer == "fm3_skin"
		Mesh.bake(layer, "fm3_wave", TSU_STAGES, nil, function(m, x)
			local P = shapeAt(waveStages, x)
			if skin then
				local nrm = tsuNormals(P, tw)
				for i = 1, #P do
					P[i] += nrm[i] * 0.3
				end
			else
				-- the leading edge (the most forward point off the ground) and the crest height of this frame:
				-- the move puts the lip on the gameplay front and times the break on them
				local lead, top = 0, 0
				for i = 1, #P do
					if P[i].Y > 1 and P[i].X < lead then
						lead = P[i].X
					end
					top = math.max(top, P[i].Y)
				end
				TSU.lead[#TSU.lead + 1], TSU.top[#TSU.top + 1] = lead, top
			end
			m.box = boxOf(P)
			m:shape(function(i)
				return P[i]
			end)
			local cool = clamp01((x - 0.78) / 0.22)
			m:color(function(_, a, b)
				local f = flow(a, b, x)
				local h = math.clamp(tsuHeat(a) + (f - 0.5) * 0.34, 0, 1)
				-- the back slope is what the follow camera sees first (the 12-11 V3 probe read a smooth red dome):
				-- bright veins of flame streaming up it toward the crest, long in A, thin across B, between dark
				-- ember, so the back reads as a moving sheet of fire with a hot torn ridge on top
				local back = 1 - clamp01((a - 0.26) / 0.1)
				-- broken, not striped (the 12-12 probe read even candy stripes): two octaves, stretched along the
				-- flow only 2:1, thresholded so the hot veins are sparse and wander
				local vn = math.noise(b * 9, a * 4.5 - x * 6, 5.3) + 0.5 * math.noise(b * 21, a * 10 - x * 9, 2.1)
				local vein = clamp01((vn - 0.18) * 2.4)
				h = h * (1 - 0.45 * back) + back * 0.6 * vein
				-- the outer curl (a 0.30-0.62) read as one glossy red shell from the side (12-12 probe 8): dark roiling
				-- troughs between brighter tongues of the same broken veins, so it reads as fire, not a lacquered dome
				local outer = clamp01((a - 0.3) / 0.06) * (1 - clamp01((a - 0.58) / 0.06))
				h = h * (1 - outer * (0.42 - 0.5 * vein))
				local ridge = clamp01(1 - math.abs(a - 0.33) / 0.07)
				h = math.max(h, ridge * (0.82 + 0.18 * f))
				if skin then
					h = math.min(1, h + 0.12)
					return tsuRamp(h * (1 - 0.5 * cool))
				end
				-- the lit core: its cooler parts are charred crust, not saturated red (qa.py picture 12-12: the take's
				-- fire saturation 0.55 against the reference's 0.24-0.40), so only the hot pocket and lip burn
				local hh = h * (1 - 0.5 * cool)
				return tsuRamp(hh):Lerp(TSU_CHAR, 0.62 * (1 - clamp01((hh - 0.45) / 0.45)))
			end)
			m:alpha(function(_, a, b)
				local flank = clamp01(math.min(b, 1 - b) / 0.08)
				local feet = clamp01(a / 0.05) * clamp01((1 - a) / 0.06)
				if not skin then
					return feet * flank * (1 - 0.7 * cool)
				end
				-- torn tongues: the skin shows where the flow is hot, thinner on the back slope
				local f = flow(a * 1.7 + 0.3, b * 2.2, x * 1.3)
				local tongue = clamp01((f - 0.42) / 0.3)
				-- streaks up the back slope (the same veins), torn tongues over the ridge and the lip
				local vn = math.noise(b * 9, a * 4.5 - x * 6, 5.3) + 0.5 * math.noise(b * 21, a * 10 - x * 9, 2.1)
				local vein = clamp01((vn - 0.1) * 2.4)
				local back = 1 - clamp01((a - 0.26) / 0.1)
				local k = math.max(tongue * (0.5 + 0.4 * clamp01((a - 0.2) / 0.3)), back * vein * 0.8)
				return feet * flank * k * (1 - 0.8 * cool)
			end)
			-- the core is lit, not glowing (12-12 probe: an all-Neon core read as one flat lacquered shell, its curl
			-- lost): the sun and the shade model the barrel, the hot pocket and lip stay bright by colour, and the
			-- glow comes from the translucent Neon skin of torn tongues over it
		end, {
			material = if layer == "fm3_core" then Enum.Material.SmoothPlastic else Enum.Material.Neon,
			shapes = true,
		})
	end
	Mesh.bake("fm3_foam", "fm3_foam", TSU_STAGES, nil, function(m, x)
		local P = shapeAt(foamStages, x)
		m.box = boxOf(P)
		m:shape(function(i)
			return P[i]
		end)
		local cool = clamp01((x - 0.75) / 0.25)
		m:color(function(_, a, b)
			local f = flow(a * 1.4, b * 1.6, x)
			return tsuRamp(math.clamp(0.5 + 0.35 * (1 - a) + (f - 0.5) * 0.4, 0, 1) * (1 - 0.5 * cool))
		end)
		m:alpha(function(_, a, b)
			local f = flow(a * 2.2 + 5, b * 3, x * 1.5)
			local flank = clamp01(math.min(b, 1 - b) / 0.1)
			return flank * clamp01((f - 0.35) / 0.35) * (0.85 - 0.35 * a) * (1 - 0.8 * cool)
		end)
	end, { material = Enum.Material.Neon, shapes = true })
end

-- the lip's lead (studs ahead of the mesh's origin along its forward, -X) and the crest height at the moment x
function TSU.at(x: number): (number, number)
	local n = #TSU.lead
	if n == 0 then
		return -4, 8
	end
	local f = clamp01(x) * (n - 1)
	local i = math.min(math.floor(f), n - 2)
	local w = f - i
	return TSU.lead[i + 1] + (TSU.lead[i + 2] - TSU.lead[i + 1]) * w,
		TSU.top[i + 1] + (TSU.top[i + 2] - TSU.top[i + 1]) * w
end

function Inferno.prepare()
	local have = {}
	for _, s in SPRITES do
		if Sprites.has("inferno_" .. s[1]) then
			table.insert(have, { "inferno_" .. s[1], s[2] })
		end
	end
	Sprites.prepare(E, have)
	if not Mesh.ok() then
		return
	end
	local ok, data = pcall(function()
		return require(script.Parent.MeshDataInferno)
	end)
	if ok then
		Mesh.add(data)
	end
	-- solids: a flipbook of cooling (Neon: the vertex colours are the light)
	for _, name in SOLIDS do
		local seams = name == "fm_meteor" or name == "fm_molten" or string.find(name, "chunk") ~= nil
		Mesh.bake(name, name, STAGES, nil, function(m, x)
			m:color(function(_, a, b)
				return hotColor(a, b, x, seams)
			end)
		end, { material = Enum.Material.Neon })
	end
	-- stroke sheets: drawn on along A (0 -> 1) over the first half, erased from the base over the second
	for _, name in SHEETS do
		Mesh.bake(name, name, 16, function(m)
			m:color(function()
				return Color3.new(1, 1, 1)
			end)
		end, function(m, x)
			local head = clamp01(x / 0.45) * 1.15
			local tail = clamp01((x - 0.5) / 0.5) * 1.1
			m:alpha(function(_, a, b)
				local edge = 1 - math.abs(b - 0.5) * 2 -- thin at both edges
				local drawn = clamp01((head - a) / 0.12)
				local gone = clamp01((a - tail) / 0.15)
				return drawn * gone * (0.35 + 0.65 * edge ^ 0.5)
			end)
		end, { material = Enum.Material.Neon })
	end
	prepareTsunami()
end

-- ------------------------------------------------------------------ daylight
-- The kit was tuned on the dusk Baseplate (half the frame dark). The game's town is lit by a high sun: pale strokes
-- on sunlit stone and grass wash out and read small at the follow camera (the town film, 12-11). In bright light
-- every sprite and ribbon gets denser, brighter and a little bigger; on a dim stage nothing changes.
local function dayLevel(): number
	-- the scene's light: the Baseplate stage runs Brightness 0.75-0.9 at -0.3 exposure, the town 2.8 at +0.1
	local L = game:GetService("Lighting")
	local light = L.Brightness * 2 ^ L.ExposureCompensation
	return clamp01((light - 1.0) / 1.6)
end
Inferno.dayLevel = dayLevel
local DAY = { bright = 0.8, solid = 0.3, size = 0.25, width = 0.4 }
Inferno.DAY = DAY
local function dayAlpha(t: NumberSequence, day: number): NumberSequence
	if day <= 0 then
		return t
	end
	local k = {}
	for _, p in t.Keypoints do
		local val = if p.Value >= 0.999 then p.Value else p.Value * (1 - DAY.solid * day)
		table.insert(k, NumberSequenceKeypoint.new(p.Time, val, p.Envelope * (1 - DAY.solid * day)))
	end
	return NumberSequence.new(k)
end
local function daySize(t: NumberSequence, day: number): NumberSequence
	if day <= 0 then
		return t
	end
	local k = {}
	for _, p in t.Keypoints do
		table.insert(k, NumberSequenceKeypoint.new(p.Time, p.Value * (1 + DAY.size * day), p.Envelope))
	end
	return NumberSequence.new(k)
end

-- ------------------------------------------------------------------ particles (the ink recipe)
local function emitter(parent: Instance, spec)
	local day = dayLevel()
	local e = Instance.new("ParticleEmitter")
	local content, grid = tex(spec.sprite, spec.ramp)
	e.TextureContent = content
	e.FlipbookLayout = Sprites.layout(grid)
	if grid > 1 then
		e.FlipbookMode = if spec.random or (RANDOM[spec.sprite] and spec.random ~= false)
			then Enum.ParticleFlipbookMode.Random
			else Enum.ParticleFlipbookMode.OneShot
	end
	e.Rate = spec.rate or 0
	e.Lifetime = spec.lifetime or nr(0.5, 0.8)
	e.Size = daySize(spec.size or seq({ { 0, 1 }, { 1, 1 } }), day)
	e.Transparency = dayAlpha(spec.transparency or seq({ { 0, 0 }, { 0.75, 0 }, { 1, 1 } }), day)
	e.Color = spec.color or WHITE
	e.Speed = spec.speed or nr(0)
	e.SpreadAngle = spec.spread or Vector2.zero
	e.Rotation = spec.rotation or nr(0, 360)
	e.RotSpeed = spec.rotSpeed or nr(-30, 30)
	e.Drag = spec.drag or 0
	e.Acceleration = spec.accel or Vector3.zero
	e.LightEmission = spec.emit or 0
	e.Brightness = (spec.bright or 1) * (1 + DAY.bright * day)
	e.LightInfluence = 0
	e.ZOffset = spec.z or 0
	e.Orientation = spec.orient or Enum.ParticleOrientation.FacingCamera
	e.EmissionDirection = spec.dir or Enum.NormalId.Top
	if spec.squash then
		e.Squash = spec.squash
	end
	if spec.shape then
		e.Shape = spec.shape
		e.ShapeStyle = spec.shapeStyle or Enum.ParticleEmitterShapeStyle.Volume
		e.ShapeInOut = spec.inOut or Enum.ParticleEmitterShapeInOut.Outward
	end
	if spec.locked then
		e.LockedToPart = true
	end
	e.Parent = parent
	return e
end
Inferno.emitter = emitter

local function holder(cf: CFrame, life: number?, size: Vector3?)
	local p = Fx.anchor(cf, "Inferno")
	if size then
		p.Size = size
	end
	local a = Instance.new("Attachment")
	a.Parent = p
	if life then
		task.delay(life, function()
			p:Destroy()
		end)
	end
	return p, a
end
Inferno.holder = holder

local function puff(layer: string, cf: CFrame, n: number, spec, life: number?)
	if not on(layer) then
		return nil
	end
	local p, a = holder(cf, life or 4, spec.box)
	local e = emitter(if spec.box then p else a, spec)
	e:Emit(n)
	return e
end
Inferno.puff = puff

local function flat(layer: string, pos: Vector3, n: number, spec, life: number?)
	spec.orient = Enum.ParticleOrientation.VelocityPerpendicular
	spec.speed = spec.speed or nr(0.01)
	return puff(layer, CFrame.new(pos), n, spec, life)
end
Inferno.flat = flat

local function snap(big: number, at: number?, from: number?)
	at = at or 0.15
	return seq({ { 0, from or 0 }, { at, big * 0.85 }, { 1, big } })
end
Inferno.snap = snap
Inferno.meshOffset = Mesh.offset
Inferno.flip = Mesh.flip
Inferno.SMOKE = SMOKE

local function ground(p: Vector3, y: number?): Vector3
	return v(p.X, (y or p.Y) + 0.06, p.Z)
end

-- ------------------------------------------------------------------ L5: light and post
function Inferno.light(pos: Vector3, o)
	if not on("L5") then
		return nil
	end
	o = o or {}
	local rise, hold, fall, peak = o.rise or 0.03, o.hold or 0.05, o.fall or 0.5, o.peak or 2
	local p = holder(CFrame.new(pos), rise + hold + fall + 0.1)
	local l = Instance.new("PointLight")
	l.Color = o.color or rgb(255, 165, 100)
	l.Range = (o.range or 12) * 0.7
	l.Brightness = 0
	l.Shadows = false
	l.Parent = p
	run(rise + hold + fall, function(a)
		local k = if a < rise then a / rise elseif a < rise + hold then 1 else 1 - outCubic((a - rise - hold) / fall)
		l.Brightness = peak * k * (0.85 + 0.15 * math.noise(a * 9, 3.1))
	end)
	return l
end

-- Screen-wide post (grade, dim, impact frames) is this client's whole picture: the game host sets allowPost so it
-- follows only the local player's own casts (another Mage's Solar must not darken your screen); the kit shows all.
Inferno.allowPost = function(): boolean
	return true
end

-- a short warm grade (this client): frames at full, eased out
function Inferno.grade(frames: number, k: number?, out: number?)
	if not on("L5") or not Inferno.allowPost() then
		return
	end
	local Lighting = game:GetService("Lighting")
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "InfernoGrade"
	cc.Parent = Lighting
	k = k or 1
	local hold, fall = frames / 60, out or 0.2
	run(hold + fall, function(t)
		local x = if t < hold then 1 else 1 - outCubic((t - hold) / fall)
		cc.Brightness, cc.Contrast, cc.Saturation = 0.02 * k * x, 0.18 * k * x, 0.05 * k * x
		cc.TintColor = Color3.new(1, 1, 1):Lerp(rgb(255, 214, 176), k * x)
	end, function()
		cc:Destroy()
	end)
end

-- the world dims (this client), eased back after `life`
function Inferno.dim(inTime: number, life: number, outTime: number?, depth: number?)
	if not on("L5") or not Inferno.allowPost() then
		return
	end
	local Lighting = game:GetService("Lighting")
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "InfernoDim"
	cc.Parent = Lighting
	local d = depth or 1
	local function set(k)
		k *= d
		cc.Brightness, cc.Contrast, cc.Saturation = -0.14 * k, 0.2 * k, -0.22 * k
		cc.TintColor = Color3.new(1, 1, 1):Lerp(rgb(255, 210, 186), k)
	end
	run(inTime, function(t)
		set(outCubic(t / inTime))
	end)
	task.delay(life, function()
		local o = outTime or 1.0
		run(o, function(t)
			local x = t / o
			set(1 - x * x * (3 - 2 * x))
		end, function()
			cc:Destroy()
		end)
	end)
end

-- impact frames: a couple of frames of hard warm contrast, nearly no colour (never a white-out)
function Inferno.impactFrames(frames: number)
	if not on("L5") or not Inferno.allowPost() then
		return
	end
	local Lighting = game:GetService("Lighting")
	local base = 0
	for _, c in Lighting:GetChildren() do
		if c:IsA("ColorCorrectionEffect") and c.Enabled then
			base += c.Saturation
		end
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "InfernoImpact"
	cc.Saturation = -0.85 - math.min(base, 0) * 0.15
	cc.Contrast, cc.Brightness, cc.TintColor = 0.8, 0.04, rgb(255, 232, 210)
	cc.Parent = Lighting
	task.delay(frames / 60, function()
		cc:Destroy()
	end)
end

-- ------------------------------------------------------------------ L1: seals, cracks, the crystal
-- A ground seal that writes itself (the spell's rune ring): it snaps out from small, turns, holds, cools and goes.
-- kind: "runes" | "geo" | "minimal"
function Inferno.seal(pos: Vector3, radius: number, o)
	if not on("L1") then
		return
	end
	o = o or {}
	local life = o.life or 0.9
	local sprite = if o.kind == "geo"
		then "circle_geo"
		elseif o.kind == "minimal" then "circle_minimal"
		else "circle_runes"
	local col = o.color
		or cseq({
			{ 0, rgb(255, 240, 214) },
			{ 0.2, rgb(255, 214, 160) },
			{ 0.7, rgb(214, 130, 84) },
			{ 1, rgb(90, 36, 20) },
		})
	flat("L1", pos + v(0, 0.08, 0), 1, {
		sprite = sprite,
		lifetime = nr(life),
		size = snap(radius * 2, 0.14, radius * 0.6),
		color = col,
		emit = 0.4,
		bright = o.bright or 2.2,
		rotation = nr(0, 360),
		rotSpeed = nr(o.spin or 40),
		transparency = seq({ { 0, 0.05 }, { 0.6, 0.15 }, { 1, 1 } }),
	}, life + 0.3)
	-- a second, thin dial ring a little bigger, counter-turning (the seal is two hands writing)
	flat("L1", pos + v(0, 0.1, 0), 1, {
		sprite = "circle_minimal",
		lifetime = nr(life * 0.8),
		size = snap(radius * 2.5, 0.2, radius * 1.4),
		color = col,
		emit = 0.5,
		bright = 1.6,
		rotation = nr(0, 360),
		rotSpeed = nr(-(o.spin or 40) * 1.6),
		transparency = seq({ { 0, 0.3 }, { 0.5, 0.45 }, { 1, 1 } }),
	}, life + 0.3)
end

-- the violet crystal flare (the one cold note): two frames of a violet star at the staff head
function Inferno.crystal(pos: Vector3, size: number?)
	if not on("L1") then
		return
	end
	local s = size or 1.6
	puff("L1", CFrame.new(pos), 1, {
		sprite = "glints",
		lifetime = nr(0.07),
		size = snap(s * 1.6, 0.2),
		color = ColorSequence.new(Inferno.VIOLET),
		emit = 1,
		bright = 6,
		z = 3,
		rotation = nr(-10, 10),
		rotSpeed = nr(0),
	}, 0.5)
	puff("L1", CFrame.new(pos), 1, {
		sprite = "fire_flash",
		lifetime = nr(0.1),
		size = snap(s, 0.2),
		color = ColorSequence.new(rgb(200, 170, 255)),
		emit = 1,
		bright = 3,
		z = 2.9,
	}, 0.5)
end

-- cracks that creep along the ground from `from` in `dir` up to `len` studs; returns a handle h:set(k 0..1) (how far
-- they have crept), h:flash() (a pale gold flash along them), h:cool(secs)
function Inferno.cracks(from: Vector3, dir: Vector3, len: number, o)
	o = o or {}
	local d = v(dir.X, 0, dir.Z)
	d = if d.Magnitude > 1e-3 then d.Unit else Vector3.zAxis
	local side = d:Cross(Vector3.yAxis)
	local made, n = {}, math.max(2, math.floor(len / 2.2))
	local h = { k = 0 }
	local life = o.life or 6
	local function place(i)
		if made[i] or not on("L1") then
			return
		end
		made[i] = true
		local p = from + d * (i - 0.5) * (len / n) + side * rr(-0.5, 0.5)
		local e = flat("L1", ground(p, from.Y), 1, {
			sprite = "ground_cracks",
			ramp = "smoke",
			lifetime = nr(life),
			size = snap(rr(3.2, 4.2), 0.03),
			rotSpeed = nr(0),
			bright = 1.6,
			color = cseq({
				{ 0, rgb(255, 150, 60) },
				{ 0.08, rgb(200, 70, 24) },
				{ 0.35, rgb(60, 18, 10) },
				{ 1, rgb(12, 9, 8) },
			}),
			transparency = seq({ { 0, 0.1 }, { 0.8, 0.2 }, { 1, 1 } }),
		}, life + 0.2)
		table.insert(h, { p = p, e = e })
	end
	function h:set(k)
		k = clamp01(k)
		for i = 1, math.ceil(k * n) do
			place(i)
		end
		h.k = k
	end
	function h:flash()
		if not on("L1") then
			return
		end
		for _, c in h do
			if type(c) == "table" and c.p then
				flat("L1", ground(c.p, from.Y) + v(0, 0.04, 0), 1, {
					sprite = "fire_scorch",
					lifetime = nr(0.22),
					size = snap(rr(3.4, 4.6), 0.1),
					color = GOLDSEQ,
					emit = 0.6,
					bright = 4,
					rotSpeed = nr(0),
					transparency = seq({ { 0, 0 }, { 0.4, 0.2 }, { 1, 1 } }),
				}, 0.6)
			end
		end
	end
	return h
end

-- ------------------------------------------------------------------ L2: strokes and bodies
local function axisFrame(p: Vector3, t: Vector3): CFrame
	local x = if t.Magnitude > 1e-5 then t.Unit else Vector3.xAxis
	local ref = if math.abs(x.Y) > 0.9 then Vector3.zAxis else Vector3.yAxis
	local y = (ref - x * ref:Dot(x)).Unit
	return CFrame.fromMatrix(p, x, y)
end

-- A smooth tapered ribbon of fire (never a per-frame trail): a chain of cubic-Bezier Beams through o.path(s, t)
-- (s 0 = tail .. 1 = head at age t); o.window(t, x) -> tail, head (the part drawn now). Layers: the ink twin, the
-- body (gold cooling to amber to red over life), the white-hot hairline core (first half only).
-- o: width, life, bright, segs, color(t, x) -> Color3, grow(t, x), fade(t, x), layer (default L2).
function Inferno.ribbon(o)
	if not on(o.layer or "L2", "beams") then
		return nil
	end
	local day = dayLevel()
	local segs, life, W, bright =
		o.segs or 7, o.life or 0.3, (o.width or 0.3) * (1 + DAY.width * day), (o.bright or 3) * (1 + DAY.bright * day)
	local base = Fx.anchor(CFrame.new(), "InfernoRibbon")
	local atts = {}
	for i = 1, segs + 1 do
		local a = Instance.new("Attachment")
		a.Parent = base
		atts[i] = a
	end
	local specs = {}
	if o.ink ~= false then
		table.insert(specs, { w = o.inkW or 2.1, kind = "ink", z = -0.2 })
	end
	table.insert(specs, { w = 1, kind = "body", z = 0 })
	if o.core ~= false then
		table.insert(specs, { w = 0.28, kind = "core", z = 0.3 })
	end
	for _, sp in specs do
		sp.beams = {}
		for i = 1, segs do
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1 = atts[i], atts[i + 1]
			b.FaceCamera = true
			b.Segments = 8
			b.LightInfluence = 0
			b.ZOffset = sp.z
			b.Transparency = NumberSequence.new(1)
			if sp.kind == "ink" then
				b.Color = ColorSequence.new(rgb(10, 6, 5))
				b.LightEmission, b.Brightness = 0, 1
			elseif sp.kind == "core" then
				b.Color = ColorSequence.new(Inferno.WHITE_HOT)
				b.LightEmission, b.Brightness = 1, bright * 1.3
			else
				b.LightEmission, b.Brightness = 0.6, bright
			end
			b.Parent = base
			sp.beams[i] = b
		end
	end
	local profile = o.profile or function(u)
		return math.sin(math.pi * clamp01(u) ^ 1.35) ^ 0.75
	end
	local pts, ws = {}, {}
	run(life, function(t)
		local x = clamp01(t / life)
		local tail, head = o.window(t, x)
		local span = head - tail
		local alpha = if o.fade then o.fade(t, x) else 1
		if span < 1e-3 or alpha <= 0.01 then
			for _, sp in specs do
				for _, b in sp.beams do
					b.Transparency = NumberSequence.new(1)
				end
			end
			return
		end
		local ds = span / segs
		local e = math.max(ds * 0.2, 1e-4)
		for i = 0, segs do
			local s = tail + ds * i
			pts[i + 1] = o.path(s, t)
			atts[i + 1].WorldCFrame = axisFrame(pts[i + 1], o.path(s + e, t) - o.path(s - e, t))
			ws[i + 1] = profile(i / segs)
		end
		local width = W * (if o.grow then o.grow(t, x) else 1)
		local col = if o.color
			then o.color(t, x)
			else (if x < 0.3
				then Inferno.GOLD:Lerp(Inferno.AMBER, x / 0.3)
				else Inferno.AMBER:Lerp(Inferno.RED, (x - 0.3) / 0.7))
		local cs = ColorSequence.new(col)
		for _, sp in specs do
			local a = alpha
			if sp.kind == "ink" then
				a *= 0.6
			elseif sp.kind == "core" then
				a *= clamp01(1 - x / 0.5)
			end
			for i, b in sp.beams do
				local hh = (pts[i + 1] - pts[i]).Magnitude / 3
				b.CurveSize0, b.CurveSize1 = hh, hh
				b.Width0 = math.max(ws[i] * width * sp.w, 0.005)
				b.Width1 = math.max(ws[i + 1] * width * sp.w, 0.005)
				b.Transparency = NumberSequence.new(1 - a * clamp01(ws[i] * 4), 1 - a * clamp01(ws[i + 1] * 4))
				if sp.kind == "body" then
					b.Color = cs
				end
			end
		end
	end, function()
		base:Destroy()
	end)
	return base
end

-- a spiral of flame wrapping a point (the staff head) `turns` times over `life`, opening as it goes
function Inferno.spiral(centre, axis: Vector3, radius: number, height: number, turns: number, o)
	o = o or {}
	local life = o.life or 0.3
	local up = if axis.Magnitude > 1e-3 then axis.Unit else Vector3.yAxis
	local ref = if math.abs(up.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
	local s1 = up:Cross(ref).Unit
	local s2 = up:Cross(s1).Unit
	local a0 = rr(0, TAU)
	local function at(s: number, _t)
		local c = if typeof(centre) == "function" then centre() else centre
		local ang = a0 + s * turns * TAU * (o.dir or 1)
		local r = radius * (0.35 + 0.65 * s)
		return c + up * (height * (s - 0.5)) + (s1 * math.cos(ang) + s2 * math.sin(ang)) * r
	end
	return Inferno.ribbon({
		path = at,
		life = life,
		width = o.width or 0.22,
		bright = o.bright or 3,
		segs = 10,
		window = function(_, x)
			return math.max(0, outCubic(x * 1.3) - 0.55), outExpo(x * 1.6)
		end,
	})
end

-- a torn flame stroke flung in a plane (crescent sprite + its ink twin), the strongest beats' line work
function Inferno.crescent(cf: CFrame, radius: number, o)
	if not on("L2") then
		return
	end
	o = o or {}
	local life = o.life or rr(0.22, 0.3)
	local spin = (o.dir or (if rng:NextNumber() < 0.5 then -1 else 1)) * rr(360, 480)
	local base = {
		sprite = o.sprite or "fire_slashes_thin",
		speed = nr(0.01),
		lifetime = nr(life),
		orient = Enum.ParticleOrientation.VelocityPerpendicular,
		rotSpeed = nr(spin),
		rotation = nr(o.rot or rr(0, 360)),
	}
	local twin = table.clone(base)
	twin.size = snap(radius * 2.7, 0.12)
	twin.color = INK
	twin.transparency = seq({ { 0, 0 }, { 0.6, 0.15 }, { 1, 1 } })
	twin.z = -0.4
	local hot = table.clone(base)
	hot.size = snap(radius * 2.5, 0.12)
	hot.color = BURN
	hot.emit, hot.bright = 0.3, o.bright or 6
	local _, a = holder(cf, life + 0.3)
	emitter(a, twin):Emit(1)
	emitter(a, hot):Emit(1)
end

-- a burst of flame (a hit's body): the violent puff with its black twin behind
function Inferno.burst(pos: Vector3, r: number, o)
	o = o or {}
	puff("L2", CFrame.new(pos), o.n or 2, {
		sprite = "fireball_violent_sheet",
		lifetime = nr(o.life or 0.3, (o.life or 0.3) * 1.25),
		size = snap(r * 2.4, 0.2),
		color = BURN,
		bright = o.bright or 4,
		z = 1,
	}, 1.5)
	puff("L2", CFrame.new(pos), 1, {
		sprite = "fireball_violent_sheet",
		lifetime = nr((o.life or 0.3) * 1.2),
		size = snap(r * 2.7, 0.2),
		color = INK,
		z = 0.6,
		transparency = seq({ { 0, 0.1 }, { 0.5, 0.25 }, { 1, 1 } }),
	}, 1.5)
end

-- contact: 2-4 frames of white star (the only white)
function Inferno.contact(pos: Vector3, r: number)
	puff("L2", CFrame.new(pos), 1, {
		sprite = "hitspark_sheet",
		random = false,
		lifetime = nr(0.07),
		size = snap(r * 3.2, 0.3),
		color = WHITE,
		emit = 1,
		bright = 16,
		z = 3,
	}, 1)
	puff("L2", CFrame.new(pos), 1, {
		sprite = "impact_stars",
		lifetime = nr(0.05, 0.08),
		size = snap(r * 3.6, 0.2),
		color = WHITE,
		emit = 1,
		bright = 18,
		z = 3,
		rotation = nr(-8, 8),
	}, 1)
end

-- ------------------------------------------------------------------ L4: particles
function Inferno.sparks(pos: Vector3, dir: Vector3?, n: number, o)
	o = o or {}
	local cf = if dir and dir.Magnitude > 1e-3
		then CFrame.lookAt(pos, pos + dir) * CFrame.Angles(-math.pi / 2, 0, 0)
		else CFrame.new(pos)
	puff("L4", cf, n, {
		sprite = "spark_streaks",
		speed = nr(o.s0 or 30, o.s1 or 80),
		drag = 4,
		spread = o.spread or Vector2.new(35, 35),
		accel = v(0, -30, 0),
		lifetime = nr(0.18, 0.4),
		orient = Enum.ParticleOrientation.VelocityParallel,
		size = seq({ { 0, o.size or 1.2 }, { 1, 0.3 } }),
		color = LICK,
		emit = 1,
		bright = 5,
		rotation = nr(0),
		rotSpeed = nr(0),
	}, 1.2)
end

function Inferno.embers(pos: Vector3, n: number, o)
	o = o or {}
	puff("L4", CFrame.new(pos), n, {
		sprite = "embers",
		speed = nr(o.s0 or 4, o.s1 or 14),
		drag = 1,
		spread = Vector2.new(60, 60),
		accel = v(rr(-1, 1), o.rise or 6, rr(-1, 1)),
		lifetime = nr(o.l0 or 0.8, o.l1 or 1.6),
		size = seq({ { 0, o.size or 0.5 }, { 1, 0.1 } }),
		color = LICK,
		emit = 1,
		bright = 5,
		box = o.box,
		shape = if o.box then Enum.ParticleEmitterShape.Box else nil,
	}, 3)
end

function Inferno.smoke(pos: Vector3, n: number, r: number, o)
	o = o or {}
	puff("L4", CFrame.new(pos), n, {
		sprite = "dark_smoke_sheet",
		ramp = "smoke",
		speed = nr(o.s0 or 3, o.s1 or 8),
		drag = 1.4,
		spread = o.spread or Vector2.new(40, 40),
		lifetime = nr(o.l0 or 1.2, o.l1 or 2),
		size = seq({ { 0, r }, { 1, r * 2.2 } }),
		accel = o.accel or v(1.5, 3, 0.5),
		color = SMOKE,
		transparency = seq({ { 0, 1 }, { 0.08, o.alpha or 0.25 }, { 0.7, 0.5 }, { 1, 1 } }),
		rotSpeed = nr(-15, 15),
		z = -1,
		box = o.box,
		shape = if o.box then Enum.ParticleEmitterShape.Box else nil,
	}, 3)
end

function Inferno.chips(pos: Vector3, n: number, o)
	o = o or {}
	puff("L4", CFrame.new(pos), n, {
		sprite = "rubble",
		ramp = "char",
		speed = nr(o.s0 or 14, o.s1 or 30),
		spread = Vector2.new(50, 50),
		accel = v(0, -60, 0),
		lifetime = nr(0.5, 0.9),
		size = seq({ { 0, o.size or 0.6 }, { 1, (o.size or 0.6) * 0.8 } }),
		color = cseq({ { 0, rgb(255, 150, 70) }, { 0.15, rgb(70, 30, 18) }, { 1, rgb(20, 14, 12) } }),
		rotSpeed = nr(-300, 300),
	}, 1.5)
end

function Inferno.droplets(pos: Vector3, n: number, o)
	o = o or {}
	puff("L4", CFrame.new(pos), n, {
		sprite = "droplets",
		speed = nr(o.s0 or 16, o.s1 or 32),
		spread = Vector2.new(o.cone or 30, o.cone or 30),
		accel = v(0, -55, 0),
		lifetime = nr(0.6, 1.0),
		size = seq({ { 0, o.size or 0.5 }, { 1, (o.size or 0.5) * 0.6 } }),
		color = MAGMA,
		emit = 0.3,
		bright = 3,
		orient = Enum.ParticleOrientation.VelocityParallel,
		rotation = nr(0),
		rotSpeed = nr(0),
	}, 1.5)
end

-- ------------------------------------------------------------------ L3: solids (blender-3d-modeler meshes)
-- play a baked solid: rise from under the floor with overshoot, hold, cool (stages), sink back. o: h (height scale),
-- turn (CFrame), rise (s), hold (s), sink (s), lean (radians), delay
function Inferno.solid(name: string, at: Vector3, o)
	if not on("L3") then
		return
	end
	o = o or {}
	local flip = Mesh.flip(name)
	if flip == nil then
		return
	end
	task.delay(o.delay or 0, function()
		local pl = flip:spawn()
		local scale = o.scale or 1
		local rise, hold, sink = o.rise or 0.06, o.hold or 0.5, o.sink or 0.5
		local life = rise + hold + sink
		local turn = o.turn or CFrame.Angles(rr(-0.18, 0.18), rr(0, TAU), rr(-0.18, 0.18))
		local h = flip.rest.Y * scale
		run(life, function(t)
			local up
			if t < rise then
				up = outExpo(t / rise) * 1.12
			elseif t < rise + 0.06 then
				up = 1.12 - 0.12 * (t - rise) / 0.06
			else
				up = 1
			end
			local s = clamp01((t - rise - hold) / sink)
			-- the part's pivot is its bbox centre (half its height above the base): base on the floor at up = 1
			local y = h * 0.5 - h * (1 - up) - h * 0.95 * inCubic(s)
			local cf = CFrame.new(at) * turn * CFrame.new(0, y, 0)
			pl:frame(clamp01(t / life) * 0.95, cf, scale, 1)
		end, function()
			pl:free()
		end)
	end)
end

-- a thrown solid (chunks, the meteor): moves along path(t) for `life`, spinning, cooling; done() at the end
function Inferno.thrown(name: string, path, life: number, o, done)
	if not on("L3") then
		if done then
			task.delay(life, done)
		end
		return
	end
	o = o or {}
	local flip = Mesh.flip(name)
	if flip == nil then
		if done then
			task.delay(life, done)
		end
		return
	end
	local pl = flip:spawn()
	local spin = v(rr(-6, 6), rr(-6, 6), rr(-6, 6)) * (o.spin or 1)
	local turn0 = CFrame.Angles(rr(0, TAU), rr(0, TAU), rr(0, TAU))
	run(life, function(t)
		local x = clamp01(t / life)
		local cf = CFrame.new(path(t)) * turn0 * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
		pl:frame((o.cool0 or 0) + x * (o.cool or 0.6), cf, o.scale or 1, 1)
	end, function()
		pl:free()
		if done then
			done()
		end
	end)
end

-- a stroke sheet (ring / arch / curl) drawn on and erased over `life` at cf(t) (a CFrame or a function), scale s(t)
function Inferno.sheet(name: string, cf, life: number, o)
	if not on("L3") then
		return
	end
	o = o or {}
	local flip = Mesh.flip(name)
	if flip == nil then
		return
	end
	task.delay(o.delay or 0, function()
		local pl = flip:spawn()
		pl:color(o.color or Inferno.GOLD)
		run(life, function(t)
			local x = clamp01(t / life)
			local c = if typeof(cf) == "function" then cf(t, x) else cf
			local s = if o.scale then (if typeof(o.scale) == "function" then o.scale(t, x) else o.scale) else 1
			pl:frame(x, c, s, if o.fade then o.fade(t, x) else 1)
			if o.tint then
				pl:color(o.tint(t, x))
			end
		end, function()
			pl:free()
		end)
	end)
end

-- ------------------------------------------------------------------ composites per beat
-- the light hit of a bolt: contact star, sparks along the bolt, a small torn burst, a scorch dot cooling
function Inferno.hitLight(pos: Vector3, dir: Vector3)
	Inferno.contact(pos, 0.7)
	Inferno.burst(pos, 1.1, { life = 0.28 })
	Inferno.sparks(pos, dir, 7, { s0 = 30, s1 = 70 })
	local y = Fx.floorY(pos)
	flat("L1", v(pos.X, y + 0.05, pos.Z), 1, {
		sprite = "scorch_soot",
		ramp = "smoke",
		lifetime = nr(1.2),
		size = snap(1.6, 0.05),
		color = cseq({ { 0, rgb(255, 140, 50) }, { 0.1, rgb(90, 26, 12) }, { 1, rgb(14, 10, 9) } }),
		bright = 1.4,
		transparency = seq({ { 0, 0.1 }, { 0.8, 0.3 }, { 1, 1 } }),
		rotSpeed = nr(0),
	}, 1.5)
	Inferno.light(pos, { peak = 1.6, range = 9, fall = 0.25 })
end

-- the heavy hit (cast 3's splash): a radial flame burst, a ring of small ground bursts, smoke that leans, cracks
function Inferno.hitHeavy(pos: Vector3, r: number)
	local y = Fx.floorY(pos)
	local g = v(pos.X, y, pos.Z)
	Inferno.contact(pos, 1.2)
	Inferno.burst(pos, r * 0.8, { life = 0.36, n = 3 })
	puff("L2", CFrame.new(g + v(0, 0.4, 0)), 6, {
		sprite = "flames_variety",
		shape = Enum.ParticleEmitterShape.Cylinder,
		box = v(r * 0.6, 0.5, r * 0.6),
		speed = nr(10, 18),
		drag = 3,
		accel = v(0, 18, 0),
		lifetime = nr(0.3, 0.45),
		size = seq({ { 0, r * 0.3 }, { 0.3, r * 0.6 }, { 1, r * 0.2 } }),
		color = LICK,
		bright = 3,
		orient = Enum.ParticleOrientation.FacingCameraWorldUp,
		rotation = nr(-8, 8),
		rotSpeed = nr(0),
	}, 1.2)
	for i = 1, 5 do
		local a = i / 5 * TAU + rr(-0.3, 0.3)
		local p = g + v(math.cos(a), 0, math.sin(a)) * r * rr(0.75, 1)
		task.delay(0.02 * i + rr(0, 0.03), function()
			puff("L2", CFrame.new(p + v(0, 0.6, 0)), 1, {
				sprite = "fire_burst",
				lifetime = nr(0.3),
				size = snap(r * 0.55, 0.2),
				color = BURN,
				bright = 3,
				orient = Enum.ParticleOrientation.FacingCameraWorldUp,
				rotation = nr(-6, 6),
				rotSpeed = nr(0),
			}, 1)
		end)
	end
	flat("L4", g + v(0, 0.2, 0), 1, {
		sprite = "shock_rings",
		lifetime = nr(0.22),
		size = snap(r * 2.6, 0.2, r * 0.6),
		color = BURN,
		emit = 0.6,
		bright = 4,
		transparency = seq({ { 0, 0 }, { 0.5, 0.2 }, { 1, 1 } }),
	}, 0.8)
	flat("L1", g + v(0, 0.06, 0), 1, {
		sprite = "ground_cracks",
		ramp = "smoke",
		lifetime = nr(1.6),
		size = snap(r * 2.2, 0.05),
		color = cseq({
			{ 0, rgb(255, 160, 64) },
			{ 0.15, rgb(190, 60, 22) },
			{ 0.5, rgb(40, 14, 8) },
			{ 1, rgb(12, 9, 8) },
		}),
		bright = 2,
		transparency = seq({ { 0, 0 }, { 0.8, 0.15 }, { 1, 1 } }),
		rotSpeed = nr(0),
	}, 2)
	Inferno.sparks(pos, Vector3.yAxis, 14, { s0 = 30, s1 = 70, spread = Vector2.new(70, 70) })
	Inferno.embers(g + v(0, 1, 0), 12, { s0 = 6, s1 = 16 })
	Inferno.smoke(g + v(0, 1.2, 0), 3, r * 0.5, { accel = v(3, 3, 0.6) })
	Inferno.light(pos, { peak = 3, range = 16, hold = 0.05, fall = 0.45 })
	Inferno.grade(2, 0.8, 0.15)
end

-- a lava jet between spikes: a thin torn flame column, white-hot at the root
function Inferno.jet(pos: Vector3, h: number)
	puff("L2", CFrame.new(pos + v(0, 0.3, 0)), 3, {
		sprite = "flame_sheet",
		box = v(0.5, 0.2, 0.5),
		shape = Enum.ParticleEmitterShape.Box,
		speed = nr(h * 3, h * 4.5),
		drag = 2.5,
		spread = Vector2.new(5, 5),
		accel = v(0, h, 0),
		lifetime = nr(0.3, 0.42),
		size = seq({ { 0, h * 0.25 }, { 0.3, h * 0.4 }, { 1, h * 0.2 } }),
		color = MAGMA,
		bright = 3,
		orient = Enum.ParticleOrientation.FacingCameraWorldUp,
		rotation = nr(-5, 5),
		rotSpeed = nr(0),
	}, 1)
	puff("L2", CFrame.new(pos + v(0, h * 0.4, 0)), 1, {
		sprite = "fire_spike",
		lifetime = nr(0.22),
		size = snap(h * 1.1, 0.15),
		color = BURN,
		emit = 0.3,
		bright = 4,
		orient = Enum.ParticleOrientation.FacingCameraWorldUp,
		rotation = nr(-4, 4),
		rotSpeed = nr(0),
	}, 0.6)
end

-- the cooling: small flames shrinking unevenly over an area, wisps, low smoke, embers, a glow flickering out
function Inferno.cool(pos: Vector3, size: Vector3, life: number, o)
	o = o or {}
	local p = holder(CFrame.new(pos + v(0, 0.4, 0)) * (o.turn or CFrame.identity), life + 3, size)
	local box = Enum.ParticleEmitterShape.Box
	local list = {}
	if on("L2") then
		list.flames = emitter(p, {
			sprite = "flame_sheet",
			shape = box,
			speed = nr(1, 4),
			accel = v(0, 6, 0),
			lifetime = nr(0.45, 0.7),
			size = seq({ { 0, (o.flame or 1.2) * 0.6 }, { 0.3, o.flame or 1.2 }, { 1, (o.flame or 1.2) * 0.4 } }),
			color = BODY,
			bright = 3,
			orient = Enum.ParticleOrientation.FacingCameraWorldUp,
			rotation = nr(-8, 8),
			rotSpeed = nr(0),
		})
	end
	if on("L4") then
		list.smoke = emitter(p, {
			sprite = "dark_smoke_sheet",
			ramp = "smoke",
			shape = box,
			speed = nr(2, 5),
			accel = v(2, 2.5, 0.6),
			lifetime = nr(1.4, 2.2),
			size = seq({ { 0, (o.flame or 1.2) * 0.9 }, { 1, (o.flame or 1.2) * 2.4 } }),
			color = SMOKE,
			transparency = seq({ { 0, 1 }, { 0.1, 0.35 }, { 0.6, 0.55 }, { 1, 1 } }),
			rotSpeed = nr(-15, 15),
			z = -1,
		})
		list.embers = emitter(p, {
			sprite = "embers",
			shape = box,
			speed = nr(3, 9),
			accel = v(1.2, 5, 0),
			lifetime = nr(1, 1.8),
			size = seq({ { 0, 0.6 }, { 1, 0.12 } }),
			color = LICK,
			emit = 1,
			bright = 5,
		})
	end
	local glow
	if on("L5") then
		glow = Instance.new("PointLight")
		glow.Color, glow.Range, glow.Shadows = rgb(255, 150, 80), math.max(size.X, size.Z) * 1.4, false
		glow.Parent = p
	end
	local area = size.X * size.Z
	run(life, function(t)
		local k = 1 - clamp01(t / life)
		local flick = 0.7 + 0.3 * math.noise(t * 6, 1.7)
		if list.flames then
			list.flames.Rate = math.min(60, area * 0.9) * k * k * flick
		end
		if list.smoke then
			list.smoke.Rate = (1 + math.min(8, area * 0.08)) * k
		end
		if list.embers then
			list.embers.Rate = math.min(30, area * 0.3) * k
		end
		if glow then
			glow.Brightness = 0.9 * k * flick
		end
	end, function()
		for _, e in list do
			e.Rate = 0
		end
		if glow then
			glow.Brightness = 0
		end
	end)
end

-- ------------------------------------------------------------------ the sun (Solar Cataclysm) and meteors
-- a living body of fire, mottled with its own soot; returns h: h.part, h.radius, h:rate(k), h:grow(r), h:stop(fade, clear)
function Inferno.sun(pos: Vector3, r: number)
	local p, a = holder(CFrame.new(pos), nil, v(r * 0.5, r * 0.5, r * 0.5))
	local list = {}
	local h = { part = p, radius = r, emitters = list }
	local function add(spec, rate)
		if not on("L2") and spec.layer ~= "L4" then
			return
		end
		if spec.layer == "L4" and not on("L4") then
			return
		end
		local e = emitter(if spec.shape then p else a, spec)
		table.insert(list, { e, rate, spec })
		e.Rate = rate
	end
	add({
		sprite = "fireball_sheet",
		lifetime = nr(0.5, 0.75),
		size = seq({ { 0, r * 0.9 }, { 0.35, r * 1.45 }, { 1, r * 1.6 } }),
		color = SUNBODY,
		bright = 1.7,
		speed = nr(0.5, 2),
		spread = Vector2.new(180, 180),
		rotSpeed = nr(-40, 40),
		locked = true,
		transparency = seq({ { 0, 0.2 }, { 0.15, 0 }, { 0.8, 0.1 }, { 1, 1 } }),
	}, 15)
	add({
		sprite = "fire_sun",
		lifetime = nr(0.6, 0.8),
		size = seq({ { 0, r * 1.5 }, { 1, r * 1.75 } }),
		color = SUNBODY,
		bright = 1.6,
		locked = true,
		rotSpeed = nr(-25, 25),
		z = 0.2,
		transparency = seq({ { 0, 0.6 }, { 0.3, 0.25 }, { 1, 1 } }),
	}, 4)
	add({
		sprite = "fireball_sheet",
		lifetime = nr(0.3, 0.4),
		size = seq({ { 0, r * 0.5 }, { 1, r * 0.75 } }),
		color = cseq({ { 0, rgb(255, 240, 210) }, { 0.6, rgb(255, 196, 116) }, { 1, rgb(255, 130, 44) } }),
		emit = 0.2,
		bright = 2.6,
		locked = true,
		z = 0.8,
	}, 10)
	add({
		sprite = "flames_variety",
		shape = Enum.ParticleEmitterShape.Sphere,
		shapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		speed = nr(7, 16),
		drag = 2,
		lifetime = nr(0.4, 0.7),
		accel = v(0, 9, 0),
		size = seq({ { 0, r * 0.35 }, { 0.3, r * 0.85 }, { 1, r * 0.2 } }),
		color = LICK,
		bright = 2.4,
		orient = Enum.ParticleOrientation.VelocityParallel,
		rotation = nr(0),
		rotSpeed = nr(0),
		z = -0.2,
	}, 26)
	add({
		sprite = "smoke_puff_sheet",
		ramp = "smoke",
		shape = Enum.ParticleEmitterShape.Sphere,
		layer = "L4",
		shapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		speed = nr(2, 5),
		lifetime = nr(0.7, 1.1),
		accel = v(0, 5, 0),
		size = seq({ { 0, r * 0.3 }, { 1, r * 0.9 } }),
		color = SMOKE,
		transparency = seq({ { 0, 1 }, { 0.15, 0.3 }, { 0.7, 0.5 }, { 1, 1 } }),
		z = -1,
	}, 8)
	add({
		sprite = "embers",
		shape = Enum.ParticleEmitterShape.Sphere,
		layer = "L4",
		speed = nr(6, 16),
		drag = 1,
		lifetime = nr(0.6, 1.2),
		accel = v(0, 6, 0),
		size = seq({ { 0, 0.4 }, { 1, 0.1 } }),
		color = LICK,
		emit = 1,
		bright = 4,
	}, 14)
	local glow
	if on("L5") then
		glow = Instance.new("PointLight")
		glow.Color, glow.Range, glow.Brightness, glow.Shadows = rgb(255, 168, 100), r * 2.4, 1.2, false
		glow.Parent = p
	end
	function h:rate(k: number)
		for _, x in list do
			x[1].Rate = x[2] * k
		end
	end
	-- regrow every emitter's sizes to a new radius (the charge grows the sun)
	function h:grow(nr2: number)
		local k = nr2 / h.radius
		if math.abs(k - 1) < 0.02 then
			return
		end
		for _, x in list do
			local s = x[1].Size
			local kps = {}
			for _, kp in s.Keypoints do
				table.insert(kps, NumberSequenceKeypoint.new(kp.Time, kp.Value * k, kp.Envelope * k))
			end
			x[1].Size = NumberSequence.new(kps)
		end
		h.radius = nr2
		p.Size = v(nr2 * 0.5, nr2 * 0.5, nr2 * 0.5)
		if glow then
			glow.Range = nr2 * 2.4
		end
	end
	function h:stop(fade: number?, clear: boolean?)
		fade = fade or 0.3
		for _, x in list do
			x[1].Rate = 0
			if clear then
				x[1]:Clear()
			end
		end
		if glow then
			local b0 = glow.Brightness
			run(fade, function(t)
				glow.Brightness = b0 * (1 - t / fade)
			end)
		end
		task.delay(1.4, function()
			p:Destroy()
		end)
	end
	return h
end

-- plasma loops orbiting a point (thin ribbons on tilted circles), for `life`
function Inferno.loops(centre, r: number, n: number, life: number)
	for i = 1, n do
		local tilt = CFrame.Angles(rr(-1.1, 1.1), (i / n) * TAU, rr(-1.1, 1.1))
		local speed = rr(5, 8) * (if i % 2 == 0 then -1 else 1)
		local a0 = rr(0, TAU)
		Inferno.ribbon({
			life = life,
			width = 0.18,
			bright = 3.2,
			segs = 9,
			inkW = 1.8,
			path = function(s, t)
				local c = if typeof(centre) == "function" then centre() else centre
				local ang = a0 + speed * t + s * 2.2
				return (CFrame.new(c) * tilt * CFrame.new(math.cos(ang) * r, 0, math.sin(ang) * r)).Position
			end,
			window = function(_, x)
				return 0, if x < 0.85 then 1 else 1 - (x - 0.85) / 0.15
			end,
			color = function(_, x)
				return Inferno.GOLD:Lerp(Inferno.AMBER, x)
			end,
		})
	end
end

-- the meteor's fall from a to b over `dur`: the crust mesh with glowing seams, a flame tail and a smoke trail
function Inferno.meteor(a: Vector3, b: Vector3, dur: number, scale: number, done)
	local function path(t)
		local x = clamp01(t / dur)
		return a:Lerp(b, x * x * (0.35 + 0.65 * x))
	end
	Inferno.thrown("fm_meteor", path, dur, { scale = scale, cool = 0.15, spin = 0.6 }, done)
	if on("L2") then
		local p, at = holder(CFrame.new(a), dur + 1.5)
		local fl = emitter(at, {
			sprite = "fireball_sheet",
			lifetime = nr(0.25, 0.35),
			size = seq({ { 0, scale * 2.2 }, { 1, scale * 0.8 } }),
			color = LICK,
			bright = 2.8,
			speed = nr(0.5, 2),
			rotSpeed = nr(-90, 90),
		})
		local sm = emitter(at, {
			sprite = "dark_smoke_sheet",
			ramp = "smoke",
			lifetime = nr(0.6, 0.9),
			size = seq({ { 0, scale * 1.2 }, { 1, scale * 2.6 } }),
			color = SMOKE,
			transparency = seq({ { 0, 0.3 }, { 0.6, 0.5 }, { 1, 1 } }),
			z = -1,
		})
		fl.Rate, sm.Rate = 70, 30
		run(dur, function(t)
			p.CFrame = CFrame.new(path(t))
		end, function()
			fl.Rate, sm.Rate = 0, 0
		end)
	end
	do -- the trail is a beam (its own system), drawn whatever the sprite layer does
		Inferno.ribbon({
			life = dur,
			width = scale * 0.9,
			bright = 3,
			segs = 7,
			path = function(s, t)
				return path(math.max(0, t - (1 - s) * 0.16))
			end,
			window = function()
				return 0, 1
			end,
		})
	end
end

-- one impact on the ground (meteor / solar aftershock): contact, a crater decal, crust chips, a plume, cracks
function Inferno.crater(pos: Vector3, r: number, o)
	o = o or {}
	local y = Fx.floorY(pos)
	local g = v(pos.X, y, pos.Z)
	Inferno.contact(g + v(0, 1, 0), r * 0.6)
	Inferno.burst(g + v(0, r * 0.35, 0), r * 0.6, { life = 0.3, n = 2 })
	flat("L1", g + v(0, 0.05, 0), 1, {
		sprite = "crater",
		ramp = "smoke",
		lifetime = nr(o.life or 3),
		size = snap(r * 2.4, 0.04),
		-- soot, not a hole: on the town's sunlit stone an ink disc read as a pit (the town film, 12-11)
		color = rgb(52, 34, 26),
		transparency = seq({ { 0, 0.35 }, { 0.85, 0.5 }, { 1, 1 } }),
		rotSpeed = nr(0),
	}, (o.life or 3) + 0.5)
	flat("L1", g + v(0, 0.07, 0), 1, {
		sprite = "fire_scorch",
		lifetime = nr(o.life or 3),
		size = snap(r * 2.2, 0.05),
		color = cseq({
			{ 0, rgb(255, 214, 160) },
			{ 0.1, rgb(240, 156, 96) },
			{ 0.45, rgb(128, 54, 34) },
			{ 1, rgb(20, 12, 10) },
		}),
		bright = 2.2,
		transparency = seq({ { 0, 0 }, { 0.75, 0.2 }, { 1, 1 } }),
		rotSpeed = nr(0),
	}, (o.life or 3) + 0.5)
	flat("L4", g + v(0, 0.25, 0), 1, {
		sprite = "shockwave_sheet",
		lifetime = nr(0.4),
		size = snap(r * 4.4, 0.3, r),
		color = BURN,
		emit = 0.2,
		bright = 2,
		transparency = seq({ { 0, 0.1 }, { 0.5, 0.3 }, { 1, 1 } }),
	}, 1)
	Inferno.chips(g + v(0, 0.6, 0), o.chips or 10, { s0 = 16, s1 = 34, size = r * 0.18 })
	Inferno.sparks(g + v(0, 0.8, 0), Vector3.yAxis, 16, { spread = Vector2.new(65, 65), s0 = 30, s1 = 80 })
	Inferno.smoke(g + v(0, 1, 0), 3, r * 0.45, { s0 = 5, s1 = 10, accel = v(2, 5, 0.5) })
	-- one or two crust chunks thrown out low (blender-3d-modeler)
	for i = 1, (o.chunks or 2) do
		local dir = v(rr(-1, 1), 0, rr(-1, 1))
		dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.xAxis
		local v0 = dir * rr(10, 16) + v(0, rr(9, 14), 0)
		local p0 = g + v(0, 0.6, 0)
		local life = rr(0.55, 0.75)
		Inferno.thrown("fm_chunk" .. ((i - 1) % 3 + 1), function(t)
			return p0 + v0 * t + v(0, -30, 0) * t * t * 0.5
		end, life, { scale = r * 0.16, cool0 = 0.1, cool = 0.6 })
	end
	Inferno.light(g + v(0, 2, 0), { peak = o.peak or 4, range = r * 3, hold = 0.05, fall = 0.5 })
end

return Inferno
