"""ClaudeV2 grade maps (ARI 12-05; grades-visual-ladder.md + the picked preview B, decisions by MAX 12-05):
growth is piece count + finish, the hero size stays. One palette layout (claude_v2.py), three finishes:
  Uncommon / Rare : Set_ClaudeV2_palette.png, no emissive (the seams read as painted #C06BFF lines)
  Epic (Elite)    : Set_ClaudeV2_palette.png + Mask_Seams (cell 0, the #C06BFF lines)
  Legendary       : Set_ClaudeV2_palette_gold.png (the gunmetal trims / edges cell -> gold, as in preview B) +
                    Mask_Full (lines + the cyan core rune; the red runes stay solid, never in a mask)
python grade_maps.py <armor_claude_v2 dir>"""
import os
import sys

import cv2
import numpy as np

d = sys.argv[1]
PAL = [('glow', '#C06BFF'), ('shell', '#141018'), ('steel', '#26232E'), ('mid', '#3A2266'), ('red', '#B0122A'),
       ('deep', '#221838'), ('cyan', '#4DE8FF')]                     # = claude_v2.py PAL (same order)
GOLD = '#C9A24A'                                                    # Legendary trim gold (preview B)
N = len(PAL)


def bgr(hx):
    return [int(hx[i:i + 2], 16) for i in (5, 3, 1)]


def strip(cols):
    img = np.zeros((8, 8 * N, 3), np.uint8)
    for i, c in enumerate(cols):
        img[:, i * 8:(i + 1) * 8] = c
    return img


base = [bgr(h) for _, h in PAL]
gold = list(base); gold[2] = bgr(GOLD)
cv2.imwrite(os.path.join(d, 'Set_ClaudeV2_palette_gold.png'), strip(gold))
W, K = [255, 255, 255], [0, 0, 0]
cv2.imwrite(os.path.join(d, 'Set_ClaudeV2_Mask_Seams.png'), strip([W if n == 'glow' else K for n, _ in PAL]))
cv2.imwrite(os.path.join(d, 'Set_ClaudeV2_Mask_Full.png'), strip([W if n in ('glow', 'cyan') else K for n, _ in PAL]))
print('wrote palette_gold, Mask_Seams, Mask_Full in', d)
