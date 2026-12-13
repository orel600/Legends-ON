# SOURCE_DIFF: Eclipse V impact vs Dark Fire study, at code level

## Preflight (Native Skill Preflight, policy 05)
| item | detail | label |
|---|---|---|
| skill files consulted | `SKILL.md` (rules 1-8, §4-5); `references/modern-look.md` §9; `references/art-direction.md` §6-8; `references/reference-to-moveset.md` §1b + §5; `references/kits/eclipse-move-sheets.md`; `scripts/luau/{Eclipse,KitEclipse,Sprites,Fx,Screen,Elements,Body,Client,build}.luau`; `scripts/build.py`; `scripts/tools/{shoot.py,qa.py,film.py,film.luau,rec.py,cast.luau,window.py}`; `assets/library/library.json` (all under `%USERPROFILE%\.claude\skills\vfx-designer`) | Inspected |
| original package integrity | SHA-256 of all 332 files before and after: identical, and identical to the 12-13 baseline (`logs/original_skill_sha256_*.txt`) | Verified |
| working copy | fresh copy `scratch/eclipse-adapt-2026-12-13/vfx-designer`; no file of it edited (only rec.py's own viewport calibration JSONs appeared) | Verified |
| native workflow | SKILL.md §2 connect -> §4 `build.py --kit eclipse --film` -> §5 play, `window.py size`, `film.py marker`, `rec.py calibrate`, `film.py camera eclipse`, `shoot.py`, `qa.py motion/picture/compare`; §9 gate note: B/W frame measured with `picture --at` | Executed |
| functions used | `Eclipse.impact(pos, 5.2)`, `Eclipse.aftershock(.., 5.2*0.8, "burst")`, `Eclipse.aftershock(.., 5.2*0.7, "pillar")`, `Eclipse.cool(.., 5.2*0.8, 3.4)`, and for benchmark parity `Eclipse.sky(8)`, `Eclipse.dim(0.5,1.9,2.6)`, `Eclipse.inkFrames(3)`, `Screen.shake`, `Screen.fov`, `Screen.on` (all unmodified, called from our adapter) | Reused |
| assets used | the bundled ink library (SpriteDataLibInk: hitspark_sheet, impact_stars, fire_slashes, flame_roar_sheet, fireball_violent_sheet, shockwave_sheet, shock_rings, ground_cracks, crater, spark_streaks, embers, dark_smoke_sheet, fire_spike, flame_sheet, flame_wisp_sheet); no new textures | Reused |
| governing principles | rule 5 (tone, measured), rule 6 (measure, then look, then choose A/B), §9 (colour by life, black twins, contact clears the body, B/W frame gate note), art-direction §8 (pass before showing) | Inspected |
| validation | `qa.py motion`, `qa.py picture` (+ `--at` on the designed B/W frame and the first colour frame), `qa.py picture --hue 0,75` (daylight), `qa.py compare --align peak`; thresholds unmoved | Executed |
| deviation 1 | the adapter's clock: take 1 used `Fx.run` (RenderStepped); Body.play runs on PreSimulation. Reverted to Body.play's clock, bench re-filmed once | Executed |
| deviation 2 | daylight phase: kit attribute `ScreenFxNearby=false` (the kit's own switch) for A and B, so no world dim, no ink frames, no shake/FOV: the order says "no global dimming" | Executed |
| deviation 3 | sync helpers `align.py`, `inkframes.py`, `make_media.py` are ours (ffmpeg/numpy/PIL); the skill has no frame-exact cross-take sync | Executed |
| missing sources | none: every source the order names exists. No bundled Eclipse reference frames (known since the baseline) | N/A |

Sources (read in full): original skill `%USERPROFILE%\.claude\skills\vfx-designer` (SHA-256 identical to the 12-13 baseline, 332 files):
`SKILL.md` rules 1-8, `references/modern-look.md` §9, `references/art-direction.md` §6-8, `references/reference-to-moveset.md` §1b + §5,
`references/kits/eclipse-move-sheets.md`, `scripts/luau/Eclipse.luau` (E), `KitEclipse.luau` (KE), `Sprites.luau`, `Fx.luau`, `Screen.luau`,
`Elements.luau`, `build.luau` (dusk lighting). Dark Fire (rejected study, kept as evidence): `scratch/dark-fire-study-2026-12-13/vfx-designer/scripts/luau/DarkFire.luau` (D),
`KitDarkFire.luau` (KD), `work/game/install_game.py`. The study copy differs from the original only by D, KD and one `KITS["darkfire"]` entry in build.py (`diff -rq`).

r = the effect radius each impact is called with: E uses `SUN_R = 5.2` (KE:26); D uses `T.rockSize*0.5 = 4.2` (D:40, D:498). Absolute sizes in studs in brackets.

## Plumbing (identical, so NOT a cause)
| parameter | Eclipse | Dark Fire | effect |
|---|---|---|---|
| emitter factory | `emitter()` E:68-103 | calls `Eclipse.emitter` D:81-85 (+ a `DF_Sprite` attribute, stats only) | none |
| texture decode | `Sprites.get("ink_"..name,"ink",ramp)` E:55-57 -> base64 unpack, heat->LUT, EditableImage, frozen content (Sprites:78-113) | same path via `Eclipse.emitter` | none |
| heat ramp | `Elements.ink.ramp` grey 36 -> white (Elements:134-140), `smoke`, `char` | same | none |
| alpha | sprite alpha byte straight into RGBA (Sprites:96-104) | same | none |
| LightInfluence | 0 on every emitter (E:90) | same (E:90) | none |
| flipbook | Grid from sprite, Random for RANDOM set else OneShot (E:72-76) | same | none |
| snap growth | `snapSize(big,snap,from)` E:127-131 | `Eclipse.snapSize` D:28 | none |
| flat ground holder | `flat()` E:413-417: `CFrame.new(pos)` + VelocityPerpendicular (world-up plane) | `flat()` D:335-339 same | none |

## The impact (KE:177-187 -> E:419-466 vs D:533-536 -> D:362-429)
| parameter | Eclipse value (file:line) | Dark Fire value (file:line) | likely visual effect |
|---|---|---|---|
| effect radius r | 5.2 (KE:26) | 4.2 (D:40,498) | every r-scaled layer 19 % smaller before any other change |
| "up" contact point | pos + 2 (E:420) | pos + 1.5 (D:363) | flash sits lower, more hidden by the ground/tower |
| contact hitspark | 1, life 0.08, size r*5 [26.0], WHITE 255,250,240, LE 1, Bright 20, z 4 (E:422-423) | 1, life 0.05, r*3.4 [14.3], WHITE 255,248,236, LE 1, Bright 16, z 4 (D:366-367) | 5 -> 3 frames, 45 % smaller, 20 % dimmer: the contact barely registers |
| impact stars | 2, life 0.05-0.08, r*6 [31.2], Bright 20 (E:424-425) | 2, life 0.04-0.05, r*3.8 [16.0], Bright 16 (D:368-369) | 49 % smaller, ~2 frames: no designed star/cross |
| spray (hot) | 16 `fire_slashes`, speed 160-560, drag 22, spread 58, life 0.12-0.2, size r*0.8->1.3 [4.2->6.8], squash -0.6->-1.4, BURN, LE 0.6, Bright 6, z 1 (E:427-434) | 12, speed 140-480, spread 56, size r*0.7->1.2 [2.9->5.0], DBURN, LE 0.4, Bright 5, z 1 (D:374-381) | fewer, shorter, dimmer, redder crescents: spray reads as dull red specks |
| spray (ink twin) | 14, INK, z 0.5, transp 0/.1/1 (E:430-435) | 12, INK, z 0.5 (D:377-382) | thinner ink edge |
| extra spray tongues | none | 8 `flames_variety` DLICK speed 50-100, Bright 3 (D:383-385) | adds red mass low at contact |
| tower | 7 `flame_roar_sheet`, box r*2, speed 55-110, accel +30, life 0.45-0.7, size r*0.9->1.5->1.6 [4.7->7.8->8.3], TOWER, Bright 3.2, FacingCameraWorldUp, no squash (E:437-440) | 4 hot: size r*0.55->1.0->1.1 [2.3->4.2->4.6], squash 0.5, DTOWER, Bright 3 + 4 INK twins r*0.65->1.25, z -0.5 (D:388-396) | tower about half as wide and squashed thin; the ink twin darkens it; no roaring column |
| violent fireball | 2 at pos+r*0.4, life 0.22-0.3, snapSize(r*3) [15.6], BURN, Bright 4, z 2 (E:441-442) | 2 at pos+r*0.4, snapSize(r*1.7) [7.1], DBURN, Bright 3.6 (D:370-371) | burst core 54 % smaller and redder: no "erupt" beat |
| shockwave | `shockwave_sheet` life 0.5, r*1.5->9 [7.8->46.8], BURN, LE 0.2, Bright 2, transp 0.1/0.3/1 (E:444-446) | life 0.45, r*1.4->8 [5.9->33.6], DUST (brown), LE 0, Bright 1.2, transp 0.15/0.35/1 (D:419-420) | ground wave 28 % smaller, brown and dim: reads as dust, not heat |
| shock rings | `shock_rings` life 0.35, r->7r [5.2->36.4], BURN, LE 0.6, Bright 5 (E:447-448) | ABSENT | the bright ring beat is missing |
| ground cracks | r*5 [26], 255,150,60 -> 140,40,12 @0.1 -> 20,10,8 @0.4, Bright 2, life 5 (E:449-451) | r*5 [21], CRACKS 255,150,60 -> 214,60,18 @0.08 -> 110,22,10 @0.22 -> 28,10,8 @0.36, Bright 2.6 (D:421-422) | smaller, cools faster through crimson |
| crater | 1 `crater` r*3.4 [17.7], INK (E:452-453) | 2: r*3.2 [13.4] INK + r*5.4 [22.7] INK at 0.55 transp (D:423-426) | a wider dark stain under everything |
| sparks | 40 `spark_streaks` speed 40-110, size 1.6->0.4, LICK, LE 1, Bright 5 (E:455-457) | 30, speed 40-100, size 1.4->0.4, DLICK (D:404-406) | fewer, redder sparks |
| embers | 30 `embers` life 1-2, LICK, LE 1, Bright 5 (E:458-459) | ABSENT at impact | no lingering bright points |
| rubble / chunks | none (sprite listed E:50, unused) | 22 char rubble + 10 hot rubble + 4 cloned V4 rock models on arcs (D:399-407, D:342-360) | grey/brown solids over the fire; muddier read |
| low smoke roll | 8 `dark_smoke_sheet` speed 20-36, spread 84, r*1->2.2 [5.2->11.4], 140,50,16 -> 40,16,10 -> 14,11,11 (E:460-464) | 8, speed 18-32, r*0.9->2 [3.8->8.4], SOOT (ends grey-brown 52,46,43) z -1.2 + 4 CAP puffs rising r*1.1->2.6 (D:411-416) | smoke ends grey, not black: lifts the frame, weaker ink |
| impact light | PointLight at up, peak 6, range 30, hold 0.08, fall 0.8, 255,178,122 (E:465) | peak 5, range 28, hold 0.06, fall 0.8, 255,150,90 (D:428), layer-gated | dimmer, redder pool |

## After the impact
| parameter | Eclipse | Dark Fire | likely visual effect |
|---|---|---|---|
| scheduling clock | beat list in `Body.play` tick, checked every frame from the key press: 2.62, 2.92 (KE:24, KE:188-196) | `task.delay(0.28)`, `task.delay(0.55)` after the descent loop ends (D:537-542) | similar times; D drifts with the descent's last frame |
| aftershock 1 ("burst") | at ground +-2 jitter, r*0.8: violent sheet snapSize(r*1.7) TOWER Bright 3.5 + `shock_rings` r*6 BURN Bright 4 + light 2.5/18 (E:470-475) | DTOWER violent Bright 3.2 + an INK twin; no ring, no light (D:433-437) | second beat loses its ring and its light |
| aftershock 2 ("pillar") | 10 `fire_spike` r*2.4->2.8, BURN, LE 0.3, Bright 4.5 + 8 `flame_sheet` column speed 50-90, r*1.2->2.2 + light 3/20 (E:477-485), r = 5.2*0.7 | 9 `fire_spike` r*2.2->2.6, DBURN, LE 0.2, Bright 4, no column, no light (D:439-442), r = 4.2*0.7 | no thin pillar of flame: the move has no vertical finish |
| cooling | `cool(ground, 5.2*0.8, 3.4)`: flames 50 k^2 LICK Bright 4, wisps 20 k Bright 3.5, smoke 2+9k, embers 26 k Bright 6, glow 1.6 range r*2.6 (E:492-521, KE:194) | `cool(pos, 4.2*0.8, 3.4)`: flames 44 k^2 DLICK Bright 3.2, wisps 18 Bright 2.8, embers 24, smoke 2+9k SOOT, glow 1.4 range r*2.4 (D:447-483) | smaller, dimmer, redder; smoke greyer |

## Flight and cleanup before contact
| parameter | Eclipse | Dark Fire | likely visual effect |
|---|---|---|---|
| falling body | the sun: 2 fireball layers SUNBODY Bright 1.7-2, heart, licks, soot, embers, rate-driven, PointLight 1.2 (E:227-284) | head core CORE Bright 2 + DLICK tongues 90/s + DBURN fireball 22/s + speed lines + INK twins 60/26/s + SOOT 44/s + embers + rubble + V4 rock model + PointLight 2.4/22 (D:261-313) | D's body is mostly ink + soot around a solid rock |
| fall | 0.30 s, 18 studs above caster -> ground+1.5, k = x^2(0.4+0.6x) (E:403-409, KE:172-176) | 1.10 s from offset (-16,44,12) to target, x^1.6 (D:31-41, D:318-325) | D's descent is long and slow |
| fall trail | `trail()`: fireball 200/s LICK, dark smoke 70/s, streaks 30/s, all on the sun part (E:386-400) | tongues/twins/soot on the host (above) | |
| clear at contact | `sun:stop(0.05, true)`: Rate 0 + `Clear()` on EVERY emitter under the sun part, incl. the trail; glow fades 0.05 s; `moon:destroy()` (E:271-282, KE:178-179) | Rate 0 + `Clear()` on its own list, rock destroyed, glow destroyed (D:327-330); the launch host's soot thread is not cleared (D:220-223) | both clear the body the frame it lands |

## Screen, camera, lighting
| parameter | Eclipse | Dark Fire | likely visual effect |
|---|---|---|---|
| world dim | `Eclipse.dim(0.5, 1.9, 2.6)` from 1.45: CC Brightness -0.12, Contrast +0.22, Saturation -0.25, tint 255,214,190; full at the impact (2.35), eased out 3.35-5.95 (E:354-369, KE:158) | none (by design) | E's impact is read on a darkened, drained frame |
| ink frames | `inkFrames(3)` at hit: CC Saturation -1 (minus the others), Contrast 0.9, Brightness 0.06 for 3 frames (E:524-543, KE:183) | none | E has a designed B/W contact; D has none |
| sky | `Eclipse.sky(8)` hides the sky's sun/moon from 0 (E:547-557, KE:141) | none: the sky sun stays visible (dark-fire GATES §3) | a second bright disc in D's frame |
| shake | 1.2 at hit, 0.45, 0.35 (KE:184,190,195), trauma^2 (Screen:42-66) | 1.1, 0.4, 0.3 (D:536-541) | about the same |
| FOV punch | `Screen.fov(8, 0.03, 0.6)` at hit (KE:185) | none | E's contact punches in |
| screen gate | all of the above only when `Screen.on(character, own)` (kit attribute `ScreenFxNearby`, build.luau:32) | shake only, same gate | |
| victim | `react(foe,5,1.6)` in the hit beat (KE:96-112,181) | `react(foe,5,1.5)` by `task.delay(HIT)` from cast start (KD:134), not tied to the landing frame | |
| benchmark lighting | `look = "dusk"` (build.luau:294-335): ClockTime 16.6, Brightness 0.9, Atmosphere haze 2.4, Bloom 0.45/22/0.95, CC `CrimsonBase` Sat -0.33 Contrast 0.12 tint 255,238,200 | same stage for the bench takes; game takes in Stage1Arena, ClockTime 14, Brightness 2.8 | |
| camera | `film.py camera eclipse` (film.luau:70) | bench: same; game: QACam views | |

## Reading
The plumbing (decode, ramp, alpha, emitter factory, growth curves, flat orientation) is the same code, so the difference is in the numbers
and in what was left out: a 19 % smaller radius times smaller multipliers (contact -45 %, violent core -54 %, tower ~half width and squashed),
Brightness 16-20 -> 16 and shorter contact lifetimes, BURN/TOWER/LICK replaced by redder, earlier-crimson ramps, the shock ring, the impact
embers, the pillar column and both aftershock lights removed, grey-ending smoke and brown dust added, and none of Eclipse's screen layer
(dim, B/W frames, FOV, hidden sky sun). The adapter in this order therefore calls Eclipse's own `impact` / `aftershock` / `cool` unchanged.
