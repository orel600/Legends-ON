# INDEX_NOTES: vfx-designer capability index candidates (read 2026-12-13, original package, SHA-256 unchanged)

Root: `%USERPROFILE%\.claude\skills\vfx-designer` (below: paths relative to it). One line each: path | function/command | what it does | inputs.

## Commands (run from the skill folder; `STUDIO_NAME=<part of place name>` when several Studios are open)
- scripts/studio.mjs | `node scripts/studio.mjs studios / state / play / stop / luau FILE Edit|Client|Server` | talks to Studio's built-in MCP (mcp.bat): list, mode, playtest, run Luau | FILE, datamodel
- scripts/build.py | `python scripts/build.py --kit <crimson|blaze|frost|eclipse|lotus|ember|shard|haven|gale> [--film] [--no-lighting] [--no-arena] [--no-showcase] [--color R,G,B] [--print]` | bundles the kit modules + build.luau and builds into the open place (one undo step); --film: caster waits for cues; --no-lighting keeps the place's Lighting | kit name, flags
- scripts/luau/build.luau | (bundled by build.py) | makes ReplicatedStorage.CrimsonKit, CrimsonKitServer/Client, grid stage, CrimsonCaster + TrainingDummy, `look` lighting (dusk L294-335) and kit attribute ScreenFxNearby (L32) | OPTIONS table
- scripts/tools/window.py | `python scripts/tools/window.py state|show|hide|size W H|max` | Studio window without focus (minimized Studio draws nothing) | STUDIO_NAME
- scripts/tools/film.py | `python scripts/tools/film.py marker | camera <view> | off` | runs film.luau in the Client: magenta calibration marker or a fixed camera | view: side front wide low close mid ult eclipse far ultwide behind iceside iceclose pond pondclose fallen fallenclose ultshots
- scripts/tools/film.luau | camera table (eclipse L70: midpoint caster/dummy + 44 right, 9 up, FOV 52) | camera positions from caster c and dummy d | __MODE__, __VIEW__
- scripts/tools/rec.py | `python scripts/tools/rec.py calibrate` / `rec.py OUT.mp4 SECONDS` | 60 fps viewport capture (Windows Graphics Capture, h264_nvenc, RGB); calibration written to tools/viewport[_<STUDIO_NAME>].json | marker showing; STUDIO_NAME / STUDIO_PID
- scripts/tools/shoot.py | `python scripts/tools/shoot.py MOVE SECONDS OUT [--times a,b,..] [--pre 0.25]` | rec + cue (cast.luau sets CrimsonKit Cue "MOVE:clock") -> MOVE_raw/_full (1920 yuv420p)/trimmed MOVE.mp4 at first sustained motion - pre, contact sheet | move letter, length
- scripts/tools/cast.luau | (used by shoot.py) | sets kit Loop=false and Cue; Client.luau plays Moves[MOVE] on every CrimsonCaster (own=false) | __MOVE__
- scripts/tools/qa.py | `python scripts/tools/qa.py motion TAKE [--until LEN]` | FAIL on a still stretch > 0.25 s, warns on pops / repeated frames, writes _motion.png | take
- scripts/tools/qa.py | `python scripts/tools/qa.py picture TAKE [--at SEC] [--hue LO,HI] [--tone fire|frost|lotus|ember|shard|haven|gale] [--w 640]` | peak-coverage frame (or frame int(SEC*60)): near-black, white of effect, coverage at that frame; saturation averaged over all effect frames; white-out > 3 frames | take, limits from TONES
- scripts/tools/qa.py | `python scripts/tools/qa.py compare A B --times t1,t2,.. [--align start|peak] [--ref FRAME] [--out SHEET]` | A | (ref) | B sheet at the same beats; peak = each take's max coverage; negative times need `--times=-0.1,...` | two takes
- scripts/tools/beats.py | `beats.py find TAKE` / `sheet TAKE OUT --times .. [--crop]` / `versus TAKE OUT --shots .. --ref-times .. --cue T [--ours-cue T0]` | hit frames, dense sheets, reference pairing | take, times
- scripts/tools/assemble.py | `python scripts/tools/assemble.py OUT.mp4 CLIP:KEY:NAME ... [--color hex]` | joins move clips with small labels | clips
- scripts/tools/tone.js, crop.js, sheet.js | browser-pane helpers | measure a reference's tone, 1-frame crops, frame maps (videos in the built-in browser) | reference video
- scripts/sprites.py | `python scripts/sprites.py <element> OUT --library a,b | --library cat:<c> | --lib-dir DIR [--luau]` | library sprites -> SpriteDataLib<Element> (heat + alpha, base64, coloured by the element's ramp at load) | element, names
- scripts/blender/meshes.py | `blender -b --python scripts/blender/meshes.py -- scripts/luau/MeshData.luau PREVIEW.png` | solids (crescents, rocks, crowns) -> MeshData | headless Blender
- scripts/upload.py | (only with the user's yes) | uploads textures, writes assets/textures/ids.json | account

## Luau: Eclipse (scripts/luau/Eclipse.luau; `E = "ink"` element)
- Eclipse.luau:58 | `Eclipse.prepare()` | decodes every ink sprite present (Sprites.prepare) so no cast waits | -
- Eclipse.luau:68 | `Eclipse.emitter(parent, spec)` | ParticleEmitter wearing `ink_<sprite>`: Rate/Lifetime/Size/Transparency/Color/Speed/Spread/Rotation/RotSpeed/Drag/Accel, LightEmission=spec.emit (0), Brightness=spec.bright (1), LightInfluence 0, ZOffset, Orientation, Squash, Shape, LockedToPart | spec table
- Eclipse.luau:107 | `Eclipse.holder(cf, life, size?) -> part, attachment` | invisible anchored "Eclipse" part in CrimsonFx, destroyed after life | CFrame
- Eclipse.luau:118 | `Eclipse.puff(cf, n, spec, life?)` | one-shot burst of n | CFrame, count
- Eclipse.luau:127 | `Eclipse.snapSize(big, snap=0.15, from=0)` | size curve: 0 -> 0.85 big at `snap` -> big | numbers
- Eclipse.luau:135 | `Eclipse.light(pos, {rise,hold,fall,peak,range,color})` | warm PointLight pool with noise flicker | pos
- Eclipse.luau:154 | `Eclipse.gather(hand, dur)` | streaks/flicks/embers pulled into the hand | BasePart
- Eclipse.luau:182 | `Eclipse.crescent(centre, radius, o)` | camera-facing torn crescent + INK twin | pos, r
- Eclipse.luau:211 | `Eclipse.birth(pos, r)` | white star + violent fireball + speed lines + light | pos, r
- Eclipse.luau:227 | `Eclipse.sun(pos, r) -> h{part,radius,rate(k),stop(fade,clear)}` | rate-driven fire body | pos, r
- Eclipse.luau:288 / 305 / 338 | `Eclipse.sweep(c,r,dir)` / `Eclipse.moon(sun, slide)` / `Eclipse.corona(sun)` | the eclipse beats | sun handle
- Eclipse.luau:354 | `Eclipse.dim(inTime, life, outTime)` | client ColorCorrection "EclipseDim" (B -0.12, C +0.22, S -0.25, tint) | seconds
- Eclipse.luau:372 / 386 / 403 | `Eclipse.inhale(sun,dur)` / `Eclipse.trail(sun,dur)` / `Eclipse.drop(sun,a,b,dur)` | the hold and the fall | sun handle
- Eclipse.luau:419 | `Eclipse.impact(pos, r)` | contact (hitspark + stars B20), spray hot + INK, tower (7 flame_roar, TOWER), violent fireball, shockwave, shock rings, cracks, crater, sparks, embers, low smoke, light 6/30 | ground pos, radius (KitEclipse: 5.2)
- Eclipse.luau:469 | `Eclipse.aftershock(pos, r, "burst"|"pillar")` | burst: violent + shock rings + light; pillar: 10 fire_spike + 8 flame_sheet column + light | pos, r (5.2*0.8 / *0.7)
- Eclipse.luau:492 | `Eclipse.cool(pos, r, life)` | crater flames (k^2), wisps, black smoke column, embers, flickering glow | pos, r (5.2*0.8), life 3.4
- Eclipse.luau:524 | `Eclipse.inkFrames(frames)` | B/W impact frames: CC "EclipseInk" Sat -1 (minus other CCs), Contrast 0.9 for frames/60 s (task.delay: renders 3 or 4 frames at 60 fps, measured) | frames
- Eclipse.luau:547 | `Eclipse.sky(life)` | hides the Sky's sun/moon for life | seconds
- Eclipse.luau:26-39 | colour sequences BURN, LICK, BODY, SUNBODY, TOWER, WHITE, INK | born white, burn orange, die black | -

## Luau: KitEclipse (scripts/luau/KitEclipse.luau)
- KitEclipse.luau:24-26 | `T` beats {gather 0, birth 0.35, crescents, eclipse 1.45, hold 1.95, fall 2.05, hit 2.35, after {2.62, 2.92}}; SUN_UP 18, SUN_R 5.2 | move clock | -
- KitEclipse.luau:75 | `target(character, S, dist)` | nearest humanoid in front -> ground = S * (rel.X, 0, clamp(rel.Z, -30, -12)) | caster
- KitEclipse.luau:96 | `react(foe, frames, power)` | Highlight flash, Body.hitstop, Body.kick | foe model
- KitEclipse.luau:119 | `Kit.V(character, own)` | the whole ultimate on Body.play's clock; screen calls under Screen.on | character, own

## Luau: shared helpers
- Sprites.luau:78 | `Sprites.get(name, element="fire", ramp="ramp") -> content, grid` | decode base64 heat/alpha, colour through Elements LUT, EditableImage -> frozen content (cached); uploaded Tex_ attribute wins | sprite key
- Sprites.luau:115 / 120 / 127 / 134 | `Sprites.has(name)` / `Sprites.size(name)` / `Sprites.prepare(element, list)` / `Sprites.layout(grid)` | lookup, size, pre-decode, flipbook layout | -
- Elements.luau:134 | `Elements.ink = {ramp, smoke, char, light, pal}` | neutral grey heat ramp for colour-by-life | -
- Elements.luau:144 / 149 | `Elements.get(name)` / `Elements.lut(stops)` | element table, 256-entry LUT | -
- Fx.luau:24 | `Fx.folder()` | workspace.CrimsonFx | -
- Fx.luau:62 | `Fx.run(life, fn(age), onDone)` | per-RenderStepped closed-form runner (os.clock age) | seconds, fn
- Fx.luau:85 / 98 / 107 | `Fx.anchor(cf, name)` / `Fx.seq(points)` / `Fx.cseq(points)` | anchored invisible part, NumberSequence, ColorSequence | -
- Fx.luau:35-38 | `outExpo`, `outCubic`, `inCubic`, `smooth` | easing | x
- Screen.luau:16 | `Screen.on(character, own)` | screen layer gate: own, or kit ScreenFxNearby and camera within 140 studs | character
- Screen.luau:62 / 72 / 94 | `Screen.shake(amp)` / `Screen.fov(delta, in, out)` / `Screen.flash(color, peak, rise, hold, fall)` | trauma^2 shake, FOV punch, full-screen flash | numbers
- Screen.luau:111 / 137 / 189 / 198 / 206 | `Screen.speedlines` / `Screen.wipe` / `Screen.grade` / `Screen.ink` / `Screen.blur` | screen effects | -
- Body.luau:308 / 347 | driver on `RunService.PreSimulation`; `Body.play(character, keys, length, onTick, own)` | move clock (dt clamped 1/240..1/20), onTick(t) each step | keys
- Body.luau:322 / 333 | `Body.hitstop(character, frames, shake)` / `Body.kick(character, impulses)` | victim clock at 1 %, spring impulses | -
- Client.luau:120-128 | kit "Cue" attribute -> `Moves[move](caster, false)` on every CrimsonCaster | filming cue | -

## Assets (assets/library/library.json: 113 entries {name, file, category, layout, kind, size, tags, use, painter})
- hits/hitspark_sheet.png (4x4 flipbook, grey) | impact spark | Eclipse.impact contact
- hits/impact_stars.png (2x2 random, grey) | four uneven impact bursts | contact
- fire/fire_slashes.png (2x2 random) | heavy crescents | impact spray
- fire/flame_roar_sheet.png (4x4 flipbook) | wide roaring flame | tower
- fire/fireball_violent_sheet.png (4x4 flipbook) | torn explosion | violent core, aftershock burst
- explosions/shockwave_sheet.png (4x4 flipbook, grey) | ground shockwave | impact ground
- hits/shock_rings.png (2x2 random) | four thin broken rings | impact + burst
- earth/ground_cracks.png (2x2 random, soot) | crack decals | impact ground
- hits/crater.png (single, soot) | crater | impact ground
- particles/spark_streaks.png, particles/embers.png (4x4 random) | sparks, embers | impact, cool
- dark/dark_smoke_sheet.png (4x4 flipbook, smoke) | inky smoke | impact roll, cool column
- fire/fire_spike.png (single 67x256), fire/flame_sheet.png, fire/flame_wisp_sheet.png | spike, flame, wisp | pillar, cool
- previews: assets/library/previews/*.jpg | contact sheets of the library | browsing

## Gaps found while indexing
- No bundled reference frames or take sheets for Eclipse (also noted in the 12-13 baseline): the move sheet's beat table and §9 are the only references.
- `qa.py picture` saturation is a mean over every effect frame of the whole take, so `--at` changes only the per-frame numbers (near-black, white, coverage).
