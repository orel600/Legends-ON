--!strict
-- Server entry point: creates remotes, starts player lifecycle, registers handlers.
-- Order matters: remotes and callbacks first, then start the services, then publish remotes.

local Services = script.Services

local Remotes = require(Services.Remotes)
local RateLimiter = require(Services.RateLimiter)
local PlayerService = require(Services.PlayerService)
local PlayerData = require(Services.PlayerData)
local HealthService = require(Services.HealthService)
local CharacterService = require(Services.CharacterService)
local ActionState = require(Services.ActionState)
local AttackService = require(Services.AttackService)
local GuardService = require(Services.GuardService)
local GrabService = require(Services.GrabService)
local DownedService = require(Services.DownedService)
local MovementService = require(Services.MovementService)
local CoopService = require(Services.CoopService)
local KitService = require(Services.KitService)
local HeroStatsService = require(Services.HeroStatsService)
local FeatService = require(Services.FeatService)
local StudioTestHooks = require(Services.StudioTestHooks)
local StormrendBuilder = require(Services.StormrendBuilder)
local StormstringBuilder = require(Services.StormstringBuilder)
local StormMacesBuilder = require(Services.StormMacesBuilder)
local CrystalStaffBuilder = require(Services.CrystalStaffBuilder)
local TwinHooksBuilder = require(Services.TwinHooksBuilder)
local ModelSwap = require(Services.ModelSwap)
local ProjectileService = require(Services.ProjectileService)
local MageService = require(Services.MageService)
local ArenaService = require(Services.ArenaService)
local Validator = require(Services.Validator)
local CreatureService = require(Services.CreatureService)
local Stage3Abilities = require(Services.Stage3Abilities)
local HazardService = require(Services.HazardService)
local WaveDirector = require(Services.WaveDirector)
local KitSelectService = require(Services.KitSelectService)
local DifficultyService = require(Services.DifficultyService)
local BalanceService = require(Services.BalanceService)
local PartyService = require(Services.PartyService)
local RewardService = require(Services.RewardService)
local HubService = require(Services.HubService)
local TownService = require(Services.TownService)
local WildService = require(Services.WildService)
local CampLairs = require(Services.CampLairs)
local WorldZonesService = require(Services.WorldZonesService)
local ZoneMonsterService = require(Services.ZoneMonsterService)
local WildBountyService = require(Services.WildBountyService)
local WildGearService = require(Services.WildGearService)
local WildEliteService = require(Services.WildEliteService)
local WildPackService = require(Services.WildPackService)
local BossFightService = require(Services.BossFightService)
local HitReactService = require(Services.HitReactService)
local ShopService = require(Services.ShopService)
local ErrandService = require(Services.ErrandService)
local GearService = require(Services.GearService)
local GearLootService = require(Services.GearLootService)
local WorldBossService = require(Services.WorldBossService)
local WeaponSkillService = require(Services.WeaponSkillService)
local ClassSkillService = require(Services.ClassSkillService)
local BookService = require(Services.BookService)
local PetService = require(Services.PetService)
local GatherService = require(Services.GatherService)
local PerkService = require(Services.PerkService)
local QuestService = require(Services.QuestService)
local LevelService = require(Services.LevelService)
local FriendBonusService = require(Services.FriendBonusService)
local PrefsService = require(Services.PrefsService)
local NpcService = require(Services.NpcService)
local WorldDiscoveryService = require(Services.WorldDiscoveryService)
local WorldFogService = require(Services.WorldFogService)
local WorldRoadsService = require(Services.WorldRoadsService)
local StoryService = require(Services.StoryService)
local WorldScenery = require(Services.WorldScenery)
local WorldPerf = require(Services.WorldPerf)
local PerfProbeService = require(Services.PerfProbeService)
local KeeperLookService = require(Services.KeeperLookService)
local CombatDebug = require(Services.CombatDebug)
local GameAnalytics = require(Services.GameAnalytics)
local DailyService = require(Services.DailyService)
local TutorialRewardService = require(Services.TutorialRewardService)
local RestRegen = require(Services.RestRegen)
local CameraZoneService = require(Services.CameraZoneService)

Remotes.init()

PlayerService.onJoin(function(player: Player)
	print(`{player.Name} joined ({#PlayerService.getPlayers()} in server)`)
end)

PlayerService.onLeave(function(player: Player)
	RateLimiter.clear(player)
	-- The leaving player is still counted while leave hooks run.
	print(`{player.Name} left ({#PlayerService.getPlayers() - 1} in server)`)
end)

-- Smoke-test remote: takes no arguments, answers with the server clock.
Remotes.onInvoke("Ping", function(...: any): boolean
	return select("#", ...) == 0
end, function(_player: Player): number
	return workspace:GetServerTimeNow()
end)

PlayerData.onLoaded(function(player: Player)
	local mode = if PlayerData.isMemoryMode() then "memory mode, not saved" else "DataStore"
	print(`{player.Name} data loaded ({mode})`)
end)

-- Combat: every damage (any source) is announced to clients for hit feedback.
HealthService.onDamaged(function(target: HealthService.Combatant, amount: number, info: HealthService.DamageInfo)
	-- attacker / actionId: client-side hit feedback per weapon (e.g. Stormrend's VFX Studio impact).
	Remotes.fireAll("CombatEvent", "Hit", {
		target = target.model,
		amount = amount,
		health = target.health,
		attacker = info.attacker,
		actionId = info.actionId,
		lingering = info.lingering, -- burns / wall ticks: clients skip the hit impact VFX
	})
end)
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

-- ActionState first: its death/Downed/spawn hooks run before the others' cleanup hooks.
safeStart("ActionState", ActionState.start)
safeStart("AttackService", AttackService.start)
safeStart("GuardService", GuardService.start)
safeStart("ProjectileService", ProjectileService.start)
safeStart("MageService", MageService.start)
safeStart("CoopService", CoopService.start)
safeStart("StormrendBuilder", StormrendBuilder.start) -- before any character gets its weapons
safeStart("StormstringBuilder", StormstringBuilder.start) -- bow + quiver + arrow; before KitService and ModelSwap.start
safeStart("StormMacesBuilder", StormMacesBuilder.start) -- the tank's maces; before KitService
safeStart("CrystalStaffBuilder", CrystalStaffBuilder.start) -- the mage's staff; before KitService
safeStart("TwinHooksBuilder", TwinHooksBuilder.start) -- the assassin's blades; before KitService
safeStart("KitService", KitService.start)
safeStart("FeatService", FeatService.start) -- achievements + secrets (+ Roblox badges); hooks only, registers onLoaded
safeStart("StudioTestHooks", StudioTestHooks.start) -- Studio only: workspace Test_* attributes drive errands / tutorial / boss / class picker
safeStart("ModelSwap", ModelSwap.start)
safeStart("GrabService", GrabService.start)
safeStart("DownedService", DownedService.start)
safeStart("MovementService", MovementService.start)
safeStart("CharacterService", CharacterService.start)
safeStart("NpcService", NpcService.start)
safeStart("ArenaService", ArenaService.start)
safeStart("CreatureService", CreatureService.start)
safeStart("WaveDirector", WaveDirector.start)
safeStart("Stage3Abilities", Stage3Abilities.start) -- stage 3 creature abilities (after CreatureService)
safeStart("HazardService", HazardService.start) -- stage 3 room hazards (reads the director's Stage_* attributes)
safeStart("KitSelectService", KitSelectService.start)
safeStart("CombatDebug", CombatDebug.start)
safeStart("DifficultyService", DifficultyService.start)
safeStart("BalanceService", BalanceService.start) -- BalanceConfig: per stage / party size damage to players
safeStart("PartyService", PartyService.start) -- parties: invite / accept / leave (PartyConfig)
safeStart("RewardService", RewardService.start) -- registers PlayerData.onLoaded, so before PlayerData.start()
safeStart("HubService", HubService.start) -- start area: portal + forge; also registers onLoaded
safeStart("PerkService", PerkService.start) -- trainer in the start area (after HubService); registers onLoaded
safeStart("QuestService", QuestService.start) -- daily quests; registers onLoaded
safeStart("PrefsService", PrefsService.start) -- saved settings + tutorial step; registers onLoaded and two remotes
safeStart("FriendBonusService", FriendBonusService.start) -- +10% coins/XP with a friend in the server (open world only)
safeStart("LevelService", LevelService.start) -- hero levels + XP (after RewardService); registers onLoaded
safeStart("HeroStatsService", HeroStatsService.start) -- stat points per level (after LevelService); registers onLoaded + StatRequest
safeStart("TownService", TownService.start) -- the starting town around the start area; day/night, drawbridge, Zone attribute
safeStart("ZoneMonsterService", ZoneMonsterService.start) -- rigged monster looks for zone-camp creatures (before WildService spawns any)
safeStart("KeeperLookService", KeeperLookService.start) -- rigged 3D looks for some shopkeepers (after TownService; no template = greybox)
safeStart("WildService", WildService.start) -- creature camps in the forest outside the walls (after ArenaService + CreatureService)
safeStart("WorldZonesService", WorldZonesService.start) -- Frostfang Peaks + Ember Wastes past the meadow (ground, props, lava, Zone attribute)
safeStart("CampLairs", CampLairs.start) -- camp lairs: tents, story props, leader's dais (look only; after WildService + WorldZones props)
safeStart("WildGearService", WildGearService.start) -- bounty gear worn on the character; registers onLoaded
safeStart("WildBountyService", WildBountyService.start) -- the hunter's camp bounties; registers onLoaded, so before PlayerData.start()
safeStart("WildPackService", WildPackService.start) -- monster packs + rarity tiers (after WildService + LevelService; before WildElite: its camp-woke listener runs first)
safeStart("WildEliteService", WildEliteService.start) -- elites, the world mini-boss, trophy drops (after WildService); registers onLoaded
safeStart("HitReactService", HitReactService.start) -- Magna 7: wild creatures get pushed back a little by your hits
safeStart("GatherService", GatherService.start) -- trees and rocks to gather outside the walls + the trader (after TownService); registers onLoaded
safeStart("ShopService", ShopService.start) -- shop displays in town (after TownService); registers onLoaded
safeStart("WorldDiscoveryService", WorldDiscoveryService.start) -- landmarks, waystones, secrets, caches, lore (after WorldZones + Gather); registers onLoaded
safeStart("WorldFogService", WorldFogService.start) -- fog of war on the world map, saved per player (after WorldDiscovery: reads its Places on load); registers onLoaded
safeStart("WorldRoadsService", WorldRoadsService.start) -- roads between the zones, border dressing, roadside landmarks (after Town/Zones/Gather/Discovery: clears trees in its way)
safeStart("PetService", PetService.start) -- the Pet Nest: eggs, pets that follow you + their bonus (after Town/Gather); registers onLoaded
task.spawn(WorldScenery.start) -- (own thread: an error in this cosmetic builder never stops the rest) ground past the edges, horizon hills/peaks, meadow dressing (after every world builder: keeps clear of them)
safeStart("WorldPerf", WorldPerf.start) -- phone performance sweep of the open-world folders (after the world builders)
safeStart("ErrandService", ErrandService.start) -- town errands from the shopkeepers (after Town/Wild/Gather/Shop); registers onLoaded
safeStart("StoryService", StoryService.start) -- the main story (after Town/Wild/WildElite/Gather/Shop/WorldDiscovery); registers onLoaded
safeStart("GearService", GearService.start) -- the Armory: craft + equip special weapons, armor, shields, skins; registers onLoaded
safeStart("GearLootService", GearLootService.start) -- gear drops from open-world monsters + the bag's equip remote (thread "Gauche 5")
safeStart("WorldBossService", WorldBossService.start) -- the hourly world boss (after the world builders, WildElite and GearLoot)
safeStart("BossFightService", BossFightService.start) -- Magna 8: boss / pack-leader intros, rage, telegraphed slams, slow-motion deaths
safeStart("WeaponSkillService", WeaponSkillService.start) -- Gauche 3: weapon skills' rules (Ember Slash stacks / ignite)
safeStart("ClassSkillService", ClassSkillService.start) -- Gauche 4: level-unlocked class skills + the 2 skill buttons; registers onLoaded
safeStart("GameAnalytics", GameAnalytics.start) -- Roblox Analytics funnel + first-time events (after Prefs/Errand/Level); registers onLoaded
safeStart("DailyService", DailyService.start) -- daily login streak reward (after GameAnalytics); registers onLoaded + a remote
safeStart("TutorialRewardService", TutorialRewardService.start) -- coins + XP at each first-time tutorial step, server-checked proof
safeStart("RestRegen", RestRegen.start) -- open world: HP refills slowly out of combat (Asta 6)
safeStart("CameraZoneService", CameraZoneService.start) -- open world: trees fade for the camera (Invisicam), town keeps Zoom
safeStart("BookService", BookService.start) -- the Legends Book: creatures, places, gear, trophies -> titles (after Shop/WildElite); registers onLoaded + BookTitle
safeStart("PerfProbeService", PerfProbeService.start) -- real-device frame rate + memory samples from clients, kept for the smoke log (Lucky 3)

-- Once, after everything started: one warning per config / model problem, then a summary line.
task.spawn(Validator.run, ArenaService.ROOM_COUNT)

-- PlayerData and CharacterService hook into PlayerService, so they start first.
PlayerData.start()
PlayerService.start()

-- One clear line when anything failed to start (the game runs on without it: look here first).
if #failedStarts > 0 then
	warn(`[init] {#failedStarts} system(s) failed to start: {table.concat(failedStarts, ", ")}`)
end

-- Last: only now can clients see the remotes, so no call arrives before the server is ready.
Remotes.publish()
