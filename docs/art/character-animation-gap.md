# Character animation and gear gap (ARI, 2.12.2026)

What this is:
- Base: `integrate/unify-1202` @4ce0ff2.
- Read only: no Studio, no uploads, no credits spent.
- Sources read:
  - `AnimationConfig`, `CharacterAnimator`, `R15PoseConfig` and `ModelSwapConfig`
  - the 5 kit modules (`src/shared/Kits`) and their `*KitConfig`, plus `ClassSkillConfig`
  - `GearConfig` and `ArmorSetConfig`
  - `art/char/*`
  - Meshy delivery `C:\Orel claude\meshy-delivery\warrior-24-11` (listed only)

## How characters animate today

- All 5 classes are **rigged visuals**: `ModelSwapConfig.RiggedVisuals` is on for each, with `TankRig`, `SwordFighterRig`, `ArcherRig`, `MageRig` and `AssassinRig` in `Orel_Characters.rbxm`. Their bones have R15 names.
- **Movement is Roblox default for everyone.** The hidden R15 avatar runs the stock `Animate` script: idle, walk, run, jump, fall, climb, and the `/e` emotes (wave, point, dance, cheer, laugh). `CharacterAnimator` mirrors each of those tracks onto the visual's bones.
  - It costs nothing and needs no upload.
  - It is the same generic motion for all 5 classes.
- **Attacks and states use custom clips (`AnimationConfig.Kits`), and only the Warrior has any.**
  - Each attack is 3 phase clips (Windup / Strike / Recover), each stretched to fit the action's timing.
  - The Warrior's 24 KeyframeSequences are in `art/char/warrior/anims/kfs`.
  - They play **in Studio only**: they are registered locally, and `AssetIds` is empty because nothing is uploaded.
  - **In the live game, no class has any attack animation.** A clip with no id is skipped and the fallback runs: the Stormrend grip-weld swing for the Warrior, a static pose for everyone else.
  - `R15PoseConfig` (shoulder tweens) is used only without a rigged visual, so it does not apply to the heroes.
- **Hit, stun, knockdown, downed and death:** no clip anywhere, and nothing references one. `HitFeedback` and `CombatFeedback` only flash or tint and shake. On `InterruptStates` an attack clip just stops.

## 1. Per kit: what exists, what is referenced but missing, what is needed but unreferenced

The action names below are the `DisplayName`s in `src/shared/Kits/<Kit>.luau`; the current picks come from each `*KitConfig.Choices`. Class skills come from `ClassSkillConfig`, 3 per class.

| Kit | Exists | Referenced in code, missing | Gameplay needs, nobody references |
|---|---|---|---|
| **Warrior** (Sword Fighter) | Default movement. **Custom, Studio-only:** Combo 3 hits (Blade Cut 1-3), Piercing Lunge, Whirlwind charge start/hold/release, Guard raise/loop (24 clips, 8 of them "Full" spares) | **All of it live**: no uploaded ids. Picks with no entry: Combo "Four", Charge "Overhead" (Overhead Break), Rising Cut | Class skills Whirl, Cry, Skyfall; hit react, stun, knockdown + get-up, downed loop, revive, death, victory |
| **Tank** | Default movement only. A parked jump trial exists (`art/tank-anim-trial`) | Nothing: `AnimationConfig` has no Tank entry | Rod Strike 1-3, Earth Breaker, Chain Hook, Throw, Guard (X); skills Quake, Bulwark, Titan; the shared set below |
| **Archer** | Default movement only | Nothing | Quick Shot 1-3, Piercing Arrow, Arrow Rain, Net Shot, Backflip; draw/aim hold; skills Fan, Mark, Storm; shared set |
| **Mage** | Default movement only | Nothing | Staff Shock combo, Staff Wall, Cold Burst, Collapse (charge), Blink; skills Missiles, Well, Meteor; shared set |
| **Assassin** | Default movement only | Nothing | Stab 1-4, Backstab, Smoke, Latch Dash; skills Step, Venom, Reaper; shared set |
| **Shared** (all 5) | Stock emotes via `/e` | — | Hit react, stunned / frozen loop, knockdown + get-up, downed loop, revive (giver + taker), death, stage-clear victory |

Totals:
- **Distinct actions:** about 34 class actions, about 15 class skills, and 7 shared states.
- **Clip count:**
  - About 150 clips in today's 3-phase format.
  - **About 55 if each attack is one clip.** That needs BOB to support one "Full" clip per attack, with keyframe markers for the strike frame. The Warrior's `_Full` clips already exist for that.
- **Uploads:** every clip is an upload (Orel's call), so the one-clip format cuts uploads by about two thirds.

## 2. Gear and worn sets per character

| Class | Weapons (look) | Armour set (`ArmorSetConfig.Worn`) | Legend worn sets (helmet, chest, cape) |
|---|---|---|---|
| Tank | Storm Maces (built at server start) | **Claude**, 18 pieces | shared, see below |
| Warrior | Stormrend (built at start); Nir's 9 swords (`Gear.rbxm`) | **none** | shared |
| Archer | Bow, Quiver, Arrow (`Orel_Weapons` / `Orel_Projectiles`) | **none** | shared |
| Mage | Staff (`Orel_Weapons`) | **none** | shared |
| Assassin | BladeL / BladeR (`Orel_Weapons`) | **none** | shared |

- **Armour sets:** only the Tank has one. Warrior, Archer, Mage and Assassin have none in config or in files.
- **Legend worn sets** (GearConfig: Gnarlhorn, Cindermaw, Rimeclaw, Warden; 12 pieces, one model each):
  - **None of them are in `models/`.**
  - `WornLooks` names `CindermawHelm/Plate/Cape`. The fit notes say they were measured "with the Cindermaw models", so those 3 probably exist only in Nir's place. The other 9 have no model anywhere I can see.
  - The game falls back to plain parts.
  - `Fits` for Archer, Assassin and Mage are marked "still guesses until the Studio check".
- **Armor items Leafguard, Hornplate and WardenPlate:** plain parts only, and no model is planned in config.

## 3. Plan per gap, cheapest first

Every clip and every mesh below is an **upload: Orel's call, per asset or per batch.** Nothing is spent without his yes.

| # | Route | Covers | Cost | Notes |
|---|---|---|---|---|
| A | **Roblox default, already working** | Movement and emotes, all 5 | 0 | Done. Optional per-class flavour: point a class's `Animate` at a **Roblox-owned** animation pack (Knight, Ninja, Levitation, …). Roblox-owned ids play in any experience with **no upload**; verify in Studio with the lock. This is a BOB config line plus ARI picking the packs |
| B | **Upload what exists** | Warrior's 16 phase clips, or 5 Full clips | 0 credits; 16 or 5 uploads | The Warrior goes live at once. Fill `AnimationConfig.AssetIds` |
| C | **ARI keyframes in Blender on our R15 rigs** (the toolchain: headless batch export of KeyframeSequences; the Warrior pipeline `warrior_clips.py` / `export_kfs.py` already exists) | All attacks and skills for Tank, Archer, Mage and Assassin, plus the Warrior's missing picks and skills | 0 credits; ARI time ≈ 1 class per 1-2 days; about 12 uploads per class in the Full format | Best fit for attacks: they must match each action's Windup / Active / Recovery, which a library clip will not. Order: Tank (has armour, most played), Assassin, Archer, Mage |
| D | **Meshy animation library, retargeted onto our rigs** | Generic shared states: hit react, stun, knockdown/get-up, death, victory, downed | Credits: Meshy rigs a mesh first, then charges per animation. **I have not checked Orel's balance or the per-clip price.** Per the rules, ARI verifies balance and price, sends the numbers to MAX, and waits for Orel's yes. Estimate: 1 rig plus about 7 clips, reused on all 5 heroes through retargeting | Meshy's skeleton is not R15-named, so each clip is retargeted in Blender onto our rigs (ARI). One library set serves all 5 classes. The warrior delivery already has walk/run/attack GLBs (on hold, untouched) to test the retarget |
| E | **New generation** (Studio `generate_animation`, Tripo animate) | Only what C and D cannot do well (e.g. a flashy ultimate skill) | Unknown; Studio generate is a forbidden tool without Orel's yes; Tripo needs the credit check | Last resort |

Gear, cheapest first:
1. **Ask Nir for the Cindermaw helm, plate and cape** (and the other Legend sets if he has them), exported to `models/Gear.rbxm`. Cost 0.
2. **Fit check in Studio** for the existing worn looks on Archer, Assassin and Mage, to replace the guessed `Fits`. Studio lock, no upload.
3. **Armour sets for the other 4 classes:** ARI builds them in Blender the Tank way, about 6 regions per set, each piece ≤ 2k tris, palette texture.
   - About 2 days per class.
   - Uploads: about 8-18 meshes per set (Orel's call).
   - Only after a short style note (concept first) that Orel approves.
4. **The 9 Legend pieces with no model:** only if Nir has none. Either Blender (ARI) or Meshy generation (credits; check first).

## Recommended first steps

1. **B now**, if Orel says yes: 5 Warrior Full clips (or 16 phase clips) uploaded, so the Warrior animates live.
2. **BOB:** support one Full clip per attack. About 2/3 fewer uploads and less work for every other class.
3. **C for the Tank**, then Assassin, Archer and Mage. No credits needed.
4. **D for the shared states**, after the credit check and Orel's yes.
5. **Gear:** Nir's question first, then a style note for the four missing armour sets.
