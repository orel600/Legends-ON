# Builds one publishable folder per class: dist/<class>/ (index.html, engine.js, <class>.js, page.js, tex/, a/assets.js, snd.js, v/)
# Usage: python3 build.py <mix dir> <video dir> <out dir>
import base64, json, os, shutil, sys
HERE = os.path.dirname(os.path.abspath(__file__)); REPO = os.path.abspath(os.path.join(HERE, '../../..'))
MIX, VID, OUT = sys.argv[1:4]
CH = os.path.join(REPO, 'assets/char')
CLS = {
 'archer': dict(he='הקשת', title='Archer FX options', accent='#1f4bff', accent2='#7fa6ff', bg='#04050b', panel='#0b0e1a', line='#1c2340', set=('archer/armor_wildwatch', 'Wildwatch'),
   weapons={'bow': 'archer/char_archer_bow.fbx', 'arrow': 'archer/char_archer_arrow.fbx'}, n=8,
   lead='הקשת, גרסה 2: קשת חדשה, וכל מתקפה בנויה מכמה מכניקות (טעינה, פיצול, חדירה, ריקושט, משיכה, מלכודת, אזור ומכה סופית), עם אפקטים בתלת-ממד אמיתי ומצלמה שזזה. הצבע של הקשת: כחול ספיר עם לבן.'),
 'mage': dict(he='המכשף', title='Mage FX options', accent='#5d6b80', accent2='#e6f4ff', bg='#040507', panel='#0d0f14', line='#232836', set=('mage/armor_starmantle', 'Starmantle'),
   weapons={'staff': 'mage/char_mage_staff.fbx'}, n=8,
   lead='המכשף: הצבע שלו הוא לבן קר עם שחור, כדי שלא יתבלבל עם הסגול של הטנק, התכלת של הלוחם והכחול של הקשת. לכל מהלך שלושה סגנונות באותו צבע.'),
 'assassin': dict(he='המתנקש', title='Assassin FX options', accent='#ff1a2e', accent2='#ff6070', bg='#070304', panel='#140a0c', line='#3a161c', set=('assassin/armor_nightfang', 'Nightfang'),
   weapons={'bladeL': 'assassin/char_assassin_blade_l.fbx', 'bladeR': 'assassin/char_assassin_blade_r.fbx'}, n=7,
   lead='המתנקש: הצבע שלו הוא אדום ושחור, הכי הרבה שחור ואדום כמו שביקשת. לכל מהלך שלושה סגנונות באותו צבע.'),
}
TEX = ['smoke', 'flash', 'ember', 'wisp', 'runes', 'crack', 'runecircle', 'glow', 'star', 'feather', 'shard', 'slash', 'ink', 'hexsigil', 'starsigil', 'clawmark']
b64 = lambda p: base64.b64encode(open(p, 'rb').read()).decode()
TPL = open(os.path.join(HERE, 'page_tpl.html'), encoding='utf8').read()
for key, c in CLS.items():
    d = os.path.join(OUT, key); os.makedirs(os.path.join(d, 'tex'), exist_ok=True); os.makedirs(os.path.join(d, 'a'), exist_ok=True); os.makedirs(os.path.join(d, 'v'), exist_ok=True)
    for f in ['engine.js', 'page.js', key + '.js'] + (['bow.js'] if key == 'archer' else []): shutil.copy(os.path.join(HERE, f), d)
    for t in TEX: shutil.copy(os.path.join(HERE, 'tex', t + '.png'), os.path.join(d, 'tex'))
    js = ['window.RIG_B64=' + json.dumps(b64(os.path.join(CH, key, f'char_{key}_rig.fbx'))) + ';']
    for k, p in c['weapons'].items(): js.append(f'window.W_{k}=' + json.dumps(b64(os.path.join(CH, p))) + ';')
    sd, sn = c['set']; mj = json.load(open(os.path.join(CH, sd, f'Set_{sn}_mounts.json')))
    files = {}
    for it in mj['tiers']['3']: g = f'ARM_{it}'; js.append(f'window.{g}=' + json.dumps(b64(os.path.join(CH, sd, f'Set_{sn}_{it}.fbx'))) + ';'); files[it] = g
    js.append('window.ARMOUR_FILES=' + json.dumps(files) + ';window.ARMOUR_MOUNTS=' + json.dumps(mj['pieces']) + ';')
    open(os.path.join(d, 'a', 'assets.js'), 'w').write('\n'.join(js))
    snd = {}
    for f in sorted(os.listdir(MIX)):
        if f.endswith('.mp3') and f.startswith(('AR', 'MG', 'AS')) and f[:2] == {'archer': 'AR', 'mage': 'MG', 'assassin': 'AS'}[key]: snd[f[:-4]] = 'data:audio/mpeg;base64,' + b64(os.path.join(MIX, f))
    open(os.path.join(d, 'snd.js'), 'w').write('window.CLS_SND=' + json.dumps(snd) + ';')
    pre = {'archer': 'AR', 'mage': 'MG', 'assassin': 'AS'}[key]; nv = 0
    for f in os.listdir(VID):
        if f.startswith(pre) and f.endswith('.mp4'): shutil.copy(os.path.join(VID, f), os.path.join(d, 'v')); nv += 1
    assets = {t: f'tex/{t}.png' for t in TEX}; assets['rig'] = 'RIG_B64'
    for k in c['weapons']: assets[k] = 'W_' + k
    html = TPL
    extra = ''
    if key == 'archer':
        shutil.copy(os.path.join(HERE, 'bow_export', 'bow_preview.png'), os.path.join(d, 'bow.png'))
        extra = '<section class="box"><h2>הקשת החדשה: Wildwatch Talon</h2><p class="note">קשת רפלקס של צייד: גוף שחור, לוחות פלדה, פס זוהר בצבע הסט, להבים בקצוות וכנף נץ ליד הידית. 1,212 משולשים, בתקציב של טלפון. מלפנים, מהצד ובזווית.</p><img src="bow.png" alt="הקשת החדשה משלושה צדדים" style="width:100%;max-height:340px;object-fit:contain;border-radius:10px;background:#07080d"></section>\n'
    html = html.replace('{{EXTRA}}', extra)
    for k, v in {'TITLE': c['title'], 'HE': c['he'], 'ACCENT': c['accent'], 'ACCENT2': c['accent2'], 'BG': c['bg'], 'PANEL': c['panel'], 'LINE': c['line'], 'LEAD': c['lead'], 'N': str(c['n']), 'KEY': key, 'ASSETS': json.dumps(assets)}.items(): html = html.replace('{{' + k + '}}', v)
    open(os.path.join(d, 'index.html'), 'w', encoding='utf8').write(html)
    print(key, 'sounds', len(snd), 'videos', nv, 'assets.js', os.path.getsize(os.path.join(d, 'a', 'assets.js')) // 1024, 'KB')
