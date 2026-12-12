# Fire Mage Meteor: V4 representative prototype — diagnosis and method

Status: PROPOSED (2026-12-12). Policy 09 hold: "Meteor Barrage V1–V3 rejected; no V4 until Orel approves a revised approach." This file is that revised approach. Scope: ONE representative meteor (cast → staff launch → descent → impact → dissipation → recovery). No barrage, no sound, no credits.

## 1. Why V1–V3 (and Tsunami V5–V8) failed

Evidence: `meteor_closeup_vs_ref060_v3.jpg`, `meteor_vs_flow_refs_v2.jpg`, `meteor_skills_tools_v2.md`, Orel's critiques, policy 07 worked example (b05).

| # | Defect Orel saw | Root cause (technique, not tuning) |
|---|---|---|
| D1 | Meteor = "asphalt plates on a lava sphere", Voronoi | Built as a **cell-fracture of a sphere**: flat planar cut faces, wide gaps, one glowing inner sphere. Ref 060 is the opposite construction: a **lumpy aggregate of rounded boulder nodules**, cracks are thin *surface* fissures with glow bleeding onto the rock. Refining a fracture (V2→V3: narrower gaps, chips) cannot turn it into an aggregate. Wrong base form. |
| D2 | Meteor reads as a small reddish blob in game | Size/ratio: ref 060 meteor ≈ 1.5–2× Mage height in frame; ours is a few studs and sits in bright sky with no dark-rock contrast. |
| D3 | Trail laser-like / flamethrower | Trail = Beam/Trail strip + native particles with **curly wisp sprites**. Strips read as lines; wisp sprites read as "squiggles", never as a coherent comet-head flame envelope (067). |
| D4 | Impact: black ink blobs, frame all red, no eruption | Smoke sprites are opaque and **spawn together with the fire**, so they swallow contact; no white-hot core; debris too many and too small to silhouette; global red grading (V1–V2). The eruption was emitted particles, never an authored shape. |
| D5 | Picture gate FAIL (near-black 18–28%, coverage 68–71%) | Daylight baseplate test scene, not the game's level lighting. Never a valid comparison with dark refs; also never a reason to darken. |
| D6 | "Skills only nominally used" (12-11 audit) | Skill steps were run around generic code (bmesh scripts, hand-tuned emitters) rather than producing the hero elements through the skills' authoring + gates. |
| D7 | Endless tweak cycles (21+ takes) | Each cycle tuned numbers on the same representation (policy 09: "fails again for the same reason → switch representation"). |
| D8 | Tsunami V7 rejected (Mantaflow billboard cards) | A wave is a broad, directional surface: camera-facing cards flatten it from behind/side. This is a property of the *subject*, relevant to choosing where flipbooks are allowed (see 2). |
| D9 | V1–V3 meteor sources not on any pushed branch | CLAUDE.md rule 13 risk: work lives only on the PC. Must be committed this pass. |

## 2. Methods considered

| Method | Artistic fit | Roblox / mobile | Verdict |
|---|---|---|---|
| Refine V3 fracture mesh again | Wrong construction (D1) | fine | Rejected (reuse of rejected method) |
| Native particles + wisp sprites | Squiggles, no coherent shape (D3/D4) | cheap | Rejected as primary; kept only for sparks/embers |
| Mantaflow fire/smoke → flipbook atlases, camera-facing | Excellent for **axially symmetric / volumetric blobs** (comet head, explosion column, smoke cap) — looks identical from every side view; poor for broad directional surfaces (Tsunami, D8) | 1024² atlas, 1–3 particles each → very cheap | **Chosen for fire/smoke volumes only** |
| Animated/deforming meshes (EditableMesh, bone-animated) | Good for shockwave ring, ground scar, crater lip | moderate | Chosen for ground-plane elements (simple tweened meshes, no EditableMesh) |
| Real 3D rock MeshParts (debris) | Required for dark fragments to have depth/silhouette (068) | 5–8 parts | Chosen; fewer, bigger, same rock material as meteor |
| In-Roblox volumetrics | — | not available / banned | Excluded |
| Raise particle/poly counts | — | — | Excluded by brief |

## 3. Chosen method (hybrid, each layer on the system that suits its shape)

1. **Meteor body — new construction (blender-3d-modeler, full native workflow incl. reference planes, qa --ref/--craft/--cheap, compare vs 060):**
   aggregate of 8–14 rounded, displaced boulder nodules (multi-scale noise, no planar cuts) fused into one mass → high-poly sculpt → retopo/decimate to ≤ 4k tris → bake Color/Normal/Roughness + a **crack mask** (thin fissures in the valleys between nodules + fine secondary cracks).
   Roblox build: **thin rock shell** MeshPart with SurfaceAppearance, cracks cut out via alpha (`AlphaMode.Transparency`), over a slightly smaller **Neon magma core** → fissures are genuinely recessed (parallax depth) yet thin and organic. Glow bleed via a soft additive halo particle (1). In-game diameter ≈ 1.3–1.6× Mage height.
   First Studio step: 10-minute A/B of this shell+core vs `AlphaMode.Overlay` on a Neon part; keep whichever reads better at gameplay distance.
2. **Flight envelope (vfx-designer):** Blender Mantaflow: fire+smoke emitted from a sphere in a domain with strong inflow (wind tunnel) → comet-head flame streaming back → offline render, side view, transparent 8×8 atlas (fire) + separate smoke-tail atlas. Roblox: 1 velocity-parallel flipbook particle locked to the meteor (envelope wraps the rock; rock stays readable) + a head-on radial glow card for views down the trajectory + smoke puffs (warm-lit grey, not black) shed behind that cool from amber to grey. Embers: native particles, small count.
3. **Impact, staged (vfx-designer; cues from 068):**
   t0 contact: white-hot flash sphere (Neon tween 0.06–0.1 s) + PointLight burst + ground flash ring.
   t0–0.5 eruption: Mantaflow explosion **vertical column** atlas (1–2 large flipbook particles), white-hot → amber.
   t0.05 debris: 5–8 large dark rock MeshParts (meteor material) on ballistic arcs through the bright column, short smoke trails; small molten sparks as native particles.
   t0–0.25 shockwave: flat ground ring mesh expanding fast + grey-brown dust flipbook puffs along the ground.
   t0.35+ smoke cap: baked smoke atlas, warm underside, rises **behind** the column; never before contact is read.
   residual: crater scar decal with cooling emissive cracks (amber → deep red → charcoal) + 2–3 small lingering flame flipbooks; fades by recovery.
4. **Cast (rig-animator):** keep FM5_Meteors v2 (staff grip and timing preserved); only adjust if the art review flags the cast beat. Launch = fireball from staff crystal skyward (keep V3 summon, re-skin with the same flame atlas).
5. **Presentation (cutscene-designer):** at most one restrained push + directional kick at impact; gameplay camera must stay readable; no hiding behind shake/bloom.
6. **Test scene:** the game's own arena/level lighting at default exposure (not the daylight baseplate) for the art comparison; the daylight scene is filmed too, as a robustness check.

## 4. Budgets (preliminary, mobile)

Meteor ≤ 4k tris, 3 maps ≤ 1024². Debris share one mesh set. Flipbook atlases: ≤ 5 × 1024² (flight fire, smoke tail, eruption, smoke cap, dust). Peak live particles per meteor ≤ ~60. Lights ≤ 2. Measured numbers go in QA.md.

## 5. Gates for the checkpoint

Technical QA (native: blender qa, vfx qa.py motion+picture, rig-animator bake checks) and **independent art review** (fresh subagent given only refs 060/067/068 + footage). Footage: normal gameplay camera, front, rear, side, elevated; native vfx-designer contact sheets per layer. Stop at the representative-prototype checkpoint.
