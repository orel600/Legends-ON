# Test: merge/nir-1202b @4bc20ef, fix/decor-stops-shots @ef79ec4, fix/phone-standing-aim @75feed4 (2.12.2026)

QUINN. Orel's dev place. Studio multiplayer sessions on test key player_-1 (restored afterwards: Coins 25,
Warrior, lock nil). One short solo Play loaded Orel's save for the phone-aim check: before and after it read
Coins 622, Xp 702, Level 7, Tank, lock nil, so nothing changed. Gate checks on all three branches: rojo build
OK, StyLua OK, Selene 0/0.

## merge/nir-1202b @4bc20ef (Nir's 134 commits, 90 src files)

| # | Check | Result | Evidence |
|---|---|---|---|
| 1 | Boot: no "FAILED, the game runs on without it" from the new services | **PASS** | No FAILED line. No error or warning from our scripts at boot (only the known asset-permission noise). The 8 new server services are present (BossFightService, CameraZoneService, PerfProbeService, RestRegen, TreasureProps, WorldBossService, WorldFogService, WorldScenery) |
| 2 | One stage-1 run | **PASS** | `/dbg stage start 1`, god mode, `/dbg killall` per wave: waves 1-10 each `cleared in ~9 s`, then `Stage 1 cleared; on to Stage 2`. Rewards logged (+150 first clear). One new warning: **`[Models] ServerStorage.Models.Creatures.Gnarlhorn is missing: the placeholder look is used instead`** (a new creature with no model file, CLAUDE.md rule 13) |
| 3 | Open-world loop: map (M) + clear a camp | **PASS** | M opens the World Map (capture: legend, waystones 1/4, treasures 0/19, "Mapped 28%"); M closes it. Biter Den woke when I came near (0 creatures while I was in the arena): 5 creatures killed with Warrior combos in 14 s, `[Reward] +10 Coins (wild camp)` |
| 4 | Phone: the tutorial card on the left edge | **PASS (with caveat)** | iPhone 17 Pro emulation (750×381): the "1/3 Head Outside" card is at x 12, y 112 (202×63), under Menu, clear of the joystick and HP bar (capture). Caveat: emulation was switched on in the already-loaded client, so the touch attack cluster was missing and the desktop "B: first / third person" hint showed. Those are artefacts of the test, not the build |

## fix/decor-stops-shots @ef79ec4

| Check | Result | Evidence |
|---|---|---|
| Decor no longer stops arrows | **PASS** | Same 4-spot volley at Biter Den W1s (46 studs around the camp, every W1 within 58). **Control on main f7d1378: 19 shots, 8 stopped by the world, incl. LogStave ×3, TentPanel ×1, Clearing ×1** (plus Trunk ×2, Leaves ×1). **On the fix: 20 shots, 3 stopped by the world: Pole, Trunk, Leaves only.** No decor part (LogStave / TentPanel / Clearing) stops a shot any more |
| Walking into a tent stays solid | **PASS (groups)** | TentPanel is in collision group `Decor`; `Decor ↔ Players` collidable = true, `Shots ↔ Decor` = false. Walking at a 55°-tilted TentPanel, the character went up and over it (a walkable slope), the same geometry as before |
| Arena walls still stop arrows | **PASS** | Room 1, shot at the +x wall from 38 studs: `target=Wall ... arrow stopped by the world`, `arrow ended:world after 36 studs` |
| Note (not this fix) | — | About half the scripted shots end `arrow ended:range` (flew past a 1.6-stud W1) on main AND on the fix (8/19 vs 16/20). That comes from my aim method (root-to-root vector), not from this change. A real click shot at 37 studs hit |
| Note | — | `WildLands.WolfDen.Pole` is still queryable and stops arrows; the trees' Trunk/Leaves too. Probably intended (solid world props), but flagging Pole |

## fix/phone-standing-aim @75feed4

| Check | Result | Evidence |
|---|---|---|
| Standing archer on a phone aims along the camera | **NOT TESTED** | Phone emulation only works in solo Play (the multiplayer test clients load as desktop). In solo Play (Orel's save, Tank, in town) a camera drag worked: body (0, -1), camera (0.49, 0.87). But the touch attack tap fired nothing: no Windup in the log, most likely the town no-combat zone. It needs a run outside town |
| Desktop unchanged | **PASS (code read)** | The diff changes only the touch branch's fallback (`move or flat(look) or flat(root look)`); the desktop path does not use it |
