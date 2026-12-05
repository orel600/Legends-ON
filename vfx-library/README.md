# VFX library

A reusable, documented set of effects any game system can play by name, on top of the class kits (which stay as the approved 1:1 picks).

- **Runtime (code):** `src/client/VFX/Library/` (`VfxLibrary` API, `Layers` drivers, `Budget` performance manager, `Bindings`, Studio-only `LibraryTest`).
- **Effect data:** `src/shared/VFXLibrary/<Category>/<Effect>.luau`, listed in `Registry.luau`. Numbers in `src/shared/Config/VFXLibraryConfig.luau`.
- **Assets and docs (this folder):** one folder per effect, `<Category>/<Effect>/README.md` with its layers, assets, licence, performance numbers and QA status. Shared pieces in `SharedTextures/` and `SharedMeshes/`.
- **Asset register (shared with the character work):** `docs/art/asset-register.md`.
- **Audit and plan:** `Documentation/AUDIT_AND_PLAN.md`. **Architecture:** `Documentation/ARCHITECTURE.md`.

Categories: `Combat/`, `Fire/`, `Energy/`, `Magic/`, `Elemental/`, `Auras/`, `Portals/`, `Environment/`, `UI/`, `Ultimate/`. Folders appear as effects are added.

Naming: effects are PascalCase nouns (`EnergyImpact`, `PortalOpen`); a lighter variant ends in `_Lite`, the unmodified source asset in `_Raw`. Textures `T_<Name>[_4x4].png`, flipbooks always 4x4 or 8x8 in a 1024 px sheet; meshes `M_<Name>.fbx`.

Status: **benchmark stage.** Only `Energy/EnergyImpact` exists. No more effects until Orel accepts it in the in-game video (his rule: one sample, then the standard, then replicate).
