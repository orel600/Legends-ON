# fix/anim-polish @ a345dd4: FAIL (Titan landing jump: clip time skips; holster draw still 0.06 s; Warrior charge-entry flip)

QUINN, 2026-12-04. Studio Play, `player_-1` no-save, rigged Tank and Warrior. Gates clean on `git archive a345dd4`.
0 client/server errors. Frame measurements only from runs at 60 fps (Studio in front); runs where Studio fell
to ~15 fps (window not in front, or animlog printing every frame) were thrown away.

| # | Check | Result |
|---|---|---|
| a | Titan Slam landing jump | **FAIL, still 89°** (LeftLowerArm, the frame where the Titan clip reaches t 0.55). Cause from `[AnimLog]`: the Titan track **holds at t 0.30-0.33 from +0.487 s to +0.618 s, then jumps to t 0.55 at +0.635 s** (0.22 s of clip skipped in one frame). FallAnim and Tank_Idle only blend underneath (Core). So the clip is paused (hit-stop on the lashes?) and then snapped forward to the server's timeline instead of playing on from 0.33 |
| b | No 30-53°/frame at entries | **FAIL in 2 places.** (1) Tank attack drawn from holster: Combo1 weights 0.28/0.56/0.83/1.00 per frame = still the 0.06 s fade (FadeInSlow not applied), steps 32/41/34/25°. (2) **New: Warrior Charge entry: a 147° RightLowerArm flip in one frame** at ChargeStart weight 0.67, t 0.09, in 2 of 2 runs (was 31-53° over 4 frames at 1992216). Probably the slower fade blends idle -> ChargeStart across a ~180° forearm roll and the slerp flips. PASS: Warrior Lunge 13-16°, Guard_Raise 10-15°, skill windups (Whirl 12-36, Cry 11-14, Skyfall 13-31), combo hits 1-3 8-19° with Strike on time; Tank combo 2-3 2-18°, Tank guard/EB/Bulwark fine |
| c | animlog shows numeric ids | **PASS**: `Tank_Skill_TitanSlam_Full#73032640436705`, `Tank_Idle#71869121644702`, `FallAnim#507767968`; Studio registers only 32 local clips (those without ids) |
| d | Parry, both classes | **PASS (Tank)**: `parried` -> `hit parry`, Tank_Parry_Full plays over Guard_Loop, TrainingDummy Active -> Stunned, 3 emitters + 1 sound + HitConfirm. **Warrior**: `parried` x3, Warrior_Parry_Full plays (twice in a row on 2 parries), HeavyDummy Stunned and pushed 3.9 studs over 0.3 s, 1 new Sound; the visual WarriorFX parry flash is pooled, so it could not be counted by new instances: NOT VERIFIED |
| e | Plain R15 unchanged | **PASS**: Archer shots swing (119° at the shoulder) and return to 0°; plain kits don't use CharacterAnimator's rig path |

Note: `/dbg parryall` needs god off (god = "target invulnerable"). With 2 dummies, the nearest NPC is the
one that attacks; face it, or the hit is "guard bypassed: outside arc".
