# Warrior correction pass: evidence (2026-12-10)

Branch `art/warrior-aaa`. Warrior only. Nothing merged into main, nothing published.
No change to damage, range, hitboxes, cooldowns or timing. Other classes and the W10 brute untouched.

## 1. Skill invocation evidence

A label in a video is not evidence, so this is the record of the real `Skill` tool calls, read from the session
transcripts on Orel's PC (`C:\Users\orel6\.claude\projects\C--Orel-claude\<session>.jsonl`, line numbers are the
JSONL lines that hold the `"name":"Skill"` tool call and its `"skill"` input).

| Skill | Session 425bf7c8 (line, UTC time) | Earlier session dcee68b3 |
|---|---|---|
| blender-3d-modeler | 406 (2026-12-09 22:12), 5610 (12-10 01:04), 10966 (12-10 08:24, this correction pass) | |
| rig-animator | 2979 (12-09 23:36) | 2229 |
| vfx-designer | 4726 (12-10 00:31), 5402/5419 (01:00); correction-pass VFX worker: `subagents/agent-a103d1c7ebd4a2070.jsonl` lines 16/21 (12-10 08:45) | 279 |
| sfx-designer | 6808 (12-10 01:53) | 1231 |
| ui-designer | 7241 (12-10 02:25) | |
| cutscene-designer | 7373 (12-10 02:28) | |

To check: `grep -n '"name":"Skill"' <session>.jsonl` and read the `"skill"` field on each hit.

### Per skill: produced, integrated, incomplete

**blender-3d-modeler (this pass)**
- Produced: Stormforged4, the 14 armour pieces rebuilt game-ready (bevels kept, weighted custom normals,
  new bakes with worn steel edges, 39,112 tris), a closed great-helm (3,454 tris), two plated gauntlets
  (1,692 tris each), the dark quilted undersuit texture for the body, and the greatsword v4 (pick C's stepped
  outline kept 1:1, 0.14 diamond section, two bold cyan strips per flat, spine line, 3,911 tris). Build calls:
  `creative-work/warrior-aaa/3d-v4/calls/lead4_*.py`, `helm_*.py`, `blade_*.py`; craft gate PASS on helm and blade.
- Integrated: FBX + 4 PBR maps per atlas uploaded to LegendsOn; `ArmorSetConfig.Sets.Stormforged4`,
  `Surfaces/Stormforged4{A,B,C,D}.rbxmx`, `StormrendConfig.Forged`, `HeroSurfaceConfig` (WarriorUndersuit).
  Sources: `assets/char/warrior/armor_stormforged4/`.
- Incomplete: see section 2.

**vfx-designer (this pass, worker a103d1c7)**
- Produced: move sheets with a build record (`creative-work/warrior-aaa/vfx2/move_sheets.md`); one recipe file for
  the 7 moves, each with its own identity and no shared rune circle (Z thin crescents at three rolls + crack/shard
  finisher; X spear line + cone + speed lines; C helix arcs while held, one flat cut ring on release; V orbiting
  crescent blades and spirals in two waves; B rising streaks and pressure shells; G sky pillar, falling sword,
  one smaller sigil with cracks and spikes; F clash star with a flat spark fan). Takes filmed with the skill's
  `film.py` / `shoot.py`, gated with `qa.py motion` and `qa.py picture --tone frost --hue 180,215`, compared
  with `qa.py compare` against the old kept takes (B chosen on all 7). Layer grids: ground, body, blade, air, light.
- Integrated: commit `ee599535` (`src/client/VFX/Storm/StormMoves.luau` new, `Storm.luau`, `WarriorStorm.luau`).
  Built only from sprites already uploaded to LegendsOn: no new uploads, no credits.
- Incomplete: the picture gate passes on all 7, the motion gate fails on 6 (the frame holds still for more than
  0.25 s after short effects; the old takes fail the same way). Z cooling sparks clump at the feet, the C ring sits
  at knee/hip height, the V second wave is not clearly bigger than the first, F's idle crackle competes with the
  clash star, G's radial cracks are faint under the sigil.

**rig-animator (earlier phase 2, session 425bf7c8 line 2979; dcee68b3 line 2229)**
- Produced: the WAAA clip set (locomotion, defence, reactions, combo, finisher, lunge, whirlwind, battle cry,
  skyfall) with Hit/Windup/Swing/Pulse markers, polished in Moon Animator 2.
- Integrated: AnimationConfig AssetIds (group-owned); every in-game move in the footage plays these clips and
  fires its markers (console log, section 3).
- Incomplete: WAAA_Sprint, WAAA_Dodge and WAAA_Turn_L/R exist but the Warrior has no sprint or dodge mechanic in
  the game, so nothing triggers them in play. Turning in play is the default root turn. Not re-animated in this
  pass (this pass changed armour and effects only).

**sfx-designer (session 425bf7c8 line 6808; dcee68b3 line 1231)**
- Produced: 48 sound takes from real CC0 recordings, one per layer and beat of the 7 moves, guard and block.
- Integrated: `warrior-*` sounds on the clip markers; all 74 sprites + sounds preload (phase 8 test PASS). The
  footage carries the in-game sound.
- Incomplete: not redone in this pass; the new effect layers (crescent, spear line, helix, shells) reuse the
  existing per-move sounds, so a few new beats share one sound.

**ui-designer (session 425bf7c8 line 7241)**
- Produced: Warrior hit text / combo counter (pick 10C). Its `sweep.py` device list was used for the phone check.
- Integrated: as before (the "N HITS" counter is visible in the phone footage).
- Incomplete: not changed in this pass.

**cutscene-designer (session 425bf7c8 line 7373)**
- Produced: directional camera kicks, hit-stop on finisher and abilities, the Skyfall cut-in beat (pick 9A).
- Integrated: as before (Skyfall's dark beat and kick are in the skills footage).
- Incomplete: not changed in this pass.

## 2. Character (blender-3d-modeler, this pass)

What made it look cheap (before shots `creative-work/warrior-aaa/fix1/before/`): flat-shaded faceted plates,
stale white texture fetches, the body under the armour showing as floating shards, an exposed face, bare hands
and a thin pole-like sword. Fixed: smooth armour v4 with worn steel edges and cyan seams, full skinned body under
a dark quilted undersuit, closed great-helm, plated gauntlets, heavier greatsword v4. Two bugs found and fixed:
the place's stale body copy was unskinned (the body never animated; ModelSwap now loads the skinned asset when
the copy has no skinned mesh) and the hand armour drifted off the hands (`BindRelative` mounts).

Still weak: the helm's visor glow is faint at gameplay distance; the cape is the old blue strip; the full-body
red flash when hit (shared hit feedback) covers the new materials for a few frames.

## 3. Footage (all in `creative-work/warrior-aaa/fix1/footage/`, real Studio Play of the game place)

| File | What |
|---|---|
| `loco_pc.mp4` (22.5 s) | idle and breathing, walk, run, stop, turn back, jumps, a 16-stud fall and landing |
| `combat_pc.mp4` (30 s) | combo 1-3 + finisher, Piercing Lunge, Charge Spin hold/release on the training dummy |
| `skills_pc.mp4` (12 s) | Whirlwind, Battle Cry, Skyfall Blade |
| `defence_pc.mp4` (14.5 s) | guard held and a blocked hit (damage 10 -> 5), a parry (attacker stunned), an unguarded hit and a charged hit (reaction + recovery) |
| `phone_iphone16.mp4` (15.7 s) | iPhone 16 in the Device Simulator with the real touch HUD: run in, combo, Whirlwind, Battle Cry, Charge Spin |
| `../film/warrior_correction_pass.mp4` (70 s) | locomotion, then each move: left in game with sound, right the vfx-designer layer grid; then defence and phone |
| `../before_after.jpg` | before and after, close and full |
| `vfx2/takes/a7/cmp_*.jpg` | per-move VFX old vs new |

Console during the takes: every move logs its phase and its markers (`[Storm] marker Hit at ...`), damage lines
unchanged (combo 10/10/16, lunge 20, charge 30, whirlwind 7, skyfall 32 -> classSkills modifier as before).

## 4. Validation

- Performance (PC, Studio Play, open world): `[PerfProbe]` 60 fps, 5% low 54.5-55.1, 0 hitches during the combat
  takes; a separate 8 s sample: 60.0 fps, worst frame 19 ms. Hero: 141 parts, 35 MeshParts, 5 enabled emitters,
  4 lights. Tris: armour 39,112 + helm 3,454 + gauntlets 2 x 1,692 + sword 3,911 = 49,861.
- Phone: footage recorded at iPhone 16 size (the capture is 608x272); no frame-rate number from the simulator, it
  runs on the PC GPU. A real-phone check is still needed.
- Regression: `git diff 90997938~1 HEAD --stat -- src` touches only Warrior files (Storm VFX, Warrior armour set,
  Stormrend sword, Warrior rim, WarriorUndersuit surface, the Warrior benchmark rig) plus two shared mount paths
  with Warrior-only effect: `ArmorMount` BindRelative runs only for builds that set it (Stormforged4 only), and the
  ModelSwap guard only replaces a template copy that has no skinned mesh. No change to CombatConfig, ActionConfig,
  ClassSkillConfig numbers, hitboxes, cooldowns or timings. W10 brute and other classes not touched.
- Not verified: two players, a real phone, Xbox/gamepad.

