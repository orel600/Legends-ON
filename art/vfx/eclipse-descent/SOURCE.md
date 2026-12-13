# SOURCE: Eclipse Descent (dark pillar + lightning), 2026-12-13

## Preflight
Read from the scratch skill copy `C:\Orel claude\scratch\vfx-baseline-2026-12-13\vfx-designer`, which is byte-identical
to the original `%USERPROFILE%\.claude\skills\vfx-designer` except for rec.py's own calibration JSONs (`diff -rq`), and
the original's SHA-256 list (332 files) is identical to the 12-13 baseline list (`logs/original_skill_sha256_before.txt`).

| item | what was checked | label |
|---|---|---|
| original package integrity, before | 332 files hashed, identical to the 12-13 baseline | Verified |
| original package integrity, after | same list re-hashed at the end (`logs/original_skill_sha256_after.txt`) | Verified (see GATES.md) |
| scratch copy | `diff -rq original copy`: only `tools/viewport_*.json` (rec.py calibration) before work; after work also the generated `scripts/luau/SpriteDataLibDescent{,1..4}.luau` (output of the skill's own sprites.py, never edited by hand) | Verified |
| `Fx.crackle` | `scripts/luau/Fx.luau:468-518` (order: ~468-518) | Inspected, match |
| `Fx.streak` | `Fx.luau:233-286` (order: ~233) | Inspected, match. Not used: it reads uploaded `Tex_` ids (`Fx.tex`), which the Eclipse kit does not set, so its textured layers would be blank; Fx.crackle + Eclipse.emitter cover the strokes |
| `Eclipse.trail` | `scripts/luau/Eclipse.luau:386-400` (order: ~386-400) | Inspected, match |
| `Eclipse.drop` | `Eclipse.luau:403-409` (order: ~403-409) | Inspected, match |
| `Eclipse.impact` | `Eclipse.luau:419-466` (flat() helper 413-417) | Inspected |
| `Eclipse.aftershock` | `Eclipse.luau:469-487` | Inspected |
| `Eclipse.cool` | `Eclipse.luau:492-521` | Inspected |
| `Eclipse.inkFrames` | `Eclipse.luau:524-543` (`task.delay(frames / 60)`, line 539) | Inspected (cause of the B/W discrepancy, step 2) |
| KitEclipse descent | `scripts/luau/KitEclipse.luau`: beats `T` 24-25 (fall 2.05, hit 2.35), `SUN_UP, SUN_R = 18, 5.2` 26, `target()` 75-94, landing point 170-171, fall beat (trail + drop) 172-176, hit beat 177-187, aftershocks 188-196 | Inspected |
| library `beam_lightning` | `assets/library/library.json:184` (beams/beam_lightning.png, strip, grey, 512x96) | Inspected, Reused |
| library `bolt_forks` | `library.json:1320` (lightning/bolt_forks.png, 4x4 random) | Inspected, Reused |
| library `bolts` | `library.json:1335` (lightning/bolts.png, 2x2 random) | Inspected, Reused |
| library `crackle` | `library.json:1349` (lightning/crackle.png, single, ground decal) | Inspected, Reused |
| library `strike_sheet` | `library.json:1364` (lightning/strike_sheet.png, 4x4 flipbook) | Inspected; imported, N/A in the layer (a full strike read as a second hit) |
| also imported | `fire_whip_torn` (stroke), `tendrils` (2x2), `smoke_trail` (strip) | Reused |
| `references/modern-look.md` §2 (L30-51) line not mass, §3 (L52-64) timing | thin tapered torn strokes with dark space; uneven gaps; cue frame before the hit; full size in 2-3 frames | Inspected |
| `references/modern-look.md` §9 (L122-148) ink fire | black twin behind each bright stroke, LE 0 bodies, grow from 0, B/W gate note | Inspected |
| `references/art-direction.md` §1-8 | one idea with a meaning, shape holds motion, colour as a path, contrast, rhythm, no stickers, the pass before showing | Inspected |
| `references/reference-to-moveset.md` §1b, §2, §3, §5 | detail inventory, move sheet before code, library first, film/measure/choose (`qa.py compare`: "A or B, and the two differences that decide it") | Inspected |
| `references/kits/eclipse-move-sheets.md` | the move sheet format (idea, colour as meaning, beats table, camera) | Inspected; `move_sheet.md` follows it |
| `references/roblox-kit.md` gotchas (beam textures upright for frozen content; thin textures vanish on narrow beams) | L60-70 | Inspected |
| eclipse-adapt adapter | `outbox/eclipse-adapt/adapter/` (EclipseImpactAdapter, EclipseAdaptTest, install_adapter.py, inkframes.py) | Reused (adapter cue B for step 2; inkframes for contact finding) |
| sprites import | `python scripts/sprites.py descent OUT --library beam_lightning,bolts,bolt_forks,strike_sheet,crackle,fire_whip_torn,tendrils,smoke_trail --luau` -> SpriteDataLibDescent + 4 parts (482,383 chars); Sprites.luau merges any `SpriteData%a+` module at first use (Sprites.luau:20-30) | Executed |
| native workflow | build.py --kit eclipse --film, window.py, studio.mjs play, film.py marker/camera, rec.py calibrate, shoot.py, qa.py motion/picture/compare | Executed (COMMANDS.md) |
| missing sources | none: every file, function and library entry the order names exists | N/A |
| line-number mismatches | none against the order's approximate numbers (Fx.crackle ends at 518, as given) | Verified |
| failed | first dev takes: (1) Studio at 15 fps while another Studio's AutoRecovery dialog held focus (564 repeated frames) -> window brought to front, re-filmed; (2) pillar strands invisible: `NumberSequence.new(): table is too long` (21+ keypoints) stopped the pillar's Fx.run -> pieces capped at 4 per strand | Failed -> fixed |

## What the layer is, in code
- `layer/EclipseDescentLayer.luau`: Layer.sky / Layer.pillar / Layer.collapse; only adds instances under workspace.CrimsonFx;
  Enabled / Only attributes on `ReplicatedStorage.EclipseDescent`.
- `layer/EclipseDescentDriver.client.luau`: listens to the kit's own cue "V"; reproduces KitEclipse's target rule read-only
  (via the kit's `Body.feet`) and follows the kit's sun part (the holder with the r*2.2 PointLight, Eclipse.luau:276-278);
  same clock as Body.play (PreSimulation, dt clamped). It never calls a move function of the kit.
- `layer/EclipseDescentHero.client.luau`: the hero harness in the MeteorV4Game test copy (V4 launch + unmodified Eclipse
  descent/impact + the layer).

Native functions called (all unmodified): Fx.crackle, Fx.run, Fx.anchor, Fx.seq, Fx.cseq, Fx.outExpo, Fx.outCubic,
Fx.folder, Eclipse.emitter, Eclipse.snapSize, Sprites.get, Sprites.layout, Body.feet; in the hero harness also
Eclipse.prepare, birth, sun, sweep, moon, corona, trail, drop, impact, aftershock, cool and MeteorV4.cast (layer "launch").
