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
INK_W = 44                    # outline width at 1024 (~1 px at 24): separates facets; the bright fill carries the silhouette on dark oak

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

    def save(self, name, medal=True):
        small = cv2.resize(self.img, (256, 256), interpolation=cv2.INTER_AREA)
        cv2.imwrite(os.path.join(OUT, name + '.png'), small)
        if not medal:
            return small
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


def coins(ic, n=3, cx=470, base=720, k=1.0):
    for i in range(n):
        y = base - i * 105 * k
        pts = [(cx + dx * k, y + dy * k) for dx, dy in ((-240, 0), (-170, -70), (0, -95), (170, -70), (240, 0), (170, 70), (0, 95), (-170, 70))]
        ic.poly([(x, yy + 55 * k) for x, yy in pts], GOLD_D)                           # coin edge
        ic.faceted(pts, GOLD)
    top = base - (n - 1) * 105 * k
    ic.poly([(cx - 60 * k, top - 20 * k), (cx, top - 55 * k), (cx + 60 * k, top - 20 * k), (cx, top + 15 * k)], shade(GOLD, 1.25), outline=False)
    return top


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
    for s in (-1, 1):                                 # big eye sockets: they are what reads as "skull" at 15 px
        ic.poly([(cx + s * 25, cy - 30), (cx + s * 175, cy - 80), (cx + s * 195, cy + 50), (cx + s * 60, cy + 90)], INK, outline=False)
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


# ------------------------------------------------------------------ the set (v2, BOB 2.12: measured slots)
# Quest rows (QuestTracker): a 24 x 24 px slot, keyed by quest KIND (ids carry re-tunable numbers).
# Streak tiles (DailyCard): a 32 x 32 px slot, keyed by day 1..7; day 7 stands out by design, not size.
# Transparent, ScaleType Fit, NO text (the rows and tiles carry their own labels), one silhouette + one accent
# each, bright on the dark-oak panel (44, 32, 24).
ICONS = {}


def make(name, fn):
    ic = Icon(); fn(ic); ICONS[name] = ic.save(name, medal=False)


def hammer(ic):
    """Upgrade: a forge hammer, head up-right (one silhouette; the steel head is the read)"""
    ang = math.radians(-40); ca, sa = math.cos(ang), math.sin(ang); cx, cy = 470, 520
    R = lambda x, y: (cx + x * ca - y * sa, cy + x * sa + y * ca)
    ic.poly([R(-45, -120), R(45, -120), R(45, 380), R(-45, 380)], BRONZE)                  # handle
    ic.faceted([R(-250, -330), R(250, -330), R(250, -110), R(-250, -110)], STEEL)          # head
    ic.poly([R(-250, -330), R(250, -330), R(250, -270), R(-250, -270)], shade(STEEL, 1.15), outline=False)


def big_sword(ic):
    """thick pass for 15 px (BOB 2.12: UI scale floors at 0.64): a wide blade, a broad guard"""
    ang = math.radians(-45); ca, sa = math.cos(ang), math.sin(ang); cx, cy = 520, 520; k = 1.45
    R = lambda x, y: (cx + (x * ca - y * sa) * k, cy + (x * sa + y * ca) * k)
    ic.poly([R(-80, 60), R(-70, -230), R(0, -330), R(70, -230), R(80, 60)], STEEL)
    ic.poly([R(0, -330), R(70, -230), R(80, 60), R(0, 60)], STEEL_D, outline=False)
    ic.poly([R(-170, 50), R(170, 50), R(170, 130), R(-170, 130)], GOLD)
    ic.poly([R(-45, 130), R(45, 130), R(45, 250), R(-45, 250)], BRONZE)
    ic.circle(R(0, 285), 70 * k, GOLD)


def chevrons2(ic):
    """WaveCleared: two bold rising chevrons (fewer, thicker bars survive 24 px)"""
    for i, y in enumerate((640, 330)):                # thick pass: fatter bars, a clear gap between them
        col = (SAPH, shade(SAPH, 1.45))[i]
        ic.faceted([(110, y + 110), (512, y - 120), (914, y + 110), (914, y + 300), (512, y + 80), (110, y + 300)], col)


def big_skull(ic):
    skull(ic, cx=512, cy=560)


def big_flag(ic):
    ic.poly([(230, 110), (300, 110), (300, 900), (230, 900)], BRONZE)
    ic.circle((265, 100), 60, GOLD)
    ic.faceted([(300, 150), (880, 250), (700, 400), (880, 560), (300, 600)], RUBY)


def big_coins(ic, n=3):
    """a coin stack scaled to fill the frame and centred vertically (24 / 32 px slots have no room to waste)"""
    k = 1.55; h = (n - 1) * 105 * k
    return coins(ic, n, cx=512, base=512 + h / 2 + 10, k=k)


def streak(n):
    def f(ic):
        if n == 7:
            chest(ic, big=True)
        else:
            top = big_coins(ic, (1, 1, 2, 2, 3, 3)[n - 1])
            if n % 2 == 0:                                   # even days: a gem set ON the top coin (2/4/6 > 1/3/5)
                ic.gem((512, top - 40), 105, EMER)
    return f


KINDS = {'quest_Kill': big_sword, 'quest_WaveCleared': chevrons2, 'quest_BossKill': big_skull,
         'quest_StageWon': big_flag, 'quest_Upgrade': hammer, 'quest_CoinsEarned': big_coins}
STREAK = {'streak_day%d' % d: streak(d) for d in range(1, 8)}

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for group in (KINDS, STREAK):
        for n, fn in group.items():
            make(n, fn)
    # day 7's wider tile (MAX 2.12: ~1.5x): a 3:2 variant - the chest centred, a coin stack each side - so ScaleType
    # Fit fills ~48 x 32 px instead of leaving the sides empty
    side = Icon(); big_coins(side, 2)
    c7 = Icon(); chest(c7, big=True)
    wide = np.zeros((S, S * 3 // 2, 4), np.uint8)
    def paste(dst, src, x0, scale):
        sm = cv2.resize(src, (int(S * scale), int(S * scale)), interpolation=cv2.INTER_AREA)
        y0 = (S - sm.shape[0]) // 2 + int(S * 0.08 * (1 - scale) / 0.4); h, w = sm.shape[:2]
        a_ = sm[..., 3:4].astype(float) / 255; reg = dst[y0:y0 + h, x0:x0 + w]
        reg[..., :3] = (sm[..., :3] * a_ + reg[..., :3] * (1 - a_)).astype(np.uint8); reg[..., 3] = np.maximum(reg[..., 3], sm[..., 3])
    paste(wide, side.img, 0, 0.52); paste(wide, side.img, S * 3 // 2 - int(S * 0.52), 0.52); paste(wide, c7.img, S // 4, 1.0)
    ICONS['streak_day7_wide'] = cv2.resize(wide, (384, 256), interpolation=cv2.INTER_AREA)
    cv2.imwrite(os.path.join(OUT, 'streak_day7_wide.png'), ICONS['streak_day7_wide'])
    # what the phone shows: kinds at 24 px, streak days at 32 px, on the dark-oak panel, enlarged 5x (nearest)
    def tile(im, px):
        a = cv2.resize(im, (px, px), interpolation=cv2.INTER_AREA); al = a[..., 3:4].astype(float) / 255
        return (a[..., :3] * al + np.full((px, px, 3), OAK[::-1]) * (1 - al)).astype(np.uint8)
    Z = 5
    rows = [(list(KINDS), 24), (list(STREAK), 32)]
    W = max(len(r) for r, _ in rows) * (32 * Z + 20)
    sheet = np.full((sum(px * Z + 50 for _, px in rows) + 32 * Z + 340, W, 3), OAK[::-1], np.uint8)
    y = 10
    for names, px in rows:
        for i, n in enumerate(names):
            t = cv2.resize(tile(ICONS[n], px), (px * Z, px * Z), interpolation=cv2.INTER_NEAREST)
            x = i * (32 * Z + 20) + 10; sheet[y:y + px * Z, x:x + px * Z] = t
            cv2.putText(sheet, '%s @%dpx' % (n.split('_', 1)[1], px), (x, y + px * Z + 22), cv2.FONT_HERSHEY_SIMPLEX, 0.5, WHITE[::-1], 1, cv2.LINE_AA)
        y += px * Z + 50
    wt = ICONS['streak_day7_wide']; w48 = cv2.resize(wt, (48, 32), interpolation=cv2.INTER_AREA); al = w48[..., 3:4].astype(float) / 255
    w48 = (w48[..., :3] * al + np.full((32, 48, 3), OAK[::-1]) * (1 - al)).astype(np.uint8)
    sheet[y:y + 32 * Z, 10:10 + 48 * Z] = cv2.resize(w48, (48 * Z, 32 * Z), interpolation=cv2.INTER_NEAREST)
    cv2.putText(sheet, 'day7_wide @48x32px', (10, y + 32 * Z + 22), cv2.FONT_HERSHEY_SIMPLEX, 0.5, WHITE[::-1], 1, cv2.LINE_AA)
    y += 32 * Z + 40
    for i, n in enumerate(list(KINDS) + list(STREAK)):           # and the 256 masters, small row
        im = ICONS[n]; t = cv2.resize(tile(im, 64), (64, 64)); x = 10 + i * 70
        if x + 64 < W:
            sheet[y:y + 64, x:x + 64] = t
    cv2.imwrite(os.path.join(HERE, 'preview_phone_sizes_x5.png'), sheet)
    print('wrote', len(ICONS), 'icons to', OUT)
