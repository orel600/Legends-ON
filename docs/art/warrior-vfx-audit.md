# Warrior VFX/SFX audit (Phase 1)

ARI, 3.12.2026, on main @2e87385. This is Phase 1 only. **No effect code is written until Orel approves this file.**

This file covers:
- the tools available, with versions;
- every Warrior action in code, with its current VFX and SFX rated 1–5;
- the problems found;
- the proposed direction and concept frames.

Everything current is treated as **legacy**, per the brief. That includes my own guard bubble and lightning templates (`art/guard-hit-vfx`, wired on `feat/guard-hit-vfx`).

---

## 0. Tools on this PC (checked 3.12)

| Job | Tool asked for | Installed? | Version | What I'll use |
|---|---|---|---|---|
| Concept frames, texture bases | AI image generation | **Yes** (Creative Claw connector, Nano Banana 2) | Model `image/nano-banana-2`. 12 credits per 1K image; balance 2,883 after this audit | Used for the 6 concept frames below (72 credits). Texture bases in Phase 2 (est. 8–12 images, about 100–150 credits), only with MAX's OK |
| Motion references | AI video generation | **Yes** (same connector: `generate_video`) | Model per `get_model_params` at the time | Phase 2, reference only. Cost-checked first, only with MAX's OK |
| Slash meshes, rings, crescents, crack decals, flipbook renders | Blender | **Yes** | **5.3.0** (`C:\Program Files\Blender Foundation\Blender 5.3`), Blender MCP | All meshes (≤ 300 tris, FBX + .blend). Also renders the flipbooks, because After Effects is missing |
| Flipbook animation | After Effects | **No** (no Adobe install) | n/a | Fallback: Blender renders PNG sequences |
| Texture clean-up, alpha, recolour | Photopea | Web app, nothing to install | n/a (photopea.com, free) | Run in the built-in browser. I also script the same steps in Python, which is repeatable |
| Flipbook sheets, frame and alpha checks | Python (Pillow / numpy) | **Yes** | Python 3.12.10, Pillow 13.0.0, numpy 2.5.4. tools-lab venv: OpenCV 5.1.0, numpy 2.5.5 | 4×4 sheet assembly, size/order/alpha checks, batch export |
| Raw sound layers | AI sound generation | **Yes** (Creative Claw: `generate_sound_effect`) | Model per `get_model_params` | Phase 2: transient, whoosh, body, thump, ring, tail per action. Credits only with MAX's OK |
| Layering, alignment, variants | REAPER | **No** | n/a | Fallback is Audacity, which is also missing. See below |
| Trim, fades, EQ, OGG | Audacity | **No** | n/a | **Missing.** See the next row |
| Loudness, peaks, report | Python | Partly: numpy yes; `pyloudnorm` and `soundfile` no | n/a | Plan: `pip install pyloudnorm soundfile` (free, PyPI) in the tools-lab venv, plus a free ffmpeg build for OGG. Asking first, because both are installs |
| Integration, Playtest, harness | Roblox Studio + Studio MCP | **Yes** | Studio connected to Legends ON (place 108001518232213). Rojo 7.7.1, Selene 0.32.0, StyLua 2.6.0 | Phase 2 and 3 |

**Audio needs a decision before Phase 2.** Neither REAPER nor Audacity is installed.

**Option A (recommended): Python does the editing.** numpy plus the free libraries above handle layering, alignment, trims, fades, EQ, normalisation and peak checks. ffmpeg encodes OGG. This is scriptable and repeatable, and nothing is bought.

**Option B: install the free tools.**
- REAPER's evaluation is free for 60 days. Installing it is Orel's call.
- Audacity is free and open source.

Either way, nothing is bought.

---

## 1. Every Warrior action in code

**Where the actions come from:**
- The actions are built in `src/shared/Kits/Warrior.luau` from `src/shared/Config/WarriorKitConfig.luau`. The live picks are Combo **Three**, Charge **Spin**, Special **Lunge**, Guard **Partial**.
- The class skills are in `src/shared/Config/ClassSkillConfig.luau`.

**How they trigger:**
- Every action starts on the server (`AttackService`).
- The server fires `CombatEvent "AttackStarted"` to all clients.
- Each hit fires `CombatEvent "Hit"` from `src/server/init.server.luau`, with `{target, amount, health, attacker, actionId, lingering}`. **There is no hit position and no hit type.**
- Guard and parry results (`info.guardResult = "guard" | "parry"`) are never sent to clients on main.

**Animations:** the clips live in `art/char/warrior/anims/kfs/`. Their ids are in `AnimationConfig.AssetIds` (uploaded to LegendsOn 3.12). They are played by `src/client/CharacterAnimator.luau` as 3 phase clips (Windup / Strike / Recover), each fitted to the action's seconds.

**Markers:**
- The **phase clips the game plays have no KeyframeMarkers**.
- Only the unused `*_Full` clips have two: `StrikeStart` and `RecoverStart`.
- No code anywhere calls `GetMarkerReachedSignal`.

**Who does what on the client:**
- **`src/client/StormrendFX.luau`:** the sword's VFX.
- **`src/client/SlashArc.luau`:** the open-world crescent.
- **`src/client/CombatVFX.luau`:** `VFXImpact` on every hit.
- **`src/client/HitFeedback.luau`:** camera shake and hit-stop.
- **`src/client/ClassSkillFX.luau`:** the skill looks.
- **`src/client/SoundFX.luau` + `src/shared/Config/SoundConfig.luau`:** all sounds.

### Rating scale

- **1** = missing or wrong
- **2** = present but unreadable on a phone or off-palette
- **3** = readable but generic
- **4** = good
- **5** = ship it

| # | Action (id) | Code path | Animation (clip → id) | Trigger | Current VFX | VFX rating and why | Current SFX | SFX rating and why | Markers |
|---|---|---|---|---|---|---|---|---|---|
| 1 | **Blade Cut 1** (`WarriorCombo1`) | Kits/Warrior.luau, StormrendFX `StormSlash` | `Warrior_Combo3_Hit1_Windup/Strike/Recover` → 112912949324723 / 129488131279952 / 135769828631809 | Basic button; `AttackStarted`, then `task.delay(windup)` | Grip-weld swing; `SlashArc` crescent (open world) or `VFXSlash` sprite + `BladeTrail` (arena); `VFXSparks`/`VFXHaze` bursts; 4 always-on blade arcs + 3 PointLights on the sword | **2.** The crescent is one thin light-blue beam with no weight. The arena sprite was already flagged for hanging on the body. No impact layer of its own. The resting lights and arcs cost a phone budget on every Warrior all the time | `Swing`: 3 own whooshes (`lo_swing_1..3`, Nir's account) or library ids 137628815514180 / 125132253621935, pitch 0.94–1.08 | **2.** A whoosh only, no body. Takes vary 0.27–0.5 in volume. Owned by another account (permission risk) | None in the played clips. `Full` clip: `StrikeStart` 0.15 s, `RecoverStart` 0.25 s |
| 2 | **Blade Cut 2** (`WarriorCombo2`) | as 1 (`MirrorEveryOther`) | `Warrior_Combo3_Hit2_*` → 125606210819018 / 76787876245030 / 121128984148442 | Combo window 0.6 s | as 1, mirrored | **2.** Same reasons as 1 | `Swing` | **2** | as 1 |
| 3 | **Blade Cut 3, finisher "Skybreaker"** (`WarriorCombo3`) | as 1, flavour `Skybreaker` | `Warrior_Combo3_Hit3_*` → 88584570060285 / 75783255305595 / 103995008524591 (Lead 0.1) | Last combo step; staggers | `VFXBolt` at the tip; Hit camera shake; 0.05 s hit-stop; code sky bolts **off** (`CodeBursts = false`) | **2.** The finisher looks almost like hits 1–2: one bolt sprite. No shockwave, no ground read | `Thunder`: library 9120016241 / 9120018172, cut to 2.0 s, volume 0.8–1.0 | **2.** An 11.8 s ambient thunder clip trimmed by fade-out. The loudest Warrior sound, roll-off 140 studs. Not a hit sound | `Full`: `StrikeStart` 0.25 s, `RecoverStart` 0.35 s |
| 4 | **Whirlwind charge, hold** (`WarriorCharge`, state Charging) | StormrendFX `ChargeHold` | `Warrior_Whirlwind_ChargeStart` / `ChargeHold` → 73603262517426 / 124113847843927 | Hold Charge; replicated ActionState | Blade wound back, arcs surge (7), blade light ×2.5 | **2.** Only the sword's own arcs brighten. Nothing on the body or ground shows "charging" | None | **1.** Silent | None |
| 5 | **Whirlwind release, "Arc Cyclone"** (`WarriorCharge`) | StormrendFX `ArcCyclone` | `Warrior_Whirlwind_Release_*` → 119894979694376 / 125595146729462 / 96164153097861 | Release after 0.8 s | Flat blade spin on the grip; `VFXBolt`; Hit shake; code ring and bolts **off** | **1.** The 7-stud area has no ring and no ground read, so you can't see who it hits | `Zap`: library 97096310054904 (0.89 s) / 92090867642655 | **2.** A generic zap. No whoosh for the spin, no body | `Full`: `StrikeStart` 0.10 s, `RecoverStart` 0.20 s |
| 6 | **Piercing Lunge, "Thunder Lunge"** (`WarriorSpecial`) | StormrendFX `ThunderLunge` | `Warrior_Lunge_*` → 133003805156182 / 102781329563594 / 136079170579547 | Special button; server dash 14 studs / 0.25 s | `VFXBolt` at the tip; code ring **off** | **1.** A 14-stud dash with no trail or streak. The path doesn't read | `Zap` | **2.** Same zap as the spin. No dash whoosh | `Full`: `StrikeStart` 0.25 s, `RecoverStart` 0.35 s |
| 7 | **Guard** (Partial) | GuardService (server); visuals: none on main | `Warrior_Guard_Raise` / `Guard_Loop` → 137421455399042 / 109083595450893 | Hold Guard | **None on main.** Legacy on branches: W3 bubble (`feat/guard-hit-vfx`) | **1** (main); legacy branch **3** | None | **1** | None (0.15 s raise) |
| 8 | **Guard takes a hit** (blocked, 50 %) | GuardService `modifyDamage` → `guardResult "guard"` | n/a | Hit in the front arc while guarding | **None on main.** The hit plays the normal `VFXImpact` + `HitBlade` as if it landed | **1.** A blocked hit looks identical to a landed one | `HitBlade` (same as a landed hit) | **1.** No metal ring, no block sound | n/a |
| 9 | **Parry** (0.2 s window) | GuardService → `guardResult "parry"`, stun 1 s, knockback 4 studs | n/a | Guard raised just before a hit | **None.** Damage is 0, so no `Hit` is sent and nothing plays at all | **1.** The most skilful move in the kit is invisible | None | **1.** Brief: "Parry must be the most distinct sound" | n/a |
| 10 | **Hit-react on enemies** (any Warrior hit) | CombatVFX `VFXImpact`; HitFeedback (shake, finisher hit-stop); HitReactService (server knockback, wild creatures only); KillJuice on kills | n/a | `CombatEvent "Hit"` | `VFXImpact` sprite, one per hit, at the model's pivot (not at the contact point) | **2.** One generic sprite for every class. It sits at the pivot, not where the sword lands. No flash on the enemy, no sparks scaled by weight | `HitBlade`: 4 takes (`lo_hit_blade..._4`), volumes 0.15–0.5 | **3.** Real takes with pitch variation, but one layer only (no transient + thump). Take 3 is 10 dB hotter, so it needs ×0.3 | n/a |
| 11 | **Skill: Whirlwind** (`ClassWarriorWhirl`, L5) | ClassSkillFX `castHandlers.ClassWarriorWhirl` | none (no clip) | Skill slot | 12 neon block parts orbiting, colour (200, 235, 255) | **2.** Blocky "propeller" parts, almost white. No hit read, no heal read | `Swing` at strike | **2.** One whoosh for a 0.6 s, 3-pulse spin | None |
| 12 | **Skill: Battle Cry** (`ClassWarriorCry`, L15) | Generic cast + Fury aura (`ClassSkillFX` ~l.782): fire emitter 18/s + PointLight while the buff runs | none | Skill slot | Red fire aura + permanent light for 6–10 s | **2.** A fire texture on a storm warrior. One extra light on the hero for up to 10 s. No shout ring to show the 10-stud flinch | `Thunder` (the 11.8 s clip) | **1.** The same thunder as the finisher. Not a cry | None |
| 13 | **Skill: Skyfall Blade** (`ClassWarriorSkyfall`, L30) | ClassSkillFX `castHandlers.ClassWarriorSkyfall`: falling blade part + ForceField glow, cracks, burst, light | none | Skill slot, leap 22 studs | Colour **(255, 235, 150) = gold-yellow** | **2.** **Breaks the palette rule: gold in combat.** The blade is a plain block | `Thunder` | **1.** Same thunder again | None |
| 14 | **Stormrend at rest** (always) | StormrendBuilder (**server**) + StormrendFX arcs | n/a | Always on every Warrior | 3 PointLights, 4 rest emitters, a Trail and 4 code arcs per sword | **2.** Looks fine up close, but always-on lights and emitters on every Warrior blow the "120 particles for the whole kit" budget with a party of 4 | n/a | n/a | n/a |

---

## 2. Problems

**Missing effects:**
- Guard, blocked hit and parry have no VFX on main.
- The charge hold has no body or ground read.
- The Lunge has no path.
- The Whirlwind release has no area ring.

**Sound without effect, effect without sound:**
- Charge hold is silent; Guard raise is silent.
- A blocked hit sounds exactly like a landed one.
- A parry is silent and invisible.
- Battle Cry and Skyfall reuse the finisher's thunder.

**Timing:**
- Every strike effect fires on `task.delay(action.Windup)` plus small offsets (`StormrendFX` l.836–887; `ClassSkillFX` Skyfall `task.delay(fall)`; legacy `GuardHitFX` `task.delay(action.Windup)`).
- **No markers are used.** The played phase clips have none.
- The one per-clip correction is a hand-tuned `Lead = 0.1` on Hit 3.

**Effects created on the server:**
- `StormrendBuilder` (server) builds the sword's PointLights, ParticleEmitters and Trail. They replicate to every client and run at all times.
- Combat bursts themselves are client-side. Good.

**Missing hit data:**
- The `Hit` event has no contact position and no hit type (`normal` / `crit` / `blocked` / `parried`).
- So impacts sit at the target's pivot.
- Blocks and parries can't be told apart on the client.
- Phase 2 needs exactly the brief's compact event `{actionId, attacker, hitPos, hitType}`.

**Leaks and lifetimes:**
- Burst parts use `Debris:AddItem(life + 0.05)`. OK.
- `ClassWarriorWhirl`'s Heartbeat connection disconnects only on its own timer, and stops early if the root disappears. OK.
- Fury's emitter and light depend on the attribute turning off. If the model is destroyed mid-buff, they go with it. Acceptable.
- I found **no unbounded leaks**.
- But: nothing is pooled, and many effects use `Debris`, not the brief's "lifetime + 0.5 s, pooled".

**Loud or repetitive sounds:**
- `Thunder` is an 11.8 s ambient clip with a 140-stud roll-off, used three times in the kit.
- `HitBlade` take 3 is 10 dB hotter than the others.
- `Swing` take 2 is 0.53× as loud as take 1.
- One `Zap` is shared by Lunge and Whirlwind.
- No layering anywhere.
- Our own takes live on Nir's account (`RonRonNoa29`) and need a per-experience grant. That is the same class of problem as the 16 unauthorized texture packs.

**Palette:**
- Skyfall's gold-yellow (255, 235, 150) breaks the rule.
- Battle Cry's fire aura is off-theme.
- The current palette is a pale storm-blue (63, 196, 255) plus white, which is what Orel called "anaemic".

**Phone budget:**
- 3 lights + 4 emitters + 1 trail on every sword, always on.
- A 4-player party breaks the brief's "max 1 short-lived light per effect" and "120 particles for the whole kit" before anyone attacks.

---

## 3. Proposed Warrior direction

**Leading colours (v4 palette):**
- **cyan #4DE8FF** (the edge);
- **deep blue #1F4BFF** (the body and the trail);
- **purple #8A2BFF** (the energy accent).

White (#FFFFFF) only for the white-hot core and the impact flash. Black (#05050A) for contrast shards, smoke and the shape behind the flash. **Red (#FF1A2E) is reserved for the parry**, so it is the one moment that breaks the Warrior's cool colours. **No gold anywhere.**

**Feel:** fast and sharp on cuts 1–2, then heavy on the finisher, Whirlwind and Lunge. Small hit-stops scale with weight: 0 / 0.03 / 0.07 s.

**Layer recipe for one hit** (≤ 40 particles, 1 short light on quality ≥ 4):
1. **Swing:** a slash mesh (≤ 300 tris, a crescent with a cyan → blue gradient and a white core line), plus a 4×4 slash flipbook on a Beam for the smear. Plays on input for the local player.
2. **Impact (on server confirm, at `hitPos`):**
   - a white flash flipbook (star, 0.12 s);
   - a black star behind it (normal blend);
   - 12–16 cyan/blue sparks;
   - 3 black shards;
   - a purple shockwave ring mesh, 0.25 s;
   - a white flash on the enemy for 0.08 s.
3. **Heavy hits (finisher, Whirlwind, Lunge) add:**
   - a ground-crack decal mesh;
   - a second, bigger ring;
   - 4–6 black smoke puffs;
   - camera shake for your own hits.
4. **Blocked:** a guard-ripple ring on the blade side, blue sparks bouncing off, a metal ring sound, and the enemy staggering slightly.
5. **Parried:**
   - a red-and-white X-flash;
   - a red starburst ring;
   - the screen darkened for 0.1 s for the parrier only;
   - purple stun stars over the attacker;
   - the kit's most distinct sound.

**Sound recipe:** transient + body + low thump per hit (a metal ring on block or parry). At least 3 variants each, pitch ±6 %, peaks ≤ −1 dBFS, one loudness target across the kit.

### Concept frames (AI, Nano Banana 2, 3.12)

Picks are reference only, not final assets. Orel's comments decide what carries into Phase 2.

| Frame | What it shows |
|---|---|
| ![N1](warrior-vfx/concepts/N1_combo-slash.jpg) | **N1, combo slash:** a thick crescent, cyan edge → blue tail, white core, purple flecks, black shards |
| ![N2](warrior-vfx/concepts/N2_hit-impact.jpg) | **N2, hit impact:** a white star flash over a black star, cyan/blue spark spray, purple ring, short lightning forks, the enemy flashing white |
| ![N3](warrior-vfx/concepts/N3_whirlwind.jpg) | **N3, Whirlwind:** a 360° slash ring with lightning on the rim, a purple ground ring, a cracked ground decal, black debris |
| ![N4](warrior-vfx/concepts/N4_piercing-lunge.jpg) | **N4, Piercing Lunge:** a blue streak with a cyan core, purple afterimages, a white thrust flash, a red-white cut line, black speed lines |
| ![N5](warrior-vfx/concepts/N5_guard-block.jpg) | **N5, guard:** a bubble with a cyan rim and deep blue body. Hex cells light only at the hit, ripples spread, sparks and black shards bounce off |
| ![N6](warrior-vfx/concepts/N6_parry.jpg) | **N6, parry:** a white X-clash, a red-white starburst ring, the background darkened, purple stun stars |

N4 and N6 put red in the Warrior's set. Proposal: keep red **only** for the parry (N6), and use purple for the Lunge's cut line instead.

---

## 4. Scope for Playable (16.12) and what Phase 2 needs

**Proposed order** (each step is playable on its own):
1. The hit event with `hitPos` + `hitType`;
2. combo swing + impact;
3. block + parry;
4. Lunge + Whirlwind;
5. the three skills.

**Things Orel or the team must do:**
- **Add markers.** The played phase clips need `Swing` and `Hit` markers. Orel can add them, or I can add them in the `.rbxmx` files and re-upload. The `Full` clips already carry `StrikeStart` and `RecoverStart`.
  - **Option 1:** switch `AnimationConfig` to the `Full` clips (`FullClip` shape). Then `StrikeStart` becomes the "Hit" marker, with no hand-placed frames.
  - **Option 2:** add a `Hit` KeyframeMarker at frame 0 of each `*_Strike` clip.
- **Uploads.** These go through the PC operator thread with the group key, not by hand.

**Not tested in this audit:**
- the in-game look of any current effect beyond the guard/lightning Studio stills (3.12);
- audio loudness, which is not measured yet (Phase 2 measures every file);
- phone performance.

---

## 5. Money rules for Phase 2 (Orel, 3.12, binding)

**Free first:**
- Every sound and every effect is built with free tools and free assets first.
- **No AI textures, flipbooks, concept frames or video in Phase 2.**
- Nothing is bought. If a site needs an account, Orel logs in.

**Credits only for a signature sound.** These are the parry, the finisher, Whirlwind, Battle Cry and Skyfall. Credits are allowed only when all of these are true:
1. I built a free version first, from the libraries, layered and edited.
2. Orel heard it in the test harness and said it isn't good enough.
3. I generate only the missing layer, with at most 3 takes.
4. Orel saw the `estimate_generation` cost first and gave his OK.

**Before the first generation:** check that Creative Claw's terms allow commercial use of generated audio in a game, and quote them in `AUDIO_SOURCES.md`.

**Logging:** every credit spent is logged in `ASSET_PIPELINE.md` (file, model, credits).

**Credits spent so far:** 72, in Phase 1. These were the six concept frames N1–N6 (Nano Banana 2, 12 credits each), approved by MAX before these rules. They carry into `ASSET_PIPELINE.md` as the first entries.

This also changes the tools table in section 0:
- the AI texture bases and AI motion references are dropped;
- AI sound is only the last-resort step above.
