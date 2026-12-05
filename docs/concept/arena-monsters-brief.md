# Arena monsters W11-W28 (+ W5Half): visual brief for ARI

**For:** ARI (art), MAX. English (internal).
**Ask:** Nir: stages 2-3 stay locked (`ComingSoon`) until real W11-W28 models replace the boxes and cousin stand-ins. Today every slot wears a stage 1 cousin (`ModelSwapConfig.CreatureVisualOf`) plus code-built "dressing" (`CreatureDressingConfig`). W16/W18/W21/W24/W25 also have local kitbash/recolour tries (`art/creatures/kitbash/`).
**Source:** `WaveConfig.luau` on main (roles, BodySize, notes), `RoomLookConfig` (room themes), `art/creatures/*` (existing rigs and clips).

## Approach (brainstorming: 3 options)
- **A (rec): 10 archetype base meshes, new to the pro bar, with variants as kitbash + texture + silhouette add-ons on the same base and rig.** 19 slots for about 10 bases' cost. Each slot still gets its own silhouette.
- B: 19 unique meshes. Best looks, but about 2x the work, and it delays stage 2.
- C: keep cousins + dressing. That fails the pro bar and Nir's ask.

## Shared rules (all monsters)
- **Hierarchy (art-direction 10):** enemy telegraphs > hero > hero VFX > other heroes > **monster bodies** > environment. Monsters must never out-glow a red telegraph or a hero.
- **No hero colours:** no cyan #4DE8FF, no Tank purple #C06BFF, no sapphire #7FA6FF, no frost white #E7F4FF as monster glow. **No telegraph red glow** (#FF1A2E family) on bodies.
- **Value:** a dark body (60-70%), one hot accent per stage family (under 10% glow), and a readable silhouette at 12-18 studs.
- **Stage families:**
  - **Stage 2, "Emberbrood"** (rooms 5-8: ember orange, toxic teal, pale frost, blood mist): ash-black hide #1E1A18, charred brown mid #4A3426, **ember-orange glow cracks #FF8A2A**, bone #D7CDB4 horns/teeth. The orange reads in all 4 room tints.
  - **Stage 3, "Cinder Court"** (rooms 9-12: lava, fire lines, ash purple, white-hot): obsidian #141216, ash grey mid #5A5560, **molten yellow-white glow #FFD27A**, dull ash-violet cloth #5A4668 (never glowing).
- **Build:** a 1024 texture set (Color, Roughness, Metalness, Normal), SurfaceAppearance, painted bevels, under 4,000 tris for a regular, under 8,000 for a boss, about 2,000 for swarm/broodling. The hit box = BodySize; horns, wings and quills may overhang (`CreatureVisualSize`).
- **Rigs:** reuse a skeleton when the body type matches. ARI confirms the bone fit; new clips are only made where none fit.

## Archetypes -> slots
| Base | Stage 1 cousin | Slots | Rig / clips to reuse | Variant per slot |
|---|---|---|---|---|
| **1 Biter** (low quadruped) | W1 Thornfang | **W11** ember swarm (2x2x3), **W20** ember bomb (2x2x2.4), **W26** broodling (1.2x1.2x1.6) | W1 rig | W11: ember back spikes, cracks. W20: swollen glowing belly sac (it explodes, so it must read as "bomb"). W26: tiny, pale, egg-shell bits (W25's child) |
| **2 Serpent spitter** | W2 Bogspitter | **W12** shield spitter (1.9x2.2x3), **W21** mender (1.8x2.4x2.4) | W2 rig | W12: big bone front shield plate (the guard must read from the front). W21: Cinder palette, a healer frill with a soft yellow glow |
| **3 Charger** (heavy quadruped) | W3 | **W13** leaping charger (2.8x2.8x3.8) | Gnarlhorn walk/roar if the skeleton fits, else W3 | coiled hind legs (reads "leaper"), a horn ram |
| **4 Flyer** | W4 Swooper | **W14** storm flyer (1.4x3x1.3) | W4 rig | ragged ember wings, a long tail; the wingspan overhangs |
| **5 Splitter / ghost** | W5 Rot Crawler | **W5Half** (1.6 cube), **W22** shade (1.6x2.2x2.8) | W5 rig | W5Half: the W5 mesh as is (done). W22: Cinder, a smoky ragged body and a hollow face; must stay readable when it reappears behind you |
| **6 Armored** | W6 | **W15** juggernaut (2.4x2.6x4.3), **W24** bulwark (2.6x2.6x4) | W6 rig | W15: charred plates with glow cracks at the joints (the armor break point). W24: Cinder, one huge front tower shield (wide guard, go around) |
| **7 Grabber** (hunched) | W7 | **W17** crusher (2.9x3.4x2) | W7 rig | oversized clawed arms, a back hump |
| **8 Core / caster** | W8 Warder | **W16** warden (2.8x3.6x2.8), **W23** mortar (2.6 cube) | W8 rig (floating) | W16: rotating bone rings (the kitbash try is the direction), aura reads "protects others". W23: Cinder, a squat body with a mortar tube on the back |
| **9 Brute** (toad) | W9 Mossback Brute | **W18** champion (4x1.7x4), **W25** brood mother (4.4x2x4.4) | **Mossback rig + clips** (MonsterIdle, HeavyWalk, Roar, Death, CataclysmTell) | W18: horns, brow helm, back plates (the kitbash try is the direction). W25: Cinder, an egg sac on the back with glowing eggs |
| **10 Boss** | W10 | **W19** stage 2 boss (7x6.5x5.4), **W27** Ashblade (5x5.5x4) | **Mossback boss clips** (BossHeavyWalk/Long, BossRoar, BossDeath, CataclysmTell) | W19: the Emberbrood king, burning crown horns, cracked molten chest. W27: Cinder, a bipedal blade-armed knight-beast, ash cloak |
| **11 Seer** (new) | none (W7 today) | **W28** Cinder Seer (3x5x3) | humanoid caster rig (new; or the Mage rig skeleton if it fits) | tall, robed, floating mortar orbs; it blinks away, so it must read as "far caster" vs Ashblade |

W28 gets its own base because a hunched grabber body can't read as a ranged caster twin.

## Priority (stage 2 first, the order Nir unlocks)
1. **W19** stage 2 boss (the showpiece; Mossback clips ready)
2. **W11** ember swarm (the most numerous) -> base 1
3. **W12**, **W13**, **W14**, **W15** (each a new base)
4. **W16**, **W17**, **W18** (W16/W18 from the kitbash directions)
5. Stage 3: **W27 + W28** twins -> **W25 + W26** -> **W20**, **W21**, **W22**, **W23**, **W24**
6. W5Half: already on the W5 mesh, no work.

When a slot's model lands, remove it from `CreatureVisualOf` and set its `CreatureDressingConfig` entry to `Enabled = false` (BOB).

## Check per monster (QUINN, Studio, real arena room)
1. Reads as its role at gameplay distance (a guard is visible from the front, a bomb looks swollen, a caster stands apart).
2. The body never out-glows a red telegraph or the hero, in its own room tint.
3. Feet on the floor; the model fits `CreatureVisualSize`; no clipping in its attack clips.
4. Within the tri budget; 60 fps with a full wave in the room.
