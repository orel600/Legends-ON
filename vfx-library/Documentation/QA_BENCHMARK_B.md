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
| moving parts under `workspace.VFXLibrary.EnergyImpact` at peak | about 15 | about 35 | about 43 | 24 phone / 48 PC per effect |
| Beams (lightning bolts) | 42 (3 bolts) | 70 (5) | 84 (6) | |
| cleanup | `workspace.VFXLibrary` has no `EnergyImpact` folder about 1.5 s after the burst | same | same | |

Also check: no `[VfxLibrary]` warnings in the output; the shake follows the Settings toggle; with `VfxLibTier = 1`, no shards, dark smoke, specks, impact lines, fork sheets, energy trails or second floor ring.

## Verdict

PASS / FAIL / NOT TESTED per run. Put the videos in `/mnt/project-files/side-by-side/` and the log lines in `tests/studio/`.
