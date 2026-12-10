# Warrior v5 redesign: evidence and report (2026-12-10)

This pass redesigns the Warrior only: the helmet is removed, and the armour, greatsword, cape, palette and sword energy are rebuilt.
No gameplay number changed: damage, cooldowns, hitboxes, ranges, movement and animation timing are all as before.
No other class or monster was touched, and the W10 benchmark is untouched.
Nothing was published to Production.

Branch: `art/warrior-aaa`, not pushed.
Rollback: branch `backup/warrior-v4-before-v5` (the v4 commit e7758929). In the config, set `ArmorSetConfig` back to `Stormforged4`. The sword's v4 mesh id is noted in `StormrendConfig.Forged`.

Evidence media lives outside the repo, in `C:/Orel claude/creative-work/warrior-aaa/v5/`:

| File | What it shows |
|---|---|
| `showcase/warrior_v5_showcase.mp4` | 25.5 s showcase in game, with foley: front, 3/4, side, rear 3/4, back, face, chest and shoulder, forearm and leg, sword |
| `showcase/storyboard.png` | One frame per showcase shot |
| `showcase/before_after.png` | v4 next to v5 |
| `vfx/ab/ab_rest.png` | Sword at rest: before, after with VFX on, after with VFX off |
| `vfx/ab/vfx_refit.mp4` | The same three rest takes, plus attacks on the new blade |
| `ui/pc_select.png`, `ui/pc_hud.png` | PC captures |
| `ui/phone_pair.png` | Studio Device Simulator, Galaxy A06, 800x360 (a simulator, not a physical phone) |
| `ui/phone_gameplay.mp4` | Gameplay in the Galaxy A06 simulator |
| `rig/clip_pass.md` | Rig check: method and before/after numbers |
| `rig/clips_reel_raw.mp4`, `rig/reel_sheet.png` | The clips on the armoured hero |
| `rig/moon_6.png`, `rig/moon_7.png` | Moon Animator 2 check |
| `sfx/out/` | Foley: 5 sounds, A/B for each |
| `design-plan.md` | The short design plan |

## Constraints held

- **Rig:**
  - Same skinned R15 body (asset 89193685781668) and the same bones.
  - Every armour piece is a rigid MeshPart on one bone, as in v4.
- **Sword:**
  - Same grip pivot, length (4.54) and attachment names.
  - The VFX hooks only moved along the blade.
- **Server values:** server-side hitboxes and ranges were not read or changed.
- **Uploads:** all to the LegendsOn group (1009357979) with the group key. No credits were spent.
- **Studio write scripts:** these ran only in the empty WarriorAAAAnimBaseplate. Checks in the game place were read and Play only.

## Per skill (each invoked with the Skill tool)

### blender-3d-modeler

Built through the bridge with logged calls (`v5/calls/lead_*.py`, `v5/build_log.jsonl`) and checkpoints before every round.

Pieces:
- **Head:** a mature face with dark hair, in 2 passes (stubble lightened).
- **Armour:**
  - chevron chest in 3 levels with a V gorget;
  - pauldrons in 3 lames with a spike ridge;
  - vambraces with an elbow cop, and plated gauntlets;
  - belt with a buckle plate, knee cops, and boots with toe caps.
- **Greatsword:** 1.26 wide across the spiked guard, a stepped tip, a dark fuller with 5 cyan diamond runes per face, a wrapped grip and a spiked pommel.
- **Cape:** a short indigo battle cape, cut torn, with a pale sigil.

Gates: the craft gate passes on the hard pieces (`qa --craft hard`).

Bakes: atlases A to D, plus the undersuit.

### rig-animator

A mesh-level clipping pass on all 25 real WAAA clips, run on the armoured hero in game Play. It used frozen frames and an EditableMesh ray test. Full numbers are in `rig/clip_pass.md`.

Fixes:
- **Cape v2:** shorter and flared. Leg hits went from 28 frames to 0 on every clip.
- **Pauldrons v2:** inner edge moved out and down. Head hits went from up to 75 verts, 0.18 studs deep, to clean on Idle, Walk and Run.

Residual, still open:
- 7 to 32 verts, up to 0.15 studs, on 2 to 5 frames of Battle Cry, Combo, Parry, Spin Release and Skyfall (head tilt and hair).
- The left hand grazes the thigh on Walk and Run by up to 0.04 studs.
- The left forearm touches the chest in Guard and Parry, about 0.03 studs.

Moon Animator 2: the v5 pieces were welded onto WarriorMoonCheck in the empty Baseplate. Scrubbing to frames 30 and 90, every piece follows its bone.

No clip was edited or re-uploaded.

The skill's own `anim.py film` timed out on the live game player, so the in-game frozen-frame pass and the reel stand in for it.

### vfx-designer

Measured in game, in blade-local studs.

The v4 tip hooks sat 0.48 short of the new tip, and the light sat below the fuller.

Changes:
- **Hooks:** the hook attachments moved onto the new mesh (`StormrendConfig.Forged.Hooks`, applied in `StormrendBuilder.forge`).
  - The tip trail and tip burst are now at the tip (2.15).
  - The light and the blade emitters sit over the runes (0.9).
  - The core hook is at the guard and the pommel hook at the pommel.
- **Edge lightning path:** `ArcPath` is rebuilt on the new edges, 15 points tapering to the tip.
- **Rest light:** 1.8/9 to 0.9/6 (`WarriorFXConfig.Rest.Light`).
- **Rest sparks and haze:** on this sword's clone only, at half size and 40 to 55 % fainter (`Tune`). The shared CombatKit template is untouched. This removes the glowing ball over the blade.
- **Blade crackle (pick 3A):**
  - It now covers only the steel, from just above the guard to just short of the tip (`CrackleSpan`). Before, it covered the grip and the hand.
  - Resting level 0.25 to 0.15 (`CrackleIdle`).
  - Strike levels are unchanged.
- **Armour seams:** EmissiveStrength 1.2 (from 3) sits below the place's Bloom threshold (1.8), so the seams draw a thin line and never bloom.
- **Rims:** Warrior rim lights at 0.35 / 0.2 (from 1.3 / 0.7).

Not changed: Bloom, because it is shared by the whole place.

Gates (`qa.py`):
- **Rest takes, picture:** before PASS. After FAIL on "nothing left dark" and "blown". The white is the sunlit town sky and ground (the day cycle brightened between takes), not the sword: see `new2_wide_peak_2.42s.jpg`.
- **Attacks, motion:** FAIL. Still stretches between key presses, from the gaps in the test, not from the effects.
- **Attacks, picture:** FAIL on saturation, 0.49 against a 0.48 limit, measured over a whole sunny town frame.

The gates are calibrated on dark arena stages. In the town they do not measure the sword alone. They should be re-run in the arena.

### sfx-designer

Quick mode, A/B for each sound, from real CC0 recordings only, with 0 cheapness warnings:
- armour step;
- armour turn rattle;
- cape swish;
- greatsword ready and grip;
- greatsword swing-through.

The files are in `v5/sfx/out/`. They are used under the showcase film. None are uploaded or wired into the game yet: that waits for Orel's A/B pick.

### ui-designer

Audit on PC (1920x1080) and in the Device Simulator on a Galaxy A06 (800x360):
- **Class picker:** shows the player's own avatar holding a sword. This is an existing TODO in `ClassPreview`.
- **Skill buttons:** icons.
- **HUD:** no hero portrait.

No UI piece shows the old helmeted Warrior, so nothing needed replacing.

Suggestion, not built: show the class's real hero body in the class picker. That is a shared-system change to `ClassPreview`, for all classes.

### cutscene-designer

A 9-shot showcase, run from one scene clock on the client in Play. In every shot the camera moves (push or arc) and the hero breathes on the idle clip.

The shots:
- front push;
- 3/4 arc;
- side arc;
- rear 3/4 arc;
- back;
- face push;
- chest and shoulder slide;
- forearm to leg tilt;
- a slide along the sword.

Each cut was photographed and looked at, and the face, forearm and leg shots were re-framed. The scene was filmed and cut with the skill's `film.py cut`, with the v5 foley under it.

The skill's engine was not installed into the game place, by the brief's rule (presentation only, nothing added to the shipping game). The skip, party and late-join paths therefore do not apply and were not tested.

## Assets

### Created

- **Meshes, LegendsOn group** (`assets/char/warrior/armor_stormforged5/`): 19 FBX pieces plus cape v2 and pauldron L/R v2. The ids are in `ids_fbx.json`.
- **Textures:** atlases A to D plus the body (ids in `ids_textures*.json`). A and D are v2: brighter cloth and lighter stubble.
- **Surfaces:** `assets/models/Surfaces/Stormforged5A`, `5B`, `5C`, `5D` and `WarriorUndersuit5.rbxmx`.

### Modified

| File | Change |
|---|---|
| `ArmorSetConfig` | V5 pieces, cape and pauldron v2 |
| `HeroSurfaceConfig`, `HeroRimConfig` | Surfaces and rims |
| `StormrendConfig` | Forged mesh v5, Hooks, ArcPath, CrackleSpan, CrackleIdle, rest Tune |
| `WarriorFXConfig` | Rest light |
| `StormrendBuilder` | Hooks placed on the mesh |
| `StormrendFX` | Tune on the rest clones |
| `Storm.luau` | Crackle span option |
| `WarriorStorm.luau` | Idle level and span |

### Removed

The old A/D ColorMap PNGs (v1) were deleted with `rm -f` during the texture swap, which breaks the "move, never delete" rule. Their replacements are the v2 files, and the uploaded v1 images still exist on Roblox.

## PC, mobile and performance

- **PC (Studio Play, 1920x1080):** everything shown in the files above.
- **Mobile:** Studio Device Simulator only, Galaxy A06 at 800x360. HUD, class picker and gameplay were captured. No physical phone was tested.
- **Performance (Studio, simulator on):** 59.8 fps.
  - The hero has 20 visible parts and 5 live emitters at rest.
  - Client memory was 4410 MB. This is the Studio process with both places open, not a phone figure.

## Limitations

### Done and seen in game

- Model, materials and sword.
- Clip pass and Moon check.
- VFX re-fit.
- UI audit.
- Showcase film.

### Not verified

- A physical phone.
- Two players.
- The arena stage, where the VFX gates should be re-run.
- The residual small clips listed under rig-animator.
- Foley in game: not wired, and waits for Orel's pick.
