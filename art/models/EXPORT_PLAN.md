# Export plan: our imported art into files (ARI, 2.12.2026)

Goal: a rebuild or a CI run never loses our art. Models that exist only in Orel's dev place go into the repo.

## Which route: `models/*.rbxm` (Nir's CI route)

We use `models/*.rbxm`, not `assets/models/*.rbxmx` with a Rojo mount. Reasons:

1. **`merge-place` already merges `models/*.rbxm`** into `ServerStorage.Models.<Group>` model by model. A same-name model is replaced and the others are kept. No change to `tools/ci` or `default.project.json` is needed.
2. **A Rojo `$path` mount under `ServerStorage.Models` is destructive in CI.** `merge-place` deletes every mounted path in the base place and puts the Rojo copy in its place. Mounting `Models` would wipe every Studio-only model in Nir's test place. `rojo serve` does the same in Studio.
3. **Full fidelity.** An exported model keeps everything: bones, attachments, SurfaceAppearance, attributes and tags. Hand-written specs (models-as-files) only cover what we type in. They are fine for a dead tree, but not for skinned rigs and 20 armor pieces.

The models-as-files generator (`art/models/rbxmx_from_spec.py`, branch `art/models-as-files`) stays parked as a fallback (route B).

## File names: our own files, never Nir's

`export-models` writes one file per group (`Creatures.rbxm`, …). If we exported Creatures from Orel's place under that name, it would overwrite Nir's `models/Creatures.rbxm`, and his six zone monsters would be gone.

`merge-place` takes the group from the file's root Folder name, not the file name. So our files are named `models/Orel_<Group>.rbxm`, each with a root Folder `<Group>`:

| File | Root Folder | Contents |
|---|---|---|
| `models/Orel_Creatures.rbxm` | Creatures | W1–W10 (+ W5Half if the place has its own; W11–W18 borrow W1–W9 looks through `ModelSwapConfig`, so they need no model) |
| `models/Orel_Characters.rbxm` | Characters | Tank, SwordFighter, Archer, Mage, Assassin + TankRig, SwordFighterRig, ArcherRig, MageRig, AssassinRig |
| `models/Orel_Weapons.rbxm` | Weapons | Bow, Quiver, Stormrend, Staff, BladeL, BladeR, MaceL, MaceR (only the ones imported in the place; the rest are built at server start) |
| `models/Orel_Projectiles.rbxm` | Projectiles | Arrow |
| `models/Orel_ArmorSets.rbxm` | ArmorSets | Claude (one Folder or Model, with all its pieces) |
| `models/Orel_Props.rbxm` | Props | DeadTree |

No name clashes with Nir's files:
- Creatures: W1… against Rimeclaw…
- Props: DeadTree against GnarlhornTrophy.

`export-models` does not export ArmorSets: that group is not in its GROUPS list, so it needs the small export script below.

## How the place is read (with the Studio lock, read-only)

Orel's dev place has no local file (only the cloud place). Two ways:

**A (preferred, full fidelity):** Orel saves a local copy of his dev place to a file: File > Save to File As… `.rbxl`, into a folder we name.
- Nothing is uploaded.
- ARI does not run `save_place` (forbidden).
- ARI then runs a copy of `export-models` with our groups and the `Orel_` prefix: `art/models/export_orel_models.luau`, in ARI's area, so `tools/ci` stays QUINN's.
- No Studio is needed for the export itself.
- It needs Lune 0.11.1 (pinned in `rokit.toml`, not installed yet: `rokit install` is a free download).

**B (no Orel step):** with the Studio lock, a read-only `execute_luau` prints each model's instances and properties, and `inspect_instance` covers single checks.
- Our generator turns the result into `.rbxmx`.
- `rojo build` packs them into the `.rbxm` files above.
- Nothing in the place changes: no `save_place`, no upload, no `insert_asset`.
- It is slower, and anything the dump misses (a SurfaceAppearance map, a bone attribute) is lost silently. So each model is compared by instance count against the place.

## Tools (on this branch)

| Route | Tool | What it does |
|---|---|---|
| A | `art/models/export_orel_models.luau` | `lune run art/models/export_orel_models <out> <copy.rbxl>`: our groups only, by expected name. Per-model descendant counts, local-content check, list of what is not in the place. |
| B | `art/models/dump_model.luau` | Pasted into a read-only `execute_luau` (set `TARGET`). Prints one model as typed JSON and refuses nothing silently: classes without a property list are reported. |
| B | `art/models/rbxmx_from_dump.py` | `python art/models/rbxmx_from_dump.py <Group> <out.rbxmx> dumps...`, then `rojo build` packs `models/Orel_<Group>.rbxm`. Checks instance counts. |

Route B round trip, tested 2.12 (dump → rbxmx → rojo → rbxm → read back): these all survive:
- Model, MeshPart, Bone and SurfaceAppearance
- PrimaryPart, WorldPivot, MeshId/TextureID, MeshSize, ColorMap
- attributes, tags, colour and material

**Known loss on route B:** `CollisionFidelity` and the mesh physics data are not written by Rojo. MeshParts load as Box collision. That is fine for visuals with CanCollide off (character, creature and weapon visuals, armour, the dead tree). Route A keeps them.

## Checks before commit

1. **Asset ids only.** The export's local-content check must report 0: every mesh and texture must be an `rbxassetid` (uploaded), with no local paths.
2. **CI dry run** in the temp dir, never in the repo: `rojo build` followed by `lune run tools/ci/merge-place base.rbxl code.rbxl out.rbxl --models models`.
   - The log must list our groups next to Nir's.
   - A fresh server start in the result must print `[Models] all N of N expected models`.
3. **Size:** each `.rbxm` is expected to be well under 1 MB. Meshes are referenced by id, not embedded. Large binaries still go to MAX first.

## Open points for MAX / Orel

- **Sharing with Nir.** CI saves into Nir's test place, so these models (assets in Orel's account) would appear there. CLAUDE.md rule 7 (no sharing with Nir without Orel's yes) applies to the push.
  - **Load risk.** Meshes and images uploaded by Orel normally load in another creator's place, but private assets may not. One check in the test place after the first run.
- **Clips.** The warrior's 24 clips stay Studio-only, and nothing in this plan changes that.

## Result, 2.12.2026 (route B, Studio lock from MAX, place "Legends ON" 108001518232213, read-only)

- **Read:** 28 models were read from `ServerStorage.Models` with read-only `execute_luau`. Nothing in the place changed. The dumps are in `art/models/dump/<Group>/<Name>.json`.
- **Instance counts:** every dump equals the place: the model plus its descendants, 1,001 instances in all.
  - Rigs: 156 each.
  - Tank static: 5.
  - Claude: 19 (18 pieces).
  - Every other model: 2.
- **Content:** 48 MeshContent and 48 TextureContent values. All of them are `rbxassetid` or empty, with no local paths.
- **Files written:**
  - `models/Orel_Creatures.rbxm`: W1–W10
  - `models/Orel_Characters.rbxm`: 5 statics + 5 Rigs
  - `models/Orel_Weapons.rbxm`: Bow, Quiver, Staff, BladeL, BladeR
  - `models/Orel_Projectiles.rbxm`: Arrow
  - `models/Orel_ArmorSets.rbxm`: Claude, all 18 config pieces present
  - `models/Orel_Props.rbxm`: DeadTree
  - 31 KB in total.
- **Read-back check** (`art/models/verify_export.py`): 1,927 values compared, 0 differences.
  - The only loss is the known one: `CollisionFidelity` (Default) on 48 MeshParts. The code turns collision off on all of them at use (ModelSwap, ArmorMount, BoneMount).
- **Not in Orel's place:**
  - Weapons Stormrend, MaceL and MaceR are built at server start by their builders.
  - Creatures W5Half and W11–W18 borrow W5 or W1–W9 through `CreatureVisualOf`.
  - `ModelInventory` does not know about borrowing, so a server start would print `[Models] MISSING 9 of 57` (W5Half, W11–W18) even though the game shows the borrowed looks. This is a BOB fix in ModelInventory, not an art gap.
