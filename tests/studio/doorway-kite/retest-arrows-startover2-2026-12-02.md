# Test: fix/archer-wild-arrows @bc8bd93 (incl. e783281) and fix/start-over @65f31c0 (2.12.2026)

QUINN. Orel's dev place, Studio multiplayer sessions, test key player_-1 only (unchanged at the end: Coins 25,
Warrior, TutorialStep 1, lock nil). Gate on both: rojo build OK, StyLua OK, Selene 0/0.

## Archer arrows vs wild camp creatures (item 7 of the doorway re-test)

Input state: clean. Movement and clicks worked normally before the test, and every shot shows `Idle -> Windup`
on the server.

| Check | Result | Evidence |
|---|---|---|
| Stale saved `WildLands` folder (bc8bd93's suspect) | **Not the cause here** | The Edit DataModel of Orel's place has **no** WildLands folder. At runtime there is 1 folder; all 8 WolfDen LogStaves have CanQuery = false on the server and on the client (only `WolfDen.Pole` is queryable) |
| Real click shot at a Biter Den W1, 37 studs, from outside the box (x -63, z -240) | **PASS** | `attacker=Player1 target=W1 move=ArcherShot1 damage=8 result=hit arrow`, then `arrow ended:spent after 34 studs` |
| Scripted remote shot (the 2.12 method), same spot | **PASS** | A second `hit arrow` (8) and `arrow ended:spent after 40 studs` |
| Another shot into the camp | **Blocked by a prop** | `target=TentPanel ... result=arrow stopped by the world`, `arrow ended:world after 34 studs`. **`WolfDen.Lair.TentPanel` reports CanQuery = false, CanCollide = true on the server**, yet the arrow stopped on it, so the arrow sweep still collides with CanQuery-false parts (36 TentPanels across the camps). Likely the cause of the 2.12 "no damage" shots. **For BOB** |
| Melee (Warrior) on camp W1s | **PASS** | One click: `WarriorCombo1 damage=10 result=hit` ×3 (three W1s in the arc) |
| Provoker answer (a hit W1 comes after an archer outside the box) | **NOT TESTED / unclear** | After a hit from 47 studs (box half 42, ProvokeReach 90) the W1 stayed in camp (8 s watched). It may not be able to leave its box; not settled |
| Roaming wild creature, archer tutorial step 3 (a wild kill) | **NOT TESTED** | Out of time; arrows do hit wild W1s, so step 3 is likely fine |

## fix/start-over @65f31c0: the card from the title screen

| Check | Result | Evidence |
|---|---|---|
| Title screen → SETTINGS → Start over | **PASS** | The card shows (capture); the earlier FAIL is fixed |
| "Keep my save" on the title screen | **PASS** | The card closes; the title screen is back (PLAY / SETTINGS), and no HUD leaks onto it |
| After PLAY: Menu → Settings → Start over → card → Keep | **PASS** | The card shows over the game and closes cleanly; the HUD is back |
| No reset happened | **PASS** | No `[StartOver]` reset line; player_-1 unchanged |
