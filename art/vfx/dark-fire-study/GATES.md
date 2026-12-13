# Dark Fire study: gates and step log (2026-12-13)

Scope: ONE isolated study (one dark-fire meteor, descent + impact), made in the native vfx-designer workflow. Not Meteor
V5, not a barrage. No credits, no audio, no uploads, nothing published, no Legends ON gameplay or repo source changes.
Work order: coordinator brief of 2026-12-13 08:07 UTC (citing Orel's 07:48 order). Orel's own message reaching this PC was
the 12-12 23:24 hybrid-method approval for one meteor.
Status values: PASS / FAIL / WARN / NOT DONE / NOT USED. Thresholds in qa.py were not moved.

## 0. Setup
| step | native command / file | result |
|---|---|---|
| scratch copy of the skill | `cp -r %USERPROFILE%\.claude\skills\vfx-designer scratch\dark-fire-study-2026-12-13\vfx-designer` | done |
| original untouched | SHA-256 of all 332 files before/after (`logs/original_skill_sha256_*.txt`) | IDENTICAL, PASS |
| benchmark place | the skill's own place from the baseline run 2 (Studio "Baseplate" template, "Place2", unsaved, disposable) | used |
| game place | `creative-work/fire-mage/meteor-v4/MeteorV4Game.rbxl` (local test copy, Stage1Arena) | used, not saved |

## 1. Reference study and move sheet
| step | file | result |
|---|---|---|
| refs 060 / 067 / 068 at native size (390x224), magnified crops + Eclipse baseline frames | `sheets/reference_study_sheet.jpg` (made with `work/ref_sheet.py`, a PIL crop: crop.js is for browser video, these are stills) | done |
| tone of the refs | `qa.py picture refNNN.png --hue 0,75` (numbers in the move sheet) | done |
| move sheet in the skill's format (study, idea sentence, three ideas, colour meaning, beats with times, layers, detail inventory of 27 rows, camera/stage) | `move_sheet.md` | done |
| Eclipse beats/look not copied 1:1 | the recipe and sprites reused; no sun/moon/corona, no world dim, no B/W ink frames; own beat map (launch, sky answer, descent, contact, recovery) | PASS (own judgement) |

## 2. Build
| step | native command / file | result |
|---|---|---|
| V4 rock, reused as-is | V4 `studio/build_assets.luau` run with `node scripts/studio.mjs luau ... Edit` (model 116698742200775 + group image ids, unchanged) | PASS (`logs/01_build.txt`) |
| new kit in the scratch copy | `scripts/luau/DarkFire.luau` (effects), `scripts/luau/KitDarkFire.luau` (poses, cast), `KITS["darkfire"]` in `scripts/build.py` | written (skill source, NOT committed) |
| sprites | the bundled painted library already imported as `SpriteDataLibInk` (fire, smoke, flicks, slashes, rubble, crater, cracks, embers, sparks); no new sprites, no sprites.py run | used |
| build | `STUDIO_NAME=Place2 python scripts/build.py --kit darkfire --film` | exit 0 |
| Blender | not run: the solid is the V4 rock as-is | NOT USED (by order) |
| Mantaflow | not used: the whole look comes from the library sprites coloured over life (the Eclipse recipe), which is what the order asks to build from; no A/B needed | NOT USED |

## 3. Benchmark films (skill's grid stage, dusk look, `film.py camera eclipse`)
Each take: `work/bench_take.sh` = studio.mjs stop, build.py, window.py show, studio.mjs play, window.py size 2200 1340
(capped to 1940x1100 by the screen), film.py marker, rec.py calibrate, film.py camera eclipse, shoot.py V 7.5.
| take | what changed | verdict |
|---|---|---|
| bench1 | first build (meteor from 64 up: entry out of frame; launch bolt tiny; descent and impact one red-orange mass) | rejected `sheets/shoot_sheet_benchmark_take1_rejected.jpg` |
| bench2 | entry lowered (offset -16/44/12), bolt 1.6x, trailing fireball 70->22/s, thinner tower, torn tongues at contact | better `sheets/shoot_sheet_benchmark_take2.jpg` |
| bench3 | head core no longer cream (gold->orange, Brightness 2), contact tongues fewer/thinner | KEPT `sheets/shoot_sheet_benchmark_take3.jpg` |
| A/B | `qa.py compare bench2 bench3 --align peak` -> B (take 3): smaller contact ball, more dark space between the strokes | PASS `sheets/qa_compare_take2_A_vs_take3_B.jpg` |

shoot.py's motion trim starts at the first large change (the rock), not at the cue, so it drops the launch. The full move
clips are cut from shoot.py's own `*_full.mp4` at the cue (`work/retrim.py`: given t0 for the bench, the magenta sync
block for the game takes). The tools themselves were not changed.

### qa.py on bench3 (`qa/qa_bench3.txt`)
- motion: FAIL — still for over 0.25 s from 0.52, 2.88, 5.22, 5.80 s (of the shoot.py clip): the empty-sky beat and the slow cooling holds
- picture: FAIL — near-black 12 % (limit 30 %): the dusk grid stage and its visible sky sun; the study never darkens the world. White of effect 16 % (limit 20 %) PASS, saturation 0.40 (0.20-0.48) PASS, coverage 8 % (2-60 %) PASS, no white-out
- For scale: the Eclipse baseline on the same stage measured near-black 17 % (it dims the world during its move)

## 4. Real Fire Mage, game lighting (Stage1Arena in MeteorV4Game)
| step | native command / file | result |
|---|---|---|
| install study modules (skill Fx, Elements, Sprites, Eclipse, DarkFire, SpriteDataLibInk + stub SpriteData) into RS.DarkFireKit, driver LocalScript DarkFireTest (cue "D") | `work/game/install_game.py` via studio.mjs (`logs/game_install.txt`) | done (test copy only) |
| Play, title -> Class Mage -> Play | Studio MCP user_mouse_input on TitleScreen.TextButton, CharacterSelect.Panel.Classes.Mage, Info.Play | done |
| HUD moved aside (RS.QA_HiddenHud), ClockTime pinned 14 as V4, no grade, no darkening | `work/game/prep.luau`; Lighting Brightness 2.80, Exposure 0.10 (the game's own) | PASS |
| Mage: SwappedVisual body, armour, Crystal Staff; FM5_Meteors v2 (unchanged) on its Animator; launch from VFX_CrystalCore at the Cast marker 0.42 | `work/game/DarkFireTest.client.luau` | PASS: staff raised, gather on the crystal, bolt straight up (`sheets/shoot_sheet_game_hero.jpg`) |
| takes | `work/game/game_take.sh VIEW OUT [LAYER]` (QACam views from V4 take.sh) + shoot.py D 7.5 + retrim.py --sync | hero, gameplay, side + 14 layer passes |

### qa.py on the game takes (`qa/qa_game.txt`)
- gameplay camera: motion FAIL (still from 0.00 s: the 0.3 s pre-roll + quiet gather); picture FAIL — saturation 0.81 (limit 0.48), near-black 23 %. The hue window 0-75 also counts the yellow-green grass (same note as V4; unverified how much)
- hero camera: motion FAIL (still from 0.00 s); picture FAIL — saturation 0.76; near-black 39 % PASS; white 0 %; coverage 8 %
- side camera: motion FAIL (stills at 0.43, 3.57, 5.35, 6.35 s); picture PASS (near-black 34 %, white 0 %, saturation 0.43, coverage 7 %)

## 5. Resources (PC only: RTX 5070 Ti, Studio Play; NOT phone numbers) `qa/game_stats.txt`
- Peak particles (estimate from emitter config: bursts alive + Rate x mean life): 191 at +0.44 s (gather + launch bolt + soot thread overlapping). Over V4's 60-particle mobile budget — WARN, needs trimming before any mobile qualification
- Peak live lights: 2 — PASS (<= 2)
- Emitters created per cast: 50; distinct textures: 21 library sprite/ramp pairs (decoded from SpriteDataLibInk at load, no uploads)
- Frame time: the in-take overlay reads 90-95 FPS (about 11 ms) on the PC; GPU 19.0 ms (Stats) measured afterwards. The script sampler's 66 ms mean is NOT valid: Studio throttles to ~15 FPS when its window is in the background, which it was while the sampler ran
- Mobile: NOT TESTED (no phone emulation run this time)

## 6. Look checklist (own read of the takes; NOT an independent review)
- black ink / charcoal silhouettes, black twins behind hot layers: present (descent shroud, contact spray, tower twins, bloom crescents) — PASS
- deep crimson + ember orange, bright core inside dark layers: present — PASS
- torn tapered tongues with dark negative space: contact spray and descent tail read; the tower and crater tongues in DAYLIGHT read as one flat saturated red mass (`frames/FAIL_game_*`) — WARN
- cooling to soot, molten cracks, scorch, volcanic debris (painted rubble + 4 V4 rock chunks): present — PASS
- white-hot contact: 1-3 frames only (`sheets/shoot_sheet_game_hero.jpg` 2.03 s); no held white — PASS. On the dusk stage the head core still flares cream for a few frames as the rock leaves the bloom (~1.0 s, bench3) — WARN
- reads in normal game lighting without darkening: yes; thin ink spray over blue sky turns blue-grey where it is see-through — WARN
- staff-to-sky launch kept: PASS
- empty sky: on the bench camera there is ~0.3 s with only the soot thread between the bolt leaving frame and the bloom — WARN

## 7. Independent art review
NOT DONE. Policy: the creator cannot approve their own work. Needs a separate reviewer before any approval.

## 8. Outputs
`move_sheet.md`, `videos/` (H.264 yuv420p, all under 3 MB), `sheets/` (shoot sheets, compare, reference study),
`qa/` (qa.py output, motion curves, stats), `frames/` (failing peak frames), `logs/` (every command with its output).
