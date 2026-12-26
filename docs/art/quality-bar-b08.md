# Quality bar: B08 reference and the Dark Fire rules

**Status:** LO-STAGE0 item 5 (Orel's order 2026-12-25), DANA, branch only. English (internal).
**Palette ruling (Orel 2026-12-26 18:46Z):** law = **Dark Fire**. B08 stays the bar for **silhouette, peak and structure only**. It is **no longer a colour bar**: its pale-gold, white-cored flames and its dark stage are not targets.
**What this is:** the bar Orel judges by, placed in the repo so the team builds against it. It is a reference, not a recipe. Nothing here moves a gameplay number.
**Verified on:** main `7c729e86` (every repo rule below cites commit, path and line). Evidence labels: Inspected / Executed / Verified / HELD.

## 1. B08 (the reference take)
| Item | Value | Label |
|---|---|---|
| File | `/mnt/project-files/Reapers-Moon-Approved.mp4` (sha256 starts `30d43a60ec74e5c6`) | Inspected |
| Format | 1920x1080, 60 fps, 5.80 s | Executed (ffprobe) |
| Peak coverage | **19.18 %** of the frame (Orel's number) | Reused: `/mnt/project-files/MANIFEST_take2.md` "B08 comparison" table |
| Largest element | **17.74 %** of the frame (Orel's number) | Reused: same table |
| Metric | pixels with \|diff vs the first frame\| > 0.12 (any channel), 1 px morphological opening, measured on a 934x556 game view | Reused: `MANIFEST_take2.md` ("Same metric for both") |
| Peak frame | t = **0.783 s** (frame 47 at 60 fps): `docs/art/bar/b08_peak_t0783.jpg` (960 px wide) | Executed (DANA) |
| DANA reproduction | 18.63 % / 17.43 % at 934 px wide and 60 fps (Orel: 19.18 / 17.74). The gap of about 0.5 points comes from the crop: his view was 934x556, mine is the full frame scaled. **Orel's numbers stay the bar.** | Executed; QUINN to re-measure on the 934x556 crop |
| QUINN re-measure (12-25) | **18.83 % / 17.81 %** with the standard method (1.0a) | Executed (QUINN) |

### 1.0a Standard measurement method (every take, QUINN 12-25)
1. Frame 47 (0-based) for B08. For a take, use its own peak frame and frame 0 (or the cast's frame 0).
2. `ffmpeg ... -vf scale=934:556:flags=area`, on the whole frame (no crop).
3. Mask = the maximum channel difference from frame 0 > 0.12.
4. Binary opening with a 3x3 cross.
5. Coverage = the mask's share of the frame. Largest element = the largest 4-connected component, as a share of the frame.

**Bar of record:** Orel's 19.18 % / 17.74 %, tolerance about **±0.5 points**. QUINN's 18.83 / 17.81 and DANA's 18.63 / 17.43 are within it. Every take is measured with this method only.

### 1.1 Shape over time (DANA, 30 fps sample, same metric)
| Beat | Time | Coverage |
|---|---|---|
| Build-up | 0-0.70 s | 1.0-2.2 % (max 1.71 % before 0.70 s) |
| Peak | 0.73-0.80 s | 10 % -> **17.9 %** in 2 frames (about 8x the build-up) |
| Fall-off | 0.80-1.70 s | 15.7 % -> 1.6 % |
| Aftermath | 1.70-4.03 s | at most 7.4 %, low smoke and embers |
| Clean | from 4.03 s | under 0.5 % |

What this says: B08 keeps the build-up small, then hits a sudden peak about 8x larger, then clears. The take checklist (`docs/art/take-checklist.md`) makes "peak smaller than build-up = FAIL" an automatic fail.

### 1.2 Tone at the peak frame (RECORD ONLY, not a bar since 2026-12-26)
| Measure | B08 value |
|---|---|
| Effect luminance, median | 0.168 |
| Effect luminance, p95 | 0.504 |
| Effect saturation, median | 0.426 |
| Dark share (effect px with luminance < 0.18) | 59.8 % |
| Near-white (luminance > 0.9 and saturation < 0.25), % of frame | 0.14 % |
| Whole-frame mean luminance | 0.108 (a dark stage) |
| Bright effect px (luminance > 0.6), mean colour | RGB 247, 209, 138 = **pale gold #F7D18A** |

Label: Executed (DANA, script `/mnt/project-files/stage0/dana/b08_tone.py`, output `b08_tone_934.json` in the same folder). These are author numbers. QUINN's own tone gates (ember saturation, red blob, near-white, dark share) are named in `/mnt/project-files/MANIFEST_take2.md` "QUINN tone checks", but their thresholds live in the skill's qa.py on Orel's PC: **HELD**, so no threshold is quoted here.

## 2. Dark Fire (as written on main)
Source: `docs/production/nova/policies/05_Creative_Pipeline.md` L38-39 @ `7c729e86` (Verified). Same text in `/mnt/project-files/SKILLS_HOW_TO_WORK.md` "Fire Mage / Dark Fire direction".
1. Black ink and charcoal silhouettes.
2. Deep crimson and ember-orange heat.
3. Torn, tapered flame tongues with dark negative space between them.
4. Bright cores against dark outer layers.
5. Cooling to soot and smoke; molten cracks, scorch, volcanic debris.
6. A **brief** white-hot contact flash is allowed. **Persistent white, cream or washed flame bodies are not.**
7. It must read under normal game lighting. **The world is never darkened.**
8. Adapt the bundled Eclipse look; do not copy it.

**Scope:** on main the heading is "Fire Mage direction" (L38). Orel's 2026-12-26 ruling makes Dark Fire the palette law for **new effects** game-wide. Approved class effects are not recoloured unless he asks (OPEN scope point P1, `docs/art/art-direction.md` section 0). Policy 05 L38 still says Fire Mage only, a doc gap for MAX.

## 3. The conflict and how Orel ruled (2026-12-26)
| | B08 | Dark Fire |
|---|---|---|
| Hot colour | pale gold, white-cored (bright px mean #F7D18A, 1.2 above) | crimson and ember orange; white only as a brief contact flash |
| Stage | dark (frame mean luminance 0.108) | "the world is never darkened" (rule 7) |

**Ruling: Dark Fire wins on colour.** What binds every take now:
- From B08: coverage, largest element (1, 1.0a) and the shape over time (1.1): silhouette, peak and structure.
- From Dark Fire: the colour rules (2), for every new effect.
- Not binding: B08's tone (1.2), pale gold and dark stage.

## 4. How a take is compared to B08
Same metric, same view size (934x556 game view), and the frame-0 or FX-off reference stated. The numbers go into the take's manifest next to B08's. The comparison measures size, not craft: whether a take is "better" is Orel's call (as `MANIFEST_take2.md` says). Never claim a take beats B08 from numbers alone.

## Native Skill Preflight (Orel 2026-12-26 22:25Z rule; format `/mnt/project-files/mochi-proof/MANIFEST_SKILL_SECTION.md`)
| Skill (name, version or SKILL.md hash) | Files and lines read | What it decided here | Status |
|---|---|---|---|
| VFX Designer 2.2 (`vfx-designer`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\vfx-designer`, unreachable from the cloud) | its qa.py tone thresholds would bind 1.2; not read, so no threshold is quoted (HELD) | not opened |
| Rig Animator 1.0 (`rig-animator`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\rig-animator`, unreachable from the cloud) | N/A: does not apply to this doc | not opened |
| Blender 3D Modeler 1.4 (`blender-3d-modeler`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\blender-3d-modeler`, unreachable from the cloud) | N/A: does not apply to this doc | not opened |
| SFX Designer 1.5.0 (`sfx-designer`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\sfx-designer`, unreachable from the cloud) | N/A: does not apply to this doc | not opened |
| Cutscene Designer 1.0 (`cutscene-designer`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\cutscene-designer`, unreachable from the cloud) | N/A: does not apply to this doc | not opened |
| UI Designer 1.0 (`ui-designer`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\ui-designer`, unreachable from the cloud) | N/A: does not apply to this doc | not opened |
| Project skills brainstorming / plan-design-review / humanizer (`/mnt/project-files/skills/`) | not opened for this delivery (only their headers, on 12-19, for another task) | nothing | not opened |

1. **Skills read:** none of the six. They exist only on Orel's PC and cannot be opened from DANA's cloud session. Nothing here is taken from them, and nothing is marked from memory.
2. **Sources checked:** `/mnt/project-files/Reapers-Moon-Approved.mp4` (ffprobe + frames); `/mnt/project-files/MANIFEST_take2.md` (B08 table, metric, QUINN tone checks); QUINN's 12-25 method (relayed); `05_Creative_Pipeline.md` L38-39 @ `7c729e86`; `/mnt/project-files/SKILLS_HOW_TO_WORK.md` (Dark Fire section). **Vault:** unavailable to DANA (no access from the cloud). **NOVA receipts:** none used.
3. **Deviations:** the order (policy 05 "Native Skill Preflight", `docs/production/nova/policies/05_Creative_Pipeline.md` @ `7c729e86`) says to inspect the original skill files before creative planning. Not done: they are PC-only. Tone was measured with DANA's own script (`/mnt/project-files/stage0/dana/b08_tone.py`), not with the skill's qa.py.
4. **Status per item:** B08 numbers Reused (Orel, MANIFEST_take2); peak frame and tone Executed (DANA script) + Verified (QUINN re-measure 18.83/17.81 for coverage); Dark Fire rules Inspected (policy 05).
