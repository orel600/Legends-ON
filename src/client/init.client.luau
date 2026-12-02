--!strict
-- Client entry point. The client only sends intents and shows results; the server decides.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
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
local CameraNudge = require(script.CameraNudge)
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
local StatsPanel = require(script.StatsPanel)
local WorldMap = require(script.WorldMap)

-- Camera needs nothing from the server, so it starts first.
CameraOptions.start()
PlayerLight.start()
CharacterNightFill.start()
CharacterAnimator.start()
RigGripFollow.start()
ArmorCapFollow.start()

local ok, serverTime = pcall(function(): any
	return Net.getFunction("Ping"):InvokeServer()
end)

if ok and type(serverTime) == "number" then
	print(`Connected to server (server time {string.format("%.2f", serverTime)})`)
else
	warn(`Ping to server failed: {serverTime}`)
end

-- Ping returning means the server published its remotes, so these find them right away.
HealthBars.start()
CombatFeedback.start()
StormrendFX.start()
ReadyFeedback.start() -- "not ready" on specials / skills + the phone Special button's cooldown sweep
CameraNudge.start() -- camera kicks / shakes that never drift the camera (undone every frame)
HeroPose.start() -- carry pose + full-body swings for plain R15 avatars (no rigged visual = no attack clips)
CombatVFX.start()
FistFX.start() -- the tank's punch shockwaves (open world)
MageSpellFX.start() -- the mage's arcane bolts + Cold Burst (open world)
AssassinSmokeFX.start() -- the assassin's smoke bomb + vanish ghost (open world)
HitFeedback.start()
WeaponSkillFX.start() -- Gauche 3: weapon skill looks, scorch pips
ClassSkillFX.start() -- Gauche 4: class skill looks + exposed / marked / poison / shield / fury marks
SkillBar.start() -- Gauche 4: both skill buttons' cooldowns
SkillLoadout.start() -- Gauche 4: the Skills screen + "NEW SKILL" card
CrystalStaffSpin.start()
SoundFX.start()
CombatInput.start()
StageHud.start()
ForgePrompt.start()
Spectate.start()
CharacterSelect.start()
CreatureRim.start()
TownLife.start()
TownAmbience.start() -- town particles by day/night, torch flicker, warm glow in town
task.spawn(Townsfolk.start) -- (own thread: an error here never stops the rest) townsfolk, kids, dog and cat living in the town (cosmetic, client only)
ZoneLook.start() -- world zones: light, weather and name banner
SkyClouds.start() -- dynamic clouds, a mood per area (Noelle 5)
ZoneMonsterAnimator.start() -- zone monsters: bones posed from code
WildCreatureAnimator.start() -- free CC0 wild creatures (wolf, toad, blobs): bones posed from code
KeeperAnimator.start() -- calm idle for shopkeepers that wear a rigged 3D model
PetFollow.start() -- pets trot after their owners (cosmetic)
CoinCounter.start()
DamageVignette.start()
BossBar.start()
WorldBossHud.start() -- the hourly world boss: countdown line + wake banner
ComboCounter.start()
RunScreens.start()
ControlsHints.start()
MusicDirector.start()
ForgeCard.start()
QuestTracker.start()
BountyLine.start()
Errands.start() -- town errand line + "!"/"?" over givers + find beacons
Story.start() -- the main story: top line + arrow, light column, "!" on the Elder, chapter cards
GatherFx.start() -- chopping / mining show in the open world
ViewFade.start() -- props the camera can't see turn see-through while they block your view
GatherBag.start() -- wood + stone counter next to the coins
GatherJuice.start() -- gathering sounds, lucky hits, Frenzy, golden nodes, rare finds, tool upgrades
WildEliteFx.start() -- elite / boss power tells fill up, trophy gems spin and sparkle
BossAnimator.start() -- the wild boss's own walk and roar clips on its real model
WildSounds.start() -- boss / elite / trophy sounds (our own files, silent until uploaded)
SettingsPanel.start()
TitleScreen.start()
TownMap.start()
WorldLife.start() -- open world ambient life: birds, butterflies, fireflies, aurora, lava bursts
WorldDiscoveryUi.start() -- discovery banner, waystone + lore cards, local chest states
Tutorial.start()
PortalCountdown.start()
PartyHud.start()
FriendInvite.start() -- Roblox friend-invite button + friend bonus badge
HudVisibility.start()
ShopCard.start()
CreatureTelegraphs.start()
WildFeel.start() -- extra hit feel on wild-camp creatures only
KillJuice.start() -- open-world kills: burst per zone, finishing punch, flying coins, streaks
BossFightFx.start() -- Magna 8: boss / leader intros, rage, "MOVE!", big-hit shake, slow-motion deaths
StatsPanel.start() -- hero stat points screen (opened from the XP bar / Menu)
XpBar.start() -- hero level, XP bar, level-up popup + burst
GearPrompt.start() -- Armory prompts show your own costs / equipped state
DailyCard.start() -- daily login streak reward card (after the tutorial is done)
LegendsBook.start() -- the Legends Book: creatures, places, gear, trophies and their titles
GearBag.start() -- the gear bag: everything you found, tap to wear (thread "Gauche 5")
WorldMap.start() -- the full world map: Menu > Map, the Map button / M, or tap the compass
CapeSway.start() -- legend-set capes lean back as heroes run (thread "Luck 5")
task.spawn(PerfProbe.start) -- real-device frame rate + memory, one sample a minute (thread "Lucky 3")
