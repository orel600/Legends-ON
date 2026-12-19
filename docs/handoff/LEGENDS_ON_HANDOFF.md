# Legends ON: handoff for an AI assistant (2026-12-19)

Written so that a different AI assistant can continue this Roblox project from exactly where it stands. It replaces the older handoff `/mnt/project-files/handoff/LegendsON_handoff_2026-12-10.md` (kept for history).

**Snapshot:** repo `github.com/orel600/Legends-ON`, branch `main` at `7c729e86` (2026-12-13, the last commit on main). Last CI on that commit: `tests` and `save test place` both succeeded (2026-12-13 10:21 UTC).

**How this was written.** Every claim comes from one of these, and is cited where it matters:
- the code on `main` (file paths given as `src/...`);
- repo docs: `CLAUDE.md`, `docs/repo-map.md`, `docs/project-state.md`, `docs/GAME_RELEASE_CHECKLIST.md`, `docs/concept/*`, `docs/memos/first-outside-players.md`, `docs/production/nova/*`;
- git history and the GitHub PR list;
- the project's memory notes, and the shared folder `/mnt/project-files/` (not in git).

**What was NOT done:** nobody ran the game for this document. Roblox Studio was not opened. The toolchain (Rojo, StyLua, Selene, Lune) is not installed in the container that wrote this, so no local build or test run was made; the "green" status above is GitHub Actions' result. Where the sources do not settle a question, the text says **Unknown**. Nothing was invented to fill a gap.

**Words used below:**
- **Orel**: owner of the project. Not a programmer; he decides, Claude writes. Speaks Hebrew.
- **Nir**: co-owner. Works from his own PC with his own Claude project (his QA agent is called "Asta"). He built most of the open world.
- **NOVA**: Orel's Slack bot ("Instinct"), acting as project manager. Writes plans in Slack `#orel-nova`.
- **MAX, BOB, DANA, QUINN, ARI**: the Claude roles on Orel's side (coordinator, builder, designer, QA, artist). See section 5.4.
- **Main**: the one shared git branch for both Orel's team and Nir.

---

## 1. Game concept

### 1.1 In one sentence
You leave a walled town for an open world (gather wood and stone, clear monster camps, collect loot, level up, follow a story), and when you want a structured fight you enter a 30-wave arena from the town. Both halves share one hero level, one wallet and one combat system. (Source: `docs/concept/game-now-v1.md`, 2026-12-02, written by DANA from the code.)

### 1.2 Genre
Multiplayer action RPG on Roblox: open world plus wave arena, five hero classes, co-op parties of up to 4 (`src/shared/Config/PartyConfig.luau`). Orel's first idea (`roadmap.md`, 12.11.2026): "an open world that mixes in battles between users". **PvP between players: Unknown.** No PvP system exists in the code that I found; every damage path in `docs/concept` and the services is players vs creatures.

### 1.3 Target audience
**Unknown as a decision.** What the sources do say:
- Orel: "I am the player." No outside player has played the game. Orel decided there are no outside players until the Retention milestone (`docs/memos/first-outside-players.md`).
- The competition is unmapped; Orel said he has no answer yet (same memo).
- Phone first: every check plan treats the iPhone as the main device (`tests/manual/iphone-checklist.md`, phone UI rules in `src/shared/Config/UiConfig.luau` and `ControlsConfig.luau`).
- "A Roblox audience includes young players, so keep it 'spooky', not horror" (`docs/concept/gate-cinematic-sound-plan.md:208`). This is a design note, not an audience decision.
- All player-facing text is English (`CLAUDE.md`).

### 1.4 Core mechanics (as the code runs them)
- **No jump.** `default.project.json` sets `CharacterJumpPower = 0`. Every place is meant to be reachable on foot (Nir, 30.11, per `game-now-v1.md`).
- **Player flow:** title screen -> class select (5 classes) -> town -> 3-step tutorial (leave the gate, kill one creature outside, chop or mine) -> the card points to the Forge and the arena gate. Files: `src/client/TitleScreen.luau`, `CharacterSelect.luau`, `Tutorial.luau`.
- **Five classes**, each built from a kit module (`src/shared/Kits/<Class>.luau`) whose numbers live in `src/shared/Config/<Class>KitConfig.luau`:

  | Class | `MaxHealth` | Current `Choices` in its KitConfig |
  |---|---|---|
  | Tank | 200 | `ChainLength = "Long"`, `Combo = "ThreeAlternating"`, `EarthBreaker = "InPlace"`, `HookMode = "PullEnemy"`, `Guard = "X"` |
  | Warrior ("Sword Fighter") | 120 | `Combo = "Three"`, `Charge = "Spin"`, `Special = "Lunge"`, `Guard = "Partial"`, `CoopRule = "StateBased"` |
  | Archer | 90 | `Combo = "Three"`, `Special = "Rain"`, `Escape = "Back"`, `Ammo = "Unlimited"` |
  | Mage | 80 | `Combo = "StaffShock"`, `Element = "FireAndCold"`, `Blink = "Simple"`, `ArmorAnswer = "WallStaggerAndShatter"` |
  | Assassin | 70 (`Fragility = "Sharp"`) | `Combo = "FourStabs"`, `Smoke = "Vanish"`, `Escape = "Latch"`, `Fragility = "Sharp"` |

- **Inputs** (`src/shared/Config/CombatConfig.luau` `Client.KitKeys`, `ControlsConfig.luau`): keyboard `F` Basic, `C` Charge (hold), `G` Special, `Q` Escape, `X` Guard (hold, parry window timed by the server), `V` Revive (hold near a downed ally). Gamepad: R2 Basic, L2 Guard, X Charge, Y Special, B Escape, R1 Revive, L1 Skill1, DPadUp Skill2. Phone: `TouchControls.luau`.
- **Class skills:** a new skill at levels 5, 15 and 30 (`ClassSkillConfig.UnlockLevels = { 5, 15, 30 }`); two skill buttons, chosen on the Skills screen (`SkillLoadout` remote, saved per class).
- **Levels:** one hero level for the player, 1-50 (`LevelConfig.MaxLevel = 50`), shared by all classes; stat points per level (`StatsConfig`, `HeroStatsService`).
- **Arena:** 30 waves in 3 stages (stage 1 = waves 1-10, rooms 1-4, boss W10; stage 2 = 11-20; stage 3 = 21-30). Stage 1 `MinPlayers = 1`, stages 2 and 3 `MinPlayers = 2` (`WaveConfig.luau:1579-1595`; Studio ignores it for solo tests). Stages 2-3 were opened on main by PR #288 (merged 2026-12-13). A wave that runs past `WaveTimeoutSeconds = 300` loses the run and pays nothing (`WaveDirector.luau:855-861`). Players outside the active room or in its doorway are brought in, and the shutters close (`WaveDirector.luau:441-449`).
- **Open world** (Nir's half; his code comments call most numbers "PROPOSALS: tune after a phone playtest"):
  - Town with day/night clock; the drawbridge rises at night (`TownConfig`, `TownService`, `src/shared/TownClock.luau`).
  - Zones: meadow/forest around town, **Frostfang Peaks** (snow) and **Ember Wastes** (lava) (`WorldZonesConfig`).
  - Gathering: walk up to a tree or rock and the hero gathers by itself; Wood and Stone (`GatherConfig`, `GatherFunConfig`).
  - 9 monster camps, each a pack with a leader one rarity tier up; creatures do not chase outside the camp (`WildConfig`, `WildPackConfig`, `RarityConfig`, `CampLairConfig`).
  - Elites, a world mini-boss, an hourly World Boss for the whole server (`WildEliteConfig`, `WorldBossConfig`).
  - 170 loot gear items (34 bases x 5 tiers) (`GearLootConfig`, `GearLootLooks`).
  - Armory crafting (`GearConfig`), main story "The Last Warden" in 6 chapters (`StoryConfig`), town errands and hunter bounties (`ErrandConfig`, `WildConfig`), discovery (landmarks, waystones, secret caches, lore stones; `WorldDiscoveryConfig`), fog of war on the world map (`WorldFogConfig`), pets (`PetConfig`), daily quests and a 7-day login streak (`QuestConfig`, `DailyConfig`), Feats shown as Roblox badges (`FeatConfig`), the Legends Book collection (`BookConfig`).
- **Co-op:** parties of up to 4, mode `"Open"` or `"PartyOnly"` (`PartyConfig`); downed and revive (`DownedService`, `CoopService`); +10% coins/XP with a friend in the server, open world only (`FriendConfig`).
- **What joins the two halves:** forge upgrades cost coins plus Wood and Stone; XP and level are shared; the same creatures (W1-W10) and combat system run in both (`game-now-v1.md`, "what connects the two halves").

---

## 2. Current state (2026-12-19)

### 2.1 Where work stands right now
- **Creative production is stopped by Orel and waiting for his next direction.** The last task, the Fire Mage move "Crown of Ash" (candidates C1-C4), was stopped by Orel on 2026-12-19 12:22 UTC ("leave it, it looks bad"); MAX was told to hold, no C5, files kept. Before that, on 2026-12-13 20:05, Orel stopped all Fire Mage production, audio and spending until he asks again. (Project memory.)
- Main has had no code change since 2026-12-13. The last merges were docs (NOVA policies, PRs #294, #295, #297, #298) and three of Nir's PRs (#287, #288, #289).
- **Next step:** Unknown. Orel has not given a new direction. See section 7.

### 2.2 Working (on main, with evidence)
| Area | Evidence |
|---|---|
| Boot, remotes, rate limits, validation, service-failure isolation | `src/server/init.server.luau`, `Remotes.luau`, `ServiceState.luau`; CI cloud smoke test `tests/cloud/smoke.luau` |
| Saving: DataStore `PlayerData_v1`, schema v3, session lock, autosave 60 s, retries, BindToClose | `PlayerData.luau`, `PlayerDataSchema.luau`, `PlayerDataConfig.luau`; QUINN PASS on normal leave, sudden disconnect, two players, simulated second server (`GAME_RELEASE_CHECKLIST.md`, 12-02) |
| Full player path (join, class select, world, gather, fight, quest, rejoin, stage-1 arena and boss) | QUINN PASS table in `GAME_RELEASE_CHECKLIST.md` (12-02) |
| Multiplayer basics (event sync, server damage, no dupes, one reward) | QUINN 2-client PASS, same file |
| Stage 1 solo balance (W9 150, boss 350) | PRs #195, #199; QUINN: Warrior Lv1 won 2 of 3 full runs; Tank passes all 3 boss phases (`docs/project-state.md`, 4.12) |
| Tank overhaul (Voidwarden v2 armour, rods v3, TN1-TN8 rebuilt as `TankRune`, layered SFX) | Merged `611a874d` (2026-12-09), approved by Orel 12-09 |
| Warrior V6 (hero, anime SFX, body motion; keeps Nir's run) | Merged `41a6cf09` and `9ab3540f` (2026-12-11). **Orel's final verdict on V6 in game: Unknown.** See 2.3 for how V6 is switched on |
| Archer starfall effects AR1-AR8 B | PR #242 (`dc51bc2`); `ArcherFXConfig.Enabled = true` (QUINN 1:1 gate passed, 12-05) |
| Stage 2-3 monster models W11-W28 + W5Half | PR #286 (2026-12-08); ids in `art/creatures/stage23/README.md` |
| W10 Brute visual benchmark | PR #277; Orel's approved asset benchmark: do not modify |
| Unit tests (Lune, headless) | `tests/run.luau`, 16 spec files plus `fakes.luau` in `tests/specs/`; CI `tests` green on `7c729e86` |
| Doorway/timeout exploit (stage 1 passable without fighting) | Fixed in code: doorway pull-in + shutters, timeout = run lost, pays nothing (`WaveDirector.luau:15-20, 441-449, 855-861`). **A QUINN re-run after the fix: Unknown** (not found in the docs read) |

### 2.3 Half done
- **Warrior V6 look depends on a switch.** On main, `ArmorSetConfig.Worn.Warrior = "Stormguard"`. The V6 set `"Stormforged6"` is in `ArmorSetConfig.BenchmarkWorn` and is used only while the workspace attribute `BenchmarkLook` is `true` (`BenchmarkLookConfig.luau:80`). No script in `src/` sets that attribute. **Whether the saved place has `BenchmarkLook = true`: Unknown** (the place file is not in the repo).
- **Mage, Assassin new FX are off:** `MageFXConfig.Enabled = false`, `AssassinFXConfig.Enabled = false` ("off until the 1:1 gate passes, MAX 12-05").
- **Mage look:** body is the Studio-only template `ServerStorage.Models.Characters.MageRig` (not in the repo); staff built from parts (`CrystalStaffBuilder`); no armour set worn (`ArmorSetConfig.Worn` has no Mage entry). (Memory note `mage-live-look`, checked on main 12-11.)
- **Hero overhaul branches, not merged** (stopped by Orel 2026-12-09 22:17, "nothing is good"): `art/mage-overhaul` (ae54271a), `art/assassin-overhaul`, `art/archer-overhaul`, `art/tank-film-layers`.
- **Fire Mage experiments, all rejected and frozen, kept on branches:** `art/fire-mage-combat` (Tsunami V6), `art/fire-tsunami-v7-sim`, `art/fire-tsunami-v8-hybrid`, `art/fire-meteor-v4`, `art/fire-meteor-v3-archive`, `art/vfx-native-baseline`, `art/dark-fire-study`, `art/eclipse-adapt`, `art/eclipse-descent`. Crown of Ash builds are local to Orel's PC; files in `/mnt/project-files/crown-of-ash/`.
- **Open draft PRs:** #296 wave-clear VFX (gold floor ring); #291 Mage Meteor rebuild + 5 Meteor skins (Nir's; skin chosen by Player attribute `MeteorSkin`, nothing sets it in live play); #205 CI minutes cut; #177 remove all pre-toolkit combat VFX (planned to merge only after every class has its replacement); #132 combat polish; #57 forest monster textures; #21 and #8 promo filming.
- **VFX library:** runtime exists (`src/client/VFX/Library/*`, `src/shared/VFXLibrary/*`) with one effect, `EnergyImpact` (Orel approved the benchmark 12-05). The planned 30-effect library: 1 of 30 built.
- **Feats/badges:** all 12 `BadgeId` values in `FeatConfig.luau` are `0`; Orel has to create the badges on the game page.
- **Gear "Meteor skin" purchase, pet economy, shop pricing:** code exists, numbers marked as proposals by Nir. Tuning: not done (no playtest data).
- **Phone:** the real-iPhone checklist (`tests/manual/iphone-checklist.md`) has never been fully run. All real-device rows in `GAME_RELEASE_CHECKLIST.md` are NOT TESTED. Orel (12-05): all tests run on his PC in Studio; phone performance = Studio's forced phone tier.

### 2.4 Not started (or no evidence it started)
- Robux monetisation (game passes, developer products): no `MarketplaceService` use in `src/`. Decision: it waits until players come back on their own (`first-outside-players.md`).
- PvP: none in code.
- Outside playtest (5 strangers): planned for 2027-02-01, not done.
- Analytics D1 measurement: `GameAnalytics.luau` sends funnel events; **whether D1 is being measured anywhere: Unknown.**
- AAA overhaul for Mage, Assassin, Archer under the current rules: not started (Orel said Warrior first, then wait for his approval).
- Armour sets for Archer, Mage, Assassin to the Stormguard standard: not in `ArmorSetConfig.Worn`.

---

## 3. Architecture

### 3.1 Toolchain
Pinned in `rokit.toml`: Rojo 7.7.1, StyLua 2.6.0, Selene 0.32.0, Lune 0.11.1.
- Build: `rojo build -o roblox-game.rbxl`. Live sync: `rojo serve` (port 34875 on Orel's PC, per project memory).
- Format and lint before every commit: `stylua src`, `stylua --check src`, `selene src`.
- Tests: `lune run tests/run` (headless specs in `tests/specs/`).
- Cloud sessions auto-install the tools at start (PR #293).

### 3.2 Rojo tree (`default.project.json`)
| Studio location | Source in repo |
|---|---|
| `ReplicatedStorage.Shared` | `src/shared` |
| `ReplicatedStorage.Assets.Tank`, `.Archer` | `assets/models/Tank`, `assets/models/Archer` |
| `ReplicatedStorage.WarriorClips`, `TankClips`, `ArcherClips`, `MageClips`, `AssassinClips` | `art/char/<class>/anims/kfs` (keyframe sequences; `.md`/`.json` there are ignored) |
| `ServerScriptService.Server` | `src/server` (entry `init.server.luau`, services in `Services/`) |
| `ServerStorage.ArmorSetTemplates.Stormguard` | `assets/models/ArmorSets/Stormguard.rbxmx` |
| `ServerStorage.Models.Surfaces`, `.Characters` | `assets/models/Surfaces`, `assets/models/Characters` (`$ignoreUnknownInstances`: models already in the place stay) |
| `StarterPlayer.StarterPlayerScripts.Client` | `src/client` (entry `init.client.luau`) |
| `StarterPlayer.StarterCharacterScripts.Health` | `src/character/Health.server.luau` (empty on purpose: replaces Roblox's health regen) |
| `Workspace.Baseplate` | defined inline (512 x 20 x 512 at y = -10) |
| `Lighting` | inline: `Technology = "Future"`, `GlobalShadows = true`, `Brightness = 2` |
| `StarterPlayer` properties | `CharacterUseJumpPower = true`, `CharacterJumpPower = 0` |

**Studio-only content (not in the repo):** many templates live only in the place file: for example `ServerStorage.Models.Characters.<Kit>Rig` (Mage, etc.), `ServerStorage.Models.Props.DeadTree`, armour set templates other than Stormguard. Packaged model files are in `models/*.rbxm` (`Orel_*.rbxm`, `Creatures.rbxm`, `Gear.rbxm`, `Keepers.rbxm`, `Pets.rbxm`, `Props.rbxm`). CI keeps Studio-only content by downloading the current place and replacing only the Rojo code folders (`tools/ci/merge-place.luau`, per `save-test-place.yml`). **A complete list of which instances exist only in the place: Unknown.** `ModelInventory.luau` checks 49 of our models at boot and prints what is missing; Nir's gear, gather props, pets, zone monsters and Keeper looks are not checked (`docs/repo-map.md`).

### 3.3 Script types and boot order
- **Only three Scripts run by themselves:** `src/server/init.server.luau` (Script), `src/client/init.client.luau` (LocalScript), `src/character/Health.server.luau` (empty Script). **Every other file is a ModuleScript**, required by an entry point.
- **Server boot** (`init.server.luau`):
  1. `Remotes.init()` creates the `CoreRemotes` folder (not yet visible to clients).
  2. Each service's `start()` runs through `startService(name, fn)`, which wraps it in `pcall`. A failed service is recorded by `ServiceState`; its remote handlers then refuse calls instead of running half-built.
  3. Order matters. `ActionState` first; the five weapon builders (`StormrendBuilder`, `StormstringBuilder`, `StormMacesBuilder`, `CrystalStaffBuilder`, `TwinHooksBuilder`) before `KitService`; `WorldScenery` runs in its own thread.
  4. `Validator.run` and `ModelInventory.report` run once in a separate thread.
  5. `PlayerData.start()` then `PlayerService.start()`. They must come after every service, because 25 services register `PlayerData.onLoaded` inside their `start()`.
  6. `ServiceState.report()`, then `Remotes.publish()`. Clients see remotes only at this point.
- **Hidden couplings** (`docs/repo-map.md`, BOB audit 2.12):
  - `HealthService` runs damage modifiers in registration order (the order of `start()` calls). The last player-damage modifier wins. Today that is `TutorialRewardService` ("newcomer" floor). A player-damage modifier started after it silently breaks that floor.
  - Arena vs wild room boundary: `WildConfig.FirstRoomId = 100`. Some files test arena as `room <= FirstRoomId`, others wild as `room >= FirstRoomId`. Never give a region id exactly 100.

### 3.4 Every script and ModuleScript
The descriptions below are the first sentence of each file's own header comment, copied by a script from `main` at `7c729e86`. They describe intent as written by the author; they were not checked line by line against behaviour. Vendor code (`src/shared/Vendor/CameraShaker`, by Stephen Leitnick, with its `LICENSE.txt`) is listed for completeness. One non-Luau source file also matters: `src/shared/VFX/CombatKit.model.json` (the VFX Studio emitter kit read by `CombatVFX` and `StormrendFX`).

### Scripts that actually run (entry points) (3 files)

| File | Lines | What it does (from its own header comment) |
|---|---|---|
| `src/character/Health.server.luau` | 4 | Intentionally empty. A script named "Health" in StarterCharacterScripts replaces Roblox's built-in health regeneration, so HealthService on the server is the only thing that changes health. |
| `src/client/init.client.luau` | 247 | Client entry point. The client only sends intents and shows results; the server decides. |
| `src/server/init.server.luau` | 268 | Server entry point: creates remotes, starts player lifecycle, registers handlers. |

### Server ModuleScripts: `src/server/Services/` (ServerScriptService.Server.Services) (116 files)

| File | Lines | What it does (from its own header comment) |
|---|---|---|
| `src/server/Services/ActionState.luau` | 265 | Per-combatant action state, shared by every combat primitive (attacks, charge, guard, grab, revive, movement). |
| `src/server/Services/ArenaService.luau` | 846 | Builds the arena greybox from ArenaConfig once at server start: every room (stage 1 = 1-4, stage 2 = 5-8, stage 3 = 9-12) in one line along -Z, each with floor, walls, platforms/steps/gaps and dead trees, joined by short corridors with a gate. |
| `src/server/Services/ArmorMount.luau` | 348 | Puts a kit's armour set (ArmorSetConfig) on a character's RIGGED visual at spawn. |
| `src/server/Services/AttackService.luau` | 1003 | Action pipeline. The client only sends intents: AttackRequest (actionId, aim [, lockOnTarget]) ChargeRequest ("Start", actionId, aim) / ("Aim", aim) while charging / ("Release", aim) Aim must be a finite unit vector and is cast from the SERVER character. The s… |
| `src/server/Services/BalanceService.luau` | 106 | Applies BalanceConfig: the director asks it for health / count multipliers when a wave starts and tells it the wave's stage and player count; a damage modifier scales creature and hazard damage to players for that wave. |
| `src/server/Services/BenchmarkWeapon.luau` | 99 | Under the benchmark look (BenchmarkLookConfig), a kit's weapon is recoloured by WeaponRetint (DANA A3: the Warrior's Stormrend loses its purple). |
| `src/server/Services/BoneMount.luau` | 106 | Mounting things on a RIGGED visual's Bones (weapons: KitVisuals; armour: ArmorMount). |
| `src/server/Services/BookService.luau` | 327 | The Legends Book (BookConfig): fills as a player defeats each kind of wild creature, visits places and finds gear / trophies. |
| `src/server/Services/Boosts.luau` | 43 | Reward boosts: other systems (pets today) register a provider that returns an extra share for a player and a kind ("Coins", "Xp", "Gather"). |
| `src/server/Services/BossFightService.luau` | 494 | Epic boss and pack-leader fights (BossFightConfig, "Magna 8"). |
| `src/server/Services/CameraZoneService.luau` | 39 | Camera vs trees / walls by zone (Asta 6, phone test 2.12). |
| `src/server/Services/CampLairs.luau` | 1653 | Camp lairs (Yuno 2, Nir 1.12): dresses every WildService camp model (workspace.WildLands.<CampId>) so it reads as a real monster lair with a story, plus a raised leader's dais. |
| `src/server/Services/CharacterService.luau` | 66 | Turns every player character into a combatant, and keeps Roblox's own death in sync. |
| `src/server/Services/ClassSkillService.luau` | 1120 | Class skills unlocked by hero level (Gauche 4). |
| `src/server/Services/CombatDebug.luau` | 527 | Studio-only test commands, typed in chat: "/dbg <command> [args]". |
| `src/server/Services/CombatLog.luau` | 45 | One server output line per hit or rejection, for QA. |
| `src/server/Services/CoopService.luau` | 131 | Co-op combo, generic: when one player's OpensCoop action lifts or knocks down a target, a DIFFERENT player's charged action on that target within Coop.WindowSeconds deals x Coop.DamageMultiplier. |
| `src/server/Services/CreatureDressing.luau` | 89 | Welds the look-only pieces of CreatureDressingConfig onto a freshly spawned creature (stage 2 slots). |
| `src/server/Services/CreatureService.luau` | 2382 | Creatures: spawning, a generic AI on the combat core, and the role rules. |
| `src/server/Services/CritService.luau` | 39 | Critical hits (Nir 3.12). A player's AIMED hit (info.direct) on an open-world monster has a CritConfig.Chance to deal CritConfig.Multiplier damage. Marks info.crit so the "Hit" event tells clients to show the big gold number. Server decides; the client only sh… |
| `src/server/Services/CrystalStaffBuilder.luau` | 305 | Builds the Crystal Staff (Orel 17.11) at server start into ServerStorage.Models.Weapons.<Staff>, the Stormrend / Stormstring way, so the normal weapon path (ModelSwapConfig.WeaponAttach.Mage) puts it in the mage's right hand. |
| `src/server/Services/DailyService.luau` | 117 | Daily login streak (Asta 4, Nir 30.11). Numbers: DailyConfig. Saved in PlayerData.Daily: { LastDay = UTC day number of the last claim (0 = never), Streak = days in a row so far }. Mirrored to the player as attributes: DailyClaimable (bool) - a reward waits tod… |
| `src/server/Services/DifficultyService.luau` | 63 | Stage difficulty for the whole server ("Normal" / "Nightmare"). |
| `src/server/Services/DownedService.luau` | 269 | Downed and revive (players only; NPCs always die). |
| `src/server/Services/ErrandService.luau` | 539 | Town errands (ErrandConfig): shopkeepers in town hand out small favours that send players into the wild lands. |
| `src/server/Services/FeatService.luau` | 170 | Feats and secrets (FeatConfig): each awarded once per player, saved as data.Feats = { Done = { [featId] = true }, Count = { [counterKey] = n } }, announced in game and, when the feat has a BadgeId, given as a Roblox badge. |
| `src/server/Services/FriendBonusService.luau` | 95 | Friends bonus (Nir 30.11): +10% coins and XP while a Roblox friend is in the same server. |
| `src/server/Services/GameAnalytics.luau` | 218 | Player analytics (Asta 4, Nir 30.11): sends Roblox AnalyticsService events so the Creator Hub dashboard shows where new players stop playing. |
| `src/server/Services/GatherFun.luau` | 239 | The fun layer on top of GatherService (GatherFunConfig, Nir 29.11): lucky hits, Frenzy streaks, golden trees / crystal rocks, rare finds (Amber, Crystal) and tool upgrades at the Timber Trader. |
| `src/server/Services/GatherModels.luau` | 566 | The gatherable trees and rocks, built in code (low-poly: flat SmoothPlastic blocks and wedges). |
| `src/server/Services/GatherService.luau` | 841 | Gathering in the open world (GatherConfig): Nir's training chop-and-mine, ported from roblox-learn. |
| `src/server/Services/GearGrip.luau` | 143 | Finds where a sword's handle is from the mesh itself, so no sword needs a hand-tuned grip number (Nir 4.12: "is there a way we don't have to fit every sword one by one?"). |
| `src/server/Services/GearIcons.luau` | 110 | Item pictures for the gear bag (thread "Gauche 6", 2.12). |
| `src/server/Services/GearLootService.luau` | 541 | Gear loot drops (GearLootConfig, thread "Gauche 5"). |
| `src/server/Services/GearModels.luau` | 374 | Real 3D models for the Armory gear (GearConfig.Looks, thread "Henry 3"). |
| `src/server/Services/GearService.luau` | 1592 | Special gear (GearConfig): the Armory in town, crafting, equipping, the visible pieces, and the powers. |
| `src/server/Services/GearWorn.luau` | 616 | Worn legend-set pieces (thread "Luck 5", 30.11): helmet, chest and cape that visibly change the hero. |
| `src/server/Services/GrabService.luau` | 489 | Grab primitive: the SERVER holds the target in front of the holder (target root anchored and placed every frame), state Grabbed / Grabbing. |
| `src/server/Services/GuardService.luau` | 309 | Guard and timed guard (parry), measured on SERVER time only. |
| `src/server/Services/HazardService.luau` | 224 | Room hazards (HazardConfig): vents, fire lines and the closing ring of stage 3. |
| `src/server/Services/HealthService.luau` | 340 | The only place health changes. Players and NPCs use the same API: anything with health is a "combatant" (a Model). Health replicates to clients through attributes; clients never write it. Hooks: onDamaged, onDied, onDowned, onSpawned (register and revive), onR… |
| `src/server/Services/HeroStatsService.luau` | 254 | Hero stat points (Nir 30.11). Replaces the automatic per-level bonus (old LevelPower): each level gives StatsConfig.PointsPerLevel points the player spends on Vitality (max health), Might (damage to monsters) or Swiftness (move speed). A reset gives every poin… |
| `src/server/Services/HeroSurface.luau` | 152 | Puts the class's SurfaceAppearance (HeroSurfaceConfig) on a rigged hero body: ModelSwap calls apply() on each new visual before it is parented. |
| `src/server/Services/HitPos.luau` | 25 | Where a blow lands, for client effects (WarriorFX, Phase 2 step 1): the point on the target's bounding box facing the attacker, at its centre height. |
| `src/server/Services/HitQuery.luau` | 273 | Server-side hit detection for an action's hit shape, plus range and line-of-sight checks. |
| `src/server/Services/HitReactService.luau` | 195 | Hit reaction (Magna 7, Nir 1.12): every hit a PLAYER lands on a living wild creature pushes it back a little, so blows feel like they connect. |
| `src/server/Services/HubService.luau` | 387 | Start area: builds a portal around the Stage 1 start pad and a forge next to it. |
| `src/server/Services/KeeperLookService.luau` | 140 | Shopkeeper looks (server): a town keeper whose name is in KeeperLookConfig gets a rigged 3D model as its LOOK when the place has the template (ServerStorage.Models.Keepers.<Template>). |
| `src/server/Services/KillCredit.luau` | 110 | Shared kill credit in the open world (Vera 2.12, multiplayer audit: the last hitter used to take every kill reward, so a friend could "steal" a kill). |
| `src/server/Services/KitSelectService.luau` | 177 | Character select, server side. The server owns the class: the client only asks (KitSelect remote function, validated and rate-limited) and gets back ok + a reason. Rules (docs/concept/character-select-v1.md): * refused inside a run, while standing on the start… |
| `src/server/Services/KitService.luau` | 174 | Which class kit each player has, and what that means for their character: max health, walking speed, guard, allowed actions and the weapon look. |
| `src/server/Services/KitVisuals.luau` | 945 | Weapon look for kits, welded to the default character. |
| `src/server/Services/LevelService.luau` | 277 | Hero levels 1-50 and XP (Nir 29.11). Server only: no remote can grant XP. Numbers in LevelConfig. Saved in PlayerData: Level (1-50) and Xp (progress inside the current level). Mirrored to the player as attributes Level, Xp, XpNext (0 at max level) and as a "Le… |
| `src/server/Services/MageService.luau` | 483 | The mage's lingering magic, all server-owned (mage-kit-v1 "Server rules"): * Wall: one per mage (a new one replaces the old). |
| `src/server/Services/MarketDressing.luau` | 600 | Market dressing: the gate market square, the MARKET arch, lantern strings that light up at night, a hanging icon sign beside every stall, and trodden earth under the street stalls (numbers in MarketConfig). |
| `src/server/Services/ModelInventory.luau` | 311 | What ServerStorage.Models must contain, in ONE place, plus one line at server start saying whether it does. |
| `src/server/Services/ModelSwap.luau` | 572 | Visual swap: real models from ServerStorage replace placeholder looks, ONLY visually. |
| `src/server/Services/MovementService.luau` | 442 | Server-applied movement (dash / leap) and a walking sanity check on players. |
| `src/server/Services/NpcService.luau` | 253 | Server-side NPCs. They take damage through HealthService like players do. For now: stand-still training dummies (no AI) that fade on death and come back after a delay. |
| `src/server/Services/PartyService.luau` | 228 | Parties (PartyConfig): invite a player in this server, accept / decline, leave. |
| `src/server/Services/Perf.luau` | 104 | Opt-in server profiler (Studio debug): os.clock timing of the hot paths, printed every CombatConfig.Debug.Perf.ReportSeconds. |
| `src/server/Services/PerfProbeService.luau` | 133 | Real-device performance numbers (Lucky 3), server side. |
| `src/server/Services/PerkService.luau` | 278 | Class perks (PerkConfig): the trainer in the start area sells two perks per class; a perk works only while the player plays that class. |
| `src/server/Services/PetService.luau` | 655 | Pets (PetConfig): the Pet Nest on the fountain square sells eggs (coins, or wood + stone). |
| `src/server/Services/PlayerData.luau` | 445 | Loads, autosaves and saves each player's data, with a session lock so two servers never write the same player at once (dupe / rollback protection, e.g. |
| `src/server/Services/PlayerDataSchema.luau` | 203 | The shape of saved player data and how old saves are upgraded. |
| `src/server/Services/PlayerService.luau` | 107 | Player lifecycle: one state table per player while they are in the server. |
| `src/server/Services/PrefsService.luau` | 99 | Saved player preferences (Gauche): the client's settings (volumes, camera shake, UI size) and how far the first-time tutorial got. |
| `src/server/Services/ProjectileService.luau` | 389 | Server-simulated projectiles (archer-kit-v1 "Projectile spec"). |
| `src/server/Services/PromptGuard.luau` | 81 | "Was this player really standing at that prompt?" - the server's own answer. |
| `src/server/Services/QueryParams.luau` | 77 | Shared, cached query params for the hot paths (AI tick, hit queries, line of sight, ground probes). |
| `src/server/Services/QuestService.luau` | 155 | Daily quests (QuestConfig): picks each player's quests for the UTC day, counts progress from creature kills (HealthService) and RewardService progress events, pays coins when one is done. |
| `src/server/Services/RateLimiter.luau` | 40 | Per-player, per-remote fixed-window rate limit. |
| `src/server/Services/Remotes.luau` | 211 | The one place that creates and owns all RemoteEvents / RemoteFunctions. |
| `src/server/Services/RestRegen.luau` | 61 | Out-of-combat health regen in the open world (Asta 6, first-minute phone test 2.12). |
| `src/server/Services/RewardService.luau` | 247 | Stage rewards: pays coins into saved player data when a wave is cleared and when Stage 1 is won, keeps clears and best times, and tells each player their run summary. |
| `src/server/Services/RingLimit.luau` | 78 | THE CLOSING RING, as a limit on where anything may stand (DANA stage23-balance-notes; QUINN's stage 3 runs 2.12). |
| `src/server/Services/ServiceState.luau` | 94 | Which services started and which did not (server only). |
| `src/server/Services/ShopService.luau` | 352 | Town shops: item displays with "Buy" prompts in front of the shops (ShopConfig), coins via RewardService, owned items saved in PlayerData (Items / Titles / Title, created on load if missing). |
| `src/server/Services/SmokeService.luau` | 73 | The assassin's smoke changes CREATURE target selection on the server (assassin-kit-v1): Vanish: the caster is removed from valid creature targets for the duration ("Untargetable"). |
| `src/server/Services/Stage3Abilities.luau` | 308 | Stage 3 creature abilities (WaveConfig creature fields; numbers live there): OnDeathBlast explodes TellSeconds after dying (marked circle), hurting PLAYERS in Radius HealPulse every IntervalSeconds heals the OTHER living creatures within Radius by Amount Blink… |
| `src/server/Services/StartOverService.luau` | 158 | "Start over" (DANA fresh-eyes-note, 2.12): resets ONE player's saved data to the template, so a weekly fresh-eyes session can start from zero without a debug command. |
| `src/server/Services/StatusService.luau` | 78 | Timed statuses on combatants (Staggered, GuardBroken, ... |
| `src/server/Services/StormMacesBuilder.luau` | 207 | Builds the Storm Maces (Orel 17.11) at server start into ServerStorage.Models.Weapons (MaceR / MaceL), the Stormrend way, so the normal weapon path (ModelSwapConfig.WeaponAttach.Tank) mounts them crossed on the tank's back. |
| `src/server/Services/StormrendBuilder.luau` | 471 | Builds the Stormrend sword (welded Parts, Neon, PointLights, particles, trail; built-in rbxasset textures only) into ServerStorage.Models.Weapons.Stormrend at server start, so the normal weapon path (ModelSwapConfig.WeaponAttach, KitVisuals) puts it in the war… |
| `src/server/Services/StormstringBuilder.luau` | 360 | Builds the Stormstring Longbow set (Orel 17.11) at server start, the Stormrend way: ServerStorage.Models.Weapons.<Bow>, Weapons.<Quiver>, Projectiles.<Arrow> so the normal paths use them: ModelSwapConfig.WeaponAttach.Archer (our left-hand bow and torso quiver)… |
| `src/server/Services/StoryService.luau` | 1219 | The main story (StoryConfig: all text, order, goals, rewards). |
| `src/server/Services/StudioTestHooks.luau` | 123 | Studio-only test hooks, for testers who can set attributes from the Studio command bar / MCP but can't tap buttons or proximity prompts. |
| `src/server/Services/TownDressing.luau` | 1632 | Town dressing: detail on top of the town TownService builds (numbers in TownDressingConfig). |
| `src/server/Services/TownProps.luau` | 1345 | Low-poly building blocks for the town (TownService places them from TownConfig). |
| `src/server/Services/TownService.luau` | 1455 | The starting town: builds it once at server start from TownConfig (pieces in TownProps), then runs the living parts: the day/night sky, the drawbridge + portcullis (up at night, the bell / lever lowers them for a while), and the player Zone attribute ("Town" i… |
| `src/server/Services/TreasureProps.luau` | 1514 | Hidden treasure spots (Rill 4, 2.12; WorldDiscoveryConfig.Secrets with a Build): each builder dresses one hiding place and returns where its chest stands (ground point) and which way the chest faces. |
| `src/server/Services/TutorialRewardService.luau` | 117 | First-time tutorial rewards (Asta 4, Kat's onboarding research 30.11): a small win at every step, so a new player earns coins + XP within ~20 seconds, before any fight. |
| `src/server/Services/TwinHooksBuilder.luau` | 255 | Builds the Twin Hooked Blades (Orel 17.11) at server start into ServerStorage.Models.Weapons (BladeR / BladeL), the Stormrend way, so the normal weapon path (ModelSwapConfig.WeaponAttach.Assassin) puts them in the hands. |
| `src/server/Services/Validate.luau` | 46 | Small argument checks for remote handlers. |
| `src/server/Services/Validator.luau` | 548 | Startup validator: runs once at server start, WARNS (never errors) with one line per problem, then prints "Validator: N warnings". |
| `src/server/Services/WarriorFXHarness.luau` | 520 | Studio-only test bench for the rebuilt Warrior effects (Phase 3 of Orel's brief, 3.12.2026). |
| `src/server/Services/WaveDirector.luau` | 1142 | Stage 1 wave director: ONE per server, server-authoritative, one loop. |
| `src/server/Services/WeaponSkillService.luau` | 426 | Weapon skill rules (Gauche 3). Each skill's swing is a normal action (AttackService: timing, cooldown, its hit shape). This service adds the LOGIC behind it, server-side only. Every element builds its own 3-stack counter on a monster from your weapon's direct … |
| `src/server/Services/WildBountyService.luau` | 288 | The hunter's bounties (WildConfig.Hunter / Bounties): a townsperson by the road outside the gate. |
| `src/server/Services/WildEliteService.luau` | 1115 | Special monsters of the wild lands (WildEliteConfig). |
| `src/server/Services/WildGearService.luau` | 94 | Bounty gear (WildLooksConfig.Gear): visible low-poly pieces a player earns from the hunter's bounties and always wears from then on. |
| `src/server/Services/WildLooks.luau` | 69 | Builds WildLooksConfig pieces: plain low-poly parts welded to a host part. |
| `src/server/Services/WildPackService.luau` | 451 | Monster packs and rarity tiers in the wild (Nir 1.12; numbers in WildPackConfig + RarityConfig). |
| `src/server/Services/WildService.luau` | 605 | Wild lands: creature camps in the forest outside the town walls (WildConfig). |
| `src/server/Services/WorldBossService.luau` | 615 | The hourly world boss (WorldBossConfig). Server only. Schedule: at every full hour (real clock) the next boss of the rotation wakes at its spot. Everyone is told WarnSeconds before (workspace attributes for the client WorldBossHud + a compass marker), and agai… |
| `src/server/Services/WorldDiscoveryProps.luau` | 999 | Builders for WorldDiscoveryService (WorldDiscoveryConfig): the three big landmarks (Watcher's Tower, the Frozen Titan, the Ashen Forge), waystones, chests, lore stones and the small secret sets. |
| `src/server/Services/WorldDiscoveryService.luau` | 844 | World discovery (WorldDiscoveryConfig): landmarks, waystones (fast travel), secret chests, supply caches and lore stones across the open world. |
| `src/server/Services/WorldFogService.luau` | 141 | Fog of war (WorldFogConfig, shared WorldFog): which parts of the world map each player has seen. |
| `src/server/Services/WorldPerf.luau` | 141 | Phone performance for the open world (Grey 2): one sweep over the open-world folders after they are built, then every new part (regrown trees, respawned rocks, new zone pieces) on arrival. |
| `src/server/Services/WorldRoadsProps.luau` | 834 | Builders for WorldRoadsService (WorldRoadsConfig): milestones, border rocks and stumps, and the roadside landmarks. |
| `src/server/Services/WorldRoadsService.luau` | 748 | World roads (WorldRoadsConfig): the road ring around the town, the zone trails, the border dressing between meadow, snow and lava, and the roadside landmarks (WorldRoadsProps builds those). |
| `src/server/Services/WorldScenery.luau` | 1001 | World scenery (WorldSceneryConfig, Noelle 5): ground apron past every walkable edge, a horizon of hills and mountains, and meadow dressing (grass patches, flowers, tall grass, bushes, stones, groves). |
| `src/server/Services/WorldZonesService.luau` | 984 | World zones (WorldZonesConfig): new lands past the meadow, each with its own ground and props. |
| `src/server/Services/ZoneGateProps.luau` | 396 | The entrance gates of the world zones (WorldZonesService.buildGate calls these). |
| `src/server/Services/ZoneMonsterService.luau` | 318 | Zone monsters (server): a creature of a world-zone camp gets a rigged monster as its LOOK when the place has the template (ServerStorage.Models.Creatures.<Template>, ZoneMonsterConfig). |

### Client ModuleScripts: `src/client/` (StarterPlayerScripts.Client) (110 files)

| File | Lines | What it does (from its own header comment) |
|---|---|---|
| `src/client/AmbientMotion.luau` | 310 | The world breathes (PolishConfig.Sway / Water). |
| `src/client/ArenaLook.luau` | 141 | The arena run's dark lighting, drawn only on the run players' own screens (audit 2.12 #1). |
| `src/client/ArmorCapFollow.luau` | 138 | Shoulder-cap follow for armour on rigged visuals (ArmorSetConfig Follow pieces; ARI's FIT_NOTES REV D3 "Cap mount for BOB"). |
| `src/client/AssassinSmokeFX.luau` | 224 | The assassin's Smoke (special) look (Asta 2.12: it was a big pale disc on the ground and nobody could tell what it did). |
| `src/client/BossAnimator.luau` | 519 | Plays the wild boss's own clips on its real model (server: WildEliteService gives the boss the model WildEliteConfig.Boss.Visual.Template and the tag Visual.Tag). |
| `src/client/BossBar.luau` | 241 | Boss bar at the top of the screen (Gauche) while a Boss-role creature lives: its name, a health fill with a trailing chip, and a tick at each phase threshold (WaveConfig Phases). |
| `src/client/BossFightFx.luau` | 805 | Epic boss and pack-leader fights on YOUR screen (server BossFightService, numbers BossFightConfig, "Magna 8"). |
| `src/client/BountyLine.luau` | 75 | The hunter's bounty on screen (wild lands): one slim line at the top centre, from the player attribute "Bounty" = "text/progress/goal" (server WildBountyService). |
| `src/client/ButtonFeel.luau` | 291 | Every button in the game reacts to a tap (Kat's UI research 4.12, Nir: "invest in the small details"). |
| `src/client/CameraNudge.luau` | 47 | One place that adds short camera effects (hit kicks, shakes) WITHOUT drifting the camera. |
| `src/client/CameraOptions.luau` | 319 | Player-chosen view: free 3rd-person orbit + zoom (default) or optional first person (toggle key). |
| `src/client/CapeSway.luau` | 84 | Legend-set capes (thread "Luck 5"): every cape hangs from a hinge Weld (GearWorn, tag GearConfig.CapeTag). |
| `src/client/CharacterAnimator.luau` | 1829 | Mirrored locomotion for RIGGED visual-only character models (docs/tech/rigged-visuals.md, step b). |
| `src/client/CharacterNightFill.luau` | 96 | Night readability for DARK player characters (ARI: at night the tank body measured exactly as dark as the floor). |
| `src/client/CharacterOutline.luau` | 195 | Thin outlines on heroes and townsfolk so they read on a phone (PolishConfig.Outline). |
| `src/client/CharacterSelect.luau` | 749 | Class select screen (docs/concept/character-select-v1.md §6; showcase redesign 3.12, Nir: "too plain, not special"). |
| `src/client/ClassPreview.luau` | 440 | The class picker's 3D hero (CharacterSelect): the player's OWN avatar holding the class weapon in the class's carry pose (HeroPoseConfig Hold, the same numbers HeroPose uses in the world), in a ViewportFrame, slowly turning and breathing. |
| `src/client/ClassSkillFX.luau` | 1006 | Class skill looks (Gauche 4). Client only, purely cosmetic; the server decides every hit. Kat's phone rules: each skill reads differently (shape, not just colour), impacts are short and small (no ground disc wider than ClassSkillConfig.Fx.MaxGroundStuds), stat… |
| `src/client/CoinCounter.luau` | 98 | Coin counter above your health bar (Gauche). |
| `src/client/CombatFeedback.luau` | 795 | Hit feedback: a short white flash on the monster hit (red on a hero) and a rising damage number. |
| `src/client/CombatInput.luau` | 908 | Placeholder test input: sends INTENTS only (action id, unit aim, chosen lock-on target, start/stop). |
| `src/client/CombatVFX.luau` | 208 | VFX Studio emitters on every weapon (CombatVFXConfig; the emitters: Shared.VFX.CombatKit). |
| `src/client/ComboCounter.luau` | 111 | Hit combo (Gauche): your hits in a row, each within Combo.WindowSeconds of the last, shown on the right side with a pop, plus a word at milestones. |
| `src/client/ContactShadows.luau` | 416 | Contact shadows (ContactShadowConfig, Nir 5.12): soft dark patches on the ground where trees, rocks, walls, houses and props meet it, so they sit on the ground instead of looking pasted on. |
| `src/client/ControlsHints.luau` | 190 | Controls card (Gauche): shown the first time you hold a kit this session, hides by itself after Hints.ShowSeconds; the toggle key (H) brings it back. |
| `src/client/CreatureRim.luau` | 100 | Readability in the dark: a red outline (silhouette rim) on the nearest creatures, client-side only. |
| `src/client/CreatureTelegraphs.luau` | 233 | Ground warnings for creature leaps and charges (CreatureTelegraphConfig). |
| `src/client/CrystalStaffSpin.luau` | 103 | The Crystal Staff's idle motion, as the design shows it: the floating crystal bobs and slowly turns, five shards orbit it. |
| `src/client/DailyCard.luau` | 749 | Daily login reward card (Asta 4, Nir 30.11). |
| `src/client/DamageVignette.luau` | 139 | Red screen edges (Gauche): a quick flash when YOUR health drops, and a slow pulse while you are low. |
| `src/client/Errands.luau` | 432 | Town errands on screen (server ErrandService, numbers ErrandConfig). |
| `src/client/FistFX.luau` | 143 | The tank's punches (it fights with its fists; the maces stay crossed on its back): every punch throws a shockwave ring off the striking fist, so a punch reads even on air (Asta 2.12: no effect). |
| `src/client/Footsteps.luau` | 373 | Footsteps by ground (feel pass 5.12). Client only, cosmetic, sends nothing. A step plays every StrideStuds a hero runs on the ground; the surface (grass, stone road, wood floor, snow, ash/sand) comes from MoveFx's ground probe. Your own landing after a fall pl… |
| `src/client/ForgeCard.luau` | 210 | Forge card (Gauche): while the forge's WeaponPrompt or ArmorPrompt is shown to you, a panel on the right lists both tracks: level pips, what you have now, what the next level gives and its cost (gold if you can pay, red if not). |
| `src/client/ForgePrompt.luau` | 122 | Shows THIS player's numbers on the hub prompts (local text only; the server decides every upgrade and the difficulty): next cost per forge track, the trainer's perks for the current class, and the portal's current difficulty. |
| `src/client/FriendInvite.luau` | 80 | Friends bonus HUD (Nir 30.11): Roblox's own "Invite friend" button (SocialService:PromptGameInvite) and a small "Friend bonus +10%" badge while the server's FriendBonus attribute is on. |
| `src/client/GatherBag.luau` | 95 | Wood and stone on screen: a small panel to the right of the coin counter (left of it on phones), from the player attributes "Wood" / "Stone" that the server's GatherService sets. |
| `src/client/GatherFx.luau` | 2017 | The show around chopping trees and mining rocks in the open world (server GatherService), drawn only on the screen. |
| `src/client/GatherJuice.luau` | 517 | The extra fun around gathering (GatherFunConfig, server GatherFun), drawn only on the screen: * sounds for every chop, mine, lucky hit, tree crash, rock burst, rare find, Frenzy and upgrade * golden trees / crystal rocks glow, sparkle and chime * a streak mete… |
| `src/client/GearBag.luau` | 1200 | The gear screen (thread "Gauche 5", rebuilt in "Gauche 6" after Nir 2.12: "where is the picture of the item, how do I know what is on the hero and what is in the bag?"). |
| `src/client/GearPrompt.luau` | 176 | Armory prompts (GearService): shows THIS player's state on each gear display. |
| `src/client/GroundShadows.luau` | 366 | Blob shadows under monsters, bosses, NPCs, townsfolk, pets and loot (GroundShadowConfig). |
| `src/client/HealthBars.luau` | 485 | Placeholder health bars: an overhead bar on every combatant except yourself, and your own bar at the bottom of the screen. |
| `src/client/HeroBodyFallback.luau` | 101 | Safety net for hero bodies (Nir 4.12, live phone: the Mage showed only floating gear, no body). |
| `src/client/HeroPose.luau` | 739 | How heroes on the PLAIN R15 avatar hold and swing their weapons (HeroPoseConfig). |
| `src/client/HeroRim.luau` | 86 | Rim SpotLights behind the LOCAL hero, by class (HeroRimConfig.ByClass). |
| `src/client/HeroShadow.luau` | 89 | A soft dark disc on the ground under every hero body (Nir 4.12: "the character looks like it's floating"). |
| `src/client/HitFeedback.luau` | 384 | Hit feedback on YOUR camera and YOUR weapon (Orel's approved reference; MAX 17.11). |
| `src/client/HitMarkers.luau` | 72 | Who may get a hit flash Highlight right now (CombatFeedback's generic HitFlash, WarriorFX's WarriorHitFlash). |
| `src/client/HitStopTargets.luau` | 78 | Hit-stop on the TARGET too (Nir 5.12, "hit feel" pass): when YOUR hit lands, the monster you hit freezes for the same few frames as your swing, then carries on. |
| `src/client/HudVisibility.luau` | 181 | HUD visibility (Gauche): while a full-screen panel is up (title screen, class select, settings), the HUD ScreenGuis in UiConfig.Hud.HideWhileModal are switched off, so nothing overlaps the panel on small screens. |
| `src/client/KeeperAnimator.luau` | 235 | Shopkeepers (client): a calm idle for every keeper that wears a rigged 3D model (KeeperLookService), posed from code each frame, cosmetic only: slow breathing, a gentle sway, the arms hanging relaxed instead of the model's A-pose, the head turning to a nearby … |
| `src/client/KillJuice.luau` | 624 | Kill juice (Nir 1.12, "Magna 7"): makes every open-world kill feel satisfying. |
| `src/client/LegendsBook.luau` | 279 | The Legends Book screen (BookConfig, server BookService): one tab per page, a card per entry (found = name + count, not yet = "???" + a hint), the page's title reward and a Wear button. |
| `src/client/MageSpellFX.luau` | 443 | The mage's spell looks (MageSpellFXConfig): the basic attack's arcane bolts flying from the staff crystal to each monster hit, and the Cold Burst (frost orb -> shockwave, ice spikes, frosted ground). |
| `src/client/MoveFx.luau` | 426 | Small "alive" effects on heroes (Nir 3.12). |
| `src/client/MusicDirector.luau` | 629 | Music per zone + victory/defeat stings + UI sounds (Gauche). |
| `src/client/PartyHud.luau` | 401 | Party UI (Gauche) for Vanessa's PartyService. |
| `src/client/PerfProbe.luau` | 108 | Real-device performance numbers (Lucky 3). |
| `src/client/PetFollow.luau` | 144 | Pets (client, cosmetic): moves every pet model in workspace.Pets next to its owner each frame: smooth catch-up to a spot behind-right of the owner, turning to face where it goes, hopping while it moves and a gentle bob when standing. |
| `src/client/PlayerLight.luau` | 40 | A soft light on the LOCAL player's character only (QUINN Stage 1: night readability). |
| `src/client/PolishQuality.luau` | 60 | The polish pass's graphics tier for this device (PolishConfig.Quality). |
| `src/client/PortalCountdown.luau` | 85 | Big portal countdown (Gauche): while the start pad counts down (Stage_CountdownEndsAt, server time), a large number pops in the middle of the screen each second, with who is on the pad, and "GO!" at zero. |
| `src/client/PostGlow.luau` | 173 | Screen glow per zone (PolishConfig.PostGlow): a local Bloom and SunRays in Lighting whose numbers follow the zone you stand in (player attribute Zone) and the hour (TownClock night amount), and Orel's arena run while you are in one. |
| `src/client/QuestTracker.luau` | 284 | Daily quest tracker (Gauche): a small panel on the right from the player's "Quests" attribute (QuestService: one line per quest, "text/progress/goal/done"). |
| `src/client/ReadyFeedback.luau` | 196 | "Not ready" feedback for specials and skills (Nir 2.12: pressing the special on cooldown just raised the staff, with no sign it was on cooldown). |
| `src/client/RigGripFollow.luau` | 105 | Plan B of the rigged-visual grip spike (ModelSwapConfig.RiggedGrip = "Follow"; docs/tech/ rigged-visuals.md step c). |
| `src/client/RunScreens.luau` | 225 | Victory and defeat panels (Gauche). Driven by the server's StageEvent "RunWon" / "RunLost" and the Stage_* attributes; never decides anything. Victory: run time, waves, your kills / damage / best combo, the server's run summary (the RewardService "Notice" that… |
| `src/client/RunView.luau` | 33 | The arena run as THIS player sees it (audit 2.12 #1/#2). |
| `src/client/Settings.luau` | 138 | Player settings (Gauche): music and effects volume (0-10), camera shake on/off, UI size. |
| `src/client/SettingsPanel.luau` | 480 | Settings panel (Gauche): music and effects volume steppers, camera shake on/off, UI size, and a button that shows the controls card. |
| `src/client/ShopCard.luau` | 238 | Shop UI (Gauche) for Finral's town shops. |
| `src/client/SkillBar.luau` | 240 | The two skill buttons' cooldowns (Gauche 4; replaces Gauche 3's single weapon-skill card). |
| `src/client/SkillLoadout.luau` | 460 | The Skills screen (Gauche 4): choose what goes on your 2 skill buttons. |
| `src/client/SkyClouds.luau` | 166 | Sky clouds (client only, cosmetic; WorldSceneryConfig.Clouds, Noelle 5): Roblox dynamic clouds with a mood per area - white fair-weather clouds over the meadow and town, a heavy pale sky over Frostfang Peaks, dark smoky clouds over the Ember Wastes. |
| `src/client/SlashArc.luau` | 282 | A smooth slash crescent that follows a blade tip (Asta 2.12: the Trail is angular and the VFX Studio slash sprite hung on the hero's body for a second). |
| `src/client/SoftShadow.luau` | 61 | One soft round shadow on the ground (Nir 5.12: "everything as professional as possible"): a flat invisible part with a soft-edged circle image on its top face, tinted black. |
| `src/client/SoundFX.luau` | 455 | Combat sound effects, client only. Listens to the server's existing CombatEvents and plays a 3D sound at the attacker (or the hit point). Never sends anything to the server. Each event's candidate ids are preloaded in order; the first that loads is used, none … |
| `src/client/Spectate.luau` | 54 | While a stage run is on and you have no living character (no respawn until the next wave), the camera follows a living teammate. |
| `src/client/StageHud.luau` | 415 | Placeholder stage HUD: reads the server's Stage_* attributes (never decides anything) and shows the wave, creatures left, the pause countdown and short banners. |
| `src/client/StartOver.luau` | 192 | The "Start over" card: the client half of the test-place save reset (StartOverService). |
| `src/client/StatsPanel.luau` | 295 | Hero stats screen (Nir 30.11). Spend stat points earned on level up, or reset them for coins. No HUD button of its own (the HUD stays clean): opened by tapping the XP bar, from the phone Menu ("Hero"), or with StatsConfig.OpenKey on PC. While points wait, the … |
| `src/client/StormrendFX.luau` | 1130 | Stormrend client VFX (warrior sword). Purely visual and local: nothing here deals damage, sends anything or changes the server. Driven by the server's AttackStarted events, so it works the same for keyboard, touch and gamepad. * Live arcs: a few neon zig-zags … |
| `src/client/Story.luau` | 668 | The main story on screen (server StoryService, all text and numbers in StoryConfig.Ui). |
| `src/client/TankLook.luau` | 76 | The Tank look sample (TankLookConfig): in the arena (the rims are HeroRim's now) a darker violet ambient, a light grade and a high-threshold bloom. |
| `src/client/TeleportCamera.luau` | 52 | After a teleport (arena start, the next room, a waystone), swing the camera behind your hero so you look where the hero faces, not back at its face (playtest 3.12). |
| `src/client/TierWash.luau` | 79 | Roblox draws at most 31 Highlights at once. |
| `src/client/TitleScreen.luau` | 236 | Title screen (Gauche): once per session on join. |
| `src/client/TouchCameraDrag.luau` | 95 | Nir 3.12: turning the camera with the same finger that holds Attack. |
| `src/client/TouchControls.luau` | 344 | On-screen combat buttons for touch devices. |
| `src/client/TownAmbience.luau` | 173 | Town ambience (client only, cosmetic; TownDressingConfig). |
| `src/client/TownLife.luau` | 542 | Town life on THIS client only (cosmetic, no network, no server cost): chickens that wander, peck, and run flapping from any player who comes close; lamps and house windows that follow the town's time of day (Shared.TownClock); speech bubbles when a player talk… |
| `src/client/TownMap.luau` | 404 | Town compass + minimap (Gauche), out of runs only. |
| `src/client/Townsfolk.luau` | 1897 | Townsfolk (Grey 4): the people, kids and animals who live in the walled town. |
| `src/client/TreasureJuice.luau` | 288 | Treasure juice (Rill 4, 2.12): opening a secret chest / hidden treasure must feel rewarding, like a big kill (KillJuice). |
| `src/client/Tutorial.luau` | 425 | First-time tutorial (Gauche; Asta 4 30.11: now leads into the open world; Asta 5 1.12: no welcome card, step 1 starts by itself): gate -> first wild kill -> first gather. |
| `src/client/UiKit.luau` | 638 | Small shared builders for the HUD widgets (Gauche): one ScreenGui per widget, rounded panels, bold labels. |
| `src/client/ViewFade.luau` | 299 | See-through props (Noelle 7, 2.12 quality audit: in 3 independent audits the camera sat inside camp tents, tree trunks and treasure rocks, with half the phone screen one flat colour). |
| `src/client/WeaponSkillFX.luau` | 767 | Weapon skill looks (Gauche 3). Client only, purely cosmetic; the server decides every hit. * Ember Slash: a two-layer flame crescent that sweeps across the swing, flame + ember bursts along it, a fire flare on the weapon, a light pulse, and (your own slash) a … |
| `src/client/WildCreatureAnimator.luau` | 451 | Wild creatures (client, Secre 5): poses the bones of the free CC0 wild models (Thornfang wolf, Bog Toad, Rot Crawler, Rot Sprout) every frame from code (shared WildMotion), so they trot, hop and wobble instead of sliding around as statues. |
| `src/client/WildEliteFx.luau` | 135 | Client look for the special monsters (server WildEliteService). |
| `src/client/WildFeel.luau` | 68 | Wild creature hit feel (client only, cosmetic). |
| `src/client/WildSounds.luau` | 173 | Sounds of the wild lands' special monsters (Zora 3). |
| `src/client/WorldBossHud.luau` | 183 | The hourly world boss on screen (server WorldBossService, numbers WorldBossConfig): * a slim line under the bounty / errand line: "☠ World boss in 4:32 · Frostfang Peaks" while it is coming, "☠ <name> is awake · <place>" while it is up. |
| `src/client/WorldDiscoveryUi.luau` | 539 | World discovery, client side (WorldDiscoveryConfig). |
| `src/client/WorldLife.luau` | 665 | Ambient life in the open world (client only, cosmetic; WorldDiscoveryConfig.Life). |
| `src/client/WorldMap.luau` | 1144 | Full world map (Nir 1.12): a parchment map of the whole open world in a Heroes-style window. |
| `src/client/XpBar.luau` | 483 | Hero level HUD (Nir 29.11). Reads ONLY attributes the server's LevelService sets: Level, Xp, XpNext on each player. Hidden until Level exists. * XP bar above the coin counter: "Lv 12" badge, smooth fill, "+N XP" float on gains. * "LEVEL UP" card with the unloc… |
| `src/client/ZoneLook.luau` | 509 | Zone atmosphere (client only, cosmetic; WorldZonesConfig; plan agreed with Kat 1.12). |
| `src/client/ZoneMonsterAnimator.luau` | 697 | Zone monsters (client): poses the bones of every nearby zone monster each frame, from code (shared MonsterMotion): idle, a heavy walk, its attack and a backwards fall. |

### Client VFX ModuleScripts: `src/client/VFX/` (30 files)

| File | Lines | What it does (from its own header comment) |
|---|---|---|
| `src/client/VFX/ArcherFX.luau` | 3182 | The Archer's attacks: AR1-AR8 in style B ("starfall") with the anime NEON TOON look, arrow B (Shard), set sapphire (Orel + Nir 4.12, docs/concept/picks-final.md), ported 1:1 from the approved sample code (art/vfx/class-preview-3d/archer.js + engine.js + toon.j… |
| `src/client/VFX/AssassinFX.luau` | 1200 | The Assassin's attacks AS1-AS7, style C, crimson, in the picked "Neon Toon" look (Orel and Nir 4.12), played 1:1 from the sample: the sample's own drawing code recorded effect-only into flipbook sheets (tools/assassin-fx, data in AssassinFXSheets), with the sa… |
| `src/client/VFX/GroundSheet.luau` | 115 | A flipbook's FLOOR sheet (Orel 12-04: ground effects lie ON the floor, not stand up in the air as a billboard): the sample's floor layers recorded straight down (tools/class-fx-render pass "ground"), drawn on a flat part on the floor with a Top SurfaceGui. |
| `src/client/VFX/Library/Bindings.luau` | 128 | Connects library effects to the game. The bindings are data (VFXLibraryConfig.Bindings), so no live attack changes until one is added on purpose. Two triggers (`On`): "Strike" (default): the action's strike, when the attacker's ActionState turns Active after i… |
| `src/client/VFX/Library/Budget.luau` | 121 | The library's performance manager: quality tier, device caps, the global light / particle / invert budgets and distance culling. |
| `src/client/VFX/Library/Layers.luau` | 928 | The layer drivers of the VFX library: one function per layer Kind (src/shared/VFXLibrary/Types.luau). |
| `src/client/VFX/Library/LibraryTest.luau` | 100 | Studio-only QA hook for the VFX library: plays an effect in front of the local hero on the real map, so it is filmed in-game on the real rig with its set, weapon and the game's lighting (Orel's 3D check rule). |
| `src/client/VFX/Library/VfxLibrary.luau` | 418 | The VFX library runtime (client only, cosmetic). |
| `src/client/VFX/MageFX.luau` | 1133 | The Mage's picked attacks (MG1-MG9 style A, frost, anime neon toon look), played 1:1 from the samples. |
| `src/client/VFX/SampleFlipbook.luau` | 270 | Plays a picked sample's own recorded frames (tools/class-fx-render) as a sprite-sheet flipbook on a camera-facing billboard, at the sample's timing and scale. |
| `src/client/VFX/Storm/Fx.luau` | 779 | The effects library. Every effect is closed-form in time (driven each RenderStepped from its own start time), builds its own instances, and cleans up after itself. Textures are the kit's own grayscale images (folder attribute "Tex_<name>"), coloured here, so o… |
| `src/client/VFX/Storm/Mesh.luau` | 394 | The kit's meshes (modelled in Blender by scripts/blender/meshes.py, shipped as MeshData) built at runtime with EditableMesh, then FROZEN: a client may hold only about 8 live editable meshes at once (Studio, 2026-11: the 9th returns nil whatever its size), so n… |
| `src/client/VFX/Storm/MeshDataStorm.luau` | 11 | Generated by 3d-fx/calls/lead_export_meshdata.py (Blender, blender-3d-modeler). |
| `src/client/VFX/Storm/MeshDataStorm1.luau` | 141 | Generated by 3d-fx/calls/lead_export_meshdata.py (Blender, blender-3d-modeler). |
| `src/client/VFX/Storm/Sprites.luau` | 56 | The Storm kit's sprites in the game: the images uploaded to the LegendsOn group (StormAssets.Sprites), already coloured through the storm ramps exactly as the kit's own decoder did (creative-work/warrior-aaa/vfx/upload/ export_png.py). |
| `src/client/VFX/Storm/Storm.luau` | 1845 | Storm: the effects of the Warrior "Stormforged" kit. |
| `src/client/VFX/Storm/StormMoves.luau` | 785 | StormMoves: the Warrior's seven moves, one identity each (creative-work/warrior-aaa/vfx2/move_sheets.md). |
| `src/client/VFX/Storm/V6.luau` | 375 | V6: the Warrior V6 signature layers on top of the Storm kit (creative-work/warrior-v6/vfx/move_sheets.md). |
| `src/client/VFX/TankArmorFX.luau` | 254 | The Tank armour set's ambient look (Orel 3.12: "add a few more special effects to the set, sparkles and things like that"), in the set's colourway (TankFXConfig.Wraps, same as the attacks): * sparkles on the glow trims (shoulders, chest), flaring on every stri… |
| `src/client/VFX/TankFX.luau` | 1001 | The Tank's attacks, style C for all eight moves (Orel's picks 3.12.2026), ported 1:1 from the approved preview (art/vfx/tank-preview-3d/fx3d.js). |
| `src/client/VFX/TankRune.luau` | 1519 | The Tank's picked moves, rebuilt 1:1 from the approved sample (Orel 12-04: TN1-TN8 style C "rune", Neon Toon look 2, void set colour; source art/vfx/class-preview-3d tank.js + engine.js + toon.js on branch claude/project-thread-ot3xmq, recorded in assets/fx/TN… |
| `src/client/VFX/TankVoid.luau` | 1090 | The Tank's rebuilt effects (Orel 12-09: "not enough, rebuild it"). |
| `src/client/VFX/WarriorCamera.luau` | 188 | The Warrior's camera presentation (Warrior AAA Phase 6, cutscene-designer; Orel's pick 9A). |
| `src/client/VFX/WarriorFX.luau` | 2474 | The Warrior's rebuilt effects and sounds (Phase 2 of Orel's brief, 3.12.2026). |
| `src/client/VFX/WarriorFlipbook.luau` | 367 | Plays the approved concept effects (WarriorFlipbookConfig, WN1-WN6) as sprite-sheet flipbooks on a camera-facing billboard: the concept's own frames, at its timing and scale. |
| `src/client/VFX/WarriorHitText.luau` | 271 | The Warrior's bold hit text (Warrior AAA Phase 5, ui-designer): a number stamped on a dark forged-steel tag with a cyan storm edge; finisher and ability hits are bigger, tilted and carry a stamped word. |
| `src/client/VFX/WarriorLayers.luau` | 720 | The Warrior's attack effects from the new toolkit, one layer at a time (WarriorLayersConfig). |
| `src/client/VFX/WarriorRestFX.luau` | 155 | The Stormrend sword at rest, rebuilt (Phase 2 step 4 of Orel's brief, 3.12.2026). |
| `src/client/VFX/WarriorRune.luau` | 1633 | The Warrior's picked moves, rebuilt 1:1 from the approved sample, the same way as the Tank (TankRune). |
| `src/client/VFX/WarriorStorm.luau` | 555 | Warrior AAA phase 8: the Stormforged kit in the live game (Warrior only, client only, presentation only). |

### Shared data modules: `src/shared/Config/` (ReplicatedStorage.Shared.Config) (104 files)

| File | Lines | What it does (from its own header comment) |
|---|---|---|
| `src/shared/Config/AnalyticsConfig.luau` | 87 | Player analytics (Asta 4, Nir 30.11): what we send to Roblox's built-in Analytics dashboard (Creator Hub > your experience > Analytics > Funnels / Custom events), so we can see where new players stop playing. |
| `src/shared/Config/AnimationConfig.luau` | 671 | Attack and state clips for RIGGED visuals (docs/tech/rigged-visuals.md section 4), played on the visual's Animator by the client (CharacterAnimator). |
| `src/shared/Config/ArcherFXConfig.luau` | 408 | The Archer's attack effects: Orel and Nir's picks (docs/concept/picks-final.md, 2026-12-04): AR1-AR8 style B ("starfall"), arrow B (Shard), bow C (Wyvern), set sapphire, special = AR4 (arrow rain), attack look = anime NEON TOON (picks page section 13): every l… |
| `src/shared/Config/ArcherKitConfig.luau` | 160 | ARCHER kit (docs/concept/archer-kit-v1.md). |
| `src/shared/Config/ArenaConfig.luau` | 479 | Stage 1 + 2 arena GREYBOX (stage 2 = rooms 5-8, same line, Nir 24.11). |
| `src/shared/Config/ArmorSetConfig.luau` | 1313 | Armour sets worn on RIGGED character visuals (Orel 17.11: the tank armour set goes in). |
| `src/shared/Config/AssassinFXConfig.luau` | 129 | The Assassin's attack effects: Orel's and Nir's picks 4.12.2026, AS1-AS7 in style C ("shining blade"), set crimson, in the picked "Neon Toon" look (picks page section 13), played 1:1 from the sample: the sample's own drawing code (art/vfx/class-preview-3d, ass… |
| `src/shared/Config/AssassinFXSheets.luau` | 8185 | GENERATED by tools/assassin-fx/gen_luau.py from the recorded sample (tools/assassin-fx/README.md). |
| `src/shared/Config/AssassinKitConfig.luau` | 112 | ASSASSIN kit (docs/concept/assassin-kit-v1.md). |
| `src/shared/Config/AudioConfig.luau` | 193 | Music per zone and UI sounds (Gauche, client only). |
| `src/shared/Config/BalanceConfig.luau` | 50 | ONE place to tune difficulty across stages and party sizes (Nir 24.11). |
| `src/shared/Config/BenchmarkLookConfig.luau` | 84 | The Stormguard + Skyfall benchmark A/B switch (Orel 12-05: the benchmark is the only mission until he reviews it). |
| `src/shared/Config/BookConfig.luau` | 218 | The Legends Book (thread "Charmy 2", Nir 30.11): a collection that fills as a player defeats each kind of open-world creature, visits places and finds gear and trophies. |
| `src/shared/Config/BossFightConfig.luau` | 128 | Epic boss and pack-leader fights (Nir: killing monsters must feel very satisfying; "Magna 8"). |
| `src/shared/Config/CameraConfig.luau` | 155 | Camera options (Orel, 16.11): free 3rd-person orbit + zoom by default; first person is OPTIONAL (a toggle, never forced). |
| `src/shared/Config/CampLairConfig.luau` | 104 | Camp lairs (Yuno 2, Nir 1.12): set dressing that turns each WildConfig camp into a lair that tells a story (bones, nests, totems, loot, zone ice / embers) plus a raised "leader's spot" where a pack leader can stand. |
| `src/shared/Config/CharacterSelectConfig.luau` | 140 | Character select (docs/concept/character-select-v1.md). |
| `src/shared/Config/ClassSkillConfig.luau` | 622 | Class skills that unlock with the hero level (Gauche 4, Nir 30.11). |
| `src/shared/Config/CombatConfig.luau` | 700 | Combat core settings and the action (ability) definition format. |
| `src/shared/Config/CombatVFXConfig.luau` | 69 | VFX Studio emitters reused on every weapon (MAX 17.11; Orel: "VFX Studio ONLY for effects"). |
| `src/shared/Config/ContactShadowConfig.luau` | 113 | Contact shadows (Nir 5.12, "looks better" idea 2): a soft dark patch on the ground where trees, rocks, walls, houses and crates meet it, the fake ambient-occlusion top Roblox RPGs use so things look like they SIT on the ground instead of being pasted onto it. |
| `src/shared/Config/ControlsConfig.luau` | 96 | Touch buttons and gamepad mappings (client only). |
| `src/shared/Config/CreatureDressingConfig.luau` | 408 | Stage 2 creature "dressing" (Nir 24.11): low-poly pieces built in code and welded onto a creature (horns, spikes, shields, crowns, glow) so each stage 2 slot reads as its own creature while it still wears its stage 1 cousin's model (ModelSwapConfig.CreatureVis… |
| `src/shared/Config/CreatureTelegraphConfig.luau` | 47 | Ground warnings for creature gap-closers (Nir 24.11, stage 2): a glowing circle where a LEAP will land and a glowing lane along a CHARGE's path, shown for the attack's windup. |
| `src/shared/Config/CritConfig.luau` | 27 | Critical hits (Nir 3.12, plan /mnt/project-files/plans/critical-hits.md). |
| `src/shared/Config/CrystalStaffConfig.luau` | 59 | Crystal Staff, the mage's staff (Orel 17.11, the same tool as Stormrend / Stormstring). |
| `src/shared/Config/CustomAudioIds.luau` | 164 | Our own CreativeClaw sounds (Zora 3, 30.11): save-as name -> Roblox audio asset id. |
| `src/shared/Config/DailyConfig.luau` | 106 | Daily login streak (Asta 4, Nir 30.11): come back each UTC day to claim a reward. |
| `src/shared/Config/ErrandConfig.luau` | 237 | Town errands: the shopkeepers in town ask for small favours that send you out into the wild lands. |
| `src/shared/Config/FeatConfig.luau` | 129 | Feats (achievements) and secrets (Kat's research via Nir 30.11: a few hard goals and hidden ones, shown as Roblox badges). |
| `src/shared/Config/FootstepConfig.luau` | 140 | Footsteps by ground (feel pass 5.12, Nir yes). |
| `src/shared/Config/FriendConfig.luau` | 51 | Friends bonus (Nir 30.11, idea #5): +10% coins and XP while a Roblox friend is in the same server, plus Roblox's own "Invite friend" button. |
| `src/shared/Config/GatherConfig.luau` | 163 | Gathering (Nir 25.11, open world = Nir's area): the chopping and mining Nir built in his training place (roblox-learn, gathering-sim + tune 1), brought into the open world. |
| `src/shared/Config/GatherFunConfig.luau` | 215 | Making gathering fun (Nir 29.11: "as fun and exciting as possible"). |
| `src/shared/Config/GearConfig.luau` | 1036 | Special gear (Nir 29.11, thread "Luck 2"): weapons with powers, armor, shields and skins that a player CRAFTS at the Armory in town and then equips (one per slot). |
| `src/shared/Config/GearLootConfig.luau` | 652 | Gear loot (Nir 1.12, thread "Gauche 5"): lots of weapons, shields, armor, helmets, capes, amulets and rings that DROP from open-world monsters, in 5 tiers. |
| `src/shared/Config/GroundShadowConfig.luau` | 87 | Blob shadows under everything that moves or stands on the ground, except heroes (Nir 4.12: "go over the game and see where shadows are missing"). |
| `src/shared/Config/HazardConfig.luau` | 86 | Room hazards (stage 3, Nir 24.11): the room itself attacks during a wave. |
| `src/shared/Config/HeroPoseConfig.luau` | 642 | How a hero on the PLAIN R15 avatar (no rigged visual, e.g. |
| `src/shared/Config/HeroRimConfig.luau` | 41 | Rim lights on the LOCAL hero, per class (generalised from TankLookConfig.Rims; Benchmark A, docs/art/benchmark-a-warrior.md step 7). |
| `src/shared/Config/HeroSurfaceConfig.luau` | 54 | PBR SurfaceAppearance on a class's rigged hero body (Benchmark A, docs/art/benchmark-a-warrior.md, art/char/warrior/benchmark_a/README.md). |
| `src/shared/Config/HubConfig.luau` | 157 | Start area (hub): the portal around the Stage 1 start pad, the forge, and Stage 1 difficulty. |
| `src/shared/Config/IconConfig.luau` | 79 | Painted combat and skill icons (thread "Make the game's icons look great", Nir 4.12: style B, gold medallion). |
| `src/shared/Config/KeeperLookConfig.luau` | 57 | Shopkeeper looks: rigged 3D keepers (Meshy rigs, 24 bones) that replace the greybox body of some town keepers. |
| `src/shared/Config/KillJuiceConfig.luau` | 170 | Kill juice (Nir 1.12, "Magna 7": killing monsters must feel really satisfying). |
| `src/shared/Config/LevelConfig.luau` | 111 | Hero levels 1-50 (Nir 29.11, idea board pick #1). |
| `src/shared/Config/MageFXConfig.luau` | 145 | The Mage's attack effects: Orel + Nir's picks 4.12.2026, MG1-MG8 style A, MG9 A, set frost, attack look "anime" = neon toon (picks section 13). |
| `src/shared/Config/MageFXData.luau` | 3538 | GENERATED by tools/mage-render/gen_luau.py: do not edit by hand (re-run the tool instead). |
| `src/shared/Config/MageKitConfig.luau` | 151 | MAGE kit (docs/concept/mage-kit-v1.md). Everything is a proposal until Orel decides. OREL'S 4 PICKS = the 4 lines in Choices. Each answer is a one-line change: Q1 Combo : "Bolts" (2 flying bolts, aimed, range 45) / "StaffShock" (instant 90 deg cone, range 10) … |
| `src/shared/Config/MageSpellFXConfig.luau` | 64 | The mage's spell looks (client MageSpellFX; purely visual, nothing is sent). |
| `src/shared/Config/MarketConfig.luau` | 122 | Market dressing (server MarketDressing, after TownDressing): the gate market square in the forecourt, a timber "MARKET" arch at the head of the market street, strings of paper lanterns that light up at night, a hanging icon sign beside every stall, and trodden… |
| `src/shared/Config/ModelSwapConfig.luau` | 408 | Real-model swap (MAX, 17.11): models are imported into the PLACE (ServerStorage, not Rojo), so the code uses them when they exist and keeps the greybox / default avatar when they don't. |
| `src/shared/Config/MoveFxConfig.luau` | 98 | Small "alive" effects on heroes (Nir 3.12: the whole game should feel fun). |
| `src/shared/Config/NetworkConfig.luau` | 96 | Network settings: every remote the game uses, and how often each player may call it. |
| `src/shared/Config/NpcConfig.luau` | 82 | NPC types and where they spawn. Placeholder: one stand-still training dummy, no AI. |
| `src/shared/Config/PartyConfig.luau` | 21 | Parties and the stage pads (Nir 24.11: stages 2-3 need 2+ players). |
| `src/shared/Config/PerfConfig.luau` | 51 | Phone performance numbers (Grey 2). Open world only: Orel's arena is not touched. Server: WorldPerf sweeps the open-world folders once they are built (and keeps sweeping new parts, e.g. regrown trees). Client: phone caps for the creature outline and town chick… |
| `src/shared/Config/PerkConfig.luau` | 140 | Class perks: two per class, bought once each with coins at the trainer in the start area. |
| `src/shared/Config/PetConfig.luau` | 158 | Pets (Nir 30.11, idea #4): eggs at the Pet Nest on the fountain square, bought with coins or wood + stone. |
| `src/shared/Config/PlayerDataConfig.luau` | 35 | Saving settings: where player data lives, how hard we retry, how often we save. |
| `src/shared/Config/PolishConfig.luau` | 152 | Visual polish pass (Nir 4.12): screen glow per zone, outlines on heroes and NPCs, and ambient motion (trees and bushes in the wind, water sparkle). |
| `src/shared/Config/QuestConfig.luau` | 87 | Daily quests: each player gets QuestsPerDay quests from the pool every UTC day (same 3 all day, picked from the day + the player's id). |
| `src/shared/Config/RarityConfig.luau` | 65 | Rarity tiers (Nir 1.12): Common, Uncommon, Rare, Epic, Legendary, Boss. |
| `src/shared/Config/RewardConfig.luau` | 61 | Rewards: what a Stage 1 run pays out. Coins are saved (PlayerDataSchema v3) and shown in the player list (leaderstats). Nothing spends coins yet; the forge in the start area will. PROPOSAL numbers (Nir 24.11, "start building"): tune after a real playtest. |
| `src/shared/Config/RoomLookConfig.luau` | 342 | The look of the stage rooms (1-4 = stage 1; 5-8 = stage 2, Nir 24.11) (Orel 17.11: all 4 rooms at once; docs/concept/rooms-upgrade-prep.md, DANA). |
| `src/shared/Config/SampleMovePaths.luau` | 5415 | GENERATED by tools/sample-moves/gen_paths.py from art/char/sample_moves/root/*.json (ARI's natural pass). |
| `src/shared/Config/ShopConfig.luau` | 107 | Town shops (Nir 24.11 via coordinator: potions, consumables, cosmetics for coins). |
| `src/shared/Config/SoundConfig.luau` | 310 | Combat sound effects (Orel 17.11). CLIENT playback only, driven by the server's existing CombatEvents (AttackStarted / Projectile / ProjectileEnd / Hit): no new remotes, no server changes, no uploads. Ids are free Roblox library audio. Each event lists CANDIDA… |
| `src/shared/Config/StartOverConfig.luau` | 55 | "Start over": the button that puts one player's SAVED data back to the template, so the weekly fresh-eyes session (docs/concept/fresh-eyes-note.md) can start from zero without a debug command (rule 4 of that protocol forbids them). |
| `src/shared/Config/StatsConfig.luau` | 99 | Hero stat points (Nir 30.11). Every level up gives points the player spends on the stats below; a reset (respec) gives them all back for coins. Read by the server's HeroStatsService (the only place that applies them) and by the client's StatsPanel (what the sc… |
| `src/shared/Config/StormAssets.luau` | 135 | Warrior AAA (phase 8): the LegendsOn group (1009357979) asset ids of the Storm kit, uploaded with the group key by art/vfx/warrior-aaa/upload/upload_group.py (results: art/vfx/warrior-aaa/upload/*.json). |
| `src/shared/Config/StormMacesConfig.luau` | 42 | Storm Maces, the tank's paired flanged ball-maces (Orel 17.11, the same tool as Stormrend / Stormstring / Crystal Staff / Twin Hooks). |
| `src/shared/Config/StormrendConfig.luau` | 213 | Stormrend, the warrior's sword (Orel 17.11; adapted from an untrusted generated installer: only its part geometry, colours and VFX ideas were ported, never its scripts, remote, damage or Lighting). |
| `src/shared/Config/StormstringConfig.luau` | 48 | Stormstring Longbow, the archer's bow + quiver + arrow (Orel 17.11, the same tool as Stormrend). |
| `src/shared/Config/StoryConfig.luau` | 606 | The main story: "The Last Warden" (Nir 30.11: the player needs one big goal). |
| `src/shared/Config/TankFXConfig.luau` | 465 | The Tank's attack effects: Orel's picks 3.12.2026, all eight moves in style C ("blood runes"), ported from the approved preview (art/vfx/tank-preview-3d/fx3d.js, https://claude.ai/artifact/Sc2HcvDYjSyY4jdb1sv53L) with its round-4 look: every ring, trail, beam … |
| `src/shared/Config/TankFlipbookConfig.luau` | 594 | The Tank's eight picked moves (TN1-TN8, style C) in the picked Neon Toon look and the void set colour (purple-cyan), 1:1 like the samples (Orel 12-04: "one to one like the examples, no differences"): the sample's own code (art/vfx/class-preview-3d tank.js, eng… |
| `src/shared/Config/TankKitConfig.luau` | 225 | TANK kit (docs/concept/tank-kit-v1.md). Everything is a proposal until Orel and Nir decide. OREL'S 5 PICKS = the 5 lines in Choices below. Each answer is a one-line change: Q1 ChainLength : "Short" (about 3-stud grab, lift + throw) / "Long" (12-stud hook) Q2 C… |
| `src/shared/Config/TankLookConfig.luau` | 27 | The Tank "look" sample (LOOK_SPEC.md, /mnt/project-files/tank): Orel's colours, black + purple + red. |
| `src/shared/Config/TownConfig.luau` | 821 | The starting town (Nir 24.11): high walls, a gatehouse with guards, a drawbridge that rises at night, a market street with shops and stalls, houses, a farmyard with chickens, day/night and ambience. |
| `src/shared/Config/TownDressingConfig.luau` | 205 | Town dressing (Nir 30.11: "the first town inside the walls should look WOW"): detail added on top of the town TownService builds, so the walls read as real stone walls and the market as a lived-in market. |
| `src/shared/Config/TownsfolkConfig.luau` | 557 | Townsfolk (Grey 4, 30.11): people, kids and animals who LIVE in the walled town. |
| `src/shared/Config/TwinHooksConfig.luau` | 40 | Twin Hooked Blades, the assassin's mirrored pair (Orel 17.11, the same tool as Stormrend / Stormstring / Crystal Staff). |
| `src/shared/Config/UiConfig.luau` | 551 | HUD and game-feel numbers (client only, purely cosmetic). |
| `src/shared/Config/VFXLibraryConfig.luau` | 164 | The shared VFX library's numbers (vfx-library/Documentation/ARCHITECTURE.md). |
| `src/shared/Config/WarriorFXConfig.luau` | 863 | The Warrior's rebuilt VFX and SFX (Orel's Phase 2 brief, 3.12.2026; ARI's audit, docs/art/ warrior-vfx-audit.md). |
| `src/shared/Config/WarriorFlipbookConfig.luau` | 546 | The approved Warrior concept effects (WN1-WN6, claude.ai/artifact/SeUHMdCxo3B23zp7Kzhz8b) played 1:1 in game: the concept's own drawing code rendered frame by frame (transparent background, no knight / enemy / backdrop) into sprite sheets, shown on a camera-fa… |
| `src/shared/Config/WarriorHitTextConfig.luau` | 66 | The Warrior's hit text (Warrior AAA Phase 5, ui-designer; Orel's pick 10C: brighter, bold hit text). |
| `src/shared/Config/WarriorKitConfig.luau` | 136 | SWORD FIGHTER kit (docs/concept/warrior-kit-v1.md). |
| `src/shared/Config/WarriorLayersConfig.luau` | 291 | The Warrior's attack effects built from the NEW toolkit, layer by layer (Orel 12.03: "every VFX in an attack from the new tools, not only one of them; where tools do the same thing, show me a sample of each"). |
| `src/shared/Config/WaveConfig.luau` | 1862 | Stage 1 waves (docs/concept/stage1-waves-v1.md, DANA's format) + Orel's 4 rooms (16.11): waves 1-3 room 1, 4-6 room 2, 7-9 room 3, wave 10 room 4; the next room opens after every 3 waves. |
| `src/shared/Config/WeaponSkillConfig.luau` | 225 | Weapon skills (Gauche 3, Nir 30.11: "skills that look great AND have logic behind them, not flat damage"). |
| `src/shared/Config/WildConfig.luau` | 298 | Wild lands (Nir 25.11, open world = Nir's area): creature camps in the forest ring outside the town walls. |
| `src/shared/Config/WildEliteConfig.luau` | 336 | Special monsters of the wild lands (Nir 29.11, open world = Nir's area). |
| `src/shared/Config/WildLooksConfig.luau` | 509 | Wild lands looks (Nir 25.11): low-poly decorations, all plain parts (no assets, no uploads). |
| `src/shared/Config/WildMotionConfig.luau` | 100 | Numbers for the wild creatures' code motion (shared WildMotion, client WildCreatureAnimator). |
| `src/shared/Config/WildPackConfig.luau` | 67 | Monster packs and rarity tiers in the wild (Nir 1.12). |
| `src/shared/Config/WorldBossConfig.luau` | 147 | The hourly WORLD BOSS (Nir 1.12, open world = Nir's area). |
| `src/shared/Config/WorldDiscoveryConfig.luau` | 582 | World discovery + ambient life (Rill 2, Nir 30.11: "make the open world feel alive and worth exploring"). |
| `src/shared/Config/WorldFogConfig.luau` | 18 | Fog of war on the world map (thread "Rill 3", Nir 2.12): the map starts hidden past the town and clears, cell by cell, where you walk. |
| `src/shared/Config/WorldRoadsConfig.luau` | 250 | World roads (Nero 3, Nir 1.12: "make walking between the zones feel like a journey, not empty grass"). |
| `src/shared/Config/WorldSceneryConfig.luau` | 227 | World scenery (Noelle 5, 2.12): what you see around and between the places you can walk. |
| `src/shared/Config/WorldZonesConfig.luau` | 465 | World zones (Nir 29.11, open world = Nir's area): new lands past the edge of the lobby meadow, each with its own ground, props, weather and light. |
| `src/shared/Config/ZoneMonsterConfig.luau` | 203 | Zone monsters: rigged 3D monsters (Meshy rigs, 24 bones) that replace the greybox body of some creatures in the world-zone camps. |

### Other shared ModuleScripts: `src/shared/` (ReplicatedStorage.Shared) (28 files)

| File | Lines | What it does (from its own header comment) |
|---|---|---|
| `src/shared/BenchmarkRetint.luau` | 56 | The benchmark weapon recolour (BenchmarkLookConfig.WeaponRetint), shared by the server (the weapon model, BenchmarkWeapon) and the client (the weapon's own effects, StormrendFX). |
| `src/shared/Combat/Actions.luau` | 70 | Every action in the game: the test actions in CombatConfig, creature attacks, every kit's actions. |
| `src/shared/Combat/SkillSlots.luau` | 152 | Shared rules for the 2 skill buttons (Gauche 4). |
| `src/shared/Creatures/init.luau` | 214 | Builds each creature type's attack action (an ordinary combat ActionDef) from WaveConfig, so creatures attack through the same server pipeline as players (AttackService.tryStartAction). |
| `src/shared/GearLootLooks.luau` | 1130 | Code-built looks for the loot gear (GearLootConfig, thread "Gauche 5"). |
| `src/shared/Kits/Archer.luau` | 195 | Builds the ARCHER kit from a set of choices (normally ArcherKitConfig.Choices). |
| `src/shared/Kits/Assassin.luau` | 144 | Builds the ASSASSIN kit from a set of choices (normally AssassinKitConfig.Choices). |
| `src/shared/Kits/Mage.luau` | 164 | Builds the MAGE kit from a set of choices (normally MageKitConfig.Choices). |
| `src/shared/Kits/Tank.luau` | 196 | Builds the TANK kit (actions, guard, loadout, bindings) from a set of choices (normally TankKitConfig.Choices). |
| `src/shared/Kits/Warrior.luau` | 186 | Builds the SWORD FIGHTER kit (actions, guard, loadout, bindings) from a set of choices (normally WarriorKitConfig.Choices). |
| `src/shared/Kits/init.luau` | 138 | Registry of class kits, by name. Add a kit: a module next to this one, its config with Choices + Options, and one entry in KIT_SOURCES. Studio only: each kit's picks can be overridden at runtime by ReplicatedStorage attributes "<Kit>Choice_<Pick>" (set by "/db… |
| `src/shared/MonsterMotion.luau` | 300 | Heavy-monster motion written in code, for any Meshy humanoid rig (24 bones, the names below). |
| `src/shared/Net.luau` | 33 | Client-side access to the remotes the server created. |
| `src/shared/ReturnPoints.luau` | 129 | Rest points for coming back after leaving the game (Nir 4.12; WorldDiscoveryConfig.Return). |
| `src/shared/SelectChoices.luau` | 55 | The character-select picks in force: CharacterSelectConfig.Choices, plus (Studio only) runtime overrides from ReplicatedStorage attributes "SelectChoice_<Pick>" set by "/dbg select <Pick> <value>". |
| `src/shared/TownClock.luau` | 60 | Town day/night clock: one shared formula so the server (sky, drawbridge) and every client (lamps, windows, music) agree without any remote. |
| `src/shared/TownOutline.luau` | 317 | The town wall's outline (TownConfig.Outline, the real Carcassonne trace): its edges with outward normals, tower spots, offset outlines (moat, banks) and an inside test (the "Town" zone). |
| `src/shared/VFXLibrary/Bound.luau` | 23 | Is this class action bound to a library effect (VFXLibraryConfig.Bindings)? |
| `src/shared/VFXLibrary/Energy/EnergyImpact.luau` | 252 | BENCHMARK (vfx-library/Energy/EnergyImpact): the anime energy impact / explosion that sets the quality bar before the other 29 library effects (Orel's VFX pipeline brief, 12-04). |
| `src/shared/VFXLibrary/Registry.luau` | 21 | Every library effect by name. A new effect: add its module under its category folder and one line here. Categories (vfx-library/): Combat, Fire, Energy, Magic, Elemental, Auras, Portals, Environment, UI, Ultimate. |
| `src/shared/VFXLibrary/Types.luau` | 75 | The shape of a library effect (vfx-library/Documentation/ARCHITECTURE.md). |
| `src/shared/Vendor/CameraShaker/CameraShakeInstance.lua` | 148 | Camera Shake Instance Stephen Leitnick February 26, 2018 |
| `src/shared/Vendor/CameraShaker/CameraShakePresets.lua` | 129 | Camera Shake Presets Stephen Leitnick February 26, 2018 |
| `src/shared/Vendor/CameraShaker/init.lua` | 198 | Camera Shaker Stephen Leitnick February 26, 2018 |
| `src/shared/WildMotion.luau` | 858 | Motion written in code for the free CC0 wild creatures (Quaternius rigs: Thornfang wolf, Bog Toad, the two rot blobs). |
| `src/shared/WorldFog.luau` | 205 | Fog of war maths (WorldFogConfig), shared by the server (what you have seen, saved) and the world map (what to cover). |
| `src/shared/WorldMapLayout.luau` | 205 | World map layout maths (client WorldMap), pure so the label rules can be unit tested with Lune (tests/specs/worldmap.spec.luau): world -> board mapping, the fixed name labels, their boxes and the declutter that decides which labels show. |
| `src/shared/WorldZones.luau` | 39 | Small helpers over WorldZonesConfig, shared by server and client. |


---

## 4. Core systems

### 4.1 RemoteEvents and RemoteFunctions
**One owner:** `src/server/Services/Remotes.luau` creates every remote in the folder `ReplicatedStorage.CoreRemotes` (`NetworkConfig.FolderName`). Every remote must be listed in `src/shared/Config/NetworkConfig.luau` with its kind and per-player rate limit. Clients reach them only through `src/shared/Net.luau` (`Net.getEvent(name)`, `Net.getFunction(name)`), which asserts the name is in `NetworkConfig`.

Every incoming call passes, in order: player registered (not leaving) -> owning service did not fail to start (`ServiceState`) -> `RateLimiter.allow(player, name, MaxRequests, WindowSeconds)` -> the handler's validator. Rejections are logged only in Studio. Handlers run protected; clients never see server errors.

The 25 remotes on `main` (from `NetworkConfig.Remotes`; direction and arguments from its comments):

| Name | Kind | Limit (calls / seconds) | Direction and arguments |
|---|---|---|---|
| `Ping` | Function | 2 / 1 | Client asks, server returns `workspace:GetServerTimeNow()`. No arguments. Smoke test |
| `AttackRequest` | Event | 10 / 1 | Client -> server: `(actionId, aim [, lockOnTarget])`. Cooldowns gate on the server |
| `ChargeRequest` | Event | 14 / 1 | Client -> server: `("Start", actionId, aim)` / `("Release", aim)`; server times the charge |
| `GuardRequest` | Event | 8 / 1 | Client -> server: `("Start")` / `("Stop")`; server times the parry window |
| `ReviveRequest` | Event | 4 / 1 | Client -> server: `("Start", downedCharacter)` / `("Stop")`; server checks range and time |
| `CombatEvent` | Event | 0 (server only) | Server -> all clients: attack starts and hits. For `"Hit"` the payload has `target, amount, health, attacker, actionId, lingering, hitPos, hitType ("normal"/"blocked"/"crit"), crit, critDamage, armored` (`init.server.luau`) |
| `StageEvent` | Event | 0 | Server -> clients: wave started/cleared, room unlocked, run lost/won |
| `StartOverRequest` | Event | 3 / 5 | Client -> server: `("Ask")` / `("Confirm", token)`; test-place "Start over" (resets this player's save) |
| `StartOverState` | Event | 0 | Server -> one client: confirm token or refusal |
| `ReadyRequest` | Event | 2 / 1 | Client -> server: "I'm ready" between waves; no arguments |
| `LeaveRunRequest` | Event | 1 / 2 | Client -> server: leave the arena run; no arguments |
| `PartyRequest` | Event | 4 / 1 | Client -> server: `("Invite"/"Accept"/"Decline"/"Kick", userId)` / `("Leave")` / `("Sync")` |
| `PartyState` | Event | 0 | Server -> one client: party and pending invites |
| `WaystoneTravel` | Event | 2 / 1 | Client -> server: travel to a waystone (place id); server checks everything |
| `StatRequest` | Function | 8 / 1 | Client -> server: `("Add", statId)` / `("Reset")`; returns `{ ok, message }` |
| `KitSelect` | Function | 2 / 1 | Client -> server: class id; returns `{ ok, reason }` |
| `SettingsSave` | Event | 8 / 1 | Client -> server: `(key, value)`; cosmetic settings |
| `GearEquip` | Event | 6 / 1 | Client -> server: item id; wear or take off (`GearLootService`) |
| `TutorialStep` | Event | 2 / 1 | Client -> server: tutorial step number |
| `DailyClaim` | Event | 2 / 1 | Client -> server: claim today's login reward; no arguments |
| `BookTitle` | Event | 2 / 1 | Client -> server: title id (`""` = none) |
| `GatherFx` | Event | 0 | Server -> clients: gathering show (swing / hit / fall / crumble / regrow) |
| `SkillLoadout` | Event | 6 / 1 | Client -> server: `(slot 1-2, skill id)`; result comes back as Player attributes `SkillSlot1` / `SkillSlot2` |
| `StoryEvent` | Event | 0 | Server -> one client: story cards and lines |
| `PerfSample` | Event | 1 / 45 | Client -> server: one frame-rate / memory sample per minute |

Other channels:
- **Orphan remotes:** an old `ReplicatedStorage.Remotes` folder in the place held `BuyItem`, `OpenShop`, `CastSkill`, `SkillFx`, `ChopFx`. The server deletes exactly these at boot and logs it (`NetworkConfig.Orphans`; PR #185).
- **ProximityPrompts** carry many town and world actions (shop, forge, perks, errands, bounties, story, pets, gathering, Armory, discovery). Server files: `ShopService`, `HubService`, `PerkService`, `ErrandService`, `WildBountyService`, `StoryService`, `TownService`, `TownProps`, `WorldDiscoveryService`, `GatherService`, `GatherFun`, `PetService`, `GearService`. `PromptGuard.luau` checks on the server that the player was really at the prompt (fix for "17 actions that could be triggered remotely", commit `28e4f0e`).
- **Player attributes (server -> client state).** Names set by server code: `ArmorBroken Arrows Barrier BarrierMax Bounty CacheId CampId Chunk Class Coins CoopOpenUntil DailyClaimable DailyDay DailyStreak DebugAnimLog DiscLore DiscPlaces DiscSecrets EggId Errand ErrandFind ErrandOffers ErrandReady ErrandTurnIn FakeLagMs FogSeen GatherStreak GearOwned GearSet Gear_Weapon InRun LastClass Level LoreId NightColor NightGlow OnPad PadBlocked PartyId PartyLeader Perks Pet PetsOwned PlaceId Quests SavedSettings SecretId SpeedScale Stage1Clears StatPoints StatRespecCost StatsRefunded StoryKind StoryLine StoryLit StoryLocked StoryNpc StoryObject StoryTarget TellSeconds TestStory Test_ClassPicker Test_StatsPanel Title Trophy TutorialStep WildGear WildKills Xp XpNext Zone` (grep of `SetAttribute("...")` in `src/server`; some are set on characters or instances, not only players). Also `Wood`, `Stone`, `SkillSlot1`, `SkillSlot2` per their client readers' comments.
- **Workspace attributes:** Studio test hooks `Test_BossFight Test_ClassPicker Test_Clock Test_Dbg Test_Errand Test_GiveXp Test_SkipTutorial Test_Stat Test_StatReset Test_StatsPanel Test_WakeBoss Test_WorldBoss` (`StudioTestHooks.luau`), and `BenchmarkLook` (read only).
- **Studio chat commands:** `/dbg <command>` (`CombatDebug.luau`, Studio only; `CombatConfig.Debug`).
- **Coins in the player list:** `leaderstats` created by `RewardService.luau`.

### 4.2 DataStore and the saved data
- **Stores:** `PlayerData_v1` (player saves; key `player_<UserId>`) and `PerfProbe_v1` (`PerfConfig.luau:43`, real-device frame-rate samples). No OrderedDataStore, MemoryStore or MessagingService in `src/`.
- **Code:** `PlayerData.luau` (load, autosave, release, lock), `PlayerDataSchema.luau` (shape and migrations), `PlayerDataConfig.luau` (settings).
- **Settings** (`PlayerDataConfig`): `MaxAttempts = 5`, backoff `RetryBaseSeconds = 1` doubling to `RetryMaxSeconds = 8`; `AutosaveSeconds = 60`; `SessionLockExpireSeconds = 300` (keep the 5:1 ratio to autosave); `LockWaitAttempts = 5` x `LockWaitSeconds = 3`; `ShutdownWaitSeconds = 25`; `WarnBytes = 3000000`.
- **Record shape:** `{ version, data, lock = { jobId, time } }`. Load results `"ok" | "locked" | "newer" | "failed"`; the last three kick the player with a message.
- **Memory mode:** in Studio without DataStore access, data lives in memory only and the log says so.
- **Schema `VERSION = 3`.** Migrations: 1 -> 2 (`LastClass`, `UnlockedClasses`), 2 -> 3 (coins, forge levels, clears, best times, `Perks`, `Quests`). `migrate()` also fills any missing top-level key from the template. It does not go deeper: each service fills its own nested fields on every access. A save with a higher version is refused by an older server.
- **Rules from the schema's own comment:** rename or change of meaning = bump `VERSION` and add a migration; adding a top-level field = no bump (a bump would break older builds, Nir's test place included). `sanitize()` turns NaN/inf into 0 and drops values a DataStore cannot keep.
- **Template fields** (`PlayerDataSchema.template()`), exact names: `LastClass`, `UnlockedClasses`, `Coins`, `Stage1Clears`, `ForgeLevel`, `ArmorLevel`, `NightmareClears`, `BestStage1Seconds`, `BestNightmareSeconds`, `Stage2Clears`, `BestStage2Seconds`, `Stage3Clears`, `BestStage3Seconds`, `Perks`, `Feats { Done, Count }`, `Quests { Day, Ids, Progress, Claimed }`, `Settings`, `TutorialStep`, `Items`, `Titles`, `Title`, `Resources`, `GatherTool`, `Level`, `Xp`, `SkillLoadout { V, ByClass }`, `Daily { LastDay, Streak }`, `Firsts`, `Pets`, `Pet`, `PetPity`, `HeroStats { Version, Spent, Respecs }`, `Gear { Owned, Equipped }`, `WildGear`, `WildTrophies`, `Story { Chapters, Seen, Steps, StepId, Progress }`, `Errands { Active, Progress, Done }`, `Discovery { Places, Secrets, Lore, Caches }`, `Collection { Found, Done }`, `WildBounty` (deliberately empty).
- **Tests:** `tests/specs/playerdata.spec.luau`; Studio save tests in `tests/studio/save-server-change/`. Real Roblox server-to-server save: NOT TESTED (checklist).

### 4.3 UI
All UI is built in code on the client (no `StarterGui` folder in the Rojo tree). Shared helpers: `UiKit.luau`, `ButtonFeel.luau`, numbers in `UiConfig.luau` and `IconConfig.luau`. Main screens and HUD modules in `src/client/`: `TitleScreen`, `CharacterSelect` + `ClassPreview`, `Tutorial`, `SkillBar`, `SkillLoadout`, `TouchControls`, `ControlsHints`, `SettingsPanel` + `Settings`, `StatsPanel`, `CoinCounter`, `GatherBag`, `XpBar`, `HealthBars`, `BossBar`, `WorldBossHud`, `StageHud`, `RunScreens`, `RunView`, `PortalCountdown`, `ReadyFeedback`, `PartyHud`, `Spectate`, `QuestTracker`, `DailyCard`, `Errands`, `BountyLine`, `Story`, `LegendsBook`, `WorldMap`, `TownMap`, `WorldDiscoveryUi`, `GearBag`, `GearPrompt`, `ForgeCard`, `ForgePrompt`, `ShopCard`, `FriendInvite`, `ComboCounter`, `DamageVignette`, `HudVisibility`, `StartOver`. What each does: section 3.4.

### 4.4 Economy and currencies
| Resource | Saved as | Earned from | Spent on |
|---|---|---|---|
| Coins | `Coins` | arena waves (`RewardConfig.CoinsPerWave`, 5 to 120 per wave; pays only the first clear in a run) + `StageClearBonus = 50`; open-world kills, camps, bounties, errands (20-60 per `game-now-v1.md`), chests, daily streak, quests, tutorial steps (`TutorialRewardService`); friend bonus +10% in the open world | Forge tracks (`HubConfig`, e.g. `LevelCosts = { 50, 100, 175, 275, 400 }` then endless "Mastery"), shop items and titles (`ShopConfig`), Armory (`GearConfig`), pet eggs (`PetConfig`), perks (`PerkConfig`), stat respec (`StatRespecCost` attribute), gather tool tiers (`GatherFunConfig`) |
| Wood, Stone | `Resources` | gathering trees and rocks (`GatherConfig`) | forge levels (`HubConfig.LevelMaterials`, e.g. `{ Wood = 5, Stone = 10 }` up to `{ Wood = 30, Stone = 60 }`), Armory, pet eggs, selling to the Timber Trader |
| Trophies (incl. Warden Heart) | `WildTrophies` | elites, world mini-boss, World Boss, all lore stones | Armory special gear (`GearConfig`) |
| XP / Level | `Xp`, `Level` | arena waves, kills, camps, gathering, quests, bounties | unlocks skills (Lv 5/15/30), stat points |
| Loot gear | `Gear`, `WildGear` | open-world drops (`GearLootConfig`) | worn, or melted for coins (per `game-now-v1.md`) |
| Shop consumables | `Items` | bought in town | used automatically mid-fight when health drops below a threshold (per `game-now-v1.md`) |

Real money: none. Every economy number in Nir's files is labelled a proposal; **no pacing data exists** (minutes per camp, time to level 5, hours to finish the story: Unknown).

### 4.5 Combat pipeline (server authoritative)
Client sends an intent (`AttackRequest` etc.) -> `AttackService` / `GuardService` / `ClassSkillService` validate cooldowns and state (`ActionState`) -> hits are found on the server with `HitQuery` / `QueryParams` -> `HealthService` applies damage through modifiers (guard, armour, crit, balance, newcomer floor) -> `CombatEvent "Hit"` goes to every client for feedback (`CombatFeedback`, `HitFeedback`, per-class FX). Creatures attack through the same path (`src/shared/Creatures/init.luau` builds their ActionDefs from `WaveConfig`). Projectiles: `ProjectileService`. Waves: `WaveDirector` + `CreatureService` + `ArenaService`.

### 4.6 Hero looks, animation, VFX, sound
- **Rigs:** `ModelSwapConfig.HeroVisuals` and `RiggedVisuals` are `true` for all five classes. Server `ModelSwap` puts a rigged visual model (`ServerStorage.Models.Characters.<Kit>Rig`) on the character; `BoneMount` and `ArmorMount` attach weapons and armour; client `CharacterAnimator` mirrors the stock R15 tracks onto it.
- **Armour:** `ArmorSetConfig.Worn = { Tank = "Voidwarden", Warrior = "Stormguard" }`; `BenchmarkWorn.Warrior = "Stormforged6"` under `BenchmarkLook`.
- **Run animation:** Nir's "Superhero run" (anim 616117076, PR #282) is kept for all heroes (Orel 12-08; Warrior keeps it, commit `9ab3540f`).
- **Per-class VFX modules:** Warrior `WarriorFX` (uses `WarriorRune`, `WarriorLayers`, `WarriorFlipbook`, `WarriorStorm`, `WarriorCamera`, `Storm/*`, `V6`); Tank `TankFX` -> `TankRune`; Archer `ArcherFX`; Mage `MageFX` (off), `MageSpellFX`; Assassin `AssassinFX` (off), `AssassinSmokeFX`. Which Warrior layers actually play for each move on main: not traced for this document (**Unknown** without reading `WarriorFX.luau` in full).
- **Sound:** `SoundFX`, `MusicDirector`, `WildSounds`, `TownAmbience`, `Footsteps`; ids in `AudioConfig`, `SoundConfig`, `CustomAudioIds`; provenance in `art/audio/**/AUDIO_SOURCES.md`. **Open:** 31 of Nir's sounds are not shared with Orel's universe, so they are silent in Orel's place (`GAME_RELEASE_CHECKLIST.md`, MAJOR, needs a Creator Hub permission by Orel and Nir). Whether this was fixed since 12-02: Unknown.

### 4.7 CI and places
- Workflows (`.github/workflows/`): `tests.yml` (Lune specs + `stylua --check src tests` on every push/PR); `checks.yml` (every PR: Selene, Rojo build, cloud test `tests/cloud/smoke.luau` via Luau Execution); `save-test-place.yml` (every push to main: build and SAVE into Nir's group test place, then smoke-test; publishes there only if the head commit message contains `[publish]` or on a manual run with `publish = true`; a manual run can target the real game, save only, PR #287); `publish-live.yml` (manual only, type `PUBLISH`, protected environment, its own key).
- **Places:** real game place `108001518232213` (universe `10776313596`), owned by the LegendsOn group (confirmed 12-09). Nir's group test place `76422502174850` (universe `10778958192`). LegendsOn group id `1009357979` (`src/shared/Config/StormAssets.luau:2`).
- Group assets do not load in a local `.rbxl` or in a place owned by another account unless Studio is signed in.

---

## 5. Key decisions, and code and naming conventions

### 5.1 Product decisions
| Decision | Who, when | Why / source |
|---|---|---|
| No outside players until Retention; open to 5 strangers on 2027-02-01 whatever the state | Orel, 12-02 | `docs/memos/first-outside-players.md` |
| No team deadlines; quality over dates; Orel and Nir set dates | Orel, 12-05 | project memory |
| Robux monetisation waits until players return on their own | 12-02 memo | same memo |
| Stage 1 must be beatable solo; stages 2+ need 2 players; on a mid-stage disconnect the fight continues unscaled | Orel 20.11, "to confirm with Nir" | `docs/concept/stage-access-rule.md`. **Nir's confirmation: Unknown** |
| Only Tank and Warrior must solo stage 1; the stage-1 boss takes a few tries; environment damage is not reduced by guard | project memory | design defaults |
| No jump | Nir, 30.11 | `game-now-v1.md` |
| All 88 visual picks final; kit size A (5 buttons); "Neon Toon" anime look for all classes; Warrior basic WB B; Archer special AR4 | Orel + Nir, 12-04 | `docs/concept/picks-final.md`; official picks page `https://claude.ai/artifact/EAH4J3ymXjXkCFYnwqcW9y` |
| Picks are ported 1:1, never "something like it" | Orel, 12-03 | project memory |
| VFX palette black, red, white, cyan, blue, purple; attacks = black core in a coloured rim | Orel, 12-03 | project memory |
| Animation: clip's first Hit marker = server windup ("plan d"); extra length after the hit; feet on the floor | Orel, 12-04 | `docs/concept/kit-timings-final.md`, `clip-hit-timing.md` |
| Reaper's Moon B08 = the visual quality floor; its LO-REAPER-21 "Contact" audio = the sound quality bar | Orel, 12-15 | project memory; `/mnt/project-files/Reapers-Moon-Contact.mp4` |
| Audio order: first native sfx-designer recordings, presets and project assets; ElevenLabs via Creative Claw only for a remaining gap, with Orel's yes per spend and per paid retry | Orel, 12-13 (LO-R03) | project memory (supersedes "ElevenLabs only" of 12-10) |
| No credits for 3D models (no Meshy/Tripo for new models) | Orel, 12-10 | project memory |
| Six purchased Creative Skills lead all creative work, full workflow (rig-animator, vfx-designer, sfx-designer, ui-designer, blender-3d-modeler, cutscene-designer); native skill preflight before planning | Orel, 12-09 and 12-13 | `docs/production/nova/policies/05*`, project memory |
| Every check happens in 3D in the real game (real hero rig, armour, weapon, VFX, sound, Studio Play) | Orel, 12-04 | `CLAUDE.md` rule 14 |
| Video format for Orel: hero left, labelled isolated effect layers right (the skill's own contact sheet), plus ordinary gameplay; no before/after | Orel, 12-09 | project memory; Master Rules §8 |

### 5.2 Engineering decisions
- Files are the single source of truth; game code is never edited inside Studio (`CLAUDE.md`).
- Numbers live in data modules (`src/shared/Config/<System>Config.luau`), one table per system, frozen with `table.freeze`; logic modules hold no tuning numbers.
- Server authoritative: never trust the client for damage, currency or progress; every remote validated.
- One remote owner (`Remotes.luau`), registry in `NetworkConfig`; remotes published last.
- Service start isolated by `pcall` + `ServiceState` (after a code review found one error stopped every save).
- Schema: add top-level fields without a version bump; bump only for rename/meaning change (see 4.2).
- `WildConfig.FirstRoomId = 100` boundary (see 3.3).
- New FX for a class ships behind `<Class>FXConfig.Enabled` and is turned on only after QUINN's gate.
- `[publish]` never in a commit message pushed to main by agents. Production publish needs Orel and Nir.

### 5.3 Code and naming conventions (as seen in the code)
- `--!strict` at the top of most modules (some VFX files use `--!nocheck`, e.g. `Storm/V6.luau`); typed function signatures; services via `game:GetService`; no globals.
- File names are PascalCase and match the module name. Server modules end in `Service` when they own a system (`ShopService`), `Builder` for weapon builders, `Props`/`Dressing` for world decoration. Client modules are named by what the player sees (`BossBar`, `GatherFx`). Data modules end in `Config`.
- Config tables: PascalCase keys (`MaxRequests`, `WindowSeconds`). Local variables camelCase. Constants UPPER_SNAKE (`MAX_DEPTH`, `KICK_MESSAGES`).
- Every file starts with a header comment saying what it does and who decided it (dates written like `12-05` or `3.12`, names like Orel, Nir, QUINN, DANA, and Nir's agents "Gauche", "Asta", "Magna", "Lucky", "Kat", "Finral").
- Ability ids: kit actions like `ClassWarriorSkyfall`, `ClassMageMeteor`; pick codes `WN1-6`, `WS1-3`, `WB`, `TN1-8`, `AR1-8`, `MG1-10`, `AS1-7`; creatures `W1`-`W30` (wave creature ids, e.g. W10 = stage-1 boss "Brute").
- Comments and commit messages in English. Player-facing text English. Concept docs and `docs/project-state.md` in Hebrew.
- Git: work on a branch, never commit to main directly except MAX's merges; StyLua + Selene clean before every commit; rollback with `git revert`, never reset; no `rm`, `git reset --hard`, `git clean -f`, `git branch -D`; nothing is deleted without Orel's yes.

### 5.4 Team and approvals
- **Orel's side** (`CLAUDE.md`): MAX coordinator (only role that talks to Orel, in short Hebrew; merges to main), DANA designer (no code), BOB builder (`src/`, `default.project.json`), QUINN QA (Studio MCP, never changes game code), ARI artist (Blender). One writer per file area; separate branches/worktrees; one `rojo serve` per place; one Studio MCP user and one Blender MCP user at a time.
- **Routing (12-13, LO-R01):** coordinator -> existing MAX thread -> only the needed existing specialists. ARI and QUINN run as Remote Control sessions on Orel's PC; the coordinator relays to them.
- **Approvals** (`docs/production/nova/policies/11_Security_and_Permissions.md`, Orel's grant of 2026-12-03): MAX may approve non-main pushes, READY or docs-only merges, main pushes (each saves the test place), group uploads, Rojo and Studio tests. Orel's explicit yes: any paid generation or credit spend (each retry too), purchases, place or group creation, data deletion, secrets, account-only actions. LIVE publish: Orel and Nir.
- Uploads only to the LegendsOn group with the group Open Cloud key (`ROBLOX_GROUP_API_KEY` env var on Orel's PC; never print it). Never use a skill's personal-account upload script.
- Never write `picks/orel` or `picks/nir`; never add items to the picks page unless Orel asks.
- To Orel: concise Hebrew, results first, no apologies; always disclose failures, risks and unverified assumptions. Every prompt to a session is a full English work order; never forward Orel's Hebrew.
- Nir's work reaches the team through Slack `#the_begining`; NOVA's plans through `#orel-nova`.

---

## 6. Open bugs and known issues
From the sources; "status" says what is proven.

| # | Issue | Severity | Status / source |
|---|---|---|---|
| 1 | 31 of Nir's sounds not shared with Orel's universe: silent in Orel's place | MAJOR | Open on 12-02 (`GAME_RELEASE_CHECKLIST.md`). Fixed since: Unknown |
| 2 | Archer can kill the stage-1 boss without danger (leaving the room boundary drops her as a target) | MAJOR | Both fixes are in the code on main: doorway pull-in and shutters (`WaveDirector`), and DANA's round-4 W10 `Ranged` poke (`MaxRange = 90`, `Damage = 5`, `Cooldown = 8`, `WaveConfig.luau` W10 block, "Orel yes"). A QUINN re-run of the archer test after both: Unknown |
| 3 | Warrior loses to the stage-3 boss in melee | Risk | From 12-04 notes; not re-measured. Hint `CreatureHints.W10` prepared |
| 4 | Stages 2-3 numbers never measured | Risk | `game-now-v1.md`; stages opened by PR #288 with W15 armour 0.85 -> 0.7. Balance: Unknown |
| 5 | Real iPhone: controls, combat, zone loading, FPS | NOT TESTED | `GAME_RELEASE_CHECKLIST.md`; perf worry from the 12-10 handoff: about 10.8k parts, 727 shadow casters, 78 lights in the world |
| 6 | Save across real Roblox servers; true concurrent session-lock | NOT TESTED | Passed only in simulation (QUINN `0fdac1a`) |
| 7 | Feat badges have `BadgeId = 0` (12 of 12) | Blocked on Orel | `FeatConfig.luau` |
| 8 | Default fog in Orel's place (a place setting, not code) | MINOR | `GAME_RELEASE_CHECKLIST.md` |
| 9 | A service that fails halfway keeps running half-built (handlers now refuse, but the service's other parts may still run) | Follow-up | Checklist "next"; partial fix via `ServiceState` |
| 10 | Server movement check (teleport to an NPC), check of Nir's models, meteors ignoring dodge | Follow-up | Checklist "next (not this week)" |
| 11 | `ModelInventory` covers only our 49 models; missing Nir models fall back quietly | Known gap | `docs/repo-map.md` |
| 12 | Newcomer health floor depends on `TutorialRewardService` starting last among player-damage modifiers | Fragile | `docs/repo-map.md` |
| 13 | Nested save fields are filled by each service, not by `migrate()` | Design risk | `PlayerDataSchema.luau` header |
| 14 | Class picker 3D preview shows the player's own R15 avatar, not the class hero body | Known (TODO) | `src/client/ClassPreview.luau:7` |
| 15 | Studio `screen_capture` in Play shows no PlayerGui/BillboardGui layers in this place | Test-tooling limit | `tests/studio/2026-12-10-warrior-aaa-ui-camera.md` |
| 16 | `docs/project-state.md` (last entry 4.12) and `GAME_RELEASE_CHECKLIST.md` (12-02) are stale | Docs | Trust git log, PRs and project memory over them |
| 17 | Warrior V6 armour only shows when `BenchmarkLook` is set | Unclear | Section 2.3; Unknown whether intended as the live look |

No open GitHub issues exist (checked via the API, 2026-12-19).

---

## 7. Prioritised TODO and the recommended next step

**Orel has not set the next task**, so this order is a proposal, built from the decisions and open items above:

1. **Ask Orel for the next direction** (via MAX, in short Hebrew). Fire Mage work and Crown of Ash are stopped by him; nothing may restart without his word.
2. **Confirm what live players see for the Warrior** (`BenchmarkLook` in the saved place, V6 vs Stormguard) and record Orel's verdict on V6 in game. Cheap, removes an Unknown.
3. **Close the stage-1 fairness loop** (the 12-16 "Playable" definition): both fixes are in code; re-run QUINN's doorway and archer-kite tests on current main to prove them.
4. **Real-phone test** with `tests/manual/iphone-checklist.md` on the test place (Orel's rule: Studio phone tier unless he says otherwise; report real-device rows as NOT TESTED until done).
5. **Sound sharing** of Nir's 31 audio ids (Orel and Nir in Creator Hub).
6. **Feat badges:** Orel creates 12 badges and gives the ids.
7. **Hero quality pass, one hero at a time**, only when Orel asks: Mage, Assassin, Archer to the Reaper's Moon B08 floor and the LO21 sound bar, with the six skills' full workflows; turn `MageFXConfig.Enabled` / `AssassinFXConfig.Enabled` on only after QUINN's gate. Then merge or close #177 (old VFX removal).
8. **Stages 2-3 balance** with two clients (QUINN), then the Progression milestone items (`first-outside-players.md`).
9. **Retention items:** analytics funnel and D1 measurement, daily reasons to return (much of the code exists; check `GameAnalytics`, `DailyService`, `QuestService`).
10. **Update stale docs:** `docs/project-state.md` (owned by MAX) and the release checklist.

**Recommended next step:** item 1, then item 2. Both are short, need no code change, and decide what the rest of the list is worth.

---

## 8. Tried and did not work (do not repeat)

**Creative / Fire Mage (all rejected by Orel; files and branches kept):**
- **Fire Mage V2** (12-11): rejected. Audit found only 3 skills used, no skill gates, QA, film or compare steps; wave, camera, grip and export were generic code. Lesson: every pass runs each skill's full gate pipeline against references.
- **Inferno Tsunami V4** rejected; **V5** (one C-shaped rolling wave) kept only as a structural checkpoint; **V6** (painted-flame particles) rejected as a regression (`art/fire-mage-combat`). **V7** (Blender Mantaflow sim -> flipbook atlases) was approved as a method on 12-12; V7 and **V8** hybrid prototypes exist on `art/fire-tsunami-v7-sim` and `art/fire-tsunami-v8-hybrid`. **Orel's verdict on V7/V8: Unknown** in the sources read.
- **Meteor V4** (aggregate rock + Mantaflow flipbooks, 12-13): rejected. Fire atlases looked like a smooth near-white ellipse and a cream column with straight domain-wall edges, flat from the side.
- **Dark Fire study** (12-13): rejected. Cause found by code diff: it shrank and dimmed the native Eclipse numbers and dropped its shock ring, embers, pillar, aftershock lights and screen layer. The unmodified native Eclipse impact matched the original frame for frame.
- **Eclipse Descent V1-V3** (pillar + lightning over Eclipse): rejected and frozen. Read as a glass tube with thin 2D lightning; the column was anchored above the landing point while the meteor arrived diagonally.
- **Crown of Ash C1-C4** (12-17 to 12-19): C1 thin finale, arrows never ignite; C2 "far from good"; C3 concept called mediocre; C4 "Reverse Rain" unreadable at gameplay zoom and over the particle budget (~830 vs 220). Stopped. Lesson recorded: Orel judges concept strength, not only polish; offer bold concepts, not technical fixes.
- **LO-ASTRAL-09** (five spells): stopped by Orel; rehearsal runs counted as unauthorised retries.
- **All-heroes rebuild** (12-09): stopped ("nothing is good"). The layer panel came from our own `grid.py` instead of vfx-designer's `film.py` / `shoot.py` / `qa.py` / `assemble.py`.
- **Tank "tuning pass"** when a rebuild was asked (12-09): rejected; never deliver a tuning when a rebuild with the skills is asked.
- **Reaper's Moon audio LO19** (measured spectral targets, silence gates): rejected as flat and thin. No arbitrary numeric audio targets; integrity checks only.
- **New 3D models with credits** (Meshy/Tripo): not allowed since 12-10. **EmberGen** ($525): declined by Orel.

**Technical:**
- The `qa.py` picture gate has a blind spot below about 3% effect coverage (saturation prints 0.00): never count that as a PASS.
- `sprites.py ink --library ...` deletes the kit's own ink sprites: import under a separate name.
- `TopbarEnabled = false` does not hide the Roblox menu button in captures: crop instead.
- Studio captures can show an account-name toast: crop before sharing.
- Running service starts unguarded: one error stopped all saving (fixed with `pcall` + `ServiceState`).
- Session-lock expiry 120/600 then 120/300 left too little margin (fixed to 60/300).
- A wave that timed out used to count as cleared and pay (fixed: timeout = run lost).
- Limiting the archer's arrows does not close the kite hole (`roadmap.md`).
- W19 reach 32 vs 26 made no measurable difference to an 18-34 kite (QUINN `d34a36f3`).
- The "find an item" errand bug: cause not proven; it did not reproduce after a Studio update (fixes `97d9527`, `4d5d82f` kept).
- Selene cannot run in the cloud container (API dump TLS); CI runs it on PRs.
- From cloud threads, staging files from Orel's PC is denied; route: the PC session pushes to a branch and the cloud thread pulls.
- Opening Studio with `open_application` misbehaves; relaunch with `RobloxStudioBeta.exe -task EditPlace -placeId 108001518232213 -universeId 10776313596`.
- Remote Control sessions cannot show approval cards, cannot kill processes or close Studio (auto mode).
- `git fetch` in research-only tasks is forbidden (it changed `FETCH_HEAD`); use `git ls-remote` and `git show`.
- Copying `MageRig.rbxmx` into the work area was blocked by a NOVA hook; Orel had to copy it.
- Phone tests via `save-test-place publish=true` are not to be used for routine tests (Orel 12-05: all tests on his PC in Studio).

---

## 9. Where to look

| Need | Go to |
|---|---|
| Where a system lives | `docs/repo-map.md`, then the Config + Service it names |
| A gameplay number | `src/shared/Config/<System>Config.luau` |
| The system-by-system tour (Hebrew, 12-02, partly outdated) | `docs/concept/game-now-v1.md` |
| Picks / approved looks | `docs/concept/picks-final.md`; picks page artifact |
| Rules for agents | `CLAUDE.md`; `docs/production/nova/` (Master Rules V3.1, policies 04-13) |
| Milestones and the outside-player decision | `docs/memos/first-outside-players.md` |
| QA tables | `docs/GAME_RELEASE_CHECKLIST.md`, `tests/studio/*`, `docs/qa/unify-1202.md` |
| Stage 2-3 creatures | `art/creatures/stage23/README.md` |
| Sound provenance | `art/audio/**/AUDIO_SOURCES.md` |
| CI | `.github/workflows/`, `tools/ci/`, `docs/ci-setup.md` |
| Nir onboarding | `docs/nir-start-here.md` |
| Videos, reports, work orders (not in git) | `/mnt/project-files/` (e.g. `crown-of-ash/`, `fire-mage-meteor-v4/`, `eclipse-descent/`, `native-baseline/`, `nova-policies/`) |
| The previous handoff (12-10) | `/mnt/project-files/handoff/LegendsON_handoff_2026-12-10.md` |

## 10. Biggest Unknowns (summary)
1. Orel's next task: not set.
2. Target audience and PvP: never decided in writing.
3. Whether live players see Warrior V6 (`BenchmarkLook` in the saved place) and Orel's final verdict on V6 in game.
4. Orel's verdict on Inferno Tsunami V7/V8.
5. Whether QUINN re-tested the archer-kite and doorway fixes (both are in the code).
6. Stages 2-3 balance; economy pacing; real-phone performance; real cross-server saves.
7. Whether Nir's 31 sounds were shared.
8. Which instances exist only in the place file (no full list).
9. Nir's confirmation of the stage-access rule.
