# Hero gather clips: GatherChopL, GatherChopR, GatherMine (ARI, 4.12.2026, for Nir)

These are for the standard R15 rig. They use the Motor6D names, so one clip fits every plain R15 hero.

**Rig model:** the default block R15. Every C0 and C1 is axis-aligned, so each pose is the joint's Transform: the parent's total rotation, inverted, times the child's total rotation. The script approximates the block rig's joint pivots (listed in `gather_clips.py`). The clips are rotations plus one small LowerTorso offset, so other R15 bodies get the same motion. The HumanoidRootPart never moves.

## The tool, as GatherFx welds it today

From `src/client/GatherFx.luau` `holdInHand`:

- **Grip point:** the tool sits at `RightGripAttachment * (0, -0.5, 0)`.
- **Axes:** the handle runs along the tool's +Y, which is the hand's -Z. The striking side faces the tool's -Z, which is the hand's -Y.
- **Distances along the handle:** the axe head is 2.5 studs from the grip. The pick bar is 2.8 studs up, with its points 1.35 studs to either side.

**What this means for the hands:**

- The right hand is welded 0.5 studs from the end of the handle, so it can't slide.
- **Chops:** the left hand closes on the handle 0.42 studs below the right one, for the whole swing.
- **Mine:** the left hand is the front hand, up the handle. It sits 0.7 studs up in the ready pose, slides down to 0.2 at the top of the lift, and ends 0.7 up at the hit. That's as far as the R15 arms reach.

**Nir's brief vs. the weld:** the brief has the right hand slide from under the head down to the left hand. That only works if GatherFx moves the tool along the hand during the swing, which is a code change.

## Method (`gather_clips.py`, plain Python with numpy; cv2 for the strips)

**The swing, per frame:**

- The tool's direction is an angle in a swing plane.
- **Chops:** the plane tilts per key. It's vertical, straight over the head, at the wind-up and turns 45° by the cut: from the upper left for ChopL, from the upper right for ChopR.
- **Mine:** the plane is vertical.
- The grip point and every body value follow eased curves.

**Solving the body, per frame:**

- **Arms:** two-bone IK puts both hands on their grip points, elbows out and down.
- **Legs:** IK keeps the feet planted while LowerTorso drops and moves back. The chops use a shoulder-width stance; the mine stance has the left foot forward.
- **Head:** keeps looking at the target.

**Keys:** written at 30 per second, plus the impact and hold frames. Every Pose is Cubic InOut. The easing of the motion itself, like the ease-in of the fall and the ease-out of the recoil, comes from how the keys are spaced.

## Timing (every clip, 0.45 s, Action priority, not looped)

| Time (s) | What happens |
|---|---|
| 0 | Ready pose |
| 0 to 0.2 | Lift to the wind-up (ease-out) |
| 0.2 to 0.28 | Drop (ease-in) |
| **0.28** | Impact, with the **Hit** marker |
| 0.28 to 0.33 | A small recoil or bounce, then a 0.05 s hold |
| 0.33 to 0.45 | Ease back to the ready pose |

The last key equals the first, so the swings chain.

## Checks (`python art/char/gather/gather_clips.py`)

The exported Transforms are rebuilt through the joint chain the game uses.

- **Hands on their grip points:**
  - Chops: within 0.007 studs.
  - Mine: within 0.18 studs. The front hand runs short of reach for a few frames at the top of the lift and in the drop.
- **Feet on their marks:**
  - Chops: exact.
  - Mine: within 0.035 studs.
- **Where the tool lands at the Hit:**
  - Axe edge: (±0.19, 0.31, -4.0) from the HumanoidRootPart, which is chest height, 4 studs in front.
  - Pick point: (0, -1.9, -3.4), which is knee height.
- **Strips:** `renders/strip_<clip>.jpg`, front and side. The tool is the brown line; its edge or point is the black tip.
- **Not yet seen in Studio.**
