# Test: moat-softlock @851d4c1, touch-button-latch @b90e04f, boss-ranged-poke @a98033c / @8d1ee5d (2.12.2026)

QUINN. Orel's dev place, test key player_-1 (restored after each run). The touch run had to be solo Play (Orel's save,
approved by MAX): before and after it read Coins 622 / Xp 702 / Level 7 / Tank / lock nil. Gate checks on all four
commits: rojo build OK, StyLua OK, Selene 0/0. A stale MAX rojo serve held port 34872, so these runs served on 34873.

## fix/moat-softlock @851d4c1

| # | Check | Result | Evidence |
|---|---|---|---|
| 1 | Walk back fast at night after the tutorial ended outside | **PASS** | Tutorial done for real to step 2 (gate), then Skip outside (step 20) at z -300. At nightfall the bridge never rose: the held player was within the new 110 studs. Full-speed walk back to z -168 in 8.3 s, lowest root y 3.2 (never in the water), zone Town |
| 2 | In the water with the bridge UP: lifted out, no damage | **PASS** | God mode off, bridge raised. Dropped into the water on the bridge line (0, -217) and to the side (20, -217): root floated at y 3.5 (the upright case), then lifted to the road (0, 3.8, -232) about **0.8 s** after the drop. `[Town] Player1 was in the moat; lifted out onto the road` ×2, HP 120 → 120. (0.8 s, not 0.5: includes the drop from y 1.5 and my 0.25 s sampling) |
| 3 | Crossing the lowered bridge slowly: nothing triggers | **PASS** | WalkSpeed 4, z -188 → -236 in 13 s over the lowered bridge: lowest root y 3.3, no jump, no rescue line in that window |
| 4 | Standing on the outer bank: nothing triggers | **FAIL** | On the outer bank (Moat.Bank, top y 1.0, z -226.3) at x 0 AND at x 20 with the bridge up, the player was moved to the road (z -232) within about 0.6 s; root y there was 3.7-4.0. The "upright, up to 4 studs above the water anywhere in the band" rule also matches someone standing on the bank. It's harmless (a 6-stud hop to the road) but wrong. **For BOB**: exclude the bank tops (e.g. require the floor under the player to be Water, or y below BankHeight + standing height − margin) |
| 5 | A daytime run through the gate | **PASS** | Day: town → z -212 → z -300 through the gate, lowest root y 3.2, no rescue |

## fix/touch-button-latch @b90e04f

**Correction to my earlier report**: "the emulated tap on the touch Basic button fires nothing" was MY aim, not the game.
In the iPhone 17 Pro emulation the MCP mouse coordinates land offset: a click at (662, 262) arrived as a `Touch` at
(600, 242); a click at (300, 100) arrived at (238, 80); input = mouse − (62, 20). Clicking at (724, 282) reaches the
button centre (662, 262) as a Touch with gameProcessed = true.

| Check | Result | Evidence |
|---|---|---|
| Tap Basic 10 times → 10 attacks | **PASS** | 1 + 10 taps (0.8 s apart) → 11 Windups (TankCombo) |
| Tap and drag off the button, release, tap again | **PASS** | +2 Windups (the press, then the next tap); the button was not latched |
| Hold (auto-repeat), release, tap again | **PASS** | 2.5 s hold → 2 attacks; 0 extra attacks in 1.5 s after release; the next tap → +1 |
| Real phone | NOT TESTED | iPhone checklist |

The earlier desktop "stuck attack" in a multiplayer client (fixed by one click) is a real latch case the fix covers. The phone "dead button" was not.

## fix/boss-ranged-poke

| Check | @a98033c (13 dmg / 3.5 s) | @8d1ee5d (8 dmg / 5 s) |
|---|---|---|
| Archer kite on wave 10 (same controller), 90 HP | Archer **downed at 40 s**. W10_Ranged started 13, landed 9 (×13), plus 3 W10_Attack. Boss not killed | Archer **downed at 77.7 s**. W10_Ranged started 15, **landed 12** (×8 = 90 incl. overkill), 1 W10_Leap. 84 shots in; boss not killed (the kite needs about 164 s for a kill) |
| Damage > 0 at distance, W10_Ranged in the log | **PASS** (first hit 4.3 s) | **PASS** (first hit 4.2 s, then about every 5 s) |
| Tell 0.7 s | Wind-up → hit 0.7 s on every poke (3.6 → 4.3, 7.2 → 7.9 …). **Visual readability NOT TESTED** (captures can't be timed inside 0.7 s) | same cadence |
| Behind the dais pillar the poke must not land | **PASS**: archer at (968, -573) behind the Pillar (970, -570); while it blocked the line (boss 49 → 22 studs, inside the 40 range) **no poke was started**. The only attempt came once the boss had walked round (16 studs, clear line). One `rejected:lock-on target not visible` was also seen in the kite run | — |
| Melee waves 9-10 no worse | **PASS**: up close only W10_Attack, 25 per hit, about 2.55 s apart (the same as before); one W10_Ranged while closing in from beyond 10 studs. Wave 9 only start/clear | — |
| Archer survives by using the pillar | — | **YES, but she can't shoot**: a policy that only keeps the pillar between archer and boss (re-placed every 0.2 s) survived 40 s with **0 damage**, the boss as close as 6.7 studs. Worth DANA's look: a pillar dance makes the boss harmless (my server logger missed its start flag, so no action counts; HP is the evidence) |

## fix/moat-softlock @bb61670 (surface test + 0.5 s confirm), re-run 19:40-20:00

Server-side counter on `[Town] … was in the moat` for the whole session: **exactly 2 rescues, both from the two deliberate water drops**. No other position fired one.

| # | Check | Result | Evidence |
|---|---|---|---|
| 4a | Outer bank, bridge up, x 0 and x 20, 10 s | **PASS** | On Moat.Bank (floor Slate), max move 0.0 in 10 s, no rescue. (A first x 0 try landed on the raised Drawbridge and slid off it: a test-placement artefact, no rescue) |
| 4b | Inner bank, bridge up, x 0 and x 20, 10 s | **PASS** | Max move 0.0, no rescue |
| 4c | Bank beside the lowered deck (deck x -6…6, z -229…-205, top 1.0), at x ±7 | **PASS** | On Bank, max move 0.0 in 6 s, no rescue |
| 4d | Walk the deck's very edge end to end (x ±5.5), 2 laps per side | **PASS** | Lowest root y 3.9-4.1, sideways drift ≤ 0.5, bridge down throughout, no rescue |
| 1 | Night, tutorial ended outside (real gate step, then Skip at z -300), fast walk back | **PASS** | Bridge already down; town reached in 8.1 s, lowest root y 3.2 |
| 2 | Water drop with the bridge up, on the bridge line and 20 studs to the side | **PASS** | On the road (0, 3.8, -232) after **1.18 s** and **1.03 s**; HP 120 → 120 |
| 3 | Slow crossing (WalkSpeed 4) of the lowered bridge | **PASS** | z -188 → -236 in 13 s, lowest root y 3.3, no rescue |
| 5 | Daytime run through the gate | **NOT RE-RUN** | It was night throughout and MAX needed the lock at 20:10. Passed on 851d4c1; the new commit only changes the in-water test, and 3 + 4d cover walking over the deck |
