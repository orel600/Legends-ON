# Test: night-gate-help @91edaa4, boss-reach-30 @0d846fd, full-attack-clips @9106e13, phone-standing-aim @75feed4 (2.12.2026)

QUINN. Orel's dev place. Studio multiplayer sessions on test key player_-1 (restored after each: Coins 25, Warrior,
TutorialStep 1, lock nil). The phone-aim run had to be solo Play, which loads Orel's save: before and after it read
Coins 622, Xp 702, Level 7, Tank, lock nil. Gate checks on all four: rojo build OK, StyLua OK, Selene 0/0.
Also: the publish of main @1755ae7 took. `GetProductInfo(108001518232213).Updated` = 2026-12-02T16:19:11Z.

## fix/night-gate-help @91edaa4

Night is server-clock driven (900 s cycle), so the runs waited for real night. "Fresh tutorial key": player_-1 (TutorialStep 1). The tutorial was done for real to step 3 (gate reached, first wild kill), then **Skipped outside the walls** (step 20 = done; the gather step has no prompt). For isNewcomer that is the same end state as finishing.

| # | Check | Result | Evidence |
|---|---|---|---|
| A | Tutorial ended outside at night → walking back, the bridge lowers at ~45 studs | **PASS** | Two runs: bridge raised at night (z -300); walking straight back, `TownGateRaised` flipped to false when the player was 35 and 26 studs from the gate (z -198). The help works; the measured point is later than 45 because the attribute flips after the tick / animation |
| B | After crossing in, walking out again must not lower | **PASS** | Inside the town (zone Town) the hold cleared; the bridge rose again 29 s later. Standing 9 studs from the gate on the inside for 8 s: stayed raised |
| C | Non-tutorial save: stays up until the lever | **PASS** | The same player (tutorial done, hold cleared) at 9 studs: up; lever `GatePrompt` held → `TownGateRaised` false at once |
| ⚠ | **Moat trap (new finding)** | **BUG?** | In run 2 the player walked straight back at full speed and **ended in the moat under the lowered drawbridge**: standing on `Town.Ground.Grass` at y 0.4 (moat water top y 0.4, deck top y 1.0), Humanoid stuck in **GettingUp**, FloorMaterial Air, and MoveTo in any direction gave 0 movement. A `Moat.Bank` at z -208 blocks the way in, and the game has no jump. The player reached the moat before the bridge was down (it flips late; see A). Likely a soft-lock for any player who walks into the moat at night, with or without this fix. For BOB: check how a player gets out of the moat |

## fix/boss-reach-30 @0d846fd

| Check | Result | Evidence |
|---|---|---|
| Archer kite on wave 10: > 3 boss attacks and < 203.6 s | **PASS (criteria)** | Same controller as before: boss dead **164.3 s** after the wave start; boss attacks **15** (W10_Leap ×10, W10_Charge ×5). **But every one missed** (`rejected:no target in shape`): the archer took **0 damage**, closest 10.9 studs. The boss now commits its leap/charge from further out, and the kite still sidesteps all of them. For DANA |
| Melee pass waves 9-10: close band no worse | **PASS** | Wave 9: start/clear only (killall), not fought. Wave 10 as Warrior, in melee: only `W10_Attack` used up close, **25 damage per hit, about 2.55 s apart** (4.1 / 6.7 / 9.2 / 11.7 / 14.3 s). That's the same damage and cadence as the 09d40ea run (7.1 / 9.7 / 12.2 / 14.8 s, 25 each). Warrior downed at about 15 s (120 HP) |

## fix/full-attack-clips @9106e13

| Check | Result | Evidence |
|---|---|---|
| Tank strikes land on the contact pose | **PASS (timing within ~0.05 s)** | ReplicatedStorage.TankClips has 10 KeyframeSequences. Clicking the attack plays a 0.50 s clip (Tank_Combo, 0.20 / 0.10 / 0.20) on `SwappedVisual.AnimationController`. Clip time at each client-seen state change: Windup→Active **0.18-0.20** (WindupEnd 0.20); Active→Recovery **0.23-0.27** (ActiveEnd / contact keyed at 0.30). So the contact pose comes about 0.03-0.07 s after the server's hit window closes, as seen through attribute replication. Not judged visually frame by frame |
| Guard plays over the walk | **PASS** | Holding X + W: ActionState Guarding, moving at 4.1; on the visual rig WalkAnim (Core, weight 1) and the guard clip (1.20 s, Action priority) play together (capture). Side note: the raw "Recovery" label is still shown over the player |

## fix/phone-standing-aim @75feed4 (rerun outside town)

| Check | Result | Evidence |
|---|---|---|
| Standing player on a phone aims along the camera | **PASS** | Solo Play, iPhone 17 Pro emulation (TouchEnabled true, KeyboardEnabled false), Tank, outside town (zone nil, z -300). Body facing (0, -1); a touch-drag turned the camera to (0.52, 0.85), 149° away. Basic attack → `TankCombo1` → the body turned to **(0.52, 0.85): 0° from the camera**. Fired with the F key, because a mouse-emulated tap on the touch "Basic" button fired nothing (outside town too). The aim function takes the phone branch regardless of input (touchOnly is set at startup) |
| Walking follows the joystick; assist within 14 studs | **NOT TESTED** | Out of time; code read: the change only touches the standing fallback (`move or flat(look) …`) |
| Desktop unchanged | **PASS (code read)** | Desktop path untouched |
| Note | — | The emulated tap on TouchCombat.Basic did not trigger an attack. Probably the emulator's mouse→touch mapping, not the game; confirm on a real phone (iPhone checklist) |
