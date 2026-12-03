# Warrior armour set "Stormguard": first pass (ARI, 2.12.2026, local only, not uploaded)

The first set built from the approved style note (`docs/art/armor-sets-style-note.md`, MAX for Orel 2.12). It uses the Claude family look:
- dark gunmetal shell,
- steel edge bands,
- the Warrior accent (storm blue),
- cyan glow strips at T3 only,
- one shared palette texture (`Set_Stormguard_palette.png`, 5 cells), with one material per piece.

## Build

`build_armor.py` builds every piece procedurally on the in-game warrior rig (`assets/char/warrior/char_warrior_rig.fbx`).

The runner is `warrior_armor_run.py` (a copy of `tools-lab/scripts/warrior_armor_run.py`):
- run through `mcp_call.py blender_python_exec`, headless,
- args: `repo`, `out`, `blend`,
- about 5 s per build.

How the pieces are made:
- **Closed shells:** each piece has an outer skin, an inner skin and rims, so it reads from every side on single-sided Roblox MeshParts.
- **Conformed to the body:** for each angle, the shell sits 0.05 studs outside the furthest body vertex of that bone's segment, so the baked outfit never pokes through at rest.
- **Pauldrons:** conformed caps over the shoulder joint.
- **Cape:** a two-sided panel (accent outside, leather lining) on the UpperTorso.

## Tiers and budget

Approved caps: T1 ≤ 1,000, T2 ≤ 2,000, T3 ≤ 3,000 (cumulative), and ≤ 700 per piece.

| Tier | Items (swap units) | Tris (cumulative) |
|---|---|---|
| T1 | Bracers (160 ×2), Boots (192 ×2), Belt (224) | **928** |
| T2 | + Pauldrons (216 ×2), Chest (256), Greaves (140 ×2) | **1,896** |
| T3 | + Tassets (92 ×2), Sleeves (120 ×2), Cape (120), Glow (bracer strips 96 ×2 + chest strip 100) | **2,732** |

The largest piece is the Chest, at 256 tris.

The poke check measures how many of each piece's outer vertices sit inside the body at rest. It is **0 %** on every piece.

## Export

The files are in `assets/char/warrior/armor_stormguard/`. The format is the Tank's REV D3:
- one FBX per item, with L and R as separate meshes,
- each piece's origin at its joint (the bone head),
- rig space,
- Roblox frame (Y up, front -Z, wearer's left -X).

`Set_Stormguard_mounts.json` lists, for each piece: the item, tier, mount bone, joint, pivot and tris. It also has the tier → item lists.

## For BOB: ArmorSetConfig entry (proposal; I don't touch src)

- **Set:** `Stormguard`.
- **Items:** `Bracers`, `Boots`, `Belt`, `Pauldrons`, `Chest`, `Greaves`, `Tassets`, `Sleeves`, `Cape`, `Glow`.
- **Equip per tier:** the `tiers` lists in the mounts JSON.
- **Piece → bone:** as in the JSON (`mount_bone`).
  - Bracer, BracerGlow → `<Side>LowerArm`.
  - Boot, Greave → `<Side>LowerLeg`.
  - Tasset → `<Side>UpperLeg`.
  - Sleeve → `<Side>UpperArm`.
  - Belt → `LowerTorso`.
  - Chest, ChestGlow, Cape → `UpperTorso`.
- **Pauldron_L/R:** `Bone = "UpperTorso"`, with `Follow = { Torso = "UpperTorso", Arm = "<Side>UpperArm", Scale = CAP_SCALE }`, the Tank's ShoulderCap rule. `CapPivot` is the UpperArm head (`pivot_rig_roblox`).
- **Glow:** the Glow item is the cyan palette cell. Real glow (Neon material or VFX) is a runtime choice.

## Renders

- `renders/sheet_tiers.jpg`: bare, T1, T2, T3, T3 back, T3 side.
- `renders/sheet_close.jpg`: T3 close, front and back.
- `renders/sheet_poses.jpg`: arms up, stride, crouch, each front and side.
  - In these poses the pauldrons stay on the torso. In the game, the cap follow turns them with the arm.
  - The cape is rigid on the UpperTorso, so in the crouch it stands off the legs.

## Known limits (first pass)

- **Rigid pieces:** nothing spans a joint, so there are small gaps at the elbow and knee, as on the Tank.
- **Banding:** the pieces are banded tubes. The look is clean and low-poly, not sculpted. Detail can be added inside the budget once Orel has seen it in game.
- **Not yet checked in Studio:** it needs an import (Orel's yes) and the config entry (BOB).

The working `.blend` is `C:\Orel claude\tools-lab\work\warrior_armor.blend`, outside git.
