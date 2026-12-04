// node bake_nir.cjs <built nir-ideas dev dir> <jobs.json> <out dir>
// Same as bake.cjs, for Nir's ideas page (art/vfx/nir-ideas-3d, branch chore/remove-old-vfx), built
// with `python3 build.py dev <dir>` plus the __bakeN hook appended to fx.js (see README): only the
// effect layers, black and white passes, the number text left to the game's UI.
const { chromium } = require('playwright'); const fs = require('fs'); const path = require('path');
const [dir, jobsFile, out] = process.argv.slice(2); const root = path.resolve(dir);
const jobs = JSON.parse(fs.readFileSync(jobsFile, 'utf8'));
(async () => {
  const b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage({ viewport: { width: 960, height: 600 } }); p.on('pageerror', e => console.log('E:', e.message));
  await p.route('http://t.local/**', r => { const f = path.join(root, decodeURIComponent(new URL(r.request().url()).pathname)); if (!fs.existsSync(f) || fs.statSync(f).isDirectory()) return r.fulfill({ status: 404, body: 'nf' });
    r.fulfill({ status: 200, body: fs.readFileSync(f), headers: { 'content-type': { '.html': 'text/html', '.js': 'text/javascript', '.png': 'image/png', '.json': 'application/json' }[path.extname(f)] || 'application/octet-stream' } }) });
  await p.goto('http://t.local/index.html'); await p.waitForFunction(() => document.body.classList.contains('ready'), null, { timeout: 180000 });
  await p.evaluate(() => { const c = document.createElement('canvas'); c.width = 960; c.height = 600; window.__cv = c });
  for (const j of jobs) {
    const d = path.join(out, j.name); fs.mkdirSync(d, { recursive: true }); const FPS = j.fps || 30; const n = Math.round((j.t1 - j.t0) * FPS);
    for (let i = 0; i < n; i++) for (const bg of [0, 1]) { const u = await p.evaluate(([j, t, bg]) => window.__bakeN(j.move, j.style, t, bg, window.__cv), [j, j.t0 + i / FPS, bg]);
      fs.writeFileSync(path.join(d, `${bg ? 'w' : 'b'}_${String(i).padStart(4, '0')}.png`), Buffer.from(u.split(',')[1], 'base64')) }
    const a = await p.evaluate(([j]) => [window.__pxN(j.move, j.anchor), window.__pxN(j.move, j.feet), window.__pxN(j.move, [j.feet[0], j.feet[1] + 5.5, j.feet[2]])], [j]);
    fs.writeFileSync(path.join(d, 'meta.json'), JSON.stringify({ ...j, fps: FPS, frames: n, anchorPx: a[0], knightPx: a[1][1] - a[2][1], size: [960, 600] }, null, 1));
    console.log('baked', j.name, n);
  }
  await b.close();
})();
