# Warrior attack clips: KeyframeSequences (local only, not uploaded)

These are made from `../warrior_attack_anims.blend` by `../export_kfs.py`, against `rest_frames_SwordFighterRig.json` (Studio, SwordFighterRig, read 20.11.2026).

## Format

- `.rbxmx` KeyframeSequence, Priority **Action**, 60 keyframes per second, Linear easing.
- **Pose tree:** `RootPart > Root > HumanoidRootNode > LowerTorso > …`, the bone hierarchy. Structural poses have Weight 0; animated bones have Weight 1.
- **No root motion:** Root and HumanoidRootNode are never keyed. LowerTorso only rotates and dips in place.
- **Round trip:** re-applying the Transforms through the Roblox bone chain reproduces Blender's pose exactly (0 position / 0° error, all clips).
- **Studio check:** in Studio (KeyframeSequenceProvider, a temporary id, Studio only), hit 1's RightHand at t = 0.2 matched Blender to 3 decimals. Captures: `../renders/STUDIO_hit1_*.jpg`.

## Action → clip mapping

| Action (kit) | Windup clip | Strike clip (Active) | Recover clip | Timing (s) | Full clip + markers |
|---|---|---|---|---|---|
| Combo "Three" hit 1 | `Warrior_Combo3_Hit1_Windup` | `_Strike` | `_Recover` | 0.15 / 0.10 / 0.15 | `Warrior_Combo3_Hit1_Full` |
| Combo "Three" hit 2 | `Warrior_Combo3_Hit2_Windup` | `_Strike` | `_Recover` | 0.15 / 0.10 / 0.15 | `Warrior_Combo3_Hit2_Full` |
| Combo "Three" hit 3 (finisher) | `Warrior_Combo3_Hit3_Windup` | `_Strike` | `_Recover` | 0.25 / 0.10 / 0.35 | `Warrior_Combo3_Hit3_Full` |
| WarriorSpecial: Piercing Lunge | `Warrior_Lunge_Windup` (the 0.25 s dash) | `_Strike` | `_Recover` | 0.25 / 0.10 / 0.30 | `Warrior_Lunge_Full` |
| WarriorCharge: Whirlwind (Spin), on release | `Warrior_Whirlwind_Release_Windup` | `_Strike` | `_Recover` | 0.10 / 0.10 / 0.50 | `Warrior_Whirlwind_Release_Full` |

Further details:

- **Full clips:** each has the KeyframeMarkers `StrikeStart` (at the windup end) and `RecoverStart` (at the strike end).
- **Phase clips:** time starts at 0 in each one. Each phase clip begins on the exact pose the previous one ends on.

## State clips

| State | Clip | Loop | Length (s) | Bones |
|---|---|---|---|---|
| Charging (Whirlwind), entry | `Warrior_Whirlwind_ChargeStart` | no | 0.15 | full body |
| Charging (Whirlwind), hold | `Warrior_Whirlwind_ChargeHold` | **yes** | 0.80 | full body |
| Guarding (Partial), raise | `Warrior_Guard_Raise` | no | 0.15 (RaiseSeconds) | **upper body only** |
| Guarding (Partial), hold | `Warrior_Guard_Loop` | **yes** | 1.20 | **upper body only** |

- **Upper body only:** UpperTorso, Head, Left/Right UpperArm, LowerArm and Hand. The legs and LowerTorso aren't keyed, so the walk or idle still plays under the guard.

## Grip (required for these clips to look right)

The clips were authored with Stormrend held blade forward and 45° down at rest, with the edges front and back (Orel approved). This is the KitVisuals rigged-grip hook, on the Warrior entry only:

```
rest = grip.WorldCFrame * CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(math.rad(X), math.rad(Y), math.rad(Z))
RigGripRotationDegrees = Vector3.new(44.59, -90, 0)
```

The value was checked in Studio: the blade (+Y) ends up along (0, −0.712, −0.702) in RootPart space and the edges (+X) along (0, 0.702, −0.712).
