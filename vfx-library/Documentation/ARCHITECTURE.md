# VFX library architecture

## Layers of the system

| Part | File | Role |
|---|---|---|
| Asset definitions | `src/shared/Config/VFXLibraryConfig.luau` (Textures, Meshes, Sounds, Palettes) | Every id in one table. Shared ids are read from the class configs, never copied. |
| Effect definitions | `src/shared/VFXLibrary/<Category>/<Effect>.luau`, `Registry.luau`, `Types.luau` | Pure data: a list of timed layers. |
| Effect controllers | `src/client/VFX/Library/Layers.luau` | One driver per layer Kind (Burst, Flash, Shell, Ring, Spikes, Streaks, Debris, Decal, Light, Post, Sound, Shake). |
| Runtime management | `src/client/VFX/Library/VfxLibrary.luau` | Public API, one render-step loop for every live effect, lifecycle and cleanup. |
| Performance management | `src/client/VFX/Library/Budget.luau` | Quality tier, device caps, global light / particle / invert budgets, distance culling. |
| Game hookup | `src/client/VFX/Library/Bindings.luau` + `VFXLibraryConfig.Bindings` | Plays an effect on a class action's confirmed hit (CombatEvent "Hit"). |
| QA | `src/client/VFX/Library/LibraryTest.luau` (Studio only) | Plays effects in front of the real hero from a Player attribute. |

## API (client)

```lua
local VfxLibrary = require(script.Parent.VFX.Library.VfxLibrary) -- from the client root
local fx = VfxLibrary.Play("EnergyImpact", position, {
	Color = "Storm", -- palette name, a Color3 (roles derived), or { Dark=, Rim=, Core=, Accent= }
	Scale = 1, Intensity = 1, TimeScale = 1,
	Normal = Vector3.yAxis, -- wall hits: the surface normal
	Sound = true, Shake = true, Post = true, Priority = 2, Seed = 1,
})
VfxLibrary.SetColor(fx, "Crimson")
VfxLibrary.SetScale(fx, 1.4)
VfxLibrary.SetIntensity(fx, 0.6)
VfxLibrary.Stop(fx, 0.2) -- fade, then cleanup
VfxLibrary.Cleanup(fx) -- now
```

`Play` returns nil when the effect is culled (too far from the camera) or the active cap is full of effects with a higher priority.

## Rules every effect follows

- **Five systems:** each effect mixes several Kinds (particles, flipbook/billboard, trails, meshes+tween, post). The benchmark uses all five.
- **Colour roles, not colours:** layers say `Dark`, `Rim`, `Core`, `Accent`. Palettes come from the art direction (black core wrapped in a coloured rim, white-hot centre). On the Warrior only white and cyan glow.
- **Tiers:** `Tier = 2` layers are dropped on phones / low graphics and beyond `LiteStuds`. Counts are multiplied by the tier scale. The phone version is the same effect with fewer layers, not a separate asset.
- **Budgets (global, all library effects together):** active effects 4 phone / 10 PC; moving parts per effect 24 / 48; particles in flight 220 / 700 (over it, new effects play tier 1); 2 PointLights; invert flashes max 2 per second; screen layers only within 70 studs of the camera.
- **Lifecycle:** every instance belongs to the effect's folder under `workspace.VFXLibrary` and is destroyed (or returned to the part pool) when its layer ends. The effect removes itself after its last layer. `Stop` fades out, and `Cleanup` removes everything at once.
- **Live parameters:** volumes (shell, rings, spikes, streaks, debris, light, post, shake) follow `SetScale` / `SetIntensity` / `SetColor` every frame. Particles already emitted keep their birth size and colour (an engine limit).
- **Client only, cosmetic:** nothing is sent to the server, and nothing replicates per frame.

## Adding an effect

1. Make or pick the assets; record each one in `docs/art/asset-register.md` (source, licence, price, changes).
2. Add `src/shared/VFXLibrary/<Category>/<Effect>.luau` (copy the benchmark's shape) and one line in `Registry.luau`.
3. Add `vfx-library/<Category>/<Effect>/README.md`: layers and systems, assets, licence, phone numbers, QA status.
4. Studio: `VfxLibPlay = "<Effect>#1"` (and `VfxLibTier = 1` for the phone tier). QUINN films it in-game on the real hero.
