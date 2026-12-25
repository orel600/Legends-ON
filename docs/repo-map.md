# Repo map

One line per area: where it lives and who owns it. MAX keeps this true after every merge.

| Path | What | Owner |
| --- | --- | --- |
| `src/server/` | Server scripts -> ServerScriptService.Server | BOB |
| `src/client/` | Client scripts -> StarterPlayer.StarterPlayerScripts.Client | BOB |
| `src/shared/` | Shared modules and data tables -> ReplicatedStorage.Shared | BOB |
| `default.project.json` | Rojo tree mapping | BOB |
| `art/` | Blender source files (.blend) | ARI |
| `assets/` | Exported .glb / .fbx ready for Studio import | ARI |
| `art-inbox/` | NOVA deliveries, private, untracked (ignored in .gitignore) | ARI |
| `docs/concept/` | Hebrew concept docs | DANA |
| `docs/nir-start-here.md` | Nir's onboarding: what to read, tool setup prompt | MAX |
| `tests/`, `tools/`, `docs/qa/` | Test and audit scripts, QA reports | QUINN |
| `docs/project-state.md`, `roadmap.md`, `docs/repo-map.md` | Team memory, plan, this map | MAX |
| `CLAUDE.md`, `.claude/team/`, `team.ps1` | Team instructions and launcher | MAX |
| `docs/production/nova/` | NOVA Master Rules V3.1 + policies 04-13 (canonical; sync procedure in its README) | MAX |
| `rokit.toml`, `stylua.toml`, `selene.toml`, `.vscode/` | Toolchain and editor config | MAX (change only with Orel's yes) |

## System map (code relationships + the decision behind each)

Read the row before changing a system; update the row and `docs/project-state.md` after.

| System | Code (data -> logic) | Depends on / feeds | Decision source |
| --- | --- | --- | --- |
| Rigged characters | `ModelSwapConfig` (RiggedVisuals, RiggedModelNames, RiggedGrip) -> server ModelSwap + `BoneMount`; client `CharacterAnimator` (mirrors stock R15 tracks), `RigGripFollow` (dormant) | Templates `ServerStorage.Models.Characters.<Kit>Rig`; KitVisuals weapons ride hand/torso Bones | Orel 17.11 "yes for all 5"; docs/tech/rigged-visuals.md |
| Weapons on rigs | `ModelSwapConfig.WeaponAttach` (RiggedOffset for tank maces) -> KitVisuals | Hidden R15 UpperTorso frame; maces must clear armour | QUINN measurements 17.11 |
| Armour sets | `ArmorSetConfig` (Sets.Claude, Worn.<Kit>) -> server ArmorMount; client `ArmorCapFollow` | Templates `ServerStorage.Models.ArmorSets.<Set>` in rig space; rest pose computed at spawn (no stored offsets) | Orel 17.11: original body + reusable overlays; "Legs" = one swap unit |
| Combat VFX | `src/shared/VFX/CombatKit.model.json` (authored in VFX Studio) -> `CombatVFXConfig`, `StormrendConfig` -> CombatVFX, StormrendFX | Code never sets emitter look; colours only via authoring kit (Properties, Orel-approved) | Orel: VFX Studio only for effects |
| Rooms look | `RoomLookConfig` + `ArenaConfig` -> ArenaService.applyRoomLook / props | `ServerStorage.Models.Props.DeadTree`; clearSpot keeps fight area, spawns, stairs clear | docs/concept/rooms-upgrade-prep.md; Orel: all rooms, jumps = shortcuts |
| Waves / creatures | `WaveConfig` -> WaveDirector, CreatureService (stuck rule: out of range only) | Room per wave; creature roles/guard | docs/concept stage docs |
| Mage Collapse | `MageKitConfig.Collapse` -> MageService | CoopService shatter; ignoresGuard on the ring | docs/concept/mage-signature-v1.md |

## Hidden couplings (BOB audit, 2.12.2026)

- **Damage modifier order:** HealthService runs damage modifiers in registration order (HealthService.luau:304-306), i.e. the order of start() calls in server/init.server. The last player-damage modifier wins. Today that is TutorialRewardService "newcomer" (init.server.luau:180), which is the only reason the new-player min-health floor holds. A player-damage modifier started after it silently breaks the floor.
- **Arena/wild room boundary:** WildConfig.FirstRoomId = 100; camps 101-110, world mini-boss 130. Some files test arena as room <= FirstRoomId (GearService.luau:763, GearLootService.luau:103, CreatureTelegraphs.luau:90), others test wild as room >= FirstRoomId (KillJuiceConfig.luau:12, HitReactService.luau:141). Never give a region id exactly 100.
- **Model inventory scope:** ModelInventory covers our 49 models only (creatures, characters, weapons, arrow, armour, dead tree). Nir's gear, gather props, pets, zone monsters and Keeper looks each fall back quietly and are not checked. Extension is scheduled work, not a tidy-up.
