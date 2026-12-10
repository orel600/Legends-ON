# Warrior correction pass: evidence (2026-12-10)

Branch `art/warrior-aaa`. Warrior only. Nothing merged into main, nothing published.
No change to damage, range, hitboxes, cooldowns or timing. Other classes and the W10 brute untouched.

## 1. Skill invocation evidence

A label in a video is not evidence, so this is the record of the real `Skill` tool calls, read from the session
transcripts on Orel's PC (`C:\Users\orel6\.claude\projects\C--Orel-claude\<session>.jsonl`, line numbers are the
JSONL lines that hold the `"name":"Skill"` tool call and its `"skill"` input).

| Skill | Session 425bf7c8 (line, UTC time) | Earlier session dcee68b3 |
|---|---|---|
| blender-3d-modeler | 406 (2026-12-09 22:12), 5610 (12-10 01:04), 10966 (12-10 08:24, this correction pass) | |
| rig-animator | 2979 (12-09 23:36) | 2229 |
| vfx-designer | 4726 (12-10 00:31), 5402/5419 (01:00), plus the correction-pass VFX worker's own call | 279 |
| sfx-designer | 6808 (12-10 01:53) | 1231 |
| ui-designer | 7241 (12-10 02:25) | |
| cutscene-designer | 7373 (12-10 02:28) | |

To check: `grep -n '"name":"Skill"' <session>.jsonl` and read the `"skill"` field on each hit.

### Per skill: produced, integrated, incomplete

**blender-3d-modeler (this pass)**
- Produced: Stormforged4, the 14 armour pieces rebuilt game-ready (bevels kept, weighted custom normals,
  new bakes with worn steel edges, 39,112 tris), a closed great-helm (3,454 tris), two plated gauntlets
  (1,692 tris each), the dark quilted undersuit texture for the body, and the greatsword v4 (pick C's stepped
  outline kept 1:1, 0.14 diamond section, two bold cyan strips per flat, spine line, 3,911 tris). Build calls:
  `creative-work/warrior-aaa/3d-v4/calls/lead4_*.py`, `helm_*.py`, `blade_*.py`; craft gate PASS on helm and blade.
- Integrated: FBX + 4 PBR maps per atlas uploaded to LegendsOn; `ArmorSetConfig.Sets.Stormforged4`,
  `Surfaces/Stormforged4{A,B,C,D}.rbxmx`, `StormrendConfig.Forged`, `HeroSurfaceConfig` (WarriorUndersuit).
  Sources: `assets/char/warrior/armor_stormforged4/`.
- Incomplete: see section 2.

(Sections for the other five skills, the footage and the validation follow as the pass completes.)
