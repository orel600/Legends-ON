# wn-render: the concept effects, frame by frame

Orel (3.12): the game must show exactly the approved WN1-WN6 concept, not a re-creation. This folder
renders the concept page's own canvas code into transparent frames and packs them into Roblox sprite
sheets (played by `src/client/VFX/WarriorFlipbook.luau`, numbers in `WarriorFlipbookConfig`).

1. Save the artifact HTML (Artifact tool, `read` of claude.ai/artifact/SeUHMdCxo3B23zp7Kzhz8b).
2. `python3 build_page.py <artifact.html>` -> render.html
3. `node render_wn1.js` -> wn1/cut0..2/000-059.png (1280x800, 30 fps, from each cut's start)
4. `python3 pack_wn1.py` -> WN1_cut{0,1,2}[_mirror].png (1023x1015, 13 frames each)

The packed sheets are kept in `assets/fx/WN1/`. Upload them as group Images and put the image ids
into WarriorFlipbookConfig (`WN1_Cut1` = cut0, `WN1_Cut2` = cut1, `WN1_Finisher` = cut2).

## WN2-WN6

`jobs.json` lists each layer (which card, time range, partial-draw flags, anchor and knight size).
`node render_all.js` (from the folder holding render.html) -> frames/<layer>/; `python3 pack_all.py`
-> sheets/*.png and sheets/layout.json (crop, cells, frames, anchors), kept in `assets/fx/WN2-6/`.
build_page.py's PATCHES add the partial layers (WN2 without its swing arc, WN5 hit-only, WN6 burst
vs stars) behind window flags; the drawing code itself is the concept's.
