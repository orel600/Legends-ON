# Eclipse Descent v3: commands I ran and their exit codes

Commands ran in the scratch copy `C:/Orel claude/scratch/eclipse-descent-v3/vfx-designer` unless the path says
otherwise. The logs record each command line with `exit=` after it. **No log has a non-zero exit.**

## Integrity
| Step | Result |
|---|---|
| `sha256sum` over the original vfx-designer package (332 files), before | `logs/original_skill_sha256_before.txt` |
| the same, after all work | `logs/original_skill_sha256_after.txt`: identical |
| `diff -rq <original> <scratch>` | `logs/scratch_vs_original_diff.txt`: only `SpriteDataLibInkdescent*` and `viewport*.json` |

## Skill library import (`scripts/sprites.py`)
| # | Command | Exit | Note |
|---|---|---|---|
| 1 | `python scripts/sprites.py ink <scratch>/sprites_ordered --library bolts,bolt_forks,arcs,strike_sheet,beam_lightning,beam_helix,beam_flame,fire_column --luau` | 0 | the command as ordered. Preview `preview_ink.png` inspected. **Side effect F1:** it overwrote the kit's `SpriteDataLibInk*` (28 kit sprites) |
| 2 | `python scripts/sprites.py ink <scratch>/sprites_merged --library <kit's 28 + the 8> --luau` | 0 | to test a merge. Rejected: it changes `ink_fire_spike`, which the kit's aftershock uses. I restored the kit files byte for byte |
| 3 | `python scripts/sprites.py inkdescent <scratch>/sprites_build --library bolts,bolt_forks,arcs,strike_sheet,beam_lightning,beam_helix,beam_flame,fire_column --luau` | 0 | the build that is used. Sprite data equals run 1 (16/16 keys, `work/cmp_ink.py`). Loaded through `Sprites.get("inkdescent_<name>","ink","ramp")` |

Logs: `logs/import_ordered.txt`, `import_merged.txt`, `import_build.txt`.

## Bench and template daylight (`logs/bench.txt`, `logs/daylight.txt`: 49 commands each, all exit 0)
- `python scripts/tools/window.py show|max|size`, `python scripts/tools/rec.py calibrate`
- `python scripts/build.py --kit eclipse --film` (the kit as shipped)
- `python <outbox>/eclipse-adapt/adapter/install_adapter.py` (unchanged adapter), `python <outbox>/eclipse-descent/v3/layer/install_layer.py`
- `node scripts/studio.mjs stop|play|state|luau`, `python scripts/tools/film.py marker|camera`
- 12 × `python scripts/tools/shoot.py ...` (A1-A3 kit only, B1-B3 kit + layer, plus gameplay, rear and elevated for A and B), with 20 × `set_layer.py on|off` between them
- The runner stdout is in `logs/*_run_stdout.txt`

## Hero (in game: the real Fire Mage in the MeteorV4Game test copy; `logs/hero.txt`: 17, all exit 0)
- `node scripts/studio.mjs luau layer/hero_prep.luau Client` (hides HUD, QA clock 14:00)
- `layer/hero_take.sh hero|gameplay|side|rear|elevated` with the layer on; isolated passes `launch`, `eclipse`, `sky`, `pillar`, `bolts`, `collapse`; `A_gameplay`, `A_hero` with the layer off

## Post (`logs/post_run.txt`: 15 commands, all exit 0)
- 10 × `python layer/sbs.py <A take> <B take> ...` (the fixed sbs.py: contact detection, burned frame counters, full speed + 40 %)
- 2 × `layer/qa_phase.sh` (runs the skill's `qa.py motion`, `qa.py picture`, `qa.py compare` on bench/daylight/hero; thresholds unchanged; output in `qa/`)
- `python layer/assemble_hero.py <takes/hero>`, the hero left, labelled layers right
- 2 × `ffmpeg` (`hero_4angles.mp4`, `hero_gameplay_camera.mp4`)

## Contact frames
`python layer/discrepancy.py` on the A and B takes. Results are in `GATES.md` and `media/sync_*.txt`.
