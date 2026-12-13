# SOURCE: Eclipse Descent layer v3, native assets (2026-12-13)

Owner order (17:00): stop custom pillar and lightning construction, rebuild the descent layer from vfx-designer v2.2
native assets and implementations. The Eclipse impact (code, assets, params, timing) stays untouched. v1
(`../`) and v2 (`../v2/`) stay as history.

Scratch skill copy for v3: `C:\Orel claude\scratch\eclipse-descent-v3\vfx-designer`, a fresh `cp -r` of the original
package (`diff -rq` empty before work). The original package is hashed before and after (332 files).

## PREFLIGHT (done before any build; files read in the scratch copy, identical to the original)

Labels: Inspected (read), Planned, Executed (run), Reused (used unchanged), Verified (checked by a test or a diff),
Failed, N/A.

| # | Item | What I found | Label |
|---|---|---|---|
| P1 | `assets/library/previews/lightning.jpg` | 5 pieces: arcs (2x2 random, curved arcs), bolt_forks (4x4 random, small forks), bolts (2x2 random, 4 big forked bolts), crackle (single, ground), strike_sheet (4x4 flipbook: leader, bolt, flicker, fade). Painted, jagged and uneven: the lightning the order asks for | Inspected |
| P2 | `assets/library/previews/beams.jpg` | 8 strips: beam_energy, beam_flame (flame stream), beam_heads, beam_helix (two ribbons twisting round a core), beam_laser, beam_lightning (jagged filaments round a core), beam_water, beam_wind | Inspected |
| P3 | `assets/library/library.json` | All 8 priority entries exist: bolts (l.1335, 2x2 random, grey, 384), bolt_forks (l.1320, 4x4 random, grey, 384), arcs (l.1305, 2x2 random, grey, 384), strike_sheet (l.1364, 4x4 flipbook, grey, 384), beam_lightning (l.184, strip, grey), beam_helix (l.149, strip, grey, code-drawn), beam_flame (l.116, strip, grey), fire_column (l.476, single, kind fire) | Inspected, Verified (import found all 8) |
| P4 | `references/asset-library.md` | §1: library first, import by name for any element (`sprites.py <element> OUT --library ... --luau`); §2: neutral heat scale on black, the element's ramp colours it; strips/strokes are turned upright on import (a Beam lays image Y along its length, bottom at Attachment0); §2 shape rule: every stroke made of its element's matter, uneven, never symmetric | Inspected |
| P5 | `scripts/sprites.py` | `library_main` (l.464-497): imports names into `SpriteDataLib<Element>` keyed `<element>_<name>`; strips and strokes `np.rot90` upright (l.486-490); `write_luau` (l.554-600) DELETES every existing `SpriteDataLib<Element><n>.luau` in `scripts/luau/` before writing the new parts | Inspected; finding F1 |
| P6 | `scripts/luau/Sprites.luau` | `D()` (l.20-30) merges every `^SpriteData%a+$` module at first use; `Sprites.get(name, element, ramp)` (l.80-110) colours heat through `Elements[element][ramp]`, freezes an EditableImage to content; the key prefix is only a name (the colour comes from the `element` argument) | Inspected |
| P7 | `scripts/luau/Elements.luau` | `Elements.ink` (l.131-137): neutral ramp (heat -> grey to white) and an ink smoke ramp; the comment says each emitter's Color sequence does the colouring over life ("born white, burning orange, dying black", LightEmission 0) | Inspected; it is how the Dark Fire temperature progression is applied |
| P8 | `scripts/luau/Fx3.luau`, `Fx3.pillar` | `B.pillar` bake (l.218-226): mesh "pillar", 6 stages, colour core -> hot (`Fx.pal()`), alpha = vertical streaks round u x a scroll along v x `(1 - v)^0.8` (fades out with height), material Neon (Mesh.bake default). `Fx3.pillar(pos, o)` (l.597-618): placed at `Fx.floorY(pos)`, vertical, radius 1.2 / height 18 / life 0.55 by default, grows from the floor in 0.09 s, shrinks to 40 %, no colour or orientation option, returns nothing. Fallback without meshes: `Fx.streak` (needs uploaded `Tex_` ids) | Inspected; evaluated below |
| P9 | Pillar mesh data | `MeshData1.luau` l.41 `pillar`: an open tube, 7 rings x 32 columns, radius 1.0 at y 0 tapering to 0.88 at y 1, normals outward, `two = false`; attributes a = (u around, v along) | Inspected |
| P10 | `Mesh.luau` | `Mesh.bake(key, name, stages, setup, step, props)` (l.224-260, any key, any material), `Mesh.flip` (l.263), `Flip:spawn` (l.271), `Play:frame(x, cf, s, k)` (l.291: any CFrame, per-axis scale, opacity), `Play:color` (l.324), `Play:free` (l.330); `Mesh.ok()` (l.36) | Inspected, Reused |
| P11 | `scripts/luau/KitCrimson.luau` | Its only pillar use: l.383, Sigil Burst impact, `Fx3.pillar(...)` at 0.7-1.2 radius, 12-22 tall, life 0.5, standing on the floor round the crown (short vertical light columns) | Inspected |
| P12 | Eclipse fall geometry | `KitEclipse.luau` l.170-176: the sun drops in a straight line from `sunAt` (18 studs over the caster) to `ground` 12-30 studs in front; in the bench take the track leans about 50 degrees from vertical; in the hero harness (sun 62 up, ground 24 ahead) about 21 degrees | Inspected |
| P13 | Native Beam pattern | `Fire.pillar` (Fire.luau l.710-733) and `Fire.stroke` (l.944-) put a library texture on a Beam: `TextureContent`, Stretch, FaceCamera, LightInfluence 0; `wipe()` (l.919-929) builds a 16-keypoint transparency along the beam | Inspected, Reused (pattern) |

### Findings and blockers
- **F1 (mismatch, resolved, the impact is untouched):** the ordered command `python scripts/sprites.py ink OUT --library
  bolts,...,fire_column --luau` writes `SpriteDataLibInk` and first deletes the kit's own `SpriteDataLibInk1..17`
  (28 sprites the Eclipse kit uses, including the impact's). I ran it exactly as ordered in the v3 scratch copy
  (exit 0; previews saved; `work/import_ordered.txt`) and confirmed it replaced the kit's 28 ink sprites with the 8 new
  ones. A merged re-import (kit 28 + new 8) also failed the "impact untouched" rule: `ink_fire_spike`, which
  `Eclipse.aftershock` uses (Eclipse.luau l.477), came out different from the shipped data (the library file changed
  since the kit's data was made). So I restored the kit's shipped `SpriteDataLibInk*` byte for byte and imported the
  same 8 pieces with the same tool under their own stem, `python scripts/sprites.py inkdescent OUT --library ... --luau`
  (exit 0). Its sprite data is byte-identical to the ordered `ink` run's (16 of 16 keys); only the key prefix differs.
  In game they load with `Sprites.get("inkdescent_<name>", "ink", "ramp")`, so they are coloured by the ink ramp
  exactly as the ordered run intends. Result: `diff -rq original scratch` = only `SpriteDataLibInkdescent{,1..5}.luau`.
- No missing file. Every file the order names exists, and every line it cites matches.

### Fx3.pillar evaluation (before any custom geometry): reuse -> adapt -> create
| Option | Verdict | Evidence |
|---|---|---|
| Reuse `Fx3.pillar` as is | No | (1) Vertical at the floor only; the sun's track leans 21-50 degrees (P12), so the sun would leave a vertical column at once. (2) Baked once in `Fx3.prepare` with the kit palette `core -> hot` on Neon: a white/orange light shaft, the opposite of a dark ink pillar, and the call takes no colour or material. (3) Built to burst from the ground for 0.55 s; it can't run sky to ground over the fall. (4) It returns no handle, so the pillar can't follow the sun or collapse with it |
| Adapt the native pieces | **Chosen** | The same Blender mesh (`MeshData` "pillar"), the same baking and playback (`Mesh.bake` / `Flip:spawn` / `Play:frame`), and Fx3's own streak and scroll terms, unchanged. Changed: palette (ink: charcoal -> black, SmoothPlastic; glow: crimson -> deep crimson, Neon), the height envelope (whole track, thinning into the sky instead of `(1 - v)^0.8`), and placement (each frame along the track, from the live bottom to the live top) |
| Create new geometry | Not needed | No capability is missing: the tube, its streaks, its loop and its placement all come from native code |

Lightning: no code-drawn lightning at all. The v2 Bezier strands, the `Fx.crackle` bolts and the custom crackle
construction are retired. All lightning is library art: beam_lightning ribbons, bolts and bolt_forks particles, arcs,
strike_sheet.

## Skill workflow steps run (vfx-designer, v3 scratch copy; commands and exit codes in COMMANDS.md and logs/)
| Step | What I ran | Label |
|---|---|---|
| Library import (documented workflow) | `sprites.py ink ... --luau` (ordered, exit 0), `sprites.py inkdescent ... --luau` (build, exit 0); previews inspected (`previews/`) | Executed, Verified |
| Build the kit | `build.py --kit eclipse --film` (Place2 bench, Place1 daylight) | Executed |
| Film | `window.py`, `studio.mjs play`, `film.py marker`, `rec.py calibrate`, `film.py camera eclipse`, `shoot.py` | Executed |
| Check | `qa.py motion / picture / compare` (thresholds unchanged) | Executed |

## What the layer is, in code (`layer/`, ours)
- `EclipseDescentLayer.luau`: `Layer.prepare` (pillar bakes + sprite preload), `Layer.sky`, `Layer.pillar`,
  `Layer.collapse`; it only adds instances under `workspace.CrimsonFx`; `Enabled` / `Only` attributes on
  `ReplicatedStorage.EclipseDescent`.
- `EclipseDescentDriver.client.luau` (bench/daylight) and `EclipseDescentHero.client.luau` (MeteorV4Game test copy):
  the v2 harness, plus `Layer.prepare` at load.
- Native functions called, unmodified: `Mesh.ok`, `Mesh.bake`, `Mesh.flip`, `Flip:spawn`, `Play:frame`, `Play:free`,
  `Sprites.get`, `Sprites.layout`, `Eclipse.emitter`, `Fx.anchor`, `Fx.run`, `Fx.seq`, `Fx.cseq`, `Fx.outExpo`,
  `Fx.outCubic`, `Body.feet`; in the hero harness also `Eclipse.prepare / birth / sun / sweep / moon / corona / trail /
  drop / impact / aftershock / cool` and `MeteorV4.cast` (layer "launch").
- Library art used: the 8 priority pieces (all 8 are used), plus the kit's own `ink_dark_smoke_sheet` for the sky cloud.
