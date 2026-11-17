# R15 rig notes: pipeline and Studio test-import checklist

This note covers how the 5 character rigs are built, what each per-role setting does, how to re-run them, and what to check in the first Studio test import.

Owner: ARI. The rigs were made locally; none are imported or uploaded yet.

## 1. Files

| What | Where |
|---|---|
| Rig builder (all roles) | `art/char/warrior/rig_r15.py` |
| Driver: build, renders, export, re-import check | `art/char/rig_run.py` |
| Poses sheet builder | `art/char/rig_sheet.py <role> [4 row titles]` |
| Joint measurements (dry run) | `art/char/rig_joint_notes.md` |
| Path cleaner for FBX | `art/char/tank/fbx_strip_paths.py <fbx>` |
| Input: static mesh | `assets/char/<role>/char_<role>_static.fbx` |
| Output: rig | `assets/char/<role>/char_<role>_rig.fbx` |
| Poses sheet | `art/char/<role>/renders/<role>_rig_poses.png` |

Test renders go to `art/char/<role>/renders/rig/`. That folder is untracked (`art/.gitignore`: `char/*/renders/rig/`).

## 2. Re-running a rig

1. Start Blender with the MCP add-on.
2. In `execute_blender_code`, run:
   ```python
   ROOT = r"C:\Orel claude\<worktree>"; ROLE = 'tank'; QUIT = False
   exec(open(ROOT + r"\art\char\rig_run.py", encoding='utf-8').read())
   ```
   It returns the build info, a stretch report per pose, and the re-import check: bones, `_Att` count, faces, max influences, height and texture.
3. Back in the shell, run these commands. Then grep the FBX for `orel6|OneDrive|Orel claude|AppData`; it should report 0.
   ```bash
   python art/char/tank/fbx_strip_paths.py assets/char/<role>/char_<role>_rig.fbx
   python art/char/rig_sheet.py <role>
   ```
4. Check zero weights: re-import the FBX and count vertices whose total weight is below 1e-4. It must be 0, or those vertices collapse to the origin in Roblox.
5. Quit Blender: register a timer that calls `bpy.ops.wm.quit_blender()`.

A rig format change after the Studio test means changing `rig_r15.py` once and re-running step 2 for each of the 5 roles.

## 3. What the builder does, in order

1. **Import and weld.** It imports the static FBX, keeps only the body mesh (the tank's file also holds its weapons), and welds split vertices within 0.5 mm. Bone-heat weighting needs a connected surface. The weld may collapse a few sub-millimetre sliver triangles: the archer has 7,757 faces against the static's 7,759, with the same open edges.
2. **Bones.** It builds R15 bones from the per-role `JOINTS` fractions of height:
   - `Root` > `HumanoidRootNode` > `LowerTorso` > `UpperTorso` > `Head`;
   - for each side, `UpperArm` > `LowerArm` > `Hand`;
   - for each side, `UpperLeg` > `LowerLeg` > `Foot`.
   The rest pose is the mesh's own A-pose.
3. **Auto weights.** It applies bone-heat weights (`ARMATURE_AUTO`).
4. **Skirt cleanup.** Arm weight on skirt or tabard vertices far from the arm bones moves to `LowerTorso`. The zone is `|x| < skirt_x`, below the chest.
5. **Robe blend** (mage only, `robe`). Below the hips, robe vertices get `LowerTorso` plus a leg share. The share grows to `leg_max` at the hem and is split softly between the left and right `UpperLeg`. Legs, boots and hands are excluded.
6. **Shoulder cleanup.**
   - Shoulder pads become rigid: an `UpperArm` / `UpperTorso` blend.
   - With `pad_w`, the whole pad gets one uniform mix, so it moves as a single plate.
   - The armpit band is split by distance, then smoothed in 2 passes.
7. **Unweighted fallback.** Any vertex bone heat could not reach gets 100% of the nearest deform bone.
8. **Influences.** At most 4 influences per vertex, normalised. The root joints carry no influence.
9. **`fix_panels`.** It applies the per-role `REBIND` zones: faces that stretch in the test poses get re-weighted to the nearest arm bone, or to a fixed target.
10. **Roblox space** (`to_roblox_space`). The hips move to the origin, Y up, the character faces **-Z** (no turn), and geometry and bones are baked **x 1/0.28** (values in the file are studs).
    - Learned from the first Studio import (17.11.2026): the 3D Importer ignores the FBX unit (it read 1 m as 1 stud, so 0.28x), and the old +Z facing made the warrior face backwards against the model's LookVector (-Z).
    - Bones are set from stored head/tail values, because transforming bone by bone double-moves connected bones.
11. **Attachments.** It adds 19 `*_Att` attachment meshes, bone-parented:
    - Root;
    - Waist Center/Front/Back;
    - Neck;
    - Body Front/Back;
    - Left/Right Collar;
    - Face Center/Front;
    - Hat;
    - Hair;
    - Left/Right Shoulder;
    - Left/Right Grip;
    - Left/Right Foot.
12. **Export.** It exports FBX with the 1024 texture embedded, `axis_forward='Z'`, `axis_up='Y'`, no animation, and no leaf bones.

## 4. Per-role keys (`JOINTS`)

**Joint positions** (x in metres, z as a fraction of height H):

`sh_*`, `el_*`, `wr_*`, `hand_*`, `hip_*`, `knee_*`, `ankle_*`, `toe_y`, `chest_z`, `neck_z`.

**Optional keys:**

| Key | Effect | Used by |
|---|---|---|
| `pad_min`, `collar` | Shoulder-pad zone (\|x\| m) | assassin, archer, mage, tank |
| `torso_r` | Torso radius for the armpit split | all except the warrior (default 0.15) |
| `body_d` | Front/back `_Att` depth | tank |
| `skirt_x` | Width of the skirt-cleanup zone | tank 0.22, mage 0.60 |
| `pad_z` | Non-skin (by texture colour) vertices above this height count as pad | tank, archer |
| `pad_w`, `pad_ramp` | Uniform pad mix (rigid plate) and the collar ramp width | tank 0.8, archer 0.35 |
| `pad_no_light` | Light (cream) cloth is kept out of the pad | archer |
| `hand_y` | Hand bones moved forward (m) | mage |
| `robe` | Robe blend: hem, leg_max, r_leg, split, foot_z, hand_r | mage |

**`REBIND` entries:**

| Role | Zone (z in H, \|x\| m) | Target |
|---|---|---|
| warrior | 0.40-0.72 and 0.40-0.78, \|x\| > 0.22-0.24 | nearest arm bone (bracers) |
| assassin | 0.36-0.48, \|x\| > 0.18 | `LowerTorso` (belt spike) |
| archer | 0.62-0.80, \|x\| > 0.12, light vertices only | nearest arm bone (sleeves follow the arm; the capelet does not) |
| mage | 0.36-0.56, \|x\| > 0.30 | nearest arm bone (fingertips fused to the robe) |

**Approaches tried and rejected:**
- Cutting stretched faces left holes.
- A skin-colour test for the mage failed: the gold trim reads as skin.
- An unfiltered archer sleeve rebind lifted the capelet into wings.

## 5. Current outputs (all in main)

| Role | Faces | Height | Notes |
|---|---|---|---|
| warrior | 7,759 | 5.5 studs | |
| assassin | 7,760 | 5.5 studs | |
| tank | 11,423 | 5.75 studs | Body only. Weapons are separate props (Grip/Back). Pauldrons move as one plate. |
| archer | 7,757 | 5.5 studs | Rigid hood/capelet. A small cream fold appears only at a full 120° arms-up. |
| mage | 7,760 | 5.5 studs | Stiff robe; the hem follows the legs without splits. |

**All five:**
- 17 bones;
- 19 `_Att`;
- at most 4 influences;
- 0 zero-weight vertices;
- weights normalised;
- 1024 texture embedded;
- path-clean.

## 6. Studio test-import checklist (warrior first, only after Orel's yes)

Importing uploads the asset to Orel's Roblox account. The import itself is done in Studio by Orel or by the Studio-lock holder, with MAX's assignment.

**Before**

- [ ] Orel's explicit yes for this asset (via MAX).
- [ ] Studio lock assigned. Note the place name and id.
- [ ] Import `assets/char/warrior/char_warrior_rig.fbx` with the 3D Importer, rig type R15 (avatar / skinned mesh).

**Importer dialog: note what it says about each**

- [ ] Rig detected as R15 (bones mapped by name) or as a custom rig.
- [ ] Warnings about the A-pose rest, bone orientation, or the missing cage.
- [ ] Whether the `_Att` meshes become Attachments. The docs say this needs caging data, and we have none.
- [ ] Scale: the character should be about 5.5 studs tall. If it comes in at 0.28× (about 1.5 studs), the file is an old export without the 1/0.28 bake.
- [ ] Texture applied (`char_warrior_color`, 1024).

**After the import (read-only inspection, with `inspect_instance` / `search_game_tree`)**

- [ ] Model hierarchy:
  - a `Humanoid` (`RigType` R15);
  - `HumanoidRootPart`;
  - 15 MeshParts or one skinned MeshPart with Bones.
- [ ] Bones present and named: `LowerTorso` ... `RightFoot`.
- [ ] Attachments: `RootRigAttachment` etc. created by the importer, plus our 19 (`Hat_Att` → `HatAttachment`, etc.) if supported.
- [ ] Facing: the character faces the model's -Z (LookVector) when the pivot has identity rotation. (The first warrior import faced +Z: fixed in the exporter.)
- [ ] Origin: the pivot at the hips (spec: Root/LowerTorso at 0,0,0), and the feet on the ground when the model is placed.
- [ ] `screen_capture`: rest pose looks like the poses sheet. No spikes, no vertices at the origin.

**Motion test (with QUINN, Play mode, no save)**

- [ ] A default R15 animation (walk/idle) plays and deforms like our stride sheet.
- [ ] Arms-up or emote: shoulders and armpits as in the poses sheet.
- [ ] Tools/weapons attach at `RightGrip` (sword).

**Report back:** what worked, and what the importer changed or rejected. If the format needs a change, adjust `rig_r15.py` once (section 3) and re-run all 5 (section 2).

**Known unknowns going in**

1. A-pose rest acceptance.
2. `_Att` without a cage.
3. Our bone roll/orientation. The importer may re-orient bones.
4. Whether the importer wants `HumanoidRootNode` or creates its own root.

## 7. Studio pose signs (re-exported rigs, QUINN's test 17.11.2026)

For a KeyframeSequence on the rig's Bones (Pose names = bone names, from HumanoidRootPart down):
- Arms up: LeftUpperArm +90 deg, RightUpperArm -90 deg about the bone's Z.
- Legs: +X swings the foot forward.
- Torso: +X leans back.

The first (+Z) import had all of these mirrored. Blender-side test poses (`POSES` in rig_r15.py) run before the Roblox-space step and are unaffected.
