"""Deliverable videos for Meteor V4, cut from the synced takes (cast start found by views_sheet.py's sync marker).
    python assemble_v4.py FILM_DIR OUT_DIR
Writes:
  meteor_v4_gameplay.mp4      gameplay camera, game lighting, -0.6 s .. +6.6 s around the cast
  meteor_v4_4angles.mp4       front | rear / side | trajectory-aligned, 2x2, labelled
  meteor_v4_hero_layers.mp4   hero (all layers, gameplay camera) left; the 14 isolated layers, labelled, right (4x4)
"""
import json, os, subprocess, sys

FILM, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
PRE, LEN = 0.6, 7.2
FONT = "C\\:/Windows/Fonts/arial.ttf"


def clip(take_dir, view, starts):
    d = os.path.join(FILM, take_dir, view)
    f = next(os.path.join(d, f"{m}_full.mp4") for m in "NM" if os.path.exists(os.path.join(d, f"{m}_full.mp4")))
    return f, max(0.0, starts[view] - PRE)


def label(text, size):
    t = text.replace(":", "\\:")
    return f"drawtext=fontfile='{FONT}':text='{t}':x=12:y=10:fontsize={size}:fontcolor=white:borderw=2:bordercolor=black@0.8"


def run(args):
    subprocess.run(["ffmpeg", "-v", "error", "-y"] + args, check=True)


def grid(inputs, labels, cols, w, h, out, size=26):
    args, parts = [], []
    for i, (f, ss) in enumerate(inputs):
        args += ["-ss", f"{ss:.3f}", "-t", f"{LEN}", "-i", f]
        parts.append(f"[{i}:v]fps=30,scale={w}:{h},{label(labels[i], size)}[v{i}]")
    lay = "|".join(f"{(i % cols) * w}_{(i // cols) * h}" for i in range(len(inputs)))
    fc = ";".join(parts) + ";" + "".join(f"[v{i}]" for i in range(len(inputs))) + f"xstack=inputs={len(inputs)}:layout={lay}:fill=black[o]"
    run(args + ["-filter_complex", fc, "-map", "[o]", "-c:v", "libx264", "-crf", "20", "-pix_fmt", "yuv420p", out])


final = json.load(open(os.path.join(FILM, "final", "views_final.json")))["cast_start_in_M_full"]
layers = json.load(open(os.path.join(FILM, "layers", "layers_sheet.json")))["cast_start_in_M_full"]

f, ss = clip("final", "gameplay", final)
run(["-ss", f"{ss:.3f}", "-t", f"{LEN}", "-i", f, "-vf", "fps=60,scale=1600:-2," + label("Meteor V4 - gameplay camera - game lighting (Studio Play, real Mage)", 30),
     "-c:v", "libx264", "-crf", "18", "-pix_fmt", "yuv420p", os.path.join(OUT, "meteor_v4_gameplay.mp4")])

views = ["front", "rear", "side", "trajectory"]
grid([clip("final", v, final) for v in views], [v.upper() + (" (along the flight path)" if v == "trajectory" else "") for v in views],
     2, 960, 500, os.path.join(OUT, "meteor_v4_4angles.mp4"))

LAY = ["launch", "rock", "flame", "glow", "smoke", "embers", "flash", "column", "debris", "sparks", "shock", "dust", "cap", "crater"]
tmp = os.path.join(OUT, "_layers_tmp.mp4")
grid([clip("layers", v, layers) for v in LAY], [v.upper() for v in LAY], 4, 400, 210, tmp, size=22)
hf, hss = clip("final", "gameplay", final)
run(["-ss", f"{hss:.3f}", "-t", f"{LEN}", "-i", hf, "-i", tmp, "-filter_complex",
     f"[0:v]fps=30,scale=1600:840,{label('HERO - all layers', 34)}[a];[1:v]scale=1600:840[b];[a][b]hstack=inputs=2[o]",
     "-map", "[o]", "-c:v", "libx264", "-crf", "20", "-pix_fmt", "yuv420p", os.path.join(OUT, "meteor_v4_hero_layers.mp4")])
os.replace(tmp, os.path.join(FILM, "layers", "_layers_grid.mp4"))
print("done", OUT)
