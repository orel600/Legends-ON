# Builds one publishable folder per class: dist/<class>/ (index.html, engine.js, <class>.js, page.js, tex/, a/assets.js, snd.js, v/)
# Usage: python3 build.py <mix dir> <video dir> <out dir>
import base64, json, os, shutil, sys
HERE = os.path.dirname(os.path.abspath(__file__)); REPO = os.path.abspath(os.path.join(HERE, '../../..'))
MIX, VID, OUT = sys.argv[1:4]
CH = os.path.join(REPO, 'assets/char')
CLS = {
 'archer': dict(he='הקשת', title='Archer FX options', accent='#1f4bff', accent2='#7fa6ff', bg='#04050b', panel='#0b0e1a', line='#1c2340', set=('archer/armor_wildwatch', 'Wildwatch'),
   weapons={'bow': 'archer/char_archer_bow.fbx', 'arrow': 'archer/char_archer_arrow.fbx'}, n=8,
   lead='הקשת, גרסה 3: קשת הדרקון שבחרת, ו-3 חיצים לבחירה, וכל מתקפה בנויה מכמה מכניקות (טעינה, פיצול, חדירה, ריקושט, משיכה, מלכודת, אזור ומכה סופית), עם אפקטים בתלת-ממד אמיתי ומצלמה שזזה. הצבע של הקשת: כחול ספיר עם לבן.'),
 'mage': dict(he='המכשף', title='Mage FX options', accent='#5d6b80', accent2='#e6f4ff', bg='#040507', panel='#0d0f14', line='#232836', set=('mage/armor_starmantle', 'Starmantle'),
   weapons={'staff': 'mage/char_mage_staff.fbx'}, n=10,
   lead='המכשף, גרסה 2: רונות מאותיות עבריות בכתב סת"ם עתיק (אותיות רגילות שקל לקרוא) ומילים כמו אור, אש, ברק וכח, על גבי 3 מעגלי הקסם שבחרת. הכל בתלת-ממד: מעגלים בשכבות שמסתובבים, לוחות אותיות שנדלקים, מסתובבים ומתנפצים. הצבע לבן קר עם שחור. לכל מהלך 3 גרסאות שונות באמת: צורה אחרת לאותיות (עמודים, שרשראות, ספירלות, פסוקים נופלים), שילוב אחר של מעגלים ורגע שיא אחר. חדש: MG9 כלא רונות.'),
 'assassin': dict(he='המתנקש', title='Assassin FX options', accent='#ff1a2e', accent2='#ff6070', bg='#070304', panel='#140a0c', line='#3a161c', set=('assassin/armor_nightfang', 'Nightfang'),
   weapons={'bladeL': 'assassin/char_assassin_blade_l.fbx', 'bladeR': 'assassin/char_assassin_blade_r.fbx'}, n=7,
   lead='המתנקש, גרסה 2: 3 זוגות פגיונות חדשים וגדולים לבחירה, ולכל מהלך 3 גרסאות שונות באמת, כל אחת עם מכניקה משלה: A דם (סהרונים שמסתובבים ומתמוטטים, סימן ופיצוץ), B צל (שרשראות שמושכות, צלילה לצל ובובות צל), C זכוכית וזמן (עצירת זמן, קפיצות הבזק ובבואה שתוקפת איתו). הכל בתלת-ממד: בבואות של הגוף בזמן מהירות, שרשראות אמיתיות, חתכים באוויר ופוסט-פרוססינג. אדום ושחור, כמו שביקשת.'),
}
TEX = ['smoke', 'flash', 'ember', 'wisp', 'runes', 'crack', 'runecircle', 'glow', 'star', 'feather', 'shard', 'slash', 'ink', 'hexsigil', 'starsigil', 'clawmark']
b64 = lambda p: base64.b64encode(open(p, 'rb').read()).decode()
TPL = open(os.path.join(HERE, 'page_tpl.html'), encoding='utf8').read()
for key, c in CLS.items():
    d = os.path.join(OUT, key); os.makedirs(os.path.join(d, 'tex'), exist_ok=True); os.makedirs(os.path.join(d, 'a'), exist_ok=True); os.makedirs(os.path.join(d, 'v'), exist_ok=True)
    for f in ['engine.js', 'page.js', key + '.js'] + (['bow.js', 'arrow.js'] if key == 'archer' else []) + (['dagger.js'] if key == 'assassin' else []): shutil.copy(os.path.join(HERE, f), d)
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
        BV = '/tmp/claude-0/cls/bowvid'
        names = {'A': ('דורס', 'רפלקס עמוק, הגפיים נמתחות אחורה ואז מתעקלות קדימה לאוזני טופר. הכי קלאסית וחזקה.'),
                 'B': ('סהר', 'קשת ירח ענקית אחת, להב זוהר לאורך הצד החיצוני ויהלום בלב. הכי בולטת מרחוק.'),
                 'C': ('דרקון', 'גפיים זוויתיות כמו כנף, שלוש נוצות פלדה על כל גף וקצוות מוכפפים. הכי אגרסיבית.')}
        cards = ''
        for k in 'ABC':
            for ext in ('mp4', 'jpg'):
                if os.path.exists(os.path.join(BV, 'BOW-%s.%s' % (k, ext))): shutil.copy(os.path.join(BV, 'BOW-%s.%s' % (k, ext)), d)
            cards += '<figure class="card"><video src="BOW-%s.mp4" poster="BOW-%s.jpg" autoplay loop muted playsinline style="width:100%%;aspect-ratio:1/1;display:block;background:#07080d;object-fit:cover"></video><figcaption class="cap"><b>קשת %s</b><div><h3>%s</h3><p>%s</p></div></figcaption></figure>' % (k, k, k, names[k][0], names[k][1])
        extra = '<section class="box"><h2>הקשת: בחרת C, דרקון</h2><p class="note">גדולות ועבות, בערך שלושה רבעים מגובה הדמות. החוט עומד רחוק מהעץ, מאחורי הידית לכיוון הקשתית. כולן עד 1,750 משולשים, בתקציב של טלפון. בחר קשת גם בכפתורים למטה כדי לראות אותה על הדמות.</p><div class="grid">' + cards + '</div></section>\n'
        AV = '/tmp/claude-0/cls/arrowout'
        anames = {'A': ('ניב', 'ראש ניב דרקון מעוקל עם קוץ אחורי, פס זוהר לאורך החץ ושלוש נוצות פלדה.'),
                  'B': ('רסיס', 'ראש קריסטל ארוך שזוהר, טבעת טפרים מפלדה ונוצות אנרגיה זוהרות.'),
                  'C': ('קוץ', 'ראש רחב ושחור עם שוליים זוהרים, קוצים לאורך החץ ונוצות פלדה מכופפות.')}
        acards = ''
        for k in 'ABC':
            for ext in ('mp4', 'jpg'):
                if os.path.exists(os.path.join(AV, 'ARROW-%s.%s' % (k, ext))): shutil.copy(os.path.join(AV, 'ARROW-%s.%s' % (k, ext)), d)
            acards += '<figure class="card"><video src="ARROW-%s.mp4" poster="ARROW-%s.jpg" controls loop playsinline preload="metadata" style="width:100%%;aspect-ratio:16/10;display:block;background:#07080d"></video><figcaption class="cap"><b>חץ %s</b><div><h3>%s</h3><p>%s</p></div></figcaption></figure>' % (k, k, k, anames[k][0], anames[k][1])
        extra += '<section class="box"><h2>3 חיצים לבחירה, לקשת הדרקון</h2><p class="note">כל סרטון: קודם החץ מסתובב, ואז יריה מהקשת עם שובל ופגיעה (עם סאונד). ליבה שחורה, שוליים בצבע הסט. 200 עד 270 משולשים לחץ, בתקציב של טלפון. אפשר גם להחליף חץ על הדמות בכפתורים למטה.</p><div class="grid">' + acards + '</div></section>\n'
    if key == 'assassin':
        DV = '/tmp/claude-0/cls/dagvid'
        names = {'A': ('ניב', 'להב רחב ומעוקל עם גב משונן, שומר עם קוצים ושוליים זוהרים. הכי כבד וחזק במראה. 784 משולשים.'),
                 'B': ('קונאי לילה', 'להב עלה ארוך עם שני שוליים זוהרים ותעלה זוהרת, טבעת גדולה ושרשרת בקצה. הכי נינג\'ה. 1,196 משולשים.'),
                 'C': ('וו הקוצר', 'להב מכופף כמו טופר (קרמביט), קוץ פנימי, שיניים על הגב ושני קווי זוהר. הכי מפחיד. 835 משולשים.')}
        cards = ''
        for k in 'ABC':
            for ext in ('mp4', 'jpg'):
                if os.path.exists(os.path.join(DV, 'DAGGER-%s.%s' % (k, ext))): shutil.copy(os.path.join(DV, 'DAGGER-%s.%s' % (k, ext)), d)
            cards += '<figure class="card"><video src="DAGGER-%s.mp4" poster="DAGGER-%s.jpg" autoplay loop muted playsinline style="width:100%%;aspect-ratio:1/1;display:block;background:#07080d;object-fit:cover"></video><figcaption class="cap"><b>פגיון %s</b><div><h3>%s</h3><p>%s</p></div></figcaption></figure>' % (k, k, k, names[k][0], names[k][1])
        extra = '<section class="box"><h2>3 זוגות פגיונות חדשים לבחירה</h2><p class="note">הפגיונות הישנים היו קטנים וחלשים, אז בנינו 3 חדשים, בערך פי 2 בגודל (בערך שליש מגובה הדמות). ליבה שחורה, פלדה ושוליים זוהרים בצבע הסט, בתקציב של טלפון. בסרטונים למטה הדמות מחזיקה את ניב (A). אפשר להחליף פגיון על הדמות בכפתורים למטה.</p><div class="grid">' + cards + '</div></section>\n'
    if key == 'mage':
        shutil.copytree(os.path.join(HERE, 'circles', 'orel3'), os.path.join(d, 'circles', 'orel3'), dirs_exist_ok=True)
        shutil.copytree(os.path.join(HERE, 'fonts'), os.path.join(d, 'fonts'), dirs_exist_ok=True)
        SB = '/mnt/project-files/mage/circles/side-by-side.jpg'
        if os.path.exists(SB): shutil.copy(SB, os.path.join(d, 'circles-side-by-side.jpg'))
        extra = '<section class="box"><h2>3 מעגלי הקסם שבחרת, בנויים מחדש</h2><p class="note">משמאל המקור מהדף ששלחת, באמצע הקווים החדשים (וקטור, 2048 פיקסל), מימין הגרסה הזוהרת. במשחק הם נצבעים בצבע הסט, שלוש שכבות בגבהים שונים מסתובבות זו נגד זו, עולות ומתנפצות, עם האותיות העבריות מעליהן. רק למכשף.</p><img src="circles-side-by-side.jpg" alt="original vs rebuilt" style="width:100%;border-radius:10px;display:block"></section>'
    html = html.replace('{{EXTRA}}', extra)
    for k, v in {'TITLE': c['title'], 'HE': c['he'], 'ACCENT': c['accent'], 'ACCENT2': c['accent2'], 'BG': c['bg'], 'PANEL': c['panel'], 'LINE': c['line'], 'LEAD': c['lead'], 'N': str(c['n']), 'KEY': key, 'ASSETS': json.dumps(assets)}.items(): html = html.replace('{{' + k + '}}', v)
    open(os.path.join(d, 'index.html'), 'w', encoding='utf8').write(html)
    print(key, 'sounds', len(snd), 'videos', nv, 'assets.js', os.path.getsize(os.path.join(d, 'a', 'assets.js')) // 1024, 'KB')
