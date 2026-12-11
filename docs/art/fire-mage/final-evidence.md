# Fire Mage combat rebuild: evidence package (2026-12-11)

Branch `art/fire-mage-combat`. Nothing is merged into main and nothing is published.

## Film

`creative-work/fire-mage/film/final/FireMage_film.mp4` (32.5 s, 1920x1080, with sound).
- **Left:** each spell cast by the real MageRig (Tripo skinned R15, Crystal Staff) in the town, Studio Play
  (local test build `FireMageGameRig7/8.rbxl`, not the real save), its own sound, town music muted.
- **Right:** the same spell's effect layers from the vfx-designer contact grid (Baseplate takes, effect only),
  one pane per system, each labelled with the skill that built it.
- Joined with the vfx-designer `assemble.py` (labels); it drops audio, so the segments' sound is muxed back after
  (`film/final/compose.py`, `compose2.py`).

## DONE checklist

| Item | State | Proof |
|---|---|---|
| Kit spec: roster, timings, hitboxes, balance (documented) | done | `docs/concept/` Fire Mage kit spec, commits e78533f3, ea3f473a |
| Body motion, 13 FM_* clips with markers (rig-animator) | done | uploaded to LegendsOn, all Approved, ids in `AnimationConfig.AssetIds` |
| Moon Animator 2 check on the real MageRig | done | `creative-work/fire-mage/anim/moon/moon2_*.jpg` |
| Meshes: basalt spikes, shards, meteor, crater, barrier pieces (blender-3d-modeler) | done | `MeshDataInferno*.luau` |
| VFX, 5 systems per spell, 8 moves (vfx-designer) | done | `vfx/kit/work/inferno/takes/grid/*` |
| Daylight pass (town light) | done | commit 0fd4b929, side-by-side check in the town |
| Cut-ins for Solar, Meteors, Eruption, Tsunami (cutscene-designer) | done | lens clears props (39f42b3f, aa13541b); Solar wide picks the open side |
| Icons, charge bar, heat seam HUD (ui-designer) | done | phone-size PASS in `tests/studio/2026-12-11-fire-mage.md` |
| Sound: 22 cues from 29 ElevenLabs takes + recorded impact layers (sfx-designer) | done | `art/audio/fire-mage/`, AUDIO_SOURCES.md; Play test 20/20 wired cues on time |
| In-game tests | PASS | `tests/studio/2026-12-11-fire-mage.md` |
| stylua / selene / rojo build | clean | before each commit |
| No old Mage VFX left in what was touched | checked | MageInferno replaces the old Mage effects |

## Which skill built which layer

- **blender-3d-modeler:** basalt spikes, obsidian shards, magma slabs, meteor, crater (`fm_crater`), barrier pieces.
- **rig-animator (+ Moon Animator 2 check):** all 13 body clips and their Release / Hit / Impact markers.
- **vfx-designer:** particles (sparks, embers, smoke), painted sprites (seals, flame bodies, bursts), trails and
  ribbons, mesh tweens, light pools and grade; the daylight pass.
- **cutscene-designer:** the Solar / Meteors cut-ins, camera kicks, lens clearing.
- **ui-designer:** painted spell icons, charge bar and the heat seam.
- **sfx-designer:** every beat's sound (cast, charge loops, release, impacts, pulses).

## Not verified / report only

- Another player's casts heard in 3D (needs two clients); phone speaker loudness.
- In bright daylight the kit is still smaller than in the Baseplate; the Meteors cut-in frames stall roofs at its edges.
- The `fm_crater` basalt mesh reads dark on sunlit stone.
- Report only (not fixed, by instruction): Starmantle exists only as an FBX and is not wired; saved gear covers the
  MageRig; the staff is built from primitive parts.
