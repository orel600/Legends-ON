# Stage 2-3 arena creatures: W11-W28 + W5Half (8.12.2026)

Nir's ask (#the_begining, 5.12 12:31): stages 2-3 are locked behind "Coming soon" (PR 271) until W11-W28 and W5Half have real models. These 19 models replace the borrowed stage-1 cousin + code dressing.

**How they're made** (`build_stage23.py`, headless Blender 5.3 via `pip install bpy`, no credits):
- Each slot starts from its stage-1 cousin's approved Tripo mesh in `assets/creatures/` (the same cousins as `ModelSwapConfig.CreatureVisualOf`, except W23, which moves from W8 to the W3 beast so it can carry a barrel).
- Decimate to the phone budget: regulars ≤ 3.4k tris, small ones ≤ 1.7k, twins and the stage-2 boss ≤ 6.8k.
- Recolour the cousin's texture per texel (HSV groups) into the slot's own palette.
- Kitbash new pieces that change the silhouette and show the role. These are the same ideas as the dressing in `CreatureDressingConfig`, but now fused into one mesh.
- Re-lay one 1024² atlas: the cousin's paint keeps the left 80 %, and each piece gets its own cell.
- Bake ambient occlusion over the joined mesh and multiply it into the colour, the W10 benchmark's colour+AO look. Glowing pieces (flame, lava, halos, gold) skip most of the AO.
- Export: one MeshPart per creature, with the texture embedded. Axis settings match `process_tripo.py`: front = Roblox -Z, origin at the feet centre.

| Slot | Look | Cousin | Tris |
|---|---|---|---|
| W5Half | splitter half: pale ice-blue, glowing seam spikes | W5 | 1,558 |
| W11 | ember swarm: flame crest | W1 | 988 |
| W12 | shield spitter: black-and-gold guard plate in front, spike boss | W2 | 3,187 |
| W13 | leaping charger: long bone horns, violet back fin | W3 | 3,155 |
| W14 | storm flyer: storm crown + crystal wing shards | W4 | 3,187 |
| W15 | juggernaut: iron helm, ram horns, shoulder armour | W6 | 3,310 |
| W16 | warden: two gold rings + gold crown spike | W8 | 1,076 |
| W17 | crusher: stone fists with knuckle spikes | W7 | 3,107 |
| W18 | champion: iron helm, bone horns, red/iron back plates | W9 | 3,368 |
| W19 | stage-2 boss: magma basalt, shoulder horns, flame crown | W10 | 6,254 |
| W20 | ember bomb: strapped glowing sac + lit fuse | W1 | 1,266 |
| W21 | mender: green halo + gem, cream body | W2 | 3,215 |
| W22 | shade: void body, violet blade wisps | W5 | 3,151 |
| W23 | mortar: siege barrel on its back | W3 | 3,315 |
| W24 | bulwark: studded tower shield | W6 | 3,332 |
| W25 | brood mother: egg sac on the back | W9 | 3,224 |
| W26 | broodling: egg-shell cap | W1 | 864 |
| W27 | Ashblade: crossed blades + black crown | W10 | 6,260 |
| W28 | Cinder Seer: burning orb + halo | W7 | 6,145 |

**Files:**
- `assets/creatures/stage23/<slot>.fbx` and `<slot>_color.png`
- proofs: `art/creatures/stage23/<slot>_proof.png` and `contact_sheet.jpg`
- numbers: `build_result.json`

**Code (this branch):**
- `ModelSwapConfig.CreatureVisualSize` entries, so the body keeps its cousin's scale and the new pieces overhang the hit box (DANA rule 1).
- `CreatureDressingConfig` set to `Enabled = false` for the 17 dressed slots.
- `CreatureVisualOf` stays as the fallback: a model named after the slot wins.

**Import:** upload each FBX to the LegendsOn group, build `ServerStorage.Models.Creatures.<slot>` (Model > MeshPart, CanCollide off), then export to `models/Orel_Creatures.rbxm` by route B (`art/models/EXPORT_PLAN.md`). Record the asset ids in the table below.

| Slot | MeshId | TextureId |
|---|---|---|
| (filled in after the group upload) | | |
