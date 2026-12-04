"""Asset inventory and naming check for art/, assets/ and assets_src/ (read-only: never renames or moves).

Inventory: per folder, the count and size of each asset type (.blend, .fbx, .glb, .obj, .png, .rbxmx, audio...).
Naming (art/WORKFLOW.md section 2): file and folder names in snake_case. Many existing assets predate the rule
or follow their own kit convention (Set_Stormguard_*, FB_*, Tank_TN1); those are reported, not errors.
Usage:
  python tools/visual/inventory.py [repo_root] [--json out.json] [--names]
"""

import argparse
import collections
import json
import os
import re

ROOTS = ("art", "assets", "assets_src")
KINDS = {
    ".blend": "blender",
    ".fbx": "mesh",
    ".glb": "mesh",
    ".gltf": "mesh",
    ".obj": "mesh",
    ".png": "texture",
    ".jpg": "texture",
    ".jpeg": "texture",
    ".tga": "texture",
    ".rbxmx": "roblox",
    ".rbxm": "roblox",
    ".mp3": "audio",
    ".ogg": "audio",
    ".wav": "audio",
    ".mp4": "video",
    ".json": "data",
}
SNAKE = re.compile(r"^[a-z0-9]+(?:[_-][a-z0-9]+)*(?:\.[a-z0-9]+)*$")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("root", nargs="?", default=".")
    ap.add_argument("--json")
    ap.add_argument("--names", action="store_true", help="list every name that is not snake_case")
    a = ap.parse_args()
    inv: dict = collections.defaultdict(lambda: collections.Counter())
    size: dict = collections.Counter()
    off = []
    for top in ROOTS:
        base = os.path.join(a.root, top)
        for dp, dn, fn in os.walk(base):
            dn[:] = [d for d in dn if not d.startswith(".") and d != "node_modules"]
            rel = os.path.relpath(dp, a.root).replace(os.sep, "/")
            group = "/".join(rel.split("/")[:3])
            for f in fn:
                ext = os.path.splitext(f)[1].lower()
                kind = KINDS.get(ext)
                if not kind:
                    continue
                p = os.path.join(dp, f)
                inv[group][kind] += 1
                size[group] += os.path.getsize(p)
                if kind in ("mesh", "texture", "blender") and not SNAKE.match(f):
                    off.append(f"{rel}/{f}")
    total = collections.Counter()
    for g in sorted(inv):
        total.update(inv[g])
        kinds = ", ".join(f"{k} {v}" for k, v in sorted(inv[g].items()))
        print(f"{g:55} {size[g] / 1e6:8.1f} MB  {kinds}")
    print("TOTAL", dict(total), f"{sum(size.values()) / 1e6:.1f} MB")
    print(f"naming: {len(off)} mesh/texture/blend files are not snake_case (report only)")
    if a.names:
        for o in off:
            print("  ", o)
    if a.json:
        json.dump(
            {"groups": {g: dict(inv[g]) for g in inv}, "bytes": dict(size), "not_snake_case": off},
            open(a.json, "w"),
            indent=1,
        )


if __name__ == "__main__":
    main()
