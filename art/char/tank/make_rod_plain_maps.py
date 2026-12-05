# Plain dark rod-head maps for Common / Uncommon (ARI 12-05; MAX G0 decision, picks preview B: the checker appears
# from Rare). Same quadrant layout as make_tank_look_maps.py, so the same rod mesh: the purple quadrant (the head's
# checker faces) turns the black of the other head faces, and nothing glows. Rare and up keep tank_rod_color.png /
# tank_rod_emissive_mask.png (the black/purple checker, Orel's pick 16.11).
# python art/char/tank/make_rod_plain_maps.py  ->  assets/char/tank/look/tank_rod_color_plain.png, tank_rod_emissive_mask_plain.png
import os

import cv2
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
OUT = os.path.join(ROOT, 'assets', 'char', 'tank', 'look')
S = 256
img = np.zeros((S, S, 3), np.uint8)
IRON, BLACK = (0x44, 0x3A, 0x3A), (0x10, 0x0B, 0x0C)          # BGR of #3A3A44 / #0C0B10
img[:S // 2, :S // 2] = IRON                                   # top-left: shaft, studs
img[:S // 2, S // 2:] = BLACK                                  # top-right: grip, bands
img[S // 2:, :S // 2] = BLACK                                  # bottom-left: was the purple head faces
img[S // 2:, S // 2:] = BLACK
cv2.imwrite(os.path.join(OUT, 'tank_rod_color_plain.png'), img)
cv2.imwrite(os.path.join(OUT, 'tank_rod_emissive_mask_plain.png'), np.zeros((S, S, 3), np.uint8))
print('wrote tank_rod_color_plain.png, tank_rod_emissive_mask_plain.png in', OUT)
