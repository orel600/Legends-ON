# Test: fix/solo-dev-place @f1d8bf0 and fix/room11-bridges @f132def (2.12.2026)

QUINN. Orel's dev place, Studio multiplayer sessions, test keys player_-1 / player_-2 only (restored; -1 had
+100 coins / level 2 from the stage-3 clears, put back to Coins 25 / level 1 / Warrior). Gate checks on both
branches: rojo build OK, StyLua OK, Selene 0/0.

## fix/solo-dev-place

| Check | Result | Evidence |
|---|---|---|
| Solo stage 2 in Studio is easier | **PASS** | `/dbg stage start 2`, 1 player: `[Wave] 11/30 start: room 5, players 1, W11x5 hp=28`; every W11 hit = **9**. Before the fix the same solo wave used the config values with no solo multipliers: W11 ×6 (CountByPlayers[1]), 40 HP, 12 damage. So: count -1 (×0.75), HP -30%, damage -25%. The "before" column is the config, not a separate run on integrate |
| A 2-player run is unchanged | **PASS** | Same session plus AddPlayers: `players 2, W11x10 hp=40`; hits = **12**. Matches config (count 10, HP 40, damage 12), with no solo multipliers |
| Live cannot be affected | code read | `StudioAlways` only applies under `RunService:IsStudio()`; `Enabled` stays false |

## fix/room11-bridges (DANA docs/concept/room11-bridges-brief.md)

Room 11 = Workspace.Stage1Arena.Room11 (centre z -1700). Bridges found: two `Block`s 4×1×6 at x 985 and 1015, y 5.5 (top y 6 = the platform tops), z -1740, CanCollide true.

| # | Acceptance | Result | Evidence |
|---|---|---|---|
| 1 | Cross west → east platform without the stairs | **PASS** | MoveTo from x 965 to x 1034 along z -1740: reached in 4.3 s, Y constant at 9.1 (root) the whole way, 0 stall ticks |
| 2 | Stepping off a bridge costs nothing | **PASS** | Walked off the 1015 bridge to the south: landed on the floor (y 3.1, z -1728), no teleport to the entry, no fall line in the log. HP loss in that window came only from logged W22/W23/W24 hits (wave 27 was running) |
| 3 | Creatures path across | **PASS (pathfinding)** | `PathfindingService` with AgentRadius 2.0 and 1.5 (the creature cap is 2), no jump, from the west top to the east top: Success, length 70 (= straight line), lowest waypoint y 6.0, 3 waypoints on the bridges. A live creature crossing was not observed separately |
| 4 | No seam | **PASS** | No Y step or stall at either seam in #1; a close capture shows the bridge flush with both platforms, no slit |
| 5 | Waves 27-29 start and finish | **PASS** | `/dbg stage start 3`, `/dbg wave 27`: 27/30 start → cleared 7.0 s; 28/30 start → cleared 7.1 s; 29/30 start → cleared 16.2 s; then the pause for wave 30. Cleared with `/dbg killall`; no "path failed" / stuck lines |
