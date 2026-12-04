"""Side-by-side video of one sample clip: today's natural pass vs the plan-d re-time (ARI, 4.12.2026).
Usage: python compare_video.py <dump.json> <Class> <ID> <server windup s> <out.mp4>
Stick figures from the exact rigs the clips are exported from, a 3/4 view, the root path applied (blinks move),
a timeline with the Windup / Hit markers; played twice at real speed, then once at half speed."""
import math
import os
import subprocess
import sys
import tempfile

import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sample_to_r15 as S  # noqa: E402

W, H, FPS = 640, 560, 30
YAW, ELEV, SC = math.radians(-35), math.radians(14), 62


def proj(p):
    x, y, z = p
    c, s = math.cos(YAW), math.sin(YAW); x, z = c * x + s * z, -s * x + c * z
    ce, se = math.cos(ELEV), math.sin(ELEV); y, z = ce * y + se * z, -se * y + ce * z
    return int(W / 2 + x * SC), int(H - 150 - y * SC)


def draw(img, rig, trk, hide):
    off = S.V(trk[0], 0, trk[1])                              # Roblox start frame (x right, -z forward)
    for gx in range(-6, 7):                                   # floor grid around the start
        cv2.line(img, proj((gx, 0, -6)), proj((gx, 0, 6)), (205, 205, 205), 1)
        cv2.line(img, proj((-6, 0, gx)), proj((6, 0, gx)), (205, 205, 205), 1)
    if hide:
        cv2.putText(img, 'hidden', proj(off + S.V(0, 2.5, 0)), cv2.FONT_HERSHEY_SIMPLEX, 0.6, (120, 120, 120), 1)
        return
    P = {b: S.M @ rig.P[b] + off for b in S.ORDER}; Wr = {b: S.M @ rig.W[b] @ S.M for b in S.ORDER}
    for b in S.ORDER:
        col = (200, 90, 40) if 'Left' in b else ((40, 60, 200) if 'Right' in b else (40, 40, 40))
        if S.PARENT[b]:
            cv2.line(img, proj(P[S.PARENT[b]]), proj(P[b]), col, 5)
        if b in S.TIPS:
            cv2.line(img, proj(P[b]), proj(P[b] + Wr[b] @ (S.TIPS[b] - S.JOINT[b])), col, 5)
    cv2.circle(img, proj(P['Head'] + Wr['Head'] @ S.V(0, 0.5, 0)), 17, (40, 40, 40), 3)
    for f in ('LeftFoot', 'RightFoot'):
        g = P[f].copy(); g[1] = 0
        cv2.circle(img, proj(g), 4, (120, 120, 120), -1)


def panel(b, t, title, sub):
    img = np.full((H, W, 3), 238, np.uint8)
    i = min(b['n'] - 1, round(t * 60))
    draw(img, b['rigs'][i], b['track'][i][1:3], b['track'][i][3])
    cv2.putText(img, title, (14, 30), cv2.FONT_HERSHEY_SIMPLEX, 0.75, (20, 20, 20), 2)
    cv2.putText(img, sub, (14, 56), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (60, 60, 60), 1)
    # timeline
    x0, x1, y = 20, W - 20, H - 40; L = b['L']
    cv2.line(img, (x0, y), (x1, y), (150, 150, 150), 2)
    for w in b['wind']:
        x = int(x0 + (x1 - x0) * w / L); cv2.line(img, (x, y - 10), (x, y + 10), (0, 150, 220), 2)
    for h in b['hits']:
        x = int(x0 + (x1 - x0) * h / L); cv2.line(img, (x, y - 14), (x, y + 14), (0, 0, 220), 3)
    x = int(x0 + (x1 - x0) * min(t, L) / L); cv2.circle(img, (x, y), 7, (30, 30, 30), -1)
    cv2.putText(img, '%.2f s' % t, (x0, y + 32), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (40, 40, 40), 1)
    cv2.putText(img, 'Windup', (x1 - 190, y + 32), cv2.FONT_HERSHEY_SIMPLEX, 0.45, (0, 150, 220), 1)
    cv2.putText(img, 'Hit', (x1 - 110, y + 32), cv2.FONT_HERSHEY_SIMPLEX, 0.45, (0, 0, 220), 1)
    if any(0 <= t - h < 0.2 for h in b['hits']):
        cv2.putText(img, 'HIT', (W // 2 - 40, 110), cv2.FONT_HERSHEY_SIMPLEX, 1.4, (0, 0, 230), 4)
    return img


def main():
    dump = S.json.load(open(sys.argv[1], encoding='utf-8')); cls, mid, w, out = sys.argv[2], sys.argv[3], float(sys.argv[4]), sys.argv[5]
    mv = dump['moves'][mid]
    a = S.build(mv, cls); b = S.build(mv, cls, retime=w)
    ta = 'Today (natural pass)'; tb = 'Re-timed (plan d)'
    sa = 'Hit %.2f s after the press' % a['hits'][0]; sb = 'Hit %.2f s = server windup, slower after' % b['hits'][0]
    L = max(a['L'], b['L']) + 0.4
    tmp = tempfile.mkdtemp(); raw = os.path.join(tmp, 'raw.avi')
    vw = cv2.VideoWriter(raw, cv2.VideoWriter_fourcc(*'MJPG'), FPS, (2 * W, H + 40))
    for speed, label in ((1.0, 'real speed'), (1.0, 'real speed'), (0.5, 'half speed')):
        for k in range(int(L / speed * FPS)):
            t = k / FPS * speed
            row = np.hstack([panel(a, t, ta, sa), panel(b, t, tb, sb)])
            band = np.full((40, 2 * W, 3), 30, np.uint8)
            cv2.putText(band, '%s %s   |   %s' % (cls, mid, label), (14, 27), cv2.FONT_HERSHEY_SIMPLEX, 0.7, (240, 240, 240), 2)
            vw.write(np.vstack([band, row]))
    vw.release()
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', raw, '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '20', out], check=True)
    print('wrote', out, 'today hits', a['hits'], 'windups', a['wind'], '| retimed hits', b['hits'], 'windups', b['wind'], 'L', round(b['L'], 2))


if __name__ == '__main__':
    main()
