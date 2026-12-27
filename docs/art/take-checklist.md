# Take checklist: the gate before any film reaches Orel

**Status:** LO-STAGE0 item 9 (Orel's order 2026-12-25), DANA, branch only. English (internal).
**Applies to:** every future film (VFX, animation, look, ultimate, class overhaul). Grader: QUINN (technical) and a separate art reviewer. Technical QA never replaces the art review (`docs/production/nova/policies/07_Quality_Gates.md` L17-18 @ `7c729e86`).
**Bar:** `docs/art/quality-bar-b08.md`.

## 1. Hard gates (any one = the film does not reach Orel)
| # | Gate | Source |
|---|---|---|
| H1 | **No sound = never reaches Orel.** The game's own sounds, synced, in the file | Orel's order 2026-12-25 item 9 |
| H2 | **Peak smaller than the build-up = automatic FAIL.** The peak's coverage (B08 metric) must be larger than the largest coverage in the build-up. Target: at least 3x, since B08 is about 8x | Orel's order item 9; B08 shape `quality-bar-b08.md` 1.1 |
| H3 | Real game: real hero rig, armour, weapon, VFX, in-game Studio Play. No stick figures, no bare avatar, no greybox-only take | `CLAUDE.md` L50 (rule 14) @ `7c729e86` |
| H4 | Phone size: a 934x556 game view or a real phone capture, at the gameplay camera (start zoom 20, `CameraConfig.luau` L13), with the HUD on | Orel's order (film deliverable); `MANIFEST_take2.md` view size |
| H5 | True 60 fps capture, 0 duplicate frames, and the frame-step checked before it is sent | project memory (12-04 testing rule) |
| H6 | **Scene restore (ultimate scenes only, PROPOSAL):** lighting, sky, camera, time scale and sound come back **exactly** to their pre-scene values on every exit: normal end, caster death, leave/teleport, interrupt and script error. Shown on film plus a before/after property dump | Orel 12-26 ultimate scenes; `docs/art/art-direction.md` 0c |
| H7 | **Native Skill Preflight section inside the manifest (Orel, 2026-12-26 22:25Z, standing; applies to ALL creative deliveries, Stage 0 included).** The manifest itself contains the section in the format of 2b. A link to a separate preflight file does not replace it. Missing or incomplete = QUINN's verdict is **NOT YET** and the delivery does not go to Orel | Orel 12-26 22:25Z; `/mnt/project-files/mochi-proof/MANIFEST_SKILL_SECTION.md` |
| H8 | **Live frames only (MAX 12-26, from a real failure).** A still that is judged or measured must be a frame taken from a **live run of the real sequence**, with its real cameras and cuts. A frozen moment viewed through a preset camera is a **layout aid only**: it is labelled so and never carries a GO or a measurement. Why: in the Dragon's Maw scene, the maw and splash sprites took their rotation from the camera at cast time. Frozen side stills looked right and were approved, but the live film showed them turned about 90 degrees after the cut | MAX relay 2026-12-26 23:00Z; `docs/art/art-direction.md` 0b item 3 |
| H9 | **Asset origin, no mochi (Orel, 2026-12-27 22:16 local).** The manifest lists **every** asset (flipbook, texture, mesh, emitter, decal, sound) with its origin (who made it, file, version), and states that **none is from mochi**. QUINN checks the list against the build. A mochi piece anywhere, support layers and recolours included = FAIL. *Superseded:* the 12-26 "mochi = support layer only" rule | `/mnt/project-files/dragons-maw-final/WORK_ORDER.md`, last section |
| H10 | **Reference first (Orel 12-27).** 3 external reference frames (game or film), each broken down into core, tongues, rhythm and silhouette, are in the manifest before the build. No paid generation for them | Orel's 12-27 order, WORK_ORDER.md "Order of work" 2 |
| H11 | **One component alone first (Orel 12-27).** The main component (e.g. the jet) passes alone, with no scene and no ground, before anything is built around it | WORK_ORDER.md "Order of work" 3, 6 |
| H12 | **Eye check before any number (Orel 12-27).** The peak frame reads as "fire" (or as what the move is) within one second. If it doesn't, FAIL, and no measurement can rescue it | WORK_ORDER.md "Order of work" 4; "Measurements cannot rescue a frame that does not read as fire" |
| H13 | **Peak measured first in the gameplay camera at phone size (Orel 12-27).** S2 is measured in the normal gameplay camera at phone size first. A scene or staged camera number alone never passes (take 2: scene 31.64 % vs gameplay 4.93 %) | WORK_ORDER.md "Added after reading the full order"; "Known from take 2" |

## 2. Graded rows (0 / 1 / 2)
| Row | 0 = FAIL | 1 = WEAK | 2 = PASS |
|---|---|---|---|
| S1 Silhouette at phone size | the hero or the move's shape is lost at 934x556, or the hero is hidden over 0.15 s | readable, but it competes with the effect or the background | the hero's anchor (`art-direction.md` section 3) and the move's shape both read in one look |
| S2 Peak vs B08 | peak coverage under half of B08 (< 9.6 %) **or** largest element < 8.9 % | at least half of B08 on both numbers | at or above B08's 19.18 % / 17.74 %, measured the same way (`quality-bar-b08.md` 4). Size only: it does not say "better" |
| S3 Palette law (Dark Fire, Orel 12-26) | fails any gate in section 2a | one non-calibrated gate slips for under 0.2 s | every gate in 2a holds: black/charcoal core, deep red + ember orange, white only at contact, world untouched. A recoloured approved class effect is not required (OPEN P1) |
| S4 Sound on the contact frame | the sound's onset is more than 3 frames (50 ms) off the contact frame, or it is missing | 2-3 frames off | within 1 frame (17 ms), checked on the waveform against the contact frame |
| S5 Enemy reaction | the target doesn't react, or the reaction isn't readable at phone size | a reaction that is small or late (over 0.1 s after contact) | a clear reaction (flinch, knockback, stagger, death) that starts within 0.1 s of contact |
| S6 Aftermath | nothing after the peak (it just stops), or something still alive more than 1 s after the move's end | an aftermath that is present but flat, or one that ends late but within 1 s | cooling, settling, then clean, like B08 (aftermath 1.7-4.0 s, clean from about 4.0 s). Nothing alive after the move's end (emitters and particles) |
| S7 Silhouette volume (Orel 12-26) | thin lines, a flat cone blast, or a single-layer flame body at the peak | some volume, but thin or flat parts read at phone size | thick, layered, dense flame bodies with volume from every camera used |
| S8 Ground damage realism (Orel 12-26) | a flat decal, a sticker or flat lines (like the rejected mochi `crack_radial` decal; mochi assets are banned outright since 12-27, see H9), or crack glow made with extra lights | real cracks, but a missing layer (no depth, or no raised edges, or no scorch/soot, or no dust/debris) | cracks with depth, broken and raised edges, ember glow from inside the crack in the material, scorch and soot, dust and debris |

S7 and S8 are **DANA proposals**, from `docs/art/art-direction.md` section 0b, for QUINN to calibrate. A move with no ground contact grades S8 as N/A. **S8 is judged at the real scene and gameplay camera distances plus the phone frame.** Close-up and low-angle stills are diagnostics only and never grade S8 (`docs/art/art-direction.md` 0b).

### 2b. Required "Native Skill Preflight" manifest section (copied from `/mnt/project-files/mochi-proof/MANIFEST_SKILL_SECTION.md`)
Every manifest that goes with a delivery carries this section. Without it, the delivery does not go to Orel. A link to a separate preflight file does not replace it.

| Skill (name, version or SKILL.md hash) | Files and lines read | What it decided here | Status |
|---|---|---|---|

1. **Skills read.** Name every relevant one of the six. For one that does not apply, write N/A and the reason.
2. **Sources checked:** the skill implementation, examples and assets, repo file:line, the Vault note, NOVA receipts (full ids).
3. **Deviations:** what the skill or order says, what was done instead, and why.
4. **Status per item**, honestly. One item may carry several:
   - Inspected: the source was opened and read.
   - Planned: decided, not built.
   - Executed: built or run in this delivery (say where it shows).
   - Reused: taken from an existing asset or code (say which).
   - Verified: checked, by whom, with which evidence. The creator's own check is marked "self".

Never mark an item from memory. If a skill was not opened for this delivery, say so.

### 2a. Dark Fire gates for S3 (QUINN, 2026-12-26)
| Gate | Number | Status |
|---|---|---|
| Hot-pixel saturation | hot px = V > 0.45 and S > 0.25. Median S **0.45-0.75**, and at most **2 %** of hot px above S 0.95 | **CALIBRATED, PROVISIONAL** |
| Red look-alike outside contact | at most 2 % | proposal |
| Bright red | at most 10 % | proposal |
| Ink share | at least 30 % | proposal |
| Near-white | at most 0.5 % over the FX-off pass, for more than 0.2 s | proposal |
| World wash | non-effect luminance within ±10 % of FX-off | proposal |

Why the saturation gate (QUINN): independent frames separate cleanly. Good: Eclipse colour frames max 0.72, B08 0.59, Blaze 0.43-0.55. Bad: Black Heart take 1 at 0.90, the saturated red wash Orel rejected. Ink share and brightness do **not** separate good from bad. The earlier 0.55-0.88 proposal is **WITHDRAWN**.

**Minimum sample (QUINN round 3 + MAX, 12-26):** the hot-pixel saturation gate applies only when hot pixels are **at least 0.5 % of the frame**. Below that the row reads **"too few to measure"**. It is judged by eye and **never counted as a pass**, the same logic as the 3 % coverage blind spot. Reason: the round 3 aftermath stills had 115-617 hot pixels, and a median over that few is noise.

**Scene vs twin (ultimate scenes, PROPOSAL for QUINN):** every ultimate take is filmed twice, once with the full scene and once as the "twin" with the scene off (same cast, jet only, normal camera and lighting). The twin must still pass S1-S8 alone: the scene presents the attack, it never stands in for a weak effect (policy 05 L16: no shake, darkness or framing to hide weak VFX). The shortened version that other players see is graded from a second client.

## 3. Score and verdict
- Any hard gate failed = **FAIL**, and the film does not go to Orel.
- Any graded row at 0 = **FAIL**.
- 16 points max (12 when S8 is N/A). **At least 75 % (12 of 16, or 9 of 12) with no 0 = can go to Orel.** Below that = fix first. This is the same 9-of-12 bar as before, scaled for S7 and S8.
- The score is written in the take's manifest, row by row, with the frame or the measurement behind each number. A row that wasn't checked is written **NOT TESTED**, never 2.
- No take is called "better than B08" from the numbers. That is Orel's call.

## 4. Who fills what
| Row | Fills it | Evidence |
|---|---|---|
| H1-H13 (H12 with the art reviewer), S2, S3, S4 | QUINN (S3 measured on the FX-off pass; the art reviewer co-signs S3) | ffprobe, the coverage script on the same view, the waveform vs the contact frame |
| S1, S5, S6, S7, S8 | the art reviewer (separate from QUINN) | the peak frame, one frame per beat, at phone size |
| Final verdict | MAX sums it up; Orel decides | the manifest |

## Native Skill Preflight (Orel 2026-12-26 22:25Z rule; format `/mnt/project-files/mochi-proof/MANIFEST_SKILL_SECTION.md`)
| Skill (name, version or SKILL.md hash) | Files and lines read | What it decided here | Status |
|---|---|---|---|
| VFX Designer 2.2 (`vfx-designer`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\vfx-designer`, unreachable from the cloud) | its native QA (qa.py motion/picture) is the source QUINN's gates come from; not read by DANA | not opened |
| Rig Animator 1.0 (`rig-animator`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\rig-animator`, unreachable from the cloud) | N/A: does not apply to this doc | not opened |
| Blender 3D Modeler 1.4 (`blender-3d-modeler`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\blender-3d-modeler`, unreachable from the cloud) | N/A: does not apply to this doc | not opened |
| SFX Designer 1.5.0 (`sfx-designer`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\sfx-designer`, unreachable from the cloud) | S4 sound sync; the skill's own timing review not read | not opened |
| Cutscene Designer 1.0 (`cutscene-designer`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\cutscene-designer`, unreachable from the cloud) | H6 scene restore and scene-vs-twin; the skill not read, policy 05 L16 used | not opened |
| UI Designer 1.0 (`ui-designer`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\ui-designer`, unreachable from the cloud) | N/A: does not apply to this doc | not opened |
| Project skills brainstorming / plan-design-review / humanizer (`/mnt/project-files/skills/`) | not opened for this delivery (only their headers, on 12-19, for another task) | nothing | not opened |

1. **Skills read:** none of the six. They exist only on Orel's PC and cannot be opened from DANA's cloud session. Nothing here is taken from them, and nothing is marked from memory.
2. **Sources checked:** Orel's order `/mnt/project-files/stage0/STAGE0_ORDER_2026-12-25.md` item 9; `/mnt/project-files/stage0/ASSIGNMENT.md`; `CLAUDE.md` L50 and `CameraConfig.luau` L13 @ `7c729e86`; `07_Quality_Gates.md` L17-18; `05_Creative_Pipeline.md` L16; `MANIFEST_take2.md`; `/mnt/project-files/mochi-proof/MANIFEST_SKILL_SECTION.md`; QUINN's gate numbers 12-26 (relayed by MAX); the Dragon's Maw live-vs-frozen failure (MAX relay 12-26 23:00Z, footage not seen by DANA); `/mnt/project-files/dragons-maw-final/WORK_ORDER.md` (coordinator's rendering; Orel's full order is PC-only, not read by DANA). **Vault:** unavailable to DANA (no access from the cloud). **NOVA receipts:** none used.
3. **Deviations:** the order (policy 05 "Native Skill Preflight", `docs/production/nova/policies/05_Creative_Pipeline.md` @ `7c729e86`) says to inspect the original skill files before creative planning. Not done: they are PC-only. S2/S3 thresholds come from QUINN and DANA, not from the skill's qa.py (not read).
4. **Status per item:** H1-H13 Inspected (sources above); hot-pixel gate Reused (QUINN, calibrated, provisional); other S-row numbers Planned (proposals).
