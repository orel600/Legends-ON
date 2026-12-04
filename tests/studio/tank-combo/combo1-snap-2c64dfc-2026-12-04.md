# fix/combo-snap-ids @ 2c64dfc (Tank_Combo1_Full -> 130820601111621): FAIL on the start snap

QUINN, 2026-12-04. Studio Play, test key `player_-1` with no-save, `/dbg kit tank`, `/dbg god`, rigged Tank
(HeroVisuals.Tank on). Studio plays the uploaded ids for the `_Full` clips (the local KeyframeSequences are
named `Tank_Combo1` etc., so they don't override). Local gates on a `git archive 2c64dfc` copy: stylua,
selene 0/0/0, rojo build clean.

Method: a client RenderStepped recorder of the SwappedVisual bones (Upper/LowerArm, Hand, both sides)
`TransformedCFrame` and the playing tracks, during a warm-up F, 2 s of READY idle, then F F F 0.55 s apart.
Per-frame step = rotation angle between consecutive frames (60 fps). A/B: the same run on main 7137e8c
(old id 96870472797932).

| | main 7137e8c (old C1) | branch 2c64dfc (new C1) |
|---|---|---|
| C1 first frame out of READY idle | **52°** (RightLowerArm; LeftLowerArm 49°) | **49°** (LeftLowerArm; RightLowerArm 49°) |
| C1 frames 2-8 | 11, 29, 37, 27, 21, 10, 3°: RightLowerArm rolls to 176° off idle | 8, 12, 23, 21, 13, 6, 9°: RightLowerArm peaks at 97° off idle |
| C1 biggest in-clip 1/60 s step | **106°** RightLowerArm at 0.28 s | about **23°** (no step above 23° until hit 2) |
| C2 first frame / biggest in-clip | 50° / 119° LeftLowerArm at 0.28 s | 49° / 120° LeftLowerArm at 0.28 s |
| C3 first frame / biggest in-clip | 41° / 125° LeftLowerArm at 0.45 s | 46° / 104° LeftLowerArm at 0.45 s |
| chain C1 -> C2 -> C3 | plays | **plays** (each track starts as the previous fades) |

Findings:
1. The in-clip forearm roll of Combo1 is gone (106° step -> at most about 23°). PASS.
2. **The start snap is still there**: in the first frame of hit 1 out of the READY idle, both forearms turn
   41-52° at once, the same as on main. Hits 2 and 3 do the same. It is the same size with the old and the
   new clip, so it comes from the idle -> action transition (frame 0 of every combo clip vs `Tank_Idle`,
   or the fade-in), not from the part ARI de-spiked. FAIL for "hit 1 starts with no snap".
3. Hits 2 and 3 are unchanged (same ids) and still hold their own one-frame forearm flips: 119-120° (C2,
   0.28 s) and 104-125° (C3, 0.45 s). Same fix as Combo1 needed there.

## 1992216 (HeroPose: no Hold under a rigged kit's idle clip + 36 de-spiked ids): combo snap gone; Titan Slam keeps one arm jump
Setup as above, plus: in Studio the local KeyframeSequence folders (WarriorClips etc.) were renamed for the
run (`[Anim] Studio: 0 local clips registered`), because `StudioPreferLocalClips` would otherwise play the
old local Warrior clips over the new ids. Renamed back after. Gates clean on `git archive 1992216`.
0 `[Anim]` load warnings, 0 client/server errors.

| Check | Result |
|---|---|
| a. Tank hits 1-3 from READY idle (rods drawn) | **PASS**. First frames C1 2, 8, 17°; C2 3, 8, 12°; C3 2, 6, 9° (was 41-52° in one frame). Biggest in-clip step: C1 23°, C2 17°, C3 21° (was 106-125°). Chain C1 -> C2 -> C3 plays |
| a. Warrior hits 1-3 | **PASS**. Hit 1 windup first frame 9°; in-clip max 16-20° on hits 1-2, 32° on hit 3 (no roll flip) |
| b. Tank draw / holster | **Note**. Holster (5 s after the last action): a 0.08 s crossfade, steps 18, 26, 16, 10°. Drawing into an attack from the holstered idle: the action's 0.06 s fade-in, steps 31-47, 36-40, 29-32° over 3 frames (~115° in 0.05 s), same as the rods jumping from back to fist. No single-frame pop, but quick |
| c. Charging / Guarding clips | **PASS**. Tank: EarthBreaker charge + release, Guard raise/loop, all steps <= 17°. Warrior: ChargeHold 1°, Guard_Loop 0°, Guard_Raise 18° max in-clip |
| d. Attack with no clip swings and returns | **PASS**. Tank `/dbg kit Combo TwoHeavy` (no clip): HeroPose swing, RightUpperArm up to 68° off idle, back to 0° at Idle |
| e. Plain R15 kits | **PASS** (code path): Archer, Mage, Assassin `CharacterAnimator.playsLocomotion` = false, so `clipIdle` is false and Hold is applied as before. Archer shots swing (93° off start) and return within 1° |
| Every changed attack once | Tank: Hook, Throw, Quake, Bulwark, EarthBreaker release in-clip max 17-20°. **Titan Slam: a 60-92° one-frame arm jump at 0.56-0.57 s (the landing), seen in each of 2 runs**, at the same frame as track 507767968 (stock fall/land) fading and Tank_Idle restarting, so it may be the landing locomotion layering rather than the clip. Parry: NOT TESTED (needs an incoming hit). Warrior: combo, Lunge, Whirlwind charge/release, Guard, Whirl/Cry/Skyfall skills in-clip max 7-33°; Parry NOT TESTED |
| Starts from idle (fade-in) on other Warrior actions | Lunge, ChargeStart, Guard_Raise and the skill windups move 30-53° per frame for 3-4 frames as they fade in from the idle (0.06 s FadeIn). Not a one-frame snap |
