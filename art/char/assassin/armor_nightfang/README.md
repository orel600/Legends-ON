# Assassin armour set "Nightfang": first pass (ARI, 2.12.2026, local only, not uploaded)

The third set built from the approved style note (`docs/art/armor-sets-style-note.md`). It uses the Claude family look: dark gunmetal, steel edges, near-black leather, the Assassin accent (crimson), and cyan glow strips at T3 only. One shared palette (`Set_Nightfang_palette.png`).

## Build

`build_armor.py` sets the name, palette, pieces and items. It runs on top of the Warrior builder (`art/char/warrior/armor_stormguard/build_armor.py`).

The runner is `assassin_armor_run.py`, run headless through tools-lab with args `repo`, `out`, `blend`.

The set reads **narrow and sharp**:
- thin, tight shells (0.045),
- small arm-shell pads, as on the Archer (no cap follow),
- a half-mask over the lower face at T3.

The Twin Hooks ride the hands in a reverse grip, so the bracers stop short of the wrist.

## Tiers and budget (caps 1k / 2k / 3k cumulative)

| Tier | Items | Tris (cumulative) |
|---|---|---|
| T1 | Bracers (144 ×2), Boots (144 ×2), Wrap (176) | **752** |
| T2 | + PadLeft (92), Harness (192), Greaves (80 ×2) | **1,196** |
| T3 | + PadRight (bold pad + its glow ring), Mask (104), Scarf, Glow (bracer strips 72 ×2 + harness strip 96) | **1,808** |

The poke check is **0 %** on every piece.

**Change from the style note:** the T2 thigh straps were dropped, and the greaves moved from T3 to T2.
- Her baked skirt flaps belong to the UpperLeg segment, so a body-conformed strap became a wide hoop around the skirt (render, 2.12).
- So T2 got the greaves instead, and T3 is the second pad, the mask and the glow.

**T3 must survive a found helmet** (MAX / DANA 3066e7b). Helmets are common loot, and a worn helmet takes the Head slot, which hides the mask. So T3 now has two more reads that a helmet can't cover:
- **Right pauldron:** a bold piece, bigger and flared, steel over crimson, with its own cyan ring (`PadGlow_R`, in the PadRight item).
- **Scarf:** a crimson strip trailing from the neck down her back, on the UpperTorso.

The mask stays.

## Pieces and mounts

The per-piece table is in `assets/char/assassin/armor_nightfang/Set_Nightfang_mounts.json`, in the same export format as Stormguard and Wildwatch.

- Pad_L / Pad_R, PadGlow_R → `<Side>UpperArm`.
- Bracer, BracerGlow → `<Side>LowerArm`.
- Boot, Greave → `<Side>LowerLeg`.
- Wrap → `LowerTorso`.
- Harness, HarnessGlow, Scarf → `UpperTorso`.
- **Mask → `Head`.**

## Renders

- `renders/sheet_tiers.jpg`: bare, T1, T2, T3, T3 back, T3 side.
- `renders/sheet_close.jpg`: T3 close, front and back.
- `renders/sheet_poses.jpg`: arms up, stride, crouch.

## Known limits

- **Pads:** they sit outside her large baked shoulder pieces, so they read as broad guards rather than tight caps.
- **Mask:** it covers the mouth and nose. If the face should stay readable, it can drop to the chin in one number.
- **Not checked in Studio:** it needs an import (Orel's yes) and BOB's config.
