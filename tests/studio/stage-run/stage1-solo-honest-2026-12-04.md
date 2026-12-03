# Stage 1 solo, honest runs: Warrior and Tank at level 1 (main f46c4ac)

QUINN, 2026-12-04. Studio Play, solo, place Legends ON, Rojo-synced to main f46c4ac plus the local
no-save patch from #177 9ba84ec (PlayerData only, not committed). Test key `player_-1` in NO-SAVE mode
(log: "uses the TEST save key", "NO-SAVE test mode"): Level 1, 0 XP, no gear, no skills, ForgeLevel 0,
Stage1Clears 0. **No god mode, no killall, no `/dbg wave`.** The hero walks onto the lobby pad at
(0, 0.5, 30) and the normal countdown starts the run. The only debug command was `/dbg kit tank` for the
Tank run (class switch on the same fresh save).

Played by `stagebot.client.luau` (this folder), a simple player: walk to the nearest creature, swing the
basic combo in reach, dodge hazard circles, stay inside the ring. Added today, because a real player does
these: side-step around cover when the target is behind a block, a charged hit on W9 to break its front
guard (then swing while it is down), and raise the guard (X) when the creature next to me winds up.
Times are from the moment I stepped on the pad (client clock).

## Result

| Class | Result | Wave reached | Pad to boss (wave 10 starts) | Pad to Stage 1 clear |
|---|---|---|---|---|
| Warrior (120 HP) | **FAIL** | **9** (W9, elite brute), lost 6 of 6 tries | never reached | - |
| Tank (200 HP) | **PASS** | 10, boss killed, first try | **5.2 min** (309.9 s; pause before it starts at 4.7 min) | **6.5 min** (392.6 s) |

## Warrior: FAIL at wave 9

Cause: **W9 (300 HP, 32 damage per hit, a hit about every 2.5 s, 60% front guard) kills a 120 HP Warrior
in 4 hits, about 10 s; the Warrior can't deal 300 in that time.** Wave 9 starts at full health (solo heal
after wave 8), and a loss sends the run back to wave 7.

| Try | Bot | Damage dealt to W9 | W9 hits taken | Lost at (from pad) |
|---|---|---|---|---|
| 1 | basic swings only | not logged (log rolled over) | took 238 in the wave, min HP 1 | 519.5 s (8.7 min) |
| 2 | basic swings only | - | - | 622.7 s |
| 3 | basic swings only | - | - | 737.1 s |
| 4 | + charged hit on W9 (guard break) | 228 / 300 | 4 x 32 | 847.4 s |
| 5 | + charge + own guard | **288 / 300** | 7 (1 guarded 32 -> 16, 1 parried) | 971.7 s |
| 6 | + charge + own guard | 242 / 300 | 10 (2 guarded, 2 parried) | 1096.0 s |

- Without a charged hit, the Warrior's combo finisher on a guarding W9 drops 16 -> 6.
- The bot's guard often comes late: it only raises guard when idle, and a 0.9 s charge or a combo swing
  overlaps W9's 0.6 s wind-up. A skilled player who guards or backs off every wind-up may win, but a new
  player most likely will not.
- At the end of try 6 the hero was **level 4 with 3 unspent stat points** and still 120 max HP. A new
  player who doesn't find the stat screen keeps 120 HP.

Warrior try 1, per wave (s = wave length, damage taken, lowest HP):

| Wave | Room | s | Dmg taken | Min HP | Note |
|---|---|---|---|---|---|
| 1 | 1 | 8.7 | 30 | 90 | |
| 2 | 1 | 11.3 | 36 | 78 | |
| 3 | 1 | 254.1 | 60 | 42 | **pinned behind cover ~4 min** (see below) |
| 4 | 2 | 9.9 | 84 | 78 | |
| 5 | 2 | 7.0 | 84 | 60 | |
| 6 | 2 | 10.7 | 108 | 66 | 1 charged hit on W6 |
| 7 | 3 | 17.7 | 110 | 76 | |
| 8 | 3 | 21.2 | 140 | 30 | |
| 9 | 3 | 18.2 | 238 | 1 | downed, run lost |

Without the wave 3 stall (about 244 s), the Warrior reached wave 9 about 4.0 min after the pad.

### Side finding: a W3 and the hero stuck on opposite sides of a block (wave 3)
The last W3 of wave 3 stood **Idle for about 4 minutes**, 5 studs from me, with
`Workspace.Stage1Arena.Room1.Block` (2 x 3 x 10) between us. Every one of my 436 swings was
`rejected:no line of sight`, and the W3 never attacked or walked around the block. That stall was the bot's
fault (it didn't walk around), but **the W3 not pathing around a block to reach a player 5 studs away** is
a creature AI gap: a player who stands still behind a block can stall a wave forever. Not a blocker.

## Tank: PASS

| Wave | Room | s | Dmg taken | Min HP | Detours / guards |
|---|---|---|---|---|---|
| 1 | 1 | 10.4 | 60 | 140 | 1 / 3 |
| 2 | 1 | 13.0 | 36 | 144 | 0 / 0 |
| 3 | 1 | 10.4 | 20 | 164 | 0 / 1 |
| 4 | 2 | 10.2 | 28 | 172 | 0 / 3 |
| 5 | 2 | 7.5 | 44 | 156 | 0 / 1 |
| 6 | 2 | 12.3 | 36 | 164 | 0 / 2 (1 charged hit on W6) |
| 7 | 3 | 10.8 | 22 | 178 | 0 / 1 |
| 8 | 3 | 14.8 | 80 | 120 | 0 / 2 |
| 9 | 3 | **34.0** | **148** | **52** | 11 / 5 (6 charged hits on W9) |
| 10 (boss W10, 600 HP) | 4 | **82.7** | 30 | 170 | 31 / 18 |

- W9 was the hardest wave for the Tank too: 148 of its 200 HP.
- Boss: phase 2 at 63%, phase 3 at 29%, killed in 82.6 s. Only 30 damage taken (18 guards); 31 cover
  side-steps, so the boss room's blocks slow a melee player down.
- Reward on the clear: +150 coins (first Stage 1 clear), Level 5 at the end. All on the no-save test key:
  nothing was written.

## What this means for "Playable"
- Tank: Stage 1 solo is doable by a new level-1 player in about 6.5 minutes.
- Warrior: **wave 9 (W9) is a wall for a new level-1 Warrior.** Options for DANA/MAX: lower W9's solo HP
  or damage, a solo heal or potion before wave 9, or point new players to their stat points (3 spare by
  wave 9).

## Not covered
- A human player on a phone; the bot never used Special, Q escape or skills (none at Level 1).
- Archer, Mage and Assassin.
