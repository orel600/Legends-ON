# Sample body motion → R15 clips, 1:1 (ARI, 4.12.2026)

**Why:** Orel wants the picks in the game exactly like the samples. The samples move the hero's body (blinks, flips, wall run, hops, hover, heavy swings), and that motion has to come from clips, not FX.

**Source:** each move's own `pose(t, st)` in `art/vfx/class-preview-3d/<class>.js` @ a110dbe, with its motion layer (`motion.js`), for the picked style (`docs/concept/picks-final.md`):

| Class | Style | Clips |
|---|---|---|
| Assassin | C | `Assassin_AS1` … `Assassin_AS7` |
| Archer | B | `Archer_AR1` … `Archer_AR8` |
| Mage | A | `Mage_MG1` … `Mage_MG8` |
| Tank | C | `Tank_TN1` … `Tank_TN8` |
| Warrior | B | `Warrior_WB` (the basic-attack combo) |

## Pipeline

1. **Dump the sample poses.** `node dump_poses.mjs <class> <style> <out.json>` imports the class module with a stub engine (math helpers copied from `engine.js`; a tiny vector class; everything visual is a no-op proxy). It runs `setup()`, then samples every move's `pose(t, st)` at 60 fps.
   - It runs from a folder holding the class-preview JS files.
   - For the Tank, drop the `OBJLoader` import line first.
2. **Convert to R15.** `python sample_to_r15.py <out.json> <ClassName> [IDs]` replays `engine.js` `poseHero()` on the standard R15 joint layout. That's the same block rig as `art/char/gather`.
   - **Root:** the body turns Ry(yaw) Rx(pitch) Rz(roll) about the feet point. It drops by crouch × 5 × 0.13 studs.
   - **Aims:** UpperTorso→Head lean, then twist, then legs (crouch and lift), then arms (`armDir`). Each is three.js `setFromUnitVectors` from the bone's current direction, with the children following, exactly like `aim()`.
   - **Assassin hands:** their long axis runs along the blade, using `placeWeapons`' bend (bR / bL) toward forward. Other classes' hands follow the forearm, as in `poseHero`.
   - **Frames:** the sample is three.js (forward +Z, right -X). Roblox is forward -Z, right +X, so M = diag(-1, 1, -1).

## Output

- **`kfs/<Class>_<ID>.rbxmx`:**
  - Motor6D R15 clip, 60 keys/s, Linear. The sample's own easing is already in `pose(t)`.
  - Action priority, not looped.
  - A `Hit` KeyframeMarker on every `HITS` time, rounded to the nearest 1/60 s.
- **What the clip carries:** every turn (yaw measured from the move's first frame, pitch and roll flips, spins), the crouch, and the vertical part of the root (hops, hover, climb height). It does **not** move the HumanoidRootPart.
- **`root/<Class>_<ID>.json`:** the horizontal root path that the **game code** must move the HumanoidRootPart along. Rows are `[t, x, z, hide]`: studs from the start point, in the hero's start facing (x = right, forward = -z). `hide` = the sample hides the hero there (vanish frames).

## Known differences and things to check in Studio

- **Flips pivot on the feet point, as in the sample.**
  - The sample rotates the whole hero about the point under its feet, and so does the clip. Where a flip is only partly lifted by `pos.y`, the head dips below the floor mid-flip, in the sample too. Worst case is Assassin AS6 (style C) at about 0.3 s.
  - If that reads wrong in Roblox, the fix is to pivot flips at the hips. That's one line, but it differs from the sample.
- **Single-frame jumps:** a few 1/60 s steps of 70-115° at instant facing changes (blinks) and fast arm whips. These are in the sample's motion too.
- **Rig and weapon fit are estimates:**
  - The R15 joint positions are the default block rig's, estimated, not dumped from Studio.
  - The hand twist for weapons other than the Assassin's daggers is left to the forearm. Bow, staff, rods and sword placement in game come from each kit's weld.
- **Not yet seen in Studio.** QUINN's side-by-side against the sample is the check.
