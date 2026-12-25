# Warrior AAA phases 5-6: hit text and camera, in-game check (2026-12-10)

Place: WarriorAAA_branch.rbxl, synced from art/warrior-aaa (every client/shared/server module compared by source; 6 stale modules re-synced). Hero: Warrior kit, Stormforged armour, harness `/dbg wfx combo|special|charge`, `/dbg skill use 1|2` (Skyfall, Whirlwind) on TrainingDummy, `/dbg god`.

## Phase 5 (ui-designer): WarriorHitText

| Move | Text seen | Word | PASS |
|---|---|---|---|
| Combo hit 1, 2 | 10, 10 (cyan, plain tag) | none | PASS |
| Combo finisher | 16 (ice, tilted) | BREAK | PASS |
| Piercing Lunge | 20 | PIERCE | PASS |
| Charge Spin | 30 | SPIN | PASS |
| Skyfall | 32 | SKYFALL (was stamped twice on one frame: fixed with WordRepeatSeconds 0.8) | PASS after fix |
| Whirlwind (8 ticks) | 7 x8 | WHIRLWIND on every tick: fixed, the word now stamps once per 0.8 s | PASS after fix |
| Other classes / damage taken | CombatFeedback number unchanged (code path untouched unless WarriorFX.owns) | - | PASS (by code) |

NOT TESTED: a still picture of the text. Studio screen_capture in Play shows no PlayerGui/BillboardGui layers in this place, and raising the Studio window for a desktop grab is blocked by the desktop policy. The text goes into the phase 8 film.

## Phase 6 (cutscene-designer): WarriorCamera kicks

Camera roll and pitch sampled every frame (RenderStepped), max |roll| per 0.1 s:

| Beat | Measured | Pick 9A | PASS |
|---|---|---|---|
| Combo hits 1-2 | roll 0.11-0.17 deg, no lens | small knock | PASS |
| Finisher | roll 2.1 deg, pitch dip 2.8 deg, lens punch, client hit-stop | strong + hit-stop | PASS |
| Lunge, Spin | roll 0.9-1.0 deg | strong | PASS |
| Skyfall | pitch tips up 8 deg over 0.45 s (look at the sword of light), then the drop kick (roll 0.8, pitch dip) | cut-in beat + strong | PASS |
| Whirlwind waves | roll 1.0-1.2 deg, one kick per wave (multi-target de-dup) | strong | PASS |
| FOV after all moves | 70.0 (start 70.0) | no drift | PASS after fix |

Bug found and fixed: the first build wrote FieldOfView as a delta while WarriorFX's lens punch writes it absolute; the camera drifted to 66.6 deg. WarriorCamera now never writes FieldOfView (lens = a dolly along the view).
Library-bound skills (Skyfall, Whirlwind) play no WarriorFX impact, so the kick now fires from HitFeedback at the blade's impact for the local Warrior's own hits; WarriorFX kicks only for other Warriors' blows near you.
Rollback: WarriorFXConfig.Kicks = false restores the old noise shake and hit-stop on every hit.
Save touched: the test switched the class to Warrior and back to Tank (Class = Tank at stop).
