# Pads a KeyframeSequence with a copy of its last keyframe PAD seconds later, so the clip never reaches
# its own end while the game is still using it: a non-looped clip that ended kept fading at 0.3-0.6
# weight under the next clip and ignored Stop (Asta 3, #170). The authored length goes in
# AnimationConfig.ClipEnds, so the game still times the clip by its real motion.
# Usage (repo root): python3 art/char/warrior/anims/pad_end.py <file.rbxmx> ...
import re
import sys

PAD = 0.3


def pad(path):
    t = open(path, encoding="utf-8").read()
    best, start, end = -1.0, 0, 0
    depth, st, top = 0, 0, []
    i = t.index('<Item class="Keyframe"')
    j = t.rindex("</Item></roblox>")
    for m in re.finditer(r"<Item\b|</Item>", t[i:j]):
        if m.group(0).startswith("<Item"):
            if depth == 0:
                st = i + m.start()
            depth += 1
        else:
            depth -= 1
            if depth == 0:
                top.append((st, i + m.end()))
    for a, b in top:
        tm = float(re.search(r'<float name="Time">([^<]*)', t[a:b]).group(1))
        if tm > best:
            best, start, end = tm, a, b
    last = t[start:end]
    copy = re.sub(r'<float name="Time">[^<]*', f'<float name="Time">{best + PAD:.6g}', last, count=1)
    copy = re.sub(r'referent="RBX([0-9A-F]+)"', lambda m: f'referent="RBXP{m.group(1)}"', copy)
    t = t[:j] + copy + t[j:]  # run once per file: a second run pads again
    open(path, "w", encoding="utf-8", newline="").write(t)
    return best


for f in sys.argv[1:]:
    print(f, "authored end", pad(f))
