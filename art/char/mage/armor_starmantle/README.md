# Mage armour set "Starmantle": first pass (ARI, 2.12.2026, local only, not uploaded)

The fourth set built from the approved style note (`docs/art/armor-sets-style-note.md`). It uses the Claude family look: dark gunmetal, steel edges, the Mage accent (gold), deep navy cloth, and cyan glow strips at T3 only. One shared palette (`Set_Starmantle_palette.png`).

It was built after the staff-grip fix had passed in Studio (BOB 55c77ea, QUINN cc1cf96: crystal up and forward), as MAX asked.

## Build

`build_armor.py` sets the name, palette, pieces and items. It runs on top of the Warrior builder (`art/char/warrior/armor_stormguard/build_armor.py`). The runner is `mage_armor_run.py`, run headless through tools-lab.

The set reads **robed and regal**:
- light pieces over the robe,
- a wide shoulder mantle (arm shells, as on the Archer and Assassin),
- at T3, a tall flared collar and a long cape,
- **nothing on the legs**, because the robe covers them.

The right cuff stays short of the hand so the staff grip stays clear.

## Tiers and budget (caps 1k / 2k / 3k cumulative)

| Tier | Items | Tris (cumulative) |
|---|---|---|
| T1 | Cuffs (120 ×2), Sash (192) | **432** |
| T2 | + Mantle (104 ×2), Chest (172) | **812** |
| T3 | + Collar (140), Cape (120), Glow (cuff strips 80 ×2 + chest strip 84) | **1,316** |

The poke check is **0 %** on every piece.

## Pieces and mounts

The table is in `assets/char/mage/armor_starmantle/Set_Starmantle_mounts.json`, in the same format as the other sets.

- Cuff, CuffGlow → `<Side>LowerArm`.
- Mantle → `<Side>UpperArm` (no cap follow).
- Sash → `LowerTorso`.
- Chest, ChestGlow, Collar, Cape → `UpperTorso`.

## Renders

- `renders/sheet_tiers.jpg`
- `renders/sheet_close.jpg`
- `renders/sheet_poses.jpg`

## Known limits

- **Collar:** it sits at the shoulder line as a flared gold ring. Her baked hood fills the neck, so it can't rise higher without floating.
- **Cape:** a flat panel. It is rigid on the UpperTorso.
- **Not checked in Studio:** it needs an import (Orel's yes) and BOB's config.
