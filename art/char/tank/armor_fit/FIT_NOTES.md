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
