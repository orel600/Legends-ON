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
local CharacterAnimator = require(script.CharacterAnimator)
local RigGripFollow = require(script.RigGripFollow)
local ArmorCapFollow = require(script.ArmorCapFollow)
local StormrendFX = require(script.StormrendFX)
local R15AttackPose = require(script.R15AttackPose)
local CombatVFX = require(script.CombatVFX)
local HitFeedback = require(script.HitFeedback)
local WeaponSkillFX = require(script.WeaponSkillFX)
local ClassSkillFX = require(script.ClassSkillFX)
local SkillBar = require(script.SkillBar)
local SkillLoadout = require(script.SkillLoadout)
local CrystalStaffSpin = require(script.CrystalStaffSpin)
local SoundFX = require(script.SoundFX)
local TownLife = require(script.TownLife)
local TownAmbience = require(script.TownAmbience)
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
local PerfProbe = require(script.PerfProbe)
local WildEliteFx = require(script.WildEliteFx)
local BossAnimator = require(script.BossAnimator)
local WildSounds = require(script.WildSounds)
local SettingsPanel = require(script.SettingsPanel)
local TitleScreen = require(script.TitleScreen)
local TownMap = require(script.TownMap)
local WorldLife = require(script.WorldLife)
local ViewFade = require(script.ViewFade)
local WorldDiscoveryUi = require(script.WorldDiscoveryUi)
local Tutorial = require(script.Tutorial)
local PortalCountdown = require(script.PortalCountdown)
local HudVisibility = require(script.HudVisibility)
local PartyHud = require(script.PartyHud)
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
local StatsPanel = require(script.StatsPanel)
local WorldMap = require(script.WorldMap)

-- Each start() runs in its own pcall: one failing system warns instead of stopping every
-- system after it (audit 2.12 #5). pcall can yield, so starts that wait still work.
local failedStarts: { string } = {}
local function safeStart(name: string, start: () -> ())
	local ok, err = pcall(start)
	if not ok then
		table.insert(failedStarts, name)
		warn(`[init] {name}.start failed: {err}`)
	end
end

-- Camera needs nothing from the server, so it starts first.
safeStart("CameraOptions", CameraOptions.start)
safeStart("ArenaLook", ArenaLook.start) -- the arena run's darkness, on the run players' screens only
safeStart("PlayerLight", PlayerLight.start)
safeStart("CharacterNightFill", CharacterNightFill.start)
safeStart("CharacterAnimator", CharacterAnimator.start)
safeStart("RigGripFollow", RigGripFollow.start)
safeStart("ArmorCapFollow", ArmorCapFollow.start)

local ok, serverTime = pcall(function(): any
	return Net.getFunction("Ping"):InvokeServer()
end)

if ok and type(serverTime) == "number" then
	print(`Connected to server (server time {string.format("%.2f", serverTime)})`)
else
	warn(`Ping to server failed: {serverTime}`)
end

-- Ping returning means the server published its remotes, so these find them right away.
safeStart("HealthBars", HealthBars.start)
safeStart("CombatFeedback", CombatFeedback.start)
safeStart("StormrendFX", StormrendFX.start)
safeStart("R15AttackPose", R15AttackPose.start) -- arm poses for plain R15 avatars (no rigged visual = no attack clips)
safeStart("CombatVFX", CombatVFX.start)
safeStart("HitFeedback", HitFeedback.start)
safeStart("WeaponSkillFX", WeaponSkillFX.start) -- Gauche 3: weapon skill looks, scorch pips
safeStart("ClassSkillFX", ClassSkillFX.start) -- Gauche 4: class skill looks + exposed / marked / poison / shield / fury marks
safeStart("SkillBar", SkillBar.start) -- Gauche 4: both skill buttons' cooldowns
safeStart("SkillLoadout", SkillLoadout.start) -- Gauche 4: the Skills screen + "NEW SKILL" card
safeStart("CrystalStaffSpin", CrystalStaffSpin.start)
safeStart("SoundFX", SoundFX.start)
safeStart("CombatInput", CombatInput.start)
safeStart("StageHud", StageHud.start)
safeStart("ForgePrompt", ForgePrompt.start)
safeStart("Spectate", Spectate.start)
safeStart("CharacterSelect", CharacterSelect.start)
safeStart("CreatureRim", CreatureRim.start)
safeStart("TownLife", TownLife.start)
safeStart("TownAmbience", TownAmbience.start) -- town particles by day/night, torch flicker, warm glow in town
task.spawn(Townsfolk.start) -- (own thread: an error here never stops the rest) townsfolk, kids, dog and cat living in the town (cosmetic, client only)
safeStart("ZoneLook", ZoneLook.start) -- world zones: light, weather and name banner
safeStart("SkyClouds", SkyClouds.start) -- dynamic clouds, a mood per area (Noelle 5)
safeStart("ZoneMonsterAnimator", ZoneMonsterAnimator.start) -- zone monsters: bones posed from code
safeStart("WildCreatureAnimator", WildCreatureAnimator.start) -- free CC0 wild creatures (wolf, toad, blobs): bones posed from code
safeStart("KeeperAnimator", KeeperAnimator.start) -- calm idle for shopkeepers that wear a rigged 3D model
safeStart("PetFollow", PetFollow.start) -- pets trot after their owners (cosmetic)
safeStart("CoinCounter", CoinCounter.start)
safeStart("DamageVignette", DamageVignette.start)
safeStart("BossBar", BossBar.start)
safeStart("WorldBossHud", WorldBossHud.start) -- the hourly world boss: countdown line + wake banner
safeStart("ComboCounter", ComboCounter.start)
safeStart("RunScreens", RunScreens.start)
safeStart("ControlsHints", ControlsHints.start)
safeStart("MusicDirector", MusicDirector.start)
safeStart("ForgeCard", ForgeCard.start)
safeStart("QuestTracker", QuestTracker.start)
safeStart("BountyLine", BountyLine.start)
safeStart("Errands", Errands.start) -- town errand line + "!"/"?" over givers + find beacons
safeStart("Story", Story.start) -- the main story: top line + arrow, light column, "!" on the Elder, chapter cards
safeStart("GatherFx", GatherFx.start) -- chopping / mining show in the open world
safeStart("ViewFade", ViewFade.start) -- props the camera can't see turn see-through while they block your view
safeStart("GatherBag", GatherBag.start) -- wood + stone counter next to the coins
safeStart("GatherJuice", GatherJuice.start) -- gathering sounds, lucky hits, Frenzy, golden nodes, rare finds, tool upgrades
safeStart("WildEliteFx", WildEliteFx.start) -- elite / boss power tells fill up, trophy gems spin and sparkle
safeStart("BossAnimator", BossAnimator.start) -- the wild boss's own walk and roar clips on its real model
safeStart("WildSounds", WildSounds.start) -- boss / elite / trophy sounds (our own files, silent until uploaded)
safeStart("SettingsPanel", SettingsPanel.start)
safeStart("TitleScreen", TitleScreen.start)
safeStart("TownMap", TownMap.start)
safeStart("WorldLife", WorldLife.start) -- open world ambient life: birds, butterflies, fireflies, aurora, lava bursts
safeStart("WorldDiscoveryUi", WorldDiscoveryUi.start) -- discovery banner, waystone + lore cards, local chest states
safeStart("Tutorial", Tutorial.start)
safeStart("PortalCountdown", PortalCountdown.start)
safeStart("PartyHud", PartyHud.start)
safeStart("FriendInvite", FriendInvite.start) -- Roblox friend-invite button + friend bonus badge
safeStart("HudVisibility", HudVisibility.start)
safeStart("ShopCard", ShopCard.start)
safeStart("CreatureTelegraphs", CreatureTelegraphs.start)
safeStart("WildFeel", WildFeel.start) -- extra hit feel on wild-camp creatures only
safeStart("KillJuice", KillJuice.start) -- open-world kills: burst per zone, finishing punch, flying coins, streaks
safeStart("BossFightFx", BossFightFx.start) -- Magna 8: boss / leader intros, rage, "MOVE!", big-hit shake, slow-motion deaths
safeStart("StatsPanel", StatsPanel.start) -- hero stat points screen (opened from the XP bar / Menu)
safeStart("XpBar", XpBar.start) -- hero level, XP bar, level-up popup + burst
safeStart("GearPrompt", GearPrompt.start) -- Armory prompts show your own costs / equipped state
safeStart("DailyCard", DailyCard.start) -- daily login streak reward card (after the tutorial is done)
safeStart("LegendsBook", LegendsBook.start) -- the Legends Book: creatures, places, gear, trophies and their titles
safeStart("GearBag", GearBag.start) -- the gear bag: everything you found, tap to wear (thread "Gauche 5")
safeStart("WorldMap", WorldMap.start) -- the full world map: Menu > Map, the Map button / M, or tap the compass
safeStart("CapeSway", CapeSway.start) -- legend-set capes lean back as heroes run (thread "Luck 5")
task.spawn(PerfProbe.start) -- real-device frame rate + memory, one sample a minute (thread "Lucky 3")

-- One clear line when anything failed to start (the game runs on without it: look here first).
if #failedStarts > 0 then
	warn(`[init] {#failedStarts} system(s) failed to start: {table.concat(failedStarts, ", ")}`)
end
