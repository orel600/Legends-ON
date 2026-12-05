// node motion.cjs <preview dir> <three node_modules dir> <out motion.json>
// Samples the picked Mage moves' body motion straight from the sample's own pose code (mage.js castPose +
// motion.js levitation layer, the engine's hit-stop time warp included), 30 fps, as offsets from where the
// move starts, in the cast frame (x = forward, y = up, z = right): pos, yaw, pitch, roll, lean, twist,
// crouch, and the afterimage alpha of each frame (motion.js ghosts). MageFX plays these on the rig.
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const [DIR, NM, OUT] = process.argv.slice(2);
const JOBS = JSON.parse(fs.readFileSync(path.join(__dirname, 'jobs.json'), 'utf8'));
(async () => {
  const b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage({ viewport: { width: 960, height: 600 } });
  await p.route('http://t.local/**', (r) => {
    const rel = decodeURIComponent(new URL(r.request().url()).pathname);
    const f = rel.startsWith('/three/') ? path.join(NM, rel.replace('/three/', 'three/')) : path.join(DIR, rel);
    if (!fs.existsSync(f) || fs.statSync(f).isDirectory()) return r.fulfill({ status: 404, body: 'nf' });
    r.fulfill({ status: 200, body: fs.readFileSync(f), headers: { 'content-type': f.endsWith('.js') ? 'text/javascript' : f.endsWith('.html') ? 'text/html' : 'application/octet-stream' } });
  });
  await p.goto('http://t.local/dev.html?c=mage');
  await p.waitForFunction(() => document.title === 'ready', null, { timeout: 180000 });
  const out = await p.evaluate((jobs) => {
    const CLS = window.CLS, A = window.E.API; const res = {};
    // the engine's hit-stop warp (engine.js warp(), copied verbatim: it is not exported)
    const warp = (id, t) => { let d = 0; for (const [h, b] of CLS.HITS[id]) { const fz = b ? .1 : .05, D = fz * .92, a = t - h - .035; if (a <= 0) continue; if (a < fz) d += a * .92; else if (a < fz + .22) d += D * (1 - (a - fz) / .22) } return t - d };
    let ghost = 0; const af = A.afterimage; A.afterimage = (pose, col, a, dark) => { ghost = Math.max(ghost, a); return af(pose, col, a, dark) };
    for (const id of Object.keys(jobs.moves)) {
      const M = CLS.MOVES[id], job = jobs.moves[id]; const fwd = job.fwd; const n = Math.ceil((M.L + .6) * 30);
      const right = [-fwd[2], 0, fwd[0]]; // fwd x up
      const q0 = M.pose(0, 'A'); const yaw0 = q0.yaw; const rows = [];
      for (let i = 0; i < n; i++) {
        const t = Math.min(i / 30, M.L), tw = warp(id, t); const q = M.pose(tw, 'A');
        ghost = 0; M.fx(tw, 'A', q, A);
        const d = [q.pos.x - q0.pos.x, q.pos.y - q0.pos.y, q.pos.z - q0.pos.z];
        const r = (v) => Math.round(v * 1000) / 1000;
        rows.push([r(d[0] * fwd[0] + d[2] * fwd[2]), r(d[1]), r(d[0] * right[0] + d[2] * right[2]), r((q.yaw || 0) - yaw0), r(q.pitch || 0), r(q.spinRoll || 0), r(q.lean || 0), r(q.twist || 0), r(q.crouch || 0), r(ghost)]);
      }
      res[id] = { fps: 30, columns: ['fwd', 'up', 'right', 'yaw', 'pitch', 'roll', 'lean', 'twist', 'crouch', 'ghost'], rows };
    }
    return res;
  }, JOBS);
  fs.writeFileSync(OUT, JSON.stringify(out));
  console.log('motion', Object.keys(out).join(','));
  await b.close();
})();
