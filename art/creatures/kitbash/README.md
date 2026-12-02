# W16 / W18 / W25: recolour + kitbash (ARI, 2.12.2026; MAX: steps 1-2, no credits, local only)

These are the placeholder plan in `docs/art/progression-art-gap.md` (W16 / W18 / W25 section), steps 1 and 2. Each slot gets its own model, so it no longer wears a W8 or W9 cousin. Nothing is uploaded: the three meshes join the pending import decision.

| Slot | Base | Step 1: recolour (texture) | Step 2: kitbash (fused into the mesh) | Tris | File |
|---|---|---|---|---|---|
| **W18 champion** | W9 low-poly (3,398) | `iron_blood`: iron-grey body, blood-red patches, bone belly, burning red eyes | two bone horns sweeping up and back, a brow helm, three iron / red / iron back plates wrapping the flanks, four red ridge spikes | 3,770 | `assets/creatures/w18_kitbash.fbx` (object `W18_Champion`) |
| **W25 brood mother** | W9 low-poly | `sickly`: pale sickly green body, bruised patches, pale belly, yellow eyes | a dark egg sac on the back with ten pale eggs bulging out of it | 3,938 | `assets/creatures/w25_kitbash.fbx` (object `W25_BroodMother`) |
| **W16 warden** | W8 core (720), copy in tools-lab | none (the plan's step 2 only) | two gold gyroscope rings around the core | 976 | `assets/creatures/w16_kitbash.fbx` (object `W16_Warden`) |

**How it's built:** `kitbash_creature.py` (headless through tools-lab, args `fbx`, `out`, `tag`, `name`, `recolor`, `build`).

- **Recolour:** per texel in HSV. The script splits the texture into body, dark patches, cream belly and the orange / red eyes and mouth, and recolours each group. The UV layout is unchanged.
- **New pieces:** shells conformed over the body by raycast, cones and blobs.
  - They are fused into the creature's single mesh, with its single material and texture.
  - Each piece samples one flat texel of the recoloured texture (iron, red, bone, egg, gold) for its colour.
  - The Tripo atlas has no free UV space, so this needs no texture layout change.
- **Export:** FBX with the texture embedded, the same settings as the low-poly creatures.
- **Renders:** `*_compare.jpg` per slot. The top row is the base and the bottom row the new model; columns are front 3/4, side and back.

## For BOB: fit sizes (important)

`ModelSwap` fits a model uniformly **inside** its BodySize, using the smallest ratio. The horns and the egg clutch make W18 and W25 taller than the W9 toad, so without an override the whole body would shrink about 27 %.

Add to `ModelSwapConfig.CreatureVisualSize`. The heights below keep the body at W9's scale; the extra height is the horns or the clutch, which may overhang the hit box (DANA's rule 1):
- `W18 = Vector3.new(4, 2.35, 4)`: BodySize 4 × 1.7 × 4, model 0.962 × 0.559 × 0.84 (Roblox X × Y × Z).
- `W25 = Vector3.new(4.4, 2.75, 4.4)`: BodySize 4.4 × 2 × 4.4, model 0.962 × 0.601 × 0.872.

W16 needs no override. Its rings stay inside the W8 core's own width (0.672), so the fit is unchanged. A first try with wider rings shrank the core 26 %.

Once these models are imported as `ServerStorage.Models.Creatures.W16 / W18 / W25`:
- remove the slots from `CreatureVisualOf`;
- set `CreatureDressingConfig` W16 / W18 / W25 to `Enabled = false`, since the halo, crown, cape and egg sacs are now in the meshes.

## Import

- **Uploads:** 3 meshes and 2 recoloured textures. W16 keeps W8's palette.
- **Size:** about 1.5 MB per W18 / W25 FBX (1024² texture embedded) and 43 KB for W16. They are in `assets/creatures/` on this branch; merging them is MAX's call (large binaries).
- **Process:** same as the import manifest. Add the three rows to `art/import/import_manifest.json` when they're scheduled.

## W21 / W24: recolour only (added 2.12.2026, the gap doc's "visual sameness" item)

W21 (mender) wore the same teal W2 serpent as W12. W24 (bulwark) wore the same grey W6 as W15. Each now has its own **texture** on the **same mesh**, with the same `kitbash_creature.py` (build `none`):

| Slot | Mesh (unchanged) | Recolour | Texture file |
|---|---|---|---|
| **W21 mender** | W2 low-poly | `mender`: cream-gold healer body, green trim | `assets/creatures/w21_mender_color.png` (128² palette, as W2's) |
| **W24 bulwark** | W6 low-poly | `bulwark`: bronze plates, rust patches | `assets/creatures/w24_bulwark_color.png` (1024², as W6's) |

The renders are `w21_compare.jpg` and `w24_compare.jpg`.

**No new meshes:**
- 2 image uploads (Orel's yes).
- BOB: a per-slot texture override in `ModelSwap`, setting the clone's MeshPart `TextureID` (or `TextureContent`) for W21 and W24 after cloning the borrowed W2 / W6 model.
- The dressing stays: the mender's halo and gem, the bulwark's tower shield.

## W27 / W28: the twins, stage 3 finale (added 2.12.2026, MAX)

Each is built from the **full** cousin (6.8k; boss cap 10k) with the same script.

| Slot | Base | Recolour | Kitbash | Tris | File |
|---|---|---|---|---|---|
| **W27 "Ashblade"** | W10 stone brute | `ashblade`: ash-black stone; the rust seams become glowing embers (hue-limited "sat" class) | two great steel blades crossed on the back with ember grips; a black six-spike crown with an ember ring | 7,062 | `assets/creatures/w27_kitbash.fbx` (`W27_Ashblade`) |
| **W28 "Cinder Seer"** | W7 root | `seer`: charred bark; **only the green moss** becomes lava glow | a burning orb floating above the head, a dark halo ring and three ember shards around it | 7,061 | `assets/creatures/w28_kitbash.fbx` (`W28_CinderSeer`) |

The renders are `w27_compare.jpg` and `w28_compare.jpg`. On the first try every saturated texel turned to lava and W28 came out all orange. The `sat_hue` limits fix that.

**Fit:** no `CreatureVisualSize` override is needed. Both models are width-bound, and the new height stays inside the BodySize height:
- W27: 1.676 × 2.98 = 5.0 ≤ 5.5.
- W28: 0.918 × 4.46 = 4.1 ≤ 5.

**After the import (BOB):**
- remove W27 / W28 from `CreatureVisualOf`;
- set their `CreatureDressingConfig` entries (crown and blades; orb) to `Enabled = false`.

## W19: the stage-2 boss (added 2.12.2026)

| Slot | Base | Recolour | Kitbash | Tris | File |
|---|---|---|---|---|---|
| **W19 warlord** | W10 stone brute (full) | `magma`: dark red basalt; the rust seams become red-hot magma | two great black horns curving up off the shoulders, a crown of five flame spikes (the front one tallest) on a black ring | 7,050 | `assets/creatures/w19_kitbash.fbx` (`W19_Warlord`) |

It is set apart from W27 Ashblade (same W10 body): **red** magma and horns, against Ashblade's **orange** embers and blades. The render is `w19_compare.jpg`.

**Fit:** `CreatureVisualSize.W19 = (7, 7.75, 5.4)`. Without it the horns make the model height-bound, and it shrinks 16 %.

**After the import (BOB):** remove W19 from `CreatureVisualOf`, and set its dressing (burning crown, shoulder horns, red glow) to `Enabled = false`. The red glow light can stay if wanted.

## W11-W17: the stage-2 regulars, recolour only (added 2.12.2026, MAX)

Each stage-2 regular wore its stage-1 cousin's model with only the code dressing. Each now gets **its own texture on the same mesh**, the way W21 and W24 do. Their role dressing (back spikes, iron plate, shoulder plates, fists...) stays, so no kitbash was needed: the role reads from the dressing, and the identity from the colour. W16 already has its own model (above).

| Slot | Cousin mesh | Preset | Look | Texture |
|---|---|---|---|---|
| W11 ember swarm | W1 (688) | `ember` | burning orange with yellow glow | `assets/creatures/w11_ember_color.png` (192² palette) |
| W12 shield spitter | W2 | `iron` | gunmetal-grey serpent, red eyes (W2 is teal, W21 cream) | `w12_shieldspitter_color.png` (128² palette) |
| W13 leaping charger | W3 | `dusk` | dusk purple with gold | `w13_leapingcharger_color.png` (1024²) |
| W14 storm flyer | W4 | `storm` | storm blue with cyan eyes (W4 is near-black) | `w14_stormflyer_color.png` (1024²) |
| W15 juggernaut | W6 | `juggernaut` | oxblood-red plates (W6 is grey, W24 bronze) | `w15_juggernaut_color.png` (1024²) |
| W17 crusher | W7 | `crusher` | grey stone bark, the moss turned to rust | `w17_crusher_color.png` (1024²) |

- **Render:** `stage2_regulars_compare.jpg`, rows W11 W12 / W13 W14 / W15 W17. In each, the top is the cousin and the bottom the recolour.
- **Two retries:**
  - W14: W4 is almost black, so the first try barely changed. The presets now brighten (value × 1.6-1.9).
  - W15: dark steel read too close to W6's grey, so it went oxblood.
- **Uploads:** 6 images.
- **BOB:** the same per-slot texture override as W21 / W24, i.e. set the clone's MeshPart `TextureID` for W11, W12, W13, W14, W15 and W17. No mesh uploads.

