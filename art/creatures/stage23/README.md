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

Imported 8.12.2026 (PC operator). All 38 uploads are owned by the LegendsOn group (1009357979) and Approved. The textures are true Image ids, and the mesh ids were read from the uploaded Model with `InsertService:LoadAsset`.

Upload gate:
- texcheck: 19/19 colour maps PASS (1024², no alpha).
- blender_check: 16 PASS. W19, W27 and W28 WARN at 6.1-6.3k tris, inside the 6.8k boss/twin budget.

Each model is `Model > MeshPart`: Size = MeshSize, CanCollide/CanQuery/CanTouch off, pivot at the feet, the same as W1-W9.

`models/Orel_Creatures.rbxm` was rebuilt by route B:
- **W1-W10:** taken from main's file unchanged. The read-back is identical; only the trailing whitespace differs.
- **19 new models:** appended from `art/models/dump/Creatures/<slot>.json`, and they match those dumps on read-back.
- **The older W1-W9 dumps** still hold the pre-group ids. The `.rbxm` is the source of truth for those slots.

| Slot | MeshId | TextureId | Model asset (FBX upload) |
|---|---|---|---|
| W5Half | 80274806245479 | 117910594785016 | 90728599568171 |
| W11 | 111577261761666 | 108397096504747 | 88552740549347 |
| W12 | 127262343993193 | 87234855341393 | 103195948633483 |
| W13 | 122366429439294 | 103283764606981 | 107289340288261 |
| W14 | 102591427428018 | 97869516823137 | 102019603976043 |
| W15 | 114020574704229 | 136544828714807 | 73863940693909 |
| W16 | 86842107091045 | 136965748894339 | 74541355282147 |
| W17 | 116751084687422 | 106857629321456 | 75145396179758 |
| W18 | 126176682850190 | 88963857764535 | 85961579948241 |
| W19 | 71689623643024 | 110184490800832 | 103567911842433 |
| W20 | 93615397364472 | 77542041476593 | 110414615684177 |
| W21 | 72212539468232 | 117072888780365 | 93708747429231 |
| W22 | 110019848093472 | 136255595921742 | 117311207415509 |
| W23 | 89559209319810 | 139735550814953 | 91655068709074 |
| W24 | 100577359747294 | 95641357822554 | 77019630377079 |
| W25 | 107453371119547 | 139248622594983 | 74907961696049 |
| W26 | 124902805176007 | 121687591504658 | 119213925362464 |
| W27 | 108366605949180 | 135401508563037 | 90445682712975 |
| W28 | 119991113981741 | 131720152978874 | 128604453157246 |

**In-game check** (Studio Play, room 1, `/dbg spawn <slot>`, memory-mode save). Every slot shows its own model, textured, at the `CreatureVisualSize` scale. The feet sit 0.2 studs above the floor, the same as W1. W14 flies about 2.8 studs up, like its W4 cousin. The mesh front matches the root's facing on all 19 slots. The screenshots are in the project files root, as `stage23_ingame_<slot>.png` plus two contact sheets, `stage23_ingame_sheet_W11-W19.png` and `stage23_ingame_sheet_W20-W28.png`. The upload tool can't create subfolders.
