# Tank body study: what is under the baked armour (17.11.2026, ARI)

**Scope:** research only.
- **Source:** `assets/char/tank/char_tank_rig.fbx` (main), analysed on a throwaway in-memory copy.
- **Not changed:** the body, the asset files and the game. Nothing was imported to Studio.
- **Renders:** in `body_study/`, local.

## 1. Mesh evidence

**Overall shell:**
- 11,423 faces, 5,717 vertices.
- **1 connected component** (the rig builder welds split vertices within 0.5 mm).
- 28 open edges, 8 non-manifold edges.
- **1 material** (`M_TankBody`) with one 1024 texture atlas. Plates exist only as texture colour, not as separate materials or face sets.

**Texture classes** (each face's UV centre sampled on the atlas):

| Class | Faces | Note |
|---|---|---|
| Dark | 5,795 | plate and hair |
| Purple plate | 1,580 | |
| Skin | 3,959 | |
| Other | 89 | |

**Per region** (dominant bone):

| Region | Content |
|---|---|
| Legs and feet | 100% plate |
| LowerTorso | 100% plate |
| UpperTorso | 59% plate, 41% skin |
| Upper arms | about 66% plate |
| Forearms | 87% plate |
| Hands | 100% skin |
| Head | skin plus dark hair |

**Is there anatomy under the plates?**
- For each of the 7,375 plate-coloured faces, a ray was cast inward along the face normal.
- **Only 5 found a surface beneath within 0.15 studs.**
- 7,264 passed straight through the inside to the far side of the same shell, at a median 0.65 studs (the limb thickness).

The cross-sections `d_slice_*` show it directly: chest, thighs and shins are single hollow rings, with no body inside the armour.

**UV layout:** 2,470 UV islands (Tripo fragmentation), and 258 of them mix skin and plate. Plates are not clean UV islands, so they cannot be cut away along UV seams.

## 2. What removal would do (copy only: `c_plates_hidden_*`)

- Hiding all plate faces (hair kept) leaves 5,774 of the 11,423 faces: head and neck, the skin of the upper arms, and the hands.
- **Lost entirely:** legs, feet, pelvis, most of the torso. There is no skin under them to fall back to.
- **Holes:** 317 rim edges between skin and plate faces. Every hidden region becomes an open hole into a hollow shell.
- **Weights:** the remaining faces keep their weights. Removed regions have no geometry left to weight.
- **Inseparable:** every plate. The armour IS the body surface below the neck.
- **What survives a non-destructive hide** (a material split or face set on a copy, hidden in Studio): head, arms' skin, hands.

**Conclusion:** an armour-free tank needs new body geometry for the torso, pelvis and legs. That means a new body asset: a new generation, or a modelled base body, rigged with the same R15 pipeline. It cannot be made by subtraction from this mesh.

## 3. Left/right frames (no discrepancy)

| Frame | Front | LeftUpperArm head | Left foot toe direction |
|---|---|---|---|
| Blender source (built space, Z up) | -Y | (+1.036, 0, +1.84): left = **+X** | toward -Y |
| FBX file (Y up), = Studio local | -Z | (-1.036, +1.84, 0): left = **-X** | toward -Z (tail z -0.972) |
| Studio world, re-imported rig at identity pivot | -Z (LookVector) | at -X of the model centre (QUINN's check) | toward -Z |

- The exporter maps Blender (x, y, z) to file (-x, z, y), a proper rotation: -Y front becomes -Z front, and +X left becomes -X left.
- A character facing -Z in Roblox has its RightVector at +X, so its anatomical left is at -X.
- So "left = +X" (FIT_NOTES, Blender frame) and "left on -X" (QUINN, Studio frame) are the same correct rig, each stated in its own frame.
- **Runtime mapping should use the Studio frame:** the left side is -X in the rig's own space (front -Z).
