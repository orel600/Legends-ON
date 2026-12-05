"""Package a VFX asset folder for Roblox import: check every texture and mesh, copy the files that pass into
an output folder, and write upload-list.json (the same shape as vfx-library/SharedTextures/upload-list.json)
for the LegendsOn uploader. It never uploads and never modifies the source folder.

Usage:
  python tools/visual/pack_vfx.py <src_dir> <out_dir> [--name <EffectName>] [--blender <blender.exe>]
    PNG/JPG/TGA -> assetType Image (texcheck rules: <= 1024 px, alpha, flipbook cell seams)
    FBX/GLB     -> assetType Model (triangle and UV check through Blender when --blender is given)
Prints a summary; exit code 1 if anything FAILs (nothing is copied for a failed file).
Then: upload with tools-lab/scripts/legendson_upload.py (PNG as Image) and put the ids into the kit's config.
"""

import argparse
import json
import os
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.dirname(__file__))
from texcheck import EXTS as TEX_EXTS  # noqa: E402
from texcheck import check as tex_check  # noqa: E402

MESH_EXTS = (".fbx", ".glb", ".gltf")


def mesh_check(path: str, blender: str | None) -> dict:
    if not blender:
        return {"file": path, "status": "WARN", "notes": ["not opened (no --blender given)"]}
    script = os.path.join(os.path.dirname(__file__), "blender_check.py")
    out = subprocess.run(
        [blender, "-b", "--factory-startup", "-P", script, "--", "check", path],
        capture_output=True,
        text=True,
        timeout=300,
    ).stdout
    rows = [json.loads(line[7:]) for line in out.splitlines() if line.startswith("RESULT ")]
    if not rows:
        return {"file": path, "status": "FAIL", "notes": ["Blender could not import it"]}
    notes = [n for r in rows for n in r["notes"]]
    tris = sum(r["tris"] for r in rows)
    return {"file": path, "status": "WARN" if notes else "PASS", "notes": notes, "tris": tris, "meshes": len(rows)}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("out")
    ap.add_argument("--name", default="")
    ap.add_argument("--blender")
    a = ap.parse_args()
    if os.path.abspath(a.src) == os.path.abspath(a.out):
        sys.exit("out_dir must differ from src_dir")
    os.makedirs(a.out, exist_ok=True)
    files, results = [], []
    for dp, _, fn in os.walk(a.src):
        for f in sorted(fn):
            p = os.path.join(dp, f)
            ext = os.path.splitext(f)[1].lower()
            if ext in TEX_EXTS:
                r = tex_check(p)
                r["assetType"] = "Image"
            elif ext in MESH_EXTS:
                r = mesh_check(p, a.blender)
                r["assetType"] = "Model"
            else:
                continue
            results.append(r)
            if r["status"] != "FAIL":
                dst = os.path.join(a.out, f)
                shutil.copy2(p, dst)
                files.append({"file": f, "assetType": r["assetType"], "status": r["status"]})
    listing = {
        "group": 1009357979,
        "effect": a.name or os.path.basename(os.path.normpath(a.src)),
        "source": os.path.relpath(a.src).replace(os.sep, "/"),
        "files": files,
    }
    json.dump(listing, open(os.path.join(a.out, "upload-list.json"), "w"), indent=1)
    for r in results:
        print(f"{r['status']:4} {r['assetType']:5} {r['file']}  {'; '.join(r['notes'])}")
    fails = sum(r["status"] == "FAIL" for r in results)
    print(json.dumps({"packed": len(files), "failed": fails, "out": a.out}))
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
