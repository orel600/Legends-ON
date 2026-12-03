"""Packs the WN1 frames (wn1/cut*/NNN.png from render_wn1.js) into 3x5 sprite sheets + mirrored copies.
Crop and cell sizes must match WarriorFlipbookConfig (SizePx 1184x706, cells 341x203)."""
from PIL import Image, ImageOps

X0, Y0, X1, Y1 = 96, 94, 1280, 800
CW, CH, COLS, ROWS = 341, 203, 3, 5
for c in range(3):
    for mir in (0, 1):
        sheet = Image.new("RGBA", (CW * COLS, CH * ROWS), (0, 0, 0, 0))
        for f in range(13):
            im = Image.open("wn1/cut%d/%03d.png" % (c, f)).crop((X0, Y0, X1, Y1)).resize((CW, CH), Image.LANCZOS)
            if mir:
                im = ImageOps.mirror(im)
            sheet.alpha_composite(im, ((f % COLS) * CW, (f // COLS) * CH))
        sheet.save("WN1_cut%d%s.png" % (c, "_mirror" if mir else ""), optimize=True)
