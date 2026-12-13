# COMMANDS: Eclipse adaptation test (2026-12-13, Orel's PC)

Skill: original `%USERPROFILE%\.claude\skills\vfx-designer` (read only). Working copy: `C:\Orel claude\scratch\eclipse-adapt-2026-12-13\vfx-designer`
(cwd for the skill's commands). Full stdout of each run: `logs/` and `qa/`. Raw takes (raw RGB, full, trimmed): `scratch\eclipse-adapt-2026-12-13\takes\`.
Studios open: MeteorV4Game.rbxl (not touched), Place2 (the existing disposable Baseplate-template place, benchmark), Place1 (a NEW Baseplate
template, Studio MCP `open_place` template 95206881 in a third Studio I started; daylight). No place was saved.

## 0. Integrity
| # | command | exit |
|---|---|---|
| 1 | `find . -type f \| sort \| xargs sha256sum` in the original skill -> `logs/original_skill_sha256_before.txt` (332 files) | 0 |
| 2 | compare with the 12-13 baseline hash list | 0 (identical) |
| 3 | `cp -r` original -> working copy | 0 |
| end | same hash -> `logs/original_skill_sha256_after.txt`; `diff before after` | 0 (identical) |
| end | `diff -rq original copy` | only rec.py's calibration files `tools/viewport.json`, `tools/viewport_Place2.json` |

## 1. Benchmark phase, take 1 (Place2, dusk, screen layer on). `adapter/run_phase.sh Place2 bench on` -> `logs/bench_take1.txt`
| # | command | exit |
|---|---|---|
| 1 | `node scripts/studio.mjs stop` | 0 |
| 2 | `STUDIO_NAME=Place2 python scripts/build.py --kit eclipse --film` | 0 |
| 3 | `python adapter/install_adapter.py <copy> --screen on` | 0 |
| 4-10 | `window.py show`, `studio.mjs play` (+14 s), `studio.mjs state`, `window.py size 2200 1340` (-> 1940x1100), `film.py marker`, `rec.py calibrate` (1593x832), `film.py camera eclipse` | 0 each |
| 11 | `python scripts/tools/shoot.py V 6.5 takes/bench/A --times ...` (A: the kit's own Eclipse V) | 0 |
| 12 | `python scripts/tools/shoot.py B 6.5 takes/bench/B --times ...` (B: the adapter, cue B) | 0 |
| 13 | `node scripts/studio.mjs luau work/attrs.luau Client` -> EA_Ground (0,0,-34), A contact 2.350 s, B 2.365 s | 0 |
| 14-15 | `studio.mjs stop`, `window.py max` | 0 |
| qa | `qa.py motion` A FAIL(1) / B FAIL(1); `picture` A/B FAIL(1); `picture --at` on B/W and first colour frames; -> `qa/qa_bench_take1.txt` | see file |
| find | `python adapter/align.py`, frame strip: A 3 B/W frames, B 4 | 0 |
Diagnosis: Body.play beats run on PreSimulation, the take-1 adapter on RenderStepped (Fx.run). Kept as `adapter/*.take1.*`.

## 2. Benchmark phase, take 2 = the one re-film (adapter on Body.play's clock). `run_phase.sh Place2 bench on` -> `logs/bench.txt`
Same 15 commands, all exit 0. Attributes: EA_Ground (0,0,-34), A contact 2.334 s, B 2.350 s after the cue, B screen layer on.
| # | command | exit |
|---|---|---|
| p | probe, no filming: `studio.mjs play`; `studio.mjs luau work/inkprobe.luau Client` (3 cues V, 3 cues B); `studio.mjs stop` -> `qa/inkprobe.txt` | 0 |
| i | `python adapter/inkframes.py takes/bench/{A/V,B/B}.mp4` (+ take 1) -> `qa/inkframes_bench.txt` | 0 |
| q1 | `python scripts/tools/qa.py motion takes/bench/A/V.mp4 --until 6.5` | 0 (WARN) |
| q2 | `python scripts/tools/qa.py motion takes/bench/B/B.mp4 --until 6.5` | 1 (FAIL) |
| q3 | `qa.py picture takes/bench/A/V.mp4` | 1 |
| q4 | `qa.py picture takes/bench/B/B.mp4` | 1 |
| q5 | `qa.py picture takes/bench/A/V.mp4 --at 2.6083` (A's designed B/W frame, the last of 3) | 1 |
| q6 | `qa.py picture takes/bench/B/B.mp4 --at 2.625` (B's B/W frame #3) | 1 |
| q7 | `qa.py picture takes/bench/B/B.mp4 --at 2.6417` (B's designed B/W frame, the last of 4) | 1 |
| q8 | `qa.py picture takes/bench/A/V.mp4 --at 2.625` (A's first colour frame) | 1 |
| q9 | `qa.py picture takes/bench/B/B.mp4 --at 2.6583` (B's first colour frame) | 0 (PASS) |
| q10 | `qa.py compare A B --align peak --times=-0.1,...,3.5 --out takes/bench/compare_A_vs_B_peak.jpg` | 0 |

## 3. Daylight phase (Place1 = fresh Baseplate template, its own lighting). `run_phase.sh Place1 daylight off --no-lighting` -> `logs/daylight.txt`
| # | command | exit |
|---|---|---|
| a | `Start-Process RobloxStudioBeta.exe` (a third Studio, start page) | 0 |
| b | Studio MCP `list_place templates` -> Baseplate 95206881; `open_place 95206881` -> Place1 | ok |
| c | `studio.mjs luau work/lightprobe.luau Edit` before build: ClockTime 14.5, Brightness 3, Exposure 0, Ambient/OutdoorAmbient 70,70,70, GlobalShadows, Sky/SunRays/Atmosphere/Bloom/DepthOfField, no ColorCorrection | 0 |
| 1 | `STUDIO_NAME=Place1 python scripts/build.py --kit eclipse --film --no-lighting` (output has no "Lighting" line) | 0 |
| 2 | `python adapter/install_adapter.py <copy> --screen off` (kit ScreenFxNearby=false: no dim, no ink frames, no shake, no FOV, sky sun kept, for A and B) | 0 |
| 3-9 | window/play/state/size/marker/calibrate/`film.py camera eclipse` | 0 each |
| 10 | `shoot.py V 6.5 takes/daylight/A ...` | 0 |
| 11 | `shoot.py B 6.5 takes/daylight/B ...` | 0 |
| 12 | attrs: EA_Ground (0,0,-34), A 2.334 s, B 2.350 s, B screen false, ClockTime 14.50, Brightness 3.00 | 0 |
| 13-14 | `studio.mjs stop`, `window.py max` | 0 |
| d | lightprobe after the takes: identical to (c) | 0 |
| q1 | `qa.py motion takes/daylight/A/V.mp4 --until 6.5` | 0 (PASS) |
| q2 | `qa.py motion takes/daylight/B/B.mp4 --until 6.5` | 1 |
| q3/q4 | `qa.py picture` A / B | 1 / 1 |
| q5/q6 | `qa.py picture --hue 0,75` A / B (each at its own peak) | 1 / 1 |
| q7/q8 | `qa.py picture --hue 0,75 --at` contact +3 f: A 2.2917, B 0.3083 | 1 / 1 |
| q9/q10 | `qa.py picture --hue 0,75 --at` contact +8 f: A 2.375, B 0.3917 | 1 / 1 |
| q11 | `qa.py compare A B --align peak --times=... --out takes/daylight/compare_A_vs_B_peak.jpg` | 0 |

## 4. Media (ours: ffmpeg + PIL)
| # | command | exit |
|---|---|---|
| 1 | `python adapter/inkframes.py takes/*/{A/V,B/B}_full.mp4 --from 2.5` -> contact frames bench A 222 / B 221, daylight 217 / 218 | 0 |
| 2 | `python adapter/make_media.py takes/bench/A/V_full.mp4 222 takes/bench/B/B_full.mp4 221 media bench` | 0 |
| 3 | `python adapter/make_media.py takes/daylight/A/V_full.mp4 217 ... 218 media daylight`, then re-run with A 218 (the first grid showed A one frame early) | 0, 0 |
Outputs: `media/sbs_{bench,daylight}_fullspeed.mp4` (1920x540, 60 fps, H.264 yuv420p, 7 s, contact at 2.4 s), `media/sbs_*_slow40.mp4` (0.4x),
`media/crops_*/contact_plus_NNNf.jpg` and `media/crops_*_grid.jpg`, `media/takes/*.mp4` (the shoot.py clips qa.py measured).
