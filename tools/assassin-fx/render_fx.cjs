// node render_fx.cjs <preview dir> <out dir> [AS1,AS2,...]
// Renders the picked Assassin moves (AS1-AS7, style C, crimson set, "Neon Toon" look = setLook(2)) effect-only,
// frame by frame at 30 fps, from the sample's own code: <preview dir> is art/vfx/class-preview-3d at the commit
// named in README.md. Two passes per frame (black and grey backdrop) give colour + alpha (pack.py).
// Two views per move: "side" = the sample's own camera, "back" = behind the hero like the game's default camera.
// Writes <out>/<id>/<view>/{b,g}NNNN.png and <out>/meta.json (anchor px, px per unit, per-frame grading/camera).
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const FPS = 30;
// The in-game anchor of each move, in sample units (x = forward from the hero, y = up): where the
// billboard is pinned. "target" = on the enemy (falls back to start + forward), "start" = the hero's start.
const ANCHORS = {
  AS1: { pt: [1.9, 0, 0], on: 'target' },
  AS2: { pt: [2.4, 0, 0], on: 'target' },
  AS3: { pt: [-2.6, 0, 0], on: 'start' },
  AS4: { pt: [0.3, 0, 0], on: 'start' },
  AS5: { pt: [2, 0, 0], on: 'target' },
  AS6: { pt: [3.3, 0, 0], on: 'target' },
  AS7: { pt: [3.2, 0, 0], on: 'target' },
};
(async () => {
  const [dir, out, which] = process.argv.slice(2);
  const root = path.resolve(dir);
  const patch = fs.readFileSync(path.join(__dirname, 'fxpatch.js'), 'utf8');
  const b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage({ viewport: { width: 960, height: 600 } });
  p.on('pageerror', e => console.log('E:', e.message));
  await p.route('http://t.local/**', r => {
    const u = new URL(r.request().url()); const rel = decodeURIComponent(u.pathname);
    const f = rel.startsWith('/three/') ? path.join(process.env.THREE_NM || '/tmp/claude-0/cls/node_modules', rel) : path.join(root, rel);
    if (!fs.existsSync(f) || fs.statSync(f).isDirectory()) return r.fulfill({ status: 404, body: 'nf' });
    let body = fs.readFileSync(f);
    if (rel === '/engine.js') body = body.toString() + patch;
    // the blade swing trails ride the in-game daggers (live Trails), so they are left out of the recording
    if (rel === '/assassin.js') body = body.toString().replace('function bladeTrails(t, len, st, which, poseAt, a = 1) {', 'function bladeTrails(t, len, st, which, poseAt, a = 1) { if (window.__FXONLY) { poseAt(t); return }');
    const ext = path.extname(f);
    r.fulfill({ status: 200, body, headers: { 'content-type': { '.html': 'text/html', '.js': 'text/javascript', '.png': 'image/png', '.json': 'application/json' }[ext] || 'application/octet-stream' } });
  });
  await p.goto('http://t.local/dev.html?c=assassin&armour=1&dagger=C');
  await p.waitForFunction(() => document.title === 'ready', null, { timeout: 180000 });
  await p.evaluate(() => window.__look(2));
  const moves = await p.evaluate(() => Object.fromEntries(Object.entries(window.CLS.MOVES).map(([k, v]) => [k, { L: v.L, hits: window.CLS.HITS[k], cam: v.cam.map(q => [q.x, q.y, q.z]), start: (p => [p.x, p.y, p.z])(v.pose(0, 'C').pos) }])));
  const ids = which ? which.split(',') : Object.keys(ANCHORS);
  const metaPath = path.join(out, 'meta.json');
  const meta = fs.existsSync(metaPath) ? JSON.parse(fs.readFileSync(metaPath, 'utf8')) : {};
  for (const id of ids) {
    const m = moves[id], s = m.start, n = Math.ceil((m.L + 0.6) * FPS);
    const views = {
      side: { cam: m.cam, fov: 38 },
      back: { cam: [[s[0] - 10, s[1] + 4.6, s[2]], [s[0] + 4, s[1] + 2.2, s[2]]], fov: 70 },
    };
    meta[id] = { L: m.L, hits: m.hits, start: s, anchor: ANCHORS[id], fps: FPS, frames: n, views: {} };
    for (const [vn, v] of Object.entries(views)) {
      const d = path.join(out, id, vn); fs.mkdirSync(d, { recursive: true });
      const recs = []; let info = null; const t0 = Date.now();
      for (let k = 0; k < n; k++) {
        const t = Math.min(k / FPS, m.L);
        for (const [tag, bg] of [['b', '#000000'], ['g', '#808080']]) {
          const r = await p.evaluate(([id, t, o]) => window.E.renderFx(id, 'C', t, o), [id, t, { cam: v.cam.map(q => q), fov: v.fov, bg, anchor: ANCHORS[id].pt }]);
          fs.writeFileSync(path.join(d, `${tag}${String(k).padStart(4, '0')}.png`), Buffer.from(r.png.split(',')[1], 'base64'));
          if (tag === 'b') { recs.push(r.rec); info = info || { anchorPx: r.anchorPx, pxPerUnit: r.pxPerUnit } }
        }
      }
      meta[id].views[vn] = { ...info, cam: v.cam, fov: v.fov, rec: recs };
      console.log('done', id, vn, n, ((Date.now() - t0) / 1000).toFixed(1) + 's');
      fs.writeFileSync(metaPath, JSON.stringify(meta));
    }
  }
  await b.close();
})();
