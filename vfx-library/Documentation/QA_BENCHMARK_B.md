# QA steps: Benchmark B (EnergyImpact on the Warrior's Skyfall)

In-game Studio Play on the integration branch (PR 249, which includes PR 255). Test key `player_-1`, class Warrior, level 30 or higher (Skyfall unlocks at 30), Stormguard set, Stormrend sword. Put **Skyfall Blade** on a skill button in the Skills screen. Restore any save you touch.

## Tier switch (on the local Player, set from the server; it is read at each Play)

```lua
local p = game.Players:GetPlayers()[1]
p:SetAttribute("VfxLibTier", 1) -- phone tier (lite)
p:SetAttribute("VfxLibTier", 2) -- PC mid
p:SetAttribute("VfxLibTier", nil) -- back to the real graphics level (tier 3 at a high level)
```

## Runs (film each one, full uncropped view, with sound)

1. **Before / after, side by side:** `p:SetAttribute("VfxLibPlay", "compare:EnergyImpact_Raw,EnergyImpact#1")` (raw on the left, upgraded on the right). Change the number after `#` to replay.
2. **Skyfall on a dummy:** use the Skyfall button near a dummy or creature (within 22 studs). The burst plays at the landing.
3. **Skyfall on a whiff:** use it with nothing in range. The burst must still play at the landing (it is bound to the strike, not to a hit).
4. Repeat runs 1-2 with `VfxLibTier = 1`, then with `VfxLibTier = 2`.
5. **Stress:** `p:SetAttribute("VfxLibPlay", "loop:EnergyImpact#9")` plays 6 bursts, 2 s apart. Then fire Skyfall during the loop.

## Numbers to check

Each test play prints `[VfxLibTest] <name> played tier T active A lights L particles P`, 0.15 s after it starts. For Skyfall itself, call `lib.stats()` in your own check or read the Explorer.

| Check | Tier 1 (phone) | Tier 2 (PC mid) | Tier 3 (PC high) | Hard cap |
|---|---|---|---|---|
| `tier` in the log | 1 | 2 | 3 | |
| `active` for one burst | 1 | 1 | 1 | 4 phone / 10 PC |
| `lights` | 0 on a real phone; 1 in Studio on a PC even when forced to tier 1 (the light rule checks the device) | 1 | 1 | 2 |
| `particles` in flight (one burst) | about 28 | about 80 | about 100 | 220 phone / 700 PC; over it, new bursts drop to tier 1 |
| moving parts under `workspace.VFXLibrary.EnergyImpact` at peak | about 13 | about 32 | about 39 | 24 phone / 48 PC per effect |
| Beams (lightning bolts) | 42 (3 bolts) | 70 (5) | 84 (6) | |
| cleanup | `workspace.VFXLibrary` has no `EnergyImpact` folder about 1.0 s after the burst (the sound plays out on its own in Terrain) | same | same | |

Also check: no `[VfxLibrary]` warnings in the output; the shake follows the Settings toggle; with `VfxLibTier = 1`, no shards, dark smoke, specks, impact lines, fork sheets, energy trails or second floor ring.

## Verdict

PASS / FAIL / NOT TESTED per run. Put the videos in `/mnt/project-files/side-by-side/` and the log lines in `tests/studio/`.

## Round 2 (12-05, after QUINN's first film and DANA's E1-E7)

- E1: one impact per hit. While Skyfall is bound to EnergyImpact, the Warrior kit skips its own Skyfall impact (Heavy recipe, the SkyfallLand cast and the Skyfall_Base flipbook). Only the swing trail stays. Check: no red ring, red lightning, black star or pink wash in the first frames.
- E2-E7: shell 0.25 s / 8 studs, glow 0.12 s / 16 studs, 1 invert frame, floor rings end at 20 / 24 studs, 4 gunmetal wedge shards, cracks gone by 0.9 s.
- Debris and spikes keep away from the camera (smaller, mirrored away, hidden within 6 studs).
- Refilm with townsfolk off. Takes: AFTER-2 at the same angle, a 0.25x frame-step take, Skyfall x3 in a row, and tiers 1-3.

## Final numbers (DANA, 12-05)

| Layer | Value | Pass bar |
|---|---|---|
| Core Glow flash | Life 0.10 s, To 12, Hold 0.02, at shin height (Offset 1.2) | hero whited out for 7 frames or fewer at 60 fps (YAVG 150 threshold) |
| Floor ShockRing (rim) | To 18 | ends inside the outer ring |
| Floor ShockRing (dark wake, tier 2+) | To 20 (radius about 10) | outer ring ends within about 1 stud of the 14x14 hit box corners |
| Other white layers (round 4) | StarBurst 0.07 s / 14; ImpactLines 0.12 s; EnergyBurst sheet 16 studs, Emission 0.6, 0.3 s; Post grade 0.7 for 0.12 s; 1 invert frame with the library's own values (Brightness 0.05, Contrast 0.7, no white lift); light 3 / 24 studs for 0.15 s; bolts 0.32 s; EnergyBurst sheet Emission 0.45, 0.22 s | |
| Cracks | 0.75 s, fade starts at 0.11 s (ease-out) | gone by 0.9 s |
| Smoke and dust (both ToonSmoke bursts, specks end colour) | #1A1D24 -> #22324F, no ground tint; dust wall birth transparency 0.35, Size 4 -> 8, Gravity 20, spawn 0.3 studs up | no olive or green (DANA N2); a dark dust ring at the boots from +0.1 to +0.6 s, never at chest height |
| Folder lifetime | about 1.0 s | about 1.0 s |

Takes: AFTER4 at the same angle plus the 0.25x clip.

Ring instances under `workspace.VFXLibrary.EnergyImpact` (round 5 names): `Ring_Rim` (MeshPart, Neon, the inner floor ring, To 18 = its long side at the end), `Ring_Dark` (MeshPart, SmoothPlastic, the outer wake, tier 2+, To 20), `Ring_Air` (Part plate with a Decal, facing the camera). With no mesh loaded, the floor rings fall back to plates named `Ring_Rim_Plate` / `Ring_Dark_Plate`.
