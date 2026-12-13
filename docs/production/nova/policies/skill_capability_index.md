# Skill capability index (navigation aid, not the source)
**Version 0.1, 2026-12-13.** Verified entries come from a run on Orel's PC (native baseline, /mnt/project-files/native-baseline/COMMANDS.md). Everything marked TO INDEX has not yet been read from the original files; fill it from the PC source at the next creative work order, and bump the version. Always reopen the original section before acting on any row.

Original packages live on Orel's PC at `%USERPROFILE%\.claude\skills\<skill>` (user-scope install). Never modify them; run tools from a scratch copy when a tool writes calibration files.

## VFX Designer 2.2 (`vfx-designer`)
| Item | Entry | Status |
|---|---|---|
| Read first | `SKILL.md` rules 1-8; `references/modern-look.md` section 9; `references/art-direction.md` sections 6-8; `references/reference-to-moveset.md` (detail inventory, A/B workflow); `references/craft-guide.md`; `references/asset-library.md`; `references/roblox-kit.md` | named by owner, TO INDEX contents |
| Kits | `references/kits/eclipse-move-sheets.md`, `references/kits/blaze-move-sheets.md`; `scripts/luau/Eclipse.luau`, `KitEclipse.luau`, `Fire.luau`, `KitBlaze.luau` | named; Eclipse and Blaze built and filmed natively |
| Sprites and library | `assets/library/library.json`, `assets/library/previews/*.jpg`, `scripts/sprites.py` | TO INDEX |
| Build | `STUDIO_NAME=<place> python scripts/build.py --kit <eclipse|blaze|crimson> --film` (Blaze and Eclipse need no uploads; Crimson does) | Executed, exit 0 |
| Studio | `node scripts/studio.mjs play|stop|state|luau <file> <Edit|Play>` (Studio built-in MCP, no plugin) | Executed |
| Film | `python scripts/tools/window.py show|size|max`, `film.py marker|camera <name>`, `rec.py calibrate` (h264_nvenc, NVIDIA GPU), `shoot.py <move> <secs> <outdir> --times ...` | Executed |
| QA | `python scripts/tools/qa.py motion <mp4> --until <s>`, `qa.py picture <mp4> [--at <s>] [--w 320] [--hue 0,75]`, `qa.py compare` | motion and picture Executed; compare TO INDEX |
| Known limits | rec.py writes RGB (gbrp) H.264; use shoot.py yuv420p outputs for sharing. A hand-made baseplate lacks Sky and DepthOfField and fails the picture gate; use the real Baseplate template. No reference footage is bundled for Eclipse or Blaze. | Verified |
| Eclipse impact | Eclipse.impact plus native aftershock and cooling | TO INDEX signature |

## Rig Animator 1.0 (`rig-animator`)
Native workflow (owner order): study reference, scan rig, native motion sheet, key poses/IK/contacts/overlap, bake, validate, push to the Roblox rig, film and review. Commands, `anim.py` options and bake checks: TO INDEX (e.g. `anim.py push ... --no-animsaves` was used to push FM5_Meteors v2 unchanged, REUSED).

## Blender 3D Modeler 1.4 (`blender-3d-modeler`)
Coarse-to-Fine workflow (reference planes, blockout, primary, secondary, tertiary, materials, export and validate; worker-wave and bridge steps). `qa --ref/--contact/--cheap/--craft` exist (used on the Meteor V4 rock). Exact commands: TO INDEX.

## SFX Designer 1.5.0, Cutscene Designer 1.0, UI Designer 1.0
No entries yet (not used in this recovery). TO INDEX before first use.
