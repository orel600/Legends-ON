"""ClaudeV2 grade maps (ARI 12-05; grades-visual-ladder.md + the picked preview B; MAX/DANA 12-05 gold fix):
growth is piece count + finish, the hero size stays. One 8-cell palette layout (claude_v2.py), finishes:
  Uncommon / Rare : Set_ClaudeV2_palette.png, no emissive (seams read as painted #C06BFF lines)
  Epic (Elite)    : Set_ClaudeV2_palette.png + Mask_Seams (cell 0, the #C06BFF lines)
  Legendary       : Set_ClaudeV2_palette_gold.png (ONLY cell 7 changes: thin rim faces on the forearms, the
                    chest-plate edge and the helmet band turn #B8862E; gunmetal in the other palette) + Mask_Full
                    (lines + the cyan core rune; the red runes stay solid)
Also MetalnessMap / RoughnessMap strips for every finish (shell 0.7 / 0.4 as in the spec; gold 1.0 / 0.35 in the
gold variant). python grade_maps.py <armor_claude_v2 dir>"""
import os
import sys

import cv2
import numpy as np

d = sys.argv[1]
PAL = [('glow', '#C06BFF'), ('shell', '#141018'), ('steel', '#26232E'), ('mid', '#3A2266'), ('red', '#B0122A'),
       ('deep', '#221838'), ('cyan', '#4DE8FF')]                               # = claude_v2.py PAL (same order)
if os.environ.get('GOLD_CELL') == '1':
    PAL.append(('gold', '#26232E'))      # the prepared 8-cell layout (thin gold lines, needs a full mesh re-upload)
GOLD = '#B8862E'
# the uploaded 7-cell layout has no thin cell for gold: the Legendary swap darkens the gunmetal trims to a dark,
# desaturated bronze instead (QUINN AFTER: v1 #C9A24A bands were the brightest shapes on the hero)
BRONZE = '#5A4A26'
SHELL_GOLD = '#2A2014'
METAL = {'glow': 0.0, 'shell': 0.7, 'steel': 0.8, 'mid': 0.1, 'red': 0.2, 'deep': 0.3, 'cyan': 0.0, 'gold': 0.8}
ROUGH = {'glow': 0.5, 'shell': 0.4, 'steel': 0.35, 'mid': 0.8, 'red': 0.5, 'deep': 0.6, 'cyan': 0.5, 'gold': 0.35}
N = len(PAL)


def bgr(hx):
    return [int(hx[i:i + 2], 16) for i in (5, 3, 1)]


def strip(cols):
    img = np.zeros((8, 8 * N, 3), np.uint8)
    for i, c in enumerate(cols):
        img[:, i * 8:(i + 1) * 8] = c
    return img


def grey(vals):
    return strip([[int(round(v * 255))] * 3 for v in vals])


base = [bgr(h) for _, h in PAL]
cv2.imwrite(os.path.join(d, 'Set_ClaudeV2_palette.png'), strip(base))
gold = list(base)
if len(PAL) == 8:
    gold[7] = bgr(GOLD)
    gold[1] = bgr(SHELL_GOLD)      # MAX G0 12-05 (preview B): the shell takes a soft warm dark-bronze tint
else:
    gold[2] = bgr(BRONZE)
cv2.imwrite(os.path.join(d, 'Set_ClaudeV2_palette_gold.png'), strip(gold))
W, K = [255, 255, 255], [0, 0, 0]
cv2.imwrite(os.path.join(d, 'Set_ClaudeV2_Mask_Seams.png'), strip([W if n == 'glow' else K for n, _ in PAL]))
cv2.imwrite(os.path.join(d, 'Set_ClaudeV2_Mask_Full.png'), strip([W if n in ('glow', 'cyan') else K for n, _ in PAL]))
cv2.imwrite(os.path.join(d, 'Set_ClaudeV2_emissive_mask.png'), strip([W if n in ('glow', 'cyan') else K for n, _ in PAL]))
cv2.imwrite(os.path.join(d, 'Set_ClaudeV2_metalness.png'), grey([METAL[n] for n, _ in PAL]))
cv2.imwrite(os.path.join(d, 'Set_ClaudeV2_roughness.png'), grey([ROUGH[n] for n, _ in PAL]))
mg = dict(METAL, gold=1.0) if len(PAL) == 8 else dict(METAL, steel=0.95)
cv2.imwrite(os.path.join(d, 'Set_ClaudeV2_metalness_gold.png'), grey([mg[n] for n, _ in PAL]))
print('wrote palette, palette_gold, Mask_Seams, Mask_Full, emissive_mask, metalness(+gold), roughness in', d)
