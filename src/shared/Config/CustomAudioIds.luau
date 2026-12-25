--!strict
-- Our own CreativeClaw sounds (Zora 3, 30.11): save-as name -> Roblox audio asset id.
-- Uploaded 30.11 from RonRonNoa29 (Open Cloud). 0 = not uploaded yet: every slot that uses it falls back to its old library sound or stays silent.
-- After the upload from Nir's account (RonRonNoa29), paste each number here. Nothing else changes.
-- REMEMBER: a private audio plays only after it is granted to the experience
-- (Creator Dashboard > Development Items > Audio > Permissions > Experiences).
-- Source files and the measured notes: creativeclaw/game-assets/sounds-manifest.md.

local CustomAudioIds = {
	-- Gathering
	lo_chop_1 = 132199827292488,
	lo_chop_2 = 126289982093845,
	lo_mine_1 = 117791296667403,
	lo_mine_2 = 116010218863276,
	lo_crit = 97210482521098,
	lo_tree_crash = 78581646821430,
	lo_rock_burst = 124598123483910,
	lo_rare = 133565661152780,
	lo_frenzy = 99962366704401,
	lo_upgrade = 85246466467235,
	lo_golden = 74026237090869,
	-- UI and stings
	lo_levelup = 120915026603538,
	lo_coins = 75307311522641,
	lo_quest_done = 111981381396144,
	lo_unlock = 99446413339995,
	lo_zone_frost = 111710047501822,
	lo_zone_ember = 91249890117821,
	-- Boss and elites
	lo_boss_horn = 103771497230437,
	lo_boss_roar = 98635519697052,
	lo_boss_slam = 130433603810373,
	lo_elite_spawn = 85392442207792,
	lo_elite_death = 78153813795786,
	lo_trophy = 94802221175001,
	-- Ambience
	lo_amb_town_day = 78577485977118,
	lo_amb_town_night = 138353694161038,
	lo_amb_meadow = 84646309751919,
	lo_amb_frost_wind = 124603417639951,
	lo_amb_lava = 126207168499751,
	lo_amb_fountain = 102689921547124,
	lo_amb_forge = 74512268392069,
	lo_bell = 101356189957481,
	lo_bridge = 85511637486923,
	-- Music
	lo_mus_town = 79197008400212,
	lo_mus_town_night = 102592270540136,
	lo_mus_meadow = 136552113276853,
	lo_mus_frost = 121363797102871,
	lo_mus_ember = 90892611234287,
	-- Open world (Orel 3.12, placed by Nir 4.12; group LegendsOn): Dark forest near camps, Medieval road on the roads.
	lo_mus_forest = 140550683233659, -- "LO Music Dark Forest", 58.98 s
	lo_mus_road = 122406433364859, -- "LO Music Medieval Road", 61.05 s
	lo_mus_boss = 103172247335107, -- the new boss take (Orel 3.12; group LegendsOn)
	lo_mus_boss_legacy = 113031658131856, -- the first boss take, kept (never deleted)
	-- Combat music (Orel 3.12: "keep it all; the second track is the main one"), uploaded to the
	-- LegendsOn group by the PC operator 3.12 (lengths in AudioConfig LoopEnd).
	lo_mus_war_drums = 128575466784762, -- Stage1, the main fight track
	lo_mus_stage2 = 124330335440117, -- Stage2
	lo_mus_spare = 82396615552654, -- Stage3 (spare)

	-- Kill juice (Magna 7, 1.12): uploaded 1.12 from RonRonNoa29 (files: creativeclaw/game-assets/kill-sounds-log.md)
	lo_kill_pop = 89946595852280,
	lo_kill_big = 140385899723395,
	lo_coin_pickup = 81772202660703,
	-- Story voices (Gordon 4, 1.12): Elder Maren = designed ElevenLabs voice, Hunter Bram = stock ElevenLabs "Austin".
	-- Files and checks: creativeclaw/game-assets/story-voices-log.md. Uploaded 1.12 from RonRonNoa29.
	lo_vo_maren_hero = 121588958755083,
	lo_vo_maren_horns = 133210767123568, -- re-recorded 2.12: "Horns, Rowan said?"
	lo_vo_maren_armour = 108564996039359,
	lo_vo_maren_care = 120560053133048,
	lo_vo_maren_warden = 78156809423529,
	lo_vo_bram_sent = 98284301443063,
	lo_vo_bram_horns = 104399627976539,
	lo_vo_bram_tracks = 90923263522092,
	lo_vo_bram_peaks = 98939309593435,
	lo_vo_bram_friends = 92469699803640,
	-- Per-weapon hit impacts (combat feel 2.12; SoundConfig.HitRules). Uploaded 2.12 by Asta 3 (RonRonNoa29).
	lo_hit_blade = 121498117316659,
	lo_hit_blunt = 82951848449921,
	lo_hit_magic = 87416172469968,
	-- Spam-tap variety (3.12): more takes of the blade / blunt hit and our own swing whooshes, uploaded
	-- to group LegendsOn by Asta 3. A take that does not load is skipped (SoundFX checks the real load).
	lo_hit_blade_2 = 102421190103081,
	lo_hit_blade_3 = 135133357344013,
	lo_hit_blade_4 = 107748027150328,
	lo_hit_blunt_2 = 97122072092824,
	lo_hit_blunt_3 = 127364921294956,
	lo_swing_1 = 111605688603038,
	lo_swing_2 = 132010835989966,
	lo_swing_3 = 72245358517406,
	-- Arrow thwack: re-uploaded to group LegendsOn 3.12 (the RonRonNoa29 copy 75041634978325 is
	-- refused in the group game). SoundFX falls back to the placeholder if it ever fails to load.
	lo_hit_arrow = 80813122099121,
	-- Town life (3.12): market crowd and chicken coop loops (TownConfig.Sounds), dog bark and cat
	-- meow one-shots (TownsfolkConfig.Sounds). Uploaded 3.12 to group LegendsOn by Asta 3.
	lo_amb_market = 130150195207820,
	lo_amb_chickens = 132663907205587,
	lo_dog_bark = 128240198964680,
	lo_cat_meow = 123261594044372,
	-- Button feel (4.12): tap, menu close, "no" (AudioConfig.Ui Tap / Close / Refuse). 0 = not uploaded yet.
	lo_ui_tap = 136680624893433, -- group LegendsOn 4.12 (try 2, normalised +8 dB, 0.35 s)
	lo_ui_close = 100615251400485, -- group LegendsOn 4.12, first 0.44 s of silence trimmed (not 137378661818930)
	lo_ui_refuse = 75989721506088, -- group LegendsOn 4.12
	-- Feel pass 5.12: group LegendsOn, Use granted to the test universe (moderation was "Reviewing" at upload)
	lo_vo_beast_1 = 87199066911250,
	lo_vo_beast_2 = 107517831279498,
	lo_vo_beast_3 = 70853090668753,
	lo_vo_slime_1 = 138280662838565,
	lo_vo_slime_2 = 95718844607537,
	lo_vo_slime_3 = 140001721831508,
	lo_vo_brute_1 = 83029072349942,
	lo_vo_brute_2 = 98179399425179,
	lo_vo_brute_3 = 124404533541631,
	lo_vo_flyer_1 = 129262065895537,
	lo_vo_flyer_2 = 133685477329250,
	lo_vo_flyer_3 = 76542999511564,
	lo_vo_spirit_1 = 98209406424992,
	lo_vo_spirit_2 = 113924434594348,
	lo_vo_spirit_3 = 124252886196361,
	lo_steps_stone = 89346491153957, -- a slow walk; Footsteps plays one step at a time (PlaybackRegion)
	lo_steps_wood = 116147318966799,
	lo_steps_snow = 96352403820024,
	lo_heartbeat = 84657995817343, -- low-HP heartbeat (DamageVignette)
	lo_steps_ash = 74860665964736, -- also the grass steps (softer, lower)
	-- Tank overhaul (Orel 12-09, ElevenLabs via Creative Claw, group LegendsOn; art/audio/tank/overhaul/).
	-- The Tank's move layers are in TankFXConfig.Layers; these two are his step layer (FootstepConfig).
	lo_tank_footstep = 96376296357109,
	lo_tank_armor_shift = 111942191774208,
} :: { [string]: number }

local Ids = {}

-- The asset id of one of our sounds, or nil while it is 0 / unknown.
function Ids.get(name: string): number?
	local id = CustomAudioIds[name]
	return if id and id > 0 then id else nil
end

-- { id } or {}: for configs that take a list of numeric ids.
function Ids.list(name: string): { number }
	local id = Ids.get(name)
	return if id then { id } else {}
end

-- { "rbxassetid://id", ...fallback } for configs that take content strings (first that loads wins).
function Ids.content(names: { string }, fallback: { string }): { string }
	local out = {}
	for _, name in names do
		local id = Ids.get(name)
		if id then
			table.insert(out, `rbxassetid://{id}`)
		end
	end
	for _, content in fallback do
		table.insert(out, content)
	end
	return out
end

Ids.All = CustomAudioIds
return Ids
