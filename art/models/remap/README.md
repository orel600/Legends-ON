# Orel_* models: old asset ids -> LegendsOn group ids

`models/Orel_*.rbxm` pointed at meshes and textures on Orel's own account, which do not load in a
group game (Nir's place). The PC operator re-uploaded them to the LegendsOn group and recorded an
old -> new table in `art/import/group-asset-ids.json` -> `orelModels.remap` (branch
art/group-model-ids @ e3883e8, 74 entries).

`remap.py` rewrites every id inside the MeshPart `MeshContent` / `TextureContent` (and any asset-URL
String property) of a binary `.rbxm`, leaving everything else byte for byte (chunks are written
uncompressed, which Roblox and Rojo both read). `rbxm.py` is the tiny reader / writer it uses.

    python3 -I remap.py <in.rbxm> <out.rbxm> <group-asset-ids.json>

Result (3.12.2026; W6 / W10 meshes swapped again @ af9f0d4: 2 more in Creatures): ArmorSets 36 ids, Characters 23, Creatures 20, Projectiles 2, Weapons 10 replaced,
0 old ids left; Rojo reads all five back. Props is unchanged: DeadTree (138622780883221) is still on
Orel's account and has no group copy yet.

`skin.py` (4.12.2026): the five `*Rig` body MeshParts in `Orel_Characters.rbxm` had no
`HasSkinnedMesh` property (= false), so the visible body did not follow its Bones in game (Asta 3:
limbs still, weapon floating after the hand). It adds the property, true on every MeshPart under a
model whose name ends in `Rig`, false elsewhere.

    python3 -I skin.py <in.rbxm> [<out.rbxm>]   # no out = just list the values
