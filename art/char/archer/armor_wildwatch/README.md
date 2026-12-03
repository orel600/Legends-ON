# Archer armour set "Wildwatch": first pass (ARI, 2.12.2026, local only, not uploaded)

The second set built from the approved style note (`docs/art/armor-sets-style-note.md`). It uses the Claude family look: dark gunmetal, steel edges, the Archer accent (forest green) on leather, and cyan glow strips at T3 only. One shared palette (`Set_Wildwatch_palette.png`).

## Build

`build_armor.py` sets the name, palette, pieces and items. It runs on top of the Warrior builder (`art/char/warrior/armor_stormguard/build_armor.py`), which provides the body sampling, conformed closed shells, palette, export and poke check.

The runner is `archer_armor_run.py`, run headless through tools-lab with args `repo`, `out`, `blend`.

The set reads **light and open**:
- thinner shells (0.05),
- leather over metal,
- **one** pad, on the bow shoulder (left),
- a short cloak.

## Tiers and budget (caps 1k / 2k / 3k cumulative)

| Tier | Items | Tris (cumulative) |
|---|---|---|
| T1 | Bracers (160 ×2), Boots (160 ×2), Belt (144) | **784** |
| T2 | + Pauldron (left), Vest (188), ThighGuards (80 ×2) | **1,236** |
| T3 | + Greaves (80 ×2), Cloak (120), Glow (bracer strips 80 ×2 + vest strip 92) | **1,768** |

The poke check (outer vertices inside the body at rest) is **0 %** on every piece.

## Pieces and mounts

The per-piece table is in `assets/char/archer/armor_wildwatch/Set_Wildwatch_mounts.json`. The export format is the Tank's REV D3 and Stormguard's: one FBX per item, origins at the joints, rig space, Roblox frame.

- **Pauldron_L rides LeftUpperArm** as an upper-arm shell flared at the top, like the Tank's Shoulder sleeve. It has **no cap follow**.
  - A conformed cap over the joint floated above her A-pose shoulder, inside the baked hood-cloak. A probe on 2.12 measured it at 0.56 radius, sitting about 0.4 above the visible shoulder.
  - So for this rig the arm shell is the clean fit.
- **Other bones:** Bracer and BracerGlow → `<Side>LowerArm`; Boot and Greave → `<Side>LowerLeg`; ThighGuard → `<Side>UpperLeg`; Belt → `LowerTorso`; Vest, VestGlow, Cloak → `UpperTorso`.
- **Builder change:** `cap()` in the Warrior builder gained `reach` / `min_r` parameters. Their defaults are the old values, so Stormguard builds the same.

## Renders

- `renders/sheet_tiers.jpg`: bare, T1, T2, T3, T3 back, T3 side.
- `renders/sheet_close.jpg`: T3 close, front and back.
- `renders/sheet_poses.jpg`: arms up, stride, crouch.

## Known limits

- **Rigid pieces:** same as the other sets.
- **Cloak:** a flat panel. It is rigid on the UpperTorso, so it stands off in a crouch.
- **Not checked in Studio:** it needs an import (Orel's yes) and BOB's ArmorSetConfig entry. The items and tiers are in the mounts JSON.
