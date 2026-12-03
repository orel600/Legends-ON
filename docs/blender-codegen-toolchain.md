# Blender codegen toolchain (Low Poly characters, armor, creatures, weapons)

Installed 2.12.2026 by MAX at Orel's request (source: TikTok by morenicksaraev, based on an X post by @0xKense1
listing 12 open-source projects). Everything lives in `C:\Orel claude\tools-lab\`, **outside this repo and out of Git**.
Orel's working Blender 5.3, its user profile and the existing Blender MCP (`blender-mcp`, lab_blender_org extension)
were **not changed**.

## Rule for every 3D task (ARI, and MAX when assigning)

Consider this toolchain first. Build or modify the model through the djeada MCP (headless). Score the front
silhouette against the reference with OpenCV. Reduce with Blender's Decimate. Export FBX with an embedded texture.
Keep the Low Poly style (flat faces, no smoothing). Never put tool code into `src/`.

## What is installed

| # | Project (URL used) | License | Commercial use of OUTPUT | Installed | Use |
|---|---|---|---|---|---|
| 1 | https://github.com/djeada/blender-mcp-server (v0.3.0, 491b2e4, MIT, 38★, pushed 2026-12-01) | MIT | Yes | **Yes** | MCP server: 79 tools, headless Blender, `blender_python_exec`, render, FBX/glTF export |
| 3 | https://github.com/nutti/fake-bpy-module (PyPI `fake-bpy-module` 20261031, MIT, 1.8k★) | MIT | Yes (dev only, ships nothing) | **Yes** | `bpy` autocomplete and type stubs for writing scripts |
| 11 | https://github.com/opencv/opencv → PyPI `opencv-python-headless` 5.1.0.95 | Apache-2.0 | Yes | **Yes** | Silhouette IoU and contour match scoring |

Output license, all tools: the models, renders and FBX files you make are yours. GPL applies only to copying a
tool's own code. GPL tools may be used as tools, but their code never goes into the game repo.

## Not installed, and why

| # | Project | License | Why not |
|---|---|---|---|
| 2 | https://github.com/bpy-dev/blender-mcp (GPL-3.0, 102★) | GPL-3.0 | The README does claim headless `.blend` editing ("`_for_cli` tools operate on `.blend` files in fresh subprocesses") and runtime API lookup (`get_runtime_python_api_docs`). Not installed because it is a developer preview: no releases, its publication checklist is open, its TCP socket has **no auth**, and it needs `bpy==5.2.1` on CPython 3.13 (we have 3.12). Upstream projects.blender.org/lab/blender_mcp is already in use. |
| 4 | https://github.com/JacquesLucke/blender_vscode (MIT) | MIT | Optional and only for step-through debugging. The README says "no longer in active feature development". Headless MCP plus `blender -b --python` covers the need. |
| 5 | https://github.com/carson-katri/geometry-script (GPL-3.0) | GPL-3.0 | Geometry Nodes scripting; not needed for faceted characters |
| 6 | https://github.com/BrendanParmer/NodeToPython (GPL-3.0) | GPL-3.0 | Converts node graphs to Python; we build meshes, not node graphs |
| 7 | https://github.com/maria-korosteleva/GarmentCode (MIT) | MIT | Sewing patterns and cloth simulation; overkill, not Low Poly |
| 8 | https://github.com/ksami/QRemeshify (GPL-3.0, last release 2024-10) | GPL-3.0 | Unmaintained. Open issue: "Installation fails on Blender 5.2". It makes dense quads, the opposite of a reduction. Blender's built-in **Decimate** (collapse) is used instead. |
| 9 | https://github.com/franMarz/TexTools-Blender | GPL-3.0-or-later (LICENSE.txt is a GPL header, so GitHub shows NOASSERTION) | Open "Blender 5.0" breakage issues. Not needed for flat-colour Low Poly. Do not download the third-party fix zip from its issues. |
| 10 | https://github.com/DLR-RM/BlenderProc (GPL-3.0) | GPL-3.0 | Photoreal dataset pipeline that downloads its own Blender 4.2.1; overkill |
| 12 | https://github.com/Victor-IX/Blender-Launcher-V2 (GPL-3.0) | GPL-3.0 | We already have Blender 5.3; must not replace it |

## Layout of `C:\Orel claude\tools-lab\`

- `blender-mcp-server/`: the djeada clone at tag v0.3.0. **One local patch** in `src/blender_mcp_server/headless.py:198`: `stdin=asyncio.subprocess.DEVNULL`. Without it, headless Blender hangs forever on Windows when the server runs under an MCP stdio client, because the child inherits the MCP pipe. Diagnosed 2.12.2026: the same call took 1.2 s outside MCP and timed out inside. Worth reporting upstream.
- `.venv/`: Python 3.12 venv holding the server, opencv-python-headless and fake-bpy-module.
- `blender-user/`: an **isolated Blender profile** with the Blender MCP Bridge add-on. It is used only when `BLENDER_USER_RESOURCES` points there; normal Blender never sees it.
- `policy.json`: headless only. Python is allowed, and scripts only from `tools-lab/scripts`. Writes only to `out/`, `work/` and `ref/`.
- `mcp_call.py`: calls any MCP tool over real stdio, the same path Claude Code uses.
- `scripts/`: Blender-side scripts: `common.py`, `render_ref.py`, `build_blockout.py`, `decimate_export.py`, `reimport_check.py`.
- `score.py`, `measure_ref.py`, `run_build.py`: OpenCV scoring and the build→score loop.
- `out/`: renders, overlays, `score_log.csv`, `proof_sheet.png`, the exported FBX.
- `ref/`: **copies** of reference assets. Originals in the repo are never touched.

The token file at `%LOCALAPPDATA%\BlenderMCP` only matters for live bridge mode. The proof used headless mode.

## How to call it

```powershell
cd "C:\Orel claude\tools-lab"
.\.venv\Scripts\python.exe mcp_call.py --list
.\.venv\Scripts\python.exe mcp_call.py blender_python_exec '{"script_path": "C:/Orel claude/tools-lab/scripts/render_ref.py", "args": {"lab": "C:/Orel claude/tools-lab"}, "transport": "headless"}'
.\.venv\Scripts\python.exe run_build.py v3 params_v3.json "note"
```

To use it as an MCP server inside a Claude Code session started in `tools-lab`:
`claude mcp add -s local blender-codegen -e BLENDER_BIN=... -e BLENDER_MCP_HEADLESS=1 -e BLENDER_MCP_POLICY_FILE=... -- .venv\Scripts\blender-mcp-server.exe`.
**Not registered yet**: the proof called the server through `mcp_call.py`.

Scripts run inside Blender get an `args` dict and return results by setting `__result__`. Do not call
`read_factory_settings()` inside them: it breaks the headless runner, so use `common.reset()`.

## Proof run, 2.12.2026, approved warrior (`assets/char/warrior/char_warrior_static.fbx`, copied to ref/)

| Step | Result |
|---|---|
| 0. Reference silhouette via MCP | 1 mesh, 7,759 tris, height 1.54 |
| 1. Blockout v1 (proportions by eye), MCP build, OpenCV score | IoU **0.540**, shape match 0.195, 176 tris |
| 2-3. Script change: v2 proportions measured from the reference silhouette (`measure_ref.py`), rebuild | IoU **0.649** (+0.109). Shape match got worse (0.503): the measured hand height (0.30) came from the skirt tip and made the arms too long. |
| 4. Decimate collapse 0.45 on the real warrior via MCP | **7,759 → 3,491 tris**, silhouette IoU vs original **0.987**, under 20k per mesh. Static mesh, no bone influences. |
| 4b. FBX export (embedded texture) and re-import check via MCP | 1.95 MB, 1 PNG embedded, re-imports at 3,491 tris and height 1.54 |
| 4b2. Textured renders, front and 3/4 (`scripts/textured_render.py`) | PASS: no visible texture smear; mean pixel difference vs original 1.33 (front) and 1.26 (3/4) out of 255. `out/warrior_textured_compare.png` |
| 4c. Import in Roblox Studio | **NOT TESTED.** The Studio 3D Importer uploads the mesh to Roblox (rule 7: needs Orel's yes), and the Studio lock was with QUINN. |

Files: `out/proof_sheet.png`, `out/score_log.csv`, `out/overlay_*.png`, `out/warrior_lowpoly_dec45.fbx`.

## When to use

- **Use it** to reduce a heavy asset for phones (decimate plus silhouette check), to fit a blockout or armor proportions to a reference, for batch renders and exports, and for any measurable "does it still look like the reference" check.
- **Don't use it** for detailed sculpting or texture painting. A blockout from primitives is a starting point, not finished art.

## Risks

- `blender_python_exec` runs arbitrary Python as the user. The policy limits script and output folders but is not an OS sandbox.
- The djeada server is new: 38 stars, created 2026-02.
- Silhouette IoU measures the outline only, not style or detail. ARI's checks after every decimate:
  - Compare a textured front render and a 3/4 render, because collapsed UV seams can smear the texture while the outline still scores 0.987.
  - On rig FBX, re-check that no vertex has more than 4 bone influences and that weights are normalised.
  - Every new or changed mesh is an upload, which is Orel's call per asset (rule 7).

## Rollback

1. Delete `C:\Orel claude\tools-lab\`. This removes the venv, the clone, the isolated profile and the outputs.
2. Delete `%LOCALAPPDATA%\BlenderMCP\` if it exists.
3. Nothing else was installed: no system pip, no admin rights, and no change to Orel's Blender profile or to the existing MCP registrations.
