# Build record: build_log.jsonl

- Blender: 5.3.0; sessions: 1
- Steps: 46; failed: 0; no visible change: 22
- Calls per agent: lead 44
- Build time (sum of step durations): 6.7 min
- Cursor overlay: `schematic` steps were drawn from where each call's real result landed; they are not recorded mouse input. Steps marked `-` ran with no overlay.

## Steps that changed nothing

Fine for a query that only measured or printed; for a building step it means the call missed its target.

- step 7 `lead#5`: make collection for candidate B
- step 9 `lead#7`: show B only
- step 10 `lead#8`: show A only for its look
- step 11 `lead#9`: -
- step 12 `lead#10`: A wins the A/B (more, prouder nodules like ref 060's 8-9 visible chunks; B reads as thin plates); retire B
- step 22 `lead#20`: -
- step 23 `lead#21`: fused high must render
- step 24 `lead#22`: record the art style: realistic (dark-fantasy realism)
- step 25 `lead#23`: -
- step 28 `lead#26`: UV round 2: fewer, larger islands
- step 29 `lead#27`: re-bake after UV round 2; colour without orange paint
- step 33 `lead#31`: -
- step 34 `lead#32`: -
- step 35 `lead#33`: -
- step 36 `lead#34`: -
- step 40 `lead#38`: -
- step 41 `lead#39`: -
- step 42 `lead#40`: rewire maps (reload images from disk: stale cached textures)
- step 43 `lead#41`: wider alpha cut of the main fissures
- step 44 `lead#42`: -
- step 45 `lead#43`: -
- step 46 `lead#44`: export FBX for Roblox, save blend

## All steps

| step | op | intent | new | change | overlay | check | s |
|---|---|---|---|---|---|---|---|
| 1 | lead#1 | new V4 file, empty scene and collections | 0 | objects -108, verts -41733, faces -46349 | - | pass | 0.7 |
| 2 | reference | reference | 0 | - | - | pass | 0.0 |
| 3 | lead#2 | wave 1 candidate A: 12 boulder nodules (seed 7) | 13 | objects +13, verts +33306, faces +66560 | - | pass | 0.1 |
| 4 | lead#3 | wave 1 candidate A2: 12 squashed boulder nodules on a core ( | 13 | - | - | pass | 0.2 |
| 5 | lead#4 | replace ref plane with the alpha-cut silhouette of ref 060 | 0 | objects -1 | - | pass | 0.0 |
| 6 | reference | reference | 0 | - | - | pass | 0.0 |
| 7 | lead#5 | make collection for candidate B | 0 | - | - | no_change | 0.0 |
| 8 | lead#6 | wave 1 candidate B: 10 nodules, seed 21, centre lowered | 11 | objects +11, verts +28182, faces +56320 | - | pass | 0.1 |
| 9 | lead#7 | show B only | 0 | - | - | no_change | 0.0 |
| 10 | lead#8 | show A only for its look | 0 | - | - | no_change | 0.0 |
| 11 | lead#9 |  | 0 | - | - | no_change | 0.0 |
| 12 | lead#10 | A wins the A/B (more, prouder nodules like ref 060's 8-9 vis | 0 | - | - | no_change | 0.0 |
| 13 | lead#11 | candidate A rebuilt with the centre lowered to 1.10 (bottom  | 13 | - | - | pass | 0.2 |
| 14 | lead#12 | wave 2: fuse nodules, recess main fissures in the valleys, f | 1 | objects +1, verts +145170, faces +145164 | - | pass | 82.8 |
| 15 | lead#13 | look-dev material on the high: basalt, fissure glow, hot rim | 0 | - | - | pass | 0.0 |
| 16 | lead#14 | wave 2 round 2: craggy sub-chunks, sparse branching secondar | 1 | - | - | pass | 82.6 |
| 17 | lead#15 | re-apply look material | 0 | - | - | pass | 0.0 |
| 18 | lead#16 | wave 2 round 3: thinner main fissures with molten pockets; s | 1 | - | - | pass | 83.5 |
| 19 | lead#17 | look material v3: shader crack web + bump | 0 | - | - | pass | 0.0 |
| 20 | lead#18 | wave 2 round 4: continuous main seam network (wider base), d | 1 | - | - | pass | 89.1 |
| 21 | lead#19 |  | 0 | - | - | pass | 0.0 |
| 22 | lead#20 |  | 0 | - | - | no_change | 0.0 |
| 23 | lead#21 | fused high must render | 0 | - | - | no_change | 0.0 |
| 24 | lead#22 | record the art style: realistic (dark-fantasy realism) | 0 | - | - | no_change | 0.0 |
| 25 | lead#23 |  | 0 | - | - | no_change | 0.0 |
| 26 | lead#24 | game-ready: decimated shell <=4k tris with UVs, inset Neon c | 2 | objects +2, verts +2287, faces +4550 | - | pass | 11.9 |
| 27 | lead#25 | bake color/normal/rough/emit/crack to the shell, 1024 | 0 | - | - | pass (not replayed) | 4.6 |
| 28 | lead#26 | UV round 2: fewer, larger islands | 0 | - | - | no_change | 6.9 |
| 29 | lead#27 | re-bake after UV round 2; colour without orange paint | 0 | - | - | no_change (not replayed) | 4.4 |
| 30 | lead#28 | retopo round 2: quadriflow shell, UVs | 1 | objects +1, verts +1732, faces +3460 | - | pass | 12.8 |
| 31 | lead#29 | bake onto the quadriflow shell | 0 | - | - | pass (not replayed) | 4.5 |
| 32 | lead#30 | wire baked maps on the shell for the final gate | 0 | - | - | pass | 0.0 |
| 33 | lead#31 |  | 0 | - | - | no_change | 0.0 |
| 34 | lead#32 |  | 0 | - | - | no_change | 0.0 |
| 35 | lead#33 |  | 0 | - | - | no_change | 0.0 |
| 36 | lead#34 |  | 0 | - | - | no_change | 0.0 |
| 37 | lead#35 | retopo round 3: wrap onto smoothed proxy, relax, consistent  | 2 | objects +1, verts +144971, faces +144774 | - | pass | 12.8 |
| 38 | lead#36 | bake round 3 onto relaxed shell | 0 | - | - | pass (not replayed) | 4.6 |
| 39 | lead#37 | rewire maps | 0 | - | - | pass | 0.0 |
| 40 | lead#38 |  | 0 | - | - | no_change | 0.0 |
| 41 | lead#39 |  | 0 | - | - | no_change | 0.0 |
| 42 | lead#40 | rewire maps (reload images from disk: stale cached textures) | 0 | - | - | no_change | 0.0 |
| 43 | lead#41 | wider alpha cut of the main fissures | 0 | - | - | no_change (not replayed) | 0.2 |
| 44 | lead#42 |  | 0 | - | - | no_change | 0.0 |
| 45 | lead#43 |  | 0 | - | - | no_change | 0.0 |
| 46 | lead#44 | export FBX for Roblox, save blend | 0 | - | - | no_change (not replayed) | 0.2 |
