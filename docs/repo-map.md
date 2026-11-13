# Repo map

One line per area: where it lives and who owns it. MAX keeps this true after every merge.

| Path | What | Owner |
| --- | --- | --- |
| `src/server/` | Server scripts -> ServerScriptService.Server | BOB |
| `src/client/` | Client scripts -> StarterPlayer.StarterPlayerScripts.Client | BOB |
| `src/shared/` | Shared modules and data tables -> ReplicatedStorage.Shared | BOB |
| `default.project.json` | Rojo tree mapping | BOB |
| `art/` | Blender source files (.blend) | ARI |
| `assets/` | Exported .glb / .fbx ready for Studio import | ARI |
| `art-inbox/` | NOVA deliveries, private, untracked (ignored in .gitignore) | ARI |
| `docs/concept/` | Hebrew concept docs | DANA |
| `docs/nir-start-here.md` | Nir's onboarding: what to read, tool setup prompt | MAX |
| `tests/`, `tools/`, `docs/qa/` | Test and audit scripts, QA reports | QUINN |
| `docs/project-state.md`, `roadmap.md`, `docs/repo-map.md` | Team memory, plan, this map | MAX |
| `CLAUDE.md`, `.claude/team/`, `team.ps1` | Team instructions and launcher | MAX |
| `rokit.toml`, `stylua.toml`, `selene.toml`, `.vscode/` | Toolchain and editor config | MAX (change only with Orel's yes) |
