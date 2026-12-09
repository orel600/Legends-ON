# Warrior attack clips: rig-animator review and polish (12-09)

The basic combo (WB) is not touched. Clips reviewed: Lunge, Parry, Guard raise, Whirlwind charge start and release, and the Whirlwind, Battle Cry and Skyfall skills.

Method: each dense `kfs/*.rbxmx` clip was converted to a rig-animator clip (`kfs2clip.py`, rig `warrior.json` built from `rest_frames_SwordFighterRig.json`). rig-animator's motion check (`anim.py motion`) was run on it, and every verdict was fixed with `polish.py`. The poses were written back in place (`writeback.py`), into the Full clip and its Windup / Strike / Recover phase clips. Phase boundaries, clip lengths and Hit / StrikeStart / RecoverStart markers are unchanged, so hit frames, damage and cooldowns are untouched.

| Clip | Verdict before | Fix | After |
|---|---|---|---|
| Lunge | nothing found | untouched (ids kept) | clean |
| Parry | rArm path corner (69 deg in one frame) | 5-tap smoothing of the arm chain 0-0.09 s | clean |
| Guard raise / Charge start | ends while moving | ease-out settle on the last 0.05 s | clean |
| Battle Cry | arms lead the hips; no anticipation | hips-lead lag cascade; arm draw-back before the roar | clean |
| Skyfall | arm leads the hips | lag cascade (x2) | clean (heavy-hit startup is the skill's 0.6 s windup) |
| Whirlwind release | **the recover spun a full turn BACKWARDS** (a hitch at 0.32 s); arm leads | unwind: the recover returns the short way, eased; lag cascade | clean |
| Whirlwind skill | **the recover spun 2 turns backwards in 10 frames (108 deg a frame)**; constant-speed spin; ends moving | unwind (short way), ease over the spin, smoothing; lag | 1 note left: "fast part 19 frames": a sustained spin over the skill's 0.5 s active phase is the move's design, not a snap strike |

`*.motion.png` are rig-animator's motion pictures of the written clips (read back from the rbxmx).

The 17 changed clips were uploaded to the LegendsOn group, and their ids were swapped in `AnimationConfig.WarriorClipIds_v2`; each changed line is marked "12-09 rig-animator polish". Rollback = restore the ids on those lines ("was ...").
