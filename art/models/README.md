# Art models as files (ServerStorage.Models)

**Rule (MAX, 24.11.2026): art is not done until its model file is in the repo.**

A model that was imported and set up by hand in Studio exists only in that place. If nothing in the files rebuilds it, a rebuild or an unsaved Studio close loses it. The import itself is safe: the mesh is uploaded once to Orel's account and keeps its `rbxassetid` MeshId. Only the wrapper is at risk: the Model, its MeshParts and their size, colour, material, flags, pivot and PrimaryPart.

So every finished model becomes a `.rbxmx` file under `assets/models/`, and Rojo builds it into `ServerStorage.Models` like code.

## Layout

| What | Where |
|---|---|
| Specs (JSON, written by hand from read-only Studio inspection) | `art/models/specs/<Name>.json` |
| Generator | `art/models/rbxmx_from_spec.py` (standard-library Python) |
| Output, built into ServerStorage.Models | `assets/models/<Folder>/<Name>.rbxmx` |

- **Folders:** the output mirrors the Studio folders, e.g. `assets/models/Props/DeadTree.rbxmx` → `ServerStorage.Models.Props.DeadTree`, and `assets/models/ArmorSets/Claude.rbxmx` → `ServerStorage.Models.ArmorSets.Claude`.
- **Only `.rbxmx` files go under `assets/models/`.** Rojo would turn a `.json` there into a ModuleScript, so specs and notes live in `art/models/`.
- **`.gitignore`:** it keeps these files with the exception `!assets/models/**/*.rbxmx`.

## Making a model file

1. **Inspect (read-only):** with the Studio lock, use `inspect_instance` on the model and each part. Copy the values into a spec. No import, no upload, no place save.
2. **Generate:** run `python art/models/rbxmx_from_spec.py art/models/specs/<Name>.json` from the repo root.
3. **Check the build:** run `rojo build -o <temp>/test.rbxl` (never into the repo).
4. **Commit both** the spec and the `.rbxmx`.

## Spec format

```json
{
  "name": "DeadTree",
  "class": "Model",
  "out": "Props/DeadTree.rbxmx",
  "props": { "PrimaryPart": "Tree", "WorldPivot": [0,0,0, 1,0,0, 0,1,0, 0,0,1] },
  "children": [
    { "name": "Tree", "class": "MeshPart",
      "props": {
        "MeshId": "rbxassetid://<id>", "TextureID": "",
        "Size": [6.5, 18, 5.2], "MeshSize": [1.82, 5.04, 1.46],
        "CFrame": [0,9,0, 1,0,0, 0,1,0, 0,0,1], "PivotOffset": [0,-9,0, 1,0,0, 0,1,0, 0,0,1],
        "Color": [35, 28, 24], "Material": "Wood",
        "Anchored": true, "CanCollide": false, "CanQuery": false, "CanTouch": false },
      "attributes": { "Kind": "Prop" },
      "tags": ["Prop"],
      "children": [] }
  ]
}
```

### Top-level fields

- **`name`, `class`, `out`:** all three are required. The `out` file name must equal `name`, because Rojo names the instance after the file. `out` is relative to `assets/models/`.

### Values

- **CFrames:** 12 numbers (x, y, z, R00…R22), as a list or as the comma-separated string `inspect_instance` prints.
- **Colours:** `[r, g, b]` as 0–255, 0–1 floats, or `"#rrggbb"`.

### Known properties

| Property | Notes |
|---|---|
| `MeshId`, `TextureID` | A bare number becomes `rbxassetid://<n>`. |
| `Size`, `MeshSize` | Every MeshPart **must** have `MeshSize` (written as `InitialSize`), or the mesh scales wrong. |
| `CFrame`, `PivotOffset` | |
| `WorldPivot` | Model only. |
| `Color` | |
| `Material`, `MaterialVariant` | `Material` takes a name or a number. |
| `CollisionFidelity`, `RenderFidelity` | |
| `Anchored`, `CanCollide`, `CanQuery`, `CanTouch`, `CastShadow`, `Massless`, `DoubleSided`, `Locked`, `Visible` | True/false flags. |
| `Transparency`, `Reflectance` | |
| `PrimaryPart` | The name of a descendant, or an `a/b` path if the name is ambiguous. |

### Other fields

- **Any other property:** `"typed": { "PropName": { "type": "bool|float|string|int|Vector3|CoordinateFrame|Content|token|Color3uint8", "value": … } }`.
- **`attributes`:** bool, number, string, `{ "type": "Vector3", "value": [...] }` or `{ "type": "Color3", "value": [...] }`.
- **`tags`:** a list of strings.

### Error checks

The generator refuses:
- a MeshPart without a MeshId or a MeshSize;
- an unknown property or Material name;
- a PrimaryPart that doesn't exist;
- an `out` name that doesn't match `name`.

It was tested through `rojo build` (Rojo 7.7.1). Every value comes back intact, and Rojo stores `MeshId` as `MeshContent`.

## Collision

A MeshPart built from a file carries no physics data, so the generator defaults MeshParts to `CollisionFidelity = Box`.

- **Fine for:** decoration with CanCollide off (the dead tree) and armor, which never collides.
- **A model that needs real collision** (walls, platforms, anything players stand on or hit) **must say so in its spec's notes**. It needs a different route, such as an invisible simple collision part or a saved-place import. Decide that with MAX before shipping it.

## Mapping (BOB's area, assigned by MAX)

`default.project.json` maps `ServerStorage.Models` → `assets/models` once the first real `.rbxmx` exists.

**Caution for `rojo serve`:** a `$path` folder owns all its children. Live sync would remove anything in `ServerStorage.Models` that has no file yet, for example hand-placed weapons, creatures or character models. Until every model there has a file, the mapping needs `"$ignoreUnknownInstances": true` on `Models`, or a mapping per subfolder (`Props`, `ArmorSets`).

## Re-import is a last resort

If a MeshId can't be recovered, the list goes to MAX before anything is uploaded again. Uploading is Orel's call, even when it costs nothing.
