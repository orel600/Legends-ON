# SOURCE: Eclipse Descent layer v2 (2026-12-13)

The v1 preflight (`../SOURCE.md`) is still valid: same scratch skill copy, same bundled art, same kit code. The original
package was re-hashed before and after this revision (332 files, identical). Below is what v2 used and added.

## Skill workflow steps run in this revision (vfx-designer, scratch copy)
| Step | What I ran | Evidence |
|---|---|---|
| Study the reference | The v1 independent review findings (4) were treated as the reference; I re-read `references/modern-look.md` §2, §3, §9 (line not mass, timing, ink-fire black twin) and `art-direction.md` §1-8 | this file; move_sheet.md |
| Move sheet | v2 delta added to `move_sheet.md` (beats, layers, colour per layer) | move_sheet.md |
| Art from the bundled library | Reused the v1 sprite data from the skill's own `sprites.py` (`beam_lightning, bolts, bolt_forks, crackle, fire_whip_torn, tendrils, smoke_trail`); nothing drawn or uploaded | logs/scratch_vs_original_diff.txt |
| Build in Studio | `install_layer.py` (Place2 bench, Place1 daylight), `install_hero.py` (MeteorV4Game test copy) | logs/*.txt |
| Film | skill tools `window.py`, `film.py marker`, `rec.py calibrate`, `shoot.py` via `film_phase.sh` / `hero_take.sh` | takes under scratch; media/ |
| Check against the reference | skill `qa.py motion / picture / compare` (thresholds unchanged), plus our contact-frame sync check | qa/, sheets/, media/sync_*.txt |

## Native functions used (scratch copy `scripts/luau/`)
| Function | Use in v2 | Label |
|---|---|---|
| `Fx.crackle` (Fx.luau ~468-518) | Every bolt: main, forks, sub-forks, crawling, leaders, collapse, discharge. The layer grades the returned Crackle (taper, gradient, LightEmission, twin beams). | Reused, graded |
| `Fx.run` (RenderStepped life loop) | Strand motion, collapse tweens, decal flash | Reused |
| `Fx.anchor` | All layer anchors (parented to workspace.CrimsonFx) | Reused |
| `Fx.cseq` | Colour gradients | Reused (as `Layer.Fx.cseq`) |
| `Eclipse.emitter` / Sprites | Sky smoke, ink and crimson tendrils, wake smoke, bolt sprites | Reused |
| `Eclipse.trail`, `drop`, `impact`, `aftershock`, `cool`, `inkFrames` | Not called or changed by the layer; the kit runs them unchanged | Untouched |
| KitEclipse beats (fall 2.05, hit 2.35, SUN_UP 18, SUN_R 5.2) | Read to place the column on the track; the driver measures the live sun position at pillar start | Read only |

## Bundled art used
`fire_whip_torn` (strand texture, head at the sun end), `smoke_trail`, `tendrils`, `bolts`, `bolt_forks`, `crackle`
(ground decal flash and mark), `beam_lightning`. Removed vs v1: the stroke particles; the scattered bolt/crackle rate
emitters that made the white ticks.

## Our files (not skill files) - `layer/`
`EclipseDescentLayer.luau` (module), `EclipseDescentDriver.client.luau` (bench/daylight), `EclipseDescentHero.client.luau`
(hero test copy), `install_layer.py`, `install_hero.py`, `set_layer.py`, `film_phase.sh`, `hero_take.sh`, `dev_take.sh`,
`cam.luau`, `qa_phase.sh`, `sbs.py` (sync fix and contact proof), `assemble_hero.py`, `discrepancy.py`, `strip.py`.
