"""Daily-system UI icons (ARI, 2.12.2026, MAX: Retention milestone). Drawn procedurally - no credits, no Blender:
flat low-poly (faceted polygons, two-tone light/shade facets), the UiConfig palette (dark oak, gold trim, jewels),
a thick Ink outline so every icon reads at 48 px on a phone. Each is drawn at 1024 and box-filtered to 256 (clean
anti-aliased edges). Two variants per icon: <id>.png (the symbol on a transparent background) and <id>_medal.png
(on a round leather medallion with a gold rim, for places with no frame of their own).
Keys = DANA's quest ids (docs/concept/quest-pool-v2-brief.md: Short + Long) and the streak day (DailyConfig.Rewards).
Usage: python art/ui/icons/make_icons.py   (tools-lab venv: numpy + cv2)"""
import math
import os

import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..'))
OUT = os.path.join(ROOT, 'assets', 'ui', 'icons')
S = 1024                      # draw size; exported at 256
INK_W = 34                    # outline width at 1024 (~8.5 px at 256, ~1.6 px at 48)

# UiConfig.luau palette (RGB)
INK = (54, 34, 18); GOLD = (246, 202, 92); GOLD_D = (206, 160, 78); PARCH = (234, 216, 174)
RUBY = (170, 34, 44); RED = (226, 78, 66); EMER = (38, 140, 78); GREEN = (132, 222, 120)
SAPH = (44, 90, 176); AMETH = (124, 62, 168); OAK = (44, 32, 24); BRONZE = (120, 80, 42)
STEEL = (196, 204, 214); STEEL_D = (128, 138, 152); BONE = (236, 226, 200); BONE_D = (184, 170, 140)
WHITE = (250, 238, 212)


def shade(c, k):
    return tuple(int(max(0, min(255, v * k))) for v in c)


class Icon:
    def __init__(self):
        self.img = np.zeros((S, S, 4), np.uint8)

    def poly(self, pts, color, outline=True):
        p = np.array([[int(x), int(y)] for x, y in pts], np.int32)
        if outline:
            cv2.polylines(self.img, [p], True, (*INK[::-1], 255), INK_W, cv2.LINE_AA)
        cv2.fillPoly(self.img, [p], (*color[::-1], 255), cv2.LINE_AA)

    def faceted(self, pts, color, light_dir=(-1, -1)):
        """a convex polygon split into triangles from its centroid, each lit by its facing (flat low-poly look)"""
        self.poly(pts, color)
        cx = sum(x for x, _ in pts) / len(pts); cy = sum(y for _, y in pts) / len(pts)
        L = np.array(light_dir, float); L /= np.linalg.norm(L)
        for i in range(len(pts)):
            a, b = pts[i], pts[(i + 1) % len(pts)]
            n = np.array([(a[0] + b[0]) / 2 - cx, (a[1] + b[1]) / 2 - cy]); n /= (np.linalg.norm(n) + 1e-9)
            k = 0.82 + 0.30 * float(np.dot(n, L))
            self.poly([a, b, (cx, cy)], shade(color, k), outline=False)

    def circle(self, c, r, color, outline=True):
        if outline:
            cv2.circle(self.img, (int(c[0]), int(c[1])), int(r), (*INK[::-1], 255), INK_W, cv2.LINE_AA)
        cv2.circle(self.img, (int(c[0]), int(c[1])), int(r), (*color[::-1], 255), -1, cv2.LINE_AA)

    def gem(self, c, r, color):
        pts = [(c[0] + r * math.cos(a), c[1] + r * math.sin(a)) for a in [math.pi / 2 + k * math.pi / 3 for k in range(6)]]
        self.faceted(pts, color)
        self.poly([(c[0] - r * 0.35, c[1] - r * 0.45), (c[0] + r * 0.1, c[1] - r * 0.55), (c[0] - r * 0.1, c[1] - r * 0.1)],
                  shade(color, 1.6), outline=False)

    def badge(self, text, c=(740, 770), color=RUBY):
        """a jewel pill with a number, bottom right; width grows with the digits"""
        w = 230 + 140 * (len(text) - 1); h = 230                     # big enough to read at 48 px
        x0, y0 = c[0] - w // 2, c[1] - h // 2
        rr = h // 2
        pts = []
        for a in np.linspace(math.pi / 2, 3 * math.pi / 2, 10):
            pts.append((x0 + rr + rr * math.cos(a), y0 + rr - rr * math.sin(a)))
        for a in np.linspace(-math.pi / 2, math.pi / 2, 10):
            pts.append((x0 + w - rr + rr * math.cos(a), y0 + rr - rr * math.sin(a)))
        self.poly(pts, color)
        fs = 7.0 if len(text) < 3 else 6.2
        (tw, th), _ = cv2.getTextSize(text, cv2.FONT_HERSHEY_DUPLEX, fs, 22)
        org = (int(c[0] - tw / 2), int(c[1] + th / 2))
        cv2.putText(self.img, text, org, cv2.FONT_HERSHEY_DUPLEX, fs, (*INK[::-1], 255), 44, cv2.LINE_AA)
        cv2.putText(self.img, text, org, cv2.FONT_HERSHEY_DUPLEX, fs, (*WHITE[::-1], 255), 22, cv2.LINE_AA)

    def save(self, name):
        small = cv2.resize(self.img, (256, 256), interpolation=cv2.INTER_AREA)
        cv2.imwrite(os.path.join(OUT, name + '.png'), small)
        # medallion variant: leather disc + gold rim behind the symbol
        m = np.zeros((S, S, 4), np.uint8)
        cv2.circle(m, (S // 2, S // 2), 486, (*INK[::-1], 255), -1, cv2.LINE_AA)
        cv2.circle(m, (S // 2, S // 2), 470, (*GOLD_D[::-1], 255), -1, cv2.LINE_AA)
        cv2.circle(m, (S // 2, S // 2), 430, (*OAK[::-1], 255), -1, cv2.LINE_AA)
        sym = cv2.resize(self.img, (int(S * 0.80), int(S * 0.80)), interpolation=cv2.INTER_AREA)
        o = int(S * 0.10); a = sym[..., 3:4].astype(float) / 255
        m[o:o + sym.shape[0], o:o + sym.shape[1], :3] = (sym[..., :3] * a + m[o:o + sym.shape[0], o:o + sym.shape[1], :3] * (1 - a)).astype(np.uint8)
        cv2.imwrite(os.path.join(OUT, name + '_medal.png'), cv2.resize(m, (256, 256), interpolation=cv2.INTER_AREA))
        return small


# ------------------------------------------------------------------ motifs
def sword(ic, cx=470, cy=470, k=1.0):
    """a broadsword, point up-right"""
    ang = math.radians(-45); ca, sa = math.cos(ang), math.sin(ang)
    R = lambda x, y: (cx + (x * ca - y * sa) * k, cy + (x * sa + y * ca) * k)
    ic.poly([R(-52, 60), R(-40, -250), R(0, -340), R(40, -250), R(52, 60)], STEEL)  # blade (wide: reads at 48 px)
    ic.poly([R(0, -340), R(40, -250), R(52, 60), R(0, 60)], STEEL_D, outline=False)  # shaded half
    ic.poly([R(-140, 55), R(140, 55), R(140, 115), R(-140, 115)], GOLD)              # guard
    ic.poly([R(-34, 115), R(34, 115), R(34, 250), R(-34, 250)], BRONZE)              # grip
    ic.circle(R(0, 290), 58 * k, GOLD)                                               # pommel


def waves(ic):
    """three stacked chevron banners rising (waves of creatures beaten back)"""
    for i, y in enumerate((650, 470, 290)):
        col = (SAPH, shade(SAPH, 1.25), shade(SAPH, 1.5))[i]
        ic.faceted([(170, y + 90), (470, y - 60), (770, y + 90), (770, y + 190), (470, y + 40), (170, y + 190)], col)


def coins(ic, n=3, cx=470, base=720):
    for i in range(n):
        y = base - i * 105
        pts = [(cx - 240, y), (cx - 170, y - 70), (cx, y - 95), (cx + 170, y - 70), (cx + 240, y), (cx + 170, y + 70),
               (cx, y + 95), (cx - 170, y + 70)]
        ic.poly([(x, yy + 55) for x, yy in pts], GOLD_D)                               # coin edge
        ic.faceted(pts, GOLD)
    top = base - (n - 1) * 105
    ic.poly([(cx - 60, top - 20), (cx, top - 55), (cx + 60, top - 20), (cx, top + 15)], shade(GOLD, 1.25), outline=False)


def anvil_up(ic):
    ic.faceted([(180, 560), (720, 560), (640, 650), (260, 650)], STEEL_D)             # anvil top
    ic.poly([(330, 650), (570, 650), (600, 820), (300, 820)], shade(STEEL_D, 0.8))   # body
    ic.poly([(250, 820), (650, 820), (650, 880), (250, 880)], shade(STEEL_D, 0.7))
    ic.faceted([(560, 470), (700, 250), (840, 470), (760, 470), (760, 560), (640, 560), (640, 470)], GREEN)   # up arrow


def skull(ic, cx=470, cy=470, horns=True, col=BONE):
    if horns:
        for s in (-1, 1):
            ic.faceted([(cx + s * 150, cy - 120), (cx + s * 340, cy - 330), (cx + s * 300, cy - 110), (cx + s * 210, cy - 40)], shade(BONE_D, 0.75))
    ic.faceted([(cx - 230, cy - 60), (cx - 160, cy - 230), (cx, cy - 280), (cx + 160, cy - 230), (cx + 230, cy - 60),
                (cx + 170, cy + 110), (cx + 110, cy + 210), (cx - 110, cy + 210), (cx - 170, cy + 110)], col)
    for s in (-1, 1):
        ic.poly([(cx + s * 40, cy - 10), (cx + s * 150, cy - 50), (cx + s * 170, cy + 40), (cx + s * 70, cy + 70)], INK, outline=False)
    ic.poly([(cx, cy + 60), (cx + 35, cy + 130), (cx - 35, cy + 130)], INK, outline=False)
    for x in (-80, 0, 80):
        ic.poly([(cx + x - 22, cy + 160), (cx + x + 22, cy + 160), (cx + x + 22, cy + 230), (cx + x - 22, cy + 230)], INK, outline=False)


def flag(ic, col=RUBY):
    ic.poly([(250, 140), (300, 140), (300, 880), (250, 880)], BRONZE)                 # pole
    ic.circle((275, 130), 45, GOLD)
    ic.faceted([(300, 180), (780, 260), (640, 380), (780, 500), (300, 520)], col)
    ic.poly([(180, 860), (370, 860), (370, 910), (180, 910)], shade(BRONZE, 0.8))


def moon(ic):
    ic.circle((470, 470), 330, AMETH)
    cv2.circle(ic.img, (590, 380), 300, (0, 0, 0, 0), -1, cv2.LINE_AA)                # carve the crescent
    cv2.ellipse(ic.img, (470, 470), (330, 330), 0, 40, 270, (*INK[::-1], 255), INK_W, cv2.LINE_AA)
    ic.gem((360, 560), 70, shade(AMETH, 1.6))


def chest(ic, big=False):
    k = 1.15 if big else 1.0
    cx, cy = 470, 520
    P = lambda x, y: (cx + x * k, cy + y * k)
    ic.faceted([P(-320, -40), P(-260, -230), P(0, -280), P(260, -230), P(320, -40)], BRONZE)     # lid
    ic.poly([P(-320, -40), P(320, -40), P(300, 260), P(-300, 260)], shade(BRONZE, 0.85))          # body
    for x in (-200, 160):
        ic.poly([P(x, -260), P(x + 40, -262), P(x + 40, 260), P(x, 260)], GOLD, outline=False)  # bands
    ic.poly([P(-320, -40), P(320, -40), P(320, 10), P(-320, 10)], GOLD)
    ic.gem(P(0, 60), 70 * k, SAPH if big else EMER)
    if big:
        for a in range(8):                                                             # reward glow rays
            t = math.radians(a * 45 + 22.5)
            ic.poly([(cx + 400 * math.cos(t - 0.06), cy - 60 + 400 * math.sin(t - 0.06)),
                     (cx + 470 * math.cos(t), cy - 60 + 470 * math.sin(t)),
                     (cx + 400 * math.cos(t + 0.06), cy - 60 + 400 * math.sin(t + 0.06))], GOLD, outline=False)


# ------------------------------------------------------------------ the set
ICONS = {}


def make(name, fn):
    ic = Icon(); fn(ic); ICONS[name] = ic.save(name)


SHORT = {
    'quest_kill10': lambda ic: (sword(ic), ic.badge('10')),
    'quest_kill15': lambda ic: (sword(ic), ic.badge('15')),
    'quest_waves3': lambda ic: (waves(ic), ic.badge('3', color=SAPH)),
    'quest_waves4': lambda ic: (waves(ic), ic.badge('4', color=SAPH)),
    'quest_upgrade1': lambda ic: anvil_up(ic),
    'quest_coins100': lambda ic: (coins(ic, 3), ic.badge('100', c=(660, 800), color=EMER)),
}
LONG = {
    'quest_kill40': lambda ic: (sword(ic), ic.badge('40')),
    'quest_kill100': lambda ic: (sword(ic), ic.badge('100', c=(660, 800))),
    'quest_waves10': lambda ic: (waves(ic), ic.badge('10', color=SAPH)),
    'quest_boss1': lambda ic: skull(ic),
    'quest_win1': lambda ic: (flag(ic, RUBY), ic.badge('1', color=EMER)),
    'quest_stage2': lambda ic: (flag(ic, SAPH), ic.badge('2', color=EMER)),
    'quest_coins300': lambda ic: (coins(ic, 4), ic.badge('300', c=(660, 800), color=EMER)),
    'quest_nightmare1': lambda ic: (moon(ic), skull(ic, cx=560, cy=600, horns=False, col=BONE)) if False else moon_skull(ic),
}


def moon_skull(ic):
    moon(ic)
    ic.badge('1', color=AMETH)


STREAK = {}
for d in range(1, 7):
    STREAK['streak_day%d' % d] = (lambda n: (lambda ic: (coins(ic, min(1 + (n - 1) // 2, 3) + 0), ic.badge(str(n), color=EMER))))(d)
STREAK['streak_day7'] = lambda ic: (chest(ic, big=True), ic.badge('7', color=RUBY))

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for group in (SHORT, LONG, STREAK):
        for n, fn in group.items():
            make(n, fn)
    # preview: every icon at 256 and at 48 px (the phone size), on the panel colour
    names = list(ICONS)
    cols = 7; rows = (len(names) + cols - 1) // cols
    sheet = np.full((rows * (256 + 70), cols * 256, 3), OAK[::-1], np.uint8)
    for i, n in enumerate(names):
        r, c = divmod(i, cols); y, x = r * (256 + 70), c * 256
        im = ICONS[n]; a = im[..., 3:4].astype(float) / 255
        sheet[y:y + 256, x:x + 256] = (im[..., :3] * a + sheet[y:y + 256, x:x + 256] * (1 - a)).astype(np.uint8)
        s48 = cv2.resize(im, (48, 48), interpolation=cv2.INTER_AREA); a48 = s48[..., 3:4].astype(float) / 255
        sheet[y + 262:y + 310, x + 104:x + 152] = (s48[..., :3] * a48 + sheet[y + 262:y + 310, x + 104:x + 152] * (1 - a48)).astype(np.uint8)
        cv2.putText(sheet, n.replace('quest_', '').replace('streak_', ''), (x + 6, y + 318), cv2.FONT_HERSHEY_SIMPLEX, 0.45, WHITE[::-1], 1, cv2.LINE_AA)
    cv2.imwrite(os.path.join(HERE, 'preview_sheet.jpg'), sheet, [cv2.IMWRITE_JPEG_QUALITY, 90])
    # what a phone shows: each icon at 48 px, enlarged 3x with nearest-neighbour so the real pixels are visible
    z = np.full((rows * 160, cols * 160, 3), OAK[::-1], np.uint8)
    for i, n in enumerate(names):
        r, c = divmod(i, cols); im = cv2.resize(ICONS[n], (48, 48), interpolation=cv2.INTER_AREA)
        a48 = im[..., 3:4].astype(float) / 255
        tile = (im[..., :3] * a48 + np.full((48, 48, 3), OAK[::-1]) * (1 - a48)).astype(np.uint8)
        z[r * 160 + 8:r * 160 + 152, c * 160 + 8:c * 160 + 152] = cv2.resize(tile, (144, 144), interpolation=cv2.INTER_NEAREST)
    cv2.imwrite(os.path.join(HERE, 'preview_48px_x3.png'), z)
    print('wrote', len(ICONS), 'icons x 2 variants to', OUT)
