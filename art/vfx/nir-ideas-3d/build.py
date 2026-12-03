# Builds the Nir-ideas preview page. dev: assets as local files (Playwright check); pub: rigs embedded
# as base64 in a/rigs.js (artifacts do not serve .fbx), textures as files under a/.
import json, sys, os, base64, shutil
mode, out = sys.argv[1], sys.argv[2]
here = os.path.dirname(os.path.abspath(__file__)); repo = os.path.abspath(os.path.join(here, '../../..'))
os.makedirs(os.path.join(out, 'a'), exist_ok=True)
open(os.path.join(out, 'fx.js'), 'w').write(open(os.path.join(here, 'fx_engine.js')).read() + open(os.path.join(here, 'fx_ideas.js')).read())
for f in ('page.js', 'info.js'): shutil.copy(os.path.join(here, f), out)
TEX = ['smoke', 'flash', 'ember', 'wisp', 'runes', 'crack', 'runecircle', 'glow', 'flame', 'shard', 'frost', 'icons']
for n in TEX: shutil.copy(os.path.join(here, 'tex', n + '.png'), os.path.join(out, 'a', n + '.png'))
C = 'assets/char/'
FILES = {'mage': C + 'mage/char_mage_rig.fbx', 'staff': C + 'mage/char_mage_staff.fbx', 'staffPal': C + 'mage/char_mage_staff_palette.png',
  'assassin': C + 'assassin/char_assassin_rig.fbx', 'bladeR': C + 'assassin/char_assassin_blade_r.fbx', 'bladeL': C + 'assassin/char_assassin_blade_l.fbx', 'bladePal': C + 'assassin/char_assassin_blade_r_palette.png',
  'archer': C + 'archer/char_archer_rig.fbx', 'bow': C + 'archer/char_archer_bow.fbx', 'bowPal': C + 'archer/char_archer_bow_palette.png', 'arrow': C + 'archer/char_archer_arrow.fbx', 'arrowPal': C + 'archer/char_archer_arrow_palette.png'}
assets = {n: 'a/' + n + '.png' for n in TEX}; extra = ''
if mode == 'dev':
    for k, p in FILES.items(): assets[k] = p
else:
    lines = []
    for k, p in FILES.items():
        if p.endswith('.png'): shutil.copy(os.path.join(repo, p), os.path.join(out, 'a', os.path.basename(p))); assets[k] = 'a/' + os.path.basename(p)
        else: lines.append(f'window.NIR_ASSETS.{k}="data:application/octet-stream;base64,{base64.b64encode(open(os.path.join(repo, p), "rb").read()).decode()}";')
    open(os.path.join(out, 'a', 'rigs.js'), 'w').write('\n'.join(lines))
    extra = '<script src="a/rigs.js"></script>'
html = open(os.path.join(here, 'index.template.html')).read().replace('__ASSETS__', json.dumps(assets)).replace('__EXTRA__', extra)
if mode == 'dev': html = html.replace('https://cdn.jsdelivr.net/npm/three@0.170.0/', './node_modules/three/')
open(os.path.join(out, 'index.html'), 'w').write(html)
print('built', mode, out)
