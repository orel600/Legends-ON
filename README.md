# roblox-game

A Roblox game built with [Rojo](https://rojo.space). Game code lives in files in this repository and is synced into Roblox Studio.

## Toolchain

Tools are pinned in `rokit.toml` and installed with [Rokit](https://github.com/rojo-rbx/rokit):

| Tool | Purpose |
| --- | --- |
| Rojo | Builds the place file and syncs files into Studio |
| StyLua | Formats Luau code (`stylua.toml`) |
| Selene | Lints Luau code for Roblox (`selene.toml`) |

First time on a new PC (with Rokit installed):

```bash
rokit install
```

Recommended VS Code extensions are listed in `.vscode/extensions.json` (Luau Language Server, StyLua, Selene). In Roblox Studio, also install the **Rojo** plugin and the **Luau Language Server Companion** plugin.

## Project layout

| Folder | Becomes in Roblox |
| --- | --- |
| `src/server` | `ServerScriptService.Server` |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` |
| `src/shared` | `ReplicatedStorage.Shared` |

The full mapping is in `default.project.json`.

## Build

Build a place file from scratch:

```bash
rojo build -o roblox-game.rbxl
```

The place file is build output and is ignored by git.

## Live sync into Studio

1. Start the Rojo server from the project folder:
   ```bash
   rojo serve
   ```
2. In Roblox Studio, open **your own dev place**, open the **Rojo** plugin and click **Connect**.
3. Edit files in VS Code; changes appear in Studio immediately.
4. Stop the server with `Ctrl+C` when done.

## Autocomplete (Luau LSP)

The Luau Language Server reads `sourcemap.json` to understand the Roblox instance tree. VS Code generates it automatically (see `.vscode/settings.json`). To generate it by hand:

```bash
rojo sourcemap default.project.json --output sourcemap.json
```

## Format and lint

```bash
stylua src
selene src
```

To check formatting without changing files: `stylua --check src`.

## Team rules

1. **Files are the single source of truth.** Game code lives in files synced via Rojo. Do not edit scripts directly inside Studio; such edits are lost or overwritten.
2. **Everyone works separately.** Each developer works on his own PC, on his own git branch and in his own dev place in Roblox.
3. **One merge owner.** One person merges changes into `main` and syncs `main` into the shared place.
4. **One live sync per place.** Never run two `rojo serve` sessions writing into the same place at the same time.
5. **Format and lint before every commit.** Run `stylua src` and `selene src`, and fix every issue before committing.
