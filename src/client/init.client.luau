--!strict
-- Client entry point. The client only sends intents and shows results; the server decides.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local ArenaLook = require(script.ArenaLook)
local CameraOptions = require(script.CameraOptions)
local CombatInput = require(script.CombatInput)
local CombatFeedback = require(script.CombatFeedback)
local HealthBars = require(script.HealthBars)
local Spectate = require(script.Spectate)
local CharacterSelect = require(script.CharacterSelect)
local CreatureRim = require(script.CreatureRim)
local CreatureTelegraphs = require(script.CreatureTelegraphs)
local StageHud = require(script.StageHud)
local ForgePrompt = require(script.ForgePrompt)
local PlayerLight = require(script.PlayerLight)
local CharacterNightFill = require(script.CharacterNightFill)
local GroundShadows = require(script.GroundShadows)
local ContactShadows = require(script.ContactShadows)
local CharacterAnimator = require(script.CharacterAnimator)
local RigGripFollow = require(script.RigGripFollow)
local HeroShadow = require(script.HeroShadow)
local HeroBodyFallback = require(script.HeroBodyFallback)
local ArmorCapFollow = require(script.ArmorCapFollow)
local StormrendFX = require(script.StormrendFX)
local WarriorFX = require(script.VFX.WarriorFX)
local TankFX = require(script.VFX.TankFX)
local AssassinFX = require(script.VFX.AssassinFX)
local ArcherFX = require(script.VFX.ArcherFX)
local MageFX = require(script.VFX.MageFX)
local MageInferno = require(script.VFX.MageInferno)
local FireMageHud = require(script.FireMageHud)
local TankArmorFX = require(script.VFX.TankArmorFX)
local WarriorRestFX = require(script.VFX.WarriorRestFX)
local VfxLibrary = require(script.VFX.Library.VfxLibrary)
local HeroPose = require(script.HeroPose)
local CombatVFX = require(script.CombatVFX)
local MageSpellFX = require(script.MageSpellFX)
local AssassinSmokeFX = require(script.AssassinSmokeFX)
local HitFeedback = require(script.HitFeedback)
local WeaponSkillFX = require(script.WeaponSkillFX)
local ClassSkillFX = require(script.ClassSkillFX)
local SkillBar = require(script.SkillBar)
local SkillLoadout = require(script.SkillLoadout)
local CrystalStaffSpin = require(script.CrystalStaffSpin)
local SoundFX = require(script.SoundFX)
local TownLife = require(script.TownLife)
local TownAmbience = require(script.TownAmbience)
local TankLook = require(script.TankLook)
local HeroRim = require(script.HeroRim)
local Townsfolk = require(script.Townsfolk)
local ZoneLook = require(script.ZoneLook)
local SkyClouds = require(script.SkyClouds)
local ZoneMonsterAnimator = require(script.ZoneMonsterAnimator)
local WildCreatureAnimator = require(script.WildCreatureAnimator)
local KeeperAnimator = require(script.KeeperAnimator)
-- Gauche HUD + game feel (cosmetic, client only)
local CoinCounter = require(script.CoinCounter)
local DamageVignette = require(script.DamageVignette)
local BossBar = require(script.BossBar)
local WorldBossHud = require(script.WorldBossHud)
local ComboCounter = require(script.ComboCounter)
local RunScreens = require(script.RunScreens)
local ControlsHints = require(script.ControlsHints)
local MusicDirector = require(script.MusicDirector)
local ForgeCard = require(script.ForgeCard)
local QuestTracker = require(script.QuestTracker)
local BountyLine = require(script.BountyLine)
local Errands = require(script.Errands)
local Story = require(script.Story)
local GatherFx = require(script.GatherFx)
local GatherBag = require(script.GatherBag)
local GatherJuice = require(script.GatherJuice)
local GearPrompt = require(script.GearPrompt)
local CapeSway = require(script.CapeSway)
local TierWash = require(script.TierWash)
local PostGlow = require(script.PostGlow)
local CharacterOutline = require(script.CharacterOutline)
local AmbientMotion = require(script.AmbientMotion)
local PerfProbe = require(script.PerfProbe)
local CameraNudge = require(script.CameraNudge)
local TeleportCamera = require(script.TeleportCamera)
local WildEliteFx = require(script.WildEliteFx)
local BossAnimator = require(script.BossAnimator)
local WildSounds = require(script.WildSounds)
local SettingsPanel = require(script.SettingsPanel)
local TitleScreen = require(script.TitleScreen)
local TownMap = require(script.TownMap)
local WorldLife = require(script.WorldLife)
local ViewFade = require(script.ViewFade)
local WorldDiscoveryUi = require(script.WorldDiscoveryUi)
local ReadyFeedback = require(script.ReadyFeedback)
local Tutorial = require(script.Tutorial)
local PortalCountdown = require(script.PortalCountdown)
local HudVisibility = require(script.HudVisibility)
local PartyHud = require(script.PartyHud)
local FistFX = require(script.FistFX)
local FriendInvite = require(script.FriendInvite)
local ShopCard = require(script.ShopCard)
local WildFeel = require(script.WildFeel)
local KillJuice = require(script.KillJuice)
local BossFightFx = require(script.BossFightFx)
local XpBar = require(script.XpBar)
local DailyCard = require(script.DailyCard)
local LegendsBook = require(script.LegendsBook)
local GearBag = require(script.GearBag)
local PetFollow = require(script.PetFollow)
local StartOver = require(script.StartOver)
local StatsPanel = require(script.StatsPanel)
local WorldMap = require(script.WorldMap)
local MoveFx = require(script.MoveFx)
local Footsteps = require(script.Footsteps)
local ButtonFeel = require(script.ButtonFeel)

-- Camera needs nothing from the server, so it starts first.
-- One screen that fails to start must not take the rest of the HUD with it: this chain used to
-- run unguarded, so one error silently cost that player everything after it - the XP bar, the
-- gear bag, the daily card, the Legends Book (code review, 2.12). Client-only, cosmetic failures:
-- the server is authoritative, so a missing screen never changes what actually happens.
local function startModule(name: string, start: () -> ...any)
	local ok, err = pcall(start)
	if not ok then
		warn(`[Client] {name}.start() FAILED, the rest of the HUD still runs: {err}`)
	end
end

startModule("CameraOptions", CameraOptions.start)
startModule("ButtonFeel", ButtonFeel.start) -- every button squishes on tap + menu sounds (silent until uploaded)
startModule("ArenaLook", ArenaLook.start) -- the arena run's darkness, on the run players' screens only
startModule("TankLook", TankLook.start) -- the Tank look sample: arena grade + bloom
startModule("HeroRim", HeroRim.start) -- rim lights on the local hero, per class (HeroRimConfig)
startModule("PlayerLight", PlayerLight.start)
startModule("CharacterNightFill", CharacterNightFill.start)
startModule("GroundShadows", GroundShadows.start) -- blob shadows under monsters, NPCs, pets, loot
startModule("ContactShadows", ContactShadows.start) -- dark bases under trees, rocks, walls, houses (5.12)
startModule("CharacterAnimator", CharacterAnimator.start)
startModule("RigGripFollow", RigGripFollow.start)
startModule("HeroShadow", HeroShadow.start) -- a blob shadow under hero bodies
startModule("HeroBodyFallback", HeroBodyFallback.start) -- a hero body that fails to load: the avatar again
startModule("ArmorCapFollow", ArmorCapFollow.start)

local ok, serverTime = pcall(function(): any
	return Net.getFunction("Ping"):InvokeServer()
end)

if ok and type(serverTime) == "number" then
	print(`Connected to server (server time {string.format("%.2f", serverTime)})`)
else
	warn(`Ping to server failed: {serverTime}`)
end

-- Ping returning means the server published its remotes, so these find them right away.
startModule("HealthBars", HealthBars.start)
startModule("CombatFeedback", CombatFeedback.start)
startModule("StormrendFX", StormrendFX.start)
startModule("WarriorFX", WarriorFX.start) -- the rebuilt Warrior effects (WarriorFXConfig.UseNew; off = legacy)
startModule("TankFX", TankFX.start) -- the Tank's style-C moves (TN1-TN8), wrap colour = armour colourway
startModule("AssassinFX", AssassinFX.start) -- the Assassin's AS1-AS7 (style C, Neon Toon), recorded from the sample
startModule("ArcherFX", ArcherFX.start) -- the Archer's picked starfall moves (AR1-AR8 B), arrow B, sapphire
startModule("MageFX", MageFX.start) -- the Mage's picked moves (MG1-MG9 A, neon toon), from the samples' own frames
startModule("MageInferno", MageInferno.start) -- the Fire Mage (12-11): Inferno kit on the FM_* clips
startModule("FireMageHud", FireMageHud.start) -- the Fire Mage's heat seam + medallion cooldowns
startModule("TankArmorFX", TankArmorFX.start) -- the Tank set's sparkles, rune motes and wisps
startModule("VfxLibrary", VfxLibrary.start) -- the shared VFX library runtime (vfx-library/)
startModule("WarriorRestFX", WarriorRestFX.start) -- the Warrior sword at rest, client only, near players only
startModule("ReadyFeedback", ReadyFeedback.start) -- "not ready" on specials / skills + the phone Special button's cooldown sweep
startModule("CameraNudge", CameraNudge.start) -- camera kicks / shakes that never drift the camera (undone every frame)
startModule("TeleportCamera", TeleportCamera.start) -- after a teleport the camera swings behind the hero
startModule("HeroPose", HeroPose.start) -- carry pose + full-body swings: plain R15 avatars, and rigged heroes whenever no attack clip plays
startModule("CombatVFX", CombatVFX.start)
startModule("FistFX", FistFX.start) -- the tank's punch shockwaves (open world)
startModule("MageSpellFX", MageSpellFX.start) -- the mage's arcane bolts + Cold Burst (open world)
startModule("AssassinSmokeFX", AssassinSmokeFX.start) -- the assassin's smoke bomb + vanish ghost (open world)
startModule("HitFeedback", HitFeedback.start)
startModule("WeaponSkillFX", WeaponSkillFX.start) -- Gauche 3: weapon skill looks, scorch pips
startModule("ClassSkillFX", ClassSkillFX.start) -- Gauche 4: class skill looks + exposed / marked / poison / shield / fury marks
startModule("SkillBar", SkillBar.start) -- Gauche 4: both skill buttons' cooldowns
startModule("SkillLoadout", SkillLoadout.start) -- Gauche 4: the Skills screen + "NEW SKILL" card
startModule("CrystalStaffSpin", CrystalStaffSpin.start)
startModule("SoundFX", SoundFX.start)
startModule("CombatInput", CombatInput.start)
startModule("StageHud", StageHud.start)
startModule("ForgePrompt", ForgePrompt.start)
startModule("Spectate", Spectate.start)
startModule("CharacterSelect", CharacterSelect.start)
startModule("CreatureRim", CreatureRim.start)
startModule("TownLife", TownLife.start)
startModule("TownAmbience", TownAmbience.start) -- town particles by day/night, torch flicker, warm glow in town
task.spawn(Townsfolk.start) -- (own thread: an error here never stops the rest) townsfolk, kids, dog and cat living in the town (cosmetic, client only)
startModule("ZoneLook", ZoneLook.start) -- world zones: light, weather and name banner
startModule("SkyClouds", SkyClouds.start) -- dynamic clouds, a mood per area (Noelle 5)
startModule("ZoneMonsterAnimator", ZoneMonsterAnimator.start) -- zone monsters: bones posed from code
startModule("WildCreatureAnimator", WildCreatureAnimator.start) -- free CC0 wild creatures (wolf, toad, blobs): bones posed from code
startModule("KeeperAnimator", KeeperAnimator.start) -- calm idle for shopkeepers that wear a rigged 3D model
startModule("PetFollow", PetFollow.start) -- pets trot after their owners (cosmetic)
startModule("CoinCounter", CoinCounter.start)
startModule("DamageVignette", DamageVignette.start)
startModule("BossBar", BossBar.start)
startModule("WorldBossHud", WorldBossHud.start) -- the hourly world boss: countdown line + wake banner
startModule("ComboCounter", ComboCounter.start)
startModule("RunScreens", RunScreens.start)
startModule("ControlsHints", ControlsHints.start)
startModule("MusicDirector", MusicDirector.start)
startModule("ForgeCard", ForgeCard.start)
startModule("QuestTracker", QuestTracker.start)
startModule("BountyLine", BountyLine.start)
startModule("Errands", Errands.start) -- town errand line + "!"/"?" over givers + find beacons
startModule("Story", Story.start) -- the main story: top line + arrow, light column, "!" on the Elder, chapter cards
startModule("GatherFx", GatherFx.start) -- chopping / mining show in the open world
startModule("ViewFade", ViewFade.start) -- props the camera can't see turn see-through while they block your view
startModule("GatherBag", GatherBag.start) -- wood + stone counter next to the coins
startModule("GatherJuice", GatherJuice.start) -- gathering sounds, lucky hits, Frenzy, golden nodes, rare finds, tool upgrades
startModule("WildEliteFx", WildEliteFx.start) -- elite / boss power tells fill up, trophy gems spin and sparkle
startModule("BossAnimator", BossAnimator.start) -- the wild boss's own walk and roar clips on its real model
startModule("WildSounds", WildSounds.start) -- boss / elite / trophy sounds (our own files, silent until uploaded)
startModule("StartOver", StartOver.start) -- the test-place "Start over" card; before SettingsPanel, which shows its row
startModule("SettingsPanel", SettingsPanel.start)
startModule("TitleScreen", TitleScreen.start)
startModule("TownMap", TownMap.start)
startModule("WorldLife", WorldLife.start) -- open world ambient life: birds, butterflies, fireflies, aurora, lava bursts
startModule("WorldDiscoveryUi", WorldDiscoveryUi.start) -- discovery banner, waystone + lore cards, local chest states
startModule("Tutorial", Tutorial.start)
startModule("PortalCountdown", PortalCountdown.start)
startModule("PartyHud", PartyHud.start)
startModule("FriendInvite", FriendInvite.start) -- Roblox friend-invite button + friend bonus badge
startModule("HudVisibility", HudVisibility.start)
startModule("ShopCard", ShopCard.start)
startModule("CreatureTelegraphs", CreatureTelegraphs.start)
startModule("WildFeel", WildFeel.start) -- extra hit feel on wild-camp creatures only
startModule("KillJuice", KillJuice.start) -- open-world kills: burst per zone, finishing punch, flying coins, streaks
startModule("BossFightFx", BossFightFx.start) -- Magna 8: boss / leader intros, rage, "MOVE!", big-hit shake, slow-motion deaths
startModule("StatsPanel", StatsPanel.start) -- hero stat points screen (opened from the XP bar / Menu)
startModule("XpBar", XpBar.start) -- hero level, XP bar, level-up popup + burst
startModule("MoveFx", MoveFx.start) -- run dust by ground, heal sparkles, spawn light (Nir 3.12)
startModule("Footsteps", Footsteps.start) -- steps by ground (feel pass 5.12)
startModule("GearPrompt", GearPrompt.start) -- Armory prompts show your own costs / equipped state
startModule("DailyCard", DailyCard.start) -- daily login streak reward card (after the tutorial is done)
startModule("LegendsBook", LegendsBook.start) -- the Legends Book: creatures, places, gear, trophies and their titles
startModule("GearBag", GearBag.start) -- the gear bag: everything you found, tap to wear (thread "Gauche 5")
startModule("WorldMap", WorldMap.start) -- the full world map: Menu > Map, the Map button / M, or tap the compass
startModule("CapeSway", CapeSway.start) -- legend-set capes lean back as heroes run (thread "Luck 5")
startModule("TierWash", TierWash.start) -- keeps the tier-wash Highlights of the nearest few heroes on (31 Highlight limit)
startModule("PostGlow", PostGlow.start) -- polish pass: bloom + sun rays per zone, day and night
startModule("CharacterOutline", CharacterOutline.start) -- polish pass: thin tinted outlines on heroes and NPCs
startModule("AmbientMotion", AmbientMotion.start) -- polish pass: leaves sway in the wind, water glints
-- Own thread, as Nir wrote it: it samples once a minute forever, so nothing waits for it
-- (startModule still reports if it throws). Real-device frame rate + memory (thread "Lucky 3").
task.spawn(startModule, "PerfProbe", PerfProbe.start)
