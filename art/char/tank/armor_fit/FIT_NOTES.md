# Tank armour set: isolated fit test (17.11.2026, ARI)

**Status:** preview only.
- No export, no Roblox import, no upload, no game files changed.
- The source set stays untracked in `art-inbox/tank-armor-set/`.
- The work file `tank_armor_fit.blend` and the sheets in `renders/` are local and not committed.

**Inputs:**
- `CANDIDATE-TankArmorSet-ARMOR-ONLY-2026-11-17.glb`: 16 regions, 81 meshes, 5 untextured materials, about 11,900 tris, no skin or animation.
- The tank rig `assets/char/tank/char_tank_rig.fbx` (main b919d20). Its body mesh is unchanged.

## Method (`fit_armor.py`)

Each region stays a separate object group: interchangeable, never joined to the body. Each group is parented rigidly to one bone.

**One transform per region:**
1. The set has no skeleton, so the source segment (joint plus axis) is estimated from the set's own region boxes.
2. That segment is rotated onto our bone.
3. Length is scaled by the set scale **S = 2.2**: the set's neck-to-hip 0.968 is mapped onto our 2.128 studs.
4. Width and depth get a per-region **girth factor**, from the tank's measured cross-section.
5. The result is translated to the matching point on the bone.

**Girth targets:**
- Thighs, shins, chest, back: the body's median radius × 1.08.
- Pieces that must cover a plate already baked into the Tripo body (shoulders, forearms, knees, boots): the body's 80th-percentile radius × 1.08.

**Bone mapping** (L/R = the wearer's sides, left = +X):

| Region | Bone | Girth (width / depth) |
|---|---|---|
| Chest (incl. belt) | UpperTorso | 1.40 / 1.27 |
| Back | UpperTorso | 1.26 / 1.25 |
| Hip_L / Hip_R | LowerTorso | 1.00 / 1.15 |
| Thigh_L / Thigh_R | LeftUpperLeg / RightUpperLeg | 1.20 |
| Knee_L / Knee_R | LeftLowerLeg / RightLowerLeg | 1.70 (cap) |
| Shin_L / Shin_R | LeftLowerLeg / RightLowerLeg (anchored at the ankle) | 1.20 |
| Boot_L / Boot_R | LeftFoot / RightFoot (upright, sole on the floor) | 1.61 / 1.37 |
| Shoulder_L / Shoulder_R | LeftUpperArm / RightUpperArm | 1.62 / 1.56 |
| Forearm_L / Forearm_R | LeftLowerArm / RightLowerArm | 1.70 (cap) |

**Try history:**
- Try 1 grew each piece until less than 2% of it sat inside the body. It ballooned to 1.6-1.9×. Rejected.
- Try 3 is the delivered fit.

## Checks

**Body inside the armour:** % of armour vertices inside the body mesh, with the deepest penetration, at rest. Arms-up, stride and crouch give similar figures; the full table is in the session report.

| Region | Inside | Deepest | Reason |
|---|---|---|---|
| Knee | 56-59% | 0.22 | the baked spiked knee guards |
| Boot | 37-50% | 0.21-0.25 | the baked boots |
| Back | 25% | 0.36 | the baked back plate / hump |
| Shoulder | 21-26% | 0.19-0.21 | the baked pauldron |
| Thigh / Shin | about 20% | 0.11-0.18 | |
| Forearm | 15-16% | 0.16-0.17 | |
| Chest | 13% | 0.32 | |
| Hip | 5% | 0.08 | |

**Shoulders in poses:**
- At arms-up 120° and in the crouch, the shoulder pads swing with the upper arm, up to 0.46 deep.
- Pads parented to UpperArm lift off the shoulder top. Parenting them to UpperTorso keeps them on the shoulder but lets the arm clip through.
- A real fit needs a two-part pad, or a 50/50 blended parent (a constraint), which a rigid Roblox attachment can't do.

**Back maces:** proxies built from the ModelSwapConfig offsets.
- MaceL clears the back and chest pieces by 0.11.
- MaceR intersects by about 0.07 at Z 0.9. Moving it to Z ≥ 1.0, or thinning the back plate, would clear it.
- The proxy positions are approximate, because the in-game mount is relative to the hidden R15 avatar's UpperTorso.

**Against NOVA's PNG:**
- Same regions, banding and colours. No geometry mismatch seen.
- The bright cyan chest core in the PNG is a viewer light, not in the export.
- The PNG's dark upper-arm tubes are the display mannequin (excluded). The set has no upper-arm piece.

## Limits and conflicts

1. **Baked armour.** The Tripo tank body already wears full armour: pauldrons, chest plate, bracers, spiked knee guards, boots, back plate, tabard.
   - The new set either sits over it, which makes the silhouette bulkier (factors 1.2-1.7), or intersects it.
   - Visible pokes in the sheets: the knee spikes, the tabard below the belt, the back plate edges.
   - A clean result needs a tank body without baked armour, as a separate body asset. This fit does not change the body.
2. **Proportions.** The set was modelled on a slim mannequin with straight legs. The tank's wide A-stance and thick limbs need the per-region girth factors above.
3. **Rigid pieces only.** Nothing deforms across a joint, so there are gaps at the elbow, between knee and thigh, and between shin and knee. Cloth-like or spanning parts would need skinning, and Roblox layered-clothing compatibility is not established.
4. **Game use.** The pieces would ship as separate accessories, one per region, each welded to its bone.
   - Shoulder pads need the parenting decision in the shoulder note above.
   - Counts: about 11,900 tris for the full set on top of the 11,423-tri body.

---

# REV B (Orel 17.11 20:53): overlay over the ORIGINAL body, refined so the baked armour does not show

The body is unchanged. Only the set's pieces were re-fitted, on a copy (`tank_armor_fit_revB.blend`, local). Reproducible with `fit_armor.py`: load the snug fit, then `recipe_revB()`.

## What changed

1. **Inside-out pieces fixed.** In this set, `Forearm_shell`, `Forearm_stripe` and `Forearm_stripe_glow` (L/R) had every face pointing inward. Other pieces have mixed normals. The three.js viewer hides this (double-sided materials); Roblox MeshParts are single-sided, so they would render inside out. These 6 meshes were flipped on the copy.
2. **Conform outward instead of inflating.**
   - Uniform girth growth (the `refine()` try) hit a 2.6x cap and still poked.
   - `conform()` moves only the parts of a piece that the body would poke through. For each vertex, it casts a ray from the region's limb axis through the vertex, considering only the region's own limb and its neighbours (`NEAR_BONES`).
   - If the body's outer surface lies beyond the vertex, the vertex moves out to that surface + `GAP` 0.04.
   - Pushes reach at most `REACH` 0.6, and each push is shared over a `SPREAD` of 0.32 so shells, plates and trims move together.
   - The knees, thighs and boots are also conformed in the crouch and stride poses. The back and chest are also conformed in the stride.
3. **Two-part shoulder.**
   - The `ShoulderCap_L/R` group (`Shoulder_dome`, `Shoulder_trim`, `Shoulder_trim_glow`) is mounted on **UpperTorso**.
   - The sleeve (`Shoulder_lame_1/2`) stays on the **UpperArm**.
4. **Real Storm Maces** replace the proxies.
   - Geometry: the part list of `src/server/Services/StormMacesBuilder.luau`, at Scale 0.8.
   - Mount: `ModelSwapConfig.WeaponAttach.Tank`.
   - The untrusted installer in `art-inbox/stormmaces` was not read or run.

## Visible poke-through

**Metric:** orthographic rays in 4 views (front, back, left, right) per pose.
- For each pixel, the first armour hit gives the region.
- It counts only if it lies on the camera-facing half of that region's limb, so the outer surface is what the viewer sees.
- It is a poke when that region's OWN limb (`NEAR_BONES`) is hit first. Another limb passing in front is normal occlusion, not a poke.

| Region | Rest before | Rest after | Worst pose before | Worst pose after |
|---|---|---|---|---|
| Back | 8.2% | 1.9% | 16.2% | 6.6% |
| Boot_L | 40.1% | 5.2% | 40.0% | 5.8% |
| Boot_R | 58.4% | 5.5% | 61.5% | 13.5% |
| Chest | 6.8% | 1.0% | 11.1% | 4.9% |
| Forearm_L / R | 18.5% | 0.0% | 20.9% | 0.1% |
| Hip_L / R | 4.2% | 0.0% | 6.0% / 2.5% | 0.0% |
| Knee_L / R | 45.6% | 0.0% | 53.8% / 51.7% | 3.0% / 2.6% |
| Shin_L / R | 20.1% | 0.1% | 19.8% | 0.7% / 1.2% |
| Shoulder (sleeve) L / R | 14.4% / 21.3% | 0.5% / 0.8% | 22.2% / 14.8% | 0.2% / 1.2% |
| ShoulderCap L / R | (part of Shoulder) | 1.0% / 1.4% | - | 24.4% / 22.5% (arms up 120°) |
| Thigh_L / R | 20.9% | 0.9% / 1.4% | 16.8% / 16.6% | 1.4% / 2.1% |

- "Before" is the snug fit (`renders/`). "After" is `renders_revB/`. The worst pose is the maximum over arms-up 120°, stride and crouch.
- **Boots:** the remaining ~5% at rest is a thin line at the boot collar and sole. The stride's 13% on the right boot is the flexed foot.
- **Shoulder cap against the arm raise:** right cap 1.4% at 45°, 2% at 60°, 9% at 90°, 23% at 120°. The left cap reaches 9-10% from 45°.

## Shoulder: the trade-off

- **Two-part (cap on UpperTorso):** the shoulder top stays covered in every pose, but from about 60-90° of arm raise the arm passes through the cap.
- **One-piece (pad on UpperArm):** no clipping, but the pad lifts off and shows the baked pauldron.
- **Recommended in game:** the two-part pad, with the cap's CFrame driven at runtime halfway between UpperTorso and UpperArm (a lerp each frame, in code: BOB). It isn't possible with rigid bone mounts alone.
- **Also cluttered:** in the stride and crouch, the thin trim hoops on the cap and sleeve read as loose rings. They're a candidate to drop or merge in the next pass.

## Back maces (real geometry)

| Mount (UpperTorso Offset Z) | Overlap with armour and body |
|---|---|
| Current: MaceR 0.9, MaceL 1.3 | MaceR overlaps the Back, Chest, right shoulder cap and sleeve, and the BODY; MaceL overlaps the left cap and sleeve |
| Body only, no armour, needed | about 1.45 for both |
| With this set, needed | **MaceR Z 1.65, MaceL Z 1.90** |

- With this set, no overlap in any of the 4 poses: the closest gap is 0.04 for MaceR and 0.29 for MaceL. MaceL is kept 0.25 behind MaceR so the crossed hafts don't touch.
- **Caveat:** the in-game mount is relative to the hidden R15 avatar's UpperTorso part. Here it is taken at the midpoint of our UpperTorso bone. Even the bare body needs about 1.45, which suggests the in-game torso reference sits further back than assumed, or that today's maces already clip the tank's back hump. BOB/QUINN should confirm the bare-body gap in Studio. The armour adds about +0.15-0.20 to whatever the bare body needs.

## REUSABLE SPEC: a set that drops in without refitting the body

### Naming
- Objects: `Set_<SetName>_<Region>[_<L|R>]`, for example `Set_Storm_Knee_L`. L/R are the wearer's own sides.
- Sub-meshes: `Set_<SetName>_<Region>_<part>[_<L|R>]`.
- Regions: `Chest` (incl. belt), `Back`, `Hip`, `Thigh`, `Knee`, `Shin`, `Boot`, `ShoulderCap`, `Shoulder` (sleeve), `Forearm`. Optional extras: `Helmet` (Head), `Tabard` (LowerTorso).

### Region → bone (rigid mount, one per region)

| Region | Bone |
|---|---|
| Chest, Back, ShoulderCap | UpperTorso |
| Hip, Tabard | LowerTorso |
| Thigh | Left/RightUpperLeg |
| Knee, Shin | Left/RightLowerLeg |
| Boot | Left/RightFoot |
| Shoulder (sleeve) | Left/RightUpperArm |
| Forearm | Left/RightLowerArm |

### Frame and units, as delivered
- Y up, front -Z, wearer's left = -X (the Roblox/FBX frame; see BODY_STUDY.md).
- Real stud scale, OR a declared neck-to-hip span so a single set scale can be computed.
- Each region's pivot at its joint: Chest/Back at the waist, Thigh at the hip, Knee/Shin at the knee, Boot at the ankle, ShoulderCap/Shoulder at the shoulder, Forearm at the elbow.

### Geometry rules
- Every piece is a separate object, never joined to the body.
- Normals point OUTWARD and faces are closed or single-sided-safe. Roblox renders one side; the inside-out pieces in this set show why this matters.
- No piece spans a joint. Knee pads and boot collars overlap the next segment instead.
- Shoulders always come in two parts: the cap and the sleeve.

### Fit procedure (the same for every set)
1. Scale the set once, S = (body neck-to-hip) / (set neck-to-hip).
2. Map each region by its own frame onto its bone.
3. Snug girth to the body's median radius (80th percentile for regions over baked plates).
4. `conform()` at rest, then in the poses that bend that joint (crouch for knees, thighs and boots; stride for thighs, knees, boots, back and chest).
5. Check `poke_rays()`. Target: <= 2% at rest, <= 5% in poses, excluding the shoulder cap at more than 60° of arm raise.
6. Check the back carry with the real weapon geometry and the WeaponAttach offsets. Report any offset change; never move the body.

### Budget
This set is about 11,900 tris. Future sets should aim for <= 8k, on top of the 11,423-tri body.

### Body-specific data (tank)
- Height 5.75, hips at 0, feet at -2.76.
- Measured radii per bone are in `body_radius()`.
- A different body (another class) only needs its own `NEAR_BONES` check and the same recipe.

---

# REV C (shape-quality pass, 17.11.2026)

The body is unchanged. Work file: `tank_armor_fit_revC.blend` (local). Every earlier attempt is kept in `_superseded/`. The final recipe is the take-6 block of calls (`fix_normals`, `drop_hoops`, `conform_affine(kmax=1.3)`, `conform_smooth`, `split_shoulders`, `build_maces`), starting from the snug fit.

## What changed against REV B

1. **Normals at the source copy.** All 81 meshes are open shells, none closed. Each got a consistent winding (`recalc_face_normals`), then flipped as a whole where most of its area faced the limb axis. 9 meshes were flipped (REV B flipped only 6).
2. **Shape-preserving fit first:** `conform_affine`.
   - Each region gets ONE radial scale about its limb axis. It is the 93rd percentile of what the body needs over rest and the poses that bend that joint, capped at 1.3.
   - Values: Chest 1.06, Hip 1.04, Back 1.11, Shoulder 1.16-1.20, Forearm 1.24, Knee/Shin/Thigh/Boot 1.30 (cap).
   - Pieces keep their shape and crisp silhouette.
3. **Small residual push only:** `conform_smooth`, REACH 0.35 instead of 0.6.
   - A Gaussian soft-max push field (sigma 0.35; 0.45 for chest/back).
   - Edge-Laplacian relax, 15 passes; 30 for chest/back, with no floor so their side edges can't throw shards.
4. **Dropped from the preview** (hidden, not deleted): the thin hoops `Shoulder_trim`, `Shoulder_trim_glow`, `Knee_band`, and the sleeve lames `Shoulder_lame_1/2`, which read as tyres around the arm in poses. So the shoulder is now the cap only, on UpperTorso.
5. **`Boot_sole` is never scaled or pushed.** Scaling it about the vertical axis turned it into a flat disc.

## Poke-through, REV B → REV C (same ray metric)

| Region | Rest B | Rest C | Worst pose B | Worst pose C |
|---|---|---|---|---|
| Back | 1.9% | 0.4% | 6.6% | 4.8% |
| Boot_L | 5.2% | 3.4% | 5.8% | 4.9% |
| Boot_R | 5.5% | 5.3% | 13.5% | 13.0% |
| Chest | 1.0% | 1.7% | 4.9% | 4.8% |
| Forearm_L / R | 0.0% | 0.2% / 0.1% | 0.1% | 0.5% / 0.4% |
| Hip_L / R | 0.0% | 0.0% | 0.0% | 0.0% |
| Knee_L / R | 0.0% | 0.0% | 3.0% / 2.6% | 2.9% / 6.2% |
| Shin_L / R | 0.1% | 0.0% | 0.7% / 1.2% | 0.9% / 1.1% |
| ShoulderCap_L / R | 1.0% / 1.4% | 2.1% / 2.5% | 24.4% / 22.5% | 32.4% / 31.8% (arms up 120°) |
| Thigh_L / R | 0.9% / 1.4% | 0.5% / 1.0% | 1.4% / 2.1% | 0.4% / 2.2% |

**Against the spec (≤ 2% rest, ≤ 5% poses):**
- **Met:** back, chest, forearms, hips, knees (left), shins, thighs, boot (left).
- **Not met:**
  - Boot_R: 5.3% rest, 13% when the foot flexes in the stride.
  - Knee_R: 6.2% in the crouch.
  - Shoulder caps: about 2.3% at rest; when the arm rises the arm passes through the cap, and with the sleeve gone that's now 32% at 120°. They need the runtime mid-rotation mount (see REV B).

## Look (sheets in `renders_revC/`)

**Better:**
- The knees are smooth rounded guards, no crumple.
- The thighs and shins are smooth.
- No loose trim hoops.
- No sleeve tyres in the stride or crouch.
- The boot soles keep their shape.

**Still to judge:**
- The knee guards and the boot uppers are bulkier and rounder ("tyre-like") than NOVA's design, a result of the 1.3 radial scale.
- A few thin dark slivers at the chest sides next to the arms.
- The forearm guards are large rings.

The honest trade-off: crisp design shape vs. covering the bulky baked body. REV C sits closer to "smooth and clean" than REV B. A set modelled for this body's proportions (or the Tripo alternative) would avoid both.

## Equipment item grouping (Orel, 17.11)

- **Item "Legs"** = Thigh + Knee + Shin + Boot, L and R together. One equipment item that swaps as a unit.
- The meshes stay regional and keep their bone mounts: Thigh → UpperLeg, Knee/Shin → LowerLeg, Boot → Foot. Nothing is welded across the knee.
- No other slot rules are defined here.

---

# REV D (local piece refit, START SMALL: left Legs + left shoulder, 17.11.2026)

The body is unchanged. Work file: `tank_armor_fit_revD.blend` (local). Source, REV B and REV C are kept; try 1 (knee slid down the shin) is in `_superseded/`.

## Method

Each region (its shell and ALL its trims; nothing dropped) gets ONE local affine in its own frame (lateral / front / along the limb): 3 offsets + 3 scales about its centroid, so the piece stays affine-equal to the GLB design.

**Bounds:**
- Offset ≤ 0.20 lateral/front and ≤ 0.15 along the limb, so pieces stay on their joint.
- Scale 0.85-1.6.

**Search:** a coordinate search minimising 1.5 × rest poke + the mean poke over the bend poses + a design-change penalty (25 × Σ|ln s| + 30 × |t|).

**Poses:**
- Legs: stride and crouch.
- Sleeve: up 90/120 and stride.
- Cap: up 90/120.

**Shoulder:** cap (dome + trims) + sleeve (lames), both kept.
- The cap rides `CapPivot_L`: UpperTorso fully plus HALF the upper-arm rotation (quaternion slerp about the shoulder joint).
- This is the preview of the runtime mount BOB would code.

**Smooth read:**
- An angle-limited bevel (40°, 0.025, 2 segments), weighted normals and smooth shading. No subdivision.
- Cost: left Legs + left shoulder go from 2,344 to 3,440 tris (+47%).

## Results (left side, after smoothing)

| Piece | Design change | Rest | Stride / up90 | Crouch / up120 | Verdict |
|---|---|---|---|---|---|
| Shoulder sleeve L | +7% depth, 0.15 back | 0.1% | 0.9% / 2.9% | 2.1% (up120) | **fits** |
| Shoulder cap L | 0.18 out, 0.18 back | 0.0% | 3.0% (up90) | 8.7% (up120) | fits to 90°; 120° needs the runtime half-rotation mount |
| Shin L | greave 22% wider | 1.3% | 1.2% | 0.4% | **fits** |
| Boot L | 31% longer front-back, 0.15 back, 0.12 down | 2.9% | 5.7% | 1.9% | CONFLICT, small |
| Thigh L | moved 0.12 out, 0.18 forward (no scale helps) | 7.8% | 3.1% | 2.4% | CONFLICT |
| Knee L | 19% wider, 0.18 forward | 5.2% | 6.5% | 27.8% | CONFLICT |

## Conflicts: piece, obstruction, smallest design trade-off (proposed, NOT applied beyond the bounds)

1. **Knee.**
   - **Obstruction:** the baked spiked knee guard. It protrudes about 0.3-0.4 in front of the shin and sweeps forward again in the crouch.
   - **Trade-off options:**
     - (a) a deeper, larger cop: about 1.35× wide/deep and pushed 0.25 forward, so it reads as a bigger knee cop, the same design language;
     - (b) keep the design size and accept the spike showing in deep crouch only.
2. **Thigh.**
   - **Obstruction:** the baked front tabard and the thigh plates sit outside the set's front-only thigh plate.
   - **Trade-off options:**
     - (a) widen the plate so it wraps about 25% further round the thigh;
     - (b) a matching tabard/faulds piece in the set's style (a design ADDITION, so Orel's call).
3. **Boot.**
   - **Obstruction:** the baked boot's long toe cap.
   - **Trade-off:** a boot 31% longer front-back (already in REV D; rest 2.9% vs the 2% spec). Accept, or lengthen about 5% more.
4. **Cap/sleeve gap.** At rest the cap and sleeve now sit at slightly different offsets (the dome rides 0.18 out over its band). Next pass: tie their offsets so the dome seats on the lames.

## Tri budget (lightweight)

The bevel route is +47%; applied to the whole set that is about 17.5k tris. Proposal for the game:
- smooth-shaded normals only (weighted normals, 0 extra tris);
- the 2-segment bevel only on each piece's outer silhouette edges (about +15%);
- target ≤ 13.5k for the full set, or ≤ 8k with a decimate pass on the flat trims.

---

# REV D full set (Orel's picks, 17.11.2026)

Work file: `tank_armor_fit_revD.blend` (local). The start-small file is in `_superseded/`. The body is untouched; all trims and sleeves are kept.

## Applied

**Left side:**

| Piece | Change |
|---|---|
| Knee | (a) 1.35x wide/deep, 0.25 forward |
| Thigh | (a) wrapped 25% further round the thigh, an angular wrap (a flat lateral 1.25 scale made it worse: 10.7%) |
| Boot | 1.31x longer front-back, then x1.05 |
| Shin | 1.225x |
| Sleeve | +7% depth |
| Forearm | +7% depth, small offsets (refit) |

**Shoulder cap and sleeve:** TIED to one offset (0.18 out, 0.18 back, 0.09 down) so the dome seats on its band.

**Right side:** the left parameters mirrored, with the lateral sign checked by measurement. The right boot is an exact mirror of the fitted left boot.

**Chest and back:** bounded local refit, offsets only. Chest 0.09 forward; back 0.15 back.

**Shoulder cap runtime mount (preview):**
- The cap rides `CapPivot_L/R` about the shoulder joint.
- It follows UpperTorso fully, plus the upper arm's rotation relative to the torso: per world axis, 0.85 sideways raise (Y), 0.3 forward/back swing (X), 0.4 twist (Z).
- A single 50% or 80% follow failed: 50% clips at 120°, and 80% swings the dome over the face in a crouch.
- For BOB: compute the arm's rotation relative to UpperTorso, scale its axis-angle components by (0.3, 0.85, 0.4) in the torso frame, and apply that to the cap about the shoulder joint each frame.
- Bug fixed on the way: pose deltas now include the rig's own move in the crouch.

**Game smoothing:** weighted normals + smooth shading on every piece, plus a 1-segment 0.02 bevel on creases over 70°, only on shells (not on glow/stripe/trim/rim/band/chevron/lame strips). **Total 13,270 tris** (source 11,884; target 13.5k met).

## Poke-through, full set

| Region | Rest | Worst of stride/crouch/up90/up120 |
|---|---|---|
| Shoulder cap L/R | 0% | 1.3/1.6% |
| Sleeve L/R | 0% | 0.6% |
| Forearm L/R | 0.2% | 1.0% |
| Shin L/R | 1.1/1.5% | 1.1/1.9% |
| Knee L/R | 1.5% | **19% (deep crouch only)** |
| Hip L/R | 2.1% | 4.5/1.3% |
| Back | 2.0% | 9.9% (arm up) |
| Chest | 2.8% | 4.6% |
| Boot L/R | 3.2/3.3% | 5.5% / **17.8% (right foot flexed back in the stride)** |
| Thigh L/R | **4.6%** | 6.8% |

**Within the spec (≤ 2% rest, ≤ 5% poses):** caps, sleeves, forearms, shins.

**Close:** chest, hips, back at rest.

**Not met:**
- Thighs: 4.6% at rest, even with the 25% wrap; about 40% would be needed.
- Boots: about 3.3% at rest.
- Knees in the deep crouch.
- The right boot in the stride.
- The back with the arms up.

## Real maces at the RIGGED mounts (main 482033b, Studio-tuned)

| Pose | Overlap |
|---|---|
| rest, crouch, up90 | none |
| stride | MaceR overlaps (51 triangle pairs) |
| up120 | MaceR overlaps (27 triangle pairs) |

The mounts were not changed. The collision is with the right shoulder cap/sleeve region, which this set adds. Options: a slightly smaller right cap, or a small mount tweak (BOB/QUINN in Studio).

## Look

- **Better than the original fit:** no crumple; trims kept; the shoulder seated and articulated.
- **The trade-off Orel chose:** the knee cop at 1.35x reads as a large rounded ring ("tyre") around the knee.
- **Thighs:** they read wider.
- **Crouch:** the cap trims still frame the head, as they do in the original design's crouch.

---

# REV D2 (Orel's picks on REV D full, 17.11.2026)

Work file: `tank_armor_fit_revD2.blend` (local). REV D stays in `tank_armor_fit_revD.blend`. Sheets: `renders_revD2/`. The body is untouched.

## Thigh: meets ≤ 2% at rest
- A symmetric 40-50% wrap did NOT help: rest stayed 5.3%. The residual was at the plates' INNER edges, where the baked tabard hangs in front of them between the legs.
- What works is an asymmetric angular wrap: the outer side 1.4x (about 40% further round, as Orel picked), and the inner edge pulled in 0.85x so it stays clear of the tabard.
- Result: Thigh L/R 1.45 / 1.31% at rest, ≤ 2.0% in the stride and crouch. Spec met.

## Shoulder caps vs MaceR
- Correction to the REV D report: MaceR touches the wearer's LEFT cap, not the right. Its grip end sits on the left side (Roblox offset X -0.63) and its head crosses to the right.
- A 5% smaller cap clears it in every pose (gap ≥ 0.05). Both caps are now at 0.95x so they stay symmetric.
- Cap show-through ≤ 1.9% (L) / 3.0% (R) in the poses.
- Real maces at the rigged mounts: 0 overlaps in rest, stride, crouch, up90 and up120. No mount change needed.

## Cap mount for BOB (runtime)
The cap is mounted on a pivot at the shoulder joint (the UpperArm bone head):
- it follows **UpperTorso fully**;
- plus the arm's rotation RELATIVE to UpperTorso, scaled per torso-frame axis:
  - **sideways raise (about the front axis): 0.85**
  - **forward/back swing (about the lateral axis): 0.30**
  - **twist (about the vertical axis): 0.40**
- Implementation: take `rel = UpperTorso⁻¹ · UpperArm` and convert it to axis-angle (axis × angle). Scale the components by (0.30 lateral, 0.85 front, 0.40 vertical) and convert back to a rotation. Then `cap = UpperTorso · rotation about the joint`, every frame.
- A single follow factor fails: 0.5 clips at 120°, and 0.8 swings the dome over the face in a crouch.

## Knee: NOT changed. Clarification needed first
- `renders_revD2/KNEE-WHICH-DESIGN.png` shows what each "knee" is:
  - The **spiked cop with the Y strap is the TANK BODY's own baked armour**. It is what showed through in the "before" sheet.
  - **NOVA's set knee piece is itself a rounded ring-shaped cop with a band.** The "tyre" is NOVA's design, and 1.35x made it read bigger.
- Options, for Orel:
  - (A) No set knee cop: the body's own spiked knee + Y strap stays visible. Legs = Thigh + Shin + Boot over the body's knee.
  - (B) A NEW set knee piece that copies the spiked-cop + Y-strap form, in the set's materials (violet/black with cyan glow), placed over the baked spike. This is modelled here; no generation.
  - (C) NOVA's knee cop at its original size, the smaller ring. The spike shows around it (about 46% at rest).

## Full-set numbers (rest / worst pose)

| Region | Rest | Worst pose | Spec |
|---|---|---|---|
| Thigh | 1.3-1.5% | 2.0% | met |
| Shin | 1.1-1.5% | 1.9% | met |
| Forearm | 0.2% | 1.0% | met |
| Sleeve | 0% | 0.5% | met |
| Caps | 0% | 1.9 / 3.0% | met |
| Knee (REV D 1.35x, pending the choice above) | 1.5% | 19% (deep crouch) | |
| Hip | 2.1% | 4.5% | |
| Back | 2.1% | 9.9% (arms up) | |
| Chest | 3.0% | 4.6% | |
| Boot | 3.2-3.3% | 5.5% / 17.8% (right foot flexed in the stride) | |

Game tris: **13,270** (≤ 13.5k).

---

# FINAL: REV D3 (Orel picked knee option C, 17.11.2026)

Work file: `tank_armor_fit_revD3.blend` (local). D2, D, C, B and the source are all kept. Sheets: `renders_revD3/`. The body is untouched.

## Changes from D2
**Knee only.** NOVA's knee ring is back to its ORIGINAL design size. A bounded fit moved it by offsets only, no scale:
- left: 0.15 lateral, 0.18 forward, 0.09 up;
- right: mirrored.

The body's own spiked knee guard shows around it, as Orel accepted. Everything else is as in D2.

## Final table (rest / worst of stride, crouch, arm up 90, arm up 120)

| Region | Bone | Fit | Rest | Worst pose | Spec |
|---|---|---|---|---|---|
| ShoulderCap L/R | runtime pivot (UpperTorso + arm 0.85/0.30/0.40) | tied to sleeve offset, 0.95x | 0% | 1.9 / 3.0% | met |
| Shoulder sleeve L/R | UpperArm | +7% depth, tied offset | 0% | 0.5% | met |
| Forearm L/R | LowerArm | +7% depth | 0.2% | 1.0% | met |
| Thigh L/R | UpperLeg | outer wrap 1.4x, inner 0.85x | 1.5 / 0.9% | 2.0% | met |
| Shin L/R | LowerLeg | 1.225x | 1.1 / 1.5% | 1.9% | met |
| Hip L/R | LowerTorso | snug | 2.1% | 4.5 / 1.3% | rest about 2% |
| Back | UpperTorso | offset only | 2.1% | 9.9% (arms up) | rest about 2% |
| Chest (+belt) | UpperTorso | offset only | 3.0% | 4.6% | close |
| Boot L/R | Foot | 1.38x longer, mirrored | 3.2 / 3.3% | 5.5 / 17.8% (right foot flexed in stride) | rest above 2% |
| Knee L/R | LowerLeg | ORIGINAL size, offset only | 11.7 / 10.7% | 32% | accepted by Orel (C) |

**Maces** (real geometry, rigged mounts from main): 0 overlaps in all 5 poses.

**Game tris:** 13,270, via weighted normals + smooth shading + a 1-segment bevel on shell creases over 70° only.

**Grouping:** the item "Legs" = Thigh + Knee + Shin + Boot, L and R together.

---

# REV D5 (17.11.2026): biceps covered

QUINN's in-game D4 check: the speckle is fixed, but the bare upper arm shows from the side and the inner front, between the stacked lames and the forearm guard. The lames are tilted hoops that sit near the shoulder.

**Fix** (`sleeve_d5.py`, work file `tank_armor_fit_revD5.blend`):
- Under the lames, a real upper-arm tube: two overlapping plates, with the upper one flaring over the lower, plus one proud violet band.
- It wraps the whole upper arm, from under lame 4 (t 0.22) down to the elbow (t 0.99).
- **Fitted to the arm's real cross-section.** In this mesh the bone line runs about 0.23 off the arm centre. Each ring and angle gets the outermost arm surface + 0.06, with a 0.40 floor.
- The armpit faces are skinned to UpperTorso, so they count as arm within 0.72 of the arm centre. Try 1 ignored them and skin showed from the back.
- **Torso clamp:** where the torso is close, only the plate's extra and flare are trimmed, never below the arm surface.
- **Single-sided safe:** closed thick shells (outer and inner wall + rims, winding recalculated).
- The tubes are built for the left arm and mirrored to the right.
- 12 sides with sharp-marked rims, no bevel. The 16-side bevelled try cost 1.1k tris per arm.

**Result:**
- Side, front and inner front are fully plated at rest and in the stride.
- Remaining:
  - The point of the elbow from straight behind, between the tube and the open back of the forearm guard. An elbow cop would cover it if wanted.
  - With the arms raised, the armpit/torso side under the caps, which is the caps' known runtime-pivot zone.
- Poke-through for the sleeve, L / R:

| Pose | L | R |
|---|---|---|
| Rest | 0.7% | 0.9% |
| Up 90 | 2.6% | 2.8% |
| Up 120 | 1.2% | 1.6% |
| Stride | 0.1% | 0.8% |

All within spec (≤ 2% rest, ≤ 5% poses).

- **MaceR against the left sleeve in the crouch:** 22 triangle overlaps. D4's lames alone gave 136 in the same test. This is the known mace / left-shoulder crouch issue, not new.
- **Export:** only `Set_Claude_Shoulder.fbx` changed (1,088 tris per side, up from 512; pivots unchanged). D4 is kept as `Set_Claude_Shoulder_v2.fbx`. The set total is **13,894 tris**.
- **Renders:** `renders_revD5/` (local). `sheet_D4_top_D5_bottom.png` shows side / front / inner front / back; `poses_D5.png` shows rest / up 90 / stride.
