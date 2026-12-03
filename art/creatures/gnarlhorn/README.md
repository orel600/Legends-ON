# Gnarlhorn Walk + Roar: Orel's own clips (ARI, 2.12.2026, local only, not uploaded)

**Why:**
- `WildEliteConfig` Gnarlhorn `Visual.AssetIds` points at Nir's uploads (GnarlhornWalk 126029122216831, GnarlhornRoar 115293784600710).
- They are owned by his account (RonRonNoa29), so they don't play in Orel's place.
- These two clips replace them. They carry the same names, so the config only needs new asset ids after Orel's upload, or the Studio-only `BossClips` folder for local tests.

## Rig

`rig_dump.json` is a read-only Studio dump of `ServerStorage.Models.Creatures.Gnarlhorn` (Nir's `models/Creatures.rbxm`), taken 2.12 with QUINN's lock. Nothing was changed.

- **Parts:** one MeshPart `char1` (2.09 × 1.70 × 1.08; the game scales it to 14 × 11 × 8) and an AnimationController.
- **Bones:** 23 in a Meshy / Mixamo-style chain:
  - Hips → Spine02 → Spine01 → Spine → neck → Head, plus headfront (not keyed),
  - shoulders, arms, forearms and hands,
  - up-legs, legs, feet and toes.
- **Orientation:** faces -Z. Its **left is -X**.
- **Rest pose:** an A-pose, with the arms about 35° out.
- `ReplicatedStorage.BossClips` does not exist in the place.

## Method (`gnarlhorn_clips.py`, plain Python with numpy; cv2 for the strips)

No Blender is needed. The rig is only bones, and the mesh can't be read offline.

- **Poses:** rotations about the creature's **body axes** (X = its right, Y = up, Z = back), applied FK-relative per bone.
- **Keyframes:** each becomes `Bone.Transform = Rrest⁻¹ · R · Rrest`, where Rrest is the bone's rest world rotation from the dump.
- **Output:** KeyframeSequences at 30 keys/s. The root pose is named **`Armature`**, which is `ClipRootName`; BossAnimator renames it to `char1`. All 22 animated bones are keyed. Only the Hips carry a small up/down bob.

## Clips (`kfs/`)

| Clip | Length | Loop | Priority | Look |
|---|---|---|---|---|
| `GnarlhornWalk` | 1.2 s (the game plays it at Speed 0.65, so 1.85 s per cycle) | yes | Movement | a heavy rolling stomp: hunched spine, high knee lift on the pass, hips yaw against the shoulders, arms dropped from the A-pose and swinging against the legs, a small hip bob |
| `GnarlhornRoar` | 2.0 s | no | Action | gathers into a crouch (0.35), rears back with the arms flung wide and the head thrown up (0.7), a shaking hold to 1.3, comes forward (1.6), settles (2.0) |

## Checks

- **Rest pose:** FK rebuilds the dumped `WorldCFrame` of every bone to a max component error of 8.8e-3. That's the 5-decimal rounding of the dump.
- **Key poses:** each one rebuilt through the exported Transforms matches its authored body rotation within 0.33°.
- **Stick-figure strips:** `renders/strip_<clip>.jpg`, 8 samples each, front and side (left limbs blue).

**Not yet seen on the mesh.** That needs the Studio lock for an Edit preview: register the KFS locally and `Animator:StepAnimations`, the Tank method. Nothing is saved and nothing is uploaded.

## To ship

1. Orel's yes to upload the two clips under his account.
2. BOB swaps the two ids in `Visual.AssetIds`.

Until then the game keeps Nir's ids, which stay silent in Orel's place.
