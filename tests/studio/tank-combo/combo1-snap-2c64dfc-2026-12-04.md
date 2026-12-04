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
