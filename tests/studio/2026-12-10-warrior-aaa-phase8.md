# Warrior AAA, Phase 8: in-game integration test (2026-12-10)

Place: the art/warrior-aaa branch place in Studio Play (files synced from this branch).
Hero: the real Warrior (kit Warrior, Stormforged armour, Stormrend sword), god mode, TrainingDummy.
Driven by the server debug harness (`/dbg wfx combo|special|charge|parry|guard|blocked`,
`/dbg skill set 1 ...`, `/dbg skill use 1|2`). Workspace attribute `StormDebug = true` prints every
phase and marker WarriorStorm sees.

## Assets

| Check | Result |
|---|---|
| 26 sprite textures + 48 sound takes preload in the client (ContentProvider) | PASS (74 ok, 0 failed) |
| 17 meshes load through CreateMeshPartAsync (chips, shards, field blade, light sword, crescent) | PASS (chips and shards seen in WarriorStormFx) |
| `[Storm] ready` printed (sprites prepared) | PASS (5.9 to 13.9 s after join) |

## Moves (each: fires on its clip markers, its own sound, effects in WarriorStormFx)

| Move | Markers / phases seen | Sound | Result |
|---|---|---|---|
| Z Basic Combo 1-3 + finisher | WarriorCombo1 0.00, Combo2 0.40, Combo3 0.80; finisher chips x8 | warrior-z-combo (3 takes rotate) | PASS |
| X Piercing Lunge | WarriorSpecial phase 1, impact + chips | warrior-x-lunge | PASS |
| C Charge Spin (hold + release) | crackle at full, rune + gather while held; release burst + chips | warrior-c-charge, warrior-c-release | PASS |
| V Whirlwind | Windup 0.033, Hit 0.133, Swing 0.133, Swing 0.358, Pulse 0.370 | warrior-v-whirlwind | PASS |
| B Battle Cry | Windup 0.033, Hit 0.233 | warrior-b-battlecry | PASS |
| G Skyfall Blade | Windup 0.033, Swing 0.533, Hit 0.600; StormDim on the caster's screen only | warrior-g-skyfall | PASS (server: damage 42, unchanged path) |
| F Parry | onParried -> crescent, impact, rune, kick | warrior-f-parry | PASS (33 effect parts) |
| Guard (hold) | crackle rises to 0.6 while guarding, small rune | warrior-guard | PASS |
| Blocked hit | small ray star + chips at the hit, light kick | warrior-block | PASS |

## Nothing old left on the Warrior's moves

Watched every part, emitter, beam, highlight and sound added to the workspace during all moves above.

| Check | Before fix | After fix |
|---|---|---|
| Sword rest emitters (VFXSparks / VFXHaze / VFXEmbers) and rest light | red #B0122A / #FF1A2E | cyan + steel (Rest.StormTints, Rest.StormLightColor) PASS |
| VFX library EnergyImpact on Skyfall (Benchmark B binding, BenchmarkLook on in this place) | 70 beams, rings, ground crack, HeavyImpact sound | skipped for the Warrior while Storm is on (Bindings.luau) PASS |
| Old WN5 guard glow / outline and WRGuard sound | WarriorRuneFX rune + outline + beam | Storm guard / block only PASS |
| Anything outside WarriorStormFx during the 8 moves | see above | only ContactShadows (unrelated, the world) PASS |
| Client errors during the run | none from our code (one place asset id 203785492, not ours) | PASS |

## Not changed (verified by reading the diff)

- No damage, range, hitbox, cooldown, attack speed, timing or movement number. The server log shows the
  same damage path (Skyfall 32 -> 42 classSkills modifier, as before).
- Other classes: every new branch is gated on the Warrior kit / class and `WarriorFXConfig.Storm`.
  The library Bindings change skips only `Class == "Warrior"` entries. TankFX, ArcherFX, MageFX,
  AssassinFX untouched.
- The W10 brute benchmark: untouched. BenchmarkLookConfig and the Benchmark B binding data are untouched;
  the binding is only not played over the Warrior while Storm is on.

## Not tested here

- Two players (another client watching the Warrior): effects are client-side per attacker with the same
  code path (`near` + DRAW_DISTANCE 160), not filmed with two clients yet.
- A phone device: not run in the Device Simulator in this pass.
- A published game with "Allow Mesh / Image APIs" off: the crescent's baked mesh would be skipped
  (the sprite strokes still draw).
- Warrior footsteps / landing / dodge layers: the shared Footsteps system plays for every class; it was
  left untouched so no other class changes. The Warrior has no dodge action.

## Rollback

`WarriorFXConfig.Storm = false` returns every Warrior move, the sword rest look, guard and the Skyfall
library binding to exactly the previous behaviour. Or `git revert` the Phase 8 commit.

## Moon Animator 2 check (2026-12-10, WarriorAAAAnimBaseplate)

- Moon Animator 2 lists all 25 WAAA clips on an R15 copy of the hero rig (25 rig animations, 4606 keyframes, 286 poses).
- Importing `WAAA_Skyfall` as pushed brings in its events (Windup/Hit markers) but no joint keys: the clips use
  the new avatar-joint pose tree (`RootPart > Root > HumanoidRootNode > LowerTorso ...`), which Moon does not map.
- A copy with the classic root (`HumanoidRootPart > LowerTorso ...`, same poses) imports fully: 375 keyframes
  on every joint plus the events, editable on the timeline. Screenshots:
  `creative-work/warrior-aaa/film8/evidence/moon2_25clips.png`, `moon2_skyfall_loaded.png`.
- So polishing a clip in Moon means: rename the root pose to `HumanoidRootPart` on a copy, edit in Moon,
  export, and put the root tree back before pushing. The game clips themselves are unchanged.
