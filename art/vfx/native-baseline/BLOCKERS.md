# Blockers and limitations

No hard blocker: both builds and both films ran with the skill's own tools, exit 0.

What the build needs (from the docs and code): Roblox Studio with its built-in MCP server on (`studio.mjs` spawns `%LOCALAPPDATA%\Roblox\mcp.bat`; no plugin, no port, no HTTP). Node 18+ (24.11 here). Python 3.10+ with numpy, pillow, opencv-python, scipy and windows-capture (all present). ffmpeg (9.1 on PATH). `rec.py` encodes with `h264_nvenc`, so an NVIDIA GPU is needed (RTX 5070 Ti here). Blaze and Eclipse need no uploads (no `ids.json`); only Crimson does.

Limitations and things you should know:
1. **Run 1 is invalid.** My first place was a Baseplate I wrote by hand. It had no Sky or DepthOfField, so the dusk stage rendered with a bright blue sky and the picture gate failed for that reason. Run 2 uses Studio's real Baseplate template and is the baseline. I kept run 1 in `run1_handmade_baseplate_INVALID/` as history.
2. **The run 2 place is not saved to disk.** A template place needs Studio's Save dialog the first time (MCP save_place answered NeedsUserAction). It is still open in Studio as "Place2". Nothing in it touches Legends ON. To keep it, use File > Save to File; otherwise close it without saving.
3. **Blaze was built into the same place right after Eclipse**, matching the order in the work order. I checked: no Eclipse objects or lighting were left behind.
4. **The skill bundles no reference takes for Eclipse or Blaze.** There are no bundled contact sheets of the moves and no reference frames. The bundled contact sheets are the asset-library previews (`assets/library/previews/*.jpg`; three copied here). So I compared against the move sheets' beat tables, modern-look section 9, and qa.py's own measured limits (see COMPARISON.md).
5. **The `*_original_raw.mp4` files are RGB H.264 (gbrp).** That is exactly what rec.py writes, and many phones and browsers will not play it. The `*_clip.mp4` / `*_full_16x9.mp4` files are the skill's own yuv420p H.264 outputs from shoot.py, and they play anywhere. Every file is under 90 MB, so I made no _phone copies.
6. **The window could not reach the documented 2200x1340.** It is capped to the 1940x1100 screen, which gives a 1593x832 viewport. Recording ran at 60 fps (12-14 repeated frames out of 784 and 1354).
7. **The footage shows things the tools do not hide:** Studio's performance stats overlay (top-left) and the test player's tiny avatar far in the background. Both come from the tools as they are; I changed nothing.
8. **Contact-sheet times are offsets from shoot.py's detected motion start.** That is the cue within about 0.1-0.2 s, so beats can sit about 0.2 s later than the move-sheet clock.
9. **I did not build, film or check any other kit**, and I did not test mobile, two players or another avatar.
10. **About the work order:** it came from the project coordinator. The only message of yours I received with it was the 12-12 meteor approval. The coordinator says you rejected Meteor V4 on 12-13. I did no meteor work.
