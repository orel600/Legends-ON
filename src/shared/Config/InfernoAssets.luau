--!strict
-- Fire Mage (Orel 12-11): the LegendsOn group (1009357979) asset ids of the Inferno kit, uploaded with the group key by
-- art/vfx/fire-mage/upload/upload_group.py (results: art/vfx/fire-mage/upload/*.json). Sources: creative-work/fire-mage
-- (vfx-designer sprites coloured through Elements.inferno by upload/export_png.py; sfx-designer sounds later).

local InfernoAssets = {}

-- sprite -> { image id, flipbook grid (1, 2 or 4) }; the key is <name>__<ramp>
InfernoAssets.Sprites = {
	circle_geo__ramp = { "rbxassetid://133050394440187", 1 },
	circle_minimal__ramp = { "rbxassetid://91365398135439", 1 },
	circle_runes__ramp = { "rbxassetid://134613271452563", 1 },
	crater__smoke = { "rbxassetid://83511412204970", 1 },
	dark_smoke_sheet__smoke = { "rbxassetid://81731267547091", 4 },
	droplets__ramp = { "rbxassetid://88447012760528", 4 },
	embers__ramp = { "rbxassetid://96041113169922", 4 },
	explosion_sheet__ramp = { "rbxassetid://129230771771595", 4 },
	fire_burst__ramp = { "rbxassetid://95071640211000", 1 },
	fire_column__ramp = { "rbxassetid://91285809470725", 1 },
	fire_comet__ramp = { "rbxassetid://127350671345303", 1 },
	fire_crown__ramp = { "rbxassetid://128098459757213", 1 },
	fire_eruption__ramp = { "rbxassetid://95562977163501", 1 },
	fire_flash__ramp = { "rbxassetid://85229344929159", 1 },
	fire_flicks__ramp = { "rbxassetid://100072451288624", 4 },
	fire_ring__ramp = { "rbxassetid://114061569728289", 1 },
	fire_scorch__ramp = { "rbxassetid://118844863658658", 1 },
	fire_slashes__ramp = { "rbxassetid://101688484270845", 2 },
	fire_slashes_thin__ramp = { "rbxassetid://83210646448077", 2 },
	fire_spike__ramp = { "rbxassetid://132285626962314", 1 },
	fire_streak__ramp = { "rbxassetid://114997436099016", 1 },
	fire_sun__ramp = { "rbxassetid://133101190479927", 1 },
	fire_swirl__ramp = { "rbxassetid://89599851048061", 1 },
	fire_swirl_light__ramp = { "rbxassetid://134190431101401", 1 },
	fire_vortex__ramp = { "rbxassetid://138822107323575", 1 },
	fire_wall__ramp = { "rbxassetid://89951445366759", 1 },
	fire_whip_torn__ramp = { "rbxassetid://113487631306900", 1 },
	fireball_sheet__ramp = { "rbxassetid://99519543575252", 4 },
	fireball_violent_sheet__ramp = { "rbxassetid://92393003933295", 4 },
	flame_roar_sheet__ramp = { "rbxassetid://75034581237869", 4 },
	flame_sheet__ramp = { "rbxassetid://77642407187446", 4 },
	flame_wisp_sheet__ramp = { "rbxassetid://78652210160762", 4 },
	flames_variety__ramp = { "rbxassetid://89926041441024", 4 },
	glints__ramp = { "rbxassetid://83805837922767", 2 },
	ground_cracks__smoke = { "rbxassetid://120270705626905", 2 },
	ground_dust_sheet__smoke = { "rbxassetid://91078774940701", 4 },
	hitspark_sheet__ramp = { "rbxassetid://97971789467438", 4 },
	impact_stars__ramp = { "rbxassetid://127434985511883", 2 },
	light_rays__ramp = { "rbxassetid://81306236551996", 2 },
	rift__ramp = { "rbxassetid://135778738954589", 1 },
	rubble__char = { "rbxassetid://130304046879350", 4 },
	rune_band__ramp = { "rbxassetid://131950300253901", 1 },
	scorch_soot__smoke = { "rbxassetid://138189556513446", 1 },
	shock_rings__ramp = { "rbxassetid://136998372671316", 2 },
	shockwave_sheet__ramp = { "rbxassetid://84730147277649", 4 },
	sigils__ramp = { "rbxassetid://135365528351486", 2 },
	smoke_puff_sheet__smoke = { "rbxassetid://133935141595770", 4 },
	spark_streaks__ramp = { "rbxassetid://111545314082257", 4 },
	speed_lines__ramp = { "rbxassetid://113638984873996", 1 },
	void_core__ramp = { "rbxassetid://117343295979970", 1 },
} :: { [string]: { any } }

-- static meshes as uploaded MeshParts (none: every Inferno solid is a baked vertex flipbook, VFX/Inferno/Mesh.bake)
InfernoAssets.Meshes = {} :: { [string]: { any } }

-- sound cue -> its asset (sfx-designer: ElevenLabs takes via Creative Claw, Orel's yes 12-11, layered with
-- recorded weight; art/audio/fire-mage, uploads.json; recipes in creative-work/fire-mage/sfx)
InfernoAssets.Sounds = {
	FM_Barrier_Hum = { "rbxassetid://93541081610775" },
	FM_Barrier_Ignite = { "rbxassetid://106247877259115" },
	FM_Barrier_Pulse = { "rbxassetid://97011221085353" },
	FM_Bolt_Cast = { "rbxassetid://100810063220408" },
	FM_Bolt_Hit = { "rbxassetid://105155632766892" },
	FM_Burn_Tick = { "rbxassetid://108506377338272" },
	FM_Eruption_Blast = { "rbxassetid://137015932414179" },
	FM_Eruption_Charge = { "rbxassetid://119533895628085" },
	FM_Hit_Crackle = { "rbxassetid://111194719087888" },
	FM_Meteor_Fall = { "rbxassetid://125005832583119" },
	FM_Meteor_Impact = { "rbxassetid://110559777676845" },
	FM_Meteor_Rift = { "rbxassetid://104341183316822" },
	FM_Meteor_Tail = { "rbxassetid://79539439835655" },
	FM_Solar_Charge = { "rbxassetid://109806536320785" },
	FM_Solar_Impact = { "rbxassetid://119687965988527" },
	FM_Solar_Release = { "rbxassetid://134321587397307" },
	FM_Step = { "rbxassetid://72039222286577" },
	FM_Tsunami_Crash = { "rbxassetid://103077109530963" },
	FM_Tsunami_Rise = { "rbxassetid://119221797589718" },
	FM_Vortex_End = { "rbxassetid://107756544897441" },
	FM_Vortex_Pulse = { "rbxassetid://109441184663727" },
	FM_Vortex_Start = { "rbxassetid://97590996200773" },
} :: { [string]: { string } }

return InfernoAssets
