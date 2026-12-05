# Benchmark review: Warrior in Stormguard + Skyfall with EnergyImpact

**For:** MAX, the character thread, the VFX thread and QUINN. English (internal review spec).
**Grounded in:** `docs/art/art-direction.md` and `docs/art/benchmark-a-warrior.md` (PR 249 branch), `VFXLibraryConfig.luau` and `VFXLibrary/Energy/EnergyImpact.luau` on that branch, and `ClassSkillConfig` (Skyfall).
**How it is judged:** only on QUINN's full, uncropped in-game Studio Play videos, BEFORE next to AFTER, on the real rig with set, weapon, VFX and sound (Orel 4.12). Every line is PASS / FAIL / NOT SEEN. A FAIL comes with a number or a config change, never "make it better".

**Video shots needed** (otherwise lines stay NOT SEEN): (1) idle and run, gameplay camera, town grass; (2) the same in the arena; (3) WB combo chain; (4) Skyfall x3 on a group of creatures, gameplay camera; (5) one Skyfall frame-stepped, or at 0.25x; (6) phone quality 1-3; (7) two players, one of them casting.

---

## 1. Character readability at gameplay camera distance (12-18 studs)

| # | Check | Pass when | Fix if it fails |
|---|---|---|---|
| 1.1 | Silhouette anchor | Big right pauldron, cape and long blade all recognisable in a still frame at phone size (hero about 150 px tall) | Pauldron scale up 10-15%; drop the competing left-side detail |
| 1.2 | One dominant feature | Nothing else competes with the pauldron (no second big shape) | Remove or shrink the competitor |
| 1.3 | Value bands | Dark 60-70%, mid 20-30%, glow under 10% of the body | Retint mid to dark; cut seam length |
| 1.4 | Hero vs town grass | Hero reads darker and cleaner than the grass behind it | Rim light first (`TankLookConfig.Rims` pattern, per class), not a darker world |
| 1.5 | Hero vs dark arena | Rim visible all around the outline | Rim SpotLight brightness up one step |
| 1.6 | Face | Eyes and brows readable in the close shot | Paint the eye whites at least 6 px wide on the 1024 map |
| 1.7 | Deformation | No cape or pauldron clipping in spin, lunge or the Skyfall jump | Split per bone, or pivot from the joint |

## 2. Colour hierarchy

| # | Check | Pass when | Fix |
|---|---|---|---|
| 2.1 | Max 3 hues + white | Gunmetal/black, storm navy, cyan #4DE8FF, plus small red #B0122A. No teal, no purple left (audit C4) | Name the piece; retint it to navy or black |
| 2.2 | Dark armour base | Shell reads gunmetal, not grey plastic | SurfaceAppearance on the set: metal 0.6-0.8, rough 0.35-0.5 |
| 2.3 | Glowing seams in the Storm family | Seams are cyan only, thin lines, never panels | Seam emissive down one step if they bloom into bands (bloom threshold 0.95) |
| 2.4 | Red stays solid | No red glow anywhere (red glow reads cream over grass, QUINN 3.12) | Move red out of the glow mask |
| 2.5 | Weapon matches | Blade edge white or cyan, no purple | Retint the weapon accent |

## 3. Impact phases (Skyfall landing)

Skyfall's hit is a 14 x 14 box (`ClassSkillConfig`, Damage 32, Cooldown 16). **The effect must tell the truth about that box.**

| # | Phase | Pass when | What I'll check in the config |
|---|---|---|---|
| 3.1 | Anticipation | During the jump, before landing, there is a readable tell (blade glow or trail). The impact is not the first thing you see | Skyfall's own windup is 0.6 s, so this is the kit's job, not EnergyImpact's |
| 3.2 | Impact | One clear frame: white core plus cyan rim, felt in sound and shake | Post (invert) `Frames = 2`, Shake `Strength = 1.4` |
| 3.3 | Readable radius | The ground ring ends close to the hit box edge (about 7 studs from the centre) | Ground `ShockRing` grows **To = 36** (diameter), which reads as about 2.5x the real hit area |
| 3.4 | Dissipation | Smoke, debris and decal fade within about 1 s and never cover the next action | Debris `Life = 1.1`, Decal `Life = 1.4` |
| 3.5 | Order | Flash, then shell and burst, then rings, then smoke. No two "big" layers peak on the same frame | Watch the frame-step shot |

## 4. Noise and brightness vs gameplay clarity (art-direction section 9-10)

| # | Check | Pass when | Pre-flag from the config |
|---|---|---|---|
| 4.1 | Hero never hidden over 0.15 s | The Warrior's outline is visible in every frame after 0.15 s | Core Glow flash **From 4 To 28, Life 0.18**. That is a frame-filling flash for longer than the limit |
| 4.2 | Full-screen flash under 0.1 s, once per attack | One flash, under 0.1 s | Post `Life = 0.3` with 2 invert frames, plus 3 Flash layers. Count them in the frame-step |
| 4.3 | Enemy telegraphs stay on top (hierarchy #1) | A red ground telegraph under the impact is still readable during dissipation | Decal `Size = 20` and smoke Bursts sit on the floor where telegraphs are |
| 4.4 | Phone tier 1 | Reads as the same effect with fewer layers, no frame drop | `Tiers[1].Scale = 0.5`; Budget phone `MaxActive = 4`, `ParticlesInFlight = 220` |
| 4.5 | Two players | The second player's impact doesn't blind the first | `PostStuds = 70`, `InvertMaxPerSecond = 2` |
| 4.6 | Repeat cost | Three Skyfalls in a row don't wash the screen | Light `Brightness = 6, Range = 28` (and `MaxLights = 2`) |

## 5. Consistency between the armour and the effect

| # | Check | Pass when | Fix |
|---|---|---|---|
| 5.1 | Same palette | The effect uses `Palettes.Storm` (Dark, Rim = cyan Edge, Core, Accent), the armour's exact cyan | One hex in both places (`WarriorFXConfig.Colors.Edge`) |
| 5.2 | Same shape language | Squares-on-triangle Warrior: spikes and wedges fit; round soft blobs don't | Swap a round layer for a wedge or a ring |
| 5.3 | Effect vs hero size | The effect is bigger than the hero for under 0.2 s, then smaller than the hero | Scale the long-lived layers, not the punch |
| 5.4 | Stormguard WN cards still fit | WN1-WN6 (picked B layers) and EnergyImpact look like one kit | Align the rim colour and the core white |

---

## Pre-flags before the videos (to confirm or drop on the AFTER video, not changes yet)

1. **The ground ring overstates the hit.** `ShockRing To = 36` vs a 14-stud hit box. Likely fix: `To = 36 -> 20`, plus the Tier-2 ring `To = 42 -> 24`. The ring then ends just past the damage edge.
2. **The core flash hides the hero for too long.** Glow flash `To = 28, Life = 0.18`. Likely fix: `To = 28 -> 16`, `Life = 0.18 -> 0.12`. Under the 0.15 s rule, and still a punch.
3. **Too many screen-level punches on one frame.** Post + 3 Flash layers + Shake 1.4 + Light 6. Likely fix: Post `Frames = 2 -> 1`, and either the ImpactLines flash or the StarBurst flash at Tier 3 only.
4. **The floor clutters telegraphs.** Decal `Life = 1.4 -> 0.9`, and the smoke Bursts' `Life 0.9` stays.

I don't change anything from the config alone. **Every one of these waits for QUINN's AFTER video**, and the frame-step shot decides 2 and 3.

---

## Self-check (DANA)

1. **Does it answer the ask?** Yes: a pass/fail list for the five areas, grounded in the two art docs, with the fix type next to each line. Plus four pre-flags read from the actual config, so the video review starts with hypotheses, not opinions.
2. **What's missing?** The videos. Until they are in `/mnt/project-files/side-by-side/` (the folder doesn't exist yet), the character lines (1.x, 2.x) can't even be pre-flagged: the set is still being rebuilt.
3. **Already exists / risk?** The art direction exists, and this applies it. **Risk:** a checklist this long turns into box-ticking. The four lines that matter most to Orel's eye are 1.1, 2.1, 3.3 and 4.1. If time is short, those four first.

---

## Round 1 verdict: AFTER video (12-05)

Sent to the VFX thread (E) and to MAX for BOB and ARI (A).

| # | Checklist line | Finding | Correction |
|---|---|---|---|
| E1 | 2.1, 2.4 | First 2 frames: red ring, red lightning, black star, pink wash. The kit's own Skyfall impact stacks with EnergyImpact | Skip `Impact = "Heavy"` (WarriorFXConfig L57) and the `Skyfall_Base` flipbook (WarriorFlipbookConfig L507) while the EnergyImpact binding is active; keep the Swing |
| E2 | 4.1 | Cyan Shell dome hides the hero for about 0.4 s | Shell Life 0.45 -> 0.25, To 12 -> 8 |
| E3 | 4.1 | Core flash too big and too long | Glow To 28 -> 16, Life 0.18 -> 0.12 |
| E4 | 4.2 | Two invert frames | Post Frames 2 -> 1 |
| E5 | 3.3 | Ring overstates the 14-stud hit | ShockRing To 36 -> 20; Tier-2 42 -> 24 |
| E6 | 5.2 | Grass-green cube debris reads cheap | Count 8 -> 4, Size 1 -> 0.6, Size2 2 -> 1.2, Speed 24 -> 16, gunmetal tint, wedge shards |
| E7 | 3.4, 4.3 | Cracks stay about 1.5 s | Decal Life 1.4 -> 0.9 |
| A1 | 2.2 | Plates read silver | Gunmetal about #1A1D24, metal 0.7, rough 0.4 |
| A2 | 2.3 | Seams only on the suit | Thin cyan #4DE8FF emissive lines on the plates |
| A3 | 2.1, 2.5 | Purple weapon guard | Gunmetal with a cyan or white edge |
| A4 | 1.7 | Vertical squash (QUINN) | 1.2x vertical about the hips, re-check feet |
| A5 | 1.1, 1.2 | Pauldrons the same size | Right +15%, left -10% |

**Not VFX:** the dark block at 1.9 s comes before the cast at 2.0 s. It is a townsperson near the camera. Refilm with townsfolk off.
**Still NOT SEEN:** 0.25x frame-step (3.5), phone tiers (4.4), two players (4.5), Skyfall x3 (4.6).
**Priority:** E1, A1, A3, E2.
