"""Hero-left / labelled isolated layers-right film (ours; ffmpeg + numpy).
Each take (hero_take.sh output, clip E.mp4) is cut at its own magenta sync block (EDSync, top-right, 0.1 s at cue t=0),
so every panel shows the same moment.
    python assemble_hero.py TAKES_DIR OUT.mp4 [--hero hero] [--layers launch eclipse sky pillar bolts collapse]
Layout 2560x1080, 60 fps, H.264 yuv420p: left 1440x1080 = the full hero take, right 2x3 grid of 560x360 isolated layers.
Also writes OUT_sheet.jpg (frames at fixed times after the sync)."""
import argparse, os, shutil, subprocess
import numpy as np

FF = shutil.which("ffmpeg") or "ffmpeg"
FONT = "C\\:/Windows/Fonts/arial.ttf"
ap = argparse.ArgumentParser()
ap.add_argument("takes"); ap.add_argument("out")
ap.add_argument("--hero", default="hero")
ap.add_argument("--layers", nargs="+", default=["launch", "eclipse", "sky", "pillar", "bolts", "collapse"])
ap.add_argument("--pre", type=float, default=0.3)
ap.add_argument("--dur", type=float, default=5.2)
a = ap.parse_args()

LABEL = {"hero": "Fire Mage - full cast (all layers)", "launch": "1 staff-to-sky launch (MeteorV4, unchanged)",
         "eclipse": "2 Eclipse sun + trail + impact (unmodified)", "sky": "3 descent v3 - sky end (kit ink smoke + arcs)",
         "pillar": "4 descent v3 - pillar (Fx3 pillar mesh, fire_column, beam_flame, beam_helix)", "bolts": "5 descent v3 - lightning (beam_lightning, bolts, bolt_forks, arcs)",
         "collapse": "6 descent v3 - collapse (strike_sheet, ground bolts)",
         "gameplay": "gameplay camera (all layers)", "side": "side view", "rear": "rear view", "elevated": "elevated view"}


def sync(path):
    raw = subprocess.run([FF, "-v", "error", "-i", path, "-vf", "fps=60,scale=160:90", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                         capture_output=True, check=True).stdout
    F = np.frombuffer(raw, np.uint8).reshape(-1, 90, 160, 3).astype(np.int16)
    r, g, b = F[..., 0], F[..., 1], F[..., 2]
    mag = ((r > 180) & (b > 180) & (g < 90)).mean((1, 2))
    hit = np.nonzero(mag > 0.002)[0]
    if not len(hit):
        print(f"no sync block in {path} (block off-screen in this view): using the shoot.py fixed cue time 1.33 s, +-0.05 s")
        return 1.33
    return hit[0] / 60


def clip(name):
    return os.path.join(a.takes, name, "E_full.mp4")


names = [a.hero] + a.layers
starts = {}
for n in names:
    s = sync(clip(n))
    starts[n] = max(0.0, s - a.pre)
    print(n, "sync", round(s, 3))

args = [FF, "-v", "error", "-y"]
for n in names:
    args += ["-ss", f"{starts[n]:.3f}", "-t", f"{a.dur:.3f}", "-i", clip(n)]


def lab(t, size):
    t = t.replace(":", "\\:").replace("'", "")
    return f"drawtext=fontfile='{FONT}':text='{t}':x=12:y=10:fontsize={size}:fontcolor=white:borderw=2:bordercolor=black@0.85"


fl = [f"[0:v]fps=60,scale=-2:1080,crop=1440:1080,{lab(LABEL.get(a.hero, a.hero), 34)}[h]"]
for i, n in enumerate(a.layers, 1):
    fl.append(f"[{i}:v]fps=60,scale=-2:360,crop=560:360,{lab(LABEL.get(n, n), 20)},pad=560:360[l{i}]")
cells = "".join(f"[l{i}]" for i in range(1, len(a.layers) + 1))
lay = "|".join(f"{(k % 2) * 560}_{(k // 2) * 360}" for k in range(len(a.layers)))
fl.append(f"{cells}xstack=inputs={len(a.layers)}:layout={lay}:fill=black[g]")
fl.append("[h][g]hstack=inputs=2,format=yuv420p[o]")
args += ["-filter_complex", ";".join(fl), "-map", "[o]", "-r", "60", "-c:v", "libx264", "-crf", "18", "-preset", "medium",
         "-pix_fmt", "yuv420p", "-movflags", "+faststart", a.out]
subprocess.run(args, check=True)
times = [0.35, 0.8, 1.1, 1.35, 1.6, 1.8, 2.0, 2.35, 2.5, 2.8, 3.3, 4.4]
sheet = os.path.splitext(a.out)[0] + "_sheet.jpg"
sel = "+".join(f"eq(n\\,{int(round(t * 60))})" for t in times)
subprocess.run([FF, "-v", "error", "-y", "-i", a.out, "-vf", f"select='{sel}',scale=1280:-2,tile=3x4", "-frames:v", "1", "-q:v", "3", sheet], check=True)
print(a.out); print(sheet)
