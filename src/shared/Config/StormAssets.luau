--!strict
-- Warrior AAA (phase 8): the LegendsOn group (1009357979) asset ids of the Storm kit, uploaded with the group key by
-- art/vfx/warrior-aaa/upload/upload_group.py (results: art/vfx/warrior-aaa/upload/*.json). Sources: creative-work/warrior-aaa
-- (vfx-designer sprites coloured through Elements.storm by vfx/upload/export_png.py; blender-3d-modeler meshes; sfx-designer OGGs).

local StormAssets = {}

-- sprite -> { image id, flipbook grid (1, 2 or 4) }; the key is <name>__<ramp>
StormAssets.Sprites = {
	["arcs__ramp"] = { "rbxassetid://126805344814345", 2 },
	["bolt_forks__ramp"] = { "rbxassetid://132396277300927", 4 },
	["bolts__ramp"] = { "rbxassetid://127383971459545", 2 },
	["circle_minimal__ramp"] = { "rbxassetid://86594324540186", 1 },
	["circle_runes__ramp"] = { "rbxassetid://70499125221146", 1 },
	["crackle__ramp"] = { "rbxassetid://88819701638984", 1 },
	["crater__smoke"] = { "rbxassetid://95520382419491", 1 },
	["dust_burst_sheet__smoke"] = { "rbxassetid://79704170217569", 4 },
	["dust_ring__smoke"] = { "rbxassetid://96655204153178", 1 },
	["glints__ramp"] = { "rbxassetid://127979318994048", 2 },
	["god_rays__ramp"] = { "rbxassetid://119661910373519", 1 },
	["ground_cracks__smoke"] = { "rbxassetid://81817653212768", 2 },
	["halo__ramp"] = { "rbxassetid://74835100488119", 1 },
	["hitspark_sheet__ramp"] = { "rbxassetid://125990065051917", 4 },
	["impact_stars__ramp"] = { "rbxassetid://114238650851056", 2 },
	["light_pillar__ramp"] = { "rbxassetid://131749630137955", 1 },
	["motes__ramp"] = { "rbxassetid://112629082259053", 2 },
	["rubble__char"] = { "rbxassetid://115280627529730", 4 },
	["rune_band__ramp"] = { "rbxassetid://132324400666094", 1 },
	["shock_rings__ramp"] = { "rbxassetid://95222984733416", 2 },
	["shockwave_sheet__ramp"] = { "rbxassetid://89112827414343", 4 },
	["slash_arcs__ramp"] = { "rbxassetid://92698672383684", 2 },
	["spark_streaks__ramp"] = { "rbxassetid://96895648160362", 4 },
	["speed_lines__ramp"] = { "rbxassetid://121298357700602", 1 },
	["strike_sheet__ramp"] = { "rbxassetid://87783555704528", 4 },
	["trail_a__ramp"] = { "rbxassetid://77344990474857", 1 },
} :: { [string]: { any } }

-- mesh -> { MeshId (inside the uploaded Model asset), its size in studs }: the static meshes ship as MeshParts, so no
-- editable mesh is needed for them (the crescent's baked sheet still uses one where the place allows it)
StormAssets.Meshes = {
	chip1 = { "rbxassetid://84151739419957", Vector3.new(0.1400, 0.0651, 0.0979) },
	chip2 = { "rbxassetid://136915411699753", Vector3.new(0.2000, 0.0606, 0.0893) },
	chip3 = { "rbxassetid://122422974806738", Vector3.new(0.1021, 0.0916, 0.1100) },
	chip4 = { "rbxassetid://101004072577088", Vector3.new(0.1800, 0.0604, 0.1195) },
	chip5 = { "rbxassetid://126703162954483", Vector3.new(0.2200, 0.1993, 0.2106) },
	chip6 = { "rbxassetid://118106376773861", Vector3.new(0.0953, 0.0765, 0.1000) },
	chip7 = { "rbxassetid://112293300688177", Vector3.new(0.1282, 0.0712, 0.1600) },
	chip8 = { "rbxassetid://121979575772350", Vector3.new(0.1249, 0.0471, 0.1300) },
	crescent = { "rbxassetid://98384108169426", Vector3.new(1.1736, 0.0852, 1.9992) },
	fieldblade = { "rbxassetid://113879072939084", Vector3.new(0.2466, 1.0000, 0.2041) },
	lightsword = { "rbxassetid://120039739502656", Vector3.new(0.9480, 4.5600, 0.0935) },
	shard1 = { "rbxassetid://130053534195804", Vector3.new(0.1200, 0.9000, 0.0200) },
	shard2 = { "rbxassetid://114365175413588", Vector3.new(0.1000, 0.6000, 0.0150) },
	shard3 = { "rbxassetid://109845089332071", Vector3.new(0.1600, 0.7500, 0.0300) },
	shard4 = { "rbxassetid://80649174750469", Vector3.new(0.0700, 0.3500, 0.0180) },
	shard5 = { "rbxassetid://98155500286458", Vector3.new(0.1300, 0.5000, 0.0250) },
	shard6 = { "rbxassetid://134760651189002", Vector3.new(0.0900, 0.6800, 0.0220) },
} :: { [string]: { any } }

-- sound file -> its three takes (sfx-designer). The 9 move sounds are the V6 anime set (2026-12-11): every layer an
-- ElevenLabs take, nothing else mixed in (creative-work/warrior-v6/sfx/make_recipes_anime.py, ids in
-- art/vfx/warrior-aaa/upload/sounds_v6_anime.json). dodge/guard/land/step are older sets, not rebuilt yet.
StormAssets.Sounds = {
	["warrior-b-battlecry"] = {
		"rbxassetid://132947447092570",
		"rbxassetid://101878562974304",
		"rbxassetid://120089021340890",
	},
	["warrior-block"] = {
		"rbxassetid://128778415651349",
		"rbxassetid://124938960218727",
		"rbxassetid://77448181749704",
	},
	["warrior-c-charge"] = {
		"rbxassetid://133725404040099",
		"rbxassetid://70726718379151",
		"rbxassetid://89253996132421",
	},
	["warrior-c-release"] = {
		"rbxassetid://115963188661673",
		"rbxassetid://81414810360269",
		"rbxassetid://72774007667646",
	},
	["warrior-dodge"] = { "rbxassetid://114769219859008", "rbxassetid://78397865085024", "rbxassetid://86090686331130" },
	["warrior-f-parry"] = {
		"rbxassetid://95345417830883",
		"rbxassetid://101492020953234",
		"rbxassetid://126133689163075",
	},
	["warrior-g-skyfall"] = {
		"rbxassetid://115702286405288",
		"rbxassetid://113362030206306",
		"rbxassetid://112106553053018",
	},
	["warrior-guard"] = { "rbxassetid://74711211344258", "rbxassetid://136457895651744", "rbxassetid://72465070222900" },
	["warrior-land"] = { "rbxassetid://97486001388715", "rbxassetid://99181583638214", "rbxassetid://128411264195813" },
	["warrior-step-1"] = {
		"rbxassetid://122183812779633",
		"rbxassetid://115895677951110",
		"rbxassetid://85151761706466",
	},
	["warrior-step-2"] = {
		"rbxassetid://84713350944003",
		"rbxassetid://139371759528037",
		"rbxassetid://102295098957219",
	},
	["warrior-step-3"] = {
		"rbxassetid://140428680718002",
		"rbxassetid://94869358971786",
		"rbxassetid://104571067858688",
	},
	["warrior-step-4"] = {
		"rbxassetid://128128336752763",
		"rbxassetid://126303714708915",
		"rbxassetid://109503519543041",
	},
	["warrior-v-whirlwind"] = {
		"rbxassetid://79189838587105",
		"rbxassetid://99935157474384",
		"rbxassetid://113337095227521",
	},
	["warrior-x-lunge"] = {
		"rbxassetid://138743929722258",
		"rbxassetid://89687649845066",
		"rbxassetid://88212808993625",
	},
	["warrior-z-combo"] = {
		"rbxassetid://85454198083895",
		"rbxassetid://90930817377215",
		"rbxassetid://118543702461386",
	},
} :: { [string]: { string } }

return StormAssets
