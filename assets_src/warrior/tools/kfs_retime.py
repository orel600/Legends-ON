"""Re-time a KeyframeSequence .rbxmx with an easing power (ARI, 3.12.2026). Script-side "punch" pass.
usage: py -3 kfs_retime.py <clip.rbxmx> <power>
Every keyframe at normalised time u moves to u ** power (same total length, first/last unchanged, poses unchanged).
power > 1: the motion happens EARLIER (a snappy strike that then settles); power < 1: later (a held anticipation).
Markers ride with their keyframe."""
import sys
import xml.etree.ElementTree as ET
path, power = sys.argv[1], float(sys.argv[2])
tree = ET.parse(path); kfs = []
for kf in tree.getroot().iter('Item'):
    if kf.get('class') == 'Keyframe':
        kfs.append([p for p in kf.find('Properties') if p.get('name') == 'Time'][0])
T = max(float(e.text) for e in kfs)
for e in kfs:
    u = float(e.text) / T
    e.text = repr(round(T * u ** power, 6))
tree.write(path, encoding='utf-8')
print(f'{path}: {len(kfs)} keys over {T:.3f}s, power {power}')
