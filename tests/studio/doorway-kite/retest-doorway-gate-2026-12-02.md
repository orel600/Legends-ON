# Re-test: fix/doorway-gate @09d40ea and fix/w5half-model @7748eb1 (2.12.2026)

QUINN. BOB's 8-item list. Orel's dev place, Studio multiplayer session (1 client), **test key `player_-1` only**:
snapshotted before and restored after (Coins 25, Xp 0, Level 1, LastClass Warrior). Orel's own save was never loaded.
Gate checks on both branches: rojo build OK, StyLua OK, Selene 0 errors / 0 warnings.

| # | Item | Result | Evidence |
|---|---|---|---|
| 1 | Archer boss run (wave 10, room 4), kite controller RUN 1 (`tests/studio/archer-kite/kite.client.luau` policy) | **PASS** | Boss dead **203.6 s** after the wave start (baseline 82.8 s / 59.6 s). **Damage taken 50** (90 → 40; baseline 0). **Boss attacks 3**: W10_Attack hits at 4.8 s and 7.4 s, W10_Leap at 85.1 s (baseline: zero after the wave start). Archer range x 933-1067, z -577 to -443: the whole room, not a doorway strip. The first try, before the controller ran, also downed a standing archer in 4 hits (7.1-14.8 s) |
| 2 | Wave-5 peek cycle | **PASS** | The archer cannot pass z -102 (edge -100; the shutter is in the wall plane). The W5 stayed on her (distance 3-4), and HP went 76 → 6 in 9 s |
| 3 | 300 s stand on a non-boss wave (wave 6, god mode, no shot) | **PASS** | `[Wave] 6 timed out: run lost` at 300.2 s → Stage_State Lost → `[Wave] retry from wave 4 (Milestone)` (Pause w4 at 303.3 s). Coins 43 → 43, Xp 80 → 80, Level 2 → 2. No "cleared" line and no reward. The RunLost banner itself was not captured (log only) |
| 4 | Doorway safety at wave start | **PASS** | (a) In room 1's archway (z -67.9, wall plane -70) at the wave-3 start: moved to the entry (z 55.0) at once, and the shutter closed behind (CanCollide true). (b) In the corridor (z -91.9) at the wave-4 start: moved to room 2's entry (z -115.0). Never stuck |
| 5 | Room transitions | **PASS** | Pause before wave 4: Room1 and Room2 doorways open, Corridor1 gate open. Walked room 1 → corridor in 8.7 s. Wave 4 start: both Room2 doorways sealed, and Corridor1 gate closed behind. `/dbg wave 5` mid wave 4: in the 2 s pause both Room2 doorways open, then sealed again at the wave-5 start. Note: wave 4 is in **room 2** (the list said room 3) |
| 6 | Boss hold-ground | **PASS** | The boss still chases and attacks (item 1 and this run: 2 hits). The archer was downed at 10.7 s. Then, through the Lost state, the boss stood still at x 1000.0, z -461.3 (sampled every 0.5 s) and did not walk back to its dais (spawn about z -520) |
| 7 | Open-world camp (Biter Den, -110, -240) | **Leash PASS / provoker NOT TESTED** | After I left the camp box, all 5 W1s stayed or returned within 12 studs of the camp centre. Provoker: **archer arrows did no damage to camp W1s at all**: 0 `[Combat]` lines, HP 25 → 25, from 44-68 studs outside and even **4 studs inside the camp**. A log palisade (`WildLands.WolfDen.Lair.LogStave`) blocks the south line of sight, but the 4-stud shot has no such excuse. The fix doesn't touch attack code. **Separate finding, needs a check on main** |
| 8 | fix/w5half-model: W5Half wears W5's model | **PASS** | Boot: `[Models] all 48 of 48 expected models are in ServerStorage.Models` (before: 1 of 49 missing, W5Half). `/dbg spawn W5Half`: MeshPart W5_Quill (the same mesh id as W5), mesh 0.72×0.90×1.60 vs W5 1.17×1.46×2.60 (about 62%) |

Side notes:
- **Item 1, for DANA:** the fix closes the doorway hole. But after 7.4 s the boss never landed another hit on a kiting archer over about 190 s; open-room kiting is still very safe. That is a balance call, not this bug.
- The test client got stuck holding the attack button after the session opened: auto-repeat of the basic attack rooted the archer. One mouse click in the client window cleared it. This is a harness artefact, not a game bug.

# Pacing numbers for DANA's daily-systems audit (docs/concept/daily-systems-first-session.md @41834ab)

**1. Kills in one stage-1 solo run: 23.** Measured with a spawn counter on `workspace.Creatures` through waves 1-10 (solo):
W1 ×4, W2 ×3, W3 ×3, W4 ×3, W5 ×1, W6 ×1, W7 ×3, W8 ×2, W9 ×1, W10 ×1 = 22 spawns, plus the W5 splitting into 1 W5Half on death (solo count 1) = **23 kills for a clean run**.
- Wave 8's W1 ×6 escort is `OnlyIfMixed` and did not spawn. My earlier config count of 29 was wrong.
- Lost waves re-spawn and add kills.
- So **"kill 40" needs about 1.7 clean stage-1 runs, or one run plus about 17 wild kills, in one session.** For a new player that is unlikely on day 1.

**2. Gate → forge: about 16-18 s of walking, when the player knows the way.**
- Path from just inside the town gate (0, -170) to the forge's front (Hub.Forge at -18, 12): **187 studs, walked in 11.1 s** at WalkSpeed 16.8 (Archer). That is about 11.7 s at the default 16.
- The tutorial ends outside the gate (Town Gate place centre z -252, gate z -198): about 80 more studs, about 5 s.
- At night the gate is shut (`TownGateRaised` false). Pathfinding from outside finds no path until the lever is pulled.
- Measured with PathfindingService plus MoveTo on test key `player_-1`, not a fresh key: walking time does not depend on the save. A real new player without a marker to the forge will take longer. NOT measured: time to find it.
