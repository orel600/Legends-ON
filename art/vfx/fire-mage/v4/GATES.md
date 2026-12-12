# Fire Mage V4: native tools run and gate results (2026-12-12)

| Phase | Skill / native tool | Result |
|---|---|---|
| 1 Staff hold (Gate A) | rig-animator `anim.py scan`, `bake` (contact + motion sheets, qa.json), `push`, `film`; Moon Animator 2 check | PASS, 13 FM4_* clips, commit 1b00eae7. Sources + motion sheets: art/char/mage/anims/fm4_src/v4 |
| 2 Neutral wave (Gate B) | blender-3d-modeler `bridge.py` (model mode), `qa --ref --craft organic --cheap`, compare A/B, checkpoints | PASS, candidate B (FM4_Crest, 12 shape keys) chosen on side view. Sources: blender/ (tsunami_v4.blend, build_log.jsonl, calls/*.py, export/FM4_Crest.fbx) |
| 3 Fire (Gate C) | vfx-designer move sheet, `rec.py`, `qa.py motion --until 4.4`, `qa.py picture --tone ember`, `qa.py compare` vs V3 | motion PASS; picture PASS (near-black 85%, white of effect 2%, saturation 0.62, white-out 0 frames). Code: src/client/VFX/Inferno/Tsunami4.luau + WaveRig4.luau, commit 87d5d039 |
| 4 Camera | cutscene-designer engine (`kind = "move"`), scene-file / craft / feels rules, frames read from film | 0.9 s continuous side beat, fov 64-70, no cut, no zoom punch, 0.35 s blend; cinematics off = kicks only. InfernoCine.tsunami, commit 02e741a8 |
| UI | none needed: the G slot already shows icon and cooldown | unchanged |
| Final | in-game Studio Play on the real Mage (armour, Crystal Staff) in the Legends ON test copy | cast without VFX, neutral side wave, full gameplay at the third-person camera filmed (creative-work/fire-mage/film/v4/final) |

Server timing untouched: Windup 0.62, Damage 24, Width 12, Length 26, WaveSpeed 30, Cd 9. The visual lip rides the server front (2 + 30 t), so a hit lands as the wave reaches the target.
Not verified: phone frame rate, two players in one server.
