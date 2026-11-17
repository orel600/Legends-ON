# Poses sheet from art/char/<role>/renders/rig/ -> art/char/<role>/renders/<role>_rig_poses.png
import os
import sys
from PIL import Image, ImageDraw, ImageFont
role = sys.argv[1]; titles = sys.argv[2:6] if len(sys.argv) > 5 else None
f = ImageFont.truetype('arialbd.ttf', 22)
D = f'art/char/{role}/renders/rig/'
rows = list(zip(('rest', 'arms_up', 'stride', 'windup'), titles or ('REST (A-pose, R15 bones)', 'ARMS UP', 'STRIDE', 'ATTACK WIND-UP')))
s = Image.new('RGB', (2000, 40 + 660 * 4), (30, 30, 34)); d = ImageDraw.Draw(s)
for j, (p, t) in enumerate(rows):
    d.text((10, 8 + j * 660), f'{role.upper()}  {t}', fill=(255, 220, 80), font=f)
    for i, v in enumerate(('front', 'q34', 'side')):
        s.paste(Image.open(f'{D}{p}_{v}.png').convert('RGB'), (i * 500, 40 + j * 660))
    cl = f'{D}{p}_close.png'
    if os.path.exists(cl):
        s.paste(Image.open(cl).convert('RGB'), (1500, 40 + j * 660))
s.resize((1500, int((40 + 660 * 4) * 0.75))).save(f'art/char/{role}/renders/{role}_rig_poses.png')
