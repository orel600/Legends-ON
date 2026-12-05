"""Hand-placed eyes on the Benchmark A face island (ARI 5.12; README 'Known limits': the Tripo face has shadow slits).
python paint_eyes.py <face.json> <color_in.png> <color_out.png> [preview.png] [eye_z eye_x]
face.json comes from face_island.py. The face's front faces give a local map (x, z) -> uv (least squares), so each
eye is drawn where the 3D eye point lands, oriented and scaled with the island: white, iris, pupil, a highlight and
a dark upper lid line, about 14 x 8 px per eye on the 1024 map (the 6 px minimum with room)."""
import json
import sys

import cv2
import numpy as np

face_json, src, dst = sys.argv[1:4]
prev = sys.argv[4] if len(sys.argv) > 4 else None
EZ = float(sys.argv[5]) if len(sys.argv) > 5 else 1.425      # eye height (Blender units, body 1.54 tall)
EX = float(sys.argv[6]) if len(sys.argv) > 6 else 0.036      # half the distance between the eyes
ZLO, ZHI = (float(sys.argv[7]), float(sys.argv[8])) if len(sys.argv) > 8 else (1.33, 1.50)   # the face's height band
d = json.load(open(face_json))
img = cv2.imread(src, cv2.IMREAD_UNCHANGED); h, w = img.shape[:2]
# the face island only: front faces of the face area, within 120 px of their median (the head's other islands drop out)
F = [f for f in d['faces'] if f['n'][1] < -0.5 and abs(f['c'][0]) < 0.09 and ZLO < f['c'][2] < ZHI]
_px = np.array([[f['uv'][0] * w, (1 - f['uv'][1]) * h] for f in F]); _med = np.median(_px, 0)
F = [f for f, p in zip(F, _px) if np.abs(p - _med).max() < 120]


def fit(near):
    """uv = A @ (x, z) + b over the front faces near a point"""
    X = np.array([[f['c'][0], f['c'][2], 1.0] for f in near]); U = np.array([f['uv'] for f in near])
    sol, *_ = np.linalg.lstsq(X, U, rcond=None); return sol           # 3 x 2


def to_px(uv):
    return np.array([uv[0] * w, (1 - uv[1]) * h])


out = img.copy()
for sx in (-1, 1):
    p = np.array([sx * EX, EZ])
    near = sorted(F, key=lambda f: (f['c'][0] - p[0]) ** 2 + (f['c'][2] - p[1]) ** 2)[:14]
    S = fit(near)
    c = to_px(np.array([p[0], p[1], 1.0]) @ S)
    ax = to_px(np.array([p[0] + 0.01, p[1], 1.0]) @ S) - c            # pixels per 1 cm sideways
    az = to_px(np.array([p[0], p[1] + 0.01, 1.0]) @ S) - c            # pixels per 1 cm up
    ang = float(np.degrees(np.arctan2(ax[1], ax[0])))
    sx_px = np.linalg.norm(ax); sz_px = np.linalg.norm(az)
    ew, eh = max(7.0, 1.5 * sx_px), max(4.0, 0.85 * sz_px)            # half sizes: ~3 cm wide, ~1.7 cm tall
    cc = tuple(int(round(v)) for v in c)
    cv2.ellipse(out, cc, (int(ew), int(eh)), ang, 0, 360, (225, 228, 232, 255), -1, cv2.LINE_AA)        # white
    ir = int(max(3.0, eh * 0.95))
    iris_c = (int(round(c[0] - sx * 0.12 * ax[0])), int(round(c[1] - sx * 0.12 * ax[1])))
    cv2.circle(out, iris_c, ir, (150, 105, 40, 255), -1, cv2.LINE_AA)                                 # iris (BGR)
    cv2.circle(out, iris_c, max(2, int(ir * 0.5)), (18, 14, 12, 255), -1, cv2.LINE_AA)                # pupil
    hl = (iris_c[0] - max(1, ir // 3), iris_c[1] - max(1, ir // 3))
    cv2.circle(out, hl, max(1, ir // 4), (255, 255, 255, 255), -1, cv2.LINE_AA)                       # highlight
    cv2.ellipse(out, cc, (int(ew) + 1, int(eh) + 1), ang, 190, 350, (25, 22, 30, 255), 2, cv2.LINE_AA)  # upper lid
    print('eye', 'R' if sx > 0 else 'L', 'px', cc, 'half size %.1f x %.1f' % (ew, eh), 'angle %.0f' % ang)
cv2.imwrite(dst, out)
if prev:
    us = np.array([to_px(f['uv']) for f in F]); x0, y0 = us.min(0).astype(int) - 10; x1, y1 = us.max(0).astype(int) + 10
    x0, y0 = max(0, x0), max(0, y0)
    crop_a = img[y0:y1, x0:x1, :3]; crop_b = out[y0:y1, x0:x1, :3]
    k = max(1, 400 // max(1, crop_a.shape[0]))
    cv2.imwrite(prev, cv2.resize(np.hstack([crop_a, crop_b]), None, fx=k, fy=k, interpolation=cv2.INTER_NEAREST))
