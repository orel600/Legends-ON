# Stage-3 crown: first pass (ARI, 2.12.2026, local only, not uploaded)

The reward look for finishing stage 3. It started as "concept only" in `docs/art/progression-art-gap.md`; MAX asked for it on 2.12.

**Look:** the armour family. A dark gunmetal band with steel rims and a gold middle band, five gold points (the front one tallest), five short steel points between them, and one cyan glow gem set into the brow.

**Fit:** one crown is **fitted per rig**, because heads and hair differ. The band is conformed 0.035 studs outside each rig's head and hair, at the Head-bone fractions in `BAND_T`.

## Files (`assets/char/crown/`)

| Piece | Tris | Poke (band outer skin inside head / hair at rest) |
|---|---|---|
| `Set_Crown_Tank.fbx`: Crown_Tank | 248 | 0 % |
| `Set_Crown_Warrior.fbx`: Crown_Warrior | 248 | 0 % |
| `Set_Crown_Archer.fbx`: Crown_Archer | 248 | 0 % |
| `Set_Crown_Mage.fbx`: Crown_Mage | 248 | 0 % |
| `Set_Crown_Assassin.fbx`: Crown_Assassin | 248 | 0 % |

- **Palette:** `Set_Crown_palette.png`, shared and identical for all five.
- **Mounts:** `Set_Crown_<Class>_mounts.json`, one per rig. Each gives the pivot (the Head joint) and the mount bone (Head), in the same format as the armour sets.
- **Budget:** 248 tris is far under the 2k prop cap. It is a hero add-on, so it stays small.

## Wiring (BOB, feat/crown-reward)

- **Templates:** `ServerStorage.Models.ArmorSets.Crown.Crown_<Class>`, on the armour path (ArmorMount): rigid on the Head bone, rest pose from the template's rig-space CFrame.
- **Priority:** the crown outranks a loot helmet and the Nightfang mask, with a "Show crown" switch that defaults to on (MAX/DANA).
- **R15 fallback:** none needed. ArmorMount only dresses rigged visuals.

## Build and checks

- **Build:** `build_crown.py` runs on top of the Warrior armour builder. The runner `crown_run.py` (copy of `tools-lab/scripts/crown_run.py`) builds all five rigs in one headless run of about 10 s.
- **Poke check:** `crown_poke()` measures only the band's outer skin. The generic armour check assumes outer = the first half of the vertices, which is not true for the crown.
- **Renders:**
  - `renders/sheet_close.jpg`: per rig (Tank, Warrior, Archer, Mage, Assassin), front 3/4, side and back.
  - `renders/sheet_far.jpg`: all five at game distance (160 px tall). The gold crown still reads at that size.
- **Fixed in this pass:** the gem first floated in front of the band and is now set into the band face.

## Known limits

- **Rigid on the Head:** the crown rides the Head bone, so the hair does not move under it. That's fine for this low-poly style.
- **Not checked in Studio:** it needs an import (Orel's yes).
