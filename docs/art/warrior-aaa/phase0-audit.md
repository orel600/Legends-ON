# Warrior AAA overhaul: Phase 0 baseline audit and production plan (2026-12-10)

Brief: Orel 2026-12-09 "Warrior complete AAA production overhaul" (Warrior only, Phases 0-8, stop after Warrior).
Branch: `art/warrior-aaa` (= `art/warrior-overhaul` 65bda481 + main 611a874d, merge e8efa901).

## Baseline protection (done before any change)

| Checkpoint | What | Rollback |
|---|---|---|
| tag `baseline/warrior-aaa-main-20261210` | main 611a874d, pushed | `git revert` the overhaul merge on main |
| tag `baseline/warrior-aaa-overhaul-20261210` | prior Warrior work 65bda481, pushed | branch from the tag |
| `creative-work/warrior-aaa/phase0/regression_dump.luau` | runtime JSON of every protected gameplay config | rerun on the final build, diff |
| `creative-work/warrior-aaa/phase0/before_ingame_town.jpg` | in-game "before" (branch place, plain-R15 fallback look) | evidence |
| Asset ids | every replaced id is kept as `*_legacy` beside the new one in config / `art/import/*.json` | flip the config key back |

All skill output lives in `C:\Orel claude\creative-work\warrior-aaa\` until it is ported to the branch.

## 1. Character and 3D

| Item | Current state | Finding |
|---|---|---|
| Body rig | `SwordFighterRig` (R15 skinned, 155 desc.), benchmark `SwordFighterRigBenchA` (89193685781668), scale 1.25 | Two rigs; body texture 102581475753788 |
| Armour (live) | `Stormguard` v1: 18 baked pieces, one shared palette texture 120662686962216 | Flat palette look, the C1-C6 issues in character-audit.md (stacked pauldrons, 4 hue families) |
| Armour (benchmark only) | `StormguardV2`: 11 meshes + ColorMap 105357154172100 + EmissiveMask 113180262057439 | Only visible with BenchmarkLook; not the live Warrior |
| Greatsword | NONE as a mesh. `Stormrend` = procedural Parts (StormrendBuilder) with rbxasset textures | Biggest 3D gap: no real modelled greatsword |
| Surface / rim | HeroSurfaceConfig + HeroRimConfig forced on only under BenchmarkLook | Live Warrior gets neither |
| Fallback | `KitVisuals.attachWarrior`: grey part-sword when rigs don't load (local file places) | Seen in the branch place screenshot |
| Load problems | group assets don't load in local .rbxl files; Validator: SwordFighter pivot 2.75 above feet | Test in the group test place |

## 2. Animation

| State | Warrior clip | Gap |
|---|---|---|
| Idle | Warrior_Idle 82191681998588 | redo with breathing + weight shift |
| Walk / jump / fall / land / climb | stock R15 Animate | NO Warrior clip |
| Run | Warrior_Run exists but the shared RunClip 616117076 overrides it | NO Warrior run in game |
| Sprint / accel / decel / turn / directional | none | NO clips |
| Dodge / hit react / stagger / knockback / death / recovery | none | NO clips (presentation only, on existing states) |
| Guard / Parry | Guard_Raise/Loop, Parry phases (Parry_Full has no uploaded id) | redo + upload |
| Combo 1-3 (Basic + Finisher) | Warrior_WB 75224453685148 cut at precomputed marker times | excluded from the last rebuild; redo |
| Lunge (WN4) / Charge spin / WS1-3 | v2 phase clips, `Hit` marker | redo with full anticipation/strike/follow-through |

Markers: `Hit` via GetMarkerReachedSignal for non-combo moves; combo uses precomputed times. Rune sub-beats are `task.delay` offsets (to move onto markers in Phase 7).

## 3. Combat (protected numbers, from runtime dump)

| Move | Action id | Protected values |
|---|---|---|
| Basic Combo (Three) | WarriorCombo1..3 | Dmg 10/10/16, Width 4/4/6, Range 8, Height 5, Windup .15/.15/.25, Recovery .15/.15/.2, Active .1, Window .6 |
| Finisher | combo step 3 | Stagger 1 s, StaggerConvert 2 s |
| Charge spin | WarriorCharge | Dmg 30, Radius 7, Charge .8, Windup .1, Rec .5, Cd 1 |
| WN4 Piercing Lunge | WarriorSpecial | Dmg 20, Dist 14, Seconds .25, PathWidth 5, Rec .3, Cd 8 |
| Guard (Partial) | - | x0.5 dmg, x0.5 move, arc 140, raise .15, parry .2, stun 1, knockback 4/.2 |
| WS1 Whirlwind | ClassWarriorWhirl | Dmg 7, Sphere 9, Windup .12, Active .5, Rec .25, Cd 8, move x.55, 2 pulses/.22, heal 2 (cap 24) |
| WS2 Battle Cry | ClassWarriorCry | Windup .2, Active .05, Rec .25, Cd 16, buff x1.3 6 s (+.4/hit, max 10), radius 10, stagger .5 |
| WS3 Skyfall Blade | ClassWarriorSkyfall | Dmg 32, AreaBox 14x10x14, Range 22, Windup .6, Rec .4, Cd 16, Leap 22/9/.5, LockOn, stagger .6, execute x2 <30% |
| Movement | WarriorKitConfig | WalkSpeedMultiplier 1, MaxHealth 120 |

Regression rule: these files get zero diff on gameplay keys: CombatConfig, WarriorKitConfig, ClassSkillConfig, BalanceConfig, ControlsConfig, WeaponSkillConfig, CritConfig, StatsConfig, GearConfig, Kits/Warrior.luau, AttackService, ClassSkillService, GuardService, MovementService.

## 4. VFX (live path)

WarriorFX (UseNew) -> WarriorRune owns Charge, Special, WS1-3; WarriorFlipbook owns the combo (WB sheets); WarriorRestFX the rest glow; WarriorLayers dormant; Library EnergyImpact only under BenchmarkLook. Trigger: `CombatEvent` remote (AttackStarted / Hit / Guarded / Parried) + clip phase/`Hit` marker. Problems to fix: combo not rebuilt; rune meshes/textures borrowed from the Tank set; sub-beats on task.delay; red Battle Cry rings break the cyan palette; ColorCorrection invert frames read as blowout.

## 5. SFX

Rune beats: WR* realistic v3, 3 variants, Attachment in Terrain at hit/root pos, InverseTapered 8/90, vol 0.6 x key, ±6% pitch, max 14 live, no SoundGroup. Combo: WBWindup/WBHit only (2 sounds for 3 swings). Gaps: no footsteps/armour/locomotion foley, no SoundGroup/mix bus, combo thin.

## 6. UI and camera

No Warrior-specific HUD (SkillBar/ComboCounter generic). Camera: shared CameraShake/HitStop (HitFeedback) + Warrior RenderStep jitter and ColorCorrection pulses inside WarriorRune. No FOV work.

## 7. Dependency map (shared systems and how the Warrior stays isolated)

| Shared module | Warrior hook | Isolation plan |
|---|---|---|
| CharacterAnimator / AnimationConfig | `Kits.Warrior` table, v2 ids | new clips only under `Kits.Warrior`; Warrior-only RunClip override guarded by `kit == "Warrior"` |
| ModelSwapConfig / ArmorSetConfig / ArmorMount | Warrior entries | new Warrior set + sword as new keys; old keys kept `_legacy` |
| HitFeedback / CameraConfig | shared shake/hitstop | Warrior camera cues in a new Warrior-only module; shared values untouched |
| VFXLibraryConfig | reads WarriorFXConfig ids | keep the ids it reads valid |
| WarriorRune -> Tank meshes | borrowed TankFXConfig ids | Warrior gets its own meshes; Tank files untouched |
| StormrendFX.hitStop | used by every class | not modified |
| Benchmark (BenchmarkLook, Skyfall EnergyImpact) / W10 | Warrior benchmark binding | not modified |

## 8. Production plan

| Phase | Skill (invoked) | Output |
|---|---|---|
| 1 3D | blender-3d-modeler | new armour set (dark forged steel / charcoal, cyan-ice seams, indigo shadows), real Greatsword mesh, VFX geometry (slash arcs, thrust, rune rings, shatter chunks), textures + maps, renders, group upload |
| 2 Animation | rig-animator (+ Moon Animator 2) | full locomotion, defence/reaction set, 6 combat moves with anticipation/strike/follow-through and Prep/Hit/Recover markers, same hit-frame timing |
| 3 VFX | vfx-designer | per-move effect plan + build, layer previews (skill shoot/film/qa/assemble), manifest |
| 4 SFX | sfx-designer | per-move layered sound plan, foley, spatial settings, mix bus, manifest |
| 5 UI | ui-designer | Warrior skill/cooldown/combo/parry feedback (no number change) |
| 6 Camera | cutscene-designer | Warrior-only shake/FOV/impact framing; hit-stop only if presentation-only |
| 7 Sync | MAX | event map per move on clip markers |
| 8 Integration | MAX + team | group test place, PC + phone, perf, regression diff, evidence |

Credits: none planned (free libraries + skills). Any paid generation goes to Orel first with an estimate.
